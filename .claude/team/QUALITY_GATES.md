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
| Cyclomatic complexity | `swiftlint` (installed) with `cyclomatic_complexity: 21` | Available, no config file in the repo yet |
| Lines per file | `swiftlint` `file_length: 499` | Available, no config yet |
| Cognitive complexity | none for Swift | Review by hand |
| Halstead difficulty | none for Swift | Review by hand |
| Coverage | `xcodebuild test -enableCodeCoverage YES` | **Blocked**: the scheme has no test target. `Meadow/Tests/*Checks.swift` are not wired in |
| Mutation | `muter` | **Not installed.** Ask the owner before installing anything |
| CRAP | coverage + complexity | Blocked on coverage |
| Dead code | `periphery` | Not installed. Ask the owner |

### First tooling task, when the owner approves it

1. Add `.swiftlint.yml` with the limits above.
2. Add a unit-test target to the Meadow scheme and move the existing
   `*Checks.swift` into it.
3. Ask the owner about installing `muter` and `periphery` with Homebrew.

Until then: new code must be **written to be testable** (logic in plain types,
not in views). Each new rule or calculation gets a check in `Meadow/Tests`.
