# Agent instructions: stepbop-app

This repository is the shipping Stepbop iPhone app: a native SwiftUI app, bundle `ai.zoraneon.humtime`.
The project brief is [`docs/BRIEF.md`](docs/BRIEF.md). The decisions log is [`docs/DECISIONS.md`](docs/DECISIONS.md).

There is no `CLAUDE.md` or `.cursor/rules` in this repo. This file is the agent instructions. Do not copy these rules into a second file.

## How work is done

Dave approved these rules on Dec 9, 2026. Follow them on every task. They mirror the guardrails in PR #71 on `sing-along-routines`.

1. Start a work branch from `main` (or from a `release/*` branch if one exists) and open a pull request back into it. Do not push commits straight onto `main` or a release branch.
2. Dave merges every pull request. Agents do not merge, do not force-push a shared branch, and do not push to `main`.
3. One writer per path:
   - **T3** builds the app code in this whole repo: `Stepbop/`, `StepbopCore/`, `StepbopTests/`, `StepbopUITests/`, `project.yml` and `scripts/`.
   - **Stepbop iOS Build Bot** does release prep (archive, TestFlight and App Store checklists, store screenshots). It does not change app behavior.
   - **Stepbop Orchestrator Bot** writes `docs/BRIEF.md` and `docs/DECISIONS.md`.

   The shipping app lives here, not in `apps/ios` in `sing-along-routines`. Keep a pull request inside one writer's paths. If it has to cross, say so in the pull request body.
4. Every task, ask and pull request states acceptance criteria Dave can check by looking (screens and behaviors), plus what was tested.
5. Keep pull requests small and single-purpose. Start branch names with `t3/`, `cursor/`, `docs/`, `fix/`, `feat/` or `chore/`.
6. Delete the head branch after it merges.
7. Never touch signing, `DEVELOPMENT_TEAM`, certificates, provisioning profiles, or the Apple ID. Dave alone signs, uploads to TestFlight, and submits to the App Store. Builds and tests run unsigned (`CODE_SIGNING_ALLOWED=NO`).

## Checks on your machine

The Xcode project is generated. `*.xcodeproj` is gitignored, so never commit it. Generate it from `project.yml` with XcodeGen.
Built and tested with Xcode 27.2 (see `docs/NOTES.md`).

```sh
brew install xcodegen          # once
xcodegen generate
scripts/test.sh                # all tests on the Stepbop-390x844 simulator, no signing
# or pick any available iPhone simulator:
xcodebuild -project Stepbop.xcodeproj -scheme Stepbop \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO test
```

`Stepbop/Config/Secrets.plist` is gitignored and not needed to build or test. Without it the build is signed out. Never commit keys, and never print secret values.

## Definition of done

- The pull request's CI job `ci` is green: XcodeGen generates the project, and the app builds and all tests pass on a simulator with no signing.
- The acceptance criteria in the pull request are met, and Dave can check them by looking.
- A UI change includes screenshots.
- The pull request names its writer/lane, the paths it touches, how it was tested, and how to roll it back.
- Stop when the pull request is open and green. Dave merges it.

Require the `ci` status check on `main` only after this workflow has merged and stayed green. Until then, leave the check optional.

List drift with `./scripts/guardrail-check.sh`. It is read-only: it prints whether `main` is protected, whether head branches are deleted on merge, merge commits on `main` that are not GitHub pull-request merges, merged branches still on the remote, and branches with no pull request. It does not delete branches or change GitHub settings.
