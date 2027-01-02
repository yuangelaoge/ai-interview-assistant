<div align="center">

<p>
  <img src="docs/logo.png" width="128" height="128" alt="AI Interview Assistant Logo" />
</p>

<h1>AI Interview Assistant · macOS 原生实时面试助手</h1>

<p>
  <strong>简体中文</strong> &nbsp;|&nbsp; <a href="README_EN.md">English</a>
</p>

<p>
  <strong>轻量 macOS 原生置顶工具 · 双轨系统内录 · 长连接流式转写 · 防共享隐藏 · 快慢双模型流式回答</strong>
</p>

<p>
  <a href="https://github.com/yuangelaoge/ai-interview-assistant/releases/latest"><img src="https://img.shields.io/badge/Release-v2.0.0%20DMG-10B981?style=for-the-badge&logo=github" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/Platform-macOS%2014.2%2B%20(arm64)-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14.2+" />
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/License-MIT-3B82F6?style=for-the-badge" alt="MIT License" />
</p>

<p>
  <a href="#-核心功能">核心功能</a> •
  <a href="#-工作流程">工作流程</a> •
  <a href="#-语音识别引擎">语音引擎</a> •
  <a href="#-快速开始">快速开始</a> •
  <a href="#-全局快捷键">快捷键</a> •
  <a href="#-目录结构">目录结构</a> •
  <a href="#-版本说明v1--v2">版本说明</a>
</p>

</div>

---

## ✨ 核心功能

| 模块 | 说明 |
| :--- | :--- |
| **🪟 原生轻量悬浮窗** | 纯 Swift 实现，打包仅约 2.3 MB（`.dmg`）；默认吸附于摄像头正下方，无焦点点击，支持跨全屏桌面显示。 |
| **🛡️ 防共享与隐身** | 支持 `sharingType = .none` 防录屏/屏幕共享隐藏、55%–100% 透明度调节、鼠标穿透与老板键（`⌥⇧H`）。 |
| **🎛️ 双形态界面** | 一键在「顶部紧凑提词条」与「左右分栏工作台」之间切换，面试后可导出 Markdown 复盘笔记。 |
| **🎧 免驱双轨收音** | 基于 CoreAudio Process Tap 直采系统音频（面试官）+ `AVAudioEngine` 独立采麦克风（本人），无需 BlackHole。 |
| **🌊 长连接流式转写** | 单会话常驻 WebSocket 100ms 持续推流，实时出字并在停顿处修正整句；内置 Apple 端侧引擎免费可用。 |
| **⚡ 快慢双流式回答** | 快答先出「1 句结论 + 3 条关键词」方便直接开口；深答同步输出 Markdown、可复制代码块与追问预判。 |
| **🔍 资料与代码检索** | 支持多份 PDF/MD/TXT 简历与文档、多轮对话记忆，以及本地代码仓库全文内容检索。 |
| **📸 截屏识题 & 演示** | 按 `⌥⇧S` 框选算法题或架构图交给视觉模型解析；顶栏自带「演示」按钮，零配置即可预览完整效果。 |

---

## 🔄 工作流程

```mermaid
flowchart LR
    subgraph Audio["macOS 原生双轨收音"]
        SYS["🔊 系统内录<br/>CoreAudio Process Tap<br/>（面试官）"]
        MIC["🎙️ 麦克风<br/>AVAudioEngine<br/>（本人作答）"]
    end

    subgraph ASR["实时流式语音转写"]
        A1["Apple 本地端侧"]
        A2["火山豆包 SeedASR 2.0"]
        A3["阿里云百炼 Fun-ASR"]
        A4["OpenAI Realtime"]
    end

    subgraph Context["本地上下文与资料"]
        MEM["本场多轮对话记录"]
        DOC["PDF / MD / TXT 简历与文档"]
        CODE["本地代码库全文检索"]
        SHOT["屏幕选区截图"]
    end

    subgraph LLM["并行流式生成"]
        FAST["⚡ 快答要点<br/>1 句结论 + 3 条关键词"]
        DEEP["🧠 完整展开<br/>Markdown + 代码 + 追问预判"]
        VISION["📸 视觉识题<br/>思路 + 复杂度 + 代码"]
    end

    HUD["🪟 置顶悬浮窗<br/>防共享隐藏 · 无焦点交互"]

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

## 🎙️ 语音识别引擎

项目内置统一的流式转写接口 `StreamingASRSession`，可在「设置 → 流式语音引擎」中按需切换：

| 引擎 | 传输方式 | 适用场景 | 配置要求 |
| :--- | :--- | :--- | :--- |
| **Apple 本地端侧（默认）** | 系统 `SFSpeechRecognizer` 实时音频流 | 免费零配置试用、离线练习 | 仅需系统语音识别权限，免 API Key |
| **火山豆包 SeedASR 2.0** | `SAUC v3` 常驻 WebSocket 双向流式（gzip 二进制帧） | 中文及中英混说技术面试，支持热词与句尾修正 | 火山 `X-Api-Key`（或 `App Key` + `Access Key`） |
| **阿里云百炼 Fun-ASR** | DashScope 常驻双工 WebSocket（`fun-asr-realtime` / `paraformer-realtime-v2`） | 国内直连稳定、口语标点与顺滑效果较好 | 百炼 `DASHSCOPE_API_KEY` |
| **OpenAI Realtime** | `wss://api.openai.com/v1/realtime?intent=transcription`（`gpt-4o-transcribe`） | 英文或双语技术面 | OpenAI `API Key` |

