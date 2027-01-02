// What flies, bursts and points: particles, spells' bolts, numbers and arrows.
import * as THREE from "three";
import { clock } from "./card.js";
import { noise } from "./glsl.js";
import { colors } from "./palette.js";
import { clamp, ease, everyFrame, random, tween } from "./util.js";
import { label } from "./world.js";

const most = 5000;
const up = new THREE.Vector3(0, 1, 0);

export function createEffects(stage) {
  const { scene } = stage;
  const place = new Float32Array(most * 3);
  const paint = new Float32Array(most * 4);
  const size = new Float32Array(most);
  const motes = Array.from({ length: most }, () => ({ life: 0, full: 1, v: new THREE.Vector3(), drag: 0, fall: 0, size: 0 }));
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute("position", new THREE.BufferAttribute(place, 3).setUsage(THREE.DynamicDrawUsage));
  geometry.setAttribute("paint", new THREE.BufferAttribute(paint, 4).setUsage(THREE.DynamicDrawUsage));
  geometry.setAttribute("size", new THREE.BufferAttribute(size, 1).setUsage(THREE.DynamicDrawUsage));
  const points = new THREE.Points(
    geometry,
    new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      vertexShader: "attribute vec4 paint; attribute float size; varying vec4 vPaint; void main() { vPaint = paint; vec4 at = modelViewMatrix * vec4(position, 1.0); gl_Position = projectionMatrix * at; gl_PointSize = size * 1100.0 / -at.z; }",
      fragmentShader: "varying vec4 vPaint; void main() { float d = length(gl_PointCoord - 0.5) * 2.0; float a = pow(max(1.0 - d, 0.0), 2.2) * vPaint.a; gl_FragColor = vec4(vPaint.rgb * a * 2.2, 1.0); }",
    }),
  );
  points.frustumCulled = false;
  points.raycast = () => {};
  scene.add(points);
  let next = 0;
  const tint = new THREE.Color();
  function mote(at, v, { life = 0.8, color = 0xffffff, big = 0.05, drag = 1.5, fall = 0 }) {
    const i = next++ % most;
    const m = motes[i];
    m.life = m.full = life;
    m.v.copy(v);
    Object.assign(m, { drag, fall, size: big });
    place.set([at.x, at.y, at.z], i * 3);
    tint.set(color);
    paint.set([tint.r, tint.g, tint.b, 1], i * 4);
  }
  everyFrame((delta) => {
    for (let i = 0; i < most; i++) {
      const m = motes[i];
      if (m.life <= 0) continue;
      m.life -= delta;
      m.v.multiplyScalar(Math.exp(-delta * m.drag));
      m.v.y -= m.fall * delta;
      place[i * 3] += m.v.x * delta;
      place[i * 3 + 1] += m.v.y * delta;
      place[i * 3 + 2] += m.v.z * delta;
      if (place[i * 3 + 1] < 0.02 && m.fall) {
        place[i * 3 + 1] = 0.02;
        m.v.y *= -0.35;
      }
      const t = clamp(m.life / m.full);
      paint[i * 4 + 3] = t * Math.min(1, (1 - t) * 8 + 0.2);
      size[i] = m.life > 0 ? m.size * (0.4 + t * 0.6) : 0;
    }
    for (const name of ["position", "paint", "size"]) geometry.attributes[name].needsUpdate = true;
  });

  const velocity = new THREE.Vector3();
  const scattered = (speed, lift) => velocity.set(random(-1, 1), random(-0.2, 1) * lift, random(-1, 1)).normalize().multiplyScalar(random(0.2, 1) * speed);
  const fx = {
    burst(at, color, { count = 60, speed = 4, lift = 1, big = 0.07, life = 0.8, fall = 5 } = {}) {
      for (let i = 0; i < count; i++) mote(at, scattered(speed, lift), { color: i % 4 ? color : 0xffffff, big: random(0.4, 1.3) * big, life: random(0.4, 1.2) * life, fall, drag: 2 });
    },
    // Dust and light thrown out along the table.
    slam(at, color, power = 1) {
      const count = Math.round(40 + power * 50);
      const from = at.clone().setY(0.1);
      for (let i = 0; i < count; i++) {
        const turn = (i / count) * Math.PI * 2;
        velocity.set(Math.cos(turn), random(0.05, 0.5), Math.sin(turn)).multiplyScalar(random(2, 5.5) * (0.6 + power * 0.5));
        mote(from, velocity, { color, big: random(0.03, 0.1), life: random(0.3, 0.9), drag: 3.2, fall: 2 });
      }
      stage.ripple(at, 0.5 + power * 0.7);
      stage.shake(0.12 + power * 0.4);
    },
    rise(at, color, { count = 40, wide = 0.6, tall = 1.5, life = 1.1 } = {}) {
      const from = new THREE.Vector3();
      for (let i = 0; i < count; i++) {
        from.set(at.x + random(-wide, wide), at.y + random(0, 0.2), at.z + random(-wide, wide));
        mote(from, velocity.set(random(-0.2, 0.2), random(0.4, 1) * tall, random(-0.2, 0.2)), { color, big: random(0.03, 0.08), life: random(0.5, 1) * life, drag: 0.5 });
      }
    },
    // A number that leaps from a place and fades.
    number(at, text, color, big = 1) {
      const shown = label(text, { size: 0.85 * big, color, edge: "#1a0505" });
      shown.position.copy(at);
      const [w, h] = [shown.scale.x, shown.scale.y];
      scene.add(shown);
      const aside = random(-0.25, 0.25);
      tween(
        1.25,
        (t) => {
          const pop = t < 0.18 ? ease.back(t / 0.18) * 1.25 : 1.25 - clamp((t - 0.18) * 2) * 0.25;
          shown.scale.set(w * pop, h * pop, 1);
          shown.position.set(at.x + aside * t, at.y + 0.5 + ease.out(t) * 0.75, at.z - ease.out(t) * 0.35);
          shown.material.opacity = clamp((1 - t) * 3);
        },
        ease.linear,
      ).then(() => {
        scene.remove(shown);
        shown.material.map.dispose();
        shown.material.dispose();
      });
    },
    // A spell's bolt, flying in an arc and bursting where it lands.
    async bolt(from, to, key, power = 1) {
      const color = colors[key].light;
      const middle = from.clone().lerp(to, 0.45);
      middle.y += 1.3 + from.distanceTo(to) * 0.14;
      middle.x += random(-0.8, 0.8);
      const path = new THREE.QuadraticBezierCurve3(from.clone(), middle, to.clone());
      const head = new THREE.Mesh(
        new THREE.IcosahedronGeometry(0.13 + Math.min(power, 8) * 0.022, 2),
        new THREE.ShaderMaterial({
          uniforms: { time: clock, tint: { value: new THREE.Color(color) } },
          vertexShader: `varying vec3 vP; uniform float time; ${noise} void main() { vP = position; vec3 p = position * (1.0 + 0.5 * noise(position.xy * 9.0 + time * 9.0)); gl_Position = projectionMatrix * modelViewMatrix * vec4(p, 1.0); }`,
          fragmentShader: "uniform vec3 tint; void main() { gl_FragColor = vec4(tint * 3.5 + 1.3, 1.0); }",
        }),
      );
      head.raycast = () => {};
      scene.add(head);
      const at = new THREE.Vector3();
      const before = new THREE.Vector3().copy(from);
      await tween(
        0.3 + from.distanceTo(to) * 0.035,
        (t) => {
          path.getPoint(t, at);
          head.position.copy(at);
          const steps = Math.max(2, Math.ceil(before.distanceTo(at) / 0.05));
          const along = new THREE.Vector3();
          for (let i = 0; i < Math.min(steps, 24); i++) mote(along.lerpVectors(before, at, i / steps), scattered(0.55, 1), { color, big: random(0.05, 0.17), life: random(0.15, 0.5), drag: 2 });
          before.copy(at);
        },
        ease.in,
      );
      scene.remove(head);
      head.geometry.dispose();
      head.material.dispose();
      fx.burst(to, color, { count: 70 + power * 12, speed: 4 + power * 0.4, big: 0.09 });
      stage.ripple(to, 0.4 + power * 0.12);
      stage.shake(0.15 + power * 0.06);
    },
    ambient: { mine: "U", theirs: "R" },
  };

  // Each land breathes: embers, motes of light, bubbles, spores, wisps.
  const air = {
    W: { color: 0xffdf8a, tall: 0.25, big: 0.045, rate: 9 },
    U: { color: 0x6fd0ff, tall: 0.35, big: 0.04, rate: 10 },
    B: { color: 0xa040ff, tall: 0.3, big: 0.06, rate: 11 },
    R: { color: 0xff6a1a, tall: 0.9, big: 0.045, rate: 16 },
    G: { color: 0x7dff6a, tall: 0.22, big: 0.05, rate: 11 },
  };
  let owed = 0;
  const from = new THREE.Vector3();
  everyFrame((delta) => {
    owed += delta;
    if (owed < 0.05) return;
    for (const whose of ["mine", "theirs"]) {
      const { color, tall, big, rate } = air[fx.ambient[whose]] ?? air.W;
      for (let n = rate * owed; n > 0; n--) {
        if (n < 1 && Math.random() > n) break;
        from.set(random(-8, 8), 0.05, random(0.4, 5.6) * (whose === "mine" ? 1 : -1));
        mote(from, velocity.set(random(-0.16, 0.16), random(0.4, 1) * tall, random(-0.16, 0.16)), { color, big: random(0.4, 1) * big, life: random(2, 4.5), drag: 0.05 });
      }
    }
    owed = 0;
  });
  return fx;
}

