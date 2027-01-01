import Foundation

enum ASRProviderType: String, Codable, CaseIterable, Identifiable {
    case appleOnDevice = "apple-on-device"
    case volcengineSaucV3 = "volcengine-sauc-v3"
    case aliyunFunASR = "aliyun-fun-asr"
    case openAIRealtime = "openai-realtime"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .appleOnDevice:
            return "Apple 本地端侧流式（免费/零配置）"
        case .volcengineSaucV3:
            return "火山豆包 SeedASR 2.0（长连接双向流式）"
        case .aliyunFunASR:
            return "阿里云百炼 Fun-ASR / Qwen（长连接流式）"
        case .openAIRealtime:
            return "OpenAI 兼容 Realtime / Whisper"
        }
    }

    var badgeText: String {
        switch self {
        case .appleOnDevice: return "本地端侧"
        case .volcengineSaucV3: return "豆包双向流式"
        case .aliyunFunASR: return "百炼流式"
        case .openAIRealtime: return "OpenAI 流式"
        }
    }

    var summary: String {
        switch self {
        case .appleOnDevice:
            return "直接调用 Apple 端侧语音引擎，免 API Key、离线可用、开箱即测；中英混说复杂术语建议切换云端大模型 ASR。"
        case .volcengineSaucV3:
            return "单会话常驻 WebSocket 长连接，100ms 持续推帧，实时出字 + VAD 句尾二次精修（告别旧版 1 秒断连重连）。"
        case .aliyunFunASR:
            return "通过百炼 WebSocket 长连接流式识别，支持 fun-asr-realtime / paraformer-realtime-v2，国内低延迟稳定。"
        case .openAIRealtime:
            return "支持 OpenAI Realtime Transcription (WebSocket) 或兼容 /audio/transcriptions 接口，适合外企全英文面试。"
        }
    }
}

enum FastAnswerMode: String, Codable, CaseIterable, Identifiable {
    case context = "context"
    case zeroContext = "zero-context"

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .context: return "简历/JD 浅层上下文"
        case .zeroContext: return "零上下文极速通用"
        }
    }
}

enum DeepAnswerMode: String, Codable, CaseIterable, Identifiable {
    case context = "context"
    case codebase = "codebase"
    case hybrid = "hybrid"

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .context: return "长文档资料模式"
        case .codebase: return "代码仓库内容检索"
        case .hybrid: return "资料 + 代码库混合检索"
        }
    }
}

enum AudioCaptureSourceMode: String, Codable, CaseIterable, Identifiable {
    case dualTrack = "dual-track"
    case systemOnly = "system-only"
    case micOnly = "mic-only"

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .dualTrack: return "双轨分离（系统内录=面试官 + 麦克风=我）"
        case .systemOnly: return "仅系统内录（面试官声音）"
        case .micOnly: return "仅麦克风（环境拾音/自测）"
        }
    }
}

struct ModelEndpointConfig: Codable, Equatable {
    var baseURL: String
    var model: String
}

struct ModelPreset: Identifiable {
    let id: String
    let name: String
    let baseURL: String
    let fastModel: String
    let deepModel: String
    let visionModel: String
}

enum ModelPresets {
    static let all: [ModelPreset] = [
        ModelPreset(
            id: "deepseek",
            name: "DeepSeek 官方",
            baseURL: "https://api.deepseek.com/v1",
            fastModel: "deepseek-chat",
            deepModel: "deepseek-reasoner",
            visionModel: "deepseek-chat"
        ),
        ModelPreset(
            id: "volcengine",
            name: "火山方舟 Ark（豆包）",
            baseURL: "https://ark.cn-beijing.volces.com/api/v3",
            fastModel: "doubao-1-5-lite-32k-250115",
            deepModel: "doubao-1-5-pro-32k-250115",
            visionModel: "doubao-1-5-vision-pro-32k-250115"
        ),
        ModelPreset(
            id: "dashscope",
            name: "阿里云百炼（通义千问）",
            baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1",
            fastModel: "qwen-turbo",
            deepModel: "qwen-max",
            visionModel: "qwen-vl-max"
        ),
        ModelPreset(
            id: "openai",
            name: "OpenAI",
            baseURL: "https://api.openai.com/v1",
            fastModel: "gpt-4.1-mini",
            deepModel: "gpt-4.1",
            visionModel: "gpt-4.1"
        ),
        ModelPreset(
            id: "gemini",
            name: "Google Gemini (OpenAI 兼容)",
            baseURL: "https://generativelanguage.googleapis.com/v1beta/openai",
            fastModel: "gemini-2.5-flash",
            deepModel: "gemini-2.5-pro",
            visionModel: "gemini-2.5-flash"
        ),
        ModelPreset(
            id: "ollama",
            name: "本地 Ollama",
            baseURL: "http://127.0.0.1:11434/v1",
            fastModel: "qwen2.5:7b",
            deepModel: "qwen2.5:14b",
            visionModel: "llama3.2-vision"
        )
    ]
}

