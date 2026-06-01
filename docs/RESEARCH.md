# Walktalk — Reverse engineering & decisión de arquitectura

Documento de la investigación que llevó a la arquitectura de Walktalk: una app de
dictado por voz tipo **WisprFlow**, **local-first**, para **macOS (Apple Silicon)**,
con Android (teclado/IME) como segunda etapa.

## 1. Referencias analizadas

| | **freeflow** | **mumble (helix-co)** | **WisprFlow** |
|---|---|---|---|
| Plataforma | macOS nativo (Swift) | macOS nativo | Mac / Win / iOS |
| Transcripción | Cloud — Groq `whisper-large-v3-turbo` | **100% local / on-device** | Cloud (sin offline) |
| Cleanup con LLM | Sí (Groq, lee contexto de la app) | — | Sí (multi-capa) |
| Inyección de texto | Accessibility API → paste en el cursor | idem | idem |
| Activación | Hold `Fn` / `Cmd-Fn` toggle | hotkey | hotkey |
| Costo / licencia | **MIT, gratis** | de pago / freemium | suscripción |

## 2. Hallazgos clave

- **La latencia problemática es el cleanup con LLM, no la transcripción.** El autor de
  freeflow midió **5–10 s** corriendo Whisper local **+ LLM local** de post-proceso;
  con Groq baja a **<1 s**. → Conclusión: se puede transcribir local sin dolor, pero el
  cleanup con LLM local hay que tratarlo con cuidado (dejarlo opcional / liviano).
- **WhisperKit (Argmax)** es la mejor base local en Apple Silicon: corre Whisper en
  **Core ML** repartido por la OS entre **Neural Engine / GPU / CPU**, con streaming
  near-real-time, sin costo por request y sin que el audio salga del equipo.
  `whisper.cpp` es la alternativa más cross-platform (útil para Android después).
- **Groq free tier (2026):** 2.000 requests/día y 7.200 s de audio/hora con
  `whisper-large-v3-turbo`, sin tarjeta. Para uso personal es efectivamente gratis —
  por eso lo mantenemos como motor *cloud* opcional/fallback.
- **Android no permite inyectar texto en cualquier app**: hay que construir un
  **IME (teclado)** con `InputMethodService`. Esa capa **no se comparte** con macOS de
  ninguna forma, así que ir **nativo en cada plataforma** casi no pierde reuso de código
  y maximiza la calidad de integración en cada una.

## 3. Decisión

**Fork de freeflow (MIT, Swift) + motor Whisper on-device (WhisperKit).**

Combina lo mejor de cada referencia:
- de **freeflow**: la parte difícil ya resuelta (captura de audio, hotkey global `Fn`,
  inyección vía Accessibility, settings, overlay, menubar) y licencia permisiva;
- de **mumble**: transcripción **100% local / offline / privada**.

El trabajo central del fork es **reemplazar el motor cloud (Groq) por Whisper on-device**
manteniendo intacto todo lo demás.

## 4. Plan de etapas

- **M0 — Fork & rebrand** *(hecho)*: vendorizar freeflow, renombrar a Walktalk, bundle id
  y permisos. La app compila y corre en Mac (todavía como variante cloud).
- **M1 — Transcripción local** *(en curso)*: `LocalTranscriptionEngine` (WhisperKit) detrás
  del protocolo `AudioTranscribing`; el factory elige local vs cloud. Requiere compilar
  en Mac con el paquete WhisperKit linkeado.
- **M2 — Cleanup local**: `LocalCleanupService` por reglas (instantáneo, offline) como
  default; LLM on-device opcional (Apple Foundation Models en macOS 26 / MLX) detrás de un
  toggle.
- **M3 — Pulido / MVP**: settings local-only (modelo, idioma, toggle de cleanup,
  vocabulario), permisos en primer arranque, branding.
- **M4 — (etapa 2) Android**: app separada = IME por voz; transcripción on-device con
  whisper.cpp (JNI); se reutiliza solo la lógica de UX/cleanup, no el Swift.

## 5. Riesgos / decisiones abiertas

- **Build system**: freeflow compila con `swiftc` crudo (sin SwiftPM). Para linkear
  WhisperKit hace falta SwiftPM/Xcode (ver `Package.swift` y `docs/ARCHITECTURE.md`).
- **Latencia del cleanup con LLM local**: mitigado dejándolo opcional; default = reglas.
- **Descarga/tamaño del modelo Whisper**: elegir un default liviano (turbo/distil) y
  permitir cambiarlo en settings.
- **macOS 26 / Foundation Models**: si el Mac no está en 26, el cleanup con IA usa MLX o
  queda apagado.

## Fuentes

- freeflow — https://github.com/zachlatta/freeflow
- WhisperKit — https://github.com/argmaxinc/WhisperKit
- Groq Whisper — https://console.groq.com/docs/speech-to-text
- Apple Foundation Models — https://developer.apple.com/machine-learning/
- mumble — https://mumble.helix-co.com/
- WisprFlow — https://wisprflow.ai/
