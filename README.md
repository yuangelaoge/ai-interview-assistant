<div align="center">

<p>
  <img src="docs/logo.png" width="128" height="128" alt="AI Interview Assistant v2 Logo" />
</p>

<h1>AI Interview Assistant v2 · macOS 原生实时面试副驾</h1>

<p>
  <strong>零依赖纯原生 Swift + SwiftUI + AppKit · 双轨系统内录 · 常驻长连接流式 ASR · 防录屏隐身提词 HUD</strong>
</p>

<p>
  <img src="https://img.shields.io/badge/Platform-macOS%2014.2%2B%20(Apple%20Silicon)-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14.2+" />
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/Bundle-%3C4%20MB-10B981?style=for-the-badge" alt="Bundle Size" />
  <img src="https://img.shields.io/badge/License-MIT-3B82F6?style=for-the-badge" alt="MIT License" />
</p>

<p>
  <img src="https://img.shields.io/badge/Audio-CoreAudio%20Process%20Tap%20%2B%20AVAudioEngine-0EA5E9?style=flat-square" alt="Dual-Track Audio" />
  <img src="https://img.shields.io/badge/ASR-Apple%20On--Device%20%7C%20SeedASR%202.0%20%7C%20Fun--ASR%20%7C%20OpenAI%20Realtime-6366F1?style=flat-square" alt="Streaming ASR" />
  <img src="https://img.shields.io/badge/Security-macOS%20Keychain%20%2B%20Stealth%20HUD-F59E0B?style=flat-square" alt="Security" />
</p>

<p>
  <a href="#-为什么重构为-v2">为什么重构 v2</a> •
  <a href="#-系统架构与实时数据流">架构与数据流</a> •
  <a href="#-核心特性">核心特性</a> •
  <a href="#-流式语音引擎选型">语音引擎</a> •
  <a href="#-快速开始">快速开始</a> •
  <a href="#-全局快捷键">快捷键</a> •
  <a href="#-路线图">路线图</a>
</p>

</div>

---

> [!NOTE]
> **v2.0 为面向 macOS 14.2+ 的彻底原生架构重构版**。相比 v1 早期 Windows Electron MVP，本项目彻底告别了 Chromium 重壳、1 秒硬切片 WAV 伪流式与明文配置，以 **<4 MB 原生二进制** 实现 **免虚拟声卡系统内录、声道级角色分离、单会话长连接流式 ASR、防屏幕共享隐身 HUD、PDF 与代码库全文检索及截屏多模态解题**。
>
> 如需查阅早期 v1（Windows Electron + React）原型，可通过 Git 历史记录检出对应提交。

---

## 🔄 为什么重构为 v2？

| 维度 | v1（早期 Windows Electron MVP） | v2（macOS 原生重构版） |
| :--- | :--- | :--- |
| **桌面架构与开销** | Electron 39 + Chromium（整包 ~250MB，内存 300MB+） | **纯原生 Swift + SwiftUI + AppKit**（整包 **<4 MB**，常驻内存 ~70MB，零第三方依赖） |
| **音频采集能力** | Web Audio `ScriptProcessorNode` 仅采麦克风，戴耳机听不到面试官 | **CoreAudio Process Tap 系统内录（面试官）+ `AVAudioEngine` 麦克风（我）**，免 BlackHole 虚拟声卡、天然双轨角色分离 |
| **语音识别协议** | 1 秒硬切 `.wav` 轮询或每秒新建/断开 WebSocket，容易劈词且延迟高 | **单会话常驻 WebSocket 长连接持续推帧（100ms PCM）** + 端侧 Apple 语音引擎免费开箱即测 |
| **窗口形态与防打扰** | 固定 `980×680` 厚重暗色网页窗口，点击会抢焦点、无隐身 | **摄像头下方紧凑提词条 / 完整工作台双形态**、`NSPanel` 无焦点悬浮、`sharingType = .none` 防录屏共享隐身 |
| **回答引擎与上下文** | 快答非流式；仅支持单份 `.md/.txt`；代码模式仅按文件名打分；无追问记忆 | **快答/深答全 SSE 并行流式**；支持多份 **PDF/MD/TXT** + **代码全文内容检索** + **多轮追问记忆** + **截屏视觉解题** |
| **安全与凭据存储** | API Key 明文写入本地 JSON | 全部 API 密钥加密存入 **macOS 系统钥匙串（Keychain）** |

