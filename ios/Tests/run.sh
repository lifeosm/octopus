#!/bin/sh
set -eu

ios_dir=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
build_dir=$(mktemp -d)
trap 'rm "$build_dir/history-checks" 2>/dev/null || :; rmdir "$build_dir"' EXIT
swiftc -swift-version 6 \
    "$ios_dir/Octopus/History.swift" "$ios_dir/Octopus/ExportPlan.swift" "$ios_dir/Octopus/Pairing.swift" \
    "$ios_dir/Octopus/Outbox.swift" "$ios_dir/Octopus/SyncPlanning.swift" \
    "$ios_dir/Tests/HistoryChecks.swift" -o "$build_dir/history-checks"
"$build_dir/history-checks"
