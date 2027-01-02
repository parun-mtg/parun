// The stage itself: the camera and its effects, the table between two lands of
// magic, the sky around it, and each player's crystal.
import * as THREE from "three";
import { EffectComposer } from "three/addons/postprocessing/EffectComposer.js";
import { OutputPass } from "three/addons/postprocessing/OutputPass.js";
import { RenderPass } from "three/addons/postprocessing/RenderPass.js";
import { ShaderPass } from "three/addons/postprocessing/ShaderPass.js";
import { UnrealBloomPass } from "three/addons/postprocessing/UnrealBloomPass.js";
import { clock } from "./card.js";
import { noise } from "./glsl.js";
import { colors, sans } from "./palette.js";
import { clamp, ease, everyFrame, random, tick, tween } from "./util.js";

// ?quality=low for a slow machine; =high keeps every pixel on any.
const quality = new URLSearchParams(location.search).get("quality");
// Which land each color's half of the table is.
const lands = { W: 0, U: 1, B: 2, R: 3, G: 4, C: 0, M: 0 };

export function createStage(holder) {
  const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: "high-performance" });
  renderer.toneMapping = THREE.NeutralToneMapping;
  holder.append(renderer.domElement);
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(36, 1, 0.1, 200);
  const stage = { renderer, scene, camera, canvas: renderer.domElement };

  // The camera looks from `eye` at `aim`, swaying with the pointer and shaken
  // by blows.
  const look = { eye: new THREE.Vector3(0, 15, 19), aim: new THREE.Vector3(0, 0, 0) };
  const sway = new THREE.Vector2();
  const pointer = new THREE.Vector2();
  let trauma = 0;
  stage.look = look;
  stage.pointer = pointer;
  addEventListener("pointermove", (event) => pointer.set((event.clientX / innerWidth) * 2 - 1, 1 - (event.clientY / innerHeight) * 2), true);
  stage.shake = (power) => {
    trauma = Math.min(1, Math.max(trauma, power));
  };
  stage.seats = { eye: new THREE.Vector3(0, 12.6, 9.6), aim: new THREE.Vector3(0, 0, 0.55) };
  stage.glide = (seconds, { eye, aim }, curve = ease.both) => {
    const from = { eye: look.eye.clone(), aim: look.aim.clone() };
    return tween(
      seconds,
      (t) => {
        look.eye.lerpVectors(from.eye, eye, t);
        look.aim.lerpVectors(from.aim, aim, t);
      },
      curve,
    );
  };

  const sky = new THREE.Mesh(
    new THREE.SphereGeometry(90, 32, 20),
    new THREE.ShaderMaterial({
      side: THREE.BackSide,
      depthWrite: false,
      uniforms: { time: clock, mine: { value: new THREE.Color(0x4fb4ff) }, theirs: { value: new THREE.Color(0xff6a2e) } },
      vertexShader: "varying vec3 vAt; void main() { vAt = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
      fragmentShader: /* glsl */ `
        uniform float time; uniform vec3 mine, theirs; varying vec3 vAt;
        ${noise}
        void main() {
          vec2 p = vAt.xz / (abs(vAt.y) + 0.55) * 1.6;
          float drift = time * 0.012;
          float cloud = fbm(p * 1.3 + vec2(drift, fbm(p * 2.0 - drift) * 1.4));
          float wisps = fbm(p * 3.4 + cloud * 2.0 - drift * 2.0);
          vec3 tint = mix(theirs, mine, smoothstep(-0.6, 0.6, vAt.z));
          vec3 color = vec3(0.006, 0.006, 0.016) + tint * pow(cloud, 3.2) * 0.62 + vec3(0.35, 0.28, 0.6) * pow(wisps, 5.0) * 0.5;
          vec2 grid = p * 42.0;
          float star = hash21(floor(grid));
          float twinkle = 0.6 + 0.4 * sin(time * 2.0 + star * 400.0);
          color += step(0.985, star) * smoothstep(0.35, 0.0, length(fract(grid) - 0.5)) * twinkle * (1.0 - cloud) * 1.3;
          gl_FragColor = vec4(color, 1.0);
        }`,
    }),
  );
  scene.add(sky);

  const ripples = Array.from({ length: 8 }, () => new THREE.Vector4(0, 0, -99, 0));
  const table = new THREE.Mesh(
    new THREE.PlaneGeometry(26, 19).rotateX(-Math.PI / 2),
    new THREE.ShaderMaterial({
      transparent: true,
      uniforms: {
        time: clock,
        ripples: { value: ripples },
        land: { value: new THREE.Vector4(1, 3, 1, 3) },
        turning: { value: new THREE.Vector2(1, 1) },
        mine: { value: new THREE.Color(0x4fb4ff) },
        theirs: { value: new THREE.Color(0xff6a2e) },
        turnOf: { value: 0 },
        war: { value: 0 },
      },
      vertexShader: "varying vec2 vAt; void main() { vAt = position.xz; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
      fragmentShader: /* glsl */ `
        uniform float time, turnOf, war; uniform vec4 ripples[8]; uniform vec4 land; uniform vec2 turning; uniform vec3 mine, theirs;
        varying vec2 vAt;
        ${noise}
        // Sunlit marble inlaid with gold.
        vec3 marble(vec2 p) {
          float bend = fbm(p * 0.7) * 3.0;
          float vein = pow(1.0 - abs(sin(p.x * 0.8 + p.y * 0.5 + bend * 2.0)), 9.0);
          float gold = pow(1.0 - abs(sin(p.y * 0.7 - p.x * 0.35 + bend * 1.6)), 34.0);
          vec3 color = mix(vec3(0.20, 0.17, 0.13), vec3(0.34, 0.30, 0.23), fbm(p * 1.6));
          float ray = pow(noise(vec2(p.x * 0.4 + p.y * 0.22 - time * 0.06, 2.0)), 3.0);
          return color * (0.72 + ray) - vein * 0.07 + gold * vec3(1.0, 0.68, 0.22) * (0.5 + 0.5 * sin(time + p.x));
        }
        // Light through moving water.
        vec3 water(vec2 p) {
          vec2 q = p * 0.9;
          float light = 0.0, size = 1.0;
          for (int i = 0; i < 3; i++) {
            q += vec2(sin(q.y * 1.3 + time * 0.5), cos(q.x * 1.2 - time * 0.42)) * 0.45;
            light += size * pow(1.0 - abs(sin(q.x * 1.5) * cos(q.y * 1.5)), 7.0);
            size *= 0.6; q = mat2(1.5, 0.8, -0.8, 1.5) * q;
          }
          float deep = fbm(p * 0.5 + time * 0.03);
          return mix(vec3(0.004, 0.032, 0.085), vec3(0.01, 0.13, 0.21), deep) + light * vec3(0.05, 0.25, 0.34);
        }
        // Violet fog over black ground.
        vec3 mist(vec2 p) {
          float fog = fbm(p * 0.8 + vec2(time * 0.06, -time * 0.04) + fbm(p * 1.5 - time * 0.05));
          vec2 bone = cells(p * 1.1);
          vec3 color = vec3(0.028, 0.02, 0.04) + 0.03 * smoothstep(0.04, 0.16, bone.y);
          color += vec3(0.26, 0.08, 0.42) * pow(fog, 2.2) * 1.25;
          vec2 spot = p * 1.3;
          float wisp = hash21(floor(spot));
          vec2 off = fract(spot) - 0.5 + 0.25 * vec2(sin(time * 0.5 + wisp * 50.0), cos(time * 0.37 + wisp * 70.0));
          return color + step(0.86, wisp) * smoothstep(0.24, 0.0, length(off)) * vec3(0.35, 0.8, 0.3) * (0.4 + 0.3 * sin(time + wisp * 30.0));
        }
        // Lava between plates of basalt.
        vec3 lava(vec2 p) {
          vec2 plate = cells(p * 0.85 + fbm(p * 1.4) * 0.5);
          float heat = 0.55 + 0.45 * sin(time * 0.9 + fbm(p * 0.6) * 9.0);
          float crack = smoothstep(0.065, 0.0, plate.y) * smoothstep(0.75, 0.3, plate.x);
          vec3 color = vec3(0.055, 0.038, 0.036) * (0.6 + fbm(p * 4.0));
          color += vec3(0.5, 0.06, 0.01) * smoothstep(0.35, 0.0, plate.y) * heat * 0.32;
          return color + mix(vec3(0.7, 0.07, 0.005), vec3(1.25, 0.5, 0.09), crack * heat) * crack * (0.2 + heat * 0.62);
        }
        // Moss, roots and glowing spores.
        vec3 moss(vec2 p) {
          float turf = fbm(p * 2.6);
          vec3 color = mix(vec3(0.014, 0.04, 0.016), vec3(0.07, 0.15, 0.035), turf);
          float root = pow(1.0 - abs(noise(p * 0.9 + fbm(p) * 1.3) * 2.0 - 1.0), 16.0);
          color = mix(color, vec3(0.1, 0.065, 0.03), root * 0.8);
          vec2 spot = p * 2.3;
          float spore = hash21(floor(spot));
          float glow = smoothstep(0.32, 0.0, length(fract(spot) - 0.5 + 0.18 * sin(time * 0.4 + spore * 40.0)));
          return color + step(0.8, spore) * glow * vec3(0.3, 1.0, 0.4) * (0.35 + 0.35 * sin(time * 1.4 + spore * 90.0));
        }
        vec3 ground(float kind, vec2 p) {
          if (kind < 0.5) return marble(p);
          if (kind < 1.5) return water(p);
          if (kind < 2.5) return mist(p);
          if (kind < 3.5) return lava(p);
          return moss(p);
        }
        vec3 half_(float before, float after, float turned, vec2 p, float away) {
          if (turned >= 1.0) return ground(after, p);
          float front = turned * 15.0 - away + fbm(p) * 2.0 - 2.0;
          vec3 color = front > 0.0 ? ground(after, p) : ground(before, p);
          return color + vec3(1.0, 0.9, 0.7) * exp(-abs(front) * 3.0) * 1.6 * step(0.001, turned);
        }
        void main() {
          vec2 p = vAt;
          float edge = box(p, vec2(8.3, 5.75), 1.5);
          if (edge > 0.9) discard;
          float push = 0.0;
          for (int i = 0; i < 8; i++) {
            float age = time - ripples[i].z;
            if (age < 0.0 || age > 1.6) continue;
            float d = length(p - ripples[i].xy);
            push += sin((d - age * 7.0) * 3.4) * exp(-pow(d - age * 7.0, 2.0) * 1.4) * ripples[i].w * (1.6 - age);
          }
          float coast = p.y + (fbm(vec2(p.x * 0.9, time * 0.05)) - 0.5) * 0.9;
          vec2 q = p + push * 0.16;
          vec3 color = coast > 0.0 ? half_(land.x, land.z, turning.x, q, length(p - vec2(0.0, 5.0))) : half_(land.y, land.w, turning.y, q + 31.0, length(p + vec2(0.0, 5.0)));
          vec3 tint = coast > 0.0 ? mine : theirs;
          // The seam between the lands.
          float seam = exp(-abs(coast) * 9.0);
          float flow = noise(vec2(p.x * 2.2 - time * 1.6, time * 0.7));
          vec3 fire = mix(mix(mine, theirs, 0.5) * 0.8 + 0.25, vec3(1.0, 0.16, 0.04), war);
          color = mix(color * (1.0 - seam * 0.5), color * 0.4 + fire * (0.5 + flow * 1.7), seam * (0.5 + war * 0.35));
          // Whose turn it is lights their land.
          float on = coast > 0.0 ? turnOf : 1.0 - turnOf;
          color *= 0.62 + on * 0.5;
          color += tint * max(push, 0.0) * 0.9;
          // Worn to dark at the rim, then a band of cut stone with two brass
          // lines and runes between.
          color *= 0.35 + 0.65 * smoothstep(0.0, -2.6, edge);
          if (edge > -0.02) {
            float stone = fbm(p * 5.0);
            vec3 rim = vec3(0.075, 0.068, 0.082) * (0.6 + stone) * (1.0 - 0.5 * smoothstep(0.55, 0.85, edge));
            float lines = smoothstep(0.03, 0.0, abs(edge - 0.07)) + smoothstep(0.025, 0.0, abs(edge - 0.6));
            rim = mix(rim, vec3(0.62, 0.43, 0.17) * (0.55 + stone), clamp(lines, 0.0, 1.0));
            float along = abs(p.x) > 7.4 && abs(p.y) < 5.0 ? p.y : p.x;
            vec2 rune = vec2(fract(along * 2.3) - 0.5, (edge - 0.33) * 3.6);
            float letter = hash21(vec2(floor(along * 2.3), sign(p.y) + 3.0 * sign(p.x)));
            float stroke = min(abs(rune.x + rune.y * (letter - 0.5) * 1.6), max(abs(rune.y - (letter - 0.5) * 0.7), abs(rune.x) - 0.24));
            float cut = smoothstep(0.07, 0.02, stroke) * step(abs(rune.y), 0.46) * step(abs(rune.x), 0.32);
            float wave = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(along * 0.5 - time * 1.1), 4.0);
            rim += cut * mix(theirs, mine, step(0.0, p.y)) * (0.12 + wave * (0.25 + on * 0.9));
            color = rim;
          }
          gl_FragColor = vec4(color, smoothstep(0.9, 0.84, edge));
        }`,
    }),
  );
  table.renderOrder = -2;
  scene.add(table);
  // The table's thickness, an island of rock hanging in the sky.
  const rock = new THREE.Mesh(
    new THREE.CylinderGeometry(1, 0.35, 5, 40, 10),
    new THREE.ShaderMaterial({
      uniforms: { time: clock },
      vertexShader: `varying vec3 vAt; ${noise} void main() { vec3 p = position; float n = noise(vec2(atan(p.x, p.z) * 5.0, p.y * 1.5)); p.xz *= 1.0 + (n - 0.5) * 0.25 * step(p.y, 2.0); vAt = p; gl_Position = projectionMatrix * modelViewMatrix * vec4(p, 1.0); }`,
      fragmentShader: `varying vec3 vAt; uniform float time; ${noise} void main() { float n = fbm(vec2(atan(vAt.x, vAt.z) * 9.0, vAt.y * 3.0)); gl_FragColor = vec4(vec3(0.035, 0.03, 0.045) * (0.4 + n) * (0.5 + vAt.y * 0.2 + 0.5), 1.0); }`,
    }),
  );
  rock.scale.set(9.2, 1, 6.6);
  rock.position.y = -2.56;
  scene.add(rock);

  let rippling = 0;
  stage.ripple = (at, power = 1) => ripples[rippling++ % 8].set(at.x, at.z, clock.value, power);
  const warmth = { war: 0, active: 1 };
  stage.war = (on) => (warmth.war = on ? 1 : 0);
  stage.active = (mine) => (warmth.active = mine ? 1 : 0);
  // Turns a player's half into their color's land.
  const shown = { mine: null, theirs: null };
  stage.land = (whose, key) => {
    if (shown[whose] === key) return;
    shown[whose] = key;
    const { land, turning } = table.material.uniforms;
    const [was, will, part] = whose === "mine" ? ["x", "z", "x"] : ["y", "w", "y"];
    land.value[was] = land.value[will];
    land.value[will] = lands[key];
    const tint = new THREE.Color(colors[key].light);
    const from = table.material.uniforms[whose].value.clone();
    tween(1.6, (t) => {
      if (shown[whose] !== key) return;
      turning.value[part] = t;
      for (const part of [table, sky]) part.material.uniforms[whose].value.lerpColors(from, tint, t);
    }, ease.linear);
  };

  const composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: quality === "low" ? 0 : 4 }));
  composer.addPass(new RenderPass(scene, camera));
  const bloom = new UnrealBloomPass(new THREE.Vector2(1, 1), 0.6, 0.55, 1.08);
  if (quality !== "low") composer.addPass(bloom);
  composer.addPass(new OutputPass());
  const finish = new ShaderPass({
    uniforms: { tDiffuse: { value: null }, hurt: { value: 0 }, grey: { value: 0 }, time: clock, split: { value: 0 } },
    vertexShader: "varying vec2 vUv; void main() { vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
    fragmentShader: /* glsl */ `
      uniform sampler2D tDiffuse; uniform float hurt, grey, split, time; varying vec2 vUv;
      void main() {
        vec2 from = vUv - 0.5;
        vec2 apart = from * split * 0.02;
        vec3 color = vec3(texture2D(tDiffuse, vUv + apart).r, texture2D(tDiffuse, vUv).g, texture2D(tDiffuse, vUv - apart).b);
        float far = dot(from, from);
        color *= 1.0 - far * 0.85;
        color = mix(color, vec3(0.75, 0.02, 0.0), smoothstep(0.1, 0.5, far) * hurt);
        color = mix(color, vec3(dot(color, vec3(0.3, 0.6, 0.1))) * vec3(0.8, 0.85, 1.0) * 0.6, grey);
        color += (fract(sin(dot(vUv + fract(time), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.012;
        gl_FragColor = vec4(color, 1.0);
      }`,
  });
  composer.addPass(finish);
  stage.hurt = (power) => {
    finish.uniforms.hurt.value = Math.max(finish.uniforms.hurt.value, power);
  };
  stage.split = (power) => {
    finish.uniforms.split.value = Math.max(finish.uniforms.split.value, power);
  };
  stage.grey = (to) => tween(1.2, (t) => (finish.uniforms.grey.value = THREE.MathUtils.lerp(finish.uniforms.grey.value, to, t)));

  // Drawn at fewer pixels where the machine can't keep up.
  let ratio = quality === "low" ? 0.6 : Math.min(devicePixelRatio, 2);
  const resize = () => {
    camera.aspect = innerWidth / innerHeight;
    // The whole table stays in view on a narrow screen.
    camera.fov = camera.aspect > 1.6 ? 36 : clamp((2 * Math.atan(Math.tan((18 * Math.PI) / 180) * (1.6 / camera.aspect)) * 180) / Math.PI, 36, 80);
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(ratio);
    renderer.setSize(innerWidth, innerHeight);
    composer.setPixelRatio(ratio);
    composer.setSize(innerWidth, innerHeight);
  };
  addEventListener("resize", resize);
  resize();
  let slow = 0;
  const pacing = (delta) => {
    slow = delta > 1 / 38 ? slow + 1 : Math.max(0, slow - 2);
    if (slow > 50 && ratio > 0.6 && quality !== "high" && !document.hidden) {
      ratio = Math.max(0.6, ratio * 0.8);
      slow = 0;
      resize();
    }
  };

  let last = performance.now();
  const sideways = new THREE.Vector3();
  function frame(now) {
    requestAnimationFrame(frame);
    const real = (now - last) / 1000;
    last = now;
    const delta = Math.min(real, 0.1);
    pacing(real);
    sway.lerp(pointer, 1 - Math.exp(-delta * 2.5));
    camera.position.copy(look.eye);
    camera.position.x += sway.x * 0.34;
    camera.position.y += sway.y * 0.18;
    camera.lookAt(look.aim);
    if (trauma > 0) {
      const t = clock.value * 34;
      const power = trauma * trauma * 0.3;
      sideways.set(Math.sin(t * 1.1) + Math.sin(t * 2.3), Math.sin(t * 1.7 + 2) + Math.sin(t * 2.9), 0).multiplyScalar(power);
      camera.position.add(sideways.applyQuaternion(camera.quaternion));
      camera.rotateZ(Math.sin(t * 1.3) * power * 0.05);
      trauma = Math.max(0, trauma - delta * 1.9);
    }
    camera.updateMatrixWorld();
    const ease_ = 1 - Math.exp(-delta * 3);
    const ground = table.material.uniforms;
    ground.war.value += (warmth.war - ground.war.value) * ease_;
    ground.turnOf.value += (warmth.active - ground.turnOf.value) * ease_;
    finish.uniforms.hurt.value *= Math.exp(-delta * 2.2);
    finish.uniforms.split.value *= Math.exp(-delta * 4);
    tick(delta);
    composer.render(delta);
  }
  requestAnimationFrame(frame);
  return stage;
}

