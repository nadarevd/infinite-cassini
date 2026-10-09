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
   - the Figma file `DiN66sfNtkYQWpypjr1vu7` (designer and marketing only),
     and in it **only pages named `Meadow/*`**. The other pages belong to
     unrelated projects: never read, move or edit them.
3. **Clean up only what you created.** Remove your own containers, networks
   and volumes by name. Never run `docker volume prune`, `docker system prune`
   or any other prune: they delete other stacks' data too.
4. **No Docker on this laptop.** Docker runs only on the home server, with
   `DOCKER_HOST=unix:///Users/denisnadarevic/.docker/run/docker.sock` and
   `/opt/homebrew/bin/docker`.
5. **Production belongs to the owner.** Agents never run anything that could
   change production: no deploy, migration, restart, write query, delete,
   or `master` push. The owner runs those, from commands you prepare in the
   format under "Production commands" below.
   - Pushing sheepjet `master` **deploys automatically** through GitHub
     Actions, and applies every new file in `services/meadow/sql/` to the
     live database.
   - Test database changes on a throwaway stack on the home server, never on
     `meadow-db`. See `services/meadow/sql-tests/README.md`.
   - **Read-only diagnostics are allowed** over SSH without asking:
     `docker ps`, `docker logs <container> --tail N`, disk and memory checks,
     and `select` queries run in a read-only transaction
     (`begin read only; ... rollback;`). Nothing else.
6. **Never create real accounts** on the production server, and never sign in
   to the owner's personal or marketing accounts. In the Playwright browser
   the owner signs in; you only read.
7. **Never push** a branch unless the owner asks. **Never push `main`**, and
   never merge into it, without the owner's "ship" for that release: a push
   to `main` sends a build to every tester. See `RELEASES.md`.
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
  It is the owner's. When agents run in parallel, each agent creates its own
  (`xcrun simctl create meadow-<topic> "iPhone 17 Pro"`), uses it, and deletes
  it when done. Never reboot or reconfigure a simulator another agent uses.
  Build with `-destination "id=<sim>"`, then `xcrun simctl install`.
- **Demo world** (no account needed): write the settings, then launch.
  ```
  HEX=$(printf '{"hasOnboarded":true,"usesMeadowServer":false}' | xxd -p | tr -d '\n')
  xcrun simctl spawn <sim> defaults write com.dnadarevic.Meadow meadow.settings -data $HEX
  ```
  `SIMCTL_CHILD_MEADOW_AUTOPILOT=<scene>` opens a scene (explore, seed,
  expanded, plant, garden, feed, profile, search, collect, onboarding).
- **Demo onboarding** (no settings to write, no real account): walk the
  whole signup funnel against the demo world.
  ```
  SIMCTL_CHILD_MEADOW_AUTOPILOT=onboarding xcrun simctl launch <sim> com.dnadarevic.Meadow
  ```
  Debug builds only. It starts the funnel on every launch, whatever the
  saved settings say. "Create account" and "Start wandering" then go to
  `MockBackend`, never the server. Type any address and an 8-character
  password; the email check does not run. Use the preview catalog: the
  simulator has no Apple Music, so that catalog shows no shelves.
  The mock keeps the favourite song the way the server does (MW006).
  Afterwards the saved settings point at the demo world (`usesMeadowServer`
  false). A launch without the scene opens the demo map. Write the signed-out
  settings again to go back to the server. The demo profile is the mock's
  one identity, so it already has the demo world's posts.
- **Signed-out start**: write `{"hasOnboarded":false,"usesMeadowServer":true}`.
  An uninstall does not clear these settings.
  Once the app has saved its own settings, `simctl spawn … defaults write`
  no longer reaches it. Terminate the app, wait 3 seconds (a closing app
  saves over your write), then write into its container instead:
  `defaults write "$(xcrun simctl get_app_container <sim> com.dnadarevic.Meadow data)/Library/Preferences/com.dnadarevic.Meadow" meadow.settings -data $HEX`.
- Keep scripts, harness copies and screenshots in a folder named after your
  task (e.g. `/private/tmp/claude-502/meadow-<topic>/`), never in a shared
  scratchpad another agent may use.
- **UI tests**: an XCUITest harness drives the installed app. It lives in
  the session scratchpad (`uit/SignupUIChecks.xcodeproj`); copy it into the
  repo's `Meadow/Tests` when a permanent home is agreed.
- Screenshots: `xcrun simctl io <sim> screenshot <file>`.

## The server

- `sheepjet/services/meadow`: Postgres + PostGIS, PostgREST v12 (logs in as
  `authenticator`), Better Auth on Hono in `auth/src`, SQL migrations in
  `sql/`, applied by `migrate.sh`.
- `node --check` every changed JS file.

## Production commands

Every step that touches production is a command **the owner runs**. Hand it
over in exactly this shape, and never skip a part:

1. **Why**: one sentence on what it changes and who it affects.
2. **Backup first** (always, before any write):
   ```
   ssh denisnadarevic@sheepjet.net 'bash ~/sheepjet/scripts/backup-meadow.sh'
   ```
   It writes `~/backups/meadow/meadow-<time>.dump` and `media-<time>.tar.gz`
   on the server. Tell the owner to note the file name it prints.
3. **The command**, copy-paste ready, on one line, with full paths
   (`/opt/homebrew/bin/docker`: non-interactive SSH has no Homebrew PATH).
4. **Check**: a read-only command that proves it worked, and what the
   owner should see.
5. **Undo**: the command that reverses it. For a migration, its rollback
   section. For anything else, a restore of the dump from step 2. A step
   with no undo is not ready: say so and do not hand it over.

Never hand over a command that deletes data, volumes, containers, images,
databases or files unless the owner asked for that deletion, and say in
plain words what it deletes. Never use `prune`, `rm -rf`, `drop database`,
`truncate` or `delete` without a `where` in a production command. When in
doubt, prepare the read-only check first and ask.

There is no restore runbook in sheepjet yet. Until there is, a restore is:
restore the dump into a **new** database on the server, check it, and only
then swap. Write those exact commands for the owner; never restore over
`meadow` directly.
