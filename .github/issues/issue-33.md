---
code: null
id: I_kwDOBSbXi88AAAABstkjDA
databaseId: 7295542028
number: 33
url: https://github.com/octopot/octopus/issues/33
title: "ci: speed up the isolated iOS UI smoke suite"
issueType: Task
labels: []
assignees: []
milestone: null
parent: null
issueFields: {}
state: OPEN
stateReason: null
duplicateOf: null
createdAt: 2026-12-26T18:21:37Z
updatedAt: 2026-12-26T18:21:37Z
lastEditedAt: null
closedAt: null
---

# ci: speed up the isolated iOS UI smoke suite

## Motivation

An automatic iOS UI smoke run took over 13 minutes before cancellation and delayed feedback on a source release. The same 16 scenarios passed locally in 3 minutes and 39 seconds. Use the [cancelled CI run](https://github.com/octopot/octopus/actions/runs/51987013129/job/160736293137) as the hosted baseline.

## Scope

Measure the time for build, simulator boot and UI execution separately on the hosted runner. Restore a fast automatic check for the main setup and export path, with the complete synthetic suite still available.

## Acceptance criteria

- [ ] Publish per-phase timings from at least three fresh hosted runs and identify the largest sources of delay.
- [ ] Restore an automatic UI smoke gate with a target of five minutes or less on fresh runs. Exercise the setup, metric selection and export result with synthetic data. Keep the remaining scenarios runnable as a full suite.
- [ ] Put a finite time limit on the UI step and retain useful logs or test results on failure.
