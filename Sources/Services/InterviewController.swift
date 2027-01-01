import AppKit
import Foundation
import SwiftUI

@MainActor
final class InterviewController: ObservableObject {
    @Published var config: AppConfig
    @Published var secrets: SecretSnapshot

    @Published var isListening: Bool = false
    @Published var systemAudioLevel: Float = 0
    @Published var micAudioLevel: Float = 0
    @Published var asrStatus: PipelineStatus = .idle
    @Published var statusBanner: String = "就绪 · ⌥⇧L 开始监听 · ⌥⇧A 触发快慢双答 · ⌥⇧S 截屏解题 · ⌥⇧H 老板键隐身"

    @Published var utterances: [TranscriptUtterance] = []
    @Published var liveInterviewerDraft: String = ""
    @Published var liveCandidateDraft: String = ""
    @Published var manualInput: String = ""

    @Published var turns: [InterviewTurn] = []
    @Published var activeTurnId: UUID?

    @Published var isCompactMode: Bool = true
    @Published var isStealthMode: Bool = true
    @Published var isClickThrough: Bool = false
    @Published var hudOpacity: Double = 0.92
    @Published var showSettings: Bool = false

    var onWindowStyleChanged: (() -> Void)?
    var onTogglePanelVisibility: (() -> Void)?

    private let audioEngine = DualAudioCaptureEngine()
    private var interviewerASR: StreamingASRSession?
    private var candidateASR: StreamingASRSession?

    private var fastTask: Task<Void, Never>?
    private var deepTask: Task<Void, Never>?
    private var demoTask: Task<Void, Never>?
    private var lastAutoTriggerText: String = ""

    var activeTurn: InterviewTurn? {
        if let id = activeTurnId, let found = turns.first(where: { $0.id == id }) {
            return found
        }
        return turns.first
    }

    var latestQuestionCandidate: String {
        let manual = manualInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !manual.isEmpty { return manual }
        if !liveInterviewerDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return liveInterviewerDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let recentInterviewer = utterances.last(where: { $0.track == .interviewer }) {
            return recentInterviewer.text
        }
        if !liveCandidateDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return liveCandidateDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return utterances.last?.text ?? ""
    }

    init() {
        let loadedConfig = ConfigManager.shared.loadConfig()
        let loadedSecrets = KeychainStore.shared.loadSnapshot()
        self.config = loadedConfig
        self.secrets = loadedSecrets
        self.isCompactMode = loadedConfig.compactModeDefault
        self.isStealthMode = loadedConfig.stealthModeEnabled
        self.hudOpacity = loadedConfig.hudOpacity

        wireAudioEngine()
        wireGlobalHotkeys()
    }

    private func wireAudioEngine() {
        audioEngine.onFrame = { [weak self] frame in
            guard let self else { return }
            if frame.track == .interviewer {
                self.interviewerASR?.feed(frame: frame)
            } else if frame.track == .candidate {
                self.candidateASR?.feed(frame: frame)
            }
            Task { @MainActor in
                if frame.track == .interviewer {
                    self.systemAudioLevel = self.systemAudioLevel * 0.55 + frame.rmsLevel * 0.45
                } else if frame.track == .candidate {
                    self.micAudioLevel = self.micAudioLevel * 0.55 + frame.rmsLevel * 0.45
                }
            }
        }

        audioEngine.onStatusMessage = { [weak self] msg in
            Task { @MainActor in
                self?.statusBanner = msg
            }
        }

        audioEngine.onWarning = { [weak self] msg in
            Task { @MainActor in
                self?.statusBanner = "⚠️ \(msg)"
            }
        }
    }

    private func wireGlobalHotkeys() {
        GlobalHotkeyManager.shared.onAction = { [weak self] action in
            guard let self else { return }
            switch action {
            case .toggleVisibility:
                self.onTogglePanelVisibility?()
            case .triggerAnswer:
                self.triggerDualAnswer()
            case .toggleListening:
                self.toggleListening()
            case .screenshotSolve:
                self.triggerScreenshotSolve()
            }
        }
        GlobalHotkeyManager.shared.registerDefaults()
    }

    // MARK: - Settings & Window Controls

