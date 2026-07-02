# Dependency policy

CmdTab is an MIT-licensed clean-room project. Dependencies must preserve that distribution posture.

## Allowed by default

- MIT
- BSD-2-Clause
- BSD-3-Clause
- ISC
- Apache-2.0, when NOTICE obligations are followed
- Public-domain or CC0 code, when provenance is clear

## Requires maintainer review

- MPL-2.0
- LGPL
- Dual-licensed packages where one option is permissive
- Dependencies with generated code, vendored code, binary artifacts, or unclear provenance

## Not allowed

- GPL, AGPL, SSPL, BUSL, Commons Clause, source-available commercial licenses, or any dependency whose obligations would conflict with MIT distribution.
- Assets, fonts, icons, screenshots, or UI kits without explicit compatible redistribution rights.
- Packages, vendored code, generated code, examples, assets, or design material copied or derived from another window switcher.

## Required record for each dependency

When dependencies are introduced, record:

- package name and version;
- upstream URL;
- license;
- notice obligations;
- reason for use;
- whether it is build-time, test-time, or runtime;
- transitive license review result.

No dependency may be added before this record exists.
