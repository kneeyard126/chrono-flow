import Foundation
import ChronoFlowDomain

struct PersistenceSnapshot: Codable {
    var settings: ReminderSettings
    var categories: [ActivityCategory]
    var events: [FocusEvent]
    var aiConfiguration: AIProviderConfiguration

    init(
        settings: ReminderSettings,
        categories: [ActivityCategory],
        events: [FocusEvent],
        aiConfiguration: AIProviderConfiguration
    ) {
        self.settings = settings
        self.categories = categories
        self.events = events
        self.aiConfiguration = aiConfiguration
    }

    private enum CodingKeys: String, CodingKey {
        case settings
        case categories
        case events
        case aiConfiguration
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        settings = try container.decode(ReminderSettings.self, forKey: .settings)
        categories = try container.decode([ActivityCategory].self, forKey: .categories)
        events = try container.decode([FocusEvent].self, forKey: .events)
        aiConfiguration = try container.decodeIfPresent(AIProviderConfiguration.self, forKey: .aiConfiguration) ?? .default
    }

    static func seed(referenceDate: Date = .now) -> PersistenceSnapshot {
        PersistenceSnapshot(
            settings: SeedContent.reminderSettings,
            categories: SeedContent.categories,
            events: SeedContent.sampleEvents(referenceDate: referenceDate),
            aiConfiguration: .default
        )
    }
}

final class PersistenceService {
    private let fileManager: FileManager
    private let fileURL: URL

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ChronoFlow", isDirectory: true)
        self.fileURL = (directory ?? URL(fileURLWithPath: NSTemporaryDirectory()))
            .appendingPathComponent("state.json")
    }

    func load() -> PersistenceSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else {
            return nil
        }
        return try? JSONDecoder().decode(PersistenceSnapshot.self, from: data)
    }

    func save(_ snapshot: PersistenceSnapshot) {
        do {
            try fileManager.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            #if DEBUG
            print("Persistence save failed: \(error)")
            #endif
        }
    }
}
