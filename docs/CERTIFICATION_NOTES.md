# Microsoft Store certification notes — Streamore

Use this as the **"Notes for certification"** text when submitting the MSIX package.

---

Streamore is a generic OTT player with a Netflix-style interface. **It does not include, bundle, host, recommend or link to any copyrighted video content or pirate service.**

For evaluation, no account is required:

1. Open the app.
2. Click **Modo demo** (Demo Mode) on the sign-in screen. The interface is in Spanish.
3. A fictional catalog is shown (fictional titles and generated artwork). Every item plays an open film from the **Blender Foundation** (CC BY) as a placeholder.

User content comes only from the Xtream server or M3U playlist **explicitly entered by the user**. The app also requests the public weekly trending list from TMDB, without sending any user data. No server address, username or password is shipped with the package, and no credentials are included in the submission.

- No in-app purchases, subscriptions, ads, analytics or telemetry.
- No user accounts are created by the developer.
- Xtream credentials and playlist URLs are stored locally with the platform secure storage (Windows Credential Manager / DPAPI) and are never logged or sent to a developer-operated server.
- Watch progress is stored locally and contains no playback URLs or credentials.
- Unwatched episode previews are blurred locally to avoid spoilers; no additional data is stored or transmitted.
- Watched markers are local item identifiers only and are cleared on sign-out; they contain no content metadata, URLs or credentials.
- "My list" is a local library with user-created folders. It stores only local identifiers, folder names and timestamps; titles and artwork are read from the catalog. It is cleared on sign-out.
- "Export copy" writes a backup file only where the user chooses. It holds watch progress, lists and preferences, never the server, user name, password or playlist URL. The app does not upload it.
- "Sync with the phone" runs only while its QR code is on screen, for 10 minutes at most. The PC answers on the local network to a phone that scans the code. Watch progress, lists and preferences go directly between both devices, encrypted with a one-time code, never the server, user name, password or playlist URL. No developer server is involved. Windows may ask for network access.
- Programme reminders are stored locally and need no server.
- `runFullTrust` is required because playback uses the Win32 `media_kit`/libmpv engine and credentials use the Windows Credential Manager.
- Some providers only offer plain HTTP; the app allows the user to configure such a server. Traffic goes directly to the server the user chose.

Privacy policy: <https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md>

Contact: GitHub → Security tab → Report a vulnerability, <https://github.com/glinbor-studio/streamore>.
