import AVFoundation
import Foundation
import Speech
import zlib

struct ASRTranscriptEvent {
    let track: SpeakerTrack
    let text: String
    let isFinal: Bool
}

protocol StreamingASRSession: AnyObject {
    var onEvent: ((ASRTranscriptEvent) -> Void)? { get set }
    var onError: ((String) -> Void)? { get set }
    func start() async throws
    func feed(frame: AudioPCMFrame)
    func stop()
}

enum StreamingASRFactory {
    static func createSession(
        track: SpeakerTrack,
        config: AppConfig,
        secrets: SecretSnapshot
    ) -> StreamingASRSession {
        switch config.asrProvider {
        case .appleOnDevice:
            return AppleOnDeviceASRSession(track: track, localeIdentifier: config.appleSpeechLocale)
        case .volcengineSaucV3:
            return VolcengineSaucV3Session(
                track: track,
                settings: config.volcengineSauc,
                apiKey: secrets.volcengineApiKey,
                appKey: secrets.volcengineAppKey,
                accessKey: secrets.volcengineAccessKey,
                hotwords: config.customHotwords
            )
        case .aliyunFunASR:
            return AliyunFunASRSession(
                track: track,
                settings: config.aliyunFunASR,
                apiKey: secrets.aliyunApiKey
            )
        case .openAIRealtime:
            return OpenAIRealtimeASRSession(
                track: track,
                settings: config.openAIASR,
                apiKey: secrets.openAIAsrApiKey
            )
        }
    }
}

// MARK: - 1. Apple On-Device Speech Streaming (Zero API Key)

final class AppleOnDeviceASRSession: StreamingASRSession {
    var onEvent: ((ASRTranscriptEvent) -> Void)?
    var onError: ((String) -> Void)?

    private let track: SpeakerTrack
    private let localeIdentifier: String
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var isStopped = false
    private var lastCommittedLength = 0
    private var latestFullText = ""
    private var silenceTimer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "cn.yuangelaoge.asr.apple")

    init(track: SpeakerTrack, localeIdentifier: String) {
        self.track = track
        self.localeIdentifier = localeIdentifier
    }

    func start() async throws {
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { auth in
                continuation.resume(returning: auth)
            }
        }
        guard status == .authorized else {
            throw NSError(domain: "AppleASR", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "语音识别权限未授权，请在「系统设置 → 隐私与安全性 → 语音识别」中允许"
            ])
        }

        let rec = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)) ?? SFSpeechRecognizer()
        guard let rec, rec.isAvailable else {
            throw NSError(domain: "AppleASR", code: -2, userInfo: [
                NSLocalizedDescriptionKey: "Apple 本地语音识别当前不可用（Locale: \(localeIdentifier)）"
            ])
        }
        self.recognizer = rec
        self.isStopped = false
        startNewRecognitionTask()
    }

    private func startNewRecognitionTask() {
        guard !isStopped, let recognizer else { return }
        task?.cancel()
        lastCommittedLength = 0
        latestFullText = ""

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            req.requiresOnDeviceRecognition = true
        }
        req.addsPunctuation = true
        self.request = req

        self.task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            guard let self, !self.isStopped else { return }
            if let result {
                let full = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                self.latestFullText = full
                if !full.isEmpty {
                    let delta = self.extractActiveSegment(from: full)
                    if !delta.isEmpty {
                        self.onEvent?(ASRTranscriptEvent(track: self.track, text: delta, isFinal: result.isFinal))
                        self.scheduleSilenceFinalize(textSnapshot: delta)
                    }
                }
                if result.isFinal {
                    self.startNewRecognitionTask()
                }
            } else if let error {
                let nsErr = error as NSError
                // Apple speech tasks naturally reset after ~60s or silence; restart cleanly
                if nsErr.code == 1110 || nsErr.code == 216 || nsErr.code == 301 {
                    self.startNewRecognitionTask()
                } else {
                    self.onError?("Apple 端侧识别提示：\(error.localizedDescription)")
                }
            }
        }
    }

    private func extractActiveSegment(from full: String) -> String {
        guard full.count > lastCommittedLength else { return "" }
        let idx = full.index(full.startIndex, offsetBy: min(lastCommittedLength, full.count))
        return String(full[idx...]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func scheduleSilenceFinalize(textSnapshot: String) {
        silenceTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 1.45)
        timer.setEventHandler { [weak self] in
            guard let self, !self.isStopped else { return }
            let trimmed = textSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            self.lastCommittedLength = self.latestFullText.count
            self.onEvent?(ASRTranscriptEvent(track: self.track, text: trimmed, isFinal: true))
        }
        timer.resume()
        silenceTimer = timer
    }

    func feed(frame: AudioPCMFrame) {
        guard !isStopped, let avBuffer = frame.avBuffer else { return }
        request?.append(avBuffer)
    }

    func stop() {
        isStopped = true
        silenceTimer?.cancel()
        silenceTimer = nil
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
    }
}

