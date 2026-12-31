// The account the site's pictures of ytms are taken on (take.mjs): a pretend YouTube Music for ytms-e2e, as the end-to-end
// tests have (Sources/ytms/Dev/E2E.swift), with real artists and the covers in src/assets/art/. It answers from this
// file and the tests' recorded pages alone: nothing is asked of YouTube, and nobody's account is in the pictures.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';

const here = (path) => fileURLToPath(new URL(path, import.meta.url));
const recorded = (name) => JSON.parse(readFileSync(here(`../../../Tests/YTMKitTests/Fixtures/${name}.json`)));

// MARK: What the account has

const albums = Object.fromEntries([
  ['home', 'Home', 'Marsh', 2026], ['surrender', 'Surrender', 'RÜFÜS DU SOL', 2021], ['breathing', 'Breathing', 'Ben Böhmer', 2019],
  ['slow-rush', 'The Slow Rush', 'Tame Impala', 2020], ['solace', 'SOLACE', 'RÜFÜS DU SOL', 2018], ['harrys-house', 'Harry’s House', 'Harry Styles', 2022],
  ['last-goodbye', 'The Last Goodbye', 'ODESZA', 2022], ['lailonie', 'Lailonie', 'Marsh', 2020], ['fine-line', 'Fine Line', 'Harry Styles', 2019],
  ['bloom', 'Bloom', 'RÜFÜS DU SOL', 2016], ['actual-life', 'Actual Life', 'Fred again..', 2021], ['harry-styles', 'Harry Styles', 'Harry Styles', 2017],
].map(([art, title, artist, year]) => [art, { art, title, artist, year, id: `MPREb_${art}` }]));
const songs = [
  ['Home', 'home', '4:32'], ['Next to Me', 'surrender', '5:15'], ['As It Was', 'harrys-house', '2:48'], ['Florence', 'lailonie', '5:07'],
  ['Borderline', 'slow-rush', '3:58'], ['New Sky', 'solace', '5:28'], ['Wide Awake', 'last-goodbye', '3:36'], ['Black Hole', 'breathing', '3:38'],
  ['Watermelon Sugar', 'fine-line', '2:54'], ['Innerbloom', 'bloom', '9:39'], ['Marea (We’ve Lost Dancing)', 'actual-life', '4:46'],
  ['On My Knees', 'surrender', '4:22'], ['Breathing', 'breathing', '3:43'], ['The Last Goodbye', 'last-goodbye', '5:59'],
  ['Sign of the Times', 'harry-styles', '5:41'], ['Lost in Yesterday', 'slow-rush', '4:10'], ['Adore You', 'fine-line', '3:28'],
  ['Late Night Talking', 'harrys-house', '2:58'], ['You Were Right', 'bloom', '3:59'], ['Underwater', 'solace', '5:41'],
].map(([title, art, length], n) => ({ id: `demo-song-${10 + n}`, title, art, length, artist: albums[art].artist, album: albums[art] }));
const song = (title) => songs.find((s) => s.title === title);
const playlists = [
  ['night', 'Night Drive', 'Long roads after dark', ['Next to Me', 'Home', 'Wide Awake', 'Florence', 'New Sky', 'Black Hole', 'Innerbloom', 'Borderline', 'Underwater', 'On My Knees', 'The Last Goodbye', 'Breathing']],
  ['coding', 'Late Night Coding', '', ['Black Hole', 'Innerbloom', 'Home', 'Wide Awake', 'Breathing', 'Underwater', 'Florence', 'New Sky']],
  ['sunday', 'Sunday Slow', '', ['Watermelon Sugar', 'Florence', 'As It Was', 'Borderline', 'Adore You', 'Sign of the Times']],
  ['focus', 'Deep Focus', '', ['New Sky', 'Black Hole', 'Florence', 'Innerbloom', 'Home', 'Breathing', 'Underwater']],
  ['trip', 'Road Trip 2026', '', ['Borderline', 'As It Was', 'The Last Goodbye', 'Marea (We’ve Lost Dancing)', 'Adore You', 'You Were Right', 'Late Night Talking']],
  ['run', 'Morning Run', '', ['Marea (We’ve Lost Dancing)', 'The Last Goodbye', 'On My Knees', 'You Were Right', 'Lost in Yesterday']],
].map(([id, name, about, titles]) => ({ id: `PL${id}`, art: `mosaic-${id}`, name, about, songs: titles.map(song) }));
const linkinPark = { id: 'UCdemo-linkin-park', name: 'Linkin Park', art: 'linkin-park' };
const lofiGirl = { id: 'UCdemo-lofi-girl', name: 'Lofi Girl', art: 'lofi-girl' };
const anjunadeep = { id: 'UCdemo-anjunadeep', name: 'Anjunadeep', art: 'anjunadeep-edition' };
const episodes = [
  ['621 with Anyasa', '1 hr 2 min', '5gEf7JqogHg', '11K views'], ['619 with Tim Green', '1 hr', 'cF32kuo1ZE0', '20K views'],
  ['615 with Dusky (Live at Explorations)', '1 hr 1 min', 'UpdL4iBmwvw', '24K views'], ['614 with Hybrid', '1 hr 1 min', '2RvgUacOJjc', '18K views'],
  ['613 with Eric Luttrell (Live at Explorations)', '1 hr 56 min', 'eU5W_Y8YXEQ', '15K views'], ['612 with josh & sam who are twins', '1 hr', 'j4vHSb_UK6g', '13K views'],
  ['611 with CRi (Live at Explorations)', '1 hr 56 min', 'ICMYYVK6ZU0', '31K views'], ['610 with Dom Donnelly (Live at Explorations)', '1 hr 43 min', 'rRjU_lAa_0A', '17K views'],
  ['609 with Maty Owl', '59 min', 'V4UH96UHkes', '16K views'], ['607 with Esteble', '58 min', 'MAhJwd5cSQY', '14K views'],
].map(([title, length, id, views]) => ({ id, title: `The Anjunadeep Edition ${title}`, length, views }));
/** The live radio, and the DJ set a link points to. */
export const live = { id: 'demo-live-1', title: 'Anjunabeats Radio ⦁ Live 24/7 ⦁ Best of Trance and Progressive', artist: 'Above & Beyond', art: 'anjunabeats-radio' };
/** The DJ set that's watched: its own tracklist, and its cover where the video would play. */
export const gorge = { id: 'H8fz3ilXBzQ', title: 'James Grant & Jody Wisternoff | Anjunadeep Open Air: The Gorge Amphitheatre 2026 at #ABGT700', artist: 'Anjunadeep', art: 'ep/H8fz3ilXBzQ', seconds: 3700, at: 1450, tracks: `Tracklist:
[00:00] 1. ID - ID
[04:20] 2. Radiohead - Everything in Its Right Place (Maty Owl Bootleg)
[08:45] 3. kiskadee, Jody Wisternoff & James Grant - Friendly Fire (Ezequiel Arias Remix)
[14:13] 4. ID vs MOTSA, Jody Wisternoff & James Grant - ID x Feel This Way
[18:30] 5. ID - ID
[21:50] 6. Dosem - Hoursound x Hollow Talk
[26:27] 7. Tinlicker vs Xinobi - Sleepwalker x Far Away Place
[30:32] 8. ID - ID
[34:07] 9. ID - ID
[37:43] 10. ID - ID
[43:51] 11. Chable & Bonnici - Ride (Mat Zo Edit)
[49:44] 12. Ezequiel Arias - Age Of Capricorn Remix
[54:14] 13. deadmau5 vs Lane 8 - Not Exactly (Rinzen Remix) x Diamonds
[58:46] 14. Dusky - Bindweed` };
const set = { id: 'yr8bWnnkoDA', title: 'Marsh | Anjunadeep Open Air: London 2025', art: 'open-air-london', seconds: 4803 };
// Lines that say what they do: real lyrics belong to whoever wrote them.
const words = ['Lyrics move with the song', 'and light up line by line,', 'the one you’re on burning bright,', 'the rest of the verse', 'waiting in the dim.', 'Click a line to go to it,', 'or scroll to read ahead'];
const lyrics = Array.from({ length: 58 }, (_, i) => `[0${Math.floor((i * 4.5) / 60)}:${((i * 4.5) % 60).toFixed(2).padStart(5, '0')}] ${words[i % words.length]}`).join('\n');

