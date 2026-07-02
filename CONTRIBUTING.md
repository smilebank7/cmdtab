# Contributing to CmdTab

CmdTab accepts only original, MIT-compatible contributions.

## Clean-room rule

Read `IP_CLEANROOM` before opening a pull request. Contributions must not be copied, ported, translated, or derived from GPL, proprietary, or otherwise incompatible projects. This includes code, tests, screenshots, icons, text, localization, UI labels, CLI output, docs, names, and visual trade dress.

## Contribution attestation

By opening a pull request, you attest that:

1. You authored the contribution or can license it under MIT-compatible terms.
2. You did not copy or derive it from GPL, proprietary, or non-permissive materials.
3. You did not copy another app's assets, UI text, docs, screenshots, localization, CLI output, settings labels, names, or visual design.
4. New dependencies are MIT-compatible and documented.
5. You understand maintainers may reject changes that look contaminated even when they are technically functional.

## Development expectations

- Keep implementation surfaces small and testable.
- Prefer public macOS APIs and explicit permission states.
- Treat denied Accessibility or Screen Recording permissions as first-class states with clear diagnostics.
- Do not hide focus, capture, or permission failures behind silent fallbacks.
- Add tests for pure logic and state machines when implementation code is introduced.

## Pull request checklist

Before requesting review:

- [ ] I have read `IP_CLEANROOM`.
- [ ] I confirm the clean-room attestation above.
- [ ] I added or updated tests for changed behavior where applicable.
- [ ] I documented any new dependency and verified its license is MIT-compatible.
- [ ] I did not add product assets, screenshots, copy, localization, or visual designs derived from another app.
