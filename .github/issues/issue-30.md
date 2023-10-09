---
code: null
id: I_kwDOBSbXi88AAAABstiATg
databaseId: 7295500366
number: 30
url: https://github.com/octopot/octopus/issues/30
title: "ios: resume large history exports with bounded memory"
issueType: Bug
labels: []
assignees: []
milestone: null
parent: null
issueFields: {}
state: OPEN
stateReason: null
duplicateOf: null
createdAt: 2026-12-26T18:18:49Z
updatedAt: 2026-12-26T18:18:49Z
lastEditedAt: null
closedAt: null
---

# ios: resume large history exports with bounded memory

## Problem

A large Apple Health export can grow with the full import in memory. The app needs to resume from completed work after an interruption, including during the initial export of sleep and overnight vitals.

## PoC

Export 500,000 synthetic changes through the same sync path the app uses, including overlapping sleep episodes and overnight vitals. Stop the app during a page and after the receiver accepts a packet but before the app records its acknowledgment. Open it again and compare the final records with an uninterrupted export.

## Expected behavior

The export advances in bounded steps and resumes from durable progress. Both runs converge to the same records without duplicate deliveries.

## Acceptance criteria

- [ ] Bound peak memory independently of the number of imported samples. Report measurements for body mass, sleep and overnight vitals, including a long chain of overlapping episodes.
- [ ] Resume from the last durable checkpoint. Retry a pending packet with identical bytes, sequence and batch ID. Record an acknowledgment without rewriting the history.
- [ ] Preserve the import scope, anchors and pending packets when upgrading a stored profile. Measure peak memory during a large legacy migration and verify recovery after interruption.
- [ ] Apply late sleep corrections and explicit deletions. Preserve previously received records when a HealthKit response is empty or limited by permission.
