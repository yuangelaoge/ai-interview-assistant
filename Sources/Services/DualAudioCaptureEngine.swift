import AVFoundation
import AudioToolbox
import CoreAudio
import Foundation

struct AudioPCMFrame {
    let track: SpeakerTrack
    let pcm16kMono: Data
    let rmsLevel: Float
    let avBuffer: AVAudioPCMBuffer?
}

final class DualAudioCaptureEngine {
    var onFrame: ((AudioPCMFrame) -> Void)?
    var onStatusMessage: ((String) -> Void)?
    var onWarning: ((String) -> Void)?

    private var micEngine: AVAudioEngine?
    private var micConverter: AVAudioConverter?

    private var tapObjectID: AudioObjectID = kAudioObjectUnknown
    private var aggregateDeviceID: AudioObjectID = kAudioObjectUnknown
    private var ioProcID: AudioDeviceIOProcID?
    private var tapFormat: AudioStreamBasicDescription?
    private let audioQueue = DispatchQueue(label: "cn.yuangelaoge.interview.audio", qos: .userInteractive)

    private(set) var isRunning = false
    private var systemBufferAccumulator = Data()
    private var micBufferAccumulator = Data()
    private let chunkByteThreshold = 3200 // 100ms at 16kHz 16-bit mono (1600 samples * 2 bytes)

    func start(mode: AudioCaptureSourceMode) async throws {
        guard !isRunning else { return }
        systemBufferAccumulator.removeAll(keepingCapacity: true)
        micBufferAccumulator.removeAll(keepingCapacity: true)

        var startedAny = false
        var warnings: [String] = []

        if mode == .dualTrack || mode == .systemOnly {
            do {
                try startSystemAudioTap()
                startedAny = true
            } catch {
                warnings.append("系统内录未启动（\(error.localizedDescription)）")
            }
        }

        if mode == .dualTrack || mode == .micOnly {
            let granted = await requestMicrophonePermission()
            if granted {
                do {
                    try startMicrophoneCapture()
                    startedAny = true
                } catch {
                    warnings.append("麦克风未启动（\(error.localizedDescription)）")
                }
            } else {
                warnings.append("麦克风权限未授权，请在「系统设置 → 隐私与安全性 → 麦克风」中允许")
            }
        }

        if !startedAny {
            stop()
            let reason = warnings.joined(separator: "；")
            throw NSError(domain: "DualAudioCaptureEngine", code: -1, userInfo: [
                NSLocalizedDescriptionKey: reason.isEmpty ? "未能启动任何音频轨道" : reason
            ])
        }

        isRunning = true
        if !warnings.isEmpty {
            onWarning?(warnings.joined(separator: "；"))
        } else {
            switch mode {
            case .dualTrack:
                onStatusMessage?("双轨音频已就绪：系统内录（面试官）+ 麦克风（我）")
            case .systemOnly:
                onStatusMessage?("系统内录已就绪（仅采集面试官声音）")
            case .micOnly:
                onStatusMessage?("麦克风采集已就绪")
            }
        }
    }

    func stop() {
        stopMicrophoneCapture()
        stopSystemAudioTap()
        isRunning = false
    }

    // MARK: - Microphone via AVAudioEngine

