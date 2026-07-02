# CmdTab

CmdTab is an independent, MIT-licensed macOS window switcher for people who want fast keyboard-driven movement between windows.

This project is not affiliated with AltTab, AltTab Pro, lwouis, or any other window-switcher project. CmdTab is a clean-room implementation: source code, UI, text, command names, screenshots, assets, and branding must be original to this repository.

## Current status

CmdTab has completed its clean-room foundation and now contains a native SwiftPM macOS 14+ skeleton. The current implementation target is a local-first app with:

- one configurable press-to-toggle global shortcut;
- an original window switcher UI;
- icon-and-title fallback when capture permissions are denied, with the denied state kept visible in diagnostics;
- optional ScreenCaptureKit thumbnails when Screen Recording is granted;
- Accessibility diagnostics and structured focus errors;
- local-only CLI/IPC seams for status and diagnostics, with no network listener.

The G005 CLI/IPC surface is intentionally local and uses versioned JSON responses. `CLIRequest`, `CLIResponse`, and `CLIErrorSchema` model command input, schema version, structured payloads, exit codes, stable error codes, remediation, and failure details for an on-device helper path. Release status is reported through `ReleaseDiagnostics`, including app version, build number, macOS version, settings, generated time, and explicit permission blockers.

## Platform target

- macOS 14.0 Sonoma or newer.
- Native Swift app packaged with SwiftPM.
- `CmdTabCore` for platform-neutral service seams and model logic.
- `CmdTabApp` for the native macOS app shell.
- AppKit for the latency-sensitive app, input, overlay, Accessibility, and focus path.
- SwiftUI where it fits settings, onboarding, diagnostics, and about screens.

Older macOS releases are out of scope for the first public version.

## Privacy and permissions

CmdTab is planned as a local-first app. The MVP must remain useful when optional permissions are denied.

| Capability | Permission posture |
| --- | --- |
| Press-to-toggle shortcut | Does not require Input Monitoring. |
| Window metadata | Uses public macOS metadata where available. |
| Focus and richer window state | Requires Accessibility for reliable per-window focus behavior. |
| Thumbnails | Requires Screen Recording and falls back to icon/title cards when denied. |
| CLI/IPC | Local-only process communication; no socket listener, cloud service, or telemetry. |

No telemetry is planned for the MVP.

## Release diagnostics

Release builds must keep permission and readiness failures visible instead of hiding them behind successful packaging. A release candidate is not ready when `ReleaseDiagnostics.readinessBlockerCodes` contains missing metadata, invalid settings, or denied, restricted, unknown, or not-determined permissions needed by the candidate's advertised behavior.

Diagnostics shown to users, maintainers, or automation should include:

- app version and build number;
- macOS version;
- Accessibility, Screen Recording, and Input Monitoring permission states when relevant;
- settings that materially affect launch, capture, or focus behavior;
- clear remediation text for each blocking issue.

## Signing and notarization

Unsigned artifacts are acceptable for local development and CI smoke testing. Public distribution must use Apple Developer ID signing and notarization.

Release maintainers should provide these inputs only through GitHub Actions secrets or local keychain configuration:

- Developer ID Application certificate and private key;
- keychain password for temporary CI keychain import;
- Apple ID issuer, key ID, and App Store Connect API key for `notarytool`;
- bundle identifier and hardened runtime entitlements when an app bundle packaging step exists.

The release workflow builds and tests on GitHub-hosted macOS, uploads the unsigned SwiftPM archive as a workflow artifact, and publishes the same archive as a GitHub Release download. It must not require secrets by default and must not publish notarized claims unless stapling or notarization has actually completed.

## Assets and screenshots

All product screenshots, icons, diagrams, previews, and marketing images must be original to this repository. Do not copy another app's screenshots, colors, layout, iconography, product copy, or trade dress. Placeholder files under `Assets/` describe the expected future assets; they are not release artwork.

When adding assets:

- create them specifically for CmdTab;
- keep source files or generation notes when practical;
- avoid names, compositions, and labels that imply affiliation with another window switcher;
- update release notes only with screenshots captured from CmdTab itself.

## Clean-room rules

Before contributing, read [`IP_CLEANROOM`](IP_CLEANROOM). In short:

- Do not copy or derive from GPL/proprietary source code.
- Do not copy UI text, docs, localization, CLI output, assets, screenshots, names, or trade dress from another app.
- Use Apple public documentation, original requirements, empirical testing, and project-owned designs.
- Keep dependency licenses MIT-compatible.

## Repository layout

- `Sources/CmdTabCore/` contains platform-neutral service seams and pure model logic.
- `Sources/CmdTabApp/` contains the native macOS app shell.
- `Tests/CmdTabCoreTests/` contains pure XCTest coverage for skeleton behavior.
- `docs/RELEASE.md` contains release preparation, signing, notarization, and clean-room checks.
- `Assets/` contains original-asset placeholders and must only receive CmdTab-owned assets.
- Foundation policy files remain in the repository root and `.github/`.

## Planned milestones

1. Clean-room repository foundation.
2. Native macOS app skeleton and service seams.
3. Permission and window model spike.
4. MVP switcher and focus behavior.
5. CLI, packaging, release, and GitHub publication.

## License

CmdTab is released under the MIT License. See [`LICENSE`](LICENSE).