// MARK: In YouTube Music's words

const text = (...runs) => ({ runs: runs.map((r) => (typeof r === 'string' ? { text: r } : r)) });
const opens = (id, type) => ({ browseEndpoint: { browseId: id, browseEndpointContextSupportedConfigs: { browseEndpointContextMusicConfig: { pageType: `MUSIC_PAGE_TYPE_${type}` } } } });
const link = (name, id, type) => ({ text: name, navigationEndpoint: opens(id, type) });
const artistID = (name) => `UCdemo-${name.toLowerCase().replace(/\W+/g, '-')}`;
const url = (art, w, h = w) => `https://lh3.googleusercontent.com/${art}=w${w}-h${h}`;
const picture = (art, sizes = [[60, 60], [120, 120], [226, 226], [544, 544]]) => ({ musicThumbnailRenderer: { thumbnail: { thumbnails: sizes.map(([width, height]) => ({ url: url(art, width, height), width, height })) } } });
const wide = (id) => picture(`ep/${id}`, [[400, 225], [800, 450]]);
const column = (runs) => ({ musicResponsiveListItemFlexColumnRenderer: { text: runs } });
const plays = (id, kind = 'ATV') => ({ watchEndpoint: { videoId: id, watchEndpointMusicSupportedConfigs: { watchEndpointMusicConfig: { musicVideoType: `MUSIC_VIDEO_TYPE_${kind}` } } } });
const row = (s, n) => ({ musicResponsiveListItemRenderer: {
  flexColumns: [column(text({ text: s.title, navigationEndpoint: plays(s.id) })), column(text(link(s.artist, artistID(s.artist), 'ARTIST'))), column(text(link(s.album.title, s.album.id, 'ALBUM')))],
  fixedColumns: s.length ? [{ musicResponsiveListItemFixedColumnRenderer: { text: text(s.length) } }] : [],
  playlistItemData: { videoId: s.id, playlistSetVideoId: `entry-${n}` }, thumbnail: picture(s.art) } });
