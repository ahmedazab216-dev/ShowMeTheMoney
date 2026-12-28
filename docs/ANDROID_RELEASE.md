# Android release and Google Play test track

## Native application

- Framework: Capacitor 9.2.1, pinned in `package.json`.
- Application ID: `com.automanbey.showmethemoney`.
- Web assets: Vite `dist/`.
- Android target: API 37; minimum API 26.
- Build outputs: debug APK for device testing and release AAB for Play.

The CI workflow creates the native Android project from the pinned Capacitor configuration on each run. The web application remains the shared source of product UI and business logic.

## Build pipeline

Every push and pull request runs the web build and Android build. The Android workflow uploads:
- `app-debug.apk` — internal device testing only.
- `app-release.aab` — release bundle. It is signed only when the protected upload-key secrets are configured.

The workflow assigns a monotonically increasing Android `versionCode` from the GitHub Actions run number.

## Signing secrets

Create an upload key under the company owner's control and keep a secure offline backup. Never commit the keystore or its passwords. Add these repository Actions secrets:

- `ANDROID_KEYSTORE_BASE64` — Base64-encoded JKS/PKCS12 upload keystore.
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Without these secrets, CI produces an unsigned release AAB; it is not eligible for Play upload.

## Google Play internal testing

Before automated upload:
1. The owner creates the app in Play Console using package ID `com.automanbey.showmethemoney`.
2. Complete the initial app setup, store listing, privacy policy URL, App access instructions, Data safety form, content rating, target audience and required declarations.
3. Enable the Google Play Developer API and create a service account with release-management permission for this app.
4. Add its JSON key as the GitHub Actions secret `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`.
5. Configure the upload-key secrets above.
6. Run the **Web and Android CI** workflow manually and set `publish_to_play` to true. The upload targets the **internal** track with draft status; the owner reviews and starts the test release in Play Console.

The workflow deliberately does not upload on ordinary pushes. The app must exist in Play Console first; the first AAB may need to be uploaded manually to establish the package.

## Release gates

Do not promote to closed/open testing or production until:
- A signed AAB has been verified in Play Console.
- Login, owner/staff/viewer permissions and RLS have passed authenticated tests.
- RSS discovery has been tested with approved feeds and its imported records reviewed.
- Supplier identity, stock availability and ownership evidence have been checked.
- Match-to-deal conversion and commission evidence are tested end-to-end.
- Privacy policy and Data safety disclosures accurately reflect deployed behavior.
- The upload key is backed up by the owner.

## Daily discovery activation

The repository workflow is scheduled daily at 04:17 UTC (07:17 Tanzania time). To activate its scheduled RSS run, use one strong random secret value and configure it in both places:

- Supabase Dashboard → Edge Functions → Secrets: `DISCOVERY_CRON_SECRET`.
- GitHub repository → Settings → Secrets and variables → Actions: `DISCOVERY_CRON_SECRET`.
- Add the project's anon API key as GitHub Actions secret `SUPABASE_ANON_KEY`.

The Edge Function validates the shared secret before using the service-role key for this server-side scheduled job. Browser requests continue to require a valid signed-in team session. Never place the service-role key in GitHub workflow files or the browser.