---

## 🧠 系统架构与实时数据流

```mermaid
flowchart LR
    subgraph Audio["macOS 原生双轨音频采集（免虚拟声卡）"]
        SYS["🔊 系统内录轨道<br/>CoreAudio Process Tap<br/>（面试官声音）"]
        MIC["🎙️ 麦克风轨道<br/>AVAudioEngine<br/>（候选人作答）"]
    end

    subgraph ASR["常驻长连接流式 ASR 抽象层"]
        A1["Apple 端侧流式<br/>零配置离线"]
        A2["火山豆包 SeedASR 2.0<br/>SAUC v3 双向流式"]
        A3["阿里云百炼<br/>Fun-ASR Realtime"]
        A4["OpenAI Realtime<br/>gpt-4o-transcribe"]
    end

    subgraph Context["上下文与检索层"]
        MEM["🗂️ 多轮面试记忆<br/>提问 + 本人口述 + 要点"]
        DOC["📄 PDFKit 多文档<br/>简历 / JD / 项目复盘"]
        CODE["🔍 本地只读代码库<br/>中英关键词全文内容检索"]
        SHOT["📸 一键截屏选区<br/>算法题 / 架构白板图"]
    end

    subgraph LLM["并行全流式推理层"]
        FAST["⚡ 极速提词卡<br/>1句结论 + 3条关键词"]
        DEEP["🧠 深度精读引擎<br/>Markdown + 代码块 + 追问预判"]
        VISION["👁️ 多模态视觉解题<br/>思路 + 复杂度 + 代码"]
    end

    HUD["🪟 Stealth NSPanel 悬浮 HUD<br/>防录屏隐身 · 无焦点 · 毛玻璃双形态"]

    SYS --> ASR
    MIC --> ASR
    ASR --> MEM
    MEM --> FAST
    DOC --> FAST
    MEM --> DEEP
    DOC --> DEEP
    CODE --> DEEP
    SHOT --> VISION
    FAST --> HUD
    DEEP --> HUD
    VISION --> HUD
```

---

## ✨ 核心特性

| 模块 | 核心亮点 |
| :--- | :--- |
| **🛡️ 原生防共享隐身 HUD** | 基于 `NSPanel`（`.nonactivatingPanel` + `.canJoinAllSpaces` + `.fullScreenAuxiliary`）打造：支持 **`sharingType = .none` 防录屏/防共享隐身**、跨全屏 Space 悬浮、55%–100% 透明度调节、鼠标穿透与点击不抢焦点。 |
| **🎛️ 双形态自适应界面** | 默认吸附在 MacBook **摄像头正下方**的紧凑毛玻璃提词条（看提词时眼神近乎直视镜头）；一键切换至**左右分栏工作台**进行战前准备、查看双轨对话流或战后导出复盘。 |
| **🎧 双轨声道角色分离** | 采用 macOS 14.2+ 原生 **CoreAudio Process Tap** 直接抓取系统音频（仅需音频权限、不弹敏感录屏权限、无需安装 BlackHole），配合独立麦克风通道天然区分 `[面试官]` 与 `[我]`。 |
| **🌊 真正长连接流式转写** | 彻底移除旧版 1 秒切片和外部 Python `lasutil` 依赖；支持单会话常驻 WebSocket 100ms 连续推帧、实时草稿字幕流与 `definite` 语义判停整句精修，并支持注入简历/专业术语热词表。 |
| **⚡ 并行快慢双流式回答** | 快答与深答均采用 SSE 全流式并行生成并实时统计首字延迟（TTFT）：**快答**输出「1 句核心结论 + 3 条口述关键词」提词卡，**深答**输出完整 Markdown、高亮代码块（一键复制）与面试官追问预判。 |
| **📄 PDF 简历 + 代码全文检索** | 原生集成 `PDFKit` 直接读取 PDF 简历与多份 Markdown/TXT 文档；代码仓库模式通过中英概念映射与文件内容窗口扫描定位核心代码片段，附带可折叠检索轨迹（Trace）。 |
| **📸 一键截屏视觉解题** | 按 `⌥⇧S` 静默框选屏幕上的算法题、报错信息或系统设计白板图，直接送往多模态视觉大模型流式输出解题思路、时间/空间复杂度与核心代码。 |
| **🎬 零配置互动演示 & 复盘导出** | 顶栏内置「演示」按钮，无需配置任何 API Key 即可预览完整流式体验；面试结束后一键导出包含双轨逐字稿与全部问答要点的 Markdown 复盘笔记。 |

