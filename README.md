<div align="center">

<p>
  <img src="docs/logo.png" width="128" height="128" alt="AI 面试助手 Logo" />
</p>

<h1>AI Interview Assistant · AI 面试助手</h1>

<p>
  <strong>Windows 桌面置顶悬浮窗 · 实时语音转写与双模型两段式技术面试辅助工具</strong>
</p>

<p>
  <img src="https://img.shields.io/badge/Platform-Windows-0078D6?style=flat-square&logo=windows&logoColor=white" alt="Windows" />
  <img src="https://img.shields.io/badge/Electron-39-47848F?style=flat-square&logo=electron&logoColor=white" alt="Electron" />
  <img src="https://img.shields.io/badge/React-TypeScript-61DAFB?style=flat-square&logo=react&logoColor=black" alt="React" />
  <img src="https://img.shields.io/badge/Vite-7-646CFF?style=flat-square&logo=vite&logoColor=white" alt="Vite" />
  <img src="https://img.shields.io/badge/LLM-OpenAI%20Compatible-10A37F?style=flat-square&logo=openai&logoColor=white" alt="OpenAI Compatible" />
</p>

<p>
  <a href="#-工作流与核心理念">工作流</a> •
  <a href="#-功能特性">功能特性</a> •
  <a href="#-快速开始">快速开始</a> •
  <a href="#-配置与环境变量">配置指南</a> •
  <a href="#-安全与边界">安全与边界</a>
</p>

</div>

---

## ⚡ 工作流与核心理念

技术面试中最大的痛点在于：**等大模型把整篇长答案吐完，现场冷场已经太久了**。  
本项目采用 **「手动两段式收题 + 快慢双模型协同」** 设计，兼顾「秒级破冰」与「深度展开」：

```mermaid
flowchart LR
    A["🎙️ 麦克风实时采集"] --> B["🗣️ 语音转写 ASR<br/>OpenAI Whisper / 火山引擎"]
    B --> C{"第 1 次点击停止"}
    C --> D["⚡ 快答小模型<br/>2~4 句极速破冰短答"]
    B --> E{"第 2 次点击停止"}
    E --> F["📚 上下文 / 只读代码仓库扫描"]
    F --> G["🧠 深答大模型<br/>流式输出结构化完整回答"]
```

---

## ✨ 功能特性

| 维度 | 核心能力 |
| :--- | :--- |
| **🪟 置顶悬浮窗** | 基于 Electron + React 构建的轻量 Windows 桌面悬浮窗，支持窗口置顶显示，不打断面试主界面。 |
| **🎯 两段式收题** | 第 1 次停止立即触发快答小模型给出 2–4 句稳妥要点；第 2 次停止将完整问题交给深答大模型流式补全。 |
| **⚡ 双模式快答** | **零上下文模式**（直接生成稳妥短答） / **轻量上下文模式**（读取单个 `.md` 或 `.txt`，上限约 10k 字符，适合放简历与 JD）。 |
| **🧠 双模式深答** | **长上下文模式**（读取单个 `.md` / `.txt`，上限约 256k 字符，适合项目架构与难点复盘） / **只读代码仓库模式**（扫描目录树、检索相关源码片段后回答，不执行命令、不修改文件）。 |
| **🔌 三路独立配置** | 快答模型、深答模型、语音识别（ASR）三套接口与密钥完全解耦，模型默认遵循 OpenAI 兼容协议，ASR 支持 OpenAI 兼容接口及火山引擎 LAS / 实验性流式 ASR。 |
| **🌊 流式实时呈现** | 深答阶段支持 Token 级流式追加渲染，降低等待焦虑。 |

---

## 🛠️ 技术栈

- **桌面端与前端**：Electron 39 · React · TypeScript 5.9 · Vite 7 · Lucide Icons
- **模型与通信**：OpenAI Compatible SDK (`openai`) · WebSocket (`ws`) · Volcengine ASR · Zod 4
- **质量保障**：Vitest · Testing Library · Electron Builder (`nsis`)

---

## 🚀 快速开始

### 环境要求

- Windows 10 / 11
- Node.js `>= 20` 与 npm

### 安装与运行

```bash
# 1. 克隆仓库并安装依赖
git clone https://github.com/yuangelaoge/ai-interview-assistant.git
cd ai-interview-assistant
npm install

# 2. （可选）复制环境变量模板并填写密钥
cp .env.example .env

# 3. 启动开发环境
npm run dev
```

### 常用开发与打包命令

