# Environment and boundaries

Every Meadow agent reads this before it does anything.

## Boundaries (the owner's rules, not negotiable)

This is a **corporate laptop**.

1. **Never bypass, disable or work around a security tool, firewall or
   prevention measure.** If one blocks you, stop and report it.
2. Work only in:
   - `/Users/dnadarevic/personal/infinite-cassini` (the iOS app)
   - `/Users/dnadarevic/personal/sheepjet` (the server, in `services/meadow`)
   - the owner's home server over SSH: `ssh denisnadarevic@sheepjet.net`
   - the Figma file `DiN66sfNtkYQWpypjr1vu7` (designer and marketing only)
3. **Clean up only what you created.** Remove your own containers, networks
   and volumes by name. Never run `docker volume prune`, `docker system prune`
   or any other prune: they delete other stacks' data too.
4. **No Docker on this laptop.** Docker runs only on the home server, with
   `DOCKER_HOST=unix:///Users/denisnadarevic/.docker/run/docker.sock` and
   `/opt/homebrew/bin/docker`.
5. **Production belongs to the owner.** Do not deploy, migrate, restart or
   change production unless the owner asks for that specific action.
   - Pushing sheepjet `master` **deploys automatically** through GitHub
     Actions. Never push `master` without the owner's approval. Take a backup
     first (`~/sheepjet/scripts/backup-meadow.sh` on the server).
   - Test database changes on a throwaway stack on the home server, never on
     `meadow-db`. See `services/meadow/sql-tests/README.md`.
6. **Never create real accounts** on the production server, and never sign in
   to the owner's personal or marketing accounts.
7. **Never push** a branch unless the owner asks.
8. **Check the branch before you commit.** The owner runs other sessions in
   these repos. Run `git branch --show-current` first, and do your own work
   in a separate worktree (`git worktree add`), never by switching branches
   in the main checkout.

## Git

- Work on a branch, never directly on `main` / `master`.
- Commit messages end with:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
- One logical change per commit.

## The app

- SwiftUI, iOS 26, in `Meadow/Meadow/`.
- Build (no simulator needed):
  ```
  cd Meadow && xcodebuild -scheme Meadow \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath <scratch>/dd build -quiet
  ```
- The simulator is iPhone 17 Pro `203A39E8-D71D-4743-BA2A-5404BE3A23F5`.
  Build with `-destination "id=<sim>"`, then `xcrun simctl install`.
- **Demo world** (no account needed): write the settings, then launch.
  ```
  HEX=$(printf '{"hasOnboarded":true,"usesMeadowServer":false}' | xxd -p | tr -d '\n')
  xcrun simctl spawn <sim> defaults write com.dnadarevic.Meadow meadow.settings -data $HEX
  ```
  `SIMCTL_CHILD_MEADOW_AUTOPILOT=<scene>` opens a scene (explore, seed,
  expanded, plant, garden, feed, profile, search, collect).
- **Signed-out start**: write `{"hasOnboarded":false,"usesMeadowServer":true}`.
  An uninstall does not clear these settings.
- **UI tests**: an XCUITest harness drives the installed app. It lives in
  the session scratchpad (`uit/SignupUIChecks.xcodeproj`); copy it into the
  repo's `Meadow/Tests` when a permanent home is agreed.
- Screenshots: `xcrun simctl io <sim> screenshot <file>`.

## The server

- `sheepjet/services/meadow`: Postgres + PostGIS, PostgREST v12 (logs in as
  `authenticator`), Better Auth on Hono in `auth/src`, SQL migrations in
  `sql/`, applied by `migrate.sh`.
- `node --check` every changed JS file.
