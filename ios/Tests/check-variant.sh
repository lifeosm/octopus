#!/bin/bash
set -euo pipefail

if [[ $# != 2 ]]; then
  echo "usage: $0 TEST.app REFERENCE.app" >&2
  exit 2
fi

bundle_value() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1/Info.plist"
}

executable_uuids() {
  local executable
  executable=$(bundle_value "$1" CFBundleExecutable) || return
  xcrun dwarfdump --uuid "$1/$executable" | awk '/^UUID:/ { print $2 }' | sort -u
}

test_id=$(bundle_value "$1" CFBundleIdentifier)
reference_id=$(bundle_value "$2" CFBundleIdentifier)
if [[ -z "$test_id" || -z "$reference_id" || "$test_id" == "$reference_id" ]]; then
  echo "Side-by-side builds require distinct bundle identifiers." >&2
  exit 1
fi

test_uuids=$(executable_uuids "$1")
reference_uuids=$(executable_uuids "$2")
if [[ -z "$test_uuids" || -z "$reference_uuids" ]]; then
  echo "Both app executables must have a build UUID." >&2
  exit 1
fi
if [[ -n "$(comm -12 <(printf '%s\n' "$test_uuids") <(printf '%s\n' "$reference_uuids"))" ]]; then
  echo "The app executables share a build UUID. Rebuild the test variant before installing it." >&2
  exit 1
fi

printf 'Distinct bundle identifiers and executable UUIDs: %s, %s\n' "$test_id" "$reference_id"
