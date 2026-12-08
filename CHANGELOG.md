# Changelog

All notable changes to ytms are documented here.

## [0.0.14] - 2026-12-08

### Features

- Drag an Up Next row onto a sidebar playlist, or drop a YouTube link on one to save it; Up Next rows reorder by drag again

## [0.0.13] - 2026-12-08

### Features

- A live stream shows LIVE where a song shows its times, and a red dot before the artist where there's little room; its bar sits full, nothing seeks in it, and Control Center shows it live

### Bug Fixes

- The menu bar panel opens under its icon, wherever macOS shows it: in the » overflow or on another screen's menu bar

## [0.0.12] - 2026-12-08

### Features

- Autoplay carries on with the radio it's on, a page at a time, as YouTube Music does, instead of starting a new radio from the last song
- Build your own playlists: drag songs in from anywhere, reorder, sort, add, rename, edit and delete
- An artist's latest video sits big beside Top songs, and a channel's page has its own head with its Latest episodes
- A channel's video, a live performance or an episode plays on its own with Autoplay after it, as YouTube Music plays it
- When YouTube Music has nothing related, Related shows what's similar from the song's radio, as its Autoplay plays

### Bug Fixes

- A long playlist's link plays, shuffles or queues all its songs, not only its first hundred
- Artist, Explore and Related pages can't relay themselves out without end; Related's messages fill the panel again
- A list row's artist comes from its byline when it isn't linked, without its plays or length
- Clicking a seek bar no longer flicks the playhead back to where it was before it lands
- A playlist's description shows: it's read from the header's description shelf, where YouTube Music puts it
- A playlist, album or artist YouTube Music no longer has leaves Recently played and the sidebar, and a banner says so
- A podcast's episodes are credited to its channel, as its page's head names it
- A podcast's page names its channel under its title, and a table drops its Album column when no row has one
- Playback asks for a longer audio cycle, so a busy Mac no longer drops sound when a page opens

### Performance

- The crossfade check asks whether AirPlay is on only once a fade could start, not on every tick
- The desktop widgets' covers are made and written off the main thread

## [0.0.11] - 2026-12-08

### Features

- Save the playing song to a playlist from anywhere
- Select songs and save them to a playlist together
- Play any YouTube or YouTube Music link
- Clear the search field with its ⓧ or Escape

### Bug Fixes

- The window moves by Now Playing's top bar again
- Searching no longer freezes the app
- The app no longer freezes while a song is slow to load
- A page no longer says its load was cancelled
- Clicking away from the search field no longer searches

## [0.0.10] - 2026-12-07

### Features

- Now Playing shows the song's cover, not the app icon (#1)

## [0.0.9] - 2026-12-07

### Features

- A wider Settings window

### Bug Fixes

- The window stays under the pointer when dragged from one display to another

## [0.0.8] - 2026-12-07

### Features

- Double-click the top bar to zoom the window, as with a title bar
- A song played from Home brings its radio, and Recently played keeps an album's song, not the album
- Shelves fill wide windows, their cards growing instead of leaving the row's end empty
- An artist's page shows their audience, subscribers and bio, with Subscribe and a share menu
- An artist's latest videos sit beside their Top songs, and See all opens every one of them
- Song lists link artists and albums to their pages, and the playing song shows its bars

### Bug Fixes

- The playing song shows its bars in an artist's Top songs and latest videos
- An artist's Radio lets the playing song finish, with their mix as Up Next

## [0.0.7] - 2026-12-07

### Features

- Scrub the song from the toolbar, with the times either side

### Bug Fixes

- Dragging the window by the song display no longer opens Now Playing

## [0.0.6] - 2026-12-07

### Features

- Songs stream anonymously, keeping your account out of it

### Bug Fixes

- Songs you play reach your YouTube Music History

## [0.0.5] - 2026-12-07

### Features

- Smart crossfade ends the fade where the music does, so a silent outro never leaves dead air, and Settings › Playback draws the fade
- Desktop widgets show what's playing in three sizes, with play/pause, previous, next, like and Up Next

## [0.0.4] - 2026-12-07

### Features

- Ytms checks for updates every 5 minutes, so a fix reaches you soon after it's out

### Bug Fixes

- Leaving full screen with the menu bar down no longer hangs or crashes ytms

## [0.0.3] - 2026-12-07

### Features

- Ytms opens on what was playing, paused where you left it
- Home starts with Recently played: the albums, playlists and artists you played from, kept for each account
- Search suggests as you type: your recent searches, then YouTube Music's, then the top artists, albums and songs
- Full screen without the title band: the menu bar brings the window's buttons down on glass, and Now Playing's controls fade while the pointer rests

## [0.0.2] - 2026-12-07

### Features

- A mini player you can keep: the cover, the cover with Up Next & Lyrics, or a strip

### Bug Fixes

- Ytms crashed on every Mac but the one that built it, looking for its challenge solver

## [0.0.1] - 2026-12-07

### Features

- *(player)* Two-deck engine with crossfade, gapless albums, media keys and the main window
- *(ytmkit)* Anonymous InnerTube transport, home and search parsing, visionOS and HLS streams
- Home and Search from YouTube Music, playback through YTMKit, Settings with player styles and crossfade
- *(player)* Reorder and remove in Up Next, shuffle, Controls menu, Space to play
- Menu bar player with the song, controls and what's next
- Full-window Now Playing with living artwork, cover, controls and Up Next
- Floating mini player (Window › Mini Player, ⌥⌘M)
- *(kit)* Signed-in sessions, account and Liked Music, Premium web streams with the EJS solver
- Sign in with Google (session kept in the Keychain), account menu and Liked Songs
- New app icon, two songs flowing into one
- The main window follows the approved design
- The window's frame follows the approved design
- Album, playlist and artist pages
- Explore, radio and Autoplay
- Your Library, with playlists, albums, artists and History
- Songs you play go into your YouTube Music history
- Synced lyrics and related songs in Now Playing
- Add songs to playlists, make new playlists and dislike songs
- Download songs, albums and playlists to play offline
- A menu bar player, Dock menu controls and a sleep timer
- The floating bar and sidebar player follow the design, with volume and AirPlay
- A mini player with the cover, or as a compact strip
- Settings for startup, notifications, sound, lyrics and your account
- Show what you're playing on Discord
- In-app updates: ytms checks for new versions and installs them in place
- Check for updates hourly

### Bug Fixes

- Toolbar player in two glass pieces, Now Playing closes again, sharp video covers
- Song artwork in the toolbar no longer clipped or letterboxed
- Clicking a song no longer freezes the app while it loads

### Performance

- Stream songs a segment at a time so long mixes start in about a second, and seek exactly

<!-- generated by git-cliff -->
