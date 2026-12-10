# BASICs Accessibility Suggestions: Feasibility, Data Flow & Play Review Documentation

## 1. Feasibility & Compatibility Matrix

Android does not provide a universal cross-app hook that can intercept or block another app's **Send** button. BASICs implements a **best-effort, user-controlled pre-send suggestion** via `AccessibilityService` (`TYPE_ACCESSIBILITY_OVERLAY`). Custom editors, WebViews, OEM overlays, or package UI updates can prevent draft extraction or timely overlay display.

| Target App / Surface | Verified Package ID | Verification Environment | Focused Composer Exposed? | Pre-Send Suggestion Tested? | Draft Preserved on Return? | Notes / Known Limitations |
|---|---|---|---|---|---|---|
| **BASICs Fake AI Editor (Test App)** | `com.kvs.basics.fakeeditor` | Android 16 (`android-36`) emulator (`emulator-5554` / `BASICsShot`, `sdk_gphone64_x86_64`) | **Yes** (`Prompt composer` `EditText`; `Password test field` excluded) | **Yes** (`25*4` -> `Date or calculation`, `15 km to m` -> `Unit conversion`; auto re-evaluated on window return; `Continue` & `Dismiss` verified) | **Yes** (`15 km to m` and `25*4` intact; `Send` & `Clear` unobstructed above keyboard) | Isolated native `EditText` APK (`v1.0`) built in `test_apps/fake_ai_editor` to verify without third-party accounts or servers. |
| **ChatGPT** | `com.openai.chatgpt` | Not tested on device | **Unknown (untested)** | **Untested** | **Untested** | Official Play ID verified; marked experimental until tested on physical install. |
| **Google Gemini** | `com.google.android.apps.bard` | Not tested on device | **Unknown (untested)** | **Untested** | **Untested** | Official Play ID verified; marked experimental until tested on physical install. |
| **Claude** | `com.anthropic.claude` | Not tested on device | **Unknown (untested)** | **Untested** | **Untested** | Official Play ID verified; marked experimental until tested on physical install. |
| **Perplexity** | `ai.perplexity.app.android` | Not tested on device | **Unknown (untested)** | **Untested** | **Untested** | Official Play ID verified; marked experimental until tested on physical install. |
| **Physical Oppo / ColorOS** | Device hardware | Unavailable during dev | **Untested** | **Untested** | **Untested** | Safe areas, ColorOS dark mode, battery optimization, and gesture navigation require on-device testing. |

---

## 2. Permission & Data-Flow Changes

### Permissions Added
1. `BIND_ACCESSIBILITY_SERVICE` on `.BasicsAccessibilityService` (Android system-bound; disabled by default; requires explicit user activation in Android Accessibility Settings).
2. `POST_NOTIFICATIONS` (runtime permission on Android 13+ requested only when the user agrees to enable suggestions, so Android displays the ongoing honest active/paused notification with Pause & Turn-off controls).
3. `INTERNET` (used strictly for user-initiated open-weight `.litertlm` model downloads in **Models** and optional keyless public web feeds—Open-Meteo, RSS news/scores, Yahoo Finance, CoinGecko, Frankfurter, Wikipedia—when **Live Web** is enabled; zero remote AI APIs or prompt logging; offline SAF `.litertlm` import requires no network access).
4. **Permissions explicitly NOT requested:** `QUERY_ALL_PACKAGES`, `SYSTEM_ALERT_WINDOW`, `BIND_NOTIFICATION_LISTENER_SERVICE`, `PACKAGE_USAGE_STATS`, `READ_LOGS`, Contacts, Camera, Microphone, Location, VPN, or Device Admin.
5. `isAccessibilityTool` is **omitted / `false`** (BASICs is not a disability-assistive tool under Google Play policy).

