---
name: yes2sdk-verify
description: Shared verify procedure the /verify-* commands run.
allowed-tools:
  - Read
  - Glob
  - Bash(npm run build:*)
  - mcp__yes2sdk__validate_integration
  - mcp__yes2sdk__get_platform_requirements
  - mcp__yes2sdk__get_compliance_rule
---

# Verifying a Yes2SDK build against a platform

This is the single source of the verify procedure. Every `/verify-*` command runs
it — they differ only in which platform (or platforms) they pass in. Edit the
procedure here, not in the commands.

## Procedure

1. Determine the build folder — the user's **extracted** WebGL/HTML5 build. The
   invoking command passes the path as an argument when the user supplied one. If
   it is empty, ask once, then reuse the same build for every platform in this run.
   On a JavaScript/TypeScript project, build it first with the project's own build
   script (Vite, `base: './'`) and verify the output folder (`dist/` unless the
   config says otherwise) — never the source tree or a dev-server page, which carry
   the mock instead of what ships. The build should contain no SDK of its own; the
   dashboard injects it at upload, and `yes2sdk:validate_integration` checks this.
2. Supply that build to the tool the way the connected server can actually read
   it. The plugin registers the **hosted** server, and it has no disk access, so
   `buildPath` there comes back as a blocking `build-path` FAIL — read the build
   locally and pass it inline as `indexHtml`, `fileList` and `jsContents`.
   `jsContents` is what makes the Yes2SDK-bundling check possible; without it that
   check cannot run. Pass `buildPath` only when the user has the server running on
   their own machine.
3. An Inspector event log may be passed as `eventLogJson`, in addition to or
   instead of the build. The static checks need the build; the behavioral rules
   (gameplayStop before ads, reward only on `adViewed`, no ads in the first 30s)
   exist only in the event log and cannot be derived from files. With only one of
   the two, state plainly which checks did not run.
4. Call `yes2sdk:validate_integration` once per platform being verified.
5. When a finding is a FAIL and its hint does not make the fix clear, look the rule
   up with `yes2sdk:get_compliance_rule`, using the finding's rule id, before you
   report it.
6. Report blocking FAILs first, then WARNs, each with the fix hint carried on the
   finding. For a multi-platform run, lead with one summary table —
   `platform | blocking-FAIL count | WARN count` — then list the FAILs underneath,
   grouped by platform.
7. Some platforms are graded partly by hand. For Jest, `yes2sdk:validate_integration`
   runs Jest's own `J-` rules alongside the universal ones, but only from an event log
   passed as `eventLogJson`. Without one, report the `J-` rules as not run. The rest of
   Jest's launch checklist is manual: call `yes2sdk:get_platform_requirements` for that
   platform and list each `[manual]` item as not checked. A clean automated run there
   is never a pass.
8. Never soften or reinterpret a FAIL. The rule set is the platform's, not this
   plugin's; if a finding looks wrong, report it as returned and say so.

## What each platform usually rejects on

Use these only to explain a finding in the user's terms. They are a summary, not
the rule set — `yes2sdk:validate_integration` is authoritative.

| Platform | Usual causes of rejection |
| --- | --- |
| `poki` | `gameplayStop()` missing before an interstitial; ads in the first 30s; interstitials more often than 1/60s; ads during loading; rewards granted in `afterAd` instead of `adViewed`; external `<script src="http...">`; non-responsive canvas. |
| `crazygames` | Missing wrapper options on init; loading not reported (`setLoadingProgress` / `startGameAsync`); gameplay not bracketed with `gameplayStart()`/`gameplayStop()`; audio not muted during ads; interstitials under the 3-minute floor; an `'unfilled'`/`'adblock'` ad error treated as a dismissal. |
| `yandex` | `startGameAsync()` missing, so the loading screen never dismisses; pause/resume not handled, so audio keeps playing during ads; `gameplayStop()` missing before ads; locale not read from `session.getLocale()`. |
| `gamedistribution` | `gameId` not set before the SDK loads; mute/pause not wired to `beforeAd`/`afterAd`; rewards granted in `afterAd` instead of `adViewed`; external scripts beyond GD's own SDK. |
| `youtube` | Strictest, and the checks are cert-mandatory: `startGameAsync()` not gating `gameReady()` (called during loading); `pause` not stopping game loop, audio and network; audio state not honored (`session.isAudioEnabled()` + `audioEnabledChange`); external scripts (CSP sandbox); cloud saves over the 3 MiB cap. |
| `jest` | Mobile-first, paid by IAP and subscriptions only, with no in-game ads: progression gated on a rewarded ad; guest progress not saved before a login prompt; no D1 to D7 notification sequence with images for registered players; incomplete purchases not recovered at startup; a subscription the player already holds offered again; two login prompts (Automatic login reminders, `jest.autoLoginReminders`, left on next to the game's own `auth.showRegistrationPrompt`); nothing saved in `exitRequested`; root-absolute asset paths. |
