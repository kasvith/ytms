// Where the phone's close-up of the window looks (PhoneStage.astro). Sizes are the app's points: a 358 × 330 frame over the
// 1280 × 800 window in the hero's pictures.
export const players = ['toolbar', 'bar', 'sidebar'] as const;
const frame = { w: 358, h: 330 };
export const win = { w: 1280, h: 800 };
/** For each player, the point of the window in the middle of the frame, and the scale. */
const views = [{ x: 761, y: 205, s: 0.8 }, { x: 534, y: 552, s: 0.66 }, { x: 205, y: 606, s: 0.86 }];

/** The window's [x, y, scale] at p: 0 to 2 for the three players, anything between while it moves. */
export function camera(p: number) {
  const i = Math.min(1, Math.floor(p)), f = p - i, a = views[i], b = views[i + 1];
  const mix = (from: number, to: number) => from + (to - from) * f;
  // It pulls back a little on the way, so you see it is one window.
  const s = mix(a.s, b.s) * (1 - 0.2 * Math.sin(Math.PI * f));
  return [frame.w / 2 - mix(a.x, b.x) * s, frame.h / 2 - mix(a.y, b.y) * s, s];
}
