# BASICs (Basic Assistant Stored Locally on Chipset)

**BASICS: A Local-First Assistant to Save Data-Center Water and Build Everyday Skills**

BASICs is a local-first Flutter/Android assistant designed around NCERT Sub-theme 3 (*Mathematical Modelling and Computational Thinking*). It routes everyday questions through deterministic local rules, offline study-card retrieval, and a compact on-device language model before any optional public web lookup is ever enabled.

## Architecture Overview

1. **Level 1 — Fast local rules (< 5 ms target):**
   - Arithmetic expression parsing (`lib/domain/engine/math_solver.dart`)
   - Explicit unit conversions, dates, and local utilities (`lib/domain/engine/local_utilities.dart`)
   - Encrypted personal facts (`VaultCryptoStore.kt` using `AES/GCM/NoPadding` and `AndroidKeyStore`)
   - Confirmation-gated Android Clock timers, alarms, and Calendar drafts (`lib/domain/engine/device_action_parser.dart`)
2. **Level 2 — Offline study-card matching & writing guides:**
   - Ranks `30` source-labelled cards in `OfflineCorpus` (`NCERT`, `NIST`, `OpenStax`, `NASA`, `WHO`, `MDN`, `CISA`, `I4C`, `PlainLanguage.gov`) via Okapi BM25 (`k1 = 1.5, b = 0.75`) and 512-dimensional signed hashed vectors (`Bm25Retriever`, `VectorCache`), selecting up to `3` non-redundant facts.
   - Includes `12` structured, editable fill-in writing templates (`lib/domain/engine/writing_templates.dart`) with coaching tips so users compose their own messages.
3. **Level 3 — Pre-installed on-device model + honesty check:**
   - Quantized 4-bit `Qwen3-0.6B` (`347,251,840` bytes / ~`331.2 MiB`, Apache-2.0) running offline via LiteRT-LM (`ChipsetModelCatalog.kt`, `LiteRtInferenceManager.kt`).
   - `SemanticIntentRouter` refuses unverified historical/biographical trivia offline rather than guessing.
   - Optional **Live Web** (`LiveWebManager.kt`, off by default) fetches keyless public feeds (Open-Meteo weather, RSS news/cricket, FX/quotes, Wikipedia REST) only when explicitly enabled.

## Privacy & Optional Pre-Send Helper

- The accessibility helper (`BasicsAccessibilityService.kt`, `AccessibilityDraftGuard.kt`) is **off by default** and requires reading an explicit in-app disclosure and checking an affirmative consent box before opening Android Accessibility Settings.
- Inspects only focused editable fields (`2–1200` chars) inside user-selected apps, rejects password fields, OTPs, payment card numbers, and API-key patterns, stores no prompt history, never automatically taps Send, and leaves the original draft untouched.
- `QUERY_ALL_PACKAGES`, `SYSTEM_ALERT_WINDOW`, and `isAccessibilityTool` are omitted from `AndroidManifest.xml`. See [`docs/ACCESSIBILITY_AND_PRIVACY.md`](docs/ACCESSIBILITY_AND_PRIVACY.md) for the full privacy and compatibility matrix.

## Testing Status

- **Automated Dart tests:** `29` unit and widget tests across `test/` (`flutter test`).
- **Android 16 emulator (`sdk_gphone64_x86_64`):** Verified local math, unit conversions, `Fake AI Editor` pre-send overlay (`test_apps/fake_ai_editor/`), password-field skipping, draft preservation, and Live Weather (`2.7 tok/s` on 3-thread CPU).
- **Experimental / untested:** Physical ARM64 NPU/GPU speeds, battery/thermal behavior, and third-party AI apps (`ChatGPT`, `Google Gemini`, `Claude`, `Perplexity`) remain experimental until tested on physical phones.

## Repository Structure

- `lib/` — Flutter UI, theme, and Dart routing/retrieval engine
- `android/` — Kotlin LiteRT-LM bridge, `VaultCryptoStore`, `LiveWebManager`, and `BasicsAccessibilityService`
- `test/` — Automated Dart unit and widget tests (`29` tests)
- `test_apps/fake_ai_editor/` — Isolated Android test editor used for accessibility validation
- `docs/` — Project explainer website (`index.html`, `styles.css`, `main.js`), privacy documentation, and RSBVP diagrams

## Large Model Binary Note

To stay within GitHub's 100 MB file limit, compiled `.litertlm` model weights (including `qwen3_0.6b_nothink_q4_block128_ekv1280.litertlm`, `347,251,840` bytes) are excluded via `.gitignore`. Place the quantized `.litertlm` asset under `android/app/src/main/assets/models/` before building an offline release APK.

## Running Checks

```sh
flutter analyze
flutter test
```
