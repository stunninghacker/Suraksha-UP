# Suraksha UP — Pitch

## Problem
Uttar Pradesh records the highest volume of cyber-fraud complaints in India. Victims are often non-technical citizens and elderly family members who receive a scary "account blocked" / "electricity cut" / "digital arrest" message or call and obey before anyone can stop them. Reporting portals were built for people who can fill forms; fraud targets people who cannot.

## Why on-device & voice-first matter
- **Privacy by architecture:** Release builds strip `INTERNET` permission completely (`tools:node="remove"`, verified in CI via `aapt2`). Notifications and SMS content never leave the phone.
- **Latency, cost, and reach:** Verdicts run in milliseconds with zero server cost and work in low-connectivity / airplane-mode conditions across rural and semi-urban UP.
- **Accessible by design:** Hindi, Hinglish, and English with large touch targets, solid high-contrast states, floating shield overlay, vibration, and offline voice guidance.

## Hybrid deterministic + optional on-device LLM design
- **Rules own the verdict:** 10 deterministic detectors (English + Devanagari Hindi) with exact spans, advisory-negation guards, and combined-signal escalation (a lone OTP is yellow at most).
- **Gemma only explains (when bundled):** Optional local `gemma-3-1b-it.task` via `flutter_gemma`, constrained by a grounding sanitizer so it can never invent unfired signals or flip a verdict; deterministic fallback runs identically when absent.
- **Citizen-in-control reporting:** Complaint drafting suggests a portal category, redacts obvious OTP/PIN/CVV/password values, marks clipboard copies sensitive, and opens `cybercrime.gov.in` only on explicit user action. One-tap `1930` dialling uses `ACTION_DIAL`.

## Competitive gap
- **Cloud spam filters (Truecaller, carrier lists):** Rely on cloud uploads and binary spam labels, miss zero-day messages, and offer little Hindi explainability.
- **Online AI chatbots:** Slow, require connectivity, leak sensitive messages, and can hallucinate verdicts.
- **Suraksha UP:** Offline, zero-`INTERNET` release APK, Hindi/Hinglish/English voice-first intervention, combined-signal escalation, and grounded explanations.
