import SwiftUI
import ChronoFlowDomain

struct SettingsView: View {
    @EnvironmentObject private var store: ChronoFlowStore
    @State private var isShowingTaskVoiceAdd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SectionLabel(eyebrow: "Settings", title: "工作时间与任务", action: nil)

                FlowCard {
                    VStack(spacing: 18) {
                        toggleRow(
                            title: "整点语音提醒",
                            subtitle: "在工作时间顶部主动发问",
                            systemImage: "speaker.wave.2.fill",
                            tint: FlowTheme.primary,
                            binding: store.settingBinding(for: \.voiceAlertsEnabled)
                        )

                        toggleRow(
                            title: "推送通知",
                            subtitle: "把主动询问推到手机上",
                            systemImage: "bell.badge.fill",
                            tint: FlowTheme.secondary,
                            binding: store.settingBinding(for: \.pushNotificationsEnabled)
                        )
                    }
                }

                HStack(spacing: 14) {
                    FlowCard(background: FlowTheme.surfaceLow) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("提醒间隔")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)
                            Picker("提醒间隔", selection: store.settingBinding(for: \.intervalMinutes)) {
                                Text("30 分钟").tag(30)
                                Text("60 分钟").tag(60)
                                Text("90 分钟").tag(90)
                                Text("120 分钟").tag(120)
                            }
                            .pickerStyle(.menu)
                        }
                    }

                    FlowCard(background: FlowTheme.surfaceLow) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("声音主题")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)
                            Picker("声音主题", selection: store.settingBinding(for: \.soundTheme)) {
                                Text("Deep Oak").tag("Deep Oak")
                                Text("Soft Whisper").tag("Soft Whisper")
                                Text("Future Synth").tag("Future Synth")
                                Text("Minimal Chime").tag("Minimal Chime")
                            }
                            .pickerStyle(.menu)
                        }
                    }
                }

                FlowCard {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("工作时间")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(FlowTheme.text)

                        HStack {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("开始")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                DatePicker(
                                    "",
                                    selection: Binding(
                                        get: { store.settings.workStart.onDay(.now) },
                                        set: { store.updateWorkStart($0) }
                                    ),
                                    displayedComponents: .hourAndMinute
                                )
                                .labelsHidden()
                            }

                            Spacer()

                            VStack(alignment: .leading, spacing: 8) {
                                Text("结束")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                DatePicker(
                                    "",
                                    selection: Binding(
                                        get: { store.settings.workEnd.onDay(.now) },
                                        set: { store.updateWorkEnd($0) }
                                    ),
                                    displayedComponents: .hourAndMinute
                                )
                                .labelsHidden()
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("工作日")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(FlowTheme.secondaryText)
                            HStack(spacing: 8) {
                                ForEach(WorkingDay.allCases) { day in
                                    Button(day.shortLabel) {
                                        store.toggleWorkingDay(day)
                                    }
                                    .buttonStyle(.borderless)
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(store.isWorkingDayEnabled(day) ? .white : FlowTheme.secondaryText)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(store.isWorkingDayEnabled(day) ? FlowTheme.primary : FlowTheme.surfaceHigh)
                                    .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }

                FlowCard(background: FlowTheme.surfaceLow) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("接下来会主动询问")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(FlowTheme.text)

                        ForEach(store.upcomingCheckIns.prefix(4), id: \.self) { date in
                            HStack {
                                Text(date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(FlowTheme.text)
                                Spacer()
                                TagChip(text: "Check-in", foreground: FlowTheme.primary, background: FlowTheme.primary.opacity(0.12))
                            }
                        }
                    }
                }

                NavigationLink {
                    AIGatewaySettingsView()
                } label: {
                    FlowCard(background: FlowTheme.primary.opacity(0.08)) {
                        HStack(spacing: 16) {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(FlowTheme.primary.opacity(0.12))
                                .frame(width: 56, height: 56)
                                .overlay(
                                    Image(systemName: "brain.filled.head.profile")
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(FlowTheme.primary)
                                )

                            VStack(alignment: .leading, spacing: 8) {
                                Text("AI 设置")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(FlowTheme.text)
                                Text(aiProviderSummary)
                                    .font(.subheadline)
                                    .foregroundStyle(FlowTheme.secondaryText)
                                TagChip(
                                    text: aiProviderChip,
                                    foreground: aiProviderForeground,
                                    background: aiProviderForeground.opacity(0.12)
                                )
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundStyle(FlowTheme.secondaryText)
                        }
                    }
                }
                .buttonStyle(.plain)

                HStack(spacing: 14) {
                    NavigationLink {
                        CategoryManagementView()
                    } label: {
                        FlowCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("任务与分类")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(FlowTheme.text)
                                    Text("维护 AI 自动分类的任务目录。")
                                        .font(.subheadline)
                                        .foregroundStyle(FlowTheme.secondaryText)
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .foregroundStyle(FlowTheme.secondaryText)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    Button {
                        isShowingTaskVoiceAdd = true
                    } label: {
                        FlowCard(background: FlowTheme.primary.opacity(0.09)) {
                            VStack(spacing: 10) {
                                Image(systemName: "mic.fill")
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(FlowTheme.primary)
                                Text("语音添加")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(FlowTheme.primary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .buttonStyle(.plain)
                    .frame(width: 118)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 120)
        }
        .background(FlowTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .sheet(isPresented: $isShowingTaskVoiceAdd) {
            TaskVoiceAddSheet()
                .environmentObject(store)
                .presentationDetents([.height(360)])
                .presentationBackground(.clear)
                .presentationDragIndicator(.hidden)
        }
    }

    private var aiProviderSummary: String {
        switch store.aiConfiguration.provider {
        case .openClawGateway:
            return "当前优先走 OpenClaw Gateway"
        case .geminiAPI:
            return "当前用 Gemini 直接整理语音"
        case .localMock:
            return "当前使用本地回退"
        }
    }

    private var aiProviderChip: String {
        switch store.aiConfiguration.provider {
        case .openClawGateway:
            return "OpenClaw"
        case .geminiAPI:
            return "Gemini API"
        case .localMock:
            return "Local AI"
        }
    }

    private var aiProviderForeground: Color {
        switch store.aiConfiguration.provider {
        case .openClawGateway, .geminiAPI:
            return FlowTheme.primary
        case .localMock:
            return FlowTheme.secondary
        }
    }

    private func toggleRow(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        binding: Binding<Bool>
    ) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(tint.opacity(0.12))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: systemImage)
                        .foregroundStyle(tint)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(FlowTheme.text)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(FlowTheme.secondaryText)
            }

            Spacer()

            Toggle("", isOn: binding)
                .labelsHidden()
        }
    }
}

private struct AIGatewaySettingsView: View {
    @EnvironmentObject private var store: ChronoFlowStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                FlowCard(background: FlowTheme.primary.opacity(0.08)) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("AI 来源")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(FlowTheme.text)

                        Picker("AI 来源", selection: store.aiConfigurationBinding(for: \.provider)) {
                            ForEach(AIProvider.allCases) { provider in
                                Text(provider.title).tag(provider)
                            }
                        }
                        .pickerStyle(.segmented)

                        Text(currentProvider.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(FlowTheme.secondaryText)
                    }
                }

                if store.aiConfiguration.usesOpenClaw {
                    FlowCard {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Gateway 配置")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Gateway URL")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                TextField(
                                    "例如：https://claw.example.com 或 http://100.x.x.x:18789",
                                    text: store.aiConfigurationBinding(for: \.gatewayBaseURL)
                                )
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("OpenClaw Agent ID")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                TextField("例如：chronoflow", text: store.aiConfigurationBinding(for: \.agentID))
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .textFieldStyle(.roundedBorder)
                            }

                            FlowCard(background: FlowTheme.surfaceLow) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("推荐 agent")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(FlowTheme.secondaryText)
                                            Text(store.aiConfiguration.recommendedAgentID)
                                                .font(.headline.weight(.bold))
                                                .foregroundStyle(FlowTheme.text)
                                        }

                                        Spacer()

                                        if store.aiConfiguration.effectiveAgentID != store.aiConfiguration.recommendedAgentID {
                                            Button("填入推荐值") {
                                                store.aiConfigurationBinding(for: \.agentID).wrappedValue = store.aiConfiguration.recommendedAgentID
                                            }
                                            .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.primary))
                                        }
                                    }

                                    Text("如果目标 OpenClaw 主机已经创建了专用的 `chronoflow` agent，优先用它。相比 `main`，它更适合小时回报这种短结构化请求。")
                                        .font(.footnote)
                                        .foregroundStyle(FlowTheme.secondaryText)
                                }
                            }
                            .shadow(color: .clear, radius: 0)

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Gateway Token")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                SecureField("填入 gateway.auth.token", text: store.gatewayTokenBinding())
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("超时")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                Picker("超时", selection: store.aiConfigurationBinding(for: \.requestTimeoutSeconds)) {
                                    Text("15 秒").tag(15.0)
                                    Text("25 秒").tag(25.0)
                                    Text("40 秒").tag(40.0)
                                    Text("60 秒").tag(60.0)
                                }
                                .pickerStyle(.segmented)
                            }

                            Toggle(
                                "OpenClaw 失败时自动回退到本地整理",
                                isOn: store.aiConfigurationBinding(for: \.fallbackToLocalOnFailure)
                            )
                            .tint(FlowTheme.primary)
                        }
                    }

                    FlowCard(background: reachabilityForeground.opacity(0.08)) {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("地址判断")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(FlowTheme.text)
                                Spacer()
                                TagChip(
                                    text: store.aiConfiguration.gatewayReachabilityHint.label,
                                    foreground: reachabilityForeground,
                                    background: reachabilityForeground.opacity(0.12)
                                )
                            }

                                Text(store.aiConfiguration.gatewayReachabilityHint.message)
                                    .font(.subheadline)
                                    .foregroundStyle(FlowTheme.secondaryText)

                            if let endpoint = store.aiConfiguration.normalizedResponsesEndpoint {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("实际请求 endpoint")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(FlowTheme.secondaryText)
                                    Text(endpoint)
                                        .font(.footnote.monospaced())
                                        .foregroundStyle(FlowTheme.text)
                                        .textSelection(.enabled)
                                }
                            }

                            if store.aiConfiguration.gatewayReachabilityHint == .loopback {
                                Text("如果你要让真机或异地网络访问，请换成可从手机访问的地址，比如 Tailscale 地址、反向代理域名或 HTTPS 公网地址。")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(reachabilityForeground)
                            }
                        }
                    }
                    .shadow(color: .clear, radius: 0)

                    FlowCard(background: connectionBackground) {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("连接测试")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(FlowTheme.text)
                                Spacer()
                                TagChip(
                                    text: connectionLabel,
                                    foreground: connectionForeground,
                                    background: connectionForeground.opacity(0.12)
                                )
                            }

                            Text(store.aiConnectionState.statusLine)
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)

                            Button {
                                Task {
                                    await store.testAIConnection()
                                }
                            } label: {
                                if store.aiConnectionState == .testing {
                                    ProgressView()
                                        .frame(maxWidth: .infinity)
                                } else {
                                    Text("测试 OpenClaw 连接")
                                }
                            }
                            .buttonStyle(PrimaryCapsuleButtonStyle())
                            .disabled(store.aiConnectionState == .testing)
                        }
                    }
                    .shadow(color: .clear, radius: 0)

                    FlowCard(background: FlowTheme.surfaceLow) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("远程接入说明")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)

                            Text("这版 app 不限制局域网。只要手机能访问你填入的 URL，它就能把语音和整理请求送到这台 AI 主机。")
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)

                            Text("常见方式：Tailscale / 反向代理 / SSH tunnel / 你自己的 HTTPS 域名。")
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)

                            Text("语音转写默认会访问同一台主机的下一端口，例如 `18789 -> 18790/transcribe`。")
                                .font(.footnote)
                                .foregroundStyle(FlowTheme.secondaryText)

                            Text("如果你使用的是本机调试地址，例如 http://127.0.0.1:18789，它只会在同一台 Mac 上的模拟器里生效。真机请改成可从手机访问的地址。")
                                .font(.footnote)
                                .foregroundStyle(FlowTheme.secondaryText)
                        }
                    }
                } else if store.aiConfiguration.usesGemini {
                    FlowCard {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Gemini 配置")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Gemini API Key")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                SecureField("填入 Google AI Studio / Gemini API Key", text: store.geminiAPIKeyBinding())
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("模型")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                TextField("例如：gemini-2.5-flash-lite", text: store.aiConfigurationBinding(for: \.geminiModel))
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .textFieldStyle(.roundedBorder)
                            }

                            FlowCard(background: FlowTheme.surfaceLow) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("推荐模型")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(FlowTheme.secondaryText)
                                            Text(store.aiConfiguration.recommendedGeminiModel)
                                                .font(.headline.weight(.bold))
                                                .foregroundStyle(FlowTheme.text)
                                        }

                                        Spacer()

                                        if store.aiConfiguration.effectiveGeminiModel != store.aiConfiguration.recommendedGeminiModel {
                                            Button("填入推荐值") {
                                                store.aiConfigurationBinding(for: \.geminiModel).wrappedValue = store.aiConfiguration.recommendedGeminiModel
                                            }
                                            .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.primary))
                                        }
                                    }

                                    Text("这条通路会把录音音频直接发给 Gemini，并要求它返回 transcript、分类、完成度和 items JSON。")
                                        .font(.footnote)
                                        .foregroundStyle(FlowTheme.secondaryText)
                                }
                            }
                            .shadow(color: .clear, radius: 0)

                            VStack(alignment: .leading, spacing: 8) {
                                Text("超时")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                Picker("超时", selection: store.aiConfigurationBinding(for: \.requestTimeoutSeconds)) {
                                    Text("15 秒").tag(15.0)
                                    Text("25 秒").tag(25.0)
                                    Text("40 秒").tag(40.0)
                                    Text("60 秒").tag(60.0)
                                }
                                .pickerStyle(.segmented)
                            }

                            Toggle(
                                "Gemini 文字分析失败时自动回退到本地整理",
                                isOn: store.aiConfigurationBinding(for: \.fallbackToLocalOnFailure)
                            )
                            .tint(FlowTheme.primary)
                        }
                    }

                    FlowCard(background: connectionBackground) {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("连接测试")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(FlowTheme.text)
                                Spacer()
                                TagChip(
                                    text: connectionLabel,
                                    foreground: connectionForeground,
                                    background: connectionForeground.opacity(0.12)
                                )
                            }

                            Text(store.aiConnectionState.statusLine)
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)

                            Button {
                                Task {
                                    await store.testAIConnection()
                                }
                            } label: {
                                if store.aiConnectionState == .testing {
                                    ProgressView()
                                        .frame(maxWidth: .infinity)
                                } else {
                                    Text("测试 Gemini 连接")
                                }
                            }
                            .buttonStyle(PrimaryCapsuleButtonStyle())
                            .disabled(store.aiConnectionState == .testing)
                        }
                    }
                    .shadow(color: .clear, radius: 0)

                    FlowCard(background: FlowTheme.surfaceLow) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Gemini 音频直连")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)

                            Text("语音回报会跳过旧的转写服务，直接把录音送到 Gemini 生成 Chrono Flow 的结构化 JSON。")
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)

                            Text("手动补录没有音频时，也会用同一个 Gemini 模型做文字 JSON 分析。")
                                .font(.footnote)
                                .foregroundStyle(FlowTheme.secondaryText)
                        }
                    }
                } else {
                    FlowCard(background: FlowTheme.secondary.opacity(0.08)) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("当前是本地回退模式")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)
                            Text("录音结束后仍会先走 AI 转写，但分类、完成度和奖励判断会在设备侧回退。你随时可以切回 OpenClaw Gateway。")
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
        .background(FlowTheme.background.ignoresSafeArea())
        .navigationTitle("AI 设置")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var currentProvider: AIProvider {
        store.aiConfiguration.provider
    }

    private var connectionForeground: Color {
        switch store.aiConnectionState {
        case .idle:
            return FlowTheme.neutral
        case .testing:
            return FlowTheme.primary
        case .success:
            return FlowTheme.secondary
        case .failure:
            return .red.opacity(0.9)
        }
    }

    private var reachabilityForeground: Color {
        switch store.aiConfiguration.gatewayReachabilityHint {
        case .empty:
            return FlowTheme.neutral
        case .invalid:
            return .red.opacity(0.9)
        case .loopback:
            return FlowTheme.tertiary
        case .overlayNetwork:
            return FlowTheme.primary
        case .publicNetwork:
            return FlowTheme.secondary
        }
    }

    private var connectionBackground: Color {
        connectionForeground.opacity(0.08)
    }

    private var connectionLabel: String {
        switch store.aiConnectionState {
        case .idle:
            return "未测试"
        case .testing:
            return "测试中"
        case .success:
            return "已连通"
        case .failure:
            return "连接失败"
        }
    }
}

