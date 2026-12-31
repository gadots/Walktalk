# Walktalk — Arquitectura y guía de build

## Flujo en una línea

```
[Hold Fn] → AudioRecorder (captura mic, local)
         → makeTranscriptionService() → any AudioTranscribing
              ├─ LocalTranscriptionEngine (WhisperKit, on-device)   ← default, local
              └─ TranscriptionService     (Groq / OpenAI-compatible) ← fallback cloud
         → cleanup:
              ├─ LocalCleanupService (reglas, offline, instantáneo)  ← default local
              └─ PostProcessingService (LLM cloud)                   ← opcional
         → inyección: Accessibility API → paste donde está el cursor
```

## Piezas reutilizadas de freeflow (sin cambios)

- Audio: `AudioRecorder.swift`, `LiveAudioLevelNormalizer.swift`, `SystemAudioStatus.swift`
- Hotkey / `Fn`: `HotkeyManager.swift`, `GlobalShortcutBackend.swift`,
  `LocalShortcutCaptureBackend.swift`, `ShortcutCore/*`
- Inyección / UI: `RecordingOverlay.swift`, `MenuBarView.swift`, `SetupView.swift`
- Estado / config: `AppState.swift`, `SettingsView.swift`, `KeychainStorage.swift`

## Piezas nuevas (Walktalk)

- `Sources/AudioTranscribing.swift` — protocolo común; `TranscriptionService` (cloud) y
  `LocalTranscriptionEngine` (local) lo implementan.
- `Sources/LocalTranscriptionEngine.swift` — WhisperKit on-device. Guardado con
  `#if canImport(WhisperKit)` para no romper el build cloud cuando el paquete no está
  linkeado. Carga el modelo de forma lazy y cachea el pipeline.
- `Sources/LocalCleanupService.swift` — cleanup por reglas, offline, sin LLM.

## Puntos de integración tocados en `AppState.swift`

1. `makeTranscriptionService()` → ahora devuelve `any AudioTranscribing` y elige
   `LocalTranscriptionEngine` cuando `useLocalEngine` es true y WhisperKit está disponible.
2. `resolveRawTranscript(fileService:)` → parámetro tipado al protocolo.
3. `startRealtimeStreamingIfEnabled()` → se omite el streaming cloud cuando el motor local
   está activo (mantiene el flujo 100% local; transcribe al soltar `Fn`).

Flags de `UserDefaults`:
- `walktalk_use_local_engine` (Bool, default **true**) — local vs cloud.
- `walktalk_local_model` (String) — id del modelo WhisperKit (vacío = default del device).
- `walktalk_cloud_cleanup_enabled` (Bool, default **false**) — con el motor local, permite
  igual el cleanup/contexto con el LLM cloud (envía transcript y screenshot al proveedor).

## Build

> ⚠️ Requiere **macOS + Xcode** en una Mac Apple Silicon. No se puede compilar en Linux.

### Variante LOCAL (WhisperKit) — recomendada
WhisperKit es un paquete SwiftPM (requiere macOS 14+). Opciones:

- **Xcode (recomendado, genera `.app` firmable):** creá un target de app y agregá la
  dependencia de WhisperKit (`https://github.com/argmaxinc/WhisperKit`), incluyendo los
  archivos de `Sources/`. Usá `Info.plist` y `Walktalk.entitlements` de este repo.
- **`swift build`:** usa el `Package.swift` provisto para resolver/compilar contra
  WhisperKit (rápido para type-check). Produce un binario suelto, no un `.app`.

### Variante CLOUD (legacy, sin WhisperKit)
```
make run      # raw swiftc, como freeflow. canImport(WhisperKit)=false → usa el motor cloud
```

## Verificación end-to-end (en tu Mac)

1. Compilar la variante local en Apple Silicon (macOS 14+).
2. Primer arranque: conceder permisos de **Micrófono** y **Accesibilidad**.
3. Abrir TextEdit/Slack/terminal, **mantener `Fn`**, hablar, soltar → el texto aparece en
   el cursor.
4. **Prueba "100% local":** activar **modo avión** y repetir el paso 3 — debe seguir
   funcionando (confirma que no hay dependencia de cloud).
5. Medir latencia (soltar `Fn` → texto). Objetivo MVP: ~1–2 s con un modelo turbo/distil.

## Pendientes conocidos (para terminar M1/M2 en Mac)

- **Verificar la API exacta de WhisperKit** (`transcribe(audioPath:decodeOptions:)` y el
  tipo de retorno) contra la versión que se fije en `Package.swift`.
- ~~Cablear `LocalCleanupService`~~ hecho: con el motor local activo, `processTranscript` usa
  el cleanup local y no llama al LLM cloud ni captura screenshot/contexto. El LLM cloud solo se
  usa si hay API key y (motor cloud o `walktalk_cloud_cleanup_enabled = true`).
- **Settings UI**: agregar selector de motor (local/cloud), modelo Whisper y toggle de
  cleanup; ocultar los campos de API key de Groq cuando el motor es local.
