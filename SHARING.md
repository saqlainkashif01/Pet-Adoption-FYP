# Share the laptop app for Chrome testing

Start an eight-hour password-protected HTTPS testing session from the project root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/start-sharing.ps1
```

The command starts the local API/database, builds `frontend/build/share-web` with a same-origin API address, and prints a temporary public URL and sharing password. Send both to your friend. They open the link in Chrome, enter the sharing password, then sign into the app.

Demo app accounts:

| Role | Email |
| --- | --- |
| Adopter | demo.adopter@example.com |
| Donor | demo.donor@example.com |
| Admin | demo.admin@example.com |

App password for all three: `PetAdopt@123`. This is different from the temporary sharing password.

Keep the laptop awake, online, and the local backend/database running. Code and data remain on the laptop; compiled browser assets and API responses are served through the tunnel. Your friend's test actions change this same local database. Use test information and demo accounts.

The session expires after eight hours or when the gateway/tunnel stops. Starting again creates a new URL and sharing password. To reuse the most recent browser build without rebuilding, add `-SkipBuild`; only do that when frontend source has not changed since the shared build.

Stop access without stopping the local API/database:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/stop-sharing.ps1
```

The gateway serves only the shared browser build, API, and application uploads. It does not serve the source tree, database files, or `.env`. It checks its access cookie on assets/API/uploads and rejects expired sessions. Private document URL signatures are still checked by the API.

The 7 November session was checked in Chrome over its public HTTPS address: all three demo roles signed in, loaded home, and restored their sessions after reload without captured JavaScript runtime exceptions. API checks confirmed three listings per role and successful HTTPS image retrieval. Unauthenticated API calls and incorrect sharing passwords returned 401; `/.env` returned 404. Evidence: `artifacts/shared-browser.json`, `artifacts/shared-api-check.json`, and `artifacts/shared-chrome-*.png`.

Browser capabilities and unverified provider features are described in [LOCAL_READINESS.md](LOCAL_READINESS.md). Chrome uses manual animal/breed entry; card PaymentSheet needs the native app and configured test keys. Real email workflows still need owner-controlled Firebase configuration.

Cloudflare Quick Tunnels are temporary development links with no uptime guarantee; see [Cloudflare's documentation](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/). This is a testing session, not an always-on deployment.