// MARK: - 2. Volcengine SeedASR 2.0 SAUC v3 (True Persistent Bidirectional Streaming WebSocket)

final class VolcengineSaucV3Session: StreamingASRSession {
    var onEvent: ((ASRTranscriptEvent) -> Void)?
    var onError: ((String) -> Void)?

    private let track: SpeakerTrack
    private let settings: VolcengineSaucSettings
    private let apiKey: String
    private let appKey: String
    private let accessKey: String
    private let hotwords: String

    private var webSocket: URLSessionWebSocketTask?
    private var session: URLSession?
    private var isStopped = false
    private var committedUtteranceCount = 0
    private let sendQueue = DispatchQueue(label: "cn.yuangelaoge.asr.volc.send")

    init(
        track: SpeakerTrack,
        settings: VolcengineSaucSettings,
        apiKey: String,
        appKey: String,
        accessKey: String,
        hotwords: String
    ) {
        self.track = track
        self.settings = settings
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.appKey = appKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.accessKey = accessKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.hotwords = hotwords
    }

    func start() async throws {
        guard let url = URL(string: settings.endpoint.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw NSError(domain: "VolcengineSAUC", code: -1, userInfo: [NSLocalizedDescriptionKey: "火山 SAUC WebSocket 地址无效"])
        }
        guard !apiKey.isEmpty || (!appKey.isEmpty && !accessKey.isEmpty) else {
            throw NSError(domain: "VolcengineSAUC", code: -2, userInfo: [NSLocalizedDescriptionKey: "请先在设置中填写火山流式 ASR 的 X-Api-Key（或 App Key + Access Key）"])
        }

        let requestId = UUID().uuidString
        var req = URLRequest(url: url)
        req.setValue(settings.resourceId, forHTTPHeaderField: "X-Api-Resource-Id")
        req.setValue(requestId, forHTTPHeaderField: "X-Api-Request-Id")
        req.setValue("-1", forHTTPHeaderField: "X-Api-Sequence")
        req.setValue(requestId, forHTTPHeaderField: "X-Api-Connect-Id")
        if !apiKey.isEmpty {
            req.setValue(apiKey, forHTTPHeaderField: "X-Api-Key")
        } else {
            req.setValue(appKey, forHTTPHeaderField: "X-Api-App-Key")
            req.setValue(accessKey, forHTTPHeaderField: "X-Api-Access-Key")
        }

        let urlSession = URLSession(configuration: .default)
        let ws = urlSession.webSocketTask(with: req)
        self.session = urlSession
        self.webSocket = ws
        self.isStopped = false
        self.committedUtteranceCount = 0
        ws.resume()

        // Send initial FullClientRequest over the persistent connection (ONCE per session!)
        var requestBody: [String: Any] = [
            "model_name": settings.modelName.isEmpty ? "bigmodel" : settings.modelName,
            "enable_itn": true,
            "enable_punc": true,
            "enable_ddc": true,
            "show_utterances": true,
            "enable_nonstream": settings.enableNonstreamRefinement
        ]

        let trimmedHotwords = hotwords
            .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !trimmedHotwords.isEmpty {
            let corpusPayload: [String: Any] = ["hotwords": trimmedHotwords.map { ["word": $0] }]
            if let corpusData = try? JSONSerialization.data(withJSONObject: corpusPayload),
               let corpusString = String(data: corpusData, encoding: .utf8) {
                requestBody["corpus"] = ["context": corpusString]
            }
        }

        let initPayload: [String: Any] = [
            "user": ["uid": "interview-copilot-mac"],
            "audio": [
                "format": "pcm",
                "codec": "raw",
                "rate": 16000,
                "bits": 16,
                "channel": 1,
                "language": settings.language
            ],
            "request": requestBody
        ]

        let jsonData = try JSONSerialization.data(withJSONObject: initPayload)
        let compressed = GzipHelper.compress(jsonData)
        let frame = buildSaucFrame(messageType: 0b0001, flags: 0b0000, serialization: 0b0001, compression: 0b0001, payload: compressed)
        try await ws.send(.data(frame))

        receiveLoop()
    }

