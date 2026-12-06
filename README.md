# ytms

A native YouTube Music client for macOS, written in Swift. Not affiliated with Google or YouTube.

**Status:** early development. See [PLAN.md](PLAN.md) for the roadmap.

- macOS 26 or later, Apple silicon
- SwiftUI + system frameworks only, no third-party dependencies
- Crossfade (fixed and smart), gapless albums, synced lyrics, Liquid Glass

## Install

```sh
curl -fsSL https://ytms.kasvith.me/install.sh | sh
```

## Build

```sh
swift build && swift test
./scripts/package.sh --open
```

## License

MIT. See [LICENSE](LICENSE).
