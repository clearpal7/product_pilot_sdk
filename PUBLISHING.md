# Publishing product_pilot_sdk to pub.dev

This document walks through publishing a new version of the SDK. It is meant
for the maintainer who actually runs `flutter pub publish`.

## Pre-flight checklist

- [ ] `flutter analyze` → `No issues found!`
- [ ] `flutter test` → all tests pass
- [ ] `pubspec.yaml` `version` is bumped per [SemVer](https://semver.org/)
- [ ] `CHANGELOG.md` has a section for the new version with what changed
- [ ] `README.md` examples still compile against the new public API
- [ ] No dev-only files leak (the `.pubignore` / package layout is respected)
- [ ] Working tree is clean (`git status` shows nothing)
- [ ] `flutter pub publish --dry-run` succeeds with **0 errors**

## First-time setup

1. Create a [pub.dev](https://pub.dev) verified publisher account.
2. From the SDK directory, log in:
   ```bash
   cd sdk/flutter/product_pilot_sdk
   flutter pub login   # opens browser, authenticates with Google
   ```
3. Reserve the package name by running a dry-run first:
   ```bash
   flutter pub publish --dry-run
   ```

## Publish a release

1. Bump the version in `pubspec.yaml` (e.g. `0.1.0` → `0.1.1` for a patch).
2. Add a `## [0.1.1] - YYYY-MM-DD` section to `CHANGELOG.md` listing changes.
3. Commit with `chore(sdk): bump to v0.1.1`.
4. Remove the safeguard:
   ```yaml
   # pubspec.yaml — DELETE these two lines before publishing:
   publish_to: none
   ```
5. Run the final dry-run:
   ```bash
   flutter pub publish --dry-run
   ```
6. Publish:
   ```bash
   flutter pub publish
   ```
7. Restore the `publish_to: none` line so subsequent accidental `flutter pub
   publish` invocations cannot push without removing the guard again.
8. Tag the release in git:
   ```bash
   git tag sdk-v0.1.1
   git push origin sdk-v0.1.1
   ```

## What gets included in the published archive

pub.dev publishes everything in the package directory EXCEPT what's in
`.pubignore` / `.gitignore`. Currently this archives `test/` too — that's
intentional for transparency. If the bundle size becomes a concern, add a
`.pubignore` excluding `test/`.

Current dry-run size: ~30 KB compressed.

## Versioning policy

- `0.1.x` — initial public iterations, breaking changes allowed but documented
- `0.2.x` — feature additions, no breaking changes from `0.1.x` finals
- `1.0.0` — first stable contract; from here SemVer is strict

## Linked packages

When a release ships, also update:
- The web dashboard's setup page snippet (`web/app/projects/[projectId]/setup/page.tsx`)
  if the constructor signature changed.
- The ai-worker's recommendation templates (`ai-worker/app/recommend/templates.py`,
  `recommend/service.py`, `report/service.py`) if user-facing example strings
  reference the SDK API.
- The CLI's patch templates (`sdk/cli/productpilot_cli/lib/src/planner/`) if the
  init signature or imports changed.

## Rollback

pub.dev does not allow deletion. You can only `dart pub deprecate` a
published version, then publish a new one. Treat every publish as permanent.
