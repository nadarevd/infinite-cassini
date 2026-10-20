#!/usr/bin/env bash
# Audits a Release build of Meadow for hidden, dormant or undocumented
# features (App Review Guideline 2.5.19).
#
# Apple rejects binaries that carry test switches even when nothing can reach
# them ("screenshots-mode", "UnlockedMockPurchases"...). Dev-only code must be
# compiled out with `#if DEBUG`, and this script checks that it was: it runs
# `strings` and `nm` over the app, its extensions and frameworks, and fails on
# anything in release-audit/forbidden.txt that release-audit/allowlist.txt
# does not excuse.
#
# Usage:
#   scripts/audit-release-binary.sh                  build Release for the iOS
#                                                    Simulator, then audit it
#   scripts/audit-release-binary.sh --archive X.xcarchive
#   scripts/audit-release-binary.sh --app Meadow.app
#   add --store for the build that goes to App Review: it also fails while
#   BetaMode.paidLaunch is false (see "Selling" in docs/SHIPPING.md).
#
# Environment: DERIVED_DATA (default /tmp/dd-release-audit) for the build.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
MEADOW="$(cd "$HERE/.." && pwd)"
FORBIDDEN="$HERE/release-audit/forbidden.txt"
ALLOWLIST="$HERE/release-audit/allowlist.txt"
DERIVED="${DERIVED_DATA:-/tmp/dd-release-audit}"

app=""
store=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --archive) app="$2/Products/Applications/Meadow.app"; shift 2 ;;
    --app) app="$2"; shift 2 ;;
    --store) store=1; shift ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$app" ]]; then
  echo "Building Release (generic iOS Simulator) into $DERIVED ..."
  xcodebuild -project "$MEADOW/Meadow.xcodeproj" -scheme Meadow -configuration Release \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$DERIVED" \
    build -quiet
  app="$DERIVED/Build/Products/Release-iphonesimulator/Meadow.app"
fi
[[ -d "$app" ]] || { echo "No app at $app" >&2; exit 2; }

# The executables: the app, every extension, every embedded framework.
binaries=()
executable() { /usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$1/Info.plist" 2>/dev/null; }
binaries+=("$app/$(executable "$app")")
for bundle in "$app"/PlugIns/*.appex "$app"/Extensions/*.appex "$app"/Frameworks/*.framework; do
  [[ -d "$bundle" ]] || continue
  name="$(executable "$bundle")" || continue
  [[ -f "$bundle/$name" ]] && binaries+=("$bundle/$name")
done

patterns="$(grep -vE '^[[:space:]]*(#|$)' "$FORBIDDEN")"
allowed="$(grep -vE '^[[:space:]]*(#|$)' "$ALLOWLIST" || true)"

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
failures=0

audit() { # label, file with one candidate string per line
  local label="$1" text="$2" hits
  hits="$(grep -iE -f <(printf '%s\n' "$patterns") "$text" | sort -u || true)"
  if [[ -n "$hits" && -n "$allowed" ]]; then
    hits="$(printf '%s\n' "$hits" | grep -vE -f <(printf '%s\n' "$allowed") || true)"
  fi
  if [[ -n "$hits" ]]; then
    echo "FAIL $label"
    printf '%s\n' "$hits" | sed 's/^/    /'
    failures=$((failures + 1))
  else
    echo "ok   $label"
  fi
}

for binary in "${binaries[@]}"; do
  out="$scratch/$(basename "$binary").txt"
  strings -a "$binary" > "$out"
  # Symbols, when the binary still has them (a simulator build does; an
  # archive is stripped, and its dSYM is not shipped).
  # Demangled, so a hit names the Swift type rather than its mangling.
  nm -U -j "$binary" 2>/dev/null | xcrun swift-demangle --simplified --compact >> "$out" || true
  audit "${binary#"$app"/}" "$out"
  # Coverage instrumentation (__llvm_prf_* sections and symbols) must never
  # ship: the Release configs set CLANG_ENABLE_CODE_COVERAGE = NO, and the
  # build above uses them as they are, with no override to hide a regression.
  # Sections (__llvm_prf_cnts, _data, _names) and the counters' symbols
  # (___profc_, ___profd_). Into a file first: `grep -q` closing the pipe
  # early would fail the pipeline under pipefail and hide a hit.
  { otool -l "$binary"; nm -a "$binary" 2>/dev/null || true; } > "$scratch/prf.txt"
  if grep -qE '__llvm_prf|___prof[cd]_' "$scratch/prf.txt"; then
    echo "FAIL ${binary#"$app"/} contains code coverage (__llvm_prf)"
    failures=$((failures + 1))
  else
    echo "ok   ${binary#"$app"/} has no code coverage"
  fi
done

# Info.plists and the privacy manifest: launch keys, URL schemes, ATS holes.
find "$app" -name 'Info.plist' -o -name '*.xcprivacy' | while read -r plist; do
  plutil -convert xml1 -o - "$plist" 2>/dev/null
done > "$scratch/plists.txt"
audit "Info.plist files" "$scratch/plists.txt"
if grep -q 'NSAllowsArbitraryLoads' "$scratch/plists.txt"; then
  echo "FAIL NSAllowsArbitraryLoads is set"; failures=$((failures + 1))
fi

if [[ $store -eq 1 ]]; then
  # A store build with paidLaunch false would carry the whole paywall and
  # purchase path, unreachable: exactly the dormant feature 2.5.19 forbids.
  if grep -qE 'static let paidLaunch = false' "$MEADOW/Meadow/App/BetaMode.swift"; then
    echo "FAIL BetaMode.paidLaunch is false: an App Store build sells what it contains (docs/SHIPPING.md)"
    failures=$((failures + 1))
  else
    echo "ok   BetaMode.paidLaunch is true"
  fi
fi

if [[ $failures -gt 0 ]]; then
  echo "Release audit failed ($failures). Compile the code out with #if DEBUG, or, if the string is not a feature, add it to $ALLOWLIST with a reason."
  exit 1
fi
echo "Release audit passed: ${#binaries[@]} binaries."
