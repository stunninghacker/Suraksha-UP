# Suraksha UP — सुरक्षा UP

> Voice-first, on-device anti-fraud guardian for Uttar Pradesh.
> Nobody should need to read to be protected.

Uttar Pradesh records the highest cyber-fraud complaints in India. Banks recover only a small fraction of stolen money when victims report after the golden hour. The reporting portal was built for people who can fill forms; fraud targets people who cannot. **Suraksha UP** is the offline, multilingual safety layer between the citizen and the system.

## What ships in the current 3-tab app

### 1. Shield (`lib/suraksha/suraksha_screen.dart`)
- **Floating shield overlay** (`ShieldOverlayService.kt` + `ShieldMascot.kt`): green / yellow / red shield drawn over other apps, Hindi/English/Hinglish text + icon + haptic vibration, drag-to-Remove, tap to open the voice guide. Falls back to high-priority notification + offline TTS if overlays are blocked.
- **Notification guard** (`SurakshaNotificationListener.kt` + `lib/suraksha/notification_guard.dart`): scores incoming notifications on-device in memory with combined-signal escalation (a lone OTP is yellow at most; trusted senders downgrade one level except digital arrest / remote access; green = silence). Includes a native keyword fallback (English + Hindi) if the Flutter UI is closed.
- **Voice Guide & Avatar Studio** (`lib/avatar/`): offline TTS + Android 12+ on-device speech recognizer with typed fallback and localized guidance paths (never listens to caller audio).
- **Check this call**: scores user-described or speakerphone transcripts in Hindi, Hinglish, or English (no background call recording).
- **Urgent help / SOS**: one-tap `1930` dialling (`ACTION_DIAL`), SOS checklist, family safety contact & code word (`ACTION_SENDTO`).
- **Complaint helper**: suggests a portal category, redacts obvious OTP/PIN/CVV/password values, marks clipboard copies as sensitive (`IS_SENSITIVE`), and opens the official cybercrime portal in the browser only on user tap.
- **Scam rehearsal & Official contacts**: 4 interactive practice scenarios and offline verified-number directory.

### 2. Scan (`lib/ui/safety_scan_screen.dart`)
- Paste, share-intent, camera QR scan, or screenshot OCR (Roman script via ML Kit).
- Routed through **`ScanPipeline.instance.analyze()`**: deterministic rule engine (now with Devanagari Hindi + English patterns) → `AiRouter` explanation (on-device Gemma when a compatible `.task` model is bundled, deterministic fallback otherwise) → indicator-only local event log (digits masked, clearable from Settings).
- URLs are parsed locally, never visited or resolved. UPI QRs are classified locally, never executed.

### 3. Settings (`lib/ui/settings_screen.dart`)
- Language switcher (`Hindi`, `English`, `Hinglish`), dark mode, family safety, notification access deep-link, Avatar Studio, privacy disclosures, and one-tap local data wipe.

## Architecture

```mermaid
flowchart TD
    NOTIF[Android Notifications] --> NLS[SurakshaNotificationListener.kt]
    NLS -->|Main-thread EventChannel| GUARD[NotificationGuard]
    NLS -.->|UI dead fallback| NATIVE[Native Hindi/EN keywords]
    NATIVE --> OVL[ShieldOverlayService + TTS + Vibrate]
    GUARD --> OVL

    INP[Paste / Share / QR / OCR] --> PIPE[ScanPipeline.analyze]
    PIPE --> ENG[ScamEngine · 10 signals EN + Devanagari]
    ENG --> AI[AiRouter · LocalGemma → RuleFallback]
    AI --> UI[LiveRiskCard + Grounded Explanation]
    PIPE --> LOG[EventLog · indicators only, masked]
```

## Privacy, by architecture

- **No `INTERNET` permission** in release builds (`tools:node="remove"` in `AndroidManifest.xml`), enforced on every release build by `aapt2 dump permissions` in CI.
- **No `allowBackup`**, no analytics, no crash reporting, no accounts, no cloud AI.
- **On-device only**: notification bodies and call-check transcripts are scored in memory and never stored; complaint drafts redact obvious secrets and flag clipboard copies as sensitive.
- **User always confirms external actions**: `1930` uses `ACTION_DIAL`, family alerts use `ACTION_SENDTO`, and portal reporting opens the external browser only when tapped.

## Detection Engine & Evaluation

- `lib/rules/signals.dart` — 10 deterministic detectors (`LINK_RISK`, `SECRET_REQUEST`, `URGENCY_THREAT`, `REWARD_LURE`, `PAYMENT_PULL`, `CALLBACK`, `REMOTE_ACCESS`, `JOB_LURE`, `DIGITAL_ARREST`, `IMPERSONATION`) covering English and Devanagari Hindi, with advisory-negation guards so safety messages (e.g., *"Do not share your OTP"* / *"ओटीपी किसी को न बताएं"*) do not trigger false alarms.
- Rubric corpus (`test/eval_harness_test.dart`, 289 cases): 100% agreement with the documented rubric (`audit/eval_report.json`).
- Held-out phrasing set (`test/heldout_eval_test.dart`, 55 templates): **98.2% family / 100% verdict accuracy**, 0 missed scams, 0 benign messages flagged dangerous (`audit/heldout_report.json`; unedited first pass kept in `audit/heldout_report_first_pass.json`).
- Privacy audit (`test/privacy_audit_test.dart`, 26 tests): verifies manifest, `pubspec.yaml`, assets, clipboard caps, and redacted storage directly against repository files.

## Attribution / originality

Suraksha UP is built by Samarth Pandey on top of his own earlier project **ScamShield**. The base rule engine, scan pipeline, URL/QR analyzers, and optional Gemma wrapper come from ScamShield; the Suraksha UP layer adds the floating shield overlay, notification guard with combined-signal escalation, Hindi/Hinglish/English safety experience, Devanagari rule coverage, voice guide avatar, complaint drafting helper, and UP public-safety design. Some legacy ScamShield screens remain in `lib/ui/` (e.g. `home_screen.dart`, `radar_screen.dart`, `timeline_screen.dart`, `command_screen.dart`, `judge_screen.dart`) but are not mounted in the current 3-tab shell.

## Build & Test

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Optional on-device Gemma explanations: agree to the Gemma terms, place `gemma-3-1b-it.task` in `assets/models/` (gitignored; never downloaded at runtime), and rebuild. Without it, the grounded deterministic fallback runs with identical verdicts.

## Known Limitations

- **Devanagari OCR**: screenshot OCR currently uses ML Kit Latin script; paste/share works for Devanagari text.
- **Live call audio**: Android blocks WhatsApp/carrier caller audio access; *Check this call* uses user description or optional tap-to-speak microphone input only.
- **Payment-during-call guard**: decision logic (`lib/suraksha/payment_guard.dart`) is implemented as a preview; foreground-app detection via Usage Access is not yet wired natively.
- **Device verification**: overlay behavior over banking/UPI apps, OEM background limits, offline TTS voice pack availability, and battery impact need physical-device testing. See `NOTES.md`.
- **Environment variables**: none required.