| 命令 | 说明 |
| :--- | :--- |
| `npm run dev` | 启动 Vite 渲染进程与 Electron 主进程开发模式 |
| `npm run typecheck` | 执行主进程与渲染进程双端 TypeScript 类型检查 |
| `npm test` | 运行 Vitest 自动化测试套件 |
| `npm run build` | 编译 Electron 主进程与前端静态产物 |
| `npm run package` | 使用 `electron-builder` 打包本地 Windows 应用目录（输出至 `release/`） |

---

## ⚙️ 配置与环境变量

你可以在应用右上角的 **设置面板** 中可视化填写所有 API，配置仅保存在本机 Electron 用户数据目录，不会写入仓库源码。

> [!TIP]
> 配置生效优先级：**本机设置面板配置 > `.env` 环境变量 > 默认空配置**。`.env` 已被 `.gitignore` 忽略。

<details>
<summary><strong>点击展开完整环境变量清单（.env）</strong></summary>

#### 快答小模型（Fast Model）
```bash
AI_INTERVIEW_FAST_MODEL_BASE_URL=https://api.deepseek.com
AI_INTERVIEW_FAST_MODEL_API_KEY=
AI_INTERVIEW_FAST_MODEL_NAME=deepseek-v4-flash
```

#### 深答大模型（Deep Model）
```bash
AI_INTERVIEW_DEEP_MODEL_BASE_URL=https://api.openai.com/v1
AI_INTERVIEW_DEEP_MODEL_API_KEY=
AI_INTERVIEW_DEEP_MODEL_NAME=gpt-4.1
```

#### OpenAI 兼容语音识别（ASR）
```bash
AI_INTERVIEW_ASR_OPENAI_BASE_URL=https://api.openai.com/v1
AI_INTERVIEW_ASR_OPENAI_API_KEY=
AI_INTERVIEW_ASR_OPENAI_MODEL=whisper-1
```

#### 火山引擎 LAS ASR
```bash
AI_INTERVIEW_VOLCENGINE_LAS_ENDPOINT=https://operator.las.cn-beijing.volces.com/api/v1
AI_INTERVIEW_VOLCENGINE_LAS_API_KEY=
AI_INTERVIEW_VOLCENGINE_LAS_APP_KEY=
AI_INTERVIEW_VOLCENGINE_LAS_ACCESS_KEY=
AI_INTERVIEW_VOLCENGINE_LAS_RESOURCE_ID=las_asr
AI_INTERVIEW_VOLCENGINE_LAS_MODEL_NAME=bigmodel
```

#### 火山引擎流式 ASR（实验性）
```bash
AI_INTERVIEW_VOLCENGINE_SAUC_ENDPOINT=wss://openspeech.bytedance.com/api/v3/sauc/bigmodel_async
AI_INTERVIEW_VOLCENGINE_SAUC_API_KEY=
AI_INTERVIEW_VOLCENGINE_SAUC_APP_KEY=
AI_INTERVIEW_VOLCENGINE_SAUC_ACCESS_KEY=
AI_INTERVIEW_VOLCENGINE_SAUC_RESOURCE_ID=volc.seedasr.sauc.duration
AI_INTERVIEW_VOLCENGINE_SAUC_MODEL_NAME=bigmodel
```

</details>

### 上下文文件设计建议

上下文模式刻意限定为 **单个 `.md` 或 `.txt` 文件**，以防止误把整目录私密文件发往第三方模型，同时让延迟更可控：
- **快答上下文（≤ 10k 字符）**：个人简历、岗位 JD、核心项目 30 秒简介、高频八股速查。
- **深答上下文（≤ 256k 字符）**：系统架构设计、关键技术选型对比、线上故障与性能调优复盘。

---

## 🔒 安全与边界

### 密钥安全检查

- 仓库默认配置中的所有 `apiKey` / `accessKey` 均为空字符串；`.env*`、`dist/`、`release/` 与本地配置均已加入 `.gitignore`。
- 二次开发或提交代码前，建议运行以下扫描确认无真实密钥泄漏：

```bash
rg -n --hidden --glob '!node_modules/**' --glob '!dist/**' --glob '!release/**' \
  "sk-|apiKey|accessKey|Bearer|token|secret|password|X-Api-Key" .
```

### 当前 MVP 边界

- 仅采集麦克风环境音，暂不采集系统回环音频（Loopback）。
- 纯本地运行，无账号体系、无云端同步、无内置向量数据库。
- 识别准确度取决于麦克风收音质量与所选 ASR 服务商能力；火山流式 ASR 为实验性接入。
- 代码仓库模式严格只读（仅列目录、搜索与读片段，不执行任何命令或测试）。
