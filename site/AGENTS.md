## This project

The website for ytms (see `README.md`). Keep the copy honest: claim only what the latest release does (check
`../Sources/` and `CHANGELOG.md`), and don't mention milestones, a roadmap or what's planned. Claims about other
apps (guides, comparisons) must match their own docs, with the source linked. Never use YouTube or YouTube
Music logos, wordmarks or brand colours, and keep the footer's trademark line. No personal data: the author
credit (name and GitHub link) is the only one. The app mockups are HTML replicas of the design prototype.

## Rules

- **Mock-ups** look like the app itself: a feature's goes inside `AppWindow.astro`'s window (its real chrome: glass
  sidebar, toolbar player), whole width in frame, drawn as the app's own views draw it (`../Sources/ytms/Views/`).
  A simplified window reads as a different app. Use real artists, covers and names (YouTube Music's public pages,
  Apple's iTunes artwork), placeholder lyrics only, invented neutral playlist names, and nothing from an account
  (no "From your library", no subscribed state). Red is the app's accent: only inside app mock-ups.
- **New feature blocks** are approved on the website design canvas before they're built. Small app changes stay
  off the site.
- **Unreleased features** get `since: 'x.y.z'` in `src/data/site.ts`: `shipped()` hides them until
  `CHANGELOG.md` has that version, so the site can be pushed before the release. Rows whose `since` is the latest
  release show "New in x.y.z". The site never tags a release. A push to main that changes `site/` deploys it
  (`site.yml` POSTs `CF_DEPLOY_HOOK`), and so does a release (`release.yml`), so a push is a deploy: build and
  check before pushing. Deploying by hand (`pnpm deploy`, Cloudflare) is the owner's step.
- **Pictures** live in `src/assets/` and show through `<Image>` from `astro:assets`, or `getImage()` for a CSS
  background (`albums.*.art`), so the build serves WebP with width and height. `pic('name')` in `site.ts` finds
  one in `src/assets/art/`. Give `width` only when the source is far bigger than twice its largest display size.
  `public/` is only for files that need a fixed URL (favicons, `og.png`, `icon.png`, `install.sh`).
- **Commits** are conventional with the `site` scope (`feat(site):`, `fix(site):`, `perf(site):`, `docs(site):`),
  which keeps them out of the app's release notes. Commit only site paths (`git commit -- site`), since other
  work may be staged. Before pushing, check `git log origin/main..main`: ask before pushing anyone else's
  commits. CI skips `site/**`.

## Development

When starting the dev server, use background mode:

```
astro dev --background
```

Manage the background server with `astro dev stop`, `astro dev status`, and `astro dev logs`.

## Documentation

Full documentation: https://docs.astro.build

Consult these guides before working on related tasks:

- [Adding pages, dynamic routes, or middleware](https://docs.astro.build/en/guides/routing/)
- [Working with Astro components](https://docs.astro.build/en/basics/astro-components/)
- [Adding styles or using Tailwind](https://docs.astro.build/en/guides/styling/)
- [Images](https://docs.astro.build/en/guides/images/)
