# Suraksha UP — build notes, permission & policy risks

## v0.3 avatar and complaint assistance

- The original shield puppet has a native floating renderer and a Flutter renderer. Tapping it opens a visible voice guide. A mouse hover can play a greeting. It never starts the microphone. Avatar Studio saves movement style, speed and range on the phone. Dragging to Remove still hides the overlay.
- The guide uses the installed offline Android voice and recognizer. It offers a typed fallback and uses fixed, localized assistance paths for safety advice, 1930 and complaint preparation. It does not listen to caller audio.
- The complaint helper suggests a portal category and prepares an editable draft in memory. Users explicitly choose to copy the draft or open the official government portal. Android marks the copied draft as sensitive. Login, OTP, CAPTCHA, evidence upload and final submit take place on the portal. Suraksha has no Internet permission and does not record a submission or acknowledgement number.
- The model picker is gone. Gemma installation checks the app's packaged asset manifest and phone capacity before copying a compatible model from the APK. The public demo contains no model file and uses the offline rule engine. It has no runtime model downloads.

## v0.2 demo UI and feature status

- First launch offers Hindi, English and Roman Hindi, with tap-to-hear choices.
  The language is stored locally and can be changed from the shield header or
  Settings. The Dart language enum keeps safety copy and translations tied to
  the existing rule identifiers. Android stores the same choice for warnings
  generated after the Flutter UI exits. Voice uses an installed offline voice.
- The shield displays warning levels and reasons from notification scoring.
  The floating icon can be hidden from its controls or dropped on Remove.
  Hiding it does not revoke notification access. Alert notifications depend on
  the notification permission and OEM behaviour.
- Check this call accepts a user's own description by typing or using Android's
  on-device speech recognizer on supported Android 12+ phones. It does not
  record, intercept, or access WhatsApp or carrier caller audio. The transcript
  is discarded after scoring.
- Family setup saves a phone number and code word locally. SOS can open an
  editable SMS that the user reviews and sends, dial 1930, or open the official
  reporting site on request. The SOS checklist is kept in memory. Reports are
  neither pre-filled nor filed automatically. Incident packet persistence,
  encryption and retention are not implemented.
- Payment-during-call detection and model downloads are previews. The model
  screen uses available RAM and storage to show which tier fits, with Lite as
  the active mode. The Android release manifest removes inherited INTERNET
  permission. Reporting opens an external browser.
- Physical-device verification is still needed for overlay behaviour over
  WhatsApp and UPI apps, OEM background limits, installed Hindi/English voices,
  notification access, offline speech recognition and battery use. The notes
  below record the original demo architecture and constraints.

Branch `suraksha-up`, built on top of ScamShield. Design language:
deep green + restrained saffron, solid colours, Hindi-first, large
touch targets, shield motif. No gradients/glassmorphism/chat bubbles.

## Feature 1 — Floating shield overlay
- Native `ShieldOverlayService.kt` (WindowManager
  TYPE_APPLICATION_OVERLAY) + Dart control channel `suraksha/shield`.
- Permissions: `SYSTEM_ALERT_WINDOW` (special access, user grants in
  system settings), `FOREGROUND_SERVICE` (specialUse type),
  `POST_NOTIFICATIONS`, `VIBRATE`.
- **Play policy risk:** overlay + foreground-service specialUse both
  need justification in Play Console; declare the anti-fraud purpose
  with a demo video. Apps that abuse overlays get rejected — ours only
  draws a shield bubble + warning panel, never mimics system UI,
  never covers credential entry to harvest input.
- **Banking apps** may block/hide overlays on their screens. Fallback:
  high-priority notification + Hindi TTS (`showFallbackNotification`).
- Hindi TTS uses the phone's built-in engine (hi-IN). If the Hindi
  voice pack is missing, falls back to default locale — verify on a
  real low-end phone; some OEMs ship without Hindi TTS data.
- NOT verified without a physical device: overlay drag/tap behaviour,
  OEM background-kill behaviour (Xiaomi/Oppo/Vivo aggressively kill
  foreground services), TTS voice availability, vibration patterns.

## Feature 2 — Notification guard
- `SurakshaNotificationListener` (NotificationListenerService). User
  must enable in Settings > Notification access; we cannot request it
  with a runtime dialog, only deep-link to settings.
- **Play policy risk:** notification access is sensitive; Play
  requires a prominent disclosure + declaration. Justification:
  on-device scam detection, no data leaves the phone, message bodies
  are scored in memory and never stored, OTP values never persisted.
- Privacy: the Dart guard returns only level/reasons/sender-hash;
  notification text is never written to disk or logs.
- If the Flutter engine is dead (app swiped away), the native
  keyword fallback still raises the shield; full rule-engine scoring
  resumes when the app next runs. Honest limit, not faked.
- WhatsApp call audio is NOT accessible (Android restriction). The
  guard uses signals around the call (trap message during call,
  payment app during call in a later feature), never call recording.

## Feature 3 — Explainable Fraud Risk Card
- Reasons are generated only from signals that actually fired;
  Hindi copy per signal id, one clear action, voice reads the same
  text as the card shows.
- No new permissions.

## General
- No INTERNET permission added. No analytics, no accounts, no cloud.
- Everything above needs on-device verification before any demo claim:
  overlay over WhatsApp/UPI apps, notification listener on OEM skins,
  Hindi TTS quality, battery impact of the foreground service.

## Features 4-11 (logic + demo slice)
- 4 Check-this-call: phrase scoring in Dart; native Hindi STT wiring
  (SpeechRecognizer, tap-only mic) still TODO on device. WhatsApp
  caller audio is inaccessible — never claimed otherwise.
- 5 Payment-during-call: decision logic done; foreground-app
  detection needs Usage Access permission (user grants in settings)
  or accessibility. We will use Usage Access only; native reporter
  still TODO. Play declaration required for usage access.
- 6 Family: models + code-word prompt + incident packet done;
  setup UI and SMS/share sending still TODO.
- 7 SOS: checklist state machine + golden-hour clock done; dial
  1930 wired; portal Custom Tab + packet encryption/auto-delete
  still TODO. No silent auto-filing claim (no NCRP API).
- 8 Rehearsal: 4 Hindi scenarios, playable in app (Suraksha tab).
- 9 Contact verifier: offline directory + exact-match verification;
  bank numbers must be re-verified against official sites pre-release.
- 10 QR check: Hindi explanation over existing QR classifier;
  camera entry exists via Lens tab.
- 11 Model picker: tier logic + dropdown in Suraksha tab; actual
  model download/hash-verify/RAM detection still TODO.
- Demo slice: Suraksha tab (shield status, start shield, demo alert,
  rehearsal, model picker, official contacts).

## Rebrand (new project, not appended to ScamShield repo)
- App name Suraksha UP, package suraksha_up, applicationId
  com.surakshaup.app.suraksha_up, README with honest attribution:
  built on Samarth's own ScamShield engine. Original repo untouched.
  Nothing pushed to GitHub; awaiting Samarth's approval.
