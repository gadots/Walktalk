# Walktalk

**Dictado por voz local-first para macOS (Apple Silicon).** Apretás `Fn`, hablás, y el
texto aparece donde está el cursor — en cualquier app. La transcripción corre **100% en tu
Mac** con Whisper on-device (WhisperKit / Core ML / Neural Engine): el audio no sale del
equipo. Una alternativa libre a WisprFlow / Superwhisper.

> Walktalk es un fork de [freeflow](https://github.com/zachlatta/freeflow) (MIT). freeflow
> resolvió la parte difícil (captura de audio, hotkey global, inyección de texto vía
> Accessibility); Walktalk reemplaza el motor de transcripción cloud (Groq) por **Whisper
> on-device** para ser privado y offline. El motor cloud queda disponible como opción.

## Estado

- **M0 — Fork & rebrand:** ✅ hecho. Compila y corre en Mac.
- **M1 — Transcripción local (WhisperKit):** 🚧 compila en CI (macOS, WhisperKit 0.18); falta verificar en una Mac real.
- **M2 — Cleanup local · M3 — Pulido · M4 — Android (IME):** pendiente.

Ver `docs/RESEARCH.md` (ingeniería inversa y decisión) y `docs/ARCHITECTURE.md`
(arquitectura, build y verificación).

## Cómo funciona

```
[Hold Fn] → grabar mic (local) → Whisper on-device → cleanup por reglas (offline)
         → paste en el cursor (Accessibility API)
```

- **Local-first:** transcripción on-device con WhisperKit. Flag `walktalk_use_local_engine`
  (default `true`).
- **Cloud opcional:** motor Groq / OpenAI-compatible heredado de freeflow, como fallback.
- **Cleanup offline:** `LocalCleanupService` arregla puntuación, mayúsculas y muletillas sin
  LLM ni red. Cleanup con LLM (cloud o on-device) opcional.

## Build

> Requiere **macOS + Xcode** en Apple Silicon (macOS 14+ para el motor local). No compila en Linux.

- **Local (WhisperKit):** ver `docs/ARCHITECTURE.md` → sección Build. `Package.swift` declara
  la dependencia de WhisperKit.
- **Cloud (legacy, sin WhisperKit):** `make run` (raw `swiftc`, como freeflow).

## Licencia

MIT. Fork de freeflow (MIT) — ver `LICENSE`.
