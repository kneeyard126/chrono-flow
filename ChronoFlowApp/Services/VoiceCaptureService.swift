import Foundation
import AVFoundation

@MainActor
final class VoiceCaptureService: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var hasRecording = false
    @Published var isAuthorized = false
    @Published var errorMessage: String?
    @Published var durationSeconds: TimeInterval = 0

    private var recorder: AVAudioRecorder?
    private var audioFileURL: URL?
    private var durationTimer: Timer?

    func prepare() async {
        let microphoneAllowed = await requestMicrophonePermission()
        isAuthorized = microphoneAllowed
        if microphoneAllowed == false {
            errorMessage = "请在系统设置里允许麦克风权限。"
        }
    }

    func toggleRecording() async {
        if isRecording {
            pauseRecording()
        } else {
            await startOrResumeRecording()
        }
    }

    func startOrResumeRecording() async {
        if isAuthorized == false {
            await prepare()
        }

        guard isAuthorized else { return }

        if let recorder {
            if recorder.record() {
                isRecording = true
                errorMessage = nil
                startDurationTimer()
            } else {
                errorMessage = "继续录音失败，请重试。"
            }
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let fileURL = makeAudioFileURL()
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
            recorder.isMeteringEnabled = false
            recorder.prepareToRecord()

            guard recorder.record() else {
                throw RecorderError.unableToStart
            }

            self.recorder = recorder
            self.audioFileURL = fileURL
            self.durationSeconds = 0
            self.hasRecording = false
            self.isRecording = true
            self.errorMessage = nil
            startDurationTimer()
        } catch {
            errorMessage = "开始录音失败：\(error.localizedDescription)"
            discardCapture()
        }
    }

    func restartRecording() async {
        discardCapture()
        await startOrResumeRecording()
    }

    func finalizeCapture() throws -> URL {
        guard let recorder, let audioFileURL else {
            throw RecorderError.missingAudio
        }

        recorder.stop()
        stopDurationTimer()
        durationSeconds = recorder.currentTime
        hasRecording = durationSeconds > 0.1
        isRecording = false
        self.recorder = nil

        try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return audioFileURL
    }

    func discardCapture() {
        stopDurationTimer()
        recorder?.stop()
        recorder = nil
        isRecording = false
        durationSeconds = 0
        hasRecording = false
        errorMessage = nil

        if let audioFileURL {
            try? FileManager.default.removeItem(at: audioFileURL)
        }
        self.audioFileURL = nil

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func releaseTemporaryFile() {
        if let audioFileURL {
            try? FileManager.default.removeItem(at: audioFileURL)
        }
        audioFileURL = nil
    }

    private func pauseRecording() {
        guard let recorder else { return }
        recorder.pause()
        stopDurationTimer()
        durationSeconds = recorder.currentTime
        hasRecording = durationSeconds > 0.1
        isRecording = false
    }

    private func makeAudioFileURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("chronoflow-\(UUID().uuidString)")
            .appendingPathExtension("m4a")
    }

    private func startDurationTimer() {
        stopDurationTimer()
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.durationSeconds = self.recorder?.currentTime ?? self.durationSeconds
                self.hasRecording = self.durationSeconds > 0.1
            }
        }
    }

    private func stopDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = nil
    }

    private func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            if #available(iOS 17.0, *) {
                AVAudioApplication.requestRecordPermission { allowed in
                    continuation.resume(returning: allowed)
                }
            } else {
                AVAudioSession.sharedInstance().requestRecordPermission { allowed in
                    continuation.resume(returning: allowed)
                }
            }
        }
    }
}

private enum RecorderError: LocalizedError {
    case unableToStart
    case missingAudio

    var errorDescription: String? {
        switch self {
        case .unableToStart:
            return "录音没有成功开始。"
        case .missingAudio:
            return "还没有录到可发送的语音。"
        }
    }
}