const card = (id, title, subtitle, art, type) => ({ musicTwoRowItemRenderer: { title: text(link(title, id, type)), subtitle: text(subtitle), navigationEndpoint: opens(id, type), thumbnailRenderer: picture(art) } });
const mine = (list) => { const c = card(`VL${list.id}`, list.name, `Alex • ${list.songs.length} songs`, list.art, 'PLAYLIST'); c.musicTwoRowItemRenderer.menu = { menuRenderer: { items: [{ menuNavigationItemRenderer: { navigationEndpoint: { playlistEditorEndpoint: { playlistId: list.id } } } }] } }; return c; };
const albumCard = (art, kind = 'Album • ') => card(albums[art].id, albums[art].title, `${kind}${albums[art].artist}`, art, 'ALBUM');
const video = (id, title, by) => ({ musicTwoRowItemRenderer: { title: text({ text: title, navigationEndpoint: plays(id, 'OMV') }), subtitle: text(by), navigationEndpoint: plays(id, 'OMV'), thumbnailRenderer: wide(id), aspectRatio: 'MUSIC_TWO_ROW_ITEM_THUMBNAIL_ASPECT_RATIO_RECTANGLE_16_9' } });
const shelf = (title, contents) => ({ musicCarouselShelfRenderer: { header: { musicCarouselShelfBasicHeaderRenderer: { title: typeof title === 'string' ? text(title) : title } }, contents } });
const page = (list, header) => ({ contents: { singleColumnBrowseResultsRenderer: { tabs: [{ tabRenderer: { content: { sectionListRenderer: list } } }] } }, ...(header && { header }) });
const find = (o, key) => { if (!o || typeof o !== 'object') return undefined; if (key in o) return o[key]; for (const v of Object.values(o)) { const x = find(v, key); if (x) return x; } return undefined; };

