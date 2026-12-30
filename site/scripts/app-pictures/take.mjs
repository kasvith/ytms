// Takes the site's pictures of ytms (src/assets/app/): the real app, built for the end-to-end tests, on a made-up
// account (demo.mjs), light and dark. It stays behind every other window and never takes the keyboard or the pointer.
// Needs macOS 26, a Retina display, ffmpeg, and Accessibility and Screen Recording for the terminal.
//   ./scripts/package.sh --e2e && node site/scripts/app-pictures/take.mjs [name…]
import { execFile, execFileSync, spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import sharp from 'sharp';
import { gorge, live, saved, serve } from './demo.mjs';

const here = dirname(fileURLToPath(import.meta.url)), root = join(here, '../../..'), out = join(here, '../../src/assets/app');
const app = join(root, 'dist/ytms-e2e.app'), only = process.argv.slice(2);
if (!existsSync(app)) throw new Error('Run ./scripts/package.sh --e2e first.');
const work = mkdtempSync(join(tmpdir(), 'ytms-pictures-')), home = join(work, 'home'), tool = join(work, 'window');
mkdirSync(home);
mkdirSync(out, { recursive: true });
execFileSync('swiftc', ['-O', join(here, 'window.swift'), '-o', tool]);
const server = await serve(), run = promisify(execFile), window = (...words) => run(tool, words.map(String));
const wait = (seconds) => new Promise((done) => setTimeout(done, seconds * 1000));
const running = () => run('pgrep', ['-f', `${app}/Contents/MacOS`]).then(() => true, () => false);

/** The debug build's own way in (Sources/ytms/Dev/DevHarness.swift). */
async function ask(name, args = {}) {
  const answer = await fetch('http://127.0.0.1:47812/mcp', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name, arguments: args } }) });
  return (await answer.json()).result;
}
const ui = async (args, seconds = 1.2) => { await ask('ui', args); await wait(seconds); };

async function quit() {
  await run('pkill', ['-f', `${app}/Contents/MacOS`]).catch(() => {});
  while (await running()) await wait(0.1);
}

async function launch(settings, seed = {}) {
  await quit();
  const database = join(home, 'Library/Application Support/ytms/ytms.sqlite');
  if (existsSync(database)) execFileSync('sqlite3', [database], { input: saved(createHash('sha256').update('@alex').digest('hex').slice(0, 16), seed) });
  const asked = { AppleLanguages: '(en)', AppleShowScrollBars: 'WhenScrolling', NSAppSleepDisabled: 'YES', ApplePersistenceIgnoreState: 'YES', ...settings };
  execFileSync('open', ['-n', '-g', app, '--env', `CFFIXED_USER_HOME=${home}`, '--env', 'YTMS_PICTURES=1', '--env', `YTMS_E2E=http://127.0.0.1:${server.address().port}`, '--args', ...Object.entries(asked).flatMap(([k, v]) => [`-${k}`, v])]);
  for (let i = 0; i < 100; i++) { if (await ask('app_state').then(() => true, () => false)) break; await wait(0.1); }
  await wait(1);
}

const taken = [];
const keep = (png, name) => taken.push(sharp(png).webp({ quality: 90, alphaQuality: 100, effort: 5 }).toFile(join(out, `${name}.webp`)));
/** The window called `title`, or the biggest, with what hangs from it. */
async function shoot(name, title) {
  const png = join(work, `${name}.png`);
  await window('shot', png, ...(title ? [title] : []));
  keep(png, name);
}

/** The desktop widgets' own views, with what ytms has just written for them: the same light and dark. */
async function widgets() {
  const views = ['NowPlayingView', 'WidgetParts'].map((name) => {
    const file = join(work, `${name}.swift`);   // all one module here
    writeFileSync(file, readFileSync(join(root, `Sources/ytmsWidgets/${name}.swift`), 'utf8').replace('import WidgetShared\n', ''));
    return file;
  });
  const shared = readdirSync(join(root, 'Sources/WidgetShared')).map((name) => join(root, 'Sources/WidgetShared', name));
  await run('swiftc', ['-D', 'DEBUG', '-parse-as-library', '-swift-version', '6', join(here, 'widgets.swift'), ...views, ...shared, '-o', join(work, 'widgets')]);
  await run(join(work, 'widgets'), [work], { env: { ...process.env, CFFIXED_USER_HOME: home } });
  for (const size of ['small', 'medium', 'large']) keep(join(work, `widget-${size}.png`), `widget-${size}`);
}

const wanted = (name) => !only.length || only.includes(name);
const small = [1000, 640], big = [1180, 755];

