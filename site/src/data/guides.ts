import { anonymousStreams, minMacOS } from './site';
// The how-to guides (src/pages/guides/[guide].astro), and the same text for /llms-full.txt. Each one answers
// a question people search for, straight answer first, then the honest options, then ytms. Every claim about
// Google's or anyone else's app is checked against their own docs (support.google.com/youtubemusic,
// support.apple.com, the project's repository); leave out anything that can't be confirmed, and update
// `modified` when a page changes.

export interface GuideSection {
  heading: string;
  body?: string[];
  steps?: string[];
  /** Where the section's claims come from, shown as a small link after it. */
  source?: { href: string; label: string };
}

export interface Guide {
  slug: string;
  title: string;
  description: string;
  h1: string;
  /** The short answer at the top: the one paragraph a searcher needs. */
  answer: string;
  published: string;
  modified: string;
  sections: GuideSection[];
  /** An optional comparison table: a header row, then rows of cells (the last column is ytms). */
  table?: { heading: string; head: string[]; rows: string[][] };
  /** The closing pitch for ytms, with one of the landing page's replicas beside it. */
  ytms: { heading: string; body: string[]; show: 'window' | 'crossfade' | 'menubar' };
  faqs: { q: string; a: string }[];
  /** Comparison pages (by slug) that link back to this guide. */
  compare: string[];
}

export const guidePath = (g: Guide) => `/guides/${g.slug}/`;

