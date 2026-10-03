# Quality gates

The engineer must meet these before handing work back. The simplifier works to
bring existing code under them. The owner set the numbers.

| Gate | Limit | Applies to |
|---|---|---|
| Cyclomatic complexity | < 22 per function | Swift, JS, SQL functions |
| Cognitive complexity | < 22 per function | Swift, JS |
| Halstead difficulty | < 80 per function | Swift, JS |
| Lines per file | < 500 | Every source file |
| Test coverage | 100% of new and changed lines | Swift, JS |
| CRAP | < 25 per function | Swift, JS |
| Surviving mutants | 0 in changed code | Swift, JS |
| Dead code | 0 | Everything |
| Redundant code | 0 | Everything |
| `any` / `unknown` / untyped escapes | 0 | See below |

## What "any / unknown" means here

- **Swift:** no `Any`, `AnyObject` used as a value type, `[String: Any]`
  outside the JSON boundary, `as!`, `try!`, or force unwraps of runtime data.
  Use `Codable` types at the edges. The existing `JSONSerialization` calls in
  `PostgRESTBackend.swift` are known debt: do not add more, and replace them
  when you touch them.
- **JavaScript:** no untyped JSON reaching logic. Validate request bodies at
  the edge and pass plain, checked values inward.

## How each gate is measured today

Be honest about this in every report. **A gate you could not measure is not a
gate you met.** Say "not measured" and why.

| Gate | Tool | Status |
|---|---|---|
| Cyclomatic complexity | `swiftlint`, `Meadow/.swiftlint.yml` (`cyclomatic_complexity` 21 warning / 22 error) | **Measured.** 0 violations at baseline (2026-10-03) |
| Lines per file | `swiftlint` `file_length` 499 / 500 | **Measured.** 8 files over 500 at baseline (known debt) |
| Force unwrap / cast / try | `swiftlint` `force_unwrapping`, `force_cast`, `force_try` as errors | **Measured.** 27 force unwraps, 1 force cast, 0 force try at baseline |
| Cognitive complexity | none for Swift | Review by hand |
| Halstead difficulty | none for Swift | Review by hand |
| Coverage | `MeadowTests` unit-test target in the `Meadow` scheme, coverage on for `Meadow.app` | **Measured.** 35 tests pass; Meadow.app 7.28% of lines (2662/36545) at baseline. Check new and changed lines in the per-file report |
| Mutation | `muter` | **Not installed.** Ask the owner before installing anything |
| CRAP | coverage + complexity | Possible now, no tool computes it yet. Not measured |
| Dead code | `periphery` | Not installed. Ask the owner |

### Commands

Lint (from `Meadow/`; the config is picked up automatically):

```sh
swiftlint lint --quiet                    # whole app
swiftlint lint --quiet path/to/File.swift # changed files
```

Tests and coverage (from `Meadow/`):

```sh
xcodebuild test -scheme Meadow \
  -destination 'id=203A39E8-D71D-4743-BA2A-5404BE3A23F5' \
  -enableCodeCoverage YES -derivedDataPath <scratch>/dd-tests \
  -resultBundlePath <scratch>/tests.xcresult
xcrun xccov view --report --only-targets <scratch>/tests.xcresult  # target total
xcrun xccov view --report --files-for-target Meadow.app <scratch>/tests.xcresult  # per file
```

New tests go in `Meadow/MeadowTests/` (a synchronized folder, so new files
need no project edit). Use `@testable import Meadow`.

### Still to do

1. Bring the baseline lint errors to zero (file length, force unwraps,
   identifier names in Codable row types and short math names).
2. Ask the owner about installing `muter` and `periphery` with Homebrew.

Always: new code must be **written to be testable** (logic in plain types,
not in views). Each new rule or calculation gets a test in `Meadow/MeadowTests`.
