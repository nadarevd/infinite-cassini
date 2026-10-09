# Releases

How Meadow gets from a request to a tester's phone. The orchestrator runs this
process; every agent obeys its rules.

## The rules that never bend

1. **Nobody but the owner ships.** Pushing `main` starts Xcode Cloud, which
   sends a build to every external tester. No agent pushes `main`, or merges
   into it, without the owner saying "ship it" for that exact release.
2. **At most two external builds a week.** Testers get a steady set of fixes,
   not a stream of updates. Internal builds (the owner's phone) have no limit.
3. **One release, one build branch.** Every change for a release goes into
   that branch. Nothing goes straight to `main`.
4. **The app ships before the server.** A server change that older builds
   cannot handle waits until testers have the new build.

## Names

| Thing | Pattern | Example |
|---|---|---|
| Build branch | `build/<version>` | `build/0.2.0` |
| Fix-only release | `build/<major>.<minor>.<patch+1>` | `build/0.2.1` |
| Task branch (one agent's work) | `<build-branch>-<topic>` (git cannot nest under the build branch) | `build/0.2.0-player-perf` |
| Server branch for the same release | same name, in sheepjet | `build/0.2.0` |
| Tag on `main` after shipping | `v<version>` | `v0.2.0` |
| Release log | `docs/releases/<version>.md` | `docs/releases/0.2.0.md` |

Versions: the minor number goes up for a release with features (0.1.0 →
0.2.0); the patch number for fixes only (0.2.0 → 0.2.1). The version lives in
`MARKETING_VERSION` in the Xcode project and is set in the first commit of the
build branch. **Build numbers belong to Xcode Cloud**; never edit
`CURRENT_PROJECT_VERSION` by hand.

## Xcode Cloud

Two workflows. The owner configures them in App Store Connect → Xcode Cloud →
Meadow → Workflows; agents never change them.

| Workflow | Starts on | Action (distribution preparation) | Post-actions |
|---|---|---|---|
| Internal | push to `build/*`, files in `Meadow/` | Archive – iOS (**TestFlight (Internal Testing Only)**) | TestFlight Internal → group **Team** |
| Release | push to `main`, files in `Meadow/` | Archive – iOS (**App Store Connect**) | TestFlight Internal → **Team**, External → **Public beta** |

- Only "App Store Connect" preparation can reach external testers. It does
  not submit to App Review by itself; that needs a separate post-action,
  which Meadow does not use.
- Xcode Cloud owns the build number (one counter for all workflows) and
  writes it into each archive. If it ever needs changing: Xcode → Report
  navigator → Cloud → right-click Meadow → Manage Workflows → product
  settings → Build Number. (The same page on the App Store Connect website
  has opened blank for the owner.)

- External builds may wait for Beta App Review, usually under a day.
- Every push to a `build/*` branch costs Xcode Cloud compute time (the free
  plan has 25 hours a month). Commit locally as often as you like; **push a
  build branch only when the owner wants to try it on the phone.**
- Xcode Cloud attaches `Meadow/TestFlight/WhatToTest.en-US.txt` to each build.
  That file is the tester notes (see Ship, step 3).

## The release, step by step

### 1. Open

```
cd /Users/dnadarevic/personal/infinite-cassini
git worktree add ../ic-build-0.2.0 -b build/0.2.0 main
```

First commit: set `MARKETING_VERSION`, and create `docs/releases/0.2.0.md`
from the template below. If the release touches the server, open
`build/0.2.0` in sheepjet the same way.

### 2. Triage

Collect the work for the release:

- **TestFlight feedback.** Open App Store Connect in the Playwright browser
  (`https://appstoreconnect.apple.com/apps/6819078888/testflight/screenshots`
  and `.../testflight/crashes`). The owner signs in; agents never type the
  owner's credentials. Read only. Never click anything that changes builds,
  testers or settings.
- The owner's requests.
- Anything left open from the last release log.

Write each item into the release log as one line: what, who reported it, and
its group (see below).

### 3. Work

The orchestrator groups the items so that **no two agents touch the same
area**, then runs the groups in parallel. Typical groups: player, feed and
search, onboarding and auth, explore map, notifications, server. Each group:

1. Design first if anything visible changes (`meadow-designer`, Figma, owner
   approval). See `DESIGN_STANDARDS.md`.
2. `meadow-engineer` builds it on a task branch in its own worktree, off the
   build branch.
3. `meadow-simplifier`, then `meadow-tester`.
4. `meadow-performance` when the change touches animation, scrolling, the
   player, lists or anything that redraws often.
5. The orchestrator merges the task branch into the build branch with
   `--no-ff`, builds, and runs every test. A red build stops all merging.

### 4. Try it on the phone

When the owner asks, push the build branch (`git push -u origin
build/0.2.0`). The Internal workflow sends it to the owner's TestFlight. Each
later push sends a new internal build.

### 5. Ship

Only when the owner says "ship 0.2.0". Checklist, in order:

1. Every item in the release log is **done** or moved to the next release.
2. Clean build, every test green, no new warnings.
3. Tester notes: the orchestrator drafts `WhatToTest.en-US.txt` (plain words,
   what changed, what to try; no em dashes, few colons). **The owner approves
   the text before it is committed.**
4. Figma reflects every visible change and interaction in the release.
5. Merge locally, tag, and give the owner the push command:
   ```
   git switch main && git merge --no-ff build/0.2.0 && git tag v0.2.0
   git push origin main v0.2.0    # the owner runs this line
   ```
6. Server: if the release has a server branch, give the owner the safe
   production steps from `ENVIRONMENT.md` ("Production commands"). Say
   whether they must wait for testers to update first.
7. Remove the build branch's worktrees. Keep the branch.

### Fixes between releases

A blocking bug in a shipped build gets a fix-only release: `build/0.2.1` from
the tag `v0.2.0`, the smallest fix, the same Ship checklist. It still counts
toward the two-a-week limit.

## Release log template

```markdown
# 0.2.0

Status: open | testing | shipped (date)
Server branch: none | build/0.2.0 (migrations: 027_...)

| # | Item | From | Group | Status |
|---|---|---|---|---|
| 1 | Keyboard stays up after song search | TestFlight, Alvin | onboarding | done |

## Tester notes (approved by owner on <date>)

## Production steps for the owner
```