private struct CategoryManagementView: View {
    @EnvironmentObject private var store: ChronoFlowStore
    @State private var newName = ""
    @State private var selectedGroup: ActivityGroup = .work
    @State private var selectedPalette: ActivityPalette = .primary
    @State private var isShowingTaskVoiceAdd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                FlowCard(background: FlowTheme.primary.opacity(0.08)) {
                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("优先使用语音添加")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)
                            Text("例如：创建一个新的英语阅读任务，归到学习。")
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)
                        }

                        Spacer()

                        Button {
                            isShowingTaskVoiceAdd = true
                        } label: {
                            Circle()
                                .fill(FlowTheme.gradient)
                                .frame(width: 68, height: 68)
                                .overlay(
                                    Image(systemName: "mic.fill")
                                        .font(.title2.weight(.bold))
                                        .foregroundStyle(.white)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                FlowCard {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("手动新增")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(FlowTheme.text)

                        TextField("例如：客户沟通、模型调试、写作冲刺", text: $newName)
                            .textFieldStyle(.roundedBorder)

                        Picker("分类组", selection: $selectedGroup) {
                            ForEach(ActivityGroup.allCases) { group in
                                Text(group.rawValue).tag(group)
                            }
                        }
                        .pickerStyle(.segmented)

                        Picker("颜色", selection: $selectedPalette) {
                            ForEach(ActivityPalette.allCases) { palette in
                                Text(palette.id.capitalized).tag(palette)
                            }
                        }
                        .pickerStyle(.segmented)

                        Button("加入任务目录") {
                            store.addCustomCategory(
                                name: newName,
                                group: selectedGroup,
                                palette: selectedPalette
                            )
                            newName = ""
                        }
                        .buttonStyle(PrimaryCapsuleButtonStyle())
                    }
                }

                ForEach(ActivityGroup.allCases) { group in
                    let groupItems = store.allCategories().filter { $0.group == group }

                    if groupItems.isEmpty == false {
                        FlowCard(background: FlowTheme.surfaceLow) {
                            VStack(alignment: .leading, spacing: 14) {
                                Text(group.rawValue)
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(group.tintColor)

                                ForEach(groupItems) { category in
                                    HStack(spacing: 12) {
                                        TagChip(
                                            text: category.name,
                                            foreground: category.palette.color,
                                            background: category.palette.background
                                        )

                                        Spacer()

                                        Button {
                                            store.deleteCategory(category)
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundStyle(.red.opacity(0.8))
                                                .padding(10)
                                                .background(Color.red.opacity(0.08))
                                                .clipShape(Circle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("删除 \(category.name)")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
        .background(FlowTheme.background.ignoresSafeArea())
        .navigationTitle("任务与分类")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isShowingTaskVoiceAdd) {
            TaskVoiceAddSheet()
                .environmentObject(store)
                .presentationDetents([.height(360)])
                .presentationBackground(.clear)
                .presentationDragIndicator(.hidden)
        }
    }
}

private struct TaskVoiceAddSheet: View {
    @EnvironmentObject private var store: ChronoFlowStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var speech = VoiceCaptureService()
    @State private var isSubmitting = false
    @State private var submitError: String?
    private let transcription = AITranscriptionClient()

    var body: some View {
        ZStack {
            Color.clear

            FloatingCapturePanel {
                Button {
                    Task {
                        guard isSubmitting == false else { return }
                        submitError = nil
                        await speech.toggleRecording()
                    }
                } label: {
                    Circle()
                        .fill(
                            speech.isRecording
                            ? LinearGradient(colors: [FlowTheme.secondary, FlowTheme.secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
                            : FlowTheme.gradient
                        )
                        .frame(width: 112, height: 112)
                        .overlay(
                            Image(systemName: microphoneSymbol)
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(.white)
                        )
                        .shadow(color: FlowTheme.primary.opacity(0.18), radius: 20, y: 12)
                }
                .buttonStyle(.plain)
                .disabled(isSubmitting)
            } content: {
                VStack(spacing: 14) {
                    Text("直接说出任务名，或说“创建一个新的英语阅读任务，归到学习”。")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(FlowTheme.text)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    Text(recordingStatusLine)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(speech.isRecording ? FlowTheme.secondary : FlowTheme.secondaryText)
                        .frame(maxWidth: .infinity)

                    Text(durationLine)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(FlowTheme.secondaryText)

                    if let error = speech.errorMessage ?? submitError {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red.opacity(0.8))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if isSubmitting {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(FlowTheme.primary)
                            Text("正在整理任务分类...")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(FlowTheme.secondaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Spacer(minLength: 0)

                    HStack(spacing: 12) {
                        Button {
                            speech.discardCapture()
                            dismiss()
                        } label: {
                            Label("取消", systemImage: "xmark")
                        }
                        .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.secondaryText))
                        .disabled(isSubmitting)

                        Button {
                            submitError = nil
                            Task {
                                await speech.restartRecording()
                            }
                        } label: {
                            Label("重录", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.primary))
                        .disabled(isSubmitting)

                        Button {
                            submitError = nil
                            isSubmitting = true

                            Task {
                                do {
                                    let audioURL = try speech.finalizeCapture()
                                    if store.aiConfiguration.usesGemini {
                                        _ = try await store.addCategoryFromPreferredAI(audioURL: audioURL)
                                    } else {
                                        let transcriptionResult = try await transcription.transcribeAudio(
                                            fileURL: audioURL,
                                            configuration: store.aiConfiguration,
                                            token: store.gatewayTokenDraft
                                        )
                                        _ = try await store.addCategoryFromPreferredAI(transcriptionResult.text)
                                    }
                                    speech.releaseTemporaryFile()
                                    dismiss()
                                } catch {
                                    submitError = error.localizedDescription
                                }
                                isSubmitting = false
                            }
                        } label: {
                            Label("确认", systemImage: "checkmark")
                        }
                        .buttonStyle(PrimaryCapsuleButtonStyle())
                        .disabled(speech.hasRecording == false || isSubmitting)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .onDisappear {
            speech.discardCapture()
        }
    }

    private var microphoneSymbol: String {
        if speech.isRecording {
            return "pause.fill"
        }
        return speech.hasRecording ? "mic.badge.plus" : "mic.fill"
    }

    private var recordingStatusLine: String {
        if speech.isRecording {
            return "正在录音，再按一下暂停"
        }
        if speech.hasRecording {
            return "已暂停，再按一下继续，或直接点确认"
        }
        return "点一下开始录音"
    }

    private var durationLine: String {
        let totalSeconds = Int(speech.durationSeconds.rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
