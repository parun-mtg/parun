// The match as it stands on the stage: each card an actor, each scene
// (Parun.Web.Stage.scene) played out as motion and then settled into place.
import * as THREE from "three";
import { play as sound } from "./audio.js";
import { Card, lying } from "./card.js";
import { Arrow } from "./fx.js";
import { colors, keyOf } from "./palette.js";
import { clamp, ease, everyFrame, wait } from "./util.js";
import { Crystal } from "./world.js";

export const you = "player-0";
export const foe = "player-1";
const sides = { [you]: 1, [foe]: -1 };
// A side's creatures stand in front; behind them, its crystal parts its lands
// from the rest.
const row = { creatures: 1.3, rest: 3.2 };
const pile = { library: [6.35, 3.3], graveyard: [6.5, 1.75], exile: [6.6, 0.55] };

export function createTable(stage, fx) {
  const actors = new Map();
  // The opponent's hand, whose cards nobody sees and so have no ids.
  let unseen = [];
  const crystals = {
    [you]: new Crystal(stage, new THREE.Vector3(0, 0.8, 3.35), true),
    [foe]: new Crystal(stage, new THREE.Vector3(0, 0.8, -3.65), false),
  };
  const libraries = { [you]: new Card(stage, "library"), [foe]: new Card(stage, "library") };
  for (const seat of [you, foe]) {
    const deck = libraries[seat];
    deck.show(null);
    deck.home.quaternion.copy(lying(seat === you ? 0 : Math.PI));
    deck.front.userData.card = deck.reverse.userData.card = undefined;
    deck.front.raycast = deck.reverse.raycast = () => {};
  }
  const table = { actors, crystals, view: null, chosen: new Set(), held: null, hovered: null, aim: null, near: 1 };

  // The camera at its seat, before it sways: what the hand and the stack hang
  // in front of.
  const seat = new THREE.Object3D();
  function place(far, x, y, target) {
    const high = Math.tan((stage.camera.fov * Math.PI) / 360) * far;
    return target.set(x * high, y * high, -far).applyQuaternion(seat.quaternion).add(seat.position);
  }
  const roll = new THREE.Quaternion();
  const axis = new THREE.Vector3(0, 0, 1);
  const facing = (turn = 0) => seat.quaternion.clone().multiply(roll.setFromAxisAngle(axis, turn));

  // Every object in view by its id, with where it is.
  function index(view) {
    const found = new Map();
    for (const { zone, ownerId, cards } of view.zones) for (const card of cards) found.set(card.id, { card, zone, seat: zone === "battlefield" ? (card.controllerId ?? ownerId) : ownerId });
    for (const item of view.stack) {
      const card = item.sourceCard ?? item;
      const shown = item.sourceId && item.sourceId !== item.id ? { ...card, text: item.sourceAbilityText || item.text || card.text, ability: true } : card;
      found.set(item.id, { card: { ...shown, id: item.id, visibility: shown.visibility ?? "visible" }, zone: "stack", seat: item.controllerId, item });
    }
    return found;
  }
  table.find = (id) => table.index?.get(id)?.card;
  table.zoneOf = (id) => table.index?.get(id)?.zone;
  table.cardsIn = (zone, owner) => table.view.zones.find((z) => z.zone === zone && z.ownerId === owner)?.cards ?? [];

  const isCreature = (card) => card.types?.includes("Creature");
  // Where each card belongs. A row shrinks to fit, and like lands lie together.
  function arrange() {
    const { view } = table;
    if (!view) return;
    seat.position.copy(stage.seats.eye);
    seat.quaternion.setFromRotationMatrix(new THREE.Matrix4().lookAt(stage.seats.eye, stage.seats.aim, seat.up));
    const all = table.index;
    const attached = new Map();
    for (const { card, zone } of all.values()) if (zone === "battlefield" && card.attachedTo && all.has(card.attachedTo)) attached.set(card.attachedTo, [...(attached.get(card.attachedTo) ?? []), card.id]);
    for (const [who, side] of Object.entries(sides)) {
      const mine = [...all.values()].filter((at) => at.zone === "battlefield" && at.seat === who && !(at.card.attachedTo && all.has(at.card.attachedTo))).map((at) => at.card);
      const creatures = mine.filter(isCreature).map((card) => [card]);
      const piles = new Map();
      const others = [];
      for (const card of mine.filter((c) => !isCreature(c))) {
        if (!card.types?.includes("Land")) others.push([card]);
        else {
          const key = `${card.identity?.name} ${card.tapped} ${attached.has(card.id)}`;
          piles.set(key, [...(piles.get(key) ?? []), card]);
        }
      }
      const lands = [...piles.values()].sort((a, b) => a[0].identity.name.localeCompare(b[0].identity.name) || a[0].tapped - b[0].tapped);
      spread(creatures, row.creatures * side, side, 1.3, attached, 10.6, 0);
      spread(lands, row.rest * side, side, 0.96, attached, 4.6, -1);
      spread(others, row.rest * side, side, 0.96, attached, 4.2, 1);

      for (const zone of ["graveyard", "exile"]) {
        const cards = [...all.values()].filter((at) => at.zone === zone && at.seat === who);
        cards.forEach(({ card }, i) => {
          const actor = actors.get(card.id);
          if (!actor) return;
          const [x, z] = pile[zone];
          actor.home.position.set(x + Math.sin(i * 7) * 0.05, 0.03 + i * 0.024, z * side + Math.cos(i * 5) * 0.04);
          actor.home.quaternion.copy(lying(Math.sin(i * 3) * 0.09 + (side < 0 ? Math.PI : 0)));
          actor.home.scale = zone === "exile" ? 0.72 : 0.92;
          actor.dim = zone === "exile" ? 0.75 : 0.25;
          actor.group.visible = i >= cards.length - 5;
        });
      }
      const size = view.zones.find((z) => z.zone === "library" && z.ownerId === who)?.count ?? 0;
      const deck = libraries[who];
      deck.group.visible = size > 0;
      const thick = Math.max(size * 0.0135, 0.02);
      deck.body.scale.z = thick / 0.022;
      deck.front.position.z = thick / 2 + 0.002;
      deck.home.position.set(pile.library[0], thick / 2, pile.library[1] * side);
      deck.home.scale = 0.92;
    }

    const hand = table.cardsIn("hand", you).map((card) => actors.get(card.id)).filter(Boolean);
    // On a narrow screen, which sees more of the sky, the hand hangs nearer.
    table.near = Math.sqrt(Math.tan(Math.PI / 10) / Math.tan((stage.camera.fov * Math.PI) / 360));
    const room = Math.min(stage.camera.aspect * 1.15, 1.95);
    const step = Math.min(0.37, room / Math.max(hand.length, 1));
    hand.forEach((actor, i) => {
      const off = i - (hand.length - 1) / 2;
      const up = actor === table.hovered && !table.held;
      actor.slot = off * step;
      const far = table.near * 7 - i * 0.03 - (up ? 0.9 : 0);
      // Risen, its whole face shows from the bottom edge up.
      const tall = (0.7 * 1.15) / (far * Math.tan((stage.camera.fov * Math.PI) / 360));
      place(far, off * step, (up ? tall - 1.01 : -0.99) - off * off * 0.006, actor.home.position);
      actor.home.quaternion.copy(facing(up ? 0 : -off * 0.045));
      actor.home.scale = up ? 1.15 : 0.92;
      actor.dim = actor.sick = 0;
      actor.unshadowed = true;
    });
    unseen.forEach((actor, i) => {
      const off = i - (unseen.length - 1) / 2;
      place(13.5 - i * 0.03, off * 0.16, 1.0 - off * off * 0.004, actor.home.position);
      actor.home.quaternion.copy(facing(Math.PI + off * 0.05));
      actor.home.scale = 1.05;
      actor.unshadowed = true;
    });
    // The top of the stack is nearest, those under it behind.
    view.stack.forEach((item, i) => {
      const actor = actors.get(item.id);
      if (!actor) return;
      place(9.2 + i * 0.5, Math.min(stage.camera.aspect * 0.62, 1.1) - i * 0.07, 0.16 + i * 0.12, actor.home.position);
      actor.home.quaternion.copy(facing(-0.02 - i * 0.03));
      actor.home.scale = 1.42;
      actor.dim = i ? 0.35 : 0;
      actor.sick = 0;
      actor.unshadowed = true;
    });
  }
  table.arrange = arrange;
  addEventListener("resize", arrange);

  // In the middle of the table, or from its crystal out to one side.
  function spread(groups, z, side, most, attached, wide, aside) {
    const stacked = 0.24;
    const gap = 1.44;
    const length = groups.reduce((sum, group) => sum + gap + (group.length - 1) * stacked, 0);
    const scale = Math.min(most, wide / Math.max(length, 1));
    let x = (-length / 2) * scale + aside * (1.15 + (length / 2) * scale);
    for (const group of groups) {
      group.forEach((card, i) => {
        const actor = actors.get(card.id);
        if (!actor) return;
        const fighting = card.isAttacking || table.chosen.has(card.id);
        const near = isCreature(card) && fighting ? -0.42 * side : 0;
        actor.home.position.set(x + (gap / 2 + i * stacked) * scale, 0.03 + i * 0.03 + (fighting ? 0.3 : 0), z + near);
        actor.home.quaternion.copy(lying(card.tapped ? -0.3 : 0));
        actor.home.scale = scale;
        actor.dim = card.tapped && !card.isAttacking ? 0.6 : 0;
        actor.sick = card.summoningSick && isCreature(card) ? 1 : 0;
        actor.unshadowed = false;
        actor.group.visible = true;
        (attached.get(card.id) ?? []).forEach((id, k) => {
          const rider = actors.get(id);
          if (!rider) return;
          rider.home.position.copy(actor.home.position).add(new THREE.Vector3(0.2 * (k + 1), -0.012 * (k + 1), -0.34 * (k + 1)).multiplyScalar(scale));
          rider.home.position.y = Math.max(rider.home.position.y, 0.014);
          actor.home.position.y += 0.03;
          rider.home.quaternion.copy(actor.home.quaternion);
          rider.home.scale = scale * 0.92;
          rider.dim = actor.dim;
          rider.sick = 0;
          rider.unshadowed = false;
        });
      });
      x += (gap + (group.length - 1) * stacked) * scale;
    }
  }

  // What lies where: an id's place on the table, a player's being their crystal.
  table.placeOf = (id) => crystals[id]?.position ?? actors.get(id)?.position;

  function born(id, from, card) {
    const actor = new Card(stage, id);
    actor.show(card ?? null);
    actor.group.position.copy(from);
    actor.group.scale.setScalar(0.9);
    actor.group.quaternion.copy(lying());
    actors.set(id, actor);
    return actor;
  }
  // A card face down in this player's hand or library, about to be seen.
  function outOf(zone, who, id) {
    if (zone === "hand" && who === foe && unseen.length) {
      const actor = unseen.splice(Math.floor(unseen.length / 2), 1)[0];
      actor.id = id;
      actors.set(id, actor);
      return actor;
    }
    return born(id, libraries[who].position.clone().setY(0.6));
  }

  // Strikes land an attacker at a time: it lunges, and what fights it hits back.
  async function fight(blows) {
    const before = table.index;
    const sets = new Map();
    for (const blow of blows) {
      const attacker = before?.get(blow.source)?.card.isAttacking ? blow.source : blow.target;
      sets.set(attacker, [...(sets.get(attacker) ?? []), blow]);
    }
    for (const [id, hits] of sets) {
      const actor = actors.get(id);
      const out = hits.find((hit) => hit.source === id);
      const aim = out ? table.placeOf(out.target) : null;
      if (actor && aim) {
        const from = actor.position.clone();
        const back = from.clone().add(from.clone().sub(aim).setY(0).normalize().multiplyScalar(0.5)).setY(0.9);
        await actor.fly(back, 0.2, { curve: ease.out });
        const reach = aim.clone().lerp(from, crystals[out.target] ? 0.12 : 0.28).setY(0.5);
        await actor.fly(reach, 0.13, { curve: ease.in });
      }
      const power = Math.max(...hits.map((hit) => hit.amount));
      sound(power >= 5 ? "boom" : "hit");
      for (const hit of hits) wound(hit);
      if (aim) {
        fx.slam(aim, 0xffb070, power / 5);
        stage.split(clamp(power / 8));
      }
      await wait(0.16);
      if (actor) {
        await actor.fly(actor.home.position, 0.26, { curve: ease.out });
        actor.held = false;
      }
    }
  }
  function wound({ target, amount }) {
    const at = table.placeOf(target);
    if (!at) return;
    fx.number(at, `-${amount}`, "#ff5a3c", 1 + Math.min(amount, 8) * 0.06);
    fx.burst(at, 0xff5a2a, { count: 30 + amount * 8 });
    if (crystals[target]) hurt(target, amount);
    else actors.get(target)?.flash();
  }
  function hurt(who, amount) {
    crystals[who].show(crystals[who].life - amount);
    crystals[who].hit();
    if (who === you) stage.hurt(clamp(0.25 + amount * 0.09));
  }

  async function bolts(blows) {
    await Promise.all(
      blows.map(async (blow, i) => {
        const from = table.placeOf(blow.source) ?? spot(blow.source);
        const to = table.placeOf(blow.target);
        if (!to) return;
        await wait(i * 0.09);
        if (from) {
          sound("bolt");
          const source = table.index?.get(blow.source)?.card ?? table.coming?.get(blow.source)?.card;
          await fx.bolt(from.clone(), to.clone(), source ? keyOf(source) : "R", blow.amount);
        }
        sound("boom");
        wound(blow);
      }),
    );
  }
  // Where something that has since left was last.
  const lastAt = new Map();
  const spot = (id) => lastAt.get(id);

  // One card's move between zones.
  async function move({ from, to, fromZone, toZone }, next, drawn) {
    const was = table.index?.get(from);
    const will = next.get(to);
    const who = will?.seat ?? was?.seat ?? (will?.card.ownerId || foe);
    let actor = actors.get(from);
    if (actor) lastAt.set(to, actor.position.clone());
    // Into the opponent's hand or a library, it is seen no more.
    if (!will && (toZone === "hand" || toZone === "library")) {
      if (actor) {
        actors.delete(from);
        if (toZone === "hand") {
          actor.show(null, "full");
          actor.light(0);
          unseen.push(actor);
        } else {
          actor.show(null, "full");
          actor.fly(libraries[who].position.clone().setY(0.5), 0.45, { rise: 1 }).then(() => actor.remove());
        }
        sound("draw");
      }
      return;
    }
    if (!actor) {
      if (!will && toZone !== "graveyard") return;
      actor = outOf(fromZone, who, to);
    }
    actors.delete(from);
    actors.set(to, actor);
    actor.id = to;
    actor.light(0);
    const color = colors[keyOf(will?.card ?? was?.card ?? { types: [], subtypes: [], color: "" })].light;
    if (toZone === "battlefield") actor.arriving = true;
    else if (toZone === "stack") {
      actor.show(will?.card ?? null, "full");
      actor.home.speed = 7;
      sound("cast");
      fx.rise(actor.position, color, { count: 60, tall: 2.6 });
    } else if (toZone === "hand") {
      actor.home.speed = 6;
      actor.show(will.card, "full");
      await wait(drawn ? 0.13 : 0);
      sound("draw");
    } else if (fromZone === "battlefield") {
      sound("die");
      fx.rise(actor.position, toZone === "exile" ? 0xffffff : color, { count: 70, tall: 2.2, life: 1.4 });
      const ending = actor.dissolve(0.75).then(() => {
        if (!actors.has(to)) return;
        actor.show(will?.card ?? actor.view, "full");
        actor.home.scale ||= 1;
        actor.settle();
        actor.held = false;
        return actor.appear(0.5);
      });
      actor.ending = ending;
      await wait(0.28);
    } else if (toZone === "graveyard" && fromZone === "stack") {
      // A spell spent.
      fx.burst(actor.position, color, { count: 40, speed: 2.4, fall: 0.5 });
      actor.home.speed = 6;
    }
  }

  async function happen(events, next) {
    table.coming = next;
    for (let i = 0; i < events.length; ) {
      const event = events[i];
      if (event.type === "damage") {
        let end = i;
        // The damage dealt at once, whatever life it cost logged between.
        const blows = [];
        while (events[end] && (events[end].type === "life" || (events[end].type === "damage" && events[end].combat === event.combat))) {
          if (events[end].type === "damage") blows.push(events[end]);
          else if (!owed(events[end], blows)) changed(events[end]);
          end++;
        }
        await (event.combat ? fight(blows) : bolts(blows));
        i = end;
        continue;
      }
      if (event.type === "life") changed(event);
      else if (event.type === "countered") {
        const actor = actors.get(event.id);
        if (actor) {
          sound("counter");
          actor.flash(2);
          fx.burst(actor.position, 0x66c8ff, { count: 140, speed: 6, fall: 1 });
          stage.shake(0.35);
          await wait(0.35);
        }
      } else if (event.type === "move") await move(event, next, event.fromZone === "library" && event.toZone === "hand");
      i++;
    }
  }
  // Whether damage already shown is what this life was lost to (CR 120.3a).
  function owed({ player, amount }, blows) {
    const blow = blows.find((b) => b.target === player && b.amount === -amount && !b.paid);
    if (blow) blow.paid = true;
    return Boolean(blow);
  }
  function changed({ player, amount }) {
    const crystal = crystals[player];
    if (!crystal) return;
    if (amount > 0) {
      sound("gain");
      crystal.show(crystal.life + amount);
      fx.rise(crystal.position, 0x8dffb0, { count: 50 });
      fx.number(crystal.position, `+${amount}`, "#8dffa0");
    } else {
      hurt(player, -amount);
      fx.number(crystal.position, `${amount}`, "#ff5a3c");
    }
  }

  // Plays a scene and leaves the stage as its view says.
  table.play = async ({ view, events }) => {
    const next = index(view);
    const before = table.view;
    await happen(events, next);
    table.view = view;
    table.index = next;
    table.chosen.clear();
    for (const id of [you, foe]) crystals[id].show(view.players.find((player) => player.id === id).life);

    // The opponent's hand is only as many backs as it holds.
    const held = view.zones.find((zone) => zone.zone === "hand" && zone.ownerId === foe)?.count ?? 0;
    while (unseen.length > held) unseen.pop().remove();
    while (unseen.length < held) {
      const actor = new Card(stage, "unseen");
      actor.show(null);
      actor.front.raycast = actor.reverse.raycast = () => {};
      actor.group.position.copy(libraries[foe].position);
      actor.group.quaternion.copy(lying(Math.PI));
      actor.home.speed = 5;
      unseen.push(actor);
    }
    const arrivals = [];
    for (const [id, { card, zone, item }] of next) {
      const mode = zone === "battlefield" ? "tile" : "full";
      let actor = actors.get(id);
      if (!actor) {
        const source = item && table.placeOf(item.sourceId);
        actor = born(id, source ?? libraries[next.get(id).seat]?.position ?? new THREE.Vector3(), card);
        if (zone === "battlefield") actor.arriving = "new";
        else if (source) {
          sound("cast");
          actor.group.scale.setScalar(0.3);
          fx.rise(source, colors[keyOf(card)].light, { count: 40, tall: 2 });
        }
      }
      if (actor.arriving) arrivals.push(actor);
      else if (!actor.ending || zone === "battlefield") actor.show(card, mode);
      actor.coming = card;
      delete actor.front.raycast;
    }
    for (const [id, actor] of actors)
      if (!next.has(id)) {
        actors.delete(id);
        Promise.resolve(actor.ending).then(() => actor.dissolve(0.45)).then(() => actor.remove());
      }
    arrange();
    await Promise.all(arrivals.map((actor, i) => land(actor, i)));
    for (const actor of actors.values()) if (actor.home.speed < 9 && !actor.arriving) actor.home.speed = 9;
    if (!before) for (const deck of Object.values(libraries)) deck.settle();
    point(view);
    stage.war(view.step.startsWith("combat") && view.step !== "combatBegin" && [...next.values()].some((at) => at.card.isAttacking));
    stage.active(view.activePlayerId === you);
    for (const id of [you, foe]) crystals[id].turn(view.activePlayerId === id);
  };

  // A permanent lands: a spell or card from above, a token out of the air.
  async function land(actor, i) {
    const card = actor.coming;
    const color = colors[keyOf(card)].light;
    await wait(i * 0.12);
    if (actor.arriving === "new") {
      actor.show(card, "tile");
      actor.settle();
      fx.rise(actor.home.position, color, { count: 50 });
      sound("land");
      actor.arriving = false;
      await actor.appear(0.5);
      return;
    }
    const power = isCreature(card) ? Number(card.power) || 1 : 0;
    const above = actor.home.position.clone().setY(1.5 + power * 0.14);
    await actor.fly(above, 0.3, { curve: ease.out, scale: actor.home.scale * 1.2 });
    actor.show(card, "tile");
    await actor.fly(actor.home.position, 0.15, { curve: ease.in });
    actor.held = false;
    actor.arriving = false;
    sound(power >= 4 ? "slam" : "land");
    fx.slam(actor.home.position, color, power ? clamp(power / 6, 0.3, 1.6) : 0.1);
    actor.flash(power >= 4 ? 1.1 : 0.4);
  }

  // Arrows from each thing on the stack to its targets, and from each blocker
  // to what it blocks.
  const arrows = new Map();
  function point(view) {
    const wanted = new Map();
    for (const item of view.stack) for (const target of item.targets) wanted.set(`${item.id} ${target.id}`, [item.id, target.id, item.controllerId === you ? 0x66d0ff : 0xff5038]);
    for (const { blockerId, attackerId } of view.combatAssignments) wanted.set(`${blockerId} ${attackerId}`, [blockerId, attackerId, 0xffc050]);
    table.point(wanted);
  }
  table.point = (wanted) => {
    for (const [key, { arrow }] of arrows)
      if (!wanted.has(key)) {
        arrow.remove();
        arrows.delete(key);
      }
    for (const [key, [from, to, color]] of wanted) if (!arrows.has(key)) arrows.set(key, { arrow: new Arrow(stage, color), from, to });
  };
  // The arrow that follows the pointer while something is aimed.
  let aiming = null;
  const raised = (at) => at.clone().setY(Math.max(at.y, 0.1) + 0.12);
  everyFrame(() => {
    for (const { arrow, from, to } of arrows.values()) {
      const [a, b] = [table.placeOf(from), table.placeOf(to)];
      arrow.mesh.visible = Boolean(a && b);
      if (a && b) arrow.point(raised(a), raised(b));
    }
    const from = table.aim && table.placeOf(table.aim.from);
    if (from) {
      aiming ??= new Arrow(stage, table.aim.color);
      aiming.tint(table.aim.color);
      aiming.point(raised(from), table.aim.to ? raised(table.aim.to) : table.under(0.2), 0.42);
    } else if (aiming) {
      aiming.remove();
      aiming = null;
    }
  });

  // What the pointer is over.
  const ray = new THREE.Raycaster();
  table.pick = () => {
    // Along the bottom, the card whose place in the hand this is, risen or not.
    if (stage.pointer.y < -0.71) {
      const x = stage.pointer.x * stage.camera.aspect;
      const near = (table.view ? table.cardsIn("hand", you) : [])
        .map((card) => actors.get(card.id))
        .filter((actor) => actor && Math.abs(actor.slot - x) < 0.21)
        .sort((a, b) => Math.abs(a.slot - x) - Math.abs(b.slot - x))[0];
      if (near) return { id: near.id, actor: near };
    }
    ray.setFromCamera(stage.pointer, stage.camera);
    const meshes = [crystals[you].gem, crystals[foe].gem];
    for (const actor of actors.values()) if (actor.group.visible && actor !== table.held) meshes.push(actor.front, actor.reverse);
    const hit = ray.intersectObjects(meshes, false)[0]?.object.userData;
    if (hit?.card) return { id: hit.card.id, actor: hit.card };
    if (hit?.crystal) return { id: hit.crystal.mine ? you : foe, crystal: hit.crystal };
    return null;
  };
  const ground = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
  // The point on the table under the pointer, this high.
  table.under = (high = 0) => {
    ray.setFromCamera(stage.pointer, stage.camera);
    ground.constant = -high;
    return ray.ray.intersectPlane(ground, new THREE.Vector3()) ?? new THREE.Vector3();
  };
  // The point this far in front of the camera under the pointer.
  table.before = (far) => {
    ray.setFromCamera(stage.pointer, stage.camera);
    return ray.ray.at(far, new THREE.Vector3());
  };
  // A place on the stage as a point on the page.
  table.onPage = (at) => {
    const p = at.clone().project(stage.camera);
    return [((p.x + 1) / 2) * innerWidth, ((1 - p.y) / 2) * innerHeight];
  };
  table.unlit = () => {
    for (const actor of actors.values()) actor.light(0);
    for (const id of [you, foe]) crystals[id].turn(table.view?.activePlayerId === id);
  };

  // Clears the stage for another match.
  table.clear = () => {
    for (const actor of [...actors.values(), ...unseen]) actor.remove();
    actors.clear();
    unseen = [];
    table.point(new Map());
    table.view = table.index = table.hovered = table.held = table.aim = null;
    table.chosen.clear();
    lastAt.clear();
    for (const id of [you, foe]) crystals[id].mend();
  };
  table.reveal = (on) => {
    for (const id of [you, foe]) {
      crystals[id].group.visible = on;
      libraries[id].group.visible = on && Boolean(table.view);
      libraries[id].shadow.visible = on;
    }
  };
  return table;
}