/** What each launch is for: its settings, and its pictures, each with how to get there. */
const sets = [
  { settings: {}, pictures: {
    'home-toolbar-glass': async () => { await window('place', 1280, 800); await wait(0.8); },
    'up-next': async () => { await window('place', ...big); await ui({ page: 'VLPLnight', upNext: true }, 1.8); },
    lyrics: async () => { await window('place', ...big); await ui({ upNext: false, nowPlaying: true, tab: 'lyrics' }, 2.5); },
    artist: async () => { await ui({ nowPlaying: false }, 0.8); await window('place', ...big); await ui({ page: 'UCdemo-linkin-park' }, 1.8); },
    channel: async () => { await window('place', ...big); await ui({ page: 'UCdemo-lofi-girl' }, 1.8); },
    podcast: async () => { await window('place', ...big); await ui({ page: 'MPSPdemo' }, 1.8); },
    save: async () => { await window('place', ...small); await ui({ page: 'liked' }); await window('press', 'Save to Playlist'); await wait(1.4); },
    'save-many': async () => { await window('press', 'Save to Playlist').catch(() => {}); await window('place', ...small); await ui({ page: 'liked' }); await ui({ click: [450, 357] }, 0.6); await ui({ click: [450, 449], with: ['shift'] }, 0.6); },
    'playlist-details': async () => { await window('place', ...big); await ui({ page: 'VLPLnight' }); await window('press', 'Edit Details'); await wait(1.4); },
    playlist: async () => { await window('place', ...big); await ui({ page: 'VLPLnight' }); await ui({ click: [500, 403] }, 0.6); await ui({ click: [500, 449], with: ['shift'] }, 0.6); },
    search: async () => { await window('place', ...small); await ui({ page: 'home' }); await ui({ type: 'mar' }, 2.2); },
    link: async () => { await window('place', ...small); await ui({ page: 'home' }); await window('press', 'Clear Search').catch(() => {}); await wait(0.4); await ui({ type: 'https://youtu.be/yr8bWnnkoDA?t=2832' }, 2.2); },
  } },
  ...['toolbar', 'bar', 'sidebar'].flatMap((style) => ['glass', 'solid'].map((look) => ({ style, look })))
    .filter(({ style, look }) => style !== 'toolbar' || look !== 'glass')
    .map(({ style, look }) => ({ settings: { playerStyle: style, liquidGlass: look === 'glass' ? 'YES' : 'NO' }, pictures: {
      [`home-${style}-${look}`]: async () => { await window('place', 1280, 800); await wait(0.8); },
    } })),
  ...['cover', 'coverWithPanel', 'strip'].map((form) => ({ settings: { miniPlayerForm: form, miniPlayerOpen: 'YES' }, title: 'Mini Player', pictures: {
    [`mini-${form.toLowerCase()}`]: async () => { await window('place', 0, 0, 'Mini Player'); await wait(1); },
  } })),
  ...['toolbar', 'bar', 'sidebar'].map((style) => ({ settings: { playerStyle: style }, seed: { upload: live }, pictures: {
    [`live-${style}`]: async () => { await window('place', ...big); await wait(0.8); },
  } })),
  // No Video to press means there's none, only its cover: it loads while the window can be seen (window.swift's place).
  ...Object.entries({ video: { nowPlayingShowsPanel: 'NO' }, chapters: { nowPlayingTab: 'chapters' } }).map(([name, settings]) => ({ settings: { showsVideo: 'YES', ...settings }, seed: { upload: gorge }, pictures: {
    [name]: async () => { await window('place', ...big); await ui({ nowPlaying: true }); await window('press', 'Video'); await wait(3); },
  } })),
  { settings: {}, title: 'Menu Bar', pictures: { 'menu-bar': async () => { await window('place', 1280, 800); await ui({ page: 'liked', menuBar: true }); await window('place', 0, 0, 'Menu Bar'); await wait(0.6); } } },
];

try {
  await launch({});   // once, for the database to be there
  for (const appearance of ['dark', 'light']) {
    for (const { settings, seed, title, pictures } of sets) {
      const names = Object.keys(pictures).filter(wanted);
      if (!names.length) continue;
      await launch({ appearance, ...settings }, seed);
      await ask('control', { action: 'toggle' });
      await ask('control', { action: 'volume', level: 0.7 });
      for (const name of names) {
        try {
          await pictures[name]();
          await shoot(`${name}-${appearance}`, title);
        } catch (error) {   // the others are still worth having
          process.exitCode = 1;
          console.error(`${name}-${appearance}: ${error.stderr || error}`);
        }
      }
      if (names.includes('home-toolbar-glass') && appearance === 'dark') await widgets();
    }
  }
  await Promise.all(taken);
} finally {
  await quit();
  server.close();
  rmSync(work, { recursive: true });
}
console.log(`${taken.length} pictures in ${out}`);
