# CapBitz AI — Bitz AI Auto Captions

AI video captioning studio for Android/iOS with exact word-level timestamps, creator animation presets, Hinglish + multilingual Indic script support, and Firebase-backed **Bitz AI** cloud transcription.

---

## Live Backend Status (Firebase Project: `capbitz-4c999`)

Cloud Firestore `(default)` Standard database + `firestore.rules` + Cloud Functions (`us-central1`, Node.js 22 Gen 2) are **deployed** on `capbitz-4c999` ([functions/src/index.ts](functions/src/index.ts), [functions/src/wallet.ts](functions/src/wallet.ts), [firestore.rules](firestore.rules)):
- **Bitz AI Transcription (`transcribeAudio`):** Runs the **₹0 Dual Free-Tier Cascade** ([functions/src/transcribe_pipeline.ts](functions/src/transcribe_pipeline.ts)) with atomic server-side Firestore token reservation & automatic refund on ASR error (single charge across multi-chunk jobs via `jobId`).
  1. **Primary (Cloudflare Workers AI Free Tier):** `@cf/openai/whisper-large-v3-turbo` (`vad_filter: true`, ~10,000 Neurons/day ≈ ~3.5+ hrs/day free).
  2. **Automatic Fallback (Google AI Studio Free Tier):** `models/gemini-3.5-transcribe` (`timestamp_granularities: ["word"]`) if Cloudflare hits quota/`429` or is unconfigured.
  3. **Text-Only Script Polish & Instant Translation (`translateCaptions`):** `gemini-3.5-flash-lite` (no duplicate audio upload) for Roman Hinglish, regional Indic spelling, and fast editor translation while keeping word timings synced.
- **Server-Side Token Wallet & API Burnout Guard (`syncUserWallet`, `grantAdReward`, `verifyAndApplyPurchase`, [functions/src/burnout_guard.ts](functions/src/burnout_guard.ts)):**
  - `20` starter tokens on first verified Google Sign-In + `+10` free tokens per UTC day.
  - Duration pricing: `<10m = 5` | `10-30m = 10` | `30-60m = 20` | `>1h = 35` Tokens.
  - Rewarded Ads (`+5` Tokens, server-capped at `10` ads/day) + Banner & Export Interstitial Ads via `google_mobile_ads` (currently configured with Google official **Test IDs**).
  - Google Play Billing SKUs via `in_app_purchase`: `capbitz_tokens_100` (`₹99`), `capbitz_pro_monthly` (`₹199/mo`), `capbitz_pro_yearly` (`₹1,199/yr`, 50% OFF) — ad-free & unlimited captions.
  - **API Burnout Protection:** Per-user cooldowns (`4s` ASR / `5s` Translate), daily fair-use limits (`35m/day` Free, `90m/day` Pro ASR; `15/day` Free, `80/day` Pro Translate), payload bounds (`15m` chunk, `2h` video, `180` translate cues), global RPM ceiling (`25/min`), global daily safety budgets (`240 ASR mins/day`, `2,000 translates/day`), shared Firestore circuit breakers on Cloudflare/Gemini `429` errors (no double retries on `429`), `maxInstances: 10`, and emergency `BITZ_AI_DISABLED=true` kill switch.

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

   # Optional API Burnout Guard tuning & emergency switch
   CAPBITZ_MAX_GLOBAL_RPM=25
   CAPBITZ_MAX_GLOBAL_DAILY_ASR_MINUTES=240
   CAPBITZ_MAX_GLOBAL_DAILY_TRANSLATES=2000
   BITZ_AI_DISABLED=false
   ```
2. **Redeploy `transcribeAudio` with your `.env` values:**
   ```powershell
   npx firebase-tools deploy --only functions --project capbitz-4c999
   ```
3. **Enable Google Sign-In & Add Android SHA-1 (Anonymous Auth Disabled):**
   - App forces **Continue with Google** on launch (`GoogleSignInPage`); legacy anonymous auth is disabled on both client and server (`transcribeAudio` rejects `anonymous` tokens).
   - Open Firebase Console (`capbitz-4c999`) → **Authentication → Sign-in method** → enable **Google** (disable **Anonymous** if enabled).
   - Open **Project Settings → Your apps → Android (`com.otterbitz.capbitz`) → Add fingerprint** and add your debug/release SHA-1 & SHA-256:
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

- **Phase 1 (Complete):** ₹0 dual free-tier Bitz AI backend, forced Google Sign-In, 0 MB local model downloads, offline blocking, proportional template previews, expanded timeline editor.
- **Phase 2 & Phase 3 (Complete — Active in Dev):**
  - Google AdMob `AppOpenAd` on returning app launch (`60s` full-screen cooldown), adaptive banners (Home, Projects, Templates, Processing), pre-export interstitials, and rewarded video ads (`+5` Tokens, max `10/day`) using Google official Test IDs (`CAPBITZ_ADMOB_*` overrides ready).
  - Strict Cloud Firestore `users/{uid}` server wallet + `transactions/{txnId}` ledger (`firestore.rules` bans client balance mutations), `20` starter + `+10` daily free tokens (no 30-day cardless bypass), Play Billing SKUs (`capbitz_tokens_100`, `capbitz_pro_monthly`, `capbitz_pro_yearly`).
- **Phase 4 (Play Store Production Release Checklist):**
  1. Replace test AdMob App IDs & Ad Unit IDs (`android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `--dart-define=CAPBITZ_ADMOB_APP_OPEN_ANDROID`, `CAPBITZ_ADMOB_BANNER_ANDROID`, `CAPBITZ_ADMOB_INTERSTITIAL_ANDROID`, `CAPBITZ_ADMOB_REWARDED_ANDROID` + iOS equivalents).
  2. Create matching products `capbitz_tokens_100`, `capbitz_pro_monthly`, `capbitz_pro_yearly` in **Google Play Console** (7-day trial configured inside Play Console offer).
  3. Add server-to-server Google Play Developer API (`androidpublisher.purchases.*`) receipt validation inside `verifyAndApplyPurchase` ([functions/src/index.ts](functions/src/index.ts)).
  4. Migrate `.env` keys to Firebase Secret Manager (`defineSecret(...)`), set `ENFORCE_APP_CHECK=true`, and register release SHA-256 Play Integrity fingerprints.
