<div align="center">

<p>
  <img src="docs/logo.png" width="128" height="128" alt="AI Interview Assistant Logo" />
</p>

<h1>AI Interview Assistant · Native macOS Real-Time Interview Tool</h1>

<p>
  <strong>English</strong> &nbsp;|&nbsp; <a href="README_ZH.md">简体中文</a>
</p>

<p>
  <strong>Lightweight native macOS floating HUD · Dual-track system &amp; mic audio capture · Persistent streaming ASR · Screen-share stealth · Parallel fast &amp; deep streaming answers</strong>
</p>

<p>
  <a href="https://github.com/yuangelaoge/ai-interview-assistant/releases/latest"><img src="https://img.shields.io/badge/Release-v2.0.0%20DMG-10B981?style=for-the-badge&logo=github" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/Platform-macOS%2014.2%2B%20(arm64)-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14.2+" />
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/License-MIT-3B82F6?style=for-the-badge" alt="MIT License" />
</p>

<p>
  <a href="#-core-features">Core Features</a> •
  <a href="#-workflow">Workflow</a> •
  <a href="#-streaming-asr-engines">ASR Engines</a> •
  <a href="#-quick-start">Quick Start</a> •
  <a href="#-global-shortcuts">Shortcuts</a> •
  <a href="#-project-structure">Structure</a> •
  <a href="#-version-notes-v1--v2">v1 → v2</a>
</p>

</div>

---

## ✨ Core Features

| Module | Highlights |
| :--- | :--- |
| **🪟 Native Floating HUD** | Pure Swift + SwiftUI + AppKit (`~2.3 MB` `.dmg`, zero third-party deps). Anchors under the webcam, never steals focus, stays visible across fullscreen spaces. |
| **🛡️ Stealth & Visibility** | Toggle `sharingType = .none` to stay invisible during screen sharing/recording, adjust opacity (`55%–100%`), enable click-through, or hide instantly (`⌥⇧H`). |
| **🎛️ Dual Window Modes** | Switch between a compact under-camera teleprompter bar and a split-pane prep/review workspace with one-click Markdown export. |
| **🎧 Driverless Dual-Track Audio** | Captures system audio (interviewer) via macOS 14.2+ **CoreAudio Process Tap** and mic (candidate) via `AVAudioEngine` — no BlackHole required. |
| **🌊 Persistent Streaming ASR** | Streams 100ms PCM frames over a single persistent WebSocket for live subtitles and sentence refinement, with free Apple on-device speech built in. |
| **⚡ Parallel Fast & Deep Answers** | Fast model streams a 1-sentence core takeaway + 3 bullet cues first; deep model streams full Markdown, copyable code blocks, and follow-up prep in parallel. |
| **🔍 Docs & Codebase Search** | Reads multiple PDF/MD/TXT resumes & notes, tracks multi-turn session memory, and performs read-only full-text search across local repositories. |
| **📸 Screenshot Solve & Demo** | Press `⌥⇧S` to capture an algorithm problem or architecture diagram for vision models; built-in Demo mode previews the full UI with zero API keys. |

---

## 🔄 Workflow

