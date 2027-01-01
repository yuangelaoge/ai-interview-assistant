import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var controller: InterviewController
    let onClose: () -> Void

    enum Tab: String, CaseIterable, Identifiable {
        case audio = "音频与权限"
        case asr = "流式语音引擎"
        case models = "问答与视觉模型"
        case context = "简历与代码库"
        case stealth = "隐身与快捷键"

        var id: String { rawValue }
        var icon: String {
            switch self {
            case .audio: return "waveform.badge.mic"
            case .asr: return "ear.and.waveform"
            case .models: return "cpu"
            case .context: return "doc.text.magnifyingglass"
            case .stealth: return "eye.slash"
            }
        }
    }

    @State private var selectedTab: Tab = .asr
    @State private var draftConfig: AppConfig = AppConfig()
    @State private var draftSecrets: SecretSnapshot = SecretSnapshot()
    @State private var testStatusMessage: String = ""
    @State private var isTestingModel: Bool = false

    var body: some View {
        HStack(spacing: 0) {
            // Left Sidebar
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(HUDTheme.accentMint)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("AI 面试助手 v2")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("macOS 原生重构版")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 18)
                .padding(.bottom, 12)

                ForEach(Tab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tab.icon)
                                .frame(width: 18)
                            Text(tab.rawValue)
                                .font(.system(size: 12.5, weight: selectedTab == tab ? .semibold : .regular))
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7.5)
                        .background(
                            selectedTab == tab ? HUDTheme.accentMint.opacity(0.18) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .foregroundStyle(selectedTab == tab ? HUDTheme.accentMint : .primary)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                HStack(spacing: 5) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(HUDTheme.accentMint)
                    Text("所有密钥加密存至\nmacOS 系统钥匙串")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            }
            .padding(12)
            .frame(width: 188)
            .background(Color.black.opacity(0.24))

            Divider()

            // Right Detail Area
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch selectedTab {
                        case .audio: audioTab
                        case .asr: asrTab
                        case .models: modelsTab
                        case .context: contextTab
                        case .stealth: stealthTab
                        }
                    }
                    .padding(22)
                }

                Divider()

                HStack {
                    if !testStatusMessage.isEmpty {
                        Text(testStatusMessage)
                            .font(.system(size: 11.5))
                            .foregroundStyle(HUDTheme.accentMint)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button("取消") { onClose() }
                        .keyboardShortcut(.cancelAction)
                    Button("保存到钥匙串并应用") {
                        controller.saveSettings(newConfig: draftConfig, newSecrets: draftSecrets)
                        onClose()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(HUDTheme.accentMint)
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 760, height: 580)
        .preferredColorScheme(.dark)
        .onAppear {
            draftConfig = controller.config
            draftSecrets = controller.secrets
        }
    }

    // MARK: - Tabs

    private var audioTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("双轨原生音频采集（无需 BlackHole 虚拟声卡）", subtitle: "通过 macOS CoreAudio Process Tap 直采系统音轨（面试官），配合 AVAudioEngine 独立采集麦克风（我）。")

            Picker("采集模式", selection: $draftConfig.audioSourceMode) {
                ForEach(AudioCaptureSourceMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }

            HStack(spacing: 14) {
                AudioLevelBars(level: controller.systemAudioLevel, color: HUDTheme.accentMint, label: "系统内录实时电平")
                AudioLevelBars(level: controller.micAudioLevel, color: HUDTheme.accentIndigo, label: "麦克风实时电平")
                Spacer()
                Button(controller.isListening ? "停止测试" : "开启监听自检") {
                    controller.saveSettings(newConfig: draftConfig, newSecrets: draftSecrets)
                    controller.toggleListening()
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))

            Toggle("面试官停顿自动触发快慢双答（VAD 自动收题）", isOn: $draftConfig.autoTriggerOnSilence)

            HStack(spacing: 10) {
                Button("打开系统麦克风权限") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
                }
                Button("打开系统音频/录屏权限") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
                }
                Button("打开语音识别权限") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition")!)
                }
            }
            .font(.system(size: 11.5))
        }
    }

    private var asrTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("真·长连接流式语音识别引擎", subtitle: "告别旧版 1 秒硬切片与离线轮询，全部采用持续流式通道，边说边出字。")

            Picker("语音识别引擎", selection: $draftConfig.asrProvider) {
                ForEach(ASRProviderType.allCases) { p in
                    Text(p.displayName).tag(p)
                }
            }

            Text(draftConfig.asrProvider.summary)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(HUDTheme.accentMint.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

            switch draftConfig.asrProvider {
            case .appleOnDevice:
                Picker("识别语言", selection: $draftConfig.appleSpeechLocale) {
                    Text("简体中文 (zh-CN)").tag("zh-CN")
                    Text("English (en-US)").tag("en-US")
                }
                Text("提示：无需填写任何 API Key，首次启动监听时会请求系统语音识别授权。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

            case .volcengineSaucV3:
                labeledField("WebSocket URL", text: $draftConfig.volcengineSauc.endpoint)
                labeledSecureField("X-Api-Key（新版控制台）", text: $draftSecrets.volcengineApiKey)
                labeledField("Resource ID", text: $draftConfig.volcengineSauc.resourceId)
                labeledField("模型名", text: $draftConfig.volcengineSauc.modelName)
                Toggle("开启双向流式句尾大模型二次精修 (enable_nonstream)", isOn: $draftConfig.volcengineSauc.enableNonstreamRefinement)
                DisclosureGroup("旧版控制台 App Key / Access Key（二选一）") {
                    VStack(spacing: 8) {
                        labeledField("App Key", text: $draftSecrets.volcengineAppKey)
                        labeledSecureField("Access Key", text: $draftSecrets.volcengineAccessKey)
                    }
                    .padding(.top, 6)
                }

            case .aliyunFunASR:
                labeledField("WebSocket URL", text: $draftConfig.aliyunFunASR.endpoint)
                labeledSecureField("百炼 DashScope API Key", text: $draftSecrets.aliyunApiKey)
                labeledField("模型名（如 fun-asr-realtime / paraformer-realtime-v2）", text: $draftConfig.aliyunFunASR.model)

            case .openAIRealtime:
                labeledField("Realtime WebSocket URL", text: $draftConfig.openAIASR.endpoint)
                labeledSecureField("OpenAI API Key", text: $draftSecrets.openAIAsrApiKey)
                labeledField("转写模型（如 gpt-4o-transcribe）", text: $draftConfig.openAIASR.model)
                labeledField("语言代码（zh / en）", text: $draftConfig.openAIASR.language)
            }

            labeledField("专业术语热词表（逗号分隔，提升技术词准确率）", text: $draftConfig.customHotwords)
        }
    }

    private var modelsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("快慢双流式回答 & 截屏视觉模型", subtitle: "快答与深答均采用 SSE 全流式并行生成，支持一键套用主流厂商预设。")

            // Quick Presets Row
            VStack(alignment: .leading, spacing: 6) {
                Text("一键套用厂商预设（自动填充 Base URL 与推荐模型）")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                    ForEach(ModelPresets.all) { preset in
                        Button(preset.name) {
                            draftConfig.fastModel = ModelEndpointConfig(baseURL: preset.baseURL, model: preset.fastModel)
                            draftConfig.deepModel = ModelEndpointConfig(baseURL: preset.baseURL, model: preset.deepModel)
                            draftConfig.visionModel = ModelEndpointConfig(baseURL: preset.baseURL, model: preset.visionModel)
                            testStatusMessage = "已套用 \(preset.name) 预设，请填入 API Key 后点击测试"
                        }
                        .font(.system(size: 11.5))
                    }
                }
            }

            GroupBox("⚡ 快答模型（流式提词卡 · 优先低首字延迟）") {
                VStack(alignment: .leading, spacing: 8) {
                    labeledField("Base URL", text: $draftConfig.fastModel.baseURL)
                    labeledField("Model", text: $draftConfig.fastModel.model)
                    labeledSecureField("API Key", text: $draftSecrets.fastModelApiKey)
                    HStack {
                        Picker("快答模式", selection: $draftConfig.fastAnswerMode) {
                            ForEach(FastAnswerMode.allCases) { m in Text(m.displayName).tag(m) }
                        }
                        Spacer()
                        Button(isTestingModel ? "测速中..." : "测试快答连通性") {
                            runModelTest(endpoint: draftConfig.fastModel, key: draftSecrets.fastModelApiKey)
                        }
                        .disabled(isTestingModel)
                    }
                }
                .padding(6)
            }

            GroupBox("🧠 深答模型（流式深度精读 + 代码库分析）") {
                VStack(alignment: .leading, spacing: 8) {
                    labeledField("Base URL", text: $draftConfig.deepModel.baseURL)
                    labeledField("Model", text: $draftConfig.deepModel.model)
                    labeledSecureField("API Key（留空默认复用快答 Key）", text: $draftSecrets.deepModelApiKey)
                    HStack {
                        Picker("深答模式", selection: $draftConfig.deepAnswerMode) {
                            ForEach(DeepAnswerMode.allCases) { m in Text(m.displayName).tag(m) }
                        }
                        Spacer()
                        Button(isTestingModel ? "测速中..." : "测试深答连通性") {
                            let k = draftSecrets.deepModelApiKey.isEmpty ? draftSecrets.fastModelApiKey : draftSecrets.deepModelApiKey
                            runModelTest(endpoint: draftConfig.deepModel, key: k)
                        }
                        .disabled(isTestingModel)
                    }
                }
                .padding(6)
            }

            GroupBox("📸 截屏解题视觉模型（支持算法题/架构图识图）") {
                VStack(alignment: .leading, spacing: 8) {
                    labeledField("Base URL", text: $draftConfig.visionModel.baseURL)
                    labeledField("Vision Model", text: $draftConfig.visionModel.model)
                    labeledSecureField("API Key（留空默认复用深答 Key）", text: $draftSecrets.visionModelApiKey)
                }
                .padding(6)
            }

            Toggle("开启多轮追问会话记忆（自动串联上一轮问题与本人作答）", isOn: $draftConfig.keepConversationMemory)
        }
    }

    private var contextTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("个人简历 / JD / 多文档 & 代码仓库内容检索", subtitle: "原生支持 PDF 简历与多个 Markdown/TXT 文档；代码库模式支持全文内容检索而非仅猜文件名。")

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("参考文档列表（.pdf / .md / .txt）")
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                    Button("添加文档...") { pickDocuments() }
                }

                if draftConfig.contextDocumentPaths.isEmpty {
                    Text("尚未添加简历或项目复盘文档")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                } else {
                    ForEach(draftConfig.contextDocumentPaths, id: \.self) { path in
                        HStack {
                            Image(systemName: path.lowercased().hasSuffix(".pdf") ? "doc.richtext" : "doc.text")
                                .foregroundStyle(HUDTheme.accentMint)
                            Text(URL(fileURLWithPath: path).lastPathComponent)
                                .font(.system(size: 12))
                            Spacer()
                            Button {
                                draftConfig.contextDocumentPaths.removeAll { $0 == path }
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(HUDTheme.accentCoral)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("本地代码仓库目录（严格只读全文检索）")
                    .font(.system(size: 12.5, weight: .semibold))
                HStack {
                    TextField("选择你的核心项目源码根目录...", text: $draftConfig.codeWorkspacePath)
                        .textFieldStyle(.roundedBorder)
                    Button("选择文件夹...") { pickWorkspaceFolder() }
                }
            }
        }
    }

    private var stealthTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("防共享隐身与全局快捷键", subtitle: "专为 macOS 视频面试场景打造的防打扰特性。")

            Toggle("默认开启防录屏/防屏幕共享隐身（NSWindow.sharingType = .none）", isOn: $draftConfig.stealthModeEnabled)
            Toggle("默认启动为摄像头下方紧凑提词条", isOn: $draftConfig.compactModeDefault)

            VStack(alignment: .leading, spacing: 6) {
                Text("悬浮窗透明度：\(Int(draftConfig.hudOpacity * 100))%")
                    .font(.system(size: 12.5, weight: .semibold))
                Slider(value: $draftConfig.hudOpacity, in: 0.55...1.0)
            }

            GroupBox("全局快捷键一览（跨应用生效，无需辅助功能权限）") {
                VStack(alignment: .leading, spacing: 8) {
                    shortcutRow("⌥⇧H", "老板键：瞬间隐藏 / 呼出悬浮窗")
                    shortcutRow("⌥⇧L", "开始 / 停止双轨音频监听")
                    shortcutRow("⌥⇧A", "立即并行触发快答提词卡 + 深度精读")
                    shortcutRow("⌥⇧S", "一键框选截屏解题（多模态视觉解析）")
                }
                .padding(8)
            }
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    private func labeledField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("", text: text)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func labeledSecureField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
            SecureField("加密存储于 macOS Keychain", text: text)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func shortcutRow(_ keys: String, _ desc: String) -> some View {
        HStack {
            Text(keys)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundStyle(HUDTheme.accentMint)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(HUDTheme.accentMint.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
            Text(desc)
                .font(.system(size: 12))
            Spacer()
        }
    }

    private func runModelTest(endpoint: ModelEndpointConfig, key: String) {
        isTestingModel = true
        testStatusMessage = "正在测试 \(endpoint.model) 首字延迟..."
        Task {
            let res = await LLMClient.shared.testConnectivity(endpoint: endpoint, apiKey: key)
            isTestingModel = false
            testStatusMessage = res.ok ? "✅ \(res.message)" : "❌ \(res.message)"
        }
    }

    private func pickDocuments() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.pdf, .plainText, UTType(filenameExtension: "md") ?? .plainText]
        if panel.runModal() == .OK {
            for url in panel.urls where !draftConfig.contextDocumentPaths.contains(url.path) {
                draftConfig.contextDocumentPaths.append(url.path)
            }
        }
    }

    private func pickWorkspaceFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            draftConfig.codeWorkspacePath = url.path
        }
    }
}
