# DESIGN.md

How ytms looks and behaves, for anyone changing something people see, coding agents included. `PLAN.md` has the
roadmap and what each part of the app does; the clickable design is the
[canvas](https://claude.ai/artifact/8UnK4gdMD6WytwBmmqdTpG). When the app and the approved canvas differ, the canvas is
right.

## How a design change happens

1. **Read Apple's guidelines for it.** Before drawing a new feature, read the
   [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos) for
   the Mac and for each part it uses: menus, context menus, search fields, undo and redo, popovers, drag and drop.
   Agents can read a page's text as JSON, its name last:
   `https://developer.apple.com/tutorials/data/design/human-interface-guidelines/context-menus.json`.
   Then walk through it as a person would: where they find it, what shows at once, how they undo it or go back, and the
   same from the keyboard. Where this file says something else, this file is right; where it says nothing, Apple is.
2. **Draw it.** New UI, or a new layout for what's there, goes on the canvas (contributors: pictures in an issue)
   and is approved before it's built. Alternatives are boards side by side, with one recommended. A bug fix (a broken
   control, a wrong cover) goes straight into the app.
3. **Build it** from the parts below.
4. **Check it** against the approved board and the checklist at the end.
5. **Show it.** The PR has before and after pictures of every page it changes, at the same window size, and for a new
   feature the guidelines it went by, with anything it does differently and why. One PR does one
   thing: a feature that can be turned down on its own, or that needs a private API, has a PR of its own.

## It should look like it came with the Mac

- **The system's own parts**: `Form(.grouped)`, `Settings`, `Menu`, `Picker`, `Toggle`, sheets, popovers, SF Symbols,
  the system font, semantic colours (`.secondary`, `.fill.tertiary`, `.separator`). Nothing that reads as a web page
  imitating macOS: no dimmed overlay standing in for a window, no hand cursor, no home-made switch.
- **Liquid Glass from the system, never imitated.** Our own floating controls go through `PlayerSurface`: solid when
  Liquid Glass is off in Settings or Reduce Transparency is on, a material on macOS 15. Glass is for controls that
  float, not for content.
- **One showpiece: Now Playing.** It's the only custom-drawn page. Everything else stays plain, so that it stands out.
- **The accent** (ytms red, or what the person picked) marks what's playing, what's on and the one main action. It isn't
  decoration: a See all button is plain glass. Use `.tint`, never a fixed red; a title in the accent goes through
  `AccentChoice.accessibleText(for:)`.
- **Settings** is made of stock controls, one pane per subject.

## Content first

- **Names win.** A song's, an artist's and an album's name get the room. Nothing beside a name may shorten it where it
  used to fit.
- **Mark the exception.** A badge earns its place when few of the things on a page have it. One that nearly every row
  would carry says nothing: leave it to the page it's about (Subscribed is the artist page's button). Leave a gap
  between an icon and the text it belongs to.
- **Whole rows of cards.** A shelf, closed, shows one full row: take the number of columns from `shelfColumns`, never a
  fixed number. No card alone on a second row.
- **What's yours comes first** in search, and shows without another click.
- **Numbers people sort by are shown**, or the sort's name says enough to trust the order.

## Words

- Short and plain, in the Mac's capitals: titles and menu items in title case ("Add to Queue"), sentences in sentence
  case. "…" when a command asks for something more before it acts.
- **One name for one thing** everywhere: Up Next, Liked Songs, Save to Playlist. Use YouTube Music's word where it has
  one.
- **See all** opens the rest of a shelf, on a page of its own or in place, where it then reads **Show less**. A new
  label for that changes it on every page at once.
- An error says what didn't work and what to do about it, never a code.

## Behaviour

- **At once.** Like, Subscribe, Save and Remove show straight away and go back if YouTube refuses. Try the awkward
  orders too: Undo before YouTube has answered, a refusal after Undo, and a list asked for before the change that
  arrives after it. The page, its button and the library agree at the end of each.
- **Undo, not "Are you sure?".** What a person changes in their library shows a banner with Undo
  (`PlaylistChangeBanner`, ⌘Z). Ask first only for what can't be undone, such as deleting a playlist.
- **Every action has a place people can see.** A context menu repeats actions, it's never the only way to one. A song
  has the same menu everywhere: `SongMenu`, in its order.
- **Keys**: a common action has a shortcut, in the menu bar too. Escape closes or clears the nearest thing and nothing
  more. Return does what the highlighted thing would do on a click.
- **Nothing moves under the person**: results that come in late don't push what's being read, and clearing a field
  doesn't leave the page.
- **Remember choices about the view** (a sort, a grouping) between visits.
- **What's new starts off.** A grouping, sort or filter added to a page people know changes nothing until they pick it,
  and a feature never changes what another page lists: History shows every play, also once search reads it.
- **Every request is paid for.** A page doesn't ask YouTube once per row. If a feature must, it's started by the person,
  a few at a time, cached, and stops when they leave.

## Every state

A page has all of these before it's done: loading (`shimmering()` stand-ins shaped like what's coming, or a spinner),
empty and failed (`ContentUnavailableView` in `pageStatus`, with the way on as its button), signed out, offline where it
could still work, one item, and thousands.

