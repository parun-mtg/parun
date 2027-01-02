// A card as a thing on the stage: where it is, where it belongs, and how it
// looks. It moves to where it belongs by itself, unless something is moving it.
import * as THREE from "three";
import { drawBack, drawFull, drawTile, full, tile } from "./faces.js";
import { noise } from "./glsl.js";
import { colors, keyOf } from "./palette.js";
import { clamp, ease, everyFrame, tween } from "./util.js";

export const clock = { value: 0 };
everyFrame((delta) => {
  clock.value += delta;
});

const sizes = { full: [1, full.height / full.width], tile: [1.3, (1.3 * tile.height) / tile.width] };
function plane([w, h], r) {
  const shape = new THREE.Shape();
  const [x, y] = [-w / 2, -h / 2];
  shape.moveTo(x + r, y).lineTo(x + w - r, y).quadraticCurveTo(x + w, y, x + w, y + r);
  shape.lineTo(x + w, y + h - r).quadraticCurveTo(x + w, y + h, x + w - r, y + h);
  shape.lineTo(x + r, y + h).quadraticCurveTo(x, y + h, x, y + h - r);
  shape.lineTo(x, y + r).quadraticCurveTo(x, y, x + r, y);
  const made = new THREE.ShapeGeometry(shape, 6);
  const at = made.attributes.position;
  const uv = made.attributes.uv;
  for (let i = 0; i < at.count; i++) uv.setXY(i, at.getX(i) / w + 0.5, at.getY(i) / h + 0.5);
  return { face: made, body: new THREE.ExtrudeGeometry(shape, { depth: 0.022, bevelEnabled: false, curveSegments: 4 }).translate(0, 0, -0.011) };
}
const shapes = { full: plane(sizes.full, 0.058), tile: plane(sizes.tile, 0.1) };

function textured(canvas) {
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 8;
  return texture;
}
// Faces by what they show, so identical cards share one; those no card shows
// are dropped once there are many.
const faces = new Map();
function faceOf(card, mode) {
  const { identity, power, toughness, text, counters, damage, keywords, color, manaCost } = card;
  const signature = JSON.stringify([mode, identity.name, power, toughness, text, counters, mode === "tile" && damage, keywords, color, manaCost, card.types]);
  if (!faces.has(signature)) {
    const canvas = document.createElement("canvas");
    const face = { texture: textured(canvas), shown: 0 };
    const draw = () => {
      (mode === "tile" ? drawTile : drawFull)(canvas, { ...card }, draw);
      face.texture.needsUpdate = true;
    };
    draw();
    if (faces.size > 120)
      for (const [key, old] of faces)
        if (old.shown === 0) {
          old.texture.dispose();
          faces.delete(key);
        }
    faces.set(signature, face);
  }
  return faces.get(signature);
}
let back;
const backTexture = () => {
  if (!back) {
    const canvas = document.createElement("canvas");
    drawBack(canvas);
    back = textured(canvas);
  }
  return back;
};

const faceMaterial = () =>
  new THREE.ShaderMaterial({
    transparent: true,
    uniforms: {
      map: { value: null },
      time: clock,
      foil: { value: 0 },
      dim: { value: 0 },
      sick: { value: 0 },
      flash: { value: 0 },
      gone: { value: 0 },
      burn: { value: new THREE.Color(0xff7a2a) },
      opacity: { value: 1 },
    },
    vertexShader: /* glsl */ `
      varying vec2 vUv; varying vec3 vView; varying vec3 vNormalW;
      void main() {
        vUv = uv;
        vec4 at = modelMatrix * vec4(position, 1.0);
        vView = normalize(cameraPosition - at.xyz);
        vNormalW = normalize(mat3(modelMatrix) * normal);
        gl_Position = projectionMatrix * viewMatrix * at;
      }`,
    fragmentShader: /* glsl */ `
      uniform sampler2D map; uniform float time, foil, dim, sick, flash, gone, opacity; uniform vec3 burn;
      varying vec2 vUv; varying vec3 vView; varying vec3 vNormalW;
      ${noise}
      void main() {
        vec4 c = texture2D(map, vUv);
        vec3 color = c.rgb;
        float light = dot(color, vec3(0.3, 0.6, 0.1));
        vec3 bounced = reflect(-vView, vNormalW);
        float band = bounced.x * 1.7 + bounced.z * 1.1 + vUv.x * 0.7 + vUv.y * 0.5;
        vec3 rainbow = 0.5 + 0.5 * cos(6.283 * (band + vec3(0.0, 0.33, 0.67)));
        color += rainbow * foil * (0.05 + light * 0.34);
        float sweep = vUv.x * 0.8 + vUv.y * 0.45 - band * 0.35;
        color += vec3(1.0, 0.96, 0.85) * smoothstep(0.12, 0.0, abs(fract(sweep + 0.5) - 0.5)) * (0.045 + foil * 0.18);
        color = mix(color, vec3(light) * vec3(0.42, 0.46, 0.6), dim * 0.72);
        float swirl = noise(vUv * 5.0 + vec2(time * 0.22, -time * 0.3));
        color = mix(color, color * 0.62 + vec3(0.02, 0.07, 0.1) * swirl, sick);
        if (gone > 0.0) {
          float ash = fbm(vUv * 5.5) * 0.9 + vUv.y * 0.12;
          float left = ash - gone * 1.1;
          if (left < 0.0) discard;
          color = mix(color, burn * 5.0, smoothstep(0.09, 0.0, left));
        }
        color += flash * vec3(1.0, 0.97, 0.9);
        gl_FragColor = vec4(color, c.a * opacity);
      }`,
  });