export const guides: Guide[] = [
  {
    slug: 'youtube-music-app-for-mac',
    title: 'Is there a YouTube Music app for Mac? | ytms',
    description:
      'Google doesn’t make a YouTube Music app for Mac. Here’s how to install the website as a web app with Chrome or Safari, what it can’t do, and a free native Mac app.',
    h1: 'Is there a YouTube Music app for Mac?',
    answer:
      'Not from Google. On a computer, YouTube Music is a website: Google supports it in Chrome, Firefox, Safari and Edge, and lets Chrome install it as a web app. Safari can add it to the Dock too. For a real Mac app, ytms is a free, open-source YouTube Music app written in Swift.',
    published: '2026-12-07',
    modified: '2026-12-07',
    sections: [
      {
        heading: 'Install YouTube Music as a web app with Chrome',
        body: ['Google’s own way to get YouTube Music out of a browser tab is Chrome’s installable web app. It opens in its own window with its own Dock icon, but it’s still the website inside.'],
        steps: [
          'Open music.youtube.com in Chrome.',
          'Click the More menu (⋮) at the top right.',
          'Choose Cast, Save, and Share, then Install YouTube Music.',
          'Click Install.',
        ],
        source: { href: 'https://support.google.com/youtubemusic/answer/9231765?hl=en&co=GENIE.Platform%3DDesktop', label: 'YouTube Music Help: install the web app' },
      },
      {
        heading: 'Add YouTube Music to the Dock with Safari',
        body: [
          'On macOS Sonoma 14 or later, Safari can turn any website into a web app. The web app keeps its own cookies, apart from Safari’s, so you sign in to YouTube Music again inside it.',
        ],
        steps: [
          'Open music.youtube.com in Safari.',
          'Choose File › Add to Dock, or click the Share button and choose Add to Dock.',
          'Keep the name, or type a new one, then click Add.',
        ],
        source: { href: 'https://support.apple.com/en-us/104996', label: 'Apple Support: use Safari web apps on Mac' },
      },
      {
        heading: 'What a web app can’t do',
        body: [
          'A web app is the same website in a window of its own, so it does what the website does and no more. YouTube Music’s downloads are for its phone and tablet apps: on a computer, Google’s help still sends you to your mobile device. And YouTube Music has no crossfade setting of its own, on the web or elsewhere.',
          'It also stays a web page: no menu bar player, no Dock menu, and a design that’s the same on every computer rather than at home on a Mac.',
        ],
        source: { href: 'https://support.google.com/youtubemusic/answer/6313535?hl=en&co=GENIE.Platform%3DDesktop', label: 'YouTube Music Help: download music' },
      },
    ],
    table: {
      heading: 'The website, the web app and ytms',
      head: ['', 'In a browser', 'As a web app', 'ytms'],
      rows: [
        ['What it is', 'The music.youtube.com website', 'The same website in its own window', 'A native Mac app, written in Swift'],
        ['Own window and Dock icon', 'No, a tab', 'Yes', 'Yes'],
        ['Offline downloads', 'No', 'No', 'Songs, albums and playlists'],
        ['Crossfade', 'No', 'No', '1 to 12 seconds, three curves'],
        ['Menu bar player', 'No', 'No', 'Yes, with Up Next and a sleep timer'],
        ['Price', 'Free with ads, or Premium', 'Free with ads, or Premium', anonymousStreams ? 'Free and open source' : 'Free and open source; Premium streams at 256 kbps'],
      ],
    },
    ytms: {
      heading: 'Or use a real Mac app',
      body: [
        'ytms is a YouTube Music app built for macOS with SwiftUI: Liquid Glass, a player in the toolbar like Apple’s Music, crossfade, gapless albums, synced lyrics, offline downloads, and a menu bar player. It signs in to your own YouTube Music account and talks to YouTube Music directly.',
        `It’s free, open source, and needs macOS ${minMacOS} or later on Apple silicon.`,
      ],
      show: 'window',
    },
    faqs: [
      { q: 'Does Google make a YouTube Music app for Mac?', a: 'No. Google’s help covers YouTube Music in a web browser and as a web app installed from Chrome. There’s no Mac app from Google.' },
      { q: 'Is ytms an official YouTube Music app?', a: 'No. ytms is an independent, unofficial app. YouTube Music is a trademark of Google LLC.' },
      { q: 'Can I download YouTube Music songs on a Mac?', a: 'Not with Google’s own apps: their downloads are for phones and tablets. ytms can download songs, albums and playlists to play offline on your Mac.' },
      { q: 'Does the Safari web app share my sign-in with Safari?', a: 'No. Apple’s web apps keep their own cookies and website data, so you sign in to YouTube Music again inside the web app.' },
    ],
    compare: ['youtube-music-web', 'pear-desktop'],
  },
  {
    slug: 'youtube-music-crossfade',
    title: 'Does YouTube Music have crossfade? How to crossfade on Mac | ytms',
    description:
      'YouTube Music has no official crossfade setting. Here’s how to crossfade YouTube Music on a Mac with ytms: 1 to 12 seconds, three curves, gapless albums kept intact.',
    h1: 'Does YouTube Music have crossfade?',
    answer:
      'No official one: Google’s YouTube Music help describes no crossfade setting, on the web, Android or iPhone. On a Mac, ytms crossfades every song into the next, over 1 to 12 seconds, with a choice of three fade curves, and keeps albums gapless.',
    published: '2026-12-07',
    modified: '2026-12-07',
    sections: [
      {
        heading: 'What crossfade does',
        body: [
          'Without crossfade, one song ends, there’s a beat of silence, and the next one starts. With it, the next song starts while the last one is still fading out, so the music never stops. Apple Music and Spotify both have it; YouTube Music doesn’t.',
          'Some albums shouldn’t be crossfaded: a live record or a concept album where one track runs into the next. A good crossfade leaves those alone.',
        ],
      },
      {
        heading: 'Crossfade YouTube Music on a Mac with ytms',
        steps: [
          'Install ytms (one line in Terminal, below) and sign in to your YouTube Music account.',
          'Open Settings › Playback.',
          'Turn on Crossfade between songs, and drag Length to anything from 1 to 12 seconds.',
          'Pick a Curve: Equal power, Linear or S-curve.',
          'Leave Albums in order play gapless on, so albums aren’t crossfaded, and Quick fade when you skip on, so Next and Previous fade over 0.8 seconds instead of cutting.',
        ],
        body: ['You can also switch crossfade on and off from ytms in the menu bar, or from its Dock menu.'],
      },
      {
        heading: 'Which curve to pick',
        body: [
          'Equal power, the default, keeps the sound just as full all the way through the fade, so there’s no dip in the middle. Linear turns one song down as the other comes up in a straight line, which dips a little halfway. S-curve holds each song longer and swaps them quickly in the middle, which suits songs with strong endings.',
          'Match loudness, in Settings › Sound, plays every song at the same perceived volume, so a quiet song doesn’t fade into a loud one.',
        ],
      },
      {
        heading: 'On Windows or Linux',
        body: [
          'ytms is Mac only. Pear Desktop, an open-source YouTube Music app for Windows, macOS and Linux built on Electron, has a Crossfade plugin, marked beta.',
        ],
        source: { href: 'https://github.com/pear-devs/pear-desktop', label: 'Pear Desktop on GitHub' },
      },
    ],
    ytms: {
      heading: 'Crossfade, the way you like it',
      body: [
        'ytms is a free, open-source YouTube Music app for the Mac. Crossfade is on from the start, at 6 seconds with Equal power, and every setting is a click away in Settings › Playback.',
      ],
      show: 'crossfade',
    },
    faqs: [
      { q: 'Does YouTube Music have crossfade on Android or iPhone?', a: 'Google’s YouTube Music help doesn’t describe a crossfade setting on any platform. Reports in December 2026 of an unreleased crossfade setting in the Android app haven’t been confirmed by Google.' },
      { q: 'Does ytms crossfade between songs on the same album?', a: 'Not by default: songs from the same album, played in order, run straight into each other with no fade. Turn off Albums in order play gapless in Settings › Playback to crossfade them too.' },
      { q: 'Does crossfade work over AirPlay?', a: 'Over AirPlay, ytms changes songs with a clean cut instead of a fade.' },
      { q: 'Do I need YouTube Music Premium for crossfade in ytms?', a: anonymousStreams ? 'No. Crossfade works with any account.' : 'No. Crossfade works with any account. Premium streams at 256 kbps instead of 128.' },
    ],
    compare: ['youtube-music-web', 'pear-desktop'],
  },
  {
    slug: 'youtube-music-menu-bar-mac',
    title: 'YouTube Music in the Mac menu bar and a mini player | ytms',
    description:
      'Put YouTube Music in your Mac’s menu bar, with the song, controls, Up Next, crossfade and a sleep timer, plus a floating mini player and Dock menu, using the free ytms app.',
    h1: 'YouTube Music in the Mac menu bar',
    answer:
      'YouTube Music on a computer is a website, so it has no menu bar icon of its own. ytms, a free YouTube Music app for Mac, puts a player in the menu bar: the song, its controls, the next three songs, crossfade and a sleep timer. It also has a floating mini player (⌥⌘M) and a Dock menu.',
    published: '2026-12-07',
    modified: '2026-12-07',
    sections: [
      {
        heading: 'Turn on the menu bar player',
        steps: [
          'Install ytms and sign in to your YouTube Music account.',
          'Open Settings › General.',
          'Turn on Show ytms in the menu bar. It’s on from the start.',
          'To see the song’s title next to the icon, turn on Show the song’s title next to it.',
        ],
        body: ['Click the icon to see what’s playing, like it, play, pause and skip, seek, see the next three songs, switch crossfade, or set a sleep timer. ⌘0 brings back the main window.'],
      },
      {
        heading: 'A mini player that floats above your work',
        body: [
          'Choose Window › Switch to Mini Player, press ⌥⌘M, or click the mini player button beside Up Next. It takes the main window’s place and stays above other windows and on every Space; Open ytms brings the window back.',
          'Its ⋯ button, or a right-click, picks its shape: the album cover alone, the cover with Up Next or the lyrics under it, or a strip for a corner of the screen. The same menu turns Keep on Top and Show on All Spaces off. If it’s open when you quit, ytms opens as the mini player next time.',
        ],
      },
      {
        heading: 'Control it from the Dock and the keyboard',
        body: [
          'Control-click ytms in the Dock to play or pause, skip, go back, like the song, start a radio from it, or switch crossfade. Your keyboard’s media keys, AirPods and Control Center work too, and inside the app Space plays and pauses, ⌘→ and ⌘← skip, and ⇧⌘N opens Now Playing.',
        ],
      },
    ],
    ytms: {
      heading: 'A player that’s always a click away',
      body: ['ytms is a free, open-source YouTube Music app for the Mac, written in Swift, that plugs into macOS the way Apple’s Music does.'],
      show: 'menubar',
    },
    faqs: [
      { q: 'Can I hide the menu bar icon?', a: 'Yes. Turn off Show ytms in the menu bar in Settings › General.' },
      { q: 'Does it work with my keyboard’s media keys?', a: 'Yes. ytms uses the same Now Playing controls as Apple’s apps, so media keys, AirPods and Control Center play, pause and skip.' },
    ],
    compare: ['youtube-music-web'],
  },
];
