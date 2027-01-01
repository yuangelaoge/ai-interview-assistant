import AppKit
import SwiftUI

struct HUDMainView: View {
    @ObservedObject var controller: InterviewController
    @State private var showOpacityPopover = false
    @State private var showTraceDetails = false

    var body: some View {
        ZStack {
            VisualEffectGlass(material: .hudWindow, blendingMode: .behindWindow)
            HUDTheme.surfacePrimary.opacity(0.64)

            VStack(spacing: 0) {
                topCapsuleBar
                Divider().overlay(HUDTheme.borderHairline)

                if controller.isCompactMode {
                    compactBody
                } else {
                    workspaceBody
                }

                Divider().overlay(HUDTheme.borderHairline)
                bottomStatusStrip
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    controller.isStealthMode ? HUDTheme.accentMint.opacity(0.28) : HUDTheme.borderHairline,
                    lineWidth: 1
                )
        )
        .preferredColorScheme(.dark)
    }

    // MARK: - Top Draggable HUD Bar

    private var topCapsuleBar: some View {
        HStack(spacing: 8) {
            // Brand + Stealth Shield Badge
            HStack(spacing: 7) {
                Button {
                    controller.toggleStealthMode()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: controller.isStealthMode ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(controller.isStealthMode ? "隐身中" : "可见")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(controller.isStealthMode ? HUDTheme.accentMint : HUDTheme.accentAmber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(
                        (controller.isStealthMode ? HUDTheme.accentMint : HUDTheme.accentAmber).opacity(0.14),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule().stroke(
                            (controller.isStealthMode ? HUDTheme.accentMint : HUDTheme.accentAmber).opacity(0.35),
                            lineWidth: 0.7
                        )
                    )
                }
                .buttonStyle(.plain)
                .help("防录屏/防共享隐身开关（NSWindow.sharingType = .none）")

                // Live Dual-Track Meters
                AudioLevelBars(level: controller.systemAudioLevel, color: HUDTheme.accentMint, label: "系统")
                AudioLevelBars(level: controller.micAudioLevel, color: HUDTheme.accentIndigo, label: "麦克")
            }

            Spacer(minLength: 4)

            // Primary Action Pill Group
            HStack(spacing: 6) {
                Button {
                    controller.toggleListening()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: controller.isListening ? "stop.circle.fill" : "waveform.circle.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(controller.isListening ? "停止监听" : "开始监听")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundStyle(controller.isListening ? Color.white : Color(red: 0.04, green: 0.11, blue: 0.10))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(
                        controller.isListening ? HUDTheme.accentCoral : HUDTheme.accentMint,
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
                .help("启动/停止双轨音频与长连接流式转写 (⌥⇧L)")

                Button {
                    controller.triggerDualAnswer()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 11))
                        Text("快慢双答")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(HUDTheme.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5.5)
                    .background(HUDTheme.accentSky.opacity(0.24), in: Capsule())
                    .overlay(Capsule().stroke(HUDTheme.accentSky.opacity(0.45), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .help("并行流式触发极速提词卡 + 深度精读 (⌥⇧A)")

                Button {
                    controller.triggerScreenshotSolve()
                } label: {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(HUDTheme.textPrimary)
                        .frame(width: 28, height: 26)
                        .background(HUDTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help("一键框选截屏解题（算法/架构图多模态解析 ⌥⇧S）")

                Button {
                    controller.runInteractiveDemo()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10.5))
                        Text("演示")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(HUDTheme.accentAmber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(HUDTheme.accentAmber.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(HUDTheme.accentAmber.opacity(0.32), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .help("零配置体验流式双轨字幕、提词卡与代码检索动画效果")
            }

            // Utility Icons
            HStack(spacing: 5) {
                Button {
                    controller.toggleCompactMode()
                } label: {
                    Image(systemName: controller.isCompactMode ? "rectangle.expand.vertical" : "rectangle.compress.vertical")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(HUDTheme.textPrimary)
                        .frame(width: 26, height: 26)
                        .background(HUDTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help(controller.isCompactMode ? "展开完整备战/复盘工作台" : "收起为摄像头下方紧凑提词条")

                Button {
                    showOpacityPopover.toggle()
                } label: {
                    Image(systemName: "circle.lefthalf.filled")
                        .font(.system(size: 12))
                        .foregroundStyle(HUDTheme.textSecondary)
                        .frame(width: 26, height: 26)
                        .background(HUDTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help("调节悬浮窗透明度与鼠标穿透")
                .popover(isPresented: $showOpacityPopover, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("悬浮窗透明度：\(Int(controller.hudOpacity * 100))%")
                            .font(.system(size: 12, weight: .semibold))
                        Slider(value: Binding(
                            get: { controller.hudOpacity },
                            set: { controller.setOpacity($0) }
                        ), in: 0.55...1.0)
                        .frame(width: 180)
                        Toggle("鼠标穿透模式（只看不可点）", isOn: Binding(
                            get: { controller.isClickThrough },
                            set: { _ in controller.toggleClickThrough() }
                        ))
                        .font(.system(size: 11.5))
                    }
                    .padding(12)
                }

                Button {
                    NotificationCenter.default.post(name: .openInterviewSettings, object: nil)
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(HUDTheme.textSecondary)
                        .frame(width: 26, height: 26)
                        .background(HUDTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help("打开设置与语音/模型诊断")

                Button {
                    controller.onTogglePanelVisibility?()
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(HUDTheme.textMuted)
                        .frame(width: 24, height: 26)
                        .background(HUDTheme.surfaceCard, in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help("隐藏到菜单栏（按 ⌥⇧H 随时呼出）")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    // MARK: - Compact HUD Mode (Under-Camera Teleprompter)

    private var compactBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Live Subtitle Ribbon
            liveSubtitleRibbon

            if let turn = controller.activeTurn {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 10) {
                        if !turn.isVisionSolve {
                            fastTeleprompterCard(turn: turn)
                        }
                        deepMarkdownCard(turn: turn)
                    }
                    .padding(.bottom, 4)
                }
            } else {
                // Quick Manual Question Input in Compact Empty State
                HStack(spacing: 8) {
                    TextField("实时监听中自动收题，或直接输入问题按回车测试快慢双答...", text: $controller.manualInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(HUDTheme.borderHairline, lineWidth: 0.7))
                        .onSubmit { controller.triggerDualAnswer() }

                    Button {
                        controller.triggerDualAnswer()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(HUDTheme.accentMint)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Expanded Workspace Mode (Prep & Review)

    private var workspaceBody: some View {
        HStack(spacing: 12) {
            // Left Column: Dual-Track Transcript Stream + Input
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("双轨实时对话流", systemImage: "waveform")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(HUDTheme.textPrimary)
                    Spacer()
                    Text(controller.config.asrProvider.badgeText)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(HUDTheme.accentMint)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(HUDTheme.accentMint.opacity(0.12), in: Capsule())
                }

                // Quick Question Box
                HStack(spacing: 7) {
                    TextField("手动输入或补充问题，回车即发...", text: $controller.manualInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(HUDTheme.borderHairline, lineWidth: 0.7))
                        .onSubmit { controller.triggerDualAnswer() }

                    Button("提问") {
                        controller.triggerDualAnswer()
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(HUDTheme.accentMint, in: RoundedRectangle(cornerRadius: 8))
                    .buttonStyle(.plain)
                }

                // Live Drafts + Utterance Bubbles
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        if !controller.liveInterviewerDraft.isEmpty {
                            draftBubble(track: .interviewer, text: controller.liveInterviewerDraft)
                        }
                        if !controller.liveCandidateDraft.isEmpty {
                            draftBubble(track: .candidate, text: controller.liveCandidateDraft)
                        }
                        if controller.utterances.isEmpty && controller.liveInterviewerDraft.isEmpty && controller.liveCandidateDraft.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "ear.and.waveform")
                                    .font(.system(size: 24))
                                    .foregroundStyle(HUDTheme.textMuted)
                                Text("点击顶部「开始监听」采集双轨语音\n或点「演示」预览完整流式交互")
                                    .font(.system(size: 12))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(HUDTheme.textMuted)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 48)
                        } else {
                            ForEach(controller.utterances.reversed()) { item in
                                utteranceRow(item)
                            }
                        }
                    }
                }

                // Bottom Left Tools: Turn count + Export + Reset
                HStack(spacing: 8) {
                    Text("已记录 \(controller.turns.count) 轮问答")
                        .font(.system(size: 11))
                        .foregroundStyle(HUDTheme.textMuted)
                    Spacer()
                    Button {
                        controller.exportReviewMarkdown()
                    } label: {
                        Label("导出复盘", systemImage: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(HUDTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(controller.turns.isEmpty && controller.utterances.isEmpty)

                    Button {
                        controller.resetSession()
                    } label: {
                        Text("清空")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(HUDTheme.accentCoral)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(width: 318)
            .background(HUDTheme.surfaceCard, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(HUDTheme.borderHairline, lineWidth: 0.7))

            // Right Column: Turn Switcher + Fast Card + Deep Card
            VStack(alignment: .leading, spacing: 10) {
                if controller.turns.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(controller.turns.enumerated()), id: \.element.id) { idx, t in
                                let selected = t.id == controller.activeTurn?.id
                                Button {
                                    controller.activeTurnId = t.id
                                } label: {
                                    Text("Q\(controller.turns.count - idx): \(t.question.prefix(16))")
                                        .font(.system(size: 11, weight: selected ? .bold : .medium))
                                        .foregroundStyle(selected ? HUDTheme.accentMint : HUDTheme.textSecondary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(selected ? HUDTheme.accentMint.opacity(0.16) : HUDTheme.surfaceCard, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if let turn = controller.activeTurn {
                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(alignment: .leading, spacing: 10) {
                            if !turn.isVisionSolve {
                                fastTeleprompterCard(turn: turn)
                            }
                            deepMarkdownCard(turn: turn)
                        }
                        .padding(.bottom, 6)
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "bolt.horizontal.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(HUDTheme.accentMint.opacity(0.75))
                        Text("双层并行流式提词区")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(HUDTheme.textPrimary)
                        Text("上方秒出 1 句核心结论 + 3 条口述提词点；下方同步检索你的 PDF 简历与代码仓库内容，输出结构化深度答案与追问预判。")
                            .font(.system(size: 12.5))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(HUDTheme.textSecondary)
                            .frame(maxWidth: 380)
                        Button {
                            controller.runInteractiveDemo()
                        } label: {
                            Label("立即运行互动演示", systemImage: "play.fill")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(Color.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(HUDTheme.accentMint, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(HUDTheme.surfaceCard, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(12)
    }

    // MARK: - Subcomponents

    private var liveSubtitleRibbon: some View {
        HStack(spacing: 8) {
            if !controller.liveInterviewerDraft.isEmpty {
                tagPill("面试官 · 实时", color: HUDTheme.accentMint)
                Text(controller.liveInterviewerDraft)
                    .font(.system(size: 12.5, weight: .medium))
                    .italic()
                    .foregroundStyle(HUDTheme.textPrimary)
                    .lineLimit(2)
            } else if !controller.liveCandidateDraft.isEmpty {
                tagPill("我 · 实时", color: HUDTheme.accentIndigo)
                Text(controller.liveCandidateDraft)
                    .font(.system(size: 12.5))
                    .italic()
                    .foregroundStyle(HUDTheme.textSecondary)
                    .lineLimit(2)
            } else if let last = controller.utterances.last {
                tagPill(last.track.label, color: last.track == .interviewer ? HUDTheme.accentMint : HUDTheme.accentIndigo)
                Text(last.text)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(HUDTheme.textPrimary)
                    .lineLimit(2)
            } else {
                tagPill(controller.config.asrProvider.badgeText, color: HUDTheme.accentSky)
                Text("双轨监听待命：系统内录直抓面试官声音，麦克风记录本人作答")
                    .font(.system(size: 12))
                    .foregroundStyle(HUDTheme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.26), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(HUDTheme.borderHairline, lineWidth: 0.6))
    }

    private func fastTeleprompterCard(turn: InterviewTurn) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("极速提词卡 · 扫一眼直接开口", systemImage: "bolt.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(HUDTheme.accentMint)
                Spacer()
                StatusChip(title: "快答", status: turn.fastStatus, latencyMs: turn.fastLatencyMs)
            }

            if turn.fastAnswer.isEmpty {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("小模型流式生成提词要点中...")
                        .font(.system(size: 13))
                        .foregroundStyle(HUDTheme.textSecondary)
                }
                .padding(.vertical, 4)
            } else {
                MarkdownContentView(text: turn.fastAnswer, fontSize: 14.5, isTeleprompter: true)
            }
        }
        .padding(12)
        .background(
            LinearGradient(
                colors: [HUDTheme.accentMint.opacity(0.11), HUDTheme.surfaceCard],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(HUDTheme.accentMint.opacity(0.28), lineWidth: 0.8))
    }

    private func deepMarkdownCard(turn: InterviewTurn) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(turn.isVisionSolve ? "多模态截屏视觉解析" : "深度精读与追问预判", systemImage: turn.isVisionSolve ? "camera.viewfinder" : "brain.head.profile")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(HUDTheme.accentSky)
                Spacer()
                if !turn.trace.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { showTraceDetails.toggle() }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "magnifyingglass")
                            Text("检索轨迹 (\(turn.trace.count))")
                            Image(systemName: showTraceDetails ? "chevron.up" : "chevron.down")
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(HUDTheme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                StatusChip(title: "深答", status: turn.deepStatus, latencyMs: turn.deepLatencyMs)
            }

            if showTraceDetails && !turn.trace.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(turn.trace) { step in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: step.icon)
                                .font(.system(size: 10.5))
                                .foregroundStyle(HUDTheme.accentAmber)
                                .frame(width: 14)
                            Text(step.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(HUDTheme.textPrimary)
                            Text(step.detail)
                                .font(.system(size: 11))
                                .foregroundStyle(HUDTheme.textSecondary)
                                .lineLimit(2)
                        }
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 8))
            }

            if turn.deepAnswer.isEmpty {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("正在检索上下文并流式生成深度解析...")
                        .font(.system(size: 12.5))
                        .foregroundStyle(HUDTheme.textSecondary)
                }
                .padding(.vertical, 6)
            } else {
                MarkdownContentView(text: turn.deepAnswer, fontSize: 13.2, isTeleprompter: false)
            }
        }
        .padding(12)
        .background(HUDTheme.surfaceCard, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(HUDTheme.borderHairline, lineWidth: 0.7))
    }

    private func draftBubble(track: SpeakerTrack, text: String) -> some View {
        let color = track == .interviewer ? HUDTheme.accentMint : HUDTheme.accentIndigo
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                tagPill("\(track.label) · 识别中...", color: color)
                Spacer()
            }
            Text(text)
                .font(.system(size: 12.5))
                .italic()
                .foregroundStyle(HUDTheme.textPrimary)
        }
        .padding(9)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(color.opacity(0.32), lineWidth: 0.7))
    }

    private func utteranceRow(_ item: TranscriptUtterance) -> some View {
        let color = item.track == .interviewer ? HUDTheme.accentMint : (item.track == .candidate ? HUDTheme.accentIndigo : HUDTheme.accentAmber)
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                tagPill(item.track.label, color: color)
                Text(item.timestamp.formatted(date: .omitted, time: .standard))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(HUDTheme.textMuted)
                Spacer()
                Button {
                    controller.triggerDualAnswer(explicitQuestion: item.text)
                } label: {
                    Label("以此提问", systemImage: "bolt.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(HUDTheme.accentSky)
                }
                .buttonStyle(.plain)
            }
            Text(item.text)
                .font(.system(size: 12.5))
                .foregroundStyle(HUDTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(9)
        .background(
            item.isCandidateQuestion ? HUDTheme.accentMint.opacity(0.08) : Color.white.opacity(0.035),
            in: RoundedRectangle(cornerRadius: 9)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(item.isCandidateQuestion ? HUDTheme.accentMint.opacity(0.28) : HUDTheme.borderHairline, lineWidth: 0.6)
        )
    }

    private func tagPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 6.5)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
    }

    private var bottomStatusStrip: some View {
        HStack(spacing: 8) {
            StatusChip(title: "ASR", status: controller.asrStatus)
            Text(controller.statusBanner)
                .font(.system(size: 11))
                .foregroundStyle(HUDTheme.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer()
            Text("⌥⇧H 隐身 · ⌥⇧A 触发 · ⌥⇧S 截屏")
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(HUDTheme.textMuted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}

extension Notification.Name {
    static let openInterviewSettings = Notification.Name("openInterviewSettings")
}
