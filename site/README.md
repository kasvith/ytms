# ytms.kasvith.me

Landing page for [ytms](https://github.com/kasvith/ytms). Astro 7 + Tailwind 4, static output, served by
Cloudflare Workers (static assets). Everything web-related lives in this directory.

```sh
pnpm install
pnpm dev          # http://localhost:4321
pnpm build        # → dist/
pnpm cf-preview   # build + run locally on the Workers runtime
pnpm deploy       # build + wrangler deploy (needs `pnpm exec wrangler login` once)
```

- The latest version and "What's new" come from `CHANGELOG.md` on GitHub at build time, so redeploy after a
  release. Until the first release that file is a 404: the build still passes, "What's new" is hidden, and
  the install card says the first release is coming and links to the repo.
- The copy lives in `src/data/site.ts`. Nothing has shipped yet, so every feature names the `PLAN.md`
  milestone it's planned for; keep it that way until it's true.
- The window, Up Next, Now Playing and menu bar mockups are HTML replicas of the design prototype
  (`Main.dc.html` and `glass.css` in the design canvas linked from `PLAN.md`), with its accent red and
  real album covers (`public/art/`, for illustration). 1em is 10 design px at each replica's root, so each scales as one picture.
- Light and dark follow the system through `light-dark()`, so a subtree can be pinned with `color-scheme`
  (Now Playing and the social card are always dark). Don't use Tailwind's `dark:` variant.
- SEO: canonical/OG/Twitter tags and JSON-LD (`SoftwareApplication`, `FAQPage`) are in
  `src/layouts/Base.astro` and `src/pages/index.astro`; a single `/sitemap.xml` via `@astrojs/sitemap` (a
  build hook in `astro.config.mjs` folds its index + chunk into one file; the old `/sitemap-index.xml`
  redirects to it via `public/_redirects`). `/llms.txt` is generated from the same data as the page.
- Legal: no YouTube or YouTube Music logos, wordmarks or brand colours; the footer carries
  "Not affiliated with Google or YouTube…" (`site.legal`).
- `public/install.sh` is the `curl | sh` installer and updater. Check it with `sh -n public/install.sh`
  (and `shellcheck` if you have it); `YTMS_DEST=$(mktemp -d) sh public/install.sh` tries a real install,
  which fails with "there's no ytms release to install yet" until the first release.
- Social card: `public/og.png` is a screenshot of `/og/`. After changing it, run `pnpm build`, serve
  `dist/` (`python3 -m http.server 4322 --directory dist`), then:
  `"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --hide-scrollbars --window-size=1200,630 --screenshot=public/og.png http://localhost:4322/og/`
- Icon: `public/favicon.svg` is the app icon ("Two into one", Sunset; the app's masters are in `../Assets/AppIcon/`)
  cropped to its rounded square. `public/icon.png` is the same at
  512 px, made the same way with `--default-background-color=00000000 --window-size=512,512` and
  `http://localhost:4322/favicon.svg`.
- pnpm 12 runs dependency build scripts only when they're allowed: `allowBuilds` in `pnpm-workspace.yaml`.

## Cloudflare

`wrangler.jsonc` binds the Worker to the custom domain `ytms.kasvith.me` (the `kasvith.me` zone must be
on the same Cloudflare account). For Git-based deploys, create a Worker from this repo with root
directory `site`, build command `pnpm build`, deploy command `pnpm exec wrangler deploy`. Then add a deploy
hook and store its URL as the repo's `CF_DEPLOY_HOOK` secret, so `release.yml` rebuilds the site (and its
"What's new") after each release.