    func feed(frame: AudioPCMFrame) {
        guard !isStopped, !frame.pcm16kMono.isEmpty else { return }
        let pcm = frame.pcm16kMono
        sendQueue.async { [weak self] in
            guard let self, !self.isStopped, let ws = self.webSocket else { return }
            let compressed = GzipHelper.compress(pcm)
            let packet = self.buildSaucFrame(messageType: 0b0010, flags: 0b0000, serialization: 0b0000, compression: 0b0001, payload: compressed)
            ws.send(.data(packet)) { _ in }
        }
    }

    func stop() {
        guard !isStopped else { return }
        isStopped = true
        if let ws = webSocket {
            let emptyCompressed = GzipHelper.compress(Data())
            let finalPacket = buildSaucFrame(messageType: 0b0010, flags: 0b0010, serialization: 0b0000, compression: 0b0001, payload: emptyCompressed)
            ws.send(.data(finalPacket)) { _ in
                ws.cancel(with: .normalClosure, reason: nil)
            }
        }
        webSocket = nil
        session?.invalidateAndCancel()
        session = nil
    }

    private func receiveLoop() {
        webSocket?.receive { [weak self] result in
            guard let self, !self.isStopped else { return }
            switch result {
            case .success(let message):
                if case .data(let data) = message {
                    self.handleServerFrame(data)
                }
                self.receiveLoop()
            case .failure(let error):
                if !self.isStopped {
                    self.onError?("火山长连接 ASR 中断：\(error.localizedDescription)")
                }
            }
        }
    }