function home() {
  const mix = (id, name, art) => card(`VLRDTMAK5uy_${id}`, name, 'Marsh, Ben Böhmer, RÜFÜS DU SOL and more', art, 'PLAYLIST');
  return page({ header: find(recorded('home'), 'sectionListRenderer').header, contents: [
    shelf('Quick picks', songs.slice(0, 12).map(row)),
    shelf('Mixed for you', [mix('super', 'My Supermix', 'lailonie'), mix('discover', 'Discover Mix', 'last-goodbye'), mix('new', 'New Release Mix', 'home'), mix('replay', 'Replay Mix', 'surrender'), mix('one', 'My Mix 1', 'solace')]),
    shelf('Listen again', ['breathing', 'slow-rush', 'solace', 'harrys-house', 'last-goodbye', 'lailonie', 'fine-line', 'bloom'].map((a) => albumCard(a))),
    shelf('Albums for you', ['actual-life', 'harry-styles', 'bloom', 'fine-line', 'lailonie', 'surrender', 'home'].map((a) => albumCard(a))),
  ] });
}

function playlist(list) {
  const answer = recorded('own_playlist'), columns = answer.contents.twoColumnBrowseResultsRenderer;
  const own = find(columns.tabs, 'musicEditablePlaylistDetailHeaderRenderer'), head = own.header.musicResponsiveHeaderRenderer, edit = own.editHeader.musicPlaylistEditHeaderRenderer;
  own.playlistId = edit.playlistId = list.id;
  head.title = edit.title = text(list.name);
  if (list.about) { edit.description = text(list.about); head.description = { musicDescriptionShelfRenderer: { description: text(list.about) } }; }
  head.thumbnail = picture(list.art);
  head.facepile.avatarStackViewModel.text.content = 'Alex';
  const minutes = Math.round(list.songs.reduce((n, s) => n + s.length.split(':').reduce((m, x) => m * 60 + +x, 0), 0) / 60);
  head.secondSubtitle = text(`${list.songs.length} tracks`, ' • ', `${minutes >= 60 ? '1 hour, ' : ''}${minutes % 60} minutes`);
  const rows = columns.secondaryContents.sectionListRenderer.contents[0].musicPlaylistShelfRenderer;
  rows.playlistId = list.id;
  rows.contents = list.songs.map(row);
  return answer;
}

/** A page's own header, from a recorded one, with someone else's name and pictures. */
function header(answer, who, banner, count) {
  const head = answer.header.musicImmersiveHeaderRenderer ?? answer.header.musicVisualHeaderRenderer;
  head.title = text(who.name);
  if (head.description) head.description = text('');
  if (head.monthlyListenerCount) head.monthlyListenerCount = text(count.monthly ?? '');
  const subscribe = head.subscriptionButton?.subscribeButtonRenderer;
  if (subscribe) { subscribe.subscriberCountText = subscribe.longSubscriberCountText = subscribe.shortSubscriberCountText = text(count.subscribers); subscribe.subscribed = false; subscribe.channelId = who.id; }
  head.thumbnail = picture(banner, [[540, 225], [1600, 667]]);
  if (head.foregroundThumbnail) head.foregroundThumbnail = picture(who.art);
  return answer.header;
}

function artist() {
  const by = { title: '', id: linkinPark.id }, top = [['In the End', 'lp-in-the-end', 'Hybrid Theory'], ['Numb', 'lp-numb', 'Meteora'], ['Somewhere I Belong', 'lp-somewhere-i-belong', 'Meteora'], ['What I’ve Done', 'lp-what-ive-done', 'Minutes to Midnight'], ['Faint', 'lp-faint', 'Meteora']];
  const rows = top.map(([title, art, album], n) => row({ id: `demo-lp-${n}`, title, art, artist: linkinPark.name, album: { ...by, title: album } }, n));
  const all = text(link('Top songs', 'VLOLAK5uy_demo', 'PLAYLIST'));
  return page({ contents: [
    { musicShelfRenderer: { title: all, contents: rows, bottomText: text('Show all'), bottomEndpoint: opens('VLOLAK5uy_demo', 'PLAYLIST') } },
    shelf(text(link('Videos', 'VLOLAK5uy_videos', 'PLAYLIST')), [['moBfszFIlZU', 'Casualty [Live in São Paulo] (Official Visualizer) - Linkin Park', '1.9M views'], ['5qJ4lBwxSHs', 'Break Collapse/Interlude - Unshatter Film Soundtrack (Live in São Paulo)', '2.4M views'], ['eVTXPUF4Oz4', 'In the End', '2.1B views'], ['kXYiU_JCYtU', 'Numb', '2.5B views'], ['zsCD5XCu6CM', 'Somewhere I Belong', '408M views']].map(([id, title, views]) => video(id, title, `Linkin Park • ${views}`))),
  ] }, header(recorded('artist'), linkinPark, 'linkin-park-banner', { monthly: '191M monthly audience', subscribers: '25.6M' }));
}

