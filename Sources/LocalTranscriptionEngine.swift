#if canImport(WhisperKit)
import AVFoundation
import Foundation
import WhisperKit
import os.log

private let localTranscriptionLog = OSLog(subsystem: "com.walktalk.app", category: "LocalTranscription")

/// On-device speech-to-text using WhisperKit (Core ML on the Apple Neural
/// Engine / GPU / CPU). This is Walktalk's local-first engine: the recorded
/// audio is transcribed entirely on the machine and never leaves it.
///
/// One engine instance is shared by the app (`AppState.sharedLocalEngine()`)
/// so the model is loaded once per process, not per dictation. The load is
/// cached as a `Task`, so concurrent first calls (a dictation plus the setup
/// test, or a retry) wait for the same load instead of building two pipelines.
///
/// Models are stored in `~/Library/Application Support/<App>/Models` (not
/// WhisperKit's default `~/Documents/huggingface`). After the first successful
/// load the model folder is remembered and reused with `download: false`, so
/// later launches work fully offline.
///
/// NOTE: This file only compiles when the WhisperKit package is linked (see
/// `Package.swift`). In the legacy raw-`swiftc` Makefile build WhisperKit is not
/// available, so `canImport(WhisperKit)` is false and the app falls back to the
/// cloud `TranscriptionService`.
actor LocalTranscriptionEngine: AudioTranscribing {
    /// WhisperKit model identifier, e.g. "openai_whisper-large-v3-v20240930_turbo_632MB"
    /// or a smaller "openai_whisper-base" for lower latency. Empty selects the
    /// WhisperKit default for the device.
    nonisolated let modelName: String
    /// BCP-47 language code (e.g. "en", "es"). `nil` enables auto-detection.
    nonisolated let language: String?
    private var loadTask: Task<WhisperKit, Error>?

    private static let savedModelFolderKey = "walktalk_local_model_folder"
    private static let savedModelNameKey = "walktalk_local_model_folder_model"

    init(modelName: String, language: String?) {
        self.modelName = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.language = language
    }

    /// Where WhisperKit downloads models.
    static var modelsDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent(AppName.displayName, isDirectory: true)
            .appendingPathComponent("Models", isDirectory: true)
    }

    /// Load (downloading on first use) and warm up the model without
    /// transcribing anything. Safe to call repeatedly.
    func prepare() async throws {
        _ = try await loadedPipe()
    }

    private func loadedPipe() async throws -> WhisperKit {
        if let loadTask {
            return try await loadTask.value
        }
        let modelName = self.modelName
        let task = Task { try await Self.buildPipe(modelName: modelName) }
        loadTask = task
        do {
            return try await task.value
        } catch {
            // Let the next dictation try again (e.g. once the Mac is online).
            loadTask = nil
            throw error
        }
    }

    private static func buildPipe(modelName: String) async throws -> WhisperKit {
        let defaults = UserDefaults.standard
        let started = CFAbsoluteTimeGetCurrent()

        if let folder = defaults.string(forKey: savedModelFolderKey),
           defaults.string(forKey: savedModelNameKey) == modelName,
           FileManager.default.fileExists(atPath: folder) {
            os_log(.info, log: localTranscriptionLog, "Loading saved WhisperKit model offline")
            let config = WhisperKitConfig(
                model: modelName.isEmpty ? nil : modelName,
                modelFolder: folder,
                download: false
            )
            if let pipe = try? await WhisperKit(config) {
                os_log(.info, log: localTranscriptionLog, "WhisperKit ready in %.0f ms", (CFAbsoluteTimeGetCurrent() - started) * 1000)
                return pipe
            }
            os_log(.error, log: localTranscriptionLog, "Saved WhisperKit model failed to load; downloading again")
        }

        try? FileManager.default.createDirectory(at: modelsDirectory, withIntermediateDirectories: true)
        os_log(.info, log: localTranscriptionLog, "Loading WhisperKit model: %{public}@", modelName.isEmpty ? "<default>" : modelName)
        let config = WhisperKitConfig(
            model: modelName.isEmpty ? nil : modelName,
            downloadBase: modelsDirectory
        )
        let pipe = try await WhisperKit(config)
        if let folder = pipe.modelFolder?.path {
            defaults.set(folder, forKey: savedModelFolderKey)
            defaults.set(modelName, forKey: savedModelNameKey)
        }
        os_log(.info, log: localTranscriptionLog, "WhisperKit ready in %.0f ms", (CFAbsoluteTimeGetCurrent() - started) * 1000)
        return pipe
    }

    func transcribe(fileURL: URL) async throws -> String {
        if let duration = Self.audioDuration(of: fileURL),
           duration < WhisperHallucinationFilter.minimumSpeechDuration {
            os_log(.info, log: localTranscriptionLog, "Skipping %.0f ms clip: too short to be speech", duration * 1000)
            return ""
        }

        let pipe = try await loadedPipe()
        let options = DecodingOptions(
            language: language,
            detectLanguage: language == nil,
            skipSpecialTokens: true,
            withoutTimestamps: true
        )
        // WhisperKit returns one TranscriptionResult per decoded window; join
        // their text into a single transcript.
        let results = try await pipe.transcribe(audioPath: fileURL.path, decodeOptions: options)
        let text = WhisperHallucinationFilter
            .stripSpecialTokens(results.map { $0.text }.joined(separator: " "))
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let firstSegmentNoSpeech = results.first?.segments.first.map { Double($0.noSpeechProb) }
        if WhisperHallucinationFilter.isLikelyHallucination(text: text, noSpeechProb: firstSegmentNoSpeech) {
            os_log(.info, log: localTranscriptionLog, "Dropped likely hallucination (no_speech_prob %.2f)", firstSegmentNoSpeech ?? -1)
            return ""
        }
        return text
    }

    private static func audioDuration(of url: URL) -> TimeInterval? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let sampleRate = file.processingFormat.sampleRate
        guard sampleRate > 0 else { return nil }
        return Double(file.length) / sampleRate
    }
}
#endif
