---
code: null
id: I_kwDOBSbXi88AAAABstiDzg
databaseId: 7295501262
number: 31
url: https://github.com/octopot/octopus/issues/31
title: "ios: preserve the import scope when replacing a Mac pairing"
issueType: Feature
labels: []
assignees: []
milestone: null
parent: null
issueFields: {}
state: OPEN
stateReason: null
duplicateOf: null
createdAt: 2026-12-26T18:18:53Z
updatedAt: 2026-12-26T18:18:53Z
lastEditedAt: null
closedAt: null
---

# ios: preserve the import scope when replacing a Mac pairing

## Motivation

A Mac can change address, certificate or installation. When the owner chooses a new receiver, Octopus should remember which metrics and absolute period the previous export covered so the owner can review them before sharing again.

## PoC

Connect to a test receiver and start an export with a known metric selection and start date. Advance the test clock by 60 days, replace the receiver at a different address or with a different certificate, and restart Octopus partway through the replacement.

## Acceptance criteria

- [ ] Show the previous metric selection and absolute start date for confirmation, including an all-available-history scope. Keep the choice available after relaunch during replacement.
- [ ] Use the new pairing and stream for future packets with a fresh queue and anchors. Keep records already received by the previous Mac.
- [ ] Ask the owner to select metrics and a period when no trustworthy previous scope is available.