    private func handleServerFrame(_ frame: Data) {
        guard frame.count >= 8 else { return }
        let headerWords = Int(frame[0] & 0x0f)
        let messageType = frame[1] >> 4
        let flags = frame[1] & 0x0f
        let compression = frame[2] & 0x0f
        var offset = headerWords * 4

        if messageType == 0b1111 { // Error response
            guard frame.count >= offset + 8 else { return }
            offset += 4
            let size = Int(readUInt32BE(frame, at: offset))
            offset += 4
            if frame.count >= offset + size {
                let errText = String(data: frame.subdata(in: offset..<(offset + size)), encoding: .utf8) ?? "未知服务端错误"
                onError?("火山 ASR 错误：\(errText)")
            }
            return
        }

        guard messageType == 0b1001 else { return } // Full server response
        if flags == 0b0001 || flags == 0b0011 {
            offset += 4 // sequence number
        }
        guard frame.count >= offset + 4 else { return }
        let payloadSize = Int(readUInt32BE(frame, at: offset))
        offset += 4
        guard frame.count >= offset + payloadSize else { return }

        let rawPayload = frame.subdata(in: offset..<(offset + payloadSize))
        let jsonBytes = (compression == 0b0001) ? (GzipHelper.decompress(rawPayload) ?? rawPayload) : rawPayload
        guard let obj = try? JSONSerialization.jsonObject(with: jsonBytes) as? [String: Any],
              let resultObj = obj["result"] as? [String: Any] else { return }

        if let utterances = resultObj["utterances"] as? [[String: Any]], !utterances.isEmpty {
            let definiteUtterances = utterances.filter { ($0["definite"] as? Bool) == true }
            if definiteUtterances.count > committedUtteranceCount {
                for idx in committedUtteranceCount..<definiteUtterances.count {
                    let text = (definiteUtterances[idx]["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !text.isEmpty {
                        onEvent?(ASRTranscriptEvent(track: track, text: text, isFinal: true))
                    }
                }
                committedUtteranceCount = definiteUtterances.count
            }
            if let last = utterances.last, (last["definite"] as? Bool) != true {
                let draft = (last["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !draft.isEmpty {
                    onEvent?(ASRTranscriptEvent(track: track, text: draft, isFinal: false))
                }
            }
        } else if let text = resultObj["text"] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            onEvent?(ASRTranscriptEvent(track: track, text: text.trimmingCharacters(in: .whitespacesAndNewlines), isFinal: false))
        }
    }

    private func buildSaucFrame(messageType: UInt8, flags: UInt8, serialization: UInt8, compression: UInt8, payload: Data) -> Data {
        var data = Data()
        data.append((0b0001 << 4) | 0b0001)
        data.append((messageType << 4) | flags)
        data.append((serialization << 4) | compression)
        data.append(0x00)
        var sizeBE = UInt32(payload.count).bigEndian
        withUnsafeBytes(of: &sizeBE) { data.append(contentsOf: $0) }
        data.append(payload)
        return data
    }

    private func readUInt32BE(_ data: Data, at offset: Int) -> UInt32 {
        var value: UInt32 = 0
        _ = withUnsafeMutableBytes(of: &value) { dst in
            data.copyBytes(to: dst, from: offset..<(offset + 4))
        }
        return UInt32(bigEndian: value)
    }
}

// MARK: - 3. Aliyun DashScope Fun-ASR / Paraformer Persistent Streaming WebSocket

final class AliyunFunASRSession: StreamingASRSession {
    var onEvent: ((ASRTranscriptEvent) -> Void)?
    var onError: ((String) -> Void)?

    private let track: SpeakerTrack
    private let settings: AliyunFunASRSettings
    private let apiKey: String
    private var webSocket: URLSessionWebSocketTask?
    private var session: URLSession?
    private var taskId = UUID().uuidString.replacingOccurrences(of: "-", with: "")
    private var isStopped = false

