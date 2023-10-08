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

## Releases

A release starts at the previous signed stable tag. For the first release, read the product changes from the initial commit. Summarize changes visible to users, including the compatible indexit receiver when one has been verified. For a source release, state the Xcode and iOS requirements and which installation and receiver options are available.

- Write `docs/content/changelog/vX.Y.Z.md` in English. Use the same `vX.Y.Z — Slogan.` heading in the note, the signed tag annotation, and the GitHub Release title. Keep the slogan at most 48 characters. When the note has a publication date, use UTC. The site lists stable notes newest first and provides HTML, Markdown, and JSON for each.
- Align `MARKETING_VERSION` in the Xcode project with the tag without `v`. Run the iOS checks, the Pages build and static checks, and the Hugs Changelog preview against both catalogs. Check the versioned release page and its art if supplied.
- The shared `docs/public/thumb.png` is the site and Hugs social image. Keep it version-neutral, 1200×630 or 2400×1260, and at most 2 MiB. A release can keep its own cover under `docs/public/art/releases/vX.Y.Z.png`. Keep the original cover of a published note.
- Record deferred device checks in [.github/self-control.md](.github/self-control.md). A source release ships the tagged source, with no iPhone binary to download. Claims about a ready-to-use export need verification against a published indexit release.
- Prepare the note and annotation before the signed annotated tag. The maintainer reviews one staged commit at a time, then signs and verifies the tag on `main` and pushes it. Verify the public release, its note on Pages, and both Hugs announcements after the approved release run.

## GitHub Pages

The Pages source, custom domain, and Enforce HTTPS setting are recorded in [.github/settings.json](.github/settings.json). The actual domain is set in GitHub Settings → Pages and must point to the repository owner's GitHub Pages hostname. On `main`, the workflow builds with `base_url` and `base_path` from `actions/configure-pages` and checks them against the repository settings. Local and PR previews get their URL from `node .github/scripts/pages.mjs site-env`. After deployment, check the public pages, assets, and the HTTP redirect.

<!-- hub:changelog v1 -->
## Changelog announcements

Octopus announces stable GitHub Releases through Hugs in `octolab/changelog` and `octopot/kamil.samigullin.info`. Each catalog admits the repository through its organization’s `PUB_CHANGELOG`. The Hubs workflow runs the two publications independently through its matrix. Check the release note and image in both catalogs before tagging. A failed publication can be retried on its own; an existing announcement stays with that release.
<!-- /hub:changelog -->
