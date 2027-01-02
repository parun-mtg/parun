// The stage's sounds, each made as it is played: no recordings to download.
import { random } from "./util.js";

let context = null;
let out = null;
let reverb = null;
let hiss = null;
let muted = localStorage.getItem("parun-stage-muted") === "yes";

// A browser lets a page sound only once it is touched.
function awake() {
  if (!context) {
    context = new AudioContext();
    out = context.createGain();
    out.gain.value = muted ? 0 : 0.5;
    const squeeze = context.createDynamicsCompressor();
    out.connect(squeeze).connect(context.destination);
    const length = context.sampleRate * 2.4;
    const room = context.createBuffer(2, length, context.sampleRate);
    for (const side of [0, 1]) {
      const data = room.getChannelData(side);
      for (let i = 0; i < length; i++) data[i] = random(-1, 1) * (1 - i / length) ** 3;
    }
    reverb = context.createConvolver();
    reverb.buffer = room;
    const wet = context.createGain();
    wet.gain.value = 0.28;
    reverb.connect(wet).connect(out);
    hiss = context.createBuffer(1, context.sampleRate, context.sampleRate);
    const data = hiss.getChannelData(0);
    for (let i = 0; i < data.length; i++) data[i] = random(-1, 1);
    drone();
  }
  if (context.state === "suspended") context.resume();
}
addEventListener("pointerdown", awake);

export const isMuted = () => muted;
export function mute(on) {
  muted = on;
  localStorage.setItem("parun-stage-muted", on ? "yes" : "no");
  out?.gain.linearRampToValueAtTime(on ? 0 : 0.5, context.currentTime + 0.2);
}

function shaped(peak, attack, decay, at = 0) {
  const gain = context.createGain();
  const now = context.currentTime + at;
  gain.gain.setValueAtTime(0.0001, now);
  gain.gain.exponentialRampToValueAtTime(peak, now + attack);
  gain.gain.exponentialRampToValueAtTime(0.0001, now + attack + decay);
  gain.connect(out);
  gain.connect(reverb);
  return gain;
}
function tone(from, to, { type = "sine", peak = 0.3, attack = 0.005, decay = 0.3, at = 0 } = {}) {
  const wave = context.createOscillator();
  const now = context.currentTime + at;
  wave.type = type;
  wave.frequency.setValueAtTime(from, now);
  wave.frequency.exponentialRampToValueAtTime(to, now + attack + decay);
  wave.connect(shaped(peak, attack, decay, at));
  wave.start(now);
  wave.stop(now + attack + decay + 0.05);
}
function air(from, to, { peak = 0.25, attack = 0.02, decay = 0.25, q = 1, type = "bandpass", at = 0 } = {}) {
  const source = context.createBufferSource();
  const filter = context.createBiquadFilter();
  const now = context.currentTime + at;
  source.buffer = hiss;
  source.loop = true;
  filter.type = type;
  filter.Q.value = q;
  filter.frequency.setValueAtTime(from, now);
  filter.frequency.exponentialRampToValueAtTime(to, now + attack + decay);
  source.connect(filter).connect(shaped(peak, attack, decay, at));
  source.start(now, random(0, 0.8));
  source.stop(now + attack + decay + 0.05);
}
// A low chord that swells and ebbs under the whole match.
function drone() {
  for (const [i, pitch] of [55, 82.4, 110, 164.8].entries()) {
    const wave = context.createOscillator();
    const filter = context.createBiquadFilter();
    const gain = context.createGain();
    const swell = context.createOscillator();
    const depth = context.createGain();
    wave.type = i % 2 ? "triangle" : "sawtooth";
    wave.frequency.value = pitch;
    wave.detune.value = i * 4 - 6;
    filter.type = "lowpass";
    filter.frequency.value = 230;
    gain.gain.value = 0.022;
    swell.frequency.value = 0.04 + i * 0.017;
    depth.gain.value = 0.016;
    swell.connect(depth).connect(gain.gain);
    wave.connect(filter).connect(gain);
    gain.connect(out);
    gain.connect(reverb);
    wave.start();
    swell.start();
  }
}

const chord = (notes, options) => notes.forEach((note, i) => tone(note, note, { ...options, at: i * (options.gap ?? 0) }));
const sounds = {
  hover: () => tone(900, 1100, { peak: 0.02, decay: 0.05 }),
  click: () => tone(520, 760, { type: "triangle", peak: 0.12, decay: 0.08 }),
  draw: () => air(900, 3200, { peak: 0.14, decay: 0.16, q: 0.8 }),
  cast: () => {
    air(300, 2600, { peak: 0.2, attack: 0.18, decay: 0.35, q: 2 });
    chord([392, 587, 784], { type: "triangle", peak: 0.07, attack: 0.08, decay: 0.7, gap: 0.05 });
  },
  land: () => {
    tone(150, 44, { peak: 0.5, decay: 0.3 });
    air(700, 120, { type: "lowpass", peak: 0.35, attack: 0.004, decay: 0.3 });
  },
  slam: () => {
    tone(120, 30, { peak: 0.8, decay: 0.5 });
    air(1800, 90, { type: "lowpass", peak: 0.55, attack: 0.003, decay: 0.45 });
  },
  hit: () => {
    tone(210, 40, { type: "square", peak: 0.22, decay: 0.16 });
    tone(95, 32, { peak: 0.7, decay: 0.32 });
    air(3200, 240, { type: "lowpass", peak: 0.5, attack: 0.002, decay: 0.2 });
  },
  bolt: () => {
    air(500, 4200, { peak: 0.3, attack: 0.05, decay: 0.42, q: 1.6 });
    tone(260, 1200, { type: "sawtooth", peak: 0.05, decay: 0.4 });
  },
  boom: () => {
    tone(140, 28, { peak: 0.8, decay: 0.7 });
    air(2600, 110, { type: "lowpass", peak: 0.55, attack: 0.003, decay: 0.7 });
  },
  die: () => {
    air(4200, 320, { peak: 0.16, attack: 0.1, decay: 0.8, q: 0.7 });
    tone(330, 82, { type: "triangle", peak: 0.11, decay: 0.8 });
  },
  gain: () => chord([523, 659, 784, 1047], { peak: 0.09, decay: 0.6, gap: 0.06 }),
  counter: () => {
    tone(900, 120, { type: "sawtooth", peak: 0.14, decay: 0.4 });
    air(5000, 700, { peak: 0.25, attack: 0.01, decay: 0.4, q: 3 });
  },
  turn: () => chord([196, 294, 392, 588], { type: "triangle", peak: 0.13, attack: 0.02, decay: 1.3, gap: 0.07 }),
  victory: () => chord([262, 330, 392, 523, 659, 784, 1047], { type: "triangle", peak: 0.15, attack: 0.02, decay: 1.9, gap: 0.13 }),
  defeat: () => chord([220, 208, 175, 131, 98], { type: "sawtooth", peak: 0.06, attack: 0.05, decay: 1.9, gap: 0.24 }),
  shatter: () => {
    for (let i = 0; i < 14; i++) tone(random(1400, 5200), random(900, 3000), { peak: 0.06, decay: random(0.15, 0.7), at: random(0, 0.35) });
    air(6000, 900, { peak: 0.5, attack: 0.003, decay: 0.9, q: 0.5 });
    tone(110, 24, { peak: 0.9, decay: 1.2 });
  },
};
export function play(name) {
  if (context && !muted) sounds[name]();
}