const halo = new THREE.PlaneGeometry(1, 1);
const haloMaterial = () =>
  new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    uniforms: { time: clock, tint: { value: new THREE.Color() }, power: { value: 0 }, size: { value: new THREE.Vector2(1, 1.4) } },
    vertexShader: "varying vec2 vAt; uniform vec2 size; void main() { vAt = position.xy * (size + 0.8); gl_Position = projectionMatrix * modelViewMatrix * vec4(vAt, 0.0, 1.0); }",
    fragmentShader: /* glsl */ `
      uniform float time, power; uniform vec3 tint; uniform vec2 size; varying vec2 vAt;
      ${noise}
      void main() {
        float d = box(vAt, size * 0.5, 0.08);
        float turn = atan(vAt.y, vAt.x);
        float lick = noise(vec2(turn * 5.0, d * 7.0 - time * 2.1)) * noise(vec2(turn * 9.0 + 4.0, d * 4.0 - time * 1.3));
        float near = exp(-max(d, 0.0) * 26.0);
        float flame = exp(-max(d, 0.0) * 11.0) * lick * 1.9;
        float a = (near * 1.1 + flame) * smoothstep(0.4, 0.1, d) * step(-0.05, d);
        gl_FragColor = vec4(tint * a * power * 1.9, 1.0);
      }`,
  });

const shadowMaterial = new THREE.ShaderMaterial({
  transparent: true,
  depthWrite: false,
  vertexShader: "varying vec2 vUv; void main() { vUv = uv * 2.0 - 1.0; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
  // How high the card is, in the shadow's own depth, blurs and thins it.
  fragmentShader: `varying vec2 vUv; ${noise} void main() { float d = box(vUv, vec2(0.74), 0.14); gl_FragColor = vec4(0.0, 0.0, 0.0, 0.62 * smoothstep(0.24, -0.16, d)); }`,
});

const bodyMaterial = new THREE.MeshBasicMaterial({ color: 0x131017 });
const spare = new THREE.Vector3();
const flat = new THREE.Quaternion().setFromEuler(new THREE.Euler(-Math.PI / 2, 0, 0));

// A card lying on the table, turned this far.
export const lying = (turn = 0) => new THREE.Quaternion().setFromEuler(new THREE.Euler(0, turn, 0)).multiply(flat);