```mermaid
flowchart LR
    subgraph Audio["Native macOS Dual-Track Capture"]
        SYS["🔊 System Audio<br/>CoreAudio Process Tap<br/>(Interviewer)"]
        MIC["🎙️ Microphone<br/>AVAudioEngine<br/>(Candidate)"]
    end

    subgraph ASR["Persistent Streaming ASR"]
        A1["Apple On-Device"]
        A2["Volcengine SeedASR 2.0"]
        A3["Aliyun Fun-ASR"]
        A4["OpenAI Realtime"]
    end

    subgraph Context["Local Context & Retrieval"]
        MEM["Multi-Turn Session Memory"]
        DOC["PDF / MD / TXT Docs"]
        CODE["Local Codebase Content Search"]
        SHOT["Screen Selection Capture"]
    end

    subgraph LLM["Parallel SSE Streaming"]
        FAST["⚡ Fast Cues<br/>1 Takeaway + 3 Bullets"]
        DEEP["🧠 Deep Breakdown<br/>Markdown + Code + Follow-ups"]
        VISION["📸 Vision Solve<br/>Approach + Complexity + Code"]
    end

    HUD["🪟 Stealth Floating Panel<br/>Invisible to Screen Share · Non-Activating"]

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

## 🎙️ Streaming ASR Engines

All providers implement the unified `StreamingASRSession` protocol and can be switched in **Settings → Streaming ASR**:

| Engine | Transport | Best For | Credentials |
| :--- | :--- | :--- | :--- |
| **Apple On-Device (Default)** | Native `SFSpeechRecognizer` audio buffer stream | Zero-config testing & offline mock interviews | System Speech permission only (no API key) |
| **Volcengine SeedASR 2.0** | Persistent `SAUC v3` bidirectional WebSocket (gzip binary frames) | Chinese & mixed CN/EN technical interviews with hotwords | `X-Api-Key` (or `App Key` + `Access Key`) |
| **Aliyun Bailian Fun-ASR** | Persistent DashScope duplex WebSocket (`fun-asr-realtime` / `paraformer-realtime-v2`) | Low-latency Mainland China streaming with auto-punctuation | `DASHSCOPE_API_KEY` |
| **OpenAI Realtime** | `wss://api.openai.com/v1/realtime?intent=transcription` (`gpt-4o-transcribe`) | English & bilingual technical interviews | OpenAI `API Key` |

---

## 🚀 Quick Start

### Option 1: Download DMG Installer (Recommended)

1. Download **`InterviewCopilot-v2.0.0-macOS-arm64.dmg`** from **[GitHub Releases](https://github.com/yuangelaoge/ai-interview-assistant/releases/latest)** (macOS 14.2+, Apple Silicon).
2. Open the `.dmg` and drag **`InterviewCopilot.app`** into **`Applications`**.
3. If macOS Gatekeeper blocks the unnotarized personal build on first launch, clear the quarantine attribute in Terminal:

```bash
xattr -cr /Applications/InterviewCopilot.app
```

### Option 2: Build from Source

Requires macOS 14.2+ (Apple Silicon) and Xcode Command Line Tools (`xcode-select --install`):

```bash
git clone https://github.com/yuangelaoge/ai-interview-assistant.git
cd ai-interview-assistant

chmod +x ./build.sh
./build.sh              # Build and sign build/InterviewCopilot.app
./build.sh --dmg        # Package distributable .dmg installer
./build.sh --install    # Build and install to ~/Applications/

open ./build/InterviewCopilot.app
```

### First-Run Steps

1. **Try Zero-Config Demo**: Click **Demo** on the top bar to preview live dual-track subtitles, teleprompter cards, and Markdown code blocks without any API keys.
2. **Verify Audio Tracks**: Click **Start Listening**, grant Microphone, System Audio, and Speech Recognition permissions, and verify both System and Mic level meters respond.
3. **Connect Models & Docs**: Open Settings (`⚙️`), apply one-click presets (**DeepSeek / Volcengine Ark / Aliyun Bailian / OpenAI / Gemini / Ollama**), test TTFT latency, and attach your PDF resume and local project folder.

---

## ⌨️ Global Shortcuts

Registered via Carbon `RegisterEventHotKey` — works globally across apps without requiring macOS Accessibility permissions:

| Shortcut | Action |
| :--- | :--- |
| `⌥⇧H` | Hide / show floating HUD (also restorable from menu bar) |
| `⌥⇧L` | Start / stop dual-track audio listening |
| `⌥⇧A` | Trigger parallel fast + deep answers for the active question |
| `⌥⇧S` | Capture screen region and send to vision model |

---

## 📂 Project Structure

```text
ai-interview-assistant/
├── Info.plist                              # Bundle metadata & audio/speech usage descriptions
├── build.sh                                # Compile, generate AppIcon.icns, sign, DMG & install
├── .github/workflows/macos-build.yml       # macOS native build & codesign verification CI
├── docs/logo.png                           # App icon source artwork
└── Sources/
    ├── main.swift                          # Application entry point
    ├── AppDelegate.swift                   # Menu bar status item & window lifecycle
    ├── Models/
    │   ├── AppConfig.swift                 # Config schema, ASR providers & LLM presets
    │   └── InterviewModels.swift           # Utterances, multi-turn history & trace models
    ├── Services/
    │   ├── DualAudioCaptureEngine.swift    # CoreAudio Process Tap + AVAudioEngine dual-track capture
    │   ├── StreamingASREngine.swift        # Apple / Volcengine SAUC v3 / Aliyun Fun-ASR / OpenAI Realtime
    │   ├── LLMClient.swift                 # OpenAI-compatible SSE streaming, vision & latency test
    │   ├── ContextAndCodeSearch.swift      # PDFKit multi-doc loader & full-text codebase search
    │   ├── InterviewController.swift       # State machine, parallel inference, memory & Markdown export
    │   ├── KeychainStore.swift             # macOS Keychain encrypted credential storage
    │   ├── ConfigManager.swift             # Non-secret local preference persistence
    │   └── GlobalHotkeyManager.swift       # Carbon global hotkey dispatcher
    └── UI/
        ├── FloatingPanelController.swift   # Stealth non-activating NSPanel window controller
        ├── HUDMainView.swift               # Compact teleprompter HUD & split-pane workspace
        ├── MarkdownView.swift              # Native Markdown renderer & copyable code blocks
        ├── SettingsView.swift              # Grouped macOS settings & permission/latency diagnostics
        └── Theme.swift                     # Frosted glass visuals, dual level meters & status chips
```

---

## 🔒 Security & Privacy

- **Keychain Storage**: All API keys are stored via `Security.framework` in **macOS Keychain** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), never in plaintext JSON or source files.
- **Least Privilege**: System audio capture uses audio-only CoreAudio Process Tap (no screen-recording prompt); global hotkeys use Carbon API (no Accessibility/keylogger permission); `screencapture -i` runs only when you press `⌥⇧S`.
- **Read-Only Codebase Search**: Repository search only reads permitted source files locally to assemble prompt context — it never executes shell commands or modifies files.
- **Usage Notice**: Intended for mock interview practice, speaking assistance, and post-interview review. Always follow applicable platform and employer policies.