---

## 🎙️ 流式语音引擎选型

应用内抽象了统一的 `StreamingASRSession` 协议，可在「设置 → 流式语音引擎」中随时切换：

| 引擎 | 协议形态 | 适用场景 | 凭据要求 |
| :--- | :--- | :--- | :--- |
| **Apple 本地端侧流式（默认）** | 系统 `SFSpeechRecognizer` 实时音频流 | 零配置开箱即测、离线模拟面、零 API 成本 | 无需 Key（仅需系统语音识别授权） |
| **火山豆包 SeedASR 2.0** | `SAUC v3` 常驻 WebSocket 双向流式优化（gzip 二进制帧） | **中文 + 英文技术词混说实战主力**，支持热词与句尾精修 | 火山 `X-Api-Key`（或旧版 `App Key` + `Access Key`） |
| **阿里云百炼 Fun-ASR** | DashScope 常驻双工 WebSocket（`fun-asr-realtime` / `paraformer-realtime-v2`） | 国内低延迟稳定直连、口语自动标点与顺滑 | 百炼 `DASHSCOPE_API_KEY` |
| **OpenAI Realtime** | `wss://api.openai.com/v1/realtime?intent=transcription`（`gpt-4o-transcribe`） | 外企全英文 / 双语高准确度实时转写 | OpenAI `API Key` |

---

## 🚀 快速开始

### 环境要求

- **系统**：macOS 14.2 及以上（Apple Silicon `arm64`）
- **编译工具**：Xcode Command Line Tools（`xcode-select --install`），无需安装 Xcode 全家桶或任何第三方包管理器

### 编译与启动

```bash
# 1. 克隆仓库
git clone https://github.com/yuangelaoge/ai-interview-assistant.git
cd ai-interview-assistant

# 2. 编译并签名生成原生 .app（约 5–10 秒）
chmod +x ./build.sh
./build.sh

# 3. 启动应用（会自动吸附在屏幕顶部摄像头下方，并在右上角菜单栏常驻）
open ./build/InterviewCopilot.app
```

#### 可选构建参数

```bash
./build.sh --dmg       # 额外生成可分发安装的 .dmg 镜像（输出至 build/）
./build.sh --install   # 自动安装至 ~/Applications/InterviewCopilot.app
```

### 三步上手建议

1. **零配置看效果**：打开应用后直接点击顶栏 **「✨ 演示」**，无需填写任何 Key 即可体验完整双轨字幕、提词卡与深度 Markdown 渲染。
2. **本地音频自检**：点击 **「开始监听」**，按系统提示授权「麦克风」「系统音频录制」「语音识别」权限，确认顶栏 **系统 / 麦克** 双电平表正常跳动。
3. **接入模型与资料**：点击顶栏 **「⚙️」** 打开设置，在「问答与视觉模型」中一键套用 **DeepSeek / 火山方舟 / 阿里云百炼 / OpenAI / Gemini / Ollama** 预设并点击 **「测试连通性」**，在「简历与代码库」中添加你的 PDF 简历与核心项目源码目录。

> [!TIP]
> 若通过 GitHub Releases 下载未公证安装包首次打开被 Gatekeeper 拦截，执行 `xattr -cr /Applications/InterviewCopilot.app` 即可解除隔离标记正常打开。

---

## ⌨️ 全局快捷键

底层采用 Carbon `RegisterEventHotKey` 注册，**跨应用全局生效且无需申请敏感的“辅助功能”权限**：

| 快捷键 | 功能 |
| :--- | :--- |
| `⌥⇧H` | **老板键**：瞬间隐藏 / 呼出悬浮窗（隐身时可通过菜单栏或再次按热键恢复） |
| `⌥⇧L` | 开始 / 停止双轨音频监听与长连接流式转写 |
| `⌥⇧A` | 立即并行触发「极速提词卡 + 深度精读」流式生成 |
| `⌥⇧S` | 一键框选屏幕区域并发送至多模态视觉模型解题 |

