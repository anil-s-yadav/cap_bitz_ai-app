# CapBitz AI — Bitz AI Auto Captions

AI video captioning studio for Android/iOS with exact word-level timestamps, creator animation presets, Hinglish + multilingual Indic script support, and Firebase-backed **Bitz AI** cloud transcription.

---

## Live Backend Status (Firebase Project: `capbitz-4c999`)

The Cloud Function `transcribeAudio` (`us-central1`, Node.js 22 Gen 2) is **already deployed** on `capbitz-4c999` ([functions/src/index.ts](functions/src/index.ts)).

It runs a **₹0 Dual Free-Tier Cascade** ([functions/src/transcribe_pipeline.ts](functions/src/transcribe_pipeline.ts)):
1. **Primary (Cloudflare Workers AI Free Tier):** `@cf/openai/whisper-large-v3-turbo` (`vad_filter: true`, ~10,000 Neurons/day ≈ ~3.5+ hrs/day free).
2. **Automatic Fallback (Google AI Studio Free Tier):** `models/gemini-3.5-transcribe` (`timestamp_granularities: ["word"]`) if Cloudflare hits quota/`429` or is unconfigured.
3. **Text-Only Script Polish (Google AI Studio Free Tier):** `gemini-3.5-flash-lite` (no duplicate audio upload) for Roman Hinglish, regional Indic spelling, and creator punctuation while keeping word timings synced.

---

## Resume Checklist (Activate Live Keys in 2 Minutes)

`functions/.env` is gitignored and deployed privately into Cloud Run env vars (never compiled into the mobile APK).

1. **Add Free-Tier API Keys:**
   Copy [functions/.env.example](functions/.env.example) to `functions/.env` and fill one or both:
   ```env
   # Cloudflare Dashboard -> AI -> Workers AI -> Use REST API
   CLOUDFLARE_ACCOUNT_ID=
   CLOUDFLARE_API_TOKEN=

   # https://aistudio.google.com/apikey
   CAPBITZ_GEMINI_API_KEY=
   ```
2. **Redeploy `transcribeAudio` with your `.env` values:**
   ```powershell
   npx firebase-tools deploy --only functions --project capbitz-4c999
   ```
3. **Enable Google Sign-In & Add Android SHA-1 (Anonymous Auth Disabled):**
   - App forces **Continue with Google** on launch (`GoogleSignInPage`); legacy anonymous auth is disabled on both client and server (`transcribeAudio` rejects `anonymous` tokens).
   - Open Firebase Console (`capbitz-4c999`) → **Authentication → Sign-in method** → enable **Google** (disable **Anonymous** if enabled).
   - Open **Project Settings → Your apps → Android (`com.example.cap_bitz`) → Add fingerprint** and add your debug/release SHA-1 & SHA-256:
     - Debug `SHA1`: `14:2F:00:56:E6:AC:48:AA:4D:3B:32:FF:C8:5D:8F:C8:98:62:AA:0E`
     - Debug `SHA256`: `EE:8F:34:49:0E:12:FE:C5:10:90:FB:6B:E4:31:16:C9:A6:20:1D:B3:34:7B:23:C4:F0:B6:61:9C:DB:84:1F:FF`
   - Download the updated `google-services.json` (so `oauth_client` is populated) and place it at [android/app/google-services.json](android/app/google-services.json).

### Optional Local Dev Run (Bypassing Cloud Function)
```powershell
flutter run --dart-define=CAPBITZ_GEMINI_API_KEY=your_key_here
```

---

## Verification Commands

- **Cloud Functions build & unit tests (`functions/`):**
  ```powershell
  npm --prefix functions run build
  npm --prefix functions test
  ```
- **Flutter analysis & tests:**
  ```powershell
  flutter analyze --no-pub
  flutter test --no-pub
  ```

---

## Development Roadmap (Phases 1 → 4)

All Phase 2/3 code (`CreditsBloc`, Ads/Tokens/Pro UI, `ModelManagerPage`, `LocalTranscriptionRepository`) is preserved in comments or existing BLoCs — **nothing important was deleted**.

- **Phase 1 (Current — ₹0 Dev Build):**
  - Free for all, 0 MB local model downloads, offline transcription blocked, **Bitz AI** branding across Home, Config, Processing, Editor, Projects, and Settings.
  - Projects filters: `All`, `Reels 9:16`, `Landscape 16:9` (+ search by language name/code).
- **Phase 2 (Ads):**
  - Restore Rewarded Ads & Export Interstitial Ads; keep free usage guarded (`≤ 2 min` clips, daily ad cap) so ad eCPM stays cash-positive.
- **Phase 3 (Auth, Tokens & Google Play Billing):**
  - Google Sign-In (`firebase_auth`), Firestore server-side token reservation/refund hooks (comment slots marked in `functions/src/index.ts`), and **Google Play Billing** (UPI Autopay friendly; no Razorpay needed inside Play Store apps):
    - Replace cardless 30-day unlimited trial with **3 Free Reels** on install or UPI-attached **7-day trial**.
    - Recommended India/Global pricing: **₹99** token pack (`60 mins`), **₹199/mo** Pro (`200 mins/mo` fair-use), **₹1,199/yr** Pro (`2,400 mins/yr`).
  - When scaling past free tiers, spill over Whisper traffic to low-cost paid ASR (e.g., DeepInfra `whisper-large-v3-turbo` at `$0.0002/min` + text-only `gemini-3.5-flash-lite` Hinglish polish).
  - Switch keys in `functions/src/index.ts` from `.env` to `defineSecret(...)` (Secret Manager) and enable Firebase App Check (`ENFORCE_APP_CHECK=true` with Play Integrity).
- **Phase 4 (Play Store Release):**
  - Final store build & release on Google Play (`com.example.cap_bitz` / production package ID check, Play Integrity SHA-256 fingerprints registered in App Check).