---

## 📋 Version Notes (v1 → v2)

v2.0 is a native macOS rewrite replacing the early Windows Electron + React prototype:

| Area | v1 (Legacy Windows Electron) | v2 (Current Native macOS) |
| :--- | :--- | :--- |
| **Size & Memory** | Electron + Chromium (`~250 MB` bundle, `300 MB+` RAM) | Pure Swift native (`~2.3 MB` `.dmg`, `~70 MB` RAM) |
| **Audio Capture** | Mic-only (`ScriptProcessorNode`); blind to headphones | CoreAudio Process Tap + Mic dual-track separation |
| **ASR Pipeline** | 1s WAV slicing + polling / per-second WebSocket reconnect | Persistent single-session WebSocket (100ms PCM) + on-device option |
| **Window UX** | Fixed large window, steals focus, visible on screen share | Compact HUD + workspace modes, stealth `sharingType = .none`, non-activating |
| **Retrieval & LLMs** | Non-streaming fast answer, single `.md`/`.txt`, filename-only search | Parallel SSE streaming, multi-PDF/MD, full-text code search, memory & vision |
| **Credentials** | Plaintext JSON file | macOS Keychain |

The legacy v1 Electron codebase remains accessible in Git commit history.

---

## 🗺️ Roadmap

- [ ] **Per-App Audio Whitelist**: Select specific meeting apps (Zoom, Tencent Meeting, Feishu) to isolate interviewer audio from system notifications
- [ ] **Local Open-Source ASR Models**: Bundle WhisperKit / SenseVoice CoreML quantized models for high-accuracy offline CN/EN technical transcription
- [ ] **Role-Specific Prompt Presets**: Built-in templates for Backend, Frontend, Mobile, Algorithms, System Design, and Behavioral (STAR) interviews
- [ ] **Automated Universal Releases**: Tag-triggered GitHub Actions workflow building signed Universal Binary `.dmg` packages

---

## 📄 License

Released under the [MIT License](LICENSE).