struct VolcengineSaucSettings: Codable, Equatable {
    var endpoint: String = "wss://openspeech.bytedance.com/api/v3/sauc/bigmodel_async"
    var resourceId: String = "volc.seedasr.sauc.duration"
    var modelName: String = "bigmodel"
    var enableNonstreamRefinement: Bool = true
    var language: String = "zh-CN"
}

struct AliyunFunASRSettings: Codable, Equatable {
    var endpoint: String = "wss://dashscope.aliyuncs.com/api-ws/v1/inference/"
    var model: String = "fun-asr-realtime"
    var sampleRate: Int = 16000
}

struct OpenAIASRSettings: Codable, Equatable {
    var endpoint: String = "wss://api.openai.com/v1/realtime?intent=transcription"
    var model: String = "gpt-4o-transcribe"
    var language: String = "zh"
}

struct AppConfig: Codable, Equatable {
    var asrProvider: ASRProviderType = .appleOnDevice
    var appleSpeechLocale: String = "zh-CN"
    var volcengineSauc: VolcengineSaucSettings = VolcengineSaucSettings()
    var aliyunFunASR: AliyunFunASRSettings = AliyunFunASRSettings()
    var openAIASR: OpenAIASRSettings = OpenAIASRSettings()

    var audioSourceMode: AudioCaptureSourceMode = .dualTrack
    var autoTriggerOnSilence: Bool = false
    var silencePauseSeconds: Double = 1.4

    var fastModel: ModelEndpointConfig = ModelEndpointConfig(
        baseURL: "https://api.deepseek.com/v1",
        model: "deepseek-chat"
    )
    var deepModel: ModelEndpointConfig = ModelEndpointConfig(
        baseURL: "https://api.deepseek.com/v1",
        model: "deepseek-chat"
    )
    var visionModel: ModelEndpointConfig = ModelEndpointConfig(
        baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1",
        model: "qwen-vl-max"
    )

    var fastAnswerMode: FastAnswerMode = .context
    var deepAnswerMode: DeepAnswerMode = .hybrid

    var contextDocumentPaths: [String] = []
    var codeWorkspacePath: String = ""
    var customHotwords: String = ""

    var stealthModeEnabled: Bool = true
    var hudOpacity: Double = 0.92
    var compactModeDefault: Bool = true
    var keepConversationMemory: Bool = true
}

enum SecretKey: String, CaseIterable {
    case volcengineApiKey = "volcengine_sauc_api_key"
    case volcengineAppKey = "volcengine_sauc_app_key"
    case volcengineAccessKey = "volcengine_sauc_access_key"
    case aliyunApiKey = "aliyun_funasr_api_key"
    case openAIAsrApiKey = "openai_asr_api_key"
    case fastModelApiKey = "fast_model_api_key"
    case deepModelApiKey = "deep_model_api_key"
    case visionModelApiKey = "vision_model_api_key"
}

struct SecretSnapshot: Equatable {
    var volcengineApiKey: String = ""
    var volcengineAppKey: String = ""
    var volcengineAccessKey: String = ""
    var aliyunApiKey: String = ""
    var openAIAsrApiKey: String = ""
    var fastModelApiKey: String = ""
    var deepModelApiKey: String = ""
    var visionModelApiKey: String = ""
}