    init(track: SpeakerTrack, settings: AliyunFunASRSettings, apiKey: String) {
        self.track = track
        self.settings = settings
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func start() async throws {
        guard !apiKey.isEmpty else {
            throw NSError(domain: "AliyunFunASR", code: -1, userInfo: [NSLocalizedDescriptionKey: "请先在设置中填写阿里云百炼 API Key"])
        }
        guard let url = URL(string: settings.endpoint) else {
            throw NSError(domain: "AliyunFunASR", code: -2, userInfo: [NSLocalizedDescriptionKey: "百炼 WebSocket 地址无效"])
        }

        var req = URLRequest(url: url)
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let urlSession = URLSession(configuration: .default)
        let ws = urlSession.webSocketTask(with: req)
        self.session = urlSession
        self.webSocket = ws
        self.isStopped = false
        self.taskId = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        ws.resume()

        let runTask: [String: Any] = [
            "header": [
                "action": "run-task",
                "task_id": taskId,
                "streaming": "duplex"
            ],
            "payload": [
                "task_group": "audio",
                "task": "asr",
                "function": "recognition",
                "model": settings.model,
                "parameters": [
                    "format": "pcm",
                    "sample_rate": settings.sampleRate,
                    "semantic_punctuation_enabled": true
                ],
                "input": [:]
            ]
        ]

        let data = try JSONSerialization.data(withJSONObject: runTask)
        if let str = String(data: data, encoding: .utf8) {
            try await ws.send(.string(str))
        }
        receiveLoop()
    }

    func feed(frame: AudioPCMFrame) {
        guard !isStopped, !frame.pcm16kMono.isEmpty else { return }
        webSocket?.send(.data(frame.pcm16kMono)) { _ in }
    }

    func stop() {
        guard !isStopped else { return }
        isStopped = true
        let finish: [String: Any] = [
            "header": ["action": "finish-task", "task_id": taskId, "streaming": "duplex"],
            "payload": ["input": [:]]
        ]
        if let data = try? JSONSerialization.data(withJSONObject: finish),
           let str = String(data: data, encoding: .utf8) {
            webSocket?.send(.string(str)) { [weak self] _ in
                self?.webSocket?.cancel(with: .normalClosure, reason: nil)
            }
        } else {
            webSocket?.cancel(with: .normalClosure, reason: nil)
        }
        webSocket = nil
        session?.invalidateAndCancel()
        session = nil
    }

    private func receiveLoop() {
        webSocket?.receive { [weak self] result in
            guard let self, !self.isStopped else { return }
            switch result {
            case .success(let message):
                if case .string(let str) = message, let data = str.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let header = obj["header"] as? [String: Any] {
                    let event = header["event"] as? String ?? ""
                    if event == "result-generated",
                       let payload = obj["payload"] as? [String: Any],
                       let output = payload["output"] as? [String: Any],
                       let sentence = output["sentence"] as? [String: Any],
                       let text = sentence["text"] as? String {
                        let isFinal = (sentence["sentence_end"] as? Bool) ?? false
                        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            self.onEvent?(ASRTranscriptEvent(track: self.track, text: trimmed, isFinal: isFinal))
                        }
                    } else if event == "task-failed" {
                        let msg = header["error_message"] as? String ?? "百炼流式识别失败"
                        self.onError?(msg)
                    }
                }
                self.receiveLoop()
            case .failure(let error):
                if !self.isStopped {
                    self.onError?("百炼长连接中断：\(error.localizedDescription)")
                }
            }
        }
    }
}

// MARK: - 4. OpenAI Realtime Transcription Persistent WebSocket

final class OpenAIRealtimeASRSession: StreamingASRSession {
    var onEvent: ((ASRTranscriptEvent) -> Void)?
    var onError: ((String) -> Void)?

    private let track: SpeakerTrack
    private let settings: OpenAIASRSettings
    private let apiKey: String
    private var webSocket: URLSessionWebSocketTask?
    private var session: URLSession?
    private var isStopped = false
    private var draftText = ""

