# PR APK certificate verification

## Why
The first `/apk` run built and signed the APK correctly but failed silently in "Verify the signing certificate": the step grepped for the exact line `Signer #1 certificate SHA-256 digest`, whose wording differs between apksigner build-tools versions. The line never appeared, `grep` failed and `set -euo pipefail` aborted the step before any comparison or message.

## What changes
- Align the verification step in `pr-apk.yml` with the Release workflow method that already works: `apksigner verify --print-certs --verbose`, a generic `certificate SHA-256 digest:` grep and extraction of the 64-hex digest.
- If no digest can be read, fail with a clear error and the full apksigner output instead of exiting silently.
- Nothing else changes: trigger, signing, app label and artifact naming stay as in changes 26 and 27.
