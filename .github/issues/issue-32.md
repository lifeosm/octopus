---
code: null
id: I_kwDOBSbXi88AAAABstiG2Q
databaseId: 7295502041
number: 32
url: https://github.com/octopot/octopus/issues/32
title: "ios: honor metric deselection in pending exports"
issueType: Bug
labels: []
assignees: []
milestone: null
parent: null
issueFields: {}
state: OPEN
stateReason: null
duplicateOf: null
createdAt: 2026-12-26T18:18:56Z
updatedAt: 2026-12-26T18:18:56Z
lastEditedAt: null
closedAt: null
---

# ios: honor metric deselection in pending exports

## Problem

A packet awaiting delivery can include a metric the owner subsequently deselects. Retrying that packet can send records after the app has confirmed their exclusion.

## PoC

Pair with a synthetic receiver and prepare a pending packet while it is unavailable. Include two metrics, stop the export, deselect one and restore the connection. Repeat with a receiver that accepted the original packet before its acknowledgment was lost.

## Expected behavior

After confirming a narrower selection, Octopus sends only the metrics the owner has authorized for export. It resolves pending state consistently and shows when an action is required.

## Acceptance criteria

- [ ] Verify on manual resume, relaunch and foreground sync that a pending change cannot send a deselected metric after confirmation.
- [ ] Preserve the receiver's sequence and acknowledgment guarantees for packets that may already have been accepted. Keep received records on the Mac and let the remaining selected metrics resume without duplicates.
- [ ] Cover a packet that mixes selected and deselected metrics, both before the first send and after a lost acknowledgment.