const episode = (e, style) => ({ musicMultiRowListItemRenderer: {
  displayStyle: `MUSIC_MULTI_ROW_LIST_ITEM_DISPLAY_STYLE_${style}`, onTap: { watchEndpoint: { videoId: e.id } }, thumbnail: wide(e.id), subtitle: text(e.views, ' • ', e.when ?? 'Dec 9'),
  playbackProgress: { musicPlaybackProgressRenderer: { durationText: text(' • ', e.length), playbackProgressText: text(' • ', e.length) } },
  title: text(link(e.title, `MPED${e.id}`, 'NON_MUSIC_AUDIO_TRACK_PAGE')) } });

function channel() {
  const latest = [['christmas lofi 🎄 8 hours of cozy holiday music', 'suoo5_h3KWU', '567K views', 'Dec 21'], ['a rainy night 🌧️ lofi rain for deep focus', 'nx32Ue0AAA0', '702K views', 'Nov 19']].map(([title, id, views, when]) => episode({ title, id, views, when, length: '8 hr' }, 'EXPANDED'));
  const clips = [['svrhLWphSo4', 'until i lose my hearing.'], ['Eh5eUKfL3HA', 'after'], ['ux2P_nU8aD0', 'bridge to my heart'], ['hjeC2lbckoE', 'the songbird and the bookworm']].map(([id, title]) => video(id, `Powfu x Lofi Girl - ${title}`, 'Lofi Girl'));
  return page({ contents: [shelf('Latest episodes', latest), shelf('Videos', clips)] }, header(recorded('channel'), lofiGirl, 'lofi-girl-banner', { subscribers: '15.6M' }));
}

function podcast() {
  const answer = recorded('podcast'), head = find(answer, 'musicResponsiveHeaderRenderer');
  head.thumbnail = picture(anjunadeep.art);
  head.straplineThumbnail = picture(anjunadeep.art);
  head.straplineTextOne = text(link(anjunadeep.name, anjunadeep.id, 'USER_CHANNEL'));
  find(answer, 'musicShelfRenderer').contents = episodes.map((e) => episode(e, 'DETAILED'));
  return answer;
}

function suggestions(typed) {
  const suggest = (rest) => ({ searchSuggestionRenderer: { suggestion: text({ text: typed, bold: true }, rest), icon: { iconType: 'SEARCH' }, navigationEndpoint: { searchEndpoint: { query: typed + rest } } } });
  const hit = (id, title, subtitle, art, type) => ({ musicResponsiveListItemRenderer: { flexColumns: [column(text(title)), column(text(subtitle))], navigationEndpoint: opens(id, type), thumbnail: picture(art) } });
  return { contents: [['sh', 'sh home', 'sh lailonie'].map(suggest), [hit(artistID('Marsh'), 'Marsh', '1.46M monthly audience', 'lailonie', 'ARTIST'), hit(albums.home.id, 'Home', 'Album • Marsh', 'home', 'ALBUM'), hit(albums.lailonie.id, 'Lailonie', 'Album • Marsh', 'lailonie', 'ALBUM')]].map((contents) => ({ searchSuggestionsSectionRenderer: { contents } })) };
}

