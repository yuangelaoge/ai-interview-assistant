<div align="center">

<p>
  <img src="docs/logo.png" width="128" height="128" alt="AI Interview Assistant Logo" />
</p>

<h1>AI Interview Assistant · macOS 原生实时面试助手</h1>

<p>
  <strong>基于 Swift + SwiftUI + AppKit 开发的轻量 macOS 桌面置顶工具，支持系统内录与麦克风双轨分离、长连接实时语音转写、防共享隐藏与快慢双模型流式回答。</strong>
</p>

<p>
  <img src="https://img.shields.io/badge/Platform-macOS%2014.2%2B%20(Apple%20Silicon)-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14.2+" />
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/Bundle-%3C4%20MB-10B981?style=for-the-badge" alt="Bundle Size" />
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

- **原生轻量悬浮窗**：纯 Swift + SwiftUI + AppKit 实现，无第三方框架依赖，打包体积不到 4 MB，常驻内存约 70 MB。默认吸附在屏幕顶部摄像头下方，点击与滚动不抢占会议软件或编辑器焦点，支持跨全屏桌面显示。
- **防录屏与隐身控制**：内置 `NSWindow.sharingType = .none` 开关，屏幕共享时悬浮窗不可见；支持透明度调节（55%–100%）、鼠标穿透以及一键隐藏/呼出（`⌥⇧H`）。
- **紧凑模式与工作台切换**：实战时可收起为顶部窄条提词窗口；备战或复盘时可展开为左右分栏工作台，查看完整对话记录并导出 Markdown 复盘笔记。
- **免虚拟声卡双轨收音**：使用 macOS 14.2+ 原生 **CoreAudio Process Tap** 直接采集系统音频（面试官声音），配合 `AVAudioEngine` 独立采集麦克风（本人回答），无需安装 BlackHole，也不申请录屏权限，从声道层面自动区分说话人。
- **长连接实时流式转写**：单会话常驻 WebSocket 连续推流（每 100ms 发送 PCM 帧），边听边出字并在停顿处修正整句；内置 Apple 本地端侧引擎，不填 API Key 也能直接试用。
- **快慢双层并行流式回答**：
  - **快答提示**：流式输出 1 句核心结论 + 3 条关键词要点，方便扫一眼直接开口，避免冷场。
  - **深度展开**：与快答并行启动，结合多轮对话记忆、PDF/Markdown 简历资料及本地代码仓库全文检索，流式输出完整 Markdown、代码块（支持一键复制）与追问预判。
- **一键截屏识题**：按 `⌥⇧S` 框选屏幕上的算法题、报错信息或架构图，直接交给视觉模型输出思路、复杂度分析与核心代码。
- **零配置本地演示**：顶栏自带「演示」按钮，未配置任何模型 Key 时也可直接预览双轨字幕、提词卡片与代码检索效果。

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

### 环境要求

- **系统**：macOS 14.2 及以上（Apple Silicon `arm64`）
- **工具**：Xcode Command Line Tools（终端执行 `xcode-select --install` 即可，无需安装完整 Xcode）

### 编译与运行

```bash
# 1. 克隆仓库
git clone https://github.com/yuangelaoge/ai-interview-assistant.git
cd ai-interview-assistant

# 2. 编译并本地签名生成 .app（约 5–10 秒）
chmod +x ./build.sh
./build.sh

# 3. 启动应用（会自动显示在屏幕顶部摄像头下方，并在菜单栏常驻）
open ./build/InterviewCopilot.app
```

其他构建选项：

```bash
./build.sh --dmg       # 打包成可分发的 .dmg 镜像（输出至 build/）
./build.sh --install   # 编译并安装到 ~/Applications/InterviewCopilot.app
```

### 上手步骤

1. **先看界面效果**：打开后直接点顶栏的 **「演示」**，无需填写任何 Key 即可看到完整的字幕流、快答卡片和代码高亮效果。
2. **测试音频权限**：点击 **「开始监听」**，按系统提示允许麦克风、系统音频与语音识别权限，观察顶栏 **系统 / 麦克** 两条电平条是否有波动。
3. **配置模型与资料**：点右上角设置图标，在「问答与视觉模型」里可直接套用 **DeepSeek / 火山方舟 / 阿里云百炼 / OpenAI / Gemini / Ollama** 预设并测试首字延迟；在「简历与代码库」中导入 PDF 简历和本地项目目录。

> [!TIP]
> 如果直接下载未公证的 `.app` 安装包且被 macOS Gatekeeper 拦截，在终端执行 `xattr -cr /Applications/InterviewCopilot.app` 后重新打开即可。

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

v2.0 是针对 macOS 平台的完整原生重写。相比早期在 Windows 上用 Electron + React 做的 v1 原型，主要解决了以下几类问题：

| 项目 | v1（早期 Windows Electron 版） | v2（当前 macOS 原生版） |
| :--- | :--- | :--- |
| **运行体积与内存** | Electron + Chromium，安装包约 250 MB，常驻 300 MB+ | 纯 Swift 原生应用，安装包 **<4 MB**，常驻约 70 MB |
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
