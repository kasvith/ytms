## This project

The landing page for ytms (see `README.md`). Keep the copy honest: ytms is unreleased, so the page says nothing has
shipped yet. Don't mention milestones on the landing page (M0–M6, "planned for M1", a roadmap): they stay in
`/llms.txt` only (`src/data/site.ts`). Never use YouTube or YouTube Music logos, wordmarks or brand
colours, and keep the footer's trademark line. The app mockups are HTML replicas of the design prototype.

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