---

## 📂 项目源码结构

```text
ai-interview-assistant/
├── Info.plist                              # 应用元信息与音频/语音识别权限描述
├── build.sh                                # 一键编译、自动生成 .icns、签名、打 DMG 与安装脚本
├── .github/workflows/macos-build.yml       # macOS 原生编译与签名验证 CI
├── docs/logo.png                           # 应用图标源文件
└── Sources/
    ├── main.swift                          # AppKit 入口
    ├── AppDelegate.swift                   # 菜单栏常驻（NSStatusItem）与窗口调度
    ├── Models/
    │   ├── AppConfig.swift                 # 配置模型、4 大 ASR 枚举与主流模型厂商预设
    │   └── InterviewModels.swift           # 双轨字幕、多轮会话、检索轨迹与问句启发式
    ├── Services/
    │   ├── DualAudioCaptureEngine.swift    # CoreAudio Process Tap 系统内录 + AVAudioEngine 麦克风双轨引擎
    │   ├── StreamingASREngine.swift        # Apple 端侧 / 火山 SAUC v3 / 百炼 Fun-ASR / OpenAI Realtime 四引擎长连接实现
    │   ├── LLMClient.swift                 # OpenAI 兼容 SSE 流式问答、多模态视觉解题与 TTFT 测速
    │   ├── ContextAndCodeSearch.swift      # PDFKit 多文档解析 + 代码仓库中英关键词全文内容检索
    │   ├── InterviewController.swift       # 核心状态机、并行快慢推理、多轮记忆与复盘导出
    │   ├── KeychainStore.swift             # macOS Keychain 密钥加密读写
    │   ├── ConfigManager.swift             # 非敏感偏好本地持久化
    │   └── GlobalHotkeyManager.swift       # Carbon 跨应用全局快捷键管理
    └── UI/
        ├── FloatingPanelController.swift   # Stealth NSPanel（防共享隐身、无焦点、摄像头下方自适应锚定）
        ├── HUDMainView.swift               # 紧凑提词 HUD + 完整工作台双形态主界面
        ├── MarkdownView.swift              # 原生 Markdown 渲染与一键复制代码块卡片
        ├── SettingsView.swift              # macOS 分组侧边栏设置与权限/延迟诊断中心
        └── Theme.swift                     # 暗黑毛玻璃视觉系统、双轨实时电平条与状态胶囊
```

---

## 🔒 安全与隐私边界

- **凭据隔离**：全部 API Key 与密钥均通过 `Security.framework` 写入 **macOS 系统钥匙串（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）**，永不以明文写入配置文件或代码仓库。
- **最小权限原则**：系统内录使用纯音频的 CoreAudio Process Tap，不申请常规录屏权限；全局热键采用 Carbon API，不申请辅助功能键盘监控权限；仅当你主动触发 `⌥⇧S` 截屏解题时才调用系统 `screencapture -i`。
- **代码仓库严格只读**：代码库检索模式仅在本地读取允许扩展名的文本源码用于拼接上下文，不执行任何 Shell 命令、不修改任何文件。
- **合规提醒**：本项目定位为个人技术面试模拟训练、表达辅助与战后复盘工具，请在使用时严格遵守相关面试平台与企业的合规要求。

---

## 🗺️ 路线图（Roadmap）

项目已为后续产品化与开源迭代预留清晰模块边界，计划推进方向包括：

- [ ] **会议进程级精准抓音白名单**：支持在设置中勾选仅捕获指定 App（Zoom / 腾讯会议 / 飞书 / Chrome）的系统音频，自动过滤音乐与系统提示音
- [ ] **本地 Apple Silicon 大模型离线 ASR**：原生集成 WhisperKit / SenseVoice CoreML 量化权重，实现完全离线的中文+英文技术术语高精度转写
- [ ] **自定义场景与 Prompt 预设**：内置后端 / 前端 / 客户端 / 算法 / 系统设计 / 行为面（STAR）多套提词卡与追问模板
- [ ] **Universal Binary（arm64 + x86_64）与自动 Release 流水线**：通过 GitHub Actions Tag 自动构建并发布签名 `.dmg` 安装包

---

## 📄 开源许可

本项目基于 [MIT License](LICENSE) 开源。
