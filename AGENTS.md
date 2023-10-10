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

<!-- hub:presentation v1 -->
### How the hubs present this project

The OctoLab hubs (Go modules, skills, the Homebrew tap, install scripts) build this project's card from what this repository publishes. Nothing is written by hand in the hubs, so keep these in order.

Once:

- **Repository description** — one line, `<emoji> <what it is>.` Every hub shows it.
- **Website** — the https address of the project's site, if it has one.
- **Topics** — declare the axes with topics of the form `<axis>--<value>`: one `kind--<kind>` (a template repository needs none: the Template flag says it), one `theme--<theme>`, at most one `family--<family>`, optionally one `series--<slug>` within that family, and `status--<status>` when the project is not active. An archived project is declared by the Archived flag. The prefixes `kind--`, `theme--`, `family--`, `series--`, `status--` are reserved. Values are open; the ones in use today are:
  - kinds: `cli`, `app`, `action`, `service`, `library`, `research`, `catalog`, `template`, `site`
  - themes: `agents`, `dev-workflow`, `knowledge`, `productivity`, `go-toolkit`, `platform`
  - families: `octolab`, `tact`, `sparkle`, `hugs`, `lifeos`
  - statuses: `experimental`, `legacy`
- **Project guides** — `.github/hugs.json` may hold `{"guides":{"human":"docs/","agent":"docs/agents/"}}`. Supply either path or both, relative to the HTTPS website. Remove or adapt this file when creating a project from a template. Activate guides or series only once every target showcase accepts them.
- **README** — open it with `# Name` and a paragraph about the project before the first subheading. The hubs take the title from that heading and the description from that paragraph. For them to get both: the heading is a `#` line, not `<h1>` and not an underlined title, and not a generic word (`Tool`, `Service`, `Module`, `Library`, `Template`, `Project`); the paragraph stands outside a quote, is not set wholly in bold or italics, and is at most 400 characters. A quote, badges and a bold line in the header are fine, but none of them becomes the description.
- **`docs/public/thumb.png`** — PNG, 2400×1260 or 1200×630, at most 2 MiB. Use the same file as the site's `og:image`.
- **`docs/public/icon.svg`** — a square mark, at most 64 KiB, no scripts and no external references.

For every release:

- If the project publishes a GitHub release, title it `<tag> — Slogan.` with a slogan of at most 48 characters, the same as the heading of the release note. The hubs show the slogan as "what is new". A project released by a tag alone needs nothing here.
- Before creating the tag, run `command: check` of every hub action this repository uses and fix what it refuses; read its warnings.
- The release publishes to every hub this repository uses in one run: `cd.yml` calls `.github/workflows/cd.hub.yml` after the release is built. The `check` steps run in CI on every pull request and push to `main`.

Between releases the hubs do not follow this repository: a change of the description, website or topics reaches them only when the project publishes again. To update the cards without a new release, run the `Hubs` workflow (`.github/workflows/cd.hub.yml`) by hand; an empty tag means the latest stable release.
<!-- /hub:presentation -->

<!-- hub:changelog v1 -->
### Changelog

Each stable release announces itself in the changelogs `octolab/changelog` and `octopot/kamil.samigullin.info` with `octomation/changelog-action`: the job `changelog` of `.github/workflows/cd.hub.yml`, which the release workflow calls after the release is published, writes one announcement of the tag in each and keeps the links of the other channels of the release in it, and the steps `Link OctoLab Changelog` (`.hub-links/changelog.json`) and `Link Kamil’s Changelog` (`.hub-links/personal-changelog.json`) of `.github/workflows/cd.hub.yml` give the other hubs the facts of each announcement. The showcase builds its feed and its pages from the announcements.

- The job `changelog` announces in every row of its list, `strategy.matrix.include`: add a row `- { owner: <owner>, repo: <name> }` to announce in one more changelog, delete its row to stop. Each row is a job of its own, `hub / Changelog (<owner>/<repo>)` in the run of the release: a rerun of the failed jobs runs only the changelogs that failed again, and `gh run rerun --job <job-id>` one of them, its `databaseId` in `gh run view <run-id> --json jobs`. The job waits for the job `links` and does not run when it fails, since an announcement is written once.
- Write the note of every release at `docs/content/changelog/vX.Y.Z.md`, or where the input `note` points: its first heading is `# vX.Y.Z — Slogan.`, the slogan at most 48 characters and the same as the title of the GitHub release. Front matter is optional: a `title` equal to the heading and a one-line `description` of at most 400 characters.
- The picture is `docs/public/thumb.png` of the common block: without it, or with one that fails, the announcement goes out without a picture.
- Set inputs only when needed, the same in the job `changelog` and the regions `hub:link:changelog`, `hub:link:personal-changelog`, and `hub:check:changelog`: `notes-url` (`https://octopus.octolab.org/changelog/{tag}/`), `project` (the name in the changelog when it is not the repository name), and `note`.
- Before every tag, write its note and run `gh api repos/lifeosm/octopus | npx --yes github:octomation/changelog-action#76d4071177d0a99efe8cc3e584a1cac0d59d0aa5 preview --tag vX.Y.Z --repository-file - --notes-url 'https://octopus.octolab.org/changelog/{tag}/' # v0.6.0`; fix what it refuses and read its warnings. `preview` and the job `hub-check` of CI run locally with zero network calls from explicit JSON inputs (`--repository-file` / `event-file`) and read no changelog repository.
- Release from an annotated tag `vX.Y.Z` signed with a key GitHub verifies: the announcement refuses a lightweight or unverified tag, and an immutable release made from one keeps it.
- An announcement is written once: a rerun of the same release leaves it as it is; it writes a commit only to claim the name in the changelog's `ownership.yml` when the name has no line there yet, or to rewrite its own line's `owner/repo` label after a rename or transfer. When the announcement fails after the release is out, rerun the failed jobs of the run: `gh run rerun <run-id> --failed`. A run of the `Hubs` workflow by hand from `main` for a published stable tag whose note is in the tagged commit announces it too, with the links of that run, its rows named `Changelog (<owner>/<repo>)`: a tag announced already keeps its announcement.
- When the announcement is refused because the changelog does not admit this repository, its message carries the command for an owner of the changelog's organization (`PUB_CHANGELOG`, one key per repository, whatever projects it announces). Once it has run, rerun the failed job. When it is refused because the name is held by another repository in the changelog's `ownership.yml`, set the input `project` to another name, or ask a maintainer of the changelog to move the line.
<!-- /hub:changelog -->
