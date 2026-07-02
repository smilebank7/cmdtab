# CmdTab release guide

This guide describes the release path for CmdTab without requiring credentials in normal CI. It is intentionally conservative: unsigned artifacts may be prepared for inspection, but public distribution requires Developer ID signing and Apple notarization evidence.

## Release posture

- CmdTab is MIT licensed and clean-room authored.
- Release builds target macOS 14.0 or newer.
- The command and automation surfaces are local-only. CLI/IPC status and diagnostics must not open a network listener or send telemetry.
- Permission failures must stay visible through diagnostics. Do not describe a release as ready when Accessibility, Screen Recording, or future Input Monitoring requirements are denied, restricted, unknown, or not determined for advertised behavior.
- Assets and screenshots must be produced from CmdTab itself or created specifically for this repository.

## Pre-release checklist

Before cutting a release candidate:

1. Confirm `IP_CLEANROOM` is still present and matches the contribution policy.
2. Confirm every product change has a clean-room attestation in review.
3. Confirm new dependencies, if any, are MIT-compatible and documented.
4. Confirm G005 CLI/IPC behavior remains local-only and emits versioned JSON with stable `CLIErrorSchema` error codes.
5. Confirm `ReleaseDiagnostics` includes app version, build number, macOS version, settings, permission diagnostics, and blocking issues.
6. Confirm denied permissions are visible to users and automation instead of being silently downgraded.
7. Confirm all screenshots, icons, diagrams, and release images are original CmdTab materials.
8. Confirm release notes do not copy text, naming, layout descriptions, screenshots, or trade dress from another app.

## Signing inputs

Public distribution requires Apple Developer ID signing. Store the following only in a local keychain or GitHub Actions secrets; do not commit them:

- Developer ID Application certificate and private key, normally imported from a password-protected `.p12` file.
- Temporary CI keychain password.
- Team identifier.
- Bundle identifier for the distributable app bundle.
- Hardened runtime entitlements when the packaging step produces an app bundle.

The current release workflow does not import certificates by default. Add signing steps only after the repository has approved credential handling and app-bundle packaging.

## Notarization inputs

Notarization should use `xcrun notarytool` with App Store Connect API credentials. Store these values as secrets:

- App Store Connect issuer ID.
- App Store Connect key ID.
- App Store Connect private key.
- Apple team ID when required by the signing flow.

A release is not notarized until Apple accepts the submission. A release is not stapled until `xcrun stapler` succeeds against the notarized artifact. Do not claim either state in release notes, filenames, or checksums before the corresponding command succeeds.

## Unsigned artifact flow

The GitHub Actions release workflow performs a safe default flow:

1. Check out the repository.
2. Run the foundation policy check.
3. Build and test the Swift package on macOS.
4. Build the release configuration.
5. Copy the SwiftPM executable artifact into a staging directory.
6. Add release documentation and asset policy notes to the staging directory.
7. Compress the staging directory.
8. Upload the archive as a workflow artifact and as a GitHub Release download.

Unsigned artifacts are for maintainer inspection, smoke testing, and future packaging work. They are not a public signed installer.

## Future signing/notarization insertion point

When credentials and app-bundle packaging are approved, add steps after the release build and before archive upload:

1. Create a temporary keychain.
2. Import the Developer ID certificate.
3. Build or assemble the `.app` bundle.
4. Sign the bundle with hardened runtime options and entitlements.
5. Verify the signature with `codesign --verify`.
6. Create the distributable archive.
7. Submit with `xcrun notarytool`.
8. Wait for acceptance and staple the ticket.
9. Verify stapling.
10. Publish checksums and release notes that describe exactly what was signed and notarized.

## Asset and screenshot policy

Files under `Assets/` are placeholders until original CmdTab materials are added. Future assets must satisfy all of these rules:

- authored specifically for CmdTab or generated from CmdTab runtime output;
- licensed under terms compatible with MIT distribution;
- free of copied third-party UI, iconography, screenshots, documentation text, localization, command output, names, and trade dress;
- reviewed for similarity before publication;
- accompanied by source files or generation notes when practical.

Screenshots for release notes must be captured from the CmdTab app built from this repository. Do not use mockups or third-party screenshots as substitutes for release evidence.

## Release-blocking issues

Block the release when any of the following are true:

- `ReleaseDiagnostics.readinessBlockerCodes` contains unresolved metadata, settings, permission, or readiness issues for advertised behavior.
- CLI/IPC requires network access or exposes a listener.
- signing or notarization is claimed without command evidence.
- release assets are missing, externally derived, or visually confusingly similar to another app.
- a dependency has an incompatible or undocumented license.
- clean-room foundation checks fail.