### Narrow `<queries>` Scope
`AndroidManifest.xml` declares `<package>` visibility strictly for verified integration targets (`com.kvs.basics.fakeeditor`, `com.openai.chatgpt`, `com.google.android.apps.bard`, `com.anthropic.claude`, `ai.perplexity.app.android`) so the picker checks installation status for only those apps without reading all installed apps.

### Text Capture & In-Memory Routing Boundary
1. `BasicsAccessibilityService` handles `TYPE_VIEW_FOCUSED`, `TYPE_VIEW_TEXT_CHANGED`, `TYPE_WINDOW_STATE_CHANGED`, and `TYPE_WINDOWS_CHANGED` (`accessibility_service` XML + runtime `AccessibilityServiceInfo`). When consent is missing, suggestions are paused, or the allow-list is empty, runtime `packageNames` is locked to the inert sentinel `"com.kvs.basics.none_selected"` so cross-app events do not arrive; when active, events from non-selected packages are discarded immediately before reading any node or text, and switching away clears any candidate draft and hides the overlay immediately.
2. Only the currently focused, editable, non-password input node (`!isPassword`, non-password `inputType`, `!isShowingHintText` on API 26+) inside an enabled allow-listed package is inspected (`350ms` debounce, length `2..1200`). Password flags and OTP/PIN/payment-card/API-key patterns (`AccessibilityDraftGuard` + `SensitiveDraftFilter`) are rejected in memory before routing.
3. Draft evaluation invokes the single shared Dart `BasicsRouter` and `SemanticIntentRouter` strictly in device RAM via a lightweight service engine (`basicsBackgroundRouterMain` -> `BackgroundRouteEvaluator`) and returns only `{matched, routeLabel}` (`Saved personal fact`, `Date or time`, `Unit conversion`, `Date or calculation`, `Offline reference · <Category>`, `Local writing template`, or `Chipset AI · Local` only when a verified `.litertlm` bundle is active on device and the prompt is suitable for offline on-device generation).
4. The `TYPE_ACCESSIBILITY_OVERLAY` card shows `"BASICs can try this locally"`, the neutral route pill, `"BASICs may be able to answer this on your phone."`, and 3 buttons (`Answer with BASICs`, `Continue in this app`, `Dismiss`)—never displaying draft text, writing log entries, sending prompts over the network, or storing prompt history on disk.
5. **Answer with BASICs** hands the draft across via process-local RAM (`PendingDraftHandoff`, single-consume, never disk or Intent extras history) and clears it immediately. **Continue in this app**, **Dismiss**, focus loss, app change (`HOME` or Settings), pause, vault deletion (`deleteAllLocalData`), and service disconnect wipe the candidate reference immediately.

---

## 3. Google Play Accessibility API Disclosure & App Content Text (For Review)

### Prominent In-App Disclosure Copy
> **Optional AI-app suggestions**
> If you turn this on, BASICs can read text in the AI apps you select so it can offer a local answer before you send. BASICs processes this text on your phone, does not save it as history, and does not send it to an AI service. You can choose which apps are included, pause the feature, or turn it off at any time. Android will show that an accessibility service is active.

### Play Console App Content Declaration Notes (Draft for Policy Review)
- **IsAccessibilityTool:** No (`false`). Feature does not claim disability-accessibility status.
- **Core user-facing use:** Optional, opt-in local-first pre-send routing suggestions inside specific user-selected AI chat apps. Default state is OFF.
- **Data accessed:** Temporarily reads text inside the currently focused, non-password composer box while an allow-listed app is in the foreground.
- **Data storage & sharing:** Drafts are evaluated purely in device RAM against local rules/user-saved facts (and answered on-device when accepted via local utilities, knowledge pack, or active LiteRT-LM model); zero prompt/personal network transmission (`INTERNET` is used exclusively when the user manually downloads an open-weight `.litertlm` model file in **Models**), zero disk prompt history, zero ad/analytics SDKs.
- **Revocation:** User can select/deselect apps, pause for 1 hour, pause indefinitely via settings or the ongoing notification, or disable Android Accessibility access at any time.