    func saveSettings(newConfig: AppConfig, newSecrets: SecretSnapshot) {
        self.config = newConfig
        self.secrets = newSecrets
        self.isStealthMode = newConfig.stealthModeEnabled
        self.hudOpacity = newConfig.hudOpacity
        ConfigManager.shared.saveConfig(newConfig)
        KeychainStore.shared.saveSnapshot(newSecrets)
        onWindowStyleChanged?()
        statusBanner = "设置已加密保存至 macOS 钥匙串与本地配置"
    }

    func toggleStealthMode() {
        isStealthMode.toggle()
        config.stealthModeEnabled = isStealthMode
        ConfigManager.shared.saveConfig(config)
        onWindowStyleChanged?()
        statusBanner = isStealthMode ? "隐身保护已开启：屏幕共享/录屏不可见" : "隐身保护已关闭（当前窗口可被录屏捕获）"
    }

    func toggleCompactMode() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            isCompactMode.toggle()
        }
        config.compactModeDefault = isCompactMode
        ConfigManager.shared.saveConfig(config)
        onWindowStyleChanged?()
    }

    func setOpacity(_ value: Double) {
        hudOpacity = max(0.52, min(1.0, value))
        config.hudOpacity = hudOpacity
        ConfigManager.shared.saveConfig(config)
        onWindowStyleChanged?()
    }

    func toggleClickThrough() {
        isClickThrough.toggle()
        onWindowStyleChanged?()
        statusBanner = isClickThrough ? "已开启鼠标穿透（按 ⌥⇧H 或菜单栏取消）" : "已恢复鼠标交互"
    }

    // MARK: - Dual-Track Audio + Persistent Streaming ASR

    func toggleListening() {
        if isListening {
            stopListening()
        } else {
            Task { await startListening() }
        }
    }

    func startListening() async {
        guard !isListening else { return }
        asrStatus = .connecting
        statusBanner = "正在初始化双轨音频与 \(config.asrProvider.badgeText) 长连接..."

        do {
            if config.audioSourceMode == .dualTrack || config.audioSourceMode == .systemOnly {
                let s = StreamingASRFactory.createSession(track: .interviewer, config: config, secrets: secrets)
                wireASRSession(s)
                try await s.start()
                interviewerASR = s
            }
            if config.audioSourceMode == .dualTrack || config.audioSourceMode == .micOnly {
                let s = StreamingASRFactory.createSession(track: .candidate, config: config, secrets: secrets)
                wireASRSession(s)
                try await s.start()
                candidateASR = s
            }

            try await audioEngine.start(mode: config.audioSourceMode)
            isListening = true
            asrStatus = .listening
        } catch {
            stopListening()
            asrStatus = .error(error.localizedDescription)
            statusBanner = "启动失败：\(error.localizedDescription)"
        }
    }

    func stopListening() {
        audioEngine.stop()
        interviewerASR?.stop()
        candidateASR?.stop()
        interviewerASR = nil
        candidateASR = nil
        isListening = false
        systemAudioLevel = 0
        micAudioLevel = 0
        if case .error = asrStatus {
            // keep error status visible
        } else {
            asrStatus = .idle
        }
        statusBanner = "已停止监听"
    }

    private func wireASRSession(_ session: StreamingASRSession) {
        session.onEvent = { [weak self] event in
            Task { @MainActor in
                self?.handleASREvent(event)
            }
        }
        session.onError = { [weak self] message in
            Task { @MainActor in
                self?.statusBanner = "⚠️ \(message)"
            }
        }
    }

    private func handleASREvent(_ event: ASRTranscriptEvent) {
        let text = event.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        if event.isFinal {
            if event.track == .interviewer {
                liveInterviewerDraft = ""
            } else if event.track == .candidate {
                liveCandidateDraft = ""
            }
            let isQ = event.track == .interviewer && QuestionHeuristics.isLikelyQuestion(text)
            let utterance = TranscriptUtterance(
                track: event.track,
                text: text,
                isFinal: true,
                isCandidateQuestion: isQ
            )
            utterances.append(utterance)
            if utterances.count > 120 {
                utterances.removeFirst(utterances.count - 120)
            }

            if config.autoTriggerOnSilence && isQ && text != lastAutoTriggerText {
                lastAutoTriggerText = text
                triggerDualAnswer(explicitQuestion: text)
            }
        } else {
            if event.track == .interviewer {
                liveInterviewerDraft = text
            } else if event.track == .candidate {
                liveCandidateDraft = text
            }
        }
    }

    // MARK: - Parallel Streaming Fast + Deep Dual-Layer Answer

    func triggerDualAnswer(explicitQuestion: String? = nil, fastOnly: Bool = false) {
        let question = (explicitQuestion ?? latestQuestionCandidate).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else {
            statusBanner = "还没有收到问题内容，可先开始监听、手动输入或点「体验演示」"
            return
        }

        if explicitQuestion == nil && !manualInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            utterances.append(TranscriptUtterance(track: .manual, text: question, isFinal: true, isCandidateQuestion: true))
            manualInput = ""
        }

        fastTask?.cancel()
        deepTask?.cancel()
        demoTask?.cancel()

        let turn = InterviewTurn(
            question: question,
            fastStatus: .thinking,
            deepStatus: fastOnly ? .idle : .thinking
        )
        turns.insert(turn, at: 0)
        activeTurnId = turn.id
        onWindowStyleChanged?()

        let conversationHistory = buildMemoryContext()
        let currentConfig = config
        let currentSecrets = secrets

        // 1. Streaming Fast Teleprompter Card
        fastTask = Task {
            let docs = currentConfig.fastAnswerMode == .context
                ? ContextAndCodeSearch.shared.loadDocuments(paths: currentConfig.contextDocumentPaths, maxChars: 10_000).text
                : ""

            let sysPrompt = """
            你是候选人实时面试「极速提词卡」引擎。输出必须适合候选人眼睛一扫就能自然口述，绝不写长篇大论。
            严格按下面格式输出（不要多余客套和元话术）：
            **核心结论**：<1句直接切中要害的第一人称结论>
            - <关键词要点1，短促自然>
            - <关键词要点2，可带一个具体指标或项目事实>
            - <关键词要点3，收尾或权衡点>
            """

            var userContent = ""
            if !conversationHistory.isEmpty {
                userContent += "【本场面试前情记忆】\n\(conversationHistory)\n\n"
            }
            if !docs.isEmpty {
                userContent += "【简历/JD 浅层资料】\n\(docs)\n\n"
            }
            userContent += "【面试官当前问题】\n\(question)"

            do {
                _ = try await LLMClient.shared.streamCompletion(
                    endpoint: currentConfig.fastModel,
                    apiKey: currentSecrets.fastModelApiKey,
                    messages: [
                        ChatMessage(role: "system", text: sysPrompt),
                        ChatMessage(role: "user", text: userContent)
                    ],
                    temperature: 0.25,
                    maxTokens: 280,
                    onFirstToken: { ms in
                        Task { @MainActor in
                            self.updateTurn(id: turn.id) {
                                $0.fastLatencyMs = ms
                                $0.fastStatus = .streaming
                            }
                        }
                    },
                    onDelta: { delta in
                        Task { @MainActor in
                            self.updateTurn(id: turn.id) {
                                $0.fastAnswer += delta
                            }
                        }
                    }
                )
                self.updateTurn(id: turn.id) { $0.fastStatus = .ready }
            } catch is CancellationError {
                return
            } catch {
                self.updateTurn(id: turn.id) {
                    $0.fastStatus = .error(error.localizedDescription)
                    if $0.fastAnswer.isEmpty {
                        $0.fastAnswer = "⚠️ 快答失败：\(error.localizedDescription)"
                    }
                }
            }
        }

        // 2. Parallel Streaming Deep Answer + Real Codebase/PDF Retrieval
        if !fastOnly {
            deepTask = Task {
                let retrieval = await ContextAndCodeSearch.shared.retrieveForDeepAnswer(
                    question: question,
                    mode: currentConfig.deepAnswerMode,
                    documentPaths: currentConfig.contextDocumentPaths,
                    workspacePath: currentConfig.codeWorkspacePath
                )

                self.updateTurn(id: turn.id) { $0.trace = retrieval.trace }

                let sysPrompt = """
                你是资深技术面试深度精读副驾。你会结合候选人的简历、项目文档、代码仓库检索结果和本场前情对话，生成结构清晰、专业且可口述的深度回答。
                使用规范 Markdown 输出，包含：
                1. **回答主线与原理拆解**（清晰分段与加粗关键术语）
                2. **结合自身项目/代码的落地细节**（严禁编造资料中不存在的细节；若无匹配项目则给通用高分范式）
                3. **高频追问预判**（2条面试官可能紧接着追问的问题及应对思路）
                """

                var userContent = ""
                if !conversationHistory.isEmpty {
                    userContent += "【本场面试多轮记忆】\n\(conversationHistory)\n\n"
                }
                if !retrieval.contextText.isEmpty {
                    userContent += "\(retrieval.contextText)\n\n"
                }
                userContent += "【面试官当前问题】\n\(question)"

                do {
                    _ = try await LLMClient.shared.streamCompletion(
                        endpoint: currentConfig.deepModel,
                        apiKey: currentSecrets.deepModelApiKey.isEmpty ? currentSecrets.fastModelApiKey : currentSecrets.deepModelApiKey,
                        messages: [
                            ChatMessage(role: "system", text: sysPrompt),
                            ChatMessage(role: "user", text: userContent)
                        ],
                        temperature: 0.25,
                        maxTokens: 2000,
                        onFirstToken: { ms in
                            Task { @MainActor in
                                self.updateTurn(id: turn.id) {
                                    $0.deepLatencyMs = ms
                                    $0.deepStatus = .streaming
                                }
                            }
                        },
                        onDelta: { delta in
                            Task { @MainActor in
                                self.updateTurn(id: turn.id) {
                                    $0.deepAnswer += delta
                                }
                            }
                        }
                    )
                    self.updateTurn(id: turn.id) { $0.deepStatus = .ready }
                } catch is CancellationError {
                    return
                } catch {
                    self.updateTurn(id: turn.id) {
                        $0.deepStatus = .error(error.localizedDescription)
                        if $0.deepAnswer.isEmpty {
                            $0.deepAnswer = "⚠️ 深答失败：\(error.localizedDescription)"
                        }
                    }
                }
            }
        }
    }

    // MARK: - Screenshot to Vision Solve (macOS native screencapture)

    func triggerScreenshotSolve() {
        statusBanner = "请框选屏幕上的算法题或架构图（ESC 取消）..."
        Task {
            let tmpPath = NSTemporaryDirectory() + "interview-shot-\(UUID().uuidString).png"
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            proc.arguments = ["-i", "-x", tmpPath]

            do {
                try proc.run()
                proc.waitUntilExit()
            } catch {
                statusBanner = "截屏启动失败：\(error.localizedDescription)"
                return
            }

            defer { try? FileManager.default.removeItem(atPath: tmpPath) }
            guard FileManager.default.fileExists(atPath: tmpPath),
                  let imageData = try? Data(contentsOf: URL(fileURLWithPath: tmpPath)),
                  !imageData.isEmpty else {
                statusBanner = "已取消截屏解题"
                return
            }

            let base64 = imageData.base64EncodedString()
            let turn = InterviewTurn(
                question: "📸 截屏题目解析（多模态视觉）",
                fastStatus: .idle,
                deepStatus: .thinking,
                trace: [AgentTraceStep(icon: "camera.viewfinder", title: "已捕获屏幕选区", detail: "\(imageData.count / 1024) KB PNG → 视觉模型解析")],
                isVisionSolve: true
            )
            turns.insert(turn, at: 0)
            activeTurnId = turn.id
            onWindowStyleChanged?()

            let visionKey = secrets.visionModelApiKey.isEmpty ? secrets.deepModelApiKey : secrets.visionModelApiKey
            let sysPrompt = """
            你是算法与系统设计面试视觉解题助手。请直接解析图片中的题目、报错或架构图，用清晰的 Markdown 输出：
            1. **核心思路（一句话秒懂）**
            2. **边界条件与复杂度（时间/空间）**
            3. **高质量核心代码实现**（带简洁关键注释）
            """

            do {
                _ = try await LLMClient.shared.streamCompletion(
                    endpoint: config.visionModel,
                    apiKey: visionKey,
                    messages: [
                        ChatMessage(role: "system", text: sysPrompt),
                        ChatMessage(role: "user", text: "请解析这张面试屏幕截图并给出最优解：", imageBase64PNG: base64)
                    ],
                    temperature: 0.15,
                    maxTokens: 2200,
                    onFirstToken: { ms in
                        Task { @MainActor in
                            self.updateTurn(id: turn.id) {
                                $0.deepLatencyMs = ms
                                $0.deepStatus = .streaming
                            }
                        }
                    },
                    onDelta: { delta in
                        Task { @MainActor in
                            self.updateTurn(id: turn.id) { $0.deepAnswer += delta }
                        }
                    }
                )
                self.updateTurn(id: turn.id) { $0.deepStatus = .ready }
                statusBanner = "截屏视觉解析完成"
            } catch {
                self.updateTurn(id: turn.id) {
                    $0.deepStatus = .error(error.localizedDescription)
                    $0.deepAnswer = "⚠️ 视觉解析失败：\(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Interactive Local Preview Demo (Zero API Key Required!)

    func runInteractiveDemo() {
        demoTask?.cancel()
        fastTask?.cancel()
        deepTask?.cancel()

        statusBanner = "🎬 演示模式：正在模拟双轨实时字幕 + 流式提词卡 + 代码库内容检索..."

        demoTask = Task {
            let demoQ = "我看你简历里做过校园网多设备防互挤和高并发排班，说说你们后端怎么处理并发写冲突和重试幂等？"
            liveInterviewerDraft = ""
            for ch in demoQ {
                try? await Task.sleep(nanoseconds: 18_000_000)
                if Task.isCancelled { return }
                liveInterviewerDraft.append(ch)
                systemAudioLevel = Float.random(in: 0.32...0.86)
            }
            systemAudioLevel = 0
            liveInterviewerDraft = ""

            utterances.append(TranscriptUtterance(
                track: .interviewer,
                text: demoQ,
                isFinal: true,
                isCandidateQuestion: true
            ))

            let turn = InterviewTurn(
                question: demoQ,
                fastStatus: .streaming,
                deepStatus: .thinking,
                fastLatencyMs: 310,
                trace: [
                    AgentTraceStep(icon: "doc.text.fill", title: "已加载参考资料", detail: "个人简历.pdf · 后端架构复盘.md"),
                    AgentTraceStep(icon: "magnifyingglass", title: "内容全文检索", detail: "关键词：transaction, lock, retry, idempotent"),
                    AgentTraceStep(icon: "chevron.left.forwardslash.chevron.right", title: "命中 3 个高相关源码文件", detail: "ScheduleConfirmService.java · AnalysisRunCoordinator.java · V4__idempotency_key.sql")
                ]
            )
            turns.insert(turn, at: 0)
            activeTurnId = turn.id
            onWindowStyleChanged?()

            let fastDemo = """
            **核心结论**：我们采用「数据库唯一约束兜底 + 状态机乐观锁 + 请求幂等键」三层防线来保证并发写安全和重试不重复。
            - **写冲突控制**：核心排班确认走 `UPDATE ... WHERE status = 'DRAFT' AND version = ?`，避免重锁拖慢吞吐
            - **幂等设计**：客户端每次提交带 `Idempotency-Key`，后端落库唯一索引 + Redis 短缓存去重
            - **重试隔离**：异步任务区分可重试网络超时与业务终态错误，指数退避并设最大重试阈值
            """

            let deepDemo = """
            ### 1. 并发写冲突的工程解法
            在排班两段式「草稿 → 终审确认」以及异步分析任务调度中，直接上全局分布式锁粒度过粗，我们按冲突概率分层处理：
            - **高频低冲突更新**：采用 **CAS 乐观锁**（`version` 字段 + 状态前置条件），更新影响行数为 `0` 时快速返回冲突提示或重新拉取最新快照。
            - **核心状态切换**：在 PostgreSQL 事务内配合 `SELECT ... FOR UPDATE SKIP LOCKED` 抢占待执行任务，天然防止多实例重复消费。

            ### 2. 重试与幂等实现细节
            ```sql
            -- 利用联合唯一索引兜底，防止网络超时重试产生脏数据
            CREATE UNIQUE INDEX uk_schedule_confirm_req
            ON schedule_operations (semester_id, week_no, idempotency_key);
            ```
            - 接口层在 Redis 中以 `SET NX EX 300` 记录处理中状态；即使缓存抖动失效，底层唯一索引依然能保证强一致。

            ### 3. 面试官大概率会接着追问
            1. **如果业务执行成功但写 Redis 状态前宕机了怎么办？** → 强调以数据库事务内的幂等记录表作为最终事实源（Source of Truth），Redis 只做加速挡板。
            2. **乐观锁在高争抢热点下频繁失败如何降级？** → 热点行可切分为分段锁 / 队列串行化，或改用带超时释放的分布式细粒度锁。
            """

            // Stream Fast & Deep in parallel!
            async let streamFast: Void = {
                for chunk in fastDemo.chunked(size: 6) {
                    try? await Task.sleep(nanoseconds: 22_000_000)
                    if Task.isCancelled { return }
                    await MainActor.run {
                        self.updateTurn(id: turn.id) { $0.fastAnswer += chunk }
                    }
                }
                await MainActor.run {
                    self.updateTurn(id: turn.id) { $0.fastStatus = .ready }
                }
            }()

            async let streamDeep: Void = {
                try? await Task.sleep(nanoseconds: 360_000_000)
                await MainActor.run {
                    self.updateTurn(id: turn.id) {
                        $0.deepLatencyMs = 680
                        $0.deepStatus = .streaming
                    }
                }
                for chunk in deepDemo.chunked(size: 10) {
                    try? await Task.sleep(nanoseconds: 18_000_000)
                    if Task.isCancelled { return }
                    await MainActor.run {
                        self.updateTurn(id: turn.id) { $0.deepAnswer += chunk }
                    }
                }
                await MainActor.run {
                    self.updateTurn(id: turn.id) { $0.deepStatus = .ready }
                }
            }()

            _ = await (streamFast, streamDeep)
            statusBanner = "演示完成！你可以切换「工作台 / 紧凑 HUD」、测试「隐身保护」或打开「设置」接入真实 API"
        }
    }

    // MARK: - Review Export & Reset

    func exportReviewMarkdown() {
        let panel = NSSavePanel()
        panel.title = "导出面试复盘笔记 (Markdown)"
        panel.nameFieldStringValue = "面试复盘-\(Self.dateStamp()).md"
        panel.allowedContentTypes = [.plainText]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        var md = "# 技术面试复盘记录\n\n导出时间：\(Date().formatted())\n\n"
        md += "## 一、问答要点记录\n\n"
        for (idx, turn) in turns.reversed().enumerated() {
            md += "### Q\(idx + 1): \(turn.question)\n\n"
            if !turn.fastAnswer.isEmpty {
                md += "#### 极速提词要点\n\(turn.fastAnswer)\n\n"
            }
            if !turn.deepAnswer.isEmpty {
                md += "#### 深度精读回答\n\(turn.deepAnswer)\n\n"
            }
            md += "---\n\n"
        }
        md += "## 二、双轨完整逐字稿\n\n"
        for u in utterances {
            md += "- **[\(u.track.label)]** (\(u.timestamp.formatted(date: .omitted, time: .standard)))：\(u.text)\n"
        }

        do {
            try md.write(to: url, atomically: true, encoding: .utf8)
            statusBanner = "已导出复盘笔记：\(url.lastPathComponent)"
        } catch {
            statusBanner = "导出失败：\(error.localizedDescription)"
        }
    }

    func resetSession() {
        fastTask?.cancel()
        deepTask?.cancel()
        demoTask?.cancel()
        utterances.removeAll()
        turns.removeAll()
        activeTurnId = nil
        liveInterviewerDraft = ""
        liveCandidateDraft = ""
        manualInput = ""
        lastAutoTriggerText = ""
        statusBanner = "已清空本场会话"
        onWindowStyleChanged?()
    }

    private func buildMemoryContext() -> String {
        guard config.keepConversationMemory else { return "" }
        var lines: [String] = []
        let recentTurns = turns.prefix(4).reversed()
        for t in recentTurns {
            let shortFast = String(t.fastAnswer.prefix(240)).replacingOccurrences(of: "\n", with: " ")
            lines.append("面试官曾问：\(t.question)\n参考要点：\(shortFast)")
        }
        let recentCandidate = utterances.filter { $0.track == .candidate }.suffix(3)
        for c in recentCandidate {
            lines.append("候选人刚才口述：\(c.text)")
        }
        return lines.joined(separator: "\n")
    }

    private func updateTurn(id: UUID, mutate: (inout InterviewTurn) -> Void) {
        guard let idx = turns.firstIndex(where: { $0.id == id }) else { return }
        mutate(&turns[idx])
    }

    private static func dateStamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmm"
        return f.string(from: Date())
    }
}

private extension String {
    func chunked(size: Int) -> [String] {
        var result: [String] = []
        var idx = startIndex
        while idx < endIndex {
            let next = index(idx, offsetBy: size, limitedBy: endIndex) ?? endIndex
            result.append(String(self[idx..<next]))
            idx = next
        }
        return result
    }
}