// Text that faces the camera, drawn over everything.
export function label(text, { size = 1, color = "#fff", edge = "#000", font = sans, weight = 900 } = {}) {
  const canvas = document.createElement("canvas");
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: texture, transparent: true, depthTest: false, depthWrite: false }));
  sprite.renderOrder = 20;
  sprite.raycast = () => {};
  sprite.write = (words, ink = color) => {
    const ctx = canvas.getContext("2d");
    const face = `${weight} 110px ${font}`;
    ctx.font = face;
    canvas.width = Math.ceil(ctx.measureText(words).width) + 60;
    canvas.height = 160;
    ctx.font = face;
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.lineJoin = "round";
    ctx.lineWidth = 22;
    ctx.strokeStyle = edge;
    ctx.strokeText(words, canvas.width / 2, 86);
    ctx.fillStyle = ink;
    ctx.fillText(words, canvas.width / 2, 86);
    // A texture's size is fixed once it is uploaded.
    texture.dispose();
    texture.needsUpdate = true;
    sprite.scale.set((size * canvas.width) / canvas.height, size, 1);
  };
  sprite.write(text);
  return sprite;
}

// A player's life, as a crystal floating over the table: it cracks as they
// lose it, and shatters as they lose the game.
export class Crystal {
  constructor(stage, at, mine) {
    this.stage = stage;
    this.mine = mine;
    this.group = new THREE.Group();
    this.group.position.copy(at);
    this.rest = at.clone();
    const geometry = new THREE.IcosahedronGeometry(0.62, 1);
    // Drawn out to a point above and below, and knocked out of true.
    const points = geometry.attributes.position;
    for (let i = 0; i < points.count; i++) {
      const [x, y, z] = [points.getX(i), points.getY(i), points.getZ(i)];
      const knock = 1 + 0.1 * Math.sin(x * 9 + z * 7) * Math.cos(y * 8);
      points.setXYZ(i, x * knock, y * 1.18 * knock, z * knock);
    }
    geometry.computeVertexNormals();
    this.material = new THREE.ShaderMaterial({
      uniforms: { time: clock, tint: { value: new THREE.Color(0x4fb4ff) }, hit: { value: 0 }, cracked: { value: 0 }, lit: { value: 0 } },
      vertexShader: "varying vec3 vN, vV, vP; void main() { vec4 at = modelMatrix * vec4(position, 1.0); vN = normalize(mat3(modelMatrix) * normal); vV = normalize(cameraPosition - at.xyz); vP = position; gl_Position = projectionMatrix * viewMatrix * at; }",
      fragmentShader: /* glsl */ `
        uniform float time, hit, cracked, lit; uniform vec3 tint; varying vec3 vN, vV, vP;
        ${noise}
        void main() {
          float facing = max(dot(vN, vV), 0.0);
          vec3 into = refract(-vV, vN, 0.72);
          vec2 deep = into.xy * 2.2 + vP.xz * 1.4;
          float swirl = fbm(deep * 1.7 + vec2(time * 0.16, -time * 0.22) + fbm(deep * 3.0 + time * 0.1));
          vec3 deepest = tint * tint;
          vec3 color = deepest * (0.1 + pow(swirl, 2.2) * 2.6) + tint * pow(swirl, 6.0) * 7.0;
          color += tint * pow(1.0 - facing, 2.6) * 1.3;
          float shine = pow(max(dot(reflect(-vV, vN), normalize(vec3(0.35, 0.85, 0.4))), 0.0), 26.0);
          color += shine * vec3(1.0, 0.97, 0.9) * 1.3;
          float crack = smoothstep(0.07, 0.0, cells(vP.xy * 2.6 + vP.z * 2.0).y) * cracked;
          color = mix(color, tint * 0.02, crack * 0.7) + crack * vec3(1.0, 0.3, 0.08) * (1.1 + sin(time * 4.0) * 0.5);
          // Each facet takes the light its own way.
          float facet = 0.5 + 0.5 * dot(vN, normalize(vec3(-0.5, 0.75, 0.45)));
          color *= (0.16 + 0.95 * facet * facet) * (0.8 + lit * (0.25 + 0.12 * sin(time * 2.6)));
          gl_FragColor = vec4(color + hit * vec3(1.6, 0.9, 0.7), 1.0);
        }`,
    });
    this.gem = new THREE.Mesh(geometry, this.material);
    this.gem.userData.crystal = this;
    this.ring = new THREE.Mesh(
      new THREE.RingGeometry(0.8, 1.12, 64).rotateX(-Math.PI / 2),
      new THREE.ShaderMaterial({
        transparent: true,
        depthWrite: false,
        side: THREE.DoubleSide,
        blending: THREE.AdditiveBlending,
        uniforms: { time: clock, tint: this.material.uniforms.tint, power: { value: 0.5 } },
        vertexShader: "varying vec2 vAt; void main() { vAt = position.xz; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
        fragmentShader: `uniform float time, power; uniform vec3 tint; varying vec2 vAt; void main() { float r = length(vAt); float a = atan(vAt.y, vAt.x); float line = smoothstep(0.02, 0.0, abs(r - 0.86)) + smoothstep(0.015, 0.0, abs(r - 1.07)); float ticks = step(0.55, fract(a * 7.64 + time * 0.25)) * step(0.91, r) * step(r, 1.02); gl_FragColor = vec4(tint * (line + ticks * 0.55) * power, 1.0); }`,
      }),
    );
    this.ring.position.y = -0.55;
    this.ring.raycast = () => {};
    this.number = label("20", { size: 0.78 });
    this.number.position.y = -0.1;
    this.group.add(this.gem, this.ring, this.number);
    stage.scene.add(this.group);
    this.life = 20;
    this.power = 0.5;
    everyFrame((delta) => {
      const t = clock.value;
      this.gem.rotation.y += delta * (0.35 + this.material.uniforms.hit.value * 3);
      this.group.position.y = this.rest.y + Math.sin(t * 1.2 + (mine ? 0 : 2)) * 0.05;
      this.material.uniforms.hit.value *= Math.exp(-delta * 4);
      this.ring.material.uniforms.power.value += (this.power - this.ring.material.uniforms.power.value) * 0.1;
    });
  }
  get position() {
    return this.group.position;
  }
  color(key) {
    this.key = key;
    this.material.uniforms.tint.value.set(colors[key].light);
  }
  show(life) {
    if (life === this.life) return;
    const hurt = life < this.life;
    this.life = life;
    this.number.write(String(life), life <= 5 ? "#ff9a86" : "#fff");
    const { scale } = this.number;
    const [w, h] = [scale.x, scale.y];
    tween(0.4, (t) => scale.set(w * (1.55 - 0.55 * t), h * (1.55 - 0.55 * t), 1), ease.out);
    this.material.uniforms.cracked.value = clamp((12 - life) / 11);
    if (hurt) this.hit();
  }
  hit() {
    this.material.uniforms.hit.value = 1;
    const back = this.mine ? 0.3 : -0.3;
    tween(0.35, (t, plain) => (this.group.position.z = this.rest.z + Math.sin(plain * Math.PI) * back), ease.linear);
  }
  turn(theirs) {
    this.power = theirs ? 1.5 : 0.35;
    this.material.uniforms.lit.value = theirs ? 1 : 0;
  }
  // Bursts into its faces, which fall away.
  shatter() {
    this.gem.visible = this.ring.visible = this.number.visible = false;
    const points = this.gem.geometry.attributes.position;
    const middle = new THREE.Vector3();
    for (let i = 0; i < points.count; i += 3) {
      middle.set(0, 0, 0);
      const corners = [0, 1, 2].map((k) => new THREE.Vector3().fromBufferAttribute(points, i + k));
      for (const corner of corners) middle.addScaledVector(corner, 1 / 3);
      const shard = new THREE.BufferGeometry().setFromPoints([...corners, corners[0], corners[2], middle.clone().multiplyScalar(0.4), corners[2], corners[1], middle.clone().multiplyScalar(0.4)].map((p) => p.clone().sub(middle)));
      shard.computeVertexNormals();
      const mesh = new THREE.Mesh(shard, this.material.clone());
      mesh.material.side = THREE.DoubleSide;
      mesh.material.uniforms.time = clock;
      mesh.position.copy(this.group.position).add(middle);
      const speed = middle.clone().multiplyScalar(random(5, 11)).add(new THREE.Vector3(0, random(2, 6), 0));
      const spin = new THREE.Vector3(random(-6, 6), random(-6, 6), random(-6, 6));
      this.stage.scene.add(mesh);
      let age = 0;
      everyFrame((delta) => {
        age += delta;
        speed.y -= delta * 9;
        mesh.position.addScaledVector(speed, delta);
        mesh.rotation.x += spin.x * delta;
        mesh.rotation.y += spin.y * delta;
        if (mesh.position.y < 0.05 && speed.y < 0 && Math.abs(mesh.position.x) < 8 && Math.abs(mesh.position.z) < 6) {
          speed.y *= -0.4;
          speed.multiplyScalar(0.7);
        }
        mesh.scale.setScalar(clamp((4.5 - age) / 1.5));
        if (age < 4.5) return true;
        this.stage.scene.remove(mesh);
        shard.dispose();
        mesh.material.dispose();
        return false;
      });
    }
  }
  // Whole again, for the next match.
  mend() {
    this.gem.visible = this.ring.visible = this.number.visible = true;
    this.material.uniforms.cracked.value = 0;
    this.life = 20;
    this.number.write("20");
  }
}