    init(track: SpeakerTrack, settings: OpenAIASRSettings, apiKey: String) {
        self.track = track
        self.settings = settings
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func start() async throws {
        guard !apiKey.isEmpty else {
            throw NSError(domain: "OpenAIRealtime", code: -1, userInfo: [NSLocalizedDescriptionKey: "请先在设置中填写 OpenAI ASR API Key"])
        }
        guard let url = URL(string: settings.endpoint) else {
            throw NSError(domain: "OpenAIRealtime", code: -2, userInfo: [NSLocalizedDescriptionKey: "OpenAI Realtime 地址无效"])
        }

        var req = URLRequest(url: url)
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("realtime=v1", forHTTPHeaderField: "OpenAI-Beta")

        let urlSession = URLSession(configuration: .default)
        let ws = urlSession.webSocketTask(with: req)
        self.session = urlSession
        self.webSocket = ws
        self.isStopped = false
        self.draftText = ""
        ws.resume()

        let sessionUpdate: [String: Any] = [
            "type": "transcription_session.update",
            "session": [
                "input_audio_format": "pcm16",
                "input_audio_transcription": [
                    "model": settings.model,
                    "language": settings.language
                ],
                "turn_detection": [
                    "type": "server_vad",
                    "silence_duration_ms": 650
                ]
            ]
        ]
        if let data = try? JSONSerialization.data(withJSONObject: sessionUpdate),
           let str = String(data: data, encoding: .utf8) {
            try await ws.send(.string(str))
        }
        receiveLoop()
    }

    func feed(frame: AudioPCMFrame) {
        guard !isStopped, !frame.pcm16kMono.isEmpty else { return }
        let msg: [String: Any] = [
            "type": "input_audio_buffer.append",
            "audio": frame.pcm16kMono.base64EncodedString()
        ]
        if let data = try? JSONSerialization.data(withJSONObject: msg),
           let str = String(data: data, encoding: .utf8) {
            webSocket?.send(.string(str)) { _ in }
        }
    }

    func stop() {
        isStopped = true
        webSocket?.cancel(with: .normalClosure, reason: nil)
        webSocket = nil
        session?.invalidateAndCancel()
        session = nil
    }

    private func receiveLoop() {
        webSocket?.receive { [weak self] result in
            guard let self, !self.isStopped else { return }
            switch result {
            case .success(let message):
                if case .string(let str) = message, let data = str.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let type = obj["type"] as? String {
                    if type == "conversation.item.input_audio_transcription.delta",
                       let delta = obj["delta"] as? String {
                        self.draftText += delta
                        self.onEvent?(ASRTranscriptEvent(track: self.track, text: self.draftText, isFinal: false))
                    } else if type == "conversation.item.input_audio_transcription.completed",
                              let transcript = obj["transcript"] as? String {
                        self.draftText = ""
                        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            self.onEvent?(ASRTranscriptEvent(track: self.track, text: trimmed, isFinal: true))
                        }
                    } else if type == "error", let errObj = obj["error"] as? [String: Any] {
                        self.onError?(errObj["message"] as? String ?? "OpenAI Realtime 转写异常")
                    }
                }
                self.receiveLoop()
            case .failure(let error):
                if !self.isStopped {
                    self.onError?("OpenAI Realtime 连接中断：\(error.localizedDescription)")
                }
            }
        }
    }
}

// MARK: - Zlib Gzip Helper (for Volcengine SAUC v3 binary frames)

enum GzipHelper {
    static func compress(_ data: Data) -> Data {
        var stream = z_stream()
        let status = deflateInit2_(
            &stream,
            Z_DEFAULT_COMPRESSION,
            Z_DEFLATED,
            MAX_WBITS + 16,
            MAX_MEM_LEVEL,
            Z_DEFAULT_STRATEGY,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard status == Z_OK else { return data }
        defer { deflateEnd(&stream) }

        var output = Data(count: max(64, data.count + 64))
        var totalOut = 0

        data.withUnsafeBytes { rawIn in
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: rawIn.bindMemory(to: Bytef.self).baseAddress)
            stream.avail_in = uInt(data.count)

            repeat {
                if totalOut >= output.count {
                    output.count += 1024
                }
                let outCount = output.count
                output.withUnsafeMutableBytes { rawOut in
                    let base = rawOut.bindMemory(to: Bytef.self).baseAddress!
                    stream.next_out = base.advanced(by: totalOut)
                    stream.avail_out = uInt(outCount - totalOut)
                    deflate(&stream, Z_FINISH)
                    totalOut = Int(stream.total_out)
                }
            } while stream.avail_out == 0
        }

        output.count = totalOut
        return output
    }

    static func decompress(_ data: Data) -> Data? {
        guard !data.isEmpty else { return Data() }
        var stream = z_stream()
        let status = inflateInit2_(
            &stream,
            MAX_WBITS + 32,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard status == Z_OK else { return nil }
        defer { inflateEnd(&stream) }

        var output = Data(count: max(256, data.count * 4))
        var totalOut = 0
        var ret: Int32 = Z_OK

        data.withUnsafeBytes { rawIn in
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: rawIn.bindMemory(to: Bytef.self).baseAddress)
            stream.avail_in = uInt(data.count)

            repeat {
                if totalOut >= output.count {
                    output.count *= 2
                }
                let outCount = output.count
                output.withUnsafeMutableBytes { rawOut in
                    let base = rawOut.bindMemory(to: Bytef.self).baseAddress!
                    stream.next_out = base.advanced(by: totalOut)
                    stream.avail_out = uInt(outCount - totalOut)
                    ret = inflate(&stream, Z_NO_FLUSH)
                    totalOut = Int(stream.total_out)
                }
            } while ret == Z_OK
        }

        guard ret == Z_STREAM_END || totalOut > 0 else { return nil }
        output.count = totalOut
        return output
    }
}
