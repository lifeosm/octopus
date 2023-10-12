# Octopus documentation

The landing page and guides run on Next.js and Nextra. The static site follows the Typical Go build and Pages workflow. Guides in `content/docs/` feed the browser pages and their Markdown and JSON twins. The index at `llms.txt` links to the Markdown guides, and `scripts/check.mjs` checks the export and local links.

## Preview and build

Use Node.js 24, the CI version. Run these commands from the repository root.

```sh
npm --prefix docs ci
npm --prefix docs run dev
```

Build the custom-domain export into `docs/dist/` and verify it.

```sh
TARGET=static SITE_URL=https://octopus.octolab.org/ npm --prefix docs run build
SITE_URL=https://octopus.octolab.org/ npm --prefix docs run check
```

For a Pages preview under a repository path, pass `BASE_PATH=/octopus` and `SITE_URL=https://lifeosm.github.io/octopus/` to both commands.

## Publish

The [Pages workflow](../.github/workflows/cd.docs.yml) builds pull requests without deployment privileges and deploys from `main` once the repository uses GitHub Actions as the Pages source. Set `octopus.octolab.org` as the custom domain in GitHub Pages and complete DNS and HTTPS setup. The build checks the domain before it uploads a deployable artifact.

## Edit

- `content/docs/` holds the guides. Match commands and button labels to the app and receiver.
- `lib/site.mjs` holds navigation and URL construction. `lib/home.mjs` holds the landing copy and its Markdown twin.
- `app/styles.css` holds the Tactile Diorama palette, system-default light/dark tokens, and responsive layout. Check desktop, mobile, light and dark when editing it.
- `app/components/` holds the interactive hero diorama, metric workbench, night sleep explorer, theme switcher, and Living Octopus companion.
- `public/art/` holds the clay diorama hero and transparent mascot poses aligned with `design/mascot/`. The social thumbnail and mascot share its palette.

Keep TypeScript 6.0.3 and Twoslash 0.3.9 together while Nextra 4.6.1 uses the synchronous Twoslash API. Revisit the pins when Nextra updates that integration.

## Release history and Pages

Create one Markdown note per stable tag under `content/changelog/`. The site generates the release history and its HTML, Markdown and JSON pages from those notes. Add an optional 1200×630 release cover as `public/art/releases/vX.Y.Z.png`. The site's shared social card is `public/thumb.png`.

The expected production site is declared in [repository settings](../.github/settings.json). From the repository root, use the same settings for a local static build.

```sh
eval "$(node .github/scripts/pages.mjs site-env)"
export SITE_URL BASE_PATH
TARGET=static npm --prefix docs run build
npm --prefix docs run check
```
