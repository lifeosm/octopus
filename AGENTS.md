# Octopus agent guide

## Worktree and handoff

Use a dedicated Git worktree for feature work. Keep one self-contained change ready for review at a time. Follow the maintainer's local commit handoff when available. The maintainer owns staging review, commit, tag and push.

## iOS test order

1. Run `ios/Tests/run.sh` for synthetic HealthKit window, outbox and wire checks.
2. Run the `OctopusSmoke` scheme on iOS Simulator. Exercise the setup path, changes on an established connection and during an export, and recovery states with fictional fixtures. Capture light, dark and maximum Dynamic Type screens with the same fixture.
3. Run the isolated Smoke scheme on a USB iPhone when the change depends on layout, signing or device behavior. Validate that its app and runner identifiers are the expected test identifiers before installation. Run `ios/Tests/check-variant.sh TEST.app REFERENCE.app` against the installed variant's build artifact before co-installing. Inspect the `.xcresult` and remove the test bundles after the run.
4. For transport changes, exercise Swift against the current indexit receiver in temporary storage. Include initial import, incremental changes, exact replay, expiry and interrupted transfer. Use fictional records and a temporary pairing.
5. Schedule a short physical-device checkpoint for capabilities that need human consent or real HealthKit data. Record only the outcome, metric types and the minimum aggregate evidence. Let the owner grant exactly the requested access and report the system prompts.

Before physical tests, check USB connectivity, available signing identities, matching provisioning, Developer Mode and XCTest UI Automation. Use the device selection and paths in the ignored `.agents/device-testing/` directory if present. Store signing material in the platform's signing setup, and store pairing credentials and test databases in private temporary storage. Keep public examples synthetic. See [iOS build and test commands](ios/README.md).

## Feedback

Attach the exact screen, build, device class, Dynamic Type setting and expected outcome to each verified UI finding. Reproduce fixes with the same fixture. During a live checkpoint, coordinate through one owner-facing agent and give the owner one action at a time.

## Illustrations

Use the [mascot concept sheet and pose crops](design/mascot/README.md) as the strict reference for Octopus illustrations. Attach the sheet and the closest crop to the generation request and check the resulting character against them.
