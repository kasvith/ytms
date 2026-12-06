// Everything the pages and /llms.txt say about ytms. Keep it true to PLAN.md: nothing has shipped yet. The
// milestones are for /llms.txt only: the landing page doesn't mention them.

// Latest release, parsed from the git-cliff CHANGELOG.md on GitHub at build time. Until the first release
// the file doesn't exist (404), and a failed fetch just hides the version and "What's new" rather than
// breaking the build. The notes keep only what users notice, not Documentation, Refactor and the like.
const userFacingGroups = new Set(['Features', 'Bug Fixes', 'Performance', 'Security']);

async function latestRelease() {
  try {
    const res = await fetch('https://raw.githubusercontent.com/kasvith/ytms/main/CHANGELOG.md');
    if (!res.ok) return undefined;
    const block = (await res.text()).split(/^## /m).find((b) => b.startsWith('['));
    const head = block?.match(/^\[(\d+\.\d+\.\d+)\] - (\d{4}-\d{2}-\d{2})/);
    if (!block || !head) return undefined;
    const notes = block
      .split(/^### /m)
      .slice(1)
      .filter((group) => userFacingGroups.has(group.split('\n')[0].trim()))
      .flatMap((group) => [...group.matchAll(/^- (.+)$/gm)].map((m) => m[1].replace(/^\*\(.+?\)\* /, '')));
    return { version: head[1], date: head[2], notes };
  } catch {
    return undefined;
  }
}

export const release = await latestRelease();

export const site = {
  name: 'ytms',
  url: 'https://ytms.kasvith.me',
  title: 'ytms: a native YouTube Music client for macOS',
  description:
    'ytms is a free, open-source YouTube Music client for macOS, written in pure Swift, with Liquid Glass, Smart crossfade, gapless albums and synced lyrics. In early development.',
  summary:
    'ytms is a free, open-source, unofficial YouTube Music client for macOS, written in pure Swift with SwiftUI and no third-party dependencies. It is planned to have Liquid Glass (with a switch to turn it off), crossfade that can start where the music ends rather than where the file ends, gapless albums, synced lyrics, and full macOS integration: media keys, Control Center, AirPlay, the menu bar, a mini player, Shortcuts and Spotlight. It will need macOS 26 or later on an Apple silicon Mac. It is in early development and has not been released yet.',
  keywords: ['YouTube Music', 'YouTube Music client', 'macOS', 'Mac app', 'music player', 'crossfade', 'gapless', 'synced lyrics', 'Liquid Glass', 'Swift', 'open source'],
  repo: 'https://github.com/kasvith/ytms',
  releases: 'https://github.com/kasvith/ytms/releases',
  plan: 'https://github.com/kasvith/ytms/blob/main/PLAN.md',
  changelog: 'https://github.com/kasvith/ytms/blob/main/CHANGELOG.md',
  // curl doesn't add the quarantine flag a browser download gets, so this skips the Gatekeeper block.
  install: 'curl -fsSL https://ytms.kasvith.me/install.sh | sh',
  author: { name: 'Kasun Vithanage', url: 'https://github.com/kasvith' },
  legal: 'Not affiliated with Google or YouTube. YouTube Music is a trademark of Google LLC.',
};

// PLAN.md's milestones. Each ends with a usable app; `now` is the one being built.
export const milestones: { id: string; name: string; now?: boolean; body: string }[] = [
  { id: 'M0', name: 'Spike', now: true, body: 'Prove the risky parts: home and search, playback, sign-in that stays signed in, Premium streams.' },
  { id: 'M1', name: 'Core listening app', body: 'Sidebar, pages, the player, the queue, the two-player engine with crossfade and gapless, media keys and AirPlay.' },
  { id: 'M2', name: 'Your account', body: 'Library, likes, playlist editing, brand channels, and play history that syncs back to YouTube Music.' },
  { id: 'M3', name: 'Now Playing', body: 'Living artwork, word-by-word synced lyrics, music videos, the mini player and the menu bar extra.' },
  { id: 'M4', name: 'Sound', body: 'EQ, loudness normalization, speed, sleep timer, skip silence and a visualizer.' },
  { id: 'M5', name: 'Desktop polish', body: 'Downloads, uploads, Settings, global hotkeys, Shortcuts, Spotlight, widgets and the A/B/C player styles.' },
  { id: 'M6', name: 'Integrations', body: 'Last.fm, ListenBrainz, Discord, song recognition, podcasts and Spotify playlist transfer.' },
];

// The big feature rows on the landing page, each with its own replica.
export const features: { id: string; milestone: string; title: string; body: string; points?: string[] }[] = [
  {
    id: 'crossfade',
    milestone: 'M1',
    title: 'Crossfade that knows where the music ends',
    body: 'YouTube Music doesn’t crossfade, so ytms does. Fixed fades over the last seconds of the file. Smart fades over the last seconds of the music: ytms finds where the sound really stops and trims the next song’s silence, so a long fade-out never leaves a gap.',
    points: ['1 to 12 seconds, with Equal power, Linear or S-curve', 'Both songs’ loudness evened out first, so nothing jumps', 'Sample-accurate volume ramps, no timers'],
  },
  {
    id: 'gapless',
    milestone: 'M1',
    title: 'Albums stay gapless',
    body: 'Live records and concept albums play the way they were mastered: songs from the same album, in order, run straight into each other. Skip by hand and you get a quick 0.8-second fade instead of a hard cut. Up Next shows what happens between every pair of songs.',
  },
  {
    id: 'lyrics',
    milestone: 'M3',
    title: 'Synced lyrics on living artwork',
    body: 'Now Playing fills the window with the album’s own colours, slowly moving behind word-by-word lyrics. Lyrics come from YouTube Music, LRCLib and others, with translation and romanization when the source has them. Or keep them in the side inspector while you browse.',
  },
  {
    id: 'macos',
    milestone: 'M1–M5',
    title: 'At home everywhere in macOS',
    body: 'ytms plugs into the same parts of macOS that Apple’s own Music app uses, not look-alikes of them, so your media keys, AirPods, Control Center and AirPlay work the way you expect, and the player is never more than a click away.',
  },
];

// Where ytms plugs into macOS (PLAN.md › Living in macOS).
export const integrations: { title: string; body: string }[] = [
  { title: 'Media keys and Control Center', body: 'Play, pause and skip from the keyboard, AirPods and the Lock Screen.' },
  { title: 'AirPlay', body: 'Send music to speakers and TVs with the system picker.' },
  { title: 'Menu bar', body: 'What’s playing, Up Next, crossfade and a sleep timer.' },
  { title: 'Mini player', body: 'A square or a strip that floats above your work. ⌥⌘M' },
  { title: 'Shortcuts and Siri', body: 'Play a playlist, like the current song, start a radio.' },
  { title: 'Spotlight', body: 'Find your library’s songs, albums and playlists.' },
  { title: 'Dock menu and widgets', body: 'Pause, skip and like from the Dock; Now Playing on the desktop.' },
  { title: 'Keyboard first', body: 'Space, ⌘→, ⌘L to jump to the current song, ⌘F to search.' },
];

// The smaller cards under the feature rows.
export const highlights: { title: string; body: string; icon: string; milestone?: string }[] = [
  { icon: 'glass', milestone: 'M1', title: 'Liquid Glass, or not', body: 'The sidebar and toolbar get Liquid Glass from macOS, and ytms’s own floating controls use the same material. Prefer solid? One switch in Settings › Appearance turns it off, and Reduce Transparency does too.' },
  { icon: 'layout', milestone: 'M5', title: 'Three player styles', body: 'A capsule in the toolbar, like Music (the default), a glass bar floating at the bottom, or a card in the sidebar, picked in Settings › Appearance.' },
  { icon: 'wave', milestone: 'M0', title: 'Premium sounds like Premium', body: 'Sign in with your YouTube Music Premium account and songs stream as AAC at 256 kbps, through AVFoundation, with AirPlay and background audio built in.' },
  { icon: 'box', title: 'Pure Swift, zero dependencies', body: 'SwiftUI and Apple’s own frameworks, nothing else: no Electron, no web view for the interface, no third-party packages, so it’s built to start fast and stay light.' },
  { icon: 'code', title: 'Open source, MIT', body: 'Every line is on GitHub under the MIT license. No account with us, no server in the middle, no tracking: ytms talks to YouTube Music directly.' },
  { icon: 'mac', title: 'Follows your Mac', body: 'Light or dark, your accent colour (ytms red with Multicolor), Reduce Motion and Increase Contrast, all from System Settings, each overridable in the app.' },
];

export const faqs: { q: string; a: string }[] = [
  {
    q: 'Can I download ytms yet?',
    a: `Not yet. ytms is in early development and has no release. The first one will appear on GitHub Releases, and then ${site.install} in Terminal installs it. Until then, you can follow along or build it from source on GitHub.`,
  },
  {
    q: 'Is ytms made by Google or YouTube?',
    a: `No. ytms is an independent, unofficial client. ${site.legal}`,
  },
  {
    q: 'Is ytms free?',
    a: 'Yes. ytms is free and open source under the MIT license. You use it with your own YouTube Music account.',
  },
  {
    q: 'Do I need YouTube Music Premium?',
    a: 'ytms is built around Premium: signed in with Premium, songs stream as AAC at 256 kbps. Without Premium, most songs are planned to play as AAC at 128 kbps, and age-restricted songs won’t play.',
  },
  {
    q: 'Which Macs will it run on?',
    a: 'macOS 26 or later, on a Mac with Apple silicon. There are no plans for Intel Macs, iPhone, iPad, Windows or Linux.',
  },
  {
    q: 'What is Smart crossfade?',
    a: 'Many songs end with seconds of silence, so a fade over the end of the file fades over nothing. Smart reads the end of each song, finds where the music actually stops, and fades there. It also trims the next song’s leading silence. Fixed simply fades over the last seconds of the file.',
  },
  {
    q: 'Can I turn off Liquid Glass?',
    a: 'Yes. Settings › Appearance › Liquid Glass swaps every glass surface for a solid one. If Reduce Transparency is on in System Settings, ytms turns glass off for you.',
  },
  {
    q: 'Why isn’t ytms on the Mac App Store?',
    a: 'An unofficial client wouldn’t pass App Review. ytms will be published on GitHub Releases and installed with a Terminal command. It won’t be notarized at first; curl doesn’t add the quarantine flag that a browser download gets, so the installed app opens without a Gatekeeper warning.',
  },
  {
    q: 'How does ytms handle my account?',
    a: 'You sign in to Google in a window inside the app. ytms keeps the session in your Mac’s Keychain and talks to YouTube Music directly, with no server of ours in between.',
  },
];

// Real album covers (public/art/, from Apple's iTunes artwork), shown for illustration in the app replicas.
// `art` is a CSS background, so it drops in wherever a replica paints art; `src` is the image itself.
const album = (t: string, a: string, file: string) => ({ t, a, src: `/art/${file}.jpg`, art: `url(/art/${file}.jpg) center/cover` });
export const albums = {
  home: album('Home', 'Marsh', 'home'),
  lailonie: album('Lailonie', 'Marsh', 'lailonie'),
  surrender: album('Surrender', 'RÜFÜS DU SOL', 'surrender'),
  solace: album('SOLACE', 'RÜFÜS DU SOL', 'solace'),
  bloom: album('Bloom', 'RÜFÜS DU SOL', 'bloom'),
  house: album('Harry’s House', 'Harry Styles', 'harrys-house'),
  fineLine: album('Fine Line', 'Harry Styles', 'fine-line'),
  harry: album('Harry Styles', 'Harry Styles', 'harry-styles'),
  breathing: album('Breathing', 'Ben Böhmer', 'breathing'),
  goodbye: album('The Last Goodbye', 'ODESZA', 'last-goodbye'),
  slowRush: album('The Slow Rush', 'Tame Impala', 'slow-rush'),
  actualLife: album('Actual Life', 'Fred again..', 'actual-life'),
};
// What every replica is playing: the title track of Marsh's Home.
export const nowPlaying = { t: 'Home', a: 'Marsh', album: albums.home, pos: '1:43', rem: '-2:48', pct: '38%' };
export const likedArt = 'linear-gradient(135deg,#ff6a5c,#bf5af2)';
