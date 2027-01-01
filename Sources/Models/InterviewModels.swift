import Foundation

enum SpeakerTrack: String, Codable, Hashable {
    case interviewer = "interviewer"
    case candidate = "candidate"
    case manual = "manual"

    var label: String {
        switch self {
        case .interviewer: return "面试官"
        case .candidate: return "我"
        case .manual: return "手动/截屏"
        }
    }
}

enum PipelineStatus: Equatable {
    case idle
    case connecting
    case listening
    case thinking
    case streaming
    case ready
    case error(String)

    var label: String {
        switch self {
        case .idle: return "待机"
        case .connecting: return "连接中"
        case .listening: return "监听中"
        case .thinking: return "思考中"
        case .streaming: return "输出中"
        case .ready: return "就绪"
        case .error: return "异常"
        }
    }

    var isActive: Bool {
        switch self {
        case .connecting, .listening, .thinking, .streaming: return true
        default: return false
        }
    }
}

struct TranscriptUtterance: Identifiable, Equatable {
    let id: UUID
    let track: SpeakerTrack
    var text: String
    var isFinal: Bool
    let timestamp: Date
    var isCandidateQuestion: Bool

    init(
        id: UUID = UUID(),
        track: SpeakerTrack,
        text: String,
        isFinal: Bool,
        timestamp: Date = Date(),
        isCandidateQuestion: Bool = false
    ) {
        self.id = id
        self.track = track
        self.text = text
        self.isFinal = isFinal
        self.timestamp = timestamp
        self.isCandidateQuestion = isCandidateQuestion
    }
}

struct AgentTraceStep: Identifiable, Equatable {
    let id: UUID
    let icon: String
    let title: String
    let detail: String

    init(id: UUID = UUID(), icon: String, title: String, detail: String) {
        self.id = id
        self.icon = icon
        self.title = title
        self.detail = detail
    }
}

struct InterviewTurn: Identifiable, Equatable {
    let id: UUID
    var question: String
    var fastAnswer: String
    var deepAnswer: String
    var fastStatus: PipelineStatus
    var deepStatus: PipelineStatus
    var fastLatencyMs: Int?
    var deepLatencyMs: Int?
    var trace: [AgentTraceStep]
    var isVisionSolve: Bool
    let createdAt: Date

    init(
        id: UUID = UUID(),
        question: String,
        fastAnswer: String = "",
        deepAnswer: String = "",
        fastStatus: PipelineStatus = .idle,
        deepStatus: PipelineStatus = .idle,
        fastLatencyMs: Int? = nil,
        deepLatencyMs: Int? = nil,
        trace: [AgentTraceStep] = [],
        isVisionSolve: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.question = question
        self.fastAnswer = fastAnswer
        self.deepAnswer = deepAnswer
        self.fastStatus = fastStatus
        self.deepStatus = deepStatus
        self.fastLatencyMs = fastLatencyMs
        self.deepLatencyMs = deepLatencyMs
        self.trace = trace
        self.isVisionSolve = isVisionSolve
        self.createdAt = createdAt
    }
}

enum QuestionHeuristics {
    private static let zhPatterns = [
        "什么", "怎么", "如何", "为什么", "是否", "能不能", "可不可以",
        "介绍一下", "说一下", "讲一下", "解释", "区别", "原理", "难点",
        "亮点", "怎么设计", "如何实现", "优化", "排查", "底层"
    ]

    private static let enPatterns = [
        "what ", "why ", "how ", "when ", "where ", "which ",
        "could you", "can you", "tell me", "explain ", "describe ", "difference between"
    ]

    static func isLikelyQuestion(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return false }
        if trimmed.contains("?") || trimmed.contains("？") { return true }
        let lower = trimmed.lowercased()
        if zhPatterns.contains(where: { trimmed.contains($0) }) { return true }
        if enPatterns.contains(where: { lower.contains($0) }) { return true }
        return false
    }
}