export class Card {
  constructor(stage, id) {
    this.stage = stage;
    this.id = id;
    this.view = null;
    this.mode = "full";
    this.group = new THREE.Group();
    this.body = new THREE.Mesh(shapes.full.body, bodyMaterial);
    this.front = new THREE.Mesh(shapes.full.face, faceMaterial());
    this.front.position.z = 0.0125;
    this.reverse = new THREE.Mesh(shapes.full.face, faceMaterial());
    this.reverse.rotation.y = Math.PI;
    this.reverse.position.z = -0.0125;
    this.front.material.uniforms.map.value = this.reverse.material.uniforms.map.value = backTexture();
    this.halo = new THREE.Mesh(halo, haloMaterial());
    this.halo.position.z = 0.002;
    this.halo.visible = false;
    this.halo.raycast = () => {};
    this.body.raycast = () => {};
    this.shadow = new THREE.Mesh(halo, shadowMaterial);
    this.shadow.rotation.x = -Math.PI / 2;
    this.shadow.raycast = () => {};
    this.group.add(this.body, this.front, this.reverse, this.halo);
    for (const mesh of [this.front, this.reverse]) mesh.userData.card = this;
    stage.scene.add(this.group, this.shadow);
    this.home = { position: new THREE.Vector3(), quaternion: new THREE.Quaternion(), scale: 1, speed: 9 };
    this.held = false;
    this.glow = { power: 0, tint: new THREE.Color(1, 1, 1) };
    this.hovered = false;
    this.dim = this.sick = this.foil = 0;
    this.bob = 0;
    this.phase = Math.random() * 7;
    this.stop = everyFrame((delta) => this.step(delta));
  }
  get position() {
    return this.group.position;
  }
  // Shows this card, or its back, as a whole card or a tile.
  show(view, mode = this.mode) {
    const reshaped = mode !== this.mode;
    this.mode = mode;
    this.view = view;
    if (reshaped) {
      this.body.geometry = shapes[mode].body;
      this.front.geometry = this.reverse.geometry = shapes[mode].face;
    }
    const face = view?.visibility === "hidden" || !view?.identity ? null : faceOf(view, mode);
    if (face !== this.face) {
      if (this.face) this.face.shown--;
      if (face) face.shown++;
      this.face = face;
    }
    this.front.material.uniforms.map.value = face?.texture ?? backTexture();
    this.halo.material.uniforms.size.value.set(...sizes[mode]);
    if (view?.identity) this.front.material.uniforms.burn.value.set(colors[keyOf(view)].light);
  }
  // Goes straight to where it belongs.
  settle() {
    this.group.position.copy(this.home.position);
    this.group.quaternion.copy(this.home.quaternion);
    this.group.scale.setScalar(this.home.scale);
  }
  step(delta) {
    const { home, group } = this;
    if (!this.held) {
      const t = 1 - Math.exp(-delta * home.speed);
      spare.copy(home.position);
      if (this.bob) spare.y += Math.sin(clock.value * 1.7 + this.phase) * 0.05 + this.bob;
      group.position.lerp(spare, t);
      group.quaternion.slerp(home.quaternion, t);
      group.scale.setScalar(THREE.MathUtils.lerp(group.scale.x, home.scale, t));
    }
    const quick = 1 - Math.exp(-delta * 10);
    const face = this.front.material.uniforms;
    face.dim.value += (this.dim - face.dim.value) * quick;
    face.sick.value += (this.sick - face.sick.value) * quick;
    face.foil.value += ((this.hovered ? 1 : this.foil) - face.foil.value) * quick;
    face.flash.value *= Math.exp(-delta * 5);
    const rim = this.halo.material.uniforms;
    rim.power.value += (this.glow.power - rim.power.value) * quick;
    rim.tint.value.lerp(this.glow.tint, quick);
    this.halo.visible = rim.power.value > 0.01;
    const high = Math.max(group.position.y, 0);
    this.shadow.visible = group.visible && high < 3 && face.gone.value < 0.5 && !this.unshadowed;
    if (this.shadow.visible) {
      const [w, h] = sizes[this.mode];
      const spread = 1.3 + high * 0.35;
      const turn = new THREE.Euler().setFromQuaternion(group.quaternion, "YXZ");
      this.shadow.position.set(group.position.x + high * 0.22, 0.012 + this.phase * 0.0005, group.position.z + high * 0.16);
      this.shadow.rotation.z = turn.y;
      this.shadow.scale.set(w * group.scale.x * spread, h * group.scale.x * spread * clamp(Math.abs(Math.sin(turn.x)) + 0.1), 1);
    }
  }
  light(power, tint = 0xffffff) {
    this.glow.power = power;
    if (power) this.glow.tint.set(tint);
  }
  flash(power = 1.4) {
    this.front.material.uniforms.flash.value = power;
  }
  // Moves to a place over this many seconds, rising on the way, and stays there
  // for whatever moves it next.
  async fly(to, seconds, { rise = 0, curve = ease.both, scale = this.home.scale, quaternion = this.home.quaternion } = {}) {
    this.held = true;
    const from = this.group.position.clone();
    const turned = this.group.quaternion.clone();
    const sized = this.group.scale.x;
    await tween(
      seconds,
      (t, plain) => {
        this.group.position.lerpVectors(from, to, t);
        this.group.position.y += Math.sin(plain * Math.PI) * rise;
        this.group.quaternion.slerpQuaternions(turned, quaternion, t);
        this.group.scale.setScalar(THREE.MathUtils.lerp(sized, scale, t));
      },
      curve,
    );
  }
  async dissolve(seconds = 0.9) {
    this.light(0);
    this.held = true;
    await tween(
      seconds,
      (t) => {
        for (const mesh of [this.front, this.reverse]) mesh.material.uniforms.gone.value = Math.max(t, 0.001);
        this.body.visible = false;
      },
      ease.linear,
    );
    this.group.visible = false;
  }
  async appear(seconds = 0.6) {
    this.group.visible = true;
    this.body.visible = false;
    await tween(
      seconds,
      (t) => {
        for (const mesh of [this.front, this.reverse]) mesh.material.uniforms.gone.value = 1 - t;
      },
      ease.linear,
    );
    this.body.visible = true;
  }
  remove() {
    this.stop();
    if (this.face) this.face.shown--;
    this.stage.scene.remove(this.group, this.shadow);
    for (const mesh of [this.front, this.reverse, this.halo]) mesh.material.dispose();
  }
}