---

## 🚀 快速开始

### 方式一：直接下载安装包（推荐）

1. 前往 **[GitHub Releases](https://github.com/yuangelaoge/ai-interview-assistant/releases/latest)** 下载 **`InterviewCopilot-v2.0.0-macOS-arm64.dmg`**（适用于 macOS 14.2+ Apple Silicon）。
2. 打开 `.dmg`，将 **`InterviewCopilot.app`** 拖入 **`Applications`（应用程序）** 文件夹。
3. 如首次打开被 macOS Gatekeeper 拦截（提示无法验证开发者或已损坏），在终端运行以下命令解除隔离标记即可：

```bash
xattr -cr /Applications/InterviewCopilot.app
```

### 方式二：从源码编译

需要 macOS 14.2+（Apple Silicon）及 Xcode Command Line Tools（`xcode-select --install`）：

```bash
git clone https://github.com/yuangelaoge/ai-interview-assistant.git
cd ai-interview-assistant

chmod +x ./build.sh
./build.sh              # 编译并签名生成 build/InterviewCopilot.app
./build.sh --dmg        # 额外打包可分发的 .dmg 镜像
./build.sh --install    # 编译并安装到 ~/Applications/

open ./build/InterviewCopilot.app
```

### 上手三步

1. **零配置看效果**：打开后直接点顶栏的 **「演示」**，不填任何 Key 即可查看完整字幕流、提词卡片与代码高亮。
2. **测试双轨音频**：点击 **「开始监听」** 并允许麦克风、系统音频与语音识别权限，确认顶栏 **系统 / 麦克** 双电平条正常跳动。
3. **接入模型与资料**：打开右上角设置，在「问答与视觉模型」中套用 **DeepSeek / 火山方舟 / 阿里云百炼 / OpenAI / Gemini / Ollama** 预设并测速，在「简历与代码库」中导入 PDF 简历与项目目录。

---

## ⌨️ 全局快捷键

使用 Carbon `RegisterEventHotKey` 注册，跨应用生效且不需要开启「辅助功能」权限：

| 快捷键 | 说明 |
| :--- | :--- |
| `⌥⇧H` | 隐藏 / 显示悬浮窗（隐藏后也可通过菜单栏图标恢复） |
| `⌥⇧L` | 开始 / 停止双轨音频监听 |
| `⌥⇧A` | 立即触发当前问题的快答 + 深度回答 |
| `⌥⇧S` | 框选截屏并发送给视觉模型解题 |

---

## 📂 目录结构

```text
ai-interview-assistant/
├── Info.plist                              # 应用配置与音频/语音识别权限说明
├── build.sh                                # 编译、自动生成 AppIcon.icns、签名与打包 DMG 脚本
├── .github/workflows/macos-build.yml       # macOS 编译与签名校验 CI
├── docs/logo.png                           # 应用图标原图
└── Sources/
    ├── main.swift                          # 程序入口
    ├── AppDelegate.swift                   # 菜单栏常驻与窗口管理
    ├── Models/
    │   ├── AppConfig.swift                 # 配置定义、ASR 引擎枚举与常用模型预设
    │   └── InterviewModels.swift           # 对话记录、问答轮次与检索步骤模型
    ├── Services/
    │   ├── DualAudioCaptureEngine.swift    # CoreAudio Process Tap 系统内录 + AVAudioEngine 麦克风
    │   ├── StreamingASREngine.swift        # Apple / 火山 SAUC v3 / 百炼 Fun-ASR / OpenAI Realtime 长连接实现
    │   ├── LLMClient.swift                 # OpenAI 兼容 SSE 流式请求、识图与测速
    │   ├── ContextAndCodeSearch.swift      # PDFKit 文档提取与代码库全文内容检索
    │   ├── InterviewController.swift       # 主状态管理、并行回答调度、多轮记忆与复盘导出
    │   ├── KeychainStore.swift             # macOS 钥匙串密钥读写
    │   ├── ConfigManager.swift             # 本地非敏感配置持久化
    │   └── GlobalHotkeyManager.swift       # Carbon 全局快捷键监听
    └── UI/
        ├── FloatingPanelController.swift   # 防共享无焦点 NSPanel 悬浮窗控制
        ├── HUDMainView.swift               # 紧凑提词条与完整工作台双形态主界面
        ├── MarkdownView.swift              # Markdown 排版与带复制按钮的代码块视图
        ├── SettingsView.swift              # 分组设置面板与权限/延迟检测
        └── Theme.swift                     # 毛玻璃主题样式、音量电平条与状态标签
```

---

## 🔒 安全与隐私

- **密钥存储**：所有 API Key 均通过 `Security.framework` 写入 **macOS 系统钥匙串（Keychain）**，不以明文存入本地 JSON 或代码仓库。
- **权限边界**：系统内录仅走纯音频的 CoreAudio Process Tap，不申请录屏权限；快捷键使用 Carbon API，不申请键盘监听/辅助功能权限；仅在主动按下 `⌥⇧S` 时调用系统 `screencapture -i` 截图。
- **代码只读**：本地代码库检索只读取常见源码文本用于拼装回答上下文，不执行命令、不修改任何文件。
- **使用说明**：本项目面向个人模拟面试练习、口述辅助与面试复盘，请在实际使用时遵守对应平台与企业的面试规范。

---

## 📋 版本说明（v1 → v2）

v2.0 是针对 macOS 平台的原生重写。相比早期在 Windows 上用 Electron + React 做的 v1 原型，主要改进如下：

| 项目 | v1（早期 Windows Electron 版） | v2（当前 macOS 原生版） |
| :--- | :--- | :--- |
| **运行体积与内存** | Electron + Chromium，安装包约 250 MB，常驻 300 MB+ | 纯 Swift 原生应用，`.dmg` 约 **2.3 MB**，常驻约 70 MB |
| **收音方式** | 仅采麦克风，戴耳机听不到面试官声音 | 系统内录 + 麦克风双轨分离，免装虚拟声卡 |
| **语音转写链路** | 每 1 秒硬切 WAV 上传轮询或短连接重连，容易断词 | 单会话常驻 WebSocket 100ms 持续推流，支持端侧离线识别 |
| **窗口与交互** | 固定大窗口，点击抢焦点，无防共享隐藏 | 双形态自由切换，支持防共享隐身、无焦点点击与透明度调节 |
| **检索与模型能力** | 快答非流式；单文件上下文；代码仅按文件名匹配；无记忆 | 快慢双流式并行；支持 PDF 多文档、代码全文检索、多轮记忆与截屏识题 |
| **密钥管理** | 明文存入配置文件 | 统一存入 macOS Keychain |

如需查看早期 v1 Electron 版本代码，可在 Git 历史提交中检出。

---

## 🗺️ 后续计划

- [ ] **按进程筛选系统音频**：支持在设置中只抓取指定会议软件（如腾讯会议、Zoom、飞书）的声音，过滤其他软件提示音
- [ ] **本地开源大模型离线识别**：集成 WhisperKit / SenseVoice CoreML 量化模型，离线场景也能准确识别中英技术术语
- [ ] **面试岗位 Prompt 模板**：内置后端、前端、客户端、算法、系统设计与行为面（STAR）等多套回答风格预设
- [ ] **自动打包发版**：通过 GitHub Actions Tag 自动构建并发布 Universal Binary `.dmg` 安装包

---

## 📄 开源许可

本项目采用 [MIT License](LICENSE) 开源。