## Motion

Springs, short. A page rises in (`.rise`), a panel slides from its edge (`.slide`), a card lifts a little under the
pointer (`CardHover`). Every one has a Reduce Motion form: a fade, or nothing. Nothing animates in a hidden window.

## Parts to use

Look here before writing a new one. They're in `Sources/ytms/Views` unless a path says otherwise.

| For | Use |
|---|---|
| A shelf of cards with its heading | `ShelfView`, `CardView`, `PageLink` (Catalog.swift) |
| A song in a list | `TrackRow` (Catalog.swift); in a playlist, `SongTable` (Collection/) |
| A grid page, or any page whose height goes by its width | `SteadyScrollView`; why is in `AGENTS.md`, Pages of covers |
| A bar the page scrolls under | `topBar` (Style.swift) |
| Round and pill buttons | `GlyphButtonStyle`; 28 pt and `onGlass` in a heading (WindowChrome.swift) |
| An icon that's on or off | `GlyphToggleStyle` (WindowChrome.swift) |
| A row under the pointer, or chosen | `RowHighlight`, `RowButtonStyle` |
| Names that open their page, "Artist, Artist • Album" | `NameLine`; under the playing song, `NowPlayingByline` |
| The song that's playing | `playingBars`, `EqualizerBars` (Style.swift) |
| A floating surface | `PlayerSurface` (Settings/Preferences.swift) |
| A card to click, its artists' names links | `CardLinks`, around the button that has the `CardView` |
| A title or a line that may be cut short | `helpWhereCut` (NameLine.swift): macOS's own tooltip, with all of it |
| Like, and Dislike before it for whoever turns it on | `LikeButton`, `DislikeButton`; a dislike from anywhere is `Account.dislike`: on to the next song, and Undo |
| The playing song's menu, where a player shows it | `PlayingSongMenu` |
| The video of what plays | A `VideoPicture` of the window's own, kept on it by `.shows(picture)`: `VideoScreen` over the cover, `VideoSwitch` (Audio \| Video), `VideoFailure`. The sound isn't touched: the picture is a second, muted player on its clock |
| The song's title in the player | `PlayerTitle`: cut short, it moves along to its end under a resting pointer; with Reduce Motion, the tooltip |

Covers have 8 pt corners on a card and 5 pt in a row; artists are round; a video keeps its 16:9 picture. A vertical list
doesn't snap (`.viewAligned` pulls a slow mouse wheel back), and a `LazyVStack` holds rows of one height only.

Listening or watching is one choice for everything that plays (`VideoPicture.key`, off until it's made). Whatever plays
is looked at, whatever YouTube calls it: an upload whose video is one still picture isn't offered as one.

How sharp is one choice too (`VideoQualityMenu`: Now Playing's ⋯, the mini player's and Controls, only while a video is
watched). Auto fetches about twice the size it's shown at, to 4K, or less where the connection can't carry that, and says
what it has got to. A picked size is the most that's fetched, whatever it's shown at; a video without it shows its next one
down.

A long upload's chapters come from its description (`Chapter.list`, by YouTube's own rule for what counts). Now Playing's
seek bar has a gap at each, the name of the one playing is between the two times and opens the list, and Chapters is a tab
beside Up Next, there only while what plays has some. The mini player has the list in its ⋯ menu; small players' bars have
no gaps. Under the pointer Now Playing's bar grows, a knob shows where the song is, and a label says where you'd land.

Every small player's bar has the slim `Playhead` where the song is, and it follows a drag. A line that can't be dragged
along (the toolbar player's, until it's pointed at) has none, nor does a live stream's.

With Settings › General › Hide from the Dock on (`DockPresence`, off by default), ytms is out of the Dock while none of
its windows is open; the mini player, Settings and Software Update are windows too. It needs the menu bar icon, which is
then the way in. Whatever opens a window from there calls `DockPresence.comeBack()` first, or ytms's menus stay away.

The title bar has rules of its own: `AGENTS.md`, Title bar.

## Checklist

Look at the running app, not only the code:

- [ ] It matches the approved board, and every page it touches has a before and an after.
- [ ] A new feature follows Apple's guidelines for each part it uses, or the PR says why not.
- [ ] Light and dark; with Liquid Glass off.
- [ ] The narrowest window and a very wide one. Long names, and scripts that aren't Latin.
- [ ] Scroll bars always shown (`-AppleShowScrollBars Always`) and only while scrolling; a mouse wheel and a trackpad.
- [ ] Keyboard only; VoiceOver reads a label for every icon; Reduce Motion, Reduce Transparency, Increase Contrast.
- [ ] macOS 15's fallback, where it uses anything newer.
- [ ] A library with thousands of songs, hundreds of subscriptions and playlists of hundreds: badges, requests and
      scrolling all change with it.
- [ ] No page opens or scrolls slower than on main, measured (`PERFORMANCE.md`).
- [ ] What older versions saved still shows (`AGENTS.md`).
- [ ] No private data in pictures that go in public: no own playlists, account name or avatar.
