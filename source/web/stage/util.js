// Time, easing and randomness for the stage's animation.
export const clamp = (x, low = 0, high = 1) => Math.min(high, Math.max(low, x));
export const mix = (a, b, t) => a + (b - a) * t;
export const random = (low = 0, high = 1) => low + Math.random() * (high - low);
export const ease = {
  linear: (t) => t,
  in: (t) => t * t * t,
  out: (t) => 1 - (1 - t) ** 3,
  both: (t) => (t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2),
  back: (t) => 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2,
};

// Called every frame with the seconds since the last, until it returns false.
const running = new Set();
export function everyFrame(step) {
  running.add(step);
  return () => running.delete(step);
}
// The match is played this much faster than written.
export const pace = { rate: 1 };
export function tick(seconds) {
  for (const step of [...running]) if (running.has(step) && step(seconds) === false) running.delete(step);
}

// Calls `step` with the eased progress from 0 to 1 over this many seconds,
// resolving at the end.
export const tween = (seconds, step, curve = ease.both) =>
  new Promise((resolve) => {
    let spent = 0;
    everyFrame((delta) => {
      spent += delta * pace.rate;
      const t = clamp(spent / seconds);
      step(curve(t), t);
      if (t < 1) return true;
      resolve();
      return false;
    });
  });
export const wait = (seconds) => tween(seconds, () => {});

// A stable number from text, for what must look the same each time.
export function hash(text) {
  let h = 2166136261;
  for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 16777619);
  return h >>> 0;
}
// A stream of stable numbers from 0 to 1.
export function seeded(text) {
  let state = hash(text);
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// An element with a class and what it holds.
export function element(tag, name, ...content) {
  const made = document.createElement(tag);
  if (name) made.className = name;
  made.append(...content);
  return made;
}