// Four and a half minutes of silence, laid out as YouTube's Opus files are (their index before the sound), and ten
// seconds of it for the live stream.
const silence = (...how) => execFileSync('ffmpeg', ['-v', 'error', '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', ...how, 'pipe:1'], { maxBuffer: 1 << 26 });
const file = `${process.env.TMPDIR ?? '/tmp/'}ytms-demo-silence.webm`;
execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-t', '272', '-c:a', 'libopus', '-b:a', '64k', '-cluster_time_limit', '10000', '-cues_to_front', '1', file]);
const audio = readFileSync(file), segment = silence('-t', '10', '-c:a', 'aac', '-f', 'mpegts');
// Ten seconds of the watched set, over and over: a still, in a playlist that says it moves (Video.swift's isMoving).
const watched = silence('-loop', '1', '-framerate', '25', '-i', here(`../../src/assets/art/${gorge.art}.jpg`), '-t', '10', '-c:v', 'libx264', '-crf', '12', '-tune', 'stillimage', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-f', 'mpegts');

function player(id, port) {
  if (id === live.id) return { playabilityStatus: { status: 'OK' }, videoDetails: { videoId: id, isLive: true, isLiveContent: true, title: live.title, author: live.artist }, streamingData: { hlsManifestUrl: `http://127.0.0.1:${port}/live.m3u8` } };
  if (id === gorge.id) return { playabilityStatus: { status: 'OK' }, videoDetails: { videoId: id, lengthSeconds: `${gorge.seconds}`, title: gorge.title, author: gorge.artist, shortDescription: gorge.tracks }, streamingData: { hlsManifestUrl: `http://127.0.0.1:${port}/set.m3u8` } };
  const index = audio.indexOf(Buffer.from([0x1f, 0x43, 0xb6, 0x75])), length = id === set.id ? set.seconds : 272;
  return { playabilityStatus: { status: 'OK' },
    videoDetails: { videoId: id, lengthSeconds: `${length}`, ...(id === set.id && { title: set.title, author: 'Anjunadeep', thumbnail: { thumbnails: [{ url: url(set.art, 400, 225), width: 400, height: 225 }] } }) },
    streamingData: { adaptiveFormats: [{ itag: 251, mimeType: 'audio/webm; codecs="opus"', bitrate: 64000, url: `https://demo.googlevideo.com/videoplayback?itag=251&docid=${id}`, contentLength: `${audio.length}`, approxDurationMs: '272000', indexRange: { start: '0', end: `${index - 1}` } }] } };
}

function browse(id) {
  const own = playlists.find((l) => `VL${l.id}` === id);
  if (own) return playlist(own);
  switch (id) {
    case 'FEmusic_home': return home();
    case 'FEmusic_liked_playlists': return page({ contents: [{ gridRenderer: { items: playlists.map(mine) } }] });
    case 'FEmusic_liked_albums': return page({ contents: [{ gridRenderer: { items: Object.keys(albums).map((a) => albumCard(a)) } }] });
    case 'FEmusic_liked_videos': return page({ contents: [{ musicShelfRenderer: { contents: songs.map(row) } }] });
    case 'VLLM': return { contents: { twoColumnBrowseResultsRenderer: { secondaryContents: { sectionListRenderer: { contents: [{ musicPlaylistShelfRenderer: { contents: songs.map(row) } }] } } } } };
    case linkinPark.id: return artist();
    case lofiGirl.id: return channel();
    case 'MPSPdemo': return podcast();
    default: return {};
  }
}

// MARK: Answering

async function cover(address) {
  const [, name, w, h] = address.match(/googleusercontent\.com\/([^=?]+)=?w?(\d+)?-?h?(\d+)?/) ?? [, `ep/${address.match(/\/vi\/([\w-]+)/)?.[1]}`];
  const file = (n) => here(`../../src/assets/art/${n}.jpg`), width = +(w ?? 480), height = +(h ?? w ?? 270);
  const list = playlists.find((l) => l.art === name);
  if (list) {
    const four = [...new Set(list.songs.map((s) => s.art))].slice(0, 4);
    const tiles = await Promise.all(four.map((n) => sharp(file(n)).resize(272, 272).toBuffer()));
    const all = await sharp({ create: { width: 544, height: 544, channels: 3, background: '#000' } }).composite(tiles.map((input, i) => ({ input, left: (i % 2) * 272, top: (i >> 1) * 272 }))).png().toBuffer();
    return sharp(all).resize(width, height).png().toBuffer();
  }
  // A song with a video of its own in place of a cover.
  const known = existsSync(file(name)) ? name : name === `ep/${set.id}` ? set.art : name === `ep/${live.id}` ? live.art : undefined;
  return known && sharp(file(known)).resize(width, height, { fit: 'cover' }).png().toBuffer();
}

export const serve = () => new Promise((ready) => {
  const server = createServer(async (request, response) => {
    const chunks = [];
    for await (const chunk of request) chunks.push(chunk);
    const { port } = server.address(), sent = Buffer.concat(chunks);
    const send = (status, type, body, more = {}) => response.writeHead(status, { 'Content-Type': type, 'Content-Length': body.length, ...more }).end(body);
    const json = (o) => send(200, 'application/json', Buffer.from(JSON.stringify(o)));
    if (request.url === '/live.ts') return send(200, 'video/mp2t', segment);
    if (request.url === '/live.m3u8') {
      const now = Math.floor(Date.now() / 10000);
      return send(200, 'application/vnd.apple.mpegurl', Buffer.from(`#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:10\n#EXT-X-MEDIA-SEQUENCE:${now}\n#EXT-X-DISCONTINUITY-SEQUENCE:${now}\n${'#EXT-X-DISCONTINUITY\n#EXTINF:10,\nlive.ts\n'.repeat(6)}`));
    }
    if (request.url === '/set.ts') return send(200, 'video/mp2t', watched);
    if (request.url === '/set.m3u8') return send(200, 'application/vnd.apple.mpegurl', Buffer.from('#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=4700000,RESOLUTION=1920x1080,CODECS="avc1.640028,mp4a.40.2"\nset-1080.m3u8\n'));
    if (request.url === '/set-1080.m3u8') return send(200, 'application/vnd.apple.mpegurl', Buffer.from(`#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:10\n#EXT-X-PLAYLIST-TYPE:VOD\n${'#EXT-X-DISCONTINUITY\n#EXTINF:10,\nset.ts\n'.repeat(gorge.seconds / 10)}#EXT-X-ENDLIST\n`));
    const to = new URL(request.headers['x-url'] ?? 'https://nowhere.invalid/');
    if (/(googleusercontent|ytimg|ggpht)\.com$/.test(to.host)) {
      const image = await cover(to.href);
      return image ? send(200, 'image/png', image) : send(404, 'text/plain', Buffer.from(''));
    }
    if (to.pathname === '/videoplayback') {
      const [, from, end] = request.headers.range?.match(/bytes=(\d+)-(\d*)/) ?? [];
      if (from === undefined) return send(200, 'audio/webm', audio);
      const last = Math.min(end ? +end : Infinity, audio.length - 1);
      return send(206, 'audio/webm', audio.subarray(+from, last + 1), { 'Content-Range': `bytes ${from}-${last}/${audio.length}` });
    }
    if (to.host === 'lrclib.net') return json({ syncedLyrics: lyrics, plainLyrics: null });
    if (to.host === 'music.youtube.com' && to.pathname === '/') return send(200, 'text/html', Buffer.from('{"VISITOR_DATA":"demo","INNERTUBE_CLIENT_VERSION":"1.0"}'));
    const endpoint = to.pathname.replace('/youtubei/v1/', '');
    let ask = {};
    try { ask = JSON.parse(sent); } catch { /* not every request has a body */ }
    switch (endpoint) {
      case 'browse': return json(browse(ask.browseId));
      case 'player': return json(player(ask.videoId, port));
      // What a link to a video points to; for anything else no radio, comments or related songs.
      case 'next': return json(ask.videoId === set.id && ask.isAudioOnly ? { contents: { singleColumnMusicWatchNextResultsRenderer: { tabbedRenderer: { watchNextTabbedResultsRenderer: { tabs: [{ tabRenderer: { content: { musicQueueRenderer: { content: { playlistPanelRenderer: { contents: [{ playlistPanelVideoRenderer: { videoId: set.id, title: text(set.title), longBylineText: text(link(anjunadeep.name, anjunadeep.id, 'USER_CHANNEL')), lengthText: text('1:20:03'), thumbnail: find(picture(set.art, [[400, 225]]), 'thumbnail'), navigationEndpoint: plays(set.id, 'UGC') } }] } } } } } }] } } } } } : {});
      case 'playlist/get_add_to_playlist': return json({ contents: playlists.map((l) => ({ playlistAddToOptionRenderer: { playlistId: l.id, containsSelectedVideos: ask.videoIds.every((id) => l.songs.some((s) => s.id === id)) ? 'ALL' : 'NONE' } })) });
      case 'music/get_search_suggestions': return json(suggestions(ask.input));
      case 'account/account_menu': return json({ activeAccountHeaderRenderer: { accountName: text('Alex'), channelHandle: text('@alex') } });
      default: return to.pathname.startsWith('/youtubei/') ? json({ status: 'STATUS_SUCCEEDED' }) : send(404, 'application/json', Buffer.from('{}'));
    }
  });
  server.listen(0, '127.0.0.1', () => ready(server));
});

// MARK: What the app has saved: Up Next, the place in the song, Recently played, searches

/** As SQL for ytms.sqlite, for the account `serve` signs in. */
export function saved(account, { upload } = {}) {
  const seconds = (s) => s.length.split(':').reduce((m, x) => m * 60 + +x, 0);
  const pictures = (art) => [120, 226, 544].map((n) => ({ url: url(art, n), width: n, height: n }));
  const by = (s) => [{ name: s.artist, browseID: artistID(s.artist) }];
  const queued = (s) => ({ videoID: s.id, title: s.title, artist: s.artist, artists: by(s), artistID: artistID(s.artist), albumID: s.album.id, album: s.album.title, artworkURL: url(s.art, 120), duration: seconds(s), isVideo: false, isAutoplay: false });
  const track = (title) => { const s = song(title); return [s.id, { track: { _0: { videoID: s.id, title, artists: by(s), album: { name: s.album.title, browseID: s.album.id }, duration: seconds(s), thumbnails: pictures(s.art), isExplicit: false, isVideo: false } } }]; };
  const list = (n) => { const l = playlists[n]; return [`VL${l.id}`, { playlist: { _0: { browseID: `VL${l.id}`, title: l.name, subtitle: `Playlist • ${l.songs.length} songs`, thumbnails: pictures(l.art), isEditable: true } } }]; };
  const only = upload && { videoID: upload.id, title: upload.title, artist: upload.artist, artists: [{ name: upload.artist }], artworkURL: url(upload.art, 400, 225), duration: upload.seconds, isVideo: true, isAutoplay: false };
  const recent = [track('Home'), track('Next to Me'), list(0), [linkinPark.id, { artist: { _0: { browseID: linkinPark.id, name: linkinPark.name, subtitle: 'Artist', thumbnails: pictures(linkinPark.art) } } }], track('Wide Awake'), track('Borderline'), list(1), track('As It Was'), track('Florence'), list(2)];
  const quote = (v) => `'${(typeof v === 'string' ? v : JSON.stringify(v)).replaceAll("'", "''")}'`;
  return [
    'DELETE FROM queue; DELETE FROM playback; DELETE FROM recently_played; DELETE FROM recent_search;',
    ...(only ? [`INSERT INTO queue VALUES (0, ${quote(only)});`] : []),
    ...(only ? [] : ['Home', 'Next to Me', 'On My Knees', 'As It Was', 'Florence', 'New Sky', 'Borderline', 'Wide Awake', 'Black Hole', 'Innerbloom', 'Breathing', 'Underwater']).map((t, n) => `INSERT INTO queue VALUES (${n}, ${quote(queued(song(t)))});`),
    `INSERT INTO playback VALUES (1, 0, ${only ? upload.at ?? 0 : 103}, ${only ? 'NULL' : "'Night Drive'"});`,
    ...recent.reverse().map(([id, item]) => `INSERT INTO recently_played VALUES (${quote(account)}, ${quote(id)}, ${quote(item)});`),
    ...['fred again actual life', 'ben böhmer breathing'].map((q) => `INSERT INTO recent_search VALUES (${quote(account)}, ${quote(q)});`),
  ].join('\n');
}