// An arrow bent over the table, its chevrons running from tail to head.
const parts = 30;
export class Arrow {
  constructor(stage, color) {
    this.stage = stage;
    this.geometry = new THREE.BufferGeometry();
    this.points = new Float32Array((parts + 1) * 6);
    const uv = new Float32Array((parts + 1) * 4);
    const index = [];
    for (let i = 0; i <= parts; i++) {
      uv.set([i / parts, 0, i / parts, 1], i * 4);
      if (i < parts) index.push(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2);
    }
    this.geometry.setAttribute("position", new THREE.BufferAttribute(this.points, 3));
    this.geometry.setAttribute("uv", new THREE.BufferAttribute(uv, 2));
    this.geometry.setIndex(index);
    this.mesh = new THREE.Mesh(
      this.geometry,
      new THREE.ShaderMaterial({
        transparent: true,
        depthWrite: false,
        depthTest: false,
        side: THREE.DoubleSide,
        uniforms: { time: clock, tint: { value: new THREE.Color(color) }, length_: { value: 1 } },
        vertexShader: "varying vec2 vUv; void main() { vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
        fragmentShader: /* glsl */ `
          uniform float time, length_; uniform vec3 tint; varying vec2 vUv;
          void main() {
            float along = vUv.x * length_, left = length_ - along, side = abs(vUv.y - 0.5) * 2.0;
            float body = left > 0.5 ? smoothstep(0.52, 0.4, side) : smoothstep(0.06, 0.0, side - left * 2.0);
            float run = fract(along * 1.7 - time * 1.5 + side * 0.42);
            float a = body * smoothstep(0.0, 0.6, along) * (left > 0.5 ? 0.35 + 0.65 * smoothstep(0.5, 0.75, run) : 1.0);
            if (a < 0.01) discard;
            gl_FragColor = vec4(tint * (1.1 + 0.9 * smoothstep(0.6, 0.0, side)), a * 0.95);
          }`,
      }),
    );
    this.mesh.frustumCulled = false;
    this.mesh.renderOrder = 15;
    this.mesh.raycast = () => {};
    stage.scene.add(this.mesh);
  }
  point(from, to, width = 0.34) {
    const middle = from.clone().lerp(to, 0.5);
    middle.y += 0.5 + from.distanceTo(to) * 0.2;
    const path = new THREE.QuadraticBezierCurve3(from, middle, to);
    const [at, ahead, side] = [new THREE.Vector3(), new THREE.Vector3(), new THREE.Vector3()];
    for (let i = 0; i <= parts; i++) {
      path.getPoint(i / parts, at);
      path.getTangent(i / parts, ahead);
      side.crossVectors(ahead, this.stage.camera.position.clone().sub(at)).normalize().multiplyScalar(width / 2);
      if (!Number.isFinite(side.x)) side.copy(up).multiplyScalar(width / 2);
      this.points.set([at.x - side.x, at.y - side.y, at.z - side.z, at.x + side.x, at.y + side.y, at.z + side.z], i * 6);
    }
    this.geometry.attributes.position.needsUpdate = true;
    this.mesh.material.uniforms.length_.value = path.getLength() / width / 1.6;
  }
  tint(color) {
    this.mesh.material.uniforms.tint.value.set(color);
  }
  remove() {
    this.stage.scene.remove(this.mesh);
    this.geometry.dispose();
    this.mesh.material.dispose();
  }
}
