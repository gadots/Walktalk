#if canImport(WhisperKit)
import Foundation
import WhisperKit
import os.log

private let localTranscriptionLog = OSLog(subsystem: "com.walktalk.app", category: "LocalTranscription")

/// On-device speech-to-text using WhisperKit (Core ML on the Apple Neural
/// Engine / GPU / CPU). This is Walktalk's local-first engine: the recorded
/// audio is transcribed entirely on the machine and never leaves it.
///
/// The Whisper model is downloaded/compiled by WhisperKit on first use and the
/// pipeline is cached for the lifetime of the engine, so the model-load cost is
/// paid once per process rather than per dictation. The actor serializes access
/// to the pipeline.
///
/// NOTE: This file only compiles when the WhisperKit package is linked (see
/// `Package.swift`). In the legacy raw-`swiftc` Makefile build WhisperKit is not
/// available, so `canImport(WhisperKit)` is false and the app falls back to the
/// cloud `TranscriptionService`.
actor LocalTranscriptionEngine: AudioTranscribing {
    /// WhisperKit model identifier, e.g. "openai_whisper-large-v3-v20240930_turbo_632MB"
    /// or a smaller "openai_whisper-base" for lower latency. Empty selects the
    /// WhisperKit default for the device.
    private let modelName: String
    /// BCP-47 language code (e.g. "en", "es"). `nil` enables auto-detection.
    private let language: String?
    private var pipe: WhisperKit?

    init(modelName: String, language: String?) {
        let trimmed = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.modelName = trimmed
        self.language = language
    }

    /// Lazily build (and cache) the WhisperKit pipeline. Model download/compile
    /// happens here on the first call.
    private func loadedPipe() async throws -> WhisperKit {
        if let pipe { return pipe }
        os_log(.info, log: localTranscriptionLog, "Loading WhisperKit model: %{public}@", modelName.isEmpty ? "<default>" : modelName)
        let config = modelName.isEmpty ? WhisperKitConfig() : WhisperKitConfig(model: modelName)
        let built = try await WhisperKit(config)
        pipe = built
        return built
    }

    func transcribe(fileURL: URL) async throws -> String {
        let pipe = try await loadedPipe()
        let options = DecodingOptions(
            language: language,
            detectLanguage: language == nil
        )
        // WhisperKit returns one TranscriptionResult per decoded window; join
        // their text into a single transcript. (Verify the exact return shape
        // against the pinned WhisperKit version when integrating.)
        let results = try await pipe.transcribe(audioPath: fileURL.path, decodeOptions: options)
        let text = results
            .map { $0.text }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text
    }
}
#endif
