import Foundation

/// Common interface for anything that turns a recorded audio file into text.
///
/// Both the cloud `TranscriptionService` (Groq / OpenAI-compatible) and the
/// on-device `LocalTranscriptionEngine` (WhisperKit) conform to this, so the
/// rest of the app stays engine-agnostic and we can switch between local and
/// cloud transcription behind a single factory (`AppState.makeTranscriptionService`).
protocol AudioTranscribing {
    /// Transcribe the audio at `fileURL` and return the recognized text.
    func transcribe(fileURL: URL) async throws -> String
}

extension TranscriptionService: AudioTranscribing {}