    private func requestMicrophonePermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    continuation.resume(returning: granted)
                }
            }
        default:
            return false
        }
    }

    private func startMicrophoneCapture() throws {
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw NSError(domain: "DualAudioCaptureEngine", code: -2, userInfo: [
                NSLocalizedDescriptionKey: "未检测到可用麦克风输入格式"
            ])
        }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: 16000,
            channels: 1,
            interleaved: true
        ) else {
            throw NSError(domain: "DualAudioCaptureEngine", code: -3, userInfo: [
                NSLocalizedDescriptionKey: "无法创建 16kHz PCM 转换格式"
            ])
        }

        let converter = AVAudioConverter(from: inputFormat, to: targetFormat)
        self.micConverter = converter

        inputNode.installTap(onBus: 0, bufferSize: 1600, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            let rms = Self.computeRMS(buffer: buffer)
            let pcmData = self.convertTo16kInt16(buffer: buffer, converter: converter, targetFormat: targetFormat)

            self.audioQueue.async {
                if !pcmData.isEmpty {
                    self.micBufferAccumulator.append(pcmData)
                    if self.micBufferAccumulator.count >= self.chunkByteThreshold {
                        let out = self.micBufferAccumulator
                        self.micBufferAccumulator = Data()
                        self.onFrame?(AudioPCMFrame(track: .candidate, pcm16kMono: out, rmsLevel: rms, avBuffer: buffer))
                    } else {
                        self.onFrame?(AudioPCMFrame(track: .candidate, pcm16kMono: Data(), rmsLevel: rms, avBuffer: buffer))
                    }
                }
            }
        }

        engine.prepare()
        try engine.start()
        self.micEngine = engine
    }

    private func stopMicrophoneCapture() {
        micEngine?.inputNode.removeTap(onBus: 0)
        micEngine?.stop()
        micEngine = nil
        micConverter = nil
    }

    // MARK: - System Audio via CoreAudio Process Tap (macOS 14.2+)

    private func startSystemAudioTap() throws {
        guard #available(macOS 14.2, *) else {
            throw NSError(domain: "DualAudioCaptureEngine", code: -10, userInfo: [
                NSLocalizedDescriptionKey: "系统音频内录需要 macOS 14.2 及以上"
            ])
        }

        var excludedProcesses: [AudioObjectID] = []
        if let ownProcessID = translatePIDToAudioObjectID(ProcessInfo.processInfo.processIdentifier) {
            excludedProcesses.append(ownProcessID)
        }

        let tapDescription = CATapDescription(stereoGlobalTapButExcludeProcesses: excludedProcesses)
        tapDescription.name = "InterviewCopilot System Tap"
        tapDescription.isPrivate = true
        tapDescription.muteBehavior = .unmuted

        var tapID: AudioObjectID = kAudioObjectUnknown
        let tapStatus = AudioHardwareCreateProcessTap(tapDescription, &tapID)
        guard tapStatus == noErr, tapID != kAudioObjectUnknown else {
            throw NSError(domain: "DualAudioCaptureEngine", code: Int(tapStatus), userInfo: [
                NSLocalizedDescriptionKey: "创建系统音频 Tap 失败（status=\(tapStatus)，请在系统设置 → 隐私与安全性 → 系统音频录制中授权）"
            ])
        }
        self.tapObjectID = tapID

        let tapUID = try readTapUID(tapID: tapID)

        let aggUID = "cn.yuangelaoge.interview-copilot.tap-agg.\(UUID().uuidString)"
        let aggDesc: [String: Any] = [
            kAudioAggregateDeviceNameKey as String: "InterviewCopilot System Capture",
            kAudioAggregateDeviceUIDKey as String: aggUID,
            kAudioAggregateDeviceIsPrivateKey as String: true,
            kAudioAggregateDeviceIsStackedKey as String: false,
            kAudioAggregateDeviceTapAutoStartKey as String: true,
            kAudioAggregateDeviceTapListKey as String: [
                [
                    kAudioSubTapUIDKey as String: tapUID,
                    kAudioSubTapDriftCompensationKey as String: true
                ]
            ]
        ]

        var aggID: AudioObjectID = kAudioObjectUnknown
        let aggStatus = AudioHardwareCreateAggregateDevice(aggDesc as CFDictionary, &aggID)
        guard aggStatus == noErr, aggID != kAudioObjectUnknown else {
            stopSystemAudioTap()
            throw NSError(domain: "DualAudioCaptureEngine", code: Int(aggStatus), userInfo: [
                NSLocalizedDescriptionKey: "创建系统音频聚合设备失败（status=\(aggStatus)）"
            ])
        }
        self.aggregateDeviceID = aggID

        let streamFormat = readStreamFormat(deviceID: aggID)
        self.tapFormat = streamFormat
        let sourceRate = streamFormat.mSampleRate > 0 ? streamFormat.mSampleRate : 48000.0
        let sourceChannels = max(1, Int(streamFormat.mChannelsPerFrame))
        let isNonInterleaved = (streamFormat.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0

        var procID: AudioDeviceIOProcID?
        let procStatus = AudioDeviceCreateIOProcIDWithBlock(&procID, aggID, audioQueue) { [weak self] _, inInputData, _, _, _ in
            guard let self else { return }
            let bufferList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))
            guard !bufferList.isEmpty else { return }

            let monoFloats = Self.extractMonoFloatSamples(
                bufferList: bufferList,
                channels: sourceChannels,
                isNonInterleaved: isNonInterleaved
            )
            guard !monoFloats.isEmpty else { return }

            let rms = Self.computeRMS(samples: monoFloats)
            let pcm16 = Self.resampleTo16kInt16(samples: monoFloats, sourceRate: sourceRate)

            let avBuf = Self.makeAVAudioPCMBuffer(from16kInt16: pcm16)
            self.systemBufferAccumulator.append(pcm16)
            if self.systemBufferAccumulator.count >= self.chunkByteThreshold {
                let out = self.systemBufferAccumulator
                self.systemBufferAccumulator = Data()
                self.onFrame?(AudioPCMFrame(track: .interviewer, pcm16kMono: out, rmsLevel: rms, avBuffer: avBuf))
            } else {
                self.onFrame?(AudioPCMFrame(track: .interviewer, pcm16kMono: Data(), rmsLevel: rms, avBuffer: avBuf))
            }
        }

        guard procStatus == noErr, let createdProcID = procID else {
            stopSystemAudioTap()
            throw NSError(domain: "DualAudioCaptureEngine", code: Int(procStatus), userInfo: [
                NSLocalizedDescriptionKey: "绑定系统音频采集回调失败（status=\(procStatus)）"
            ])
        }
        self.ioProcID = createdProcID

        let startStatus = AudioDeviceStart(aggID, createdProcID)
        guard startStatus == noErr else {
            stopSystemAudioTap()
            throw NSError(domain: "DualAudioCaptureEngine", code: Int(startStatus), userInfo: [
                NSLocalizedDescriptionKey: "启动系统音频设备失败（status=\(startStatus)）"
            ])
        }
    }

    private func stopSystemAudioTap() {
        if aggregateDeviceID != kAudioObjectUnknown, let procID = ioProcID {
            AudioDeviceStop(aggregateDeviceID, procID)
            AudioDeviceDestroyIOProcID(aggregateDeviceID, procID)
            ioProcID = nil
        }
        if aggregateDeviceID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateDeviceID)
            aggregateDeviceID = kAudioObjectUnknown
        }
        if tapObjectID != kAudioObjectUnknown {
            if #available(macOS 14.2, *) {
                AudioHardwareDestroyProcessTap(tapObjectID)
            }
            tapObjectID = kAudioObjectUnknown
        }
    }

    private func translatePIDToAudioObjectID(_ pid: pid_t) -> AudioObjectID? {
        var pidVal = pid
        var objectID: AudioObjectID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            UInt32(MemoryLayout<pid_t>.size),
            &pidVal,
            &size,
            &objectID
        )
        return (status == noErr && objectID != kAudioObjectUnknown) ? objectID : nil
    }

    private func readTapUID(tapID: AudioObjectID) throws -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfStr: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &cfStr)
        guard status == noErr, let uid = cfStr?.takeRetainedValue() as String? else {
            throw NSError(domain: "DualAudioCaptureEngine", code: Int(status), userInfo: [
                NSLocalizedDescriptionKey: "读取 Tap UID 失败"
            ])
        }
        return uid
    }

    private func readStreamFormat(deviceID: AudioObjectID) -> AudioStreamBasicDescription {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamFormat,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        _ = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &asbd)
        return asbd
    }

    // MARK: - DSP / Resampling Helpers

    private func convertTo16kInt16(
        buffer: AVAudioPCMBuffer,
        converter: AVAudioConverter?,
        targetFormat: AVAudioFormat
    ) -> Data {
        guard let converter else { return Data() }
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let outFrames = AVAudioFrameCount(max(1, Int(ceil(Double(buffer.frameLength) * ratio)) + 16))
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outFrames) else {
            return Data()
        }

        var supplied = false
        var error: NSError?
        let status = converter.convert(to: outBuffer, error: &error) { _, outStatus in
            if supplied {
                outStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard status != .error, outBuffer.frameLength > 0, let int16Ptr = outBuffer.int16ChannelData?[0] else {
            return Data()
        }
        return Data(bytes: int16Ptr, count: Int(outBuffer.frameLength) * MemoryLayout<Int16>.size)
    }

    private static func extractMonoFloatSamples(
        bufferList: UnsafeMutableAudioBufferListPointer,
        channels: Int,
        isNonInterleaved: Bool
    ) -> [Float] {
        if isNonInterleaved {
            guard let first = bufferList.first, first.mData != nil else { return [] }
            let count = Int(first.mDataByteSize) / MemoryLayout<Float>.size
            guard count > 0 else { return [] }
            var mono = [Float](repeating: 0, count: count)
            let bufCount = bufferList.count
            for bIndex in 0..<bufCount {
                guard let ptr = bufferList[bIndex].mData?.assumingMemoryBound(to: Float.self) else { continue }
                let n = min(count, Int(bufferList[bIndex].mDataByteSize) / MemoryLayout<Float>.size)
                for i in 0..<n {
                    mono[i] += ptr[i]
                }
            }
            let scale = 1.0 / Float(max(1, bufCount))
            for i in 0..<count { mono[i] *= scale }
            return mono
        } else {
            guard let first = bufferList.first, let raw = first.mData else { return [] }
            let totalFloats = Int(first.mDataByteSize) / MemoryLayout<Float>.size
            let ch = max(1, Int(first.mNumberChannels > 0 ? first.mNumberChannels : UInt32(channels)))
            let frames = totalFloats / ch
            guard frames > 0 else { return [] }
            let ptr = raw.assumingMemoryBound(to: Float.self)
            var mono = [Float](repeating: 0, count: frames)
            let invCh = 1.0 / Float(ch)
            for f in 0..<frames {
                var sum: Float = 0
                for c in 0..<ch {
                    sum += ptr[f * ch + c]
                }
                mono[f] = sum * invCh
            }
            return mono
        }
    }

    private static func resampleTo16kInt16(samples: [Float], sourceRate: Double) -> Data {
        let targetRate = 16000.0
        let targetCount = max(1, Int((Double(samples.count) * targetRate) / max(1.0, sourceRate)))
        var out = [Int16](repeating: 0, count: targetCount)
        let lastIndex = samples.count - 1
        for i in 0..<targetCount {
            let pos = (Double(i) * sourceRate) / targetRate
            let left = min(lastIndex, Int(floor(pos)))
            let right = min(lastIndex, left + 1)
            let frac = Float(pos - Double(left))
            let val = samples[left] * (1.0 - frac) + samples[right] * frac
            let clamped = max(-1.0, min(1.0, val))
            out[i] = Int16(clamped * 32767.0)
        }
        return out.withUnsafeBytes { Data($0) }
    }

    private static func makeAVAudioPCMBuffer(from16kInt16 data: Data) -> AVAudioPCMBuffer? {
        let frameCount = data.count / MemoryLayout<Int16>.size
        guard frameCount > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)),
              let dst = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(frameCount)
        data.withUnsafeBytes { raw in
            let src = raw.bindMemory(to: Int16.self)
            for i in 0..<frameCount {
                dst[i] = Float(src[i]) / 32768.0
            }
        }
        return buffer
    }

    private static func computeRMS(buffer: AVAudioPCMBuffer) -> Float {
        guard let ptr = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        let n = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<n {
            let s = ptr[i]
            sum += s * s
        }
        return min(1.0, sqrt(sum / Float(n)) * 8.0)
    }

    private static func computeRMS(samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        var sum: Float = 0
        for s in samples { sum += s * s }
        return min(1.0, sqrt(sum / Float(samples.count)) * 8.0)
    }
}
