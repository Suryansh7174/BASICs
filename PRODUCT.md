# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack

Plain static HTML, CSS, and vanilla JS in docs/ (GitHub Pages /docs compatible, zero runtime dependencies)

## Users

Students, teachers, science-exhibition judges, families, and open-source reviewers evaluating how BASICs works and deciding whether to inspect the source repository on GitHub.

## Product Purpose

Explain the complete BASICs Android project clearly on the web: its local-first three-tier routing model (fast deterministic rules, offline study-card matching, compressed offline Qwen3-0.6B with an honesty check), privacy boundaries, editable writing templates, honest testing status, and academic research foundation, ending with a clear call to view the GitHub repository (`https://github.com/Suryansh7174/BASICs`).

## Positioning

A transparent, restrained student-research explainer grounded strictly in what the BASICs repository implements and verifies, contrasting routine on-device computation against unnecessary cloud AI calls without fabricating measurements, benchmarks, or claims.

## Operating Context

- Hosted directly from the repository's `docs/` folder (preserving existing `docs/ACCESSIBILITY_AND_PRIVACY.md` and `docs/rsbvp/`).
- Flutter's existing `web/` runner directory remains untouched for `flutter build web`.
- Audience reads across mobile phones, tablets, laptops, and exhibition projectors under bright room or classroom light (`#F2EBD8` cream ground, `#2A4638` forest green primary ink/accent).

## Capabilities and Constraints

- Project title pinned: `BASICS: A Local-First Assistant to Save Data-Center Water and Build Everyday Skills`
- Short description pinned: `A phone-based assistant that routes everyday tasks through local rules, offline study cards, and an on-device model.`
- Three-tier architecture verified in `lib/domain/engine/basics_router.dart`:
  1. Fast local rules (`MathSolver`, `LocalUtilities`, `DeviceActionParser`, `VaultCryptoStore`) handling arithmetic, unit conversions, date/time, AES-256-GCM encrypted saved facts, and user-confirmed timers/alarms/events (UI & writeup note `<5 ms` non-neural execution).
  2. Offline study-card matching (`Bm25Retriever`, `VectorCache`, `OfflineCorpus`): 30 curated reference cards sourced from NCERT, NIST, OpenStax, NASA, WHO, MDN, CISA, I4C, and PlainLanguage.gov; up to 3 facts via MMR. Includes 12 editable writing templates with coaching tips (`LocalWritingTemplates`).
  3. On-device AI (`ChipsetModelCatalog`, `LiteRtInferenceManager`, `SemanticIntentRouter`): pre-installed Apache-2.0 `Qwen3 0.6B INT4` (`347,251,840` bytes / ~`331.2 MiB`), optional open-weight downloads or file import, honesty check refusing unverified offline trivia, plus optional Live Web (`LiveWebManager`) that is off unless toggled on.
- Pre-send Accessibility helper (`BasicsAccessibilityService`, `AccessibilityDraftGuard`) is opt-in and off by default, requires affirmative consent, limits listeners to user-selected apps, ignores passwords/OTPs/payment tokens, saves no typed draft history, leaves original text unchanged, and never auto-clicks Send.
- Testing status strictly separated: 29 Flutter automated tests and Android 16 emulator verification (`Fake AI Editor`, local math, offline cards, Live Weather at `2.7 tok/s` CPU, password skipping, draft safety) vs experimental/untested physical ARM64 performance and third-party commercial AI apps (`ChatGPT`, `Google Gemini`, `Claude`, `Perplexity`).
- Undecided / absent in repository: no custom app license file in repo root (external model weights use Apache-2.0), stock Flutter `README.md`, and no student/school/contact metadata committed in code. Do not invent these.

## Brand Commitments

- Name: `BASICs` (`Basic Assistant Stored Locally on Chipset`). Wordmark set in `BarlowCondensed` (`assets/fonts/BarlowCondensed-Bold.ttf`); body face `AtkinsonHyperlegible` (`Regular` & `Bold` in `assets/fonts/`).
- Palette pinned: Forest green `#2A4638` and Cream `#F2EBD8` with WCAG AA >= 4.5:1 contrast.
- Copy voice: plain, honest, student-and-family readable, attributing research estimates (`~500 mL` cooling water per 10-50 medium GPT-3 replies in Li et al. 2023) without claiming unmeasured app savings.
- Visual constraint confirmed by user: use only verified architecture/comparison diagrams saved in `docs/rsbvp/figures/`; omit Android phone screenshots until captured on a physical phone.

## Evidence on Hand

- Existing diagrams inside repository (`docs/rsbvp/figures/`): `fig_color_how_basics_works.png`, `fig_color_vs_cloud_ai.png`, `fig_bw_labelled_model.png`, `fig1_system_architecture.png`, `fig2_mathematical_pipeline.png`, `fig3_basics_vs_cloud_ai.png`.
- Existing documentation: `docs/ACCESSIBILITY_AND_PRIVACY.md`.
- Verified source & test suite: `lib/`, `android/app/src/main/`, `test/` (29 passing unit/widget tests).
- Eleven academic references provided by user (distinguishing background/inspiration from directly implemented mechanisms).
- Repository URL: `https://github.com/Suryansh7174/BASICs`.

## Product Principles

1. Lead with clear architecture and honest capabilities, never marketing exaggeration.
2. Distinguish verified emulator behavior cleanly from physical-device experimental areas.
3. Attribute external research figures accurately; never claim unmeasured water or energy savings.
4. Keep user agency central: editable writing guides, optional Live Web, opt-in helper.
5. Maintain readability, keyboard focus, mobile responsiveness, and reduced-motion respect.

## Accessibility & Inclusion

- Semantic landmarks, logical heading hierarchy, visible keyboard focus indicators (`>= 2px` outline), `prefers-reduced-motion` support, descriptive link text, WCAG >= 4.5:1 body contrast across `#2A4638` / `#F2EBD8`.
