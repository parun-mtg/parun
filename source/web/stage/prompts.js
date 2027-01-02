// The player's hand on the stage: each question (Parun.Web.Manabrew.Ask) asked
// with the cards themselves where it can be, else with a panel.
import { play as sound } from "./audio.js";
import { element } from "./util.js";
import { foe, you } from "./table.js";
import { symbol } from "./palette.js";

const playable = 0x3dffb0;
const aimed = 0xff4a30;
const kind = 0xffd860;
const ready = 0xffffff;

export function createPrompts(stage, table, hud, options) {
  // What the pointer does to the question now open: `lit` colors what it may
  // pick, `pick` takes a click on it and `drop` a drag of it let go.
  let open = null;
  let pressed = null;
  let over = null;

  function light() {
    table.unlit();
    if (!open?.lit) return;
    for (const [id, actor] of table.actors) {
      const glow = open.lit(id);
      if (glow) actor.light(...glow);
    }
    for (const id of [you, foe]) if (open.lit(id)) table.crystals[id].power = 3;
  }

  function hover() {
    const at = pressed?.dragging ? null : table.pick();
    const actor = at?.actor ?? null;
    if (actor !== over) {
      if (over) over.hovered = false;
      over = actor;
      if (actor) {
        actor.hovered = true;
        if (table.zoneOf(actor.id) === "hand") sound("hover");
      }
    }
    const inHand = actor && table.zoneOf(actor.id) === "hand" ? actor : null;
    if (inHand !== table.hovered && !pressed?.dragging) {
      table.hovered = inHand;
      table.arrange();
    }
    const card = actor && !inHand ? table.find(actor.id) : null;
    hud.look(card?.visibility === "visible" || card?.identity?.name ? card : null, innerWidth / 2 < table.onPage(actor?.position ?? stage.look.aim)[0]);
    stage.canvas.style.cursor = at && open?.lit?.(at.id) ? "pointer" : "";
  }
  stage.canvas.addEventListener("pointerleave", () => hud.look(null));
  stage.canvas.addEventListener("pointermove", (event) => {
    if (pressed && !pressed.dragging && Math.hypot(event.clientX - pressed.x, event.clientY - pressed.y) > 10 && open?.drag?.(pressed.id)) {
      pressed.dragging = true;
      const actor = table.actors.get(pressed.id);
      if (table.zoneOf(pressed.id) === "hand") {
        table.held = actor;
        table.hovered = null;
        actor.held = true;
        table.arrange();
      } else table.aim = { from: pressed.id, color: open.color };
    }
    if (table.held) {
      const at = table.before(table.near * 6.4);
      table.held.position.lerp(at, 0.55);
      table.held.group.quaternion.slerp(table.held.home.quaternion, 0.2);
      table.held.light(event.clientY < innerHeight * 0.66 ? 2.2 : 1, playable);
    } else if (stage.pointer) hover();
  });
  stage.canvas.addEventListener("pointerdown", (event) => {
    stage.pointer.set((event.clientX / innerWidth) * 2 - 1, 1 - (event.clientY / innerHeight) * 2);
    hover();
    const at = table.pick();
    pressed = at && { id: at.id, x: event.clientX, y: event.clientY };
  });
  addEventListener("pointerup", (event) => {
    const was = pressed;
    pressed = null;
    if (!was) return;
    if (!was.dragging) {
      if (open?.lit?.(was.id)) {
        sound("click");
        open.pick(was.id);
      } else if (["graveyard", "exile"].includes(table.zoneOf(was.id))) browse(was.id);
      return;
    }
    const held = table.held;
    table.held = table.aim = null;
    if (held) {
      held.held = false;
      if (event.clientY < innerHeight * 0.66) open?.pick(was.id);
      else table.arrange();
      light();
    } else {
      const onto = table.pick();
      if (onto) open?.drop?.(was.id, onto.id);
      refresh?.();
    }
  });
  let refresh = null;

  // A pile looked through.
  function browse(id) {
    const { zone, seat } = table.index.get(id);
    const cards = [...table.cardsIn(zone, seat)].reverse();
    const was = hud.primary;
    const back = [...document.querySelector(".veil").childNodes];
    if (back.length) return;
    hud.open(`${seat === you ? "Your" : "Their"} ${zone}`, element("div", "cards", ...cards.map(hud.face)), [
      [
        "Back",
        () => {
          hud.close();
          hud.primary = was;
        },
        "main",
      ],
    ]);
  }

  // Cards to choose among, clicked in and out.
  function chooseCards(title, cards, least, most, done, { cancel } = {}) {
    const picked = [];
    const shown = cards.map((card) => {
      const face = hud.face(card);
      face.onclick = () => {
        sound("click");
        const at = picked.indexOf(card.id);
        if (at >= 0) picked.splice(at, 1);
        else {
          if (most === 1) picked.length = 0;
          if (picked.length < most) picked.push(card.id);
        }
        update();
      };
      return face;
    });
    const row = hud.open(title, element("div", "cards", ...shown), [["Choose", () => done([...picked]), "main"], cancel && ["Cancel", cancel]]);
    const update = () => {
      shown.forEach((face, i) => face.classList.toggle("picked", picked.includes(cards[i].id)));
      const button = row.querySelector(".main");
      button.disabled = picked.length < least;
      button.textContent = picked.length < least ? `Choose ${least}` : picked.length ? "Done" : "Choose none";
    };
    update();
  }
  const words = (input, otherwise) => input.presentation?.title ?? otherwise;

  // Each kind of question: given its input, how to answer it and the whole of
  // what was asked.
  const kinds = {
    mulligan({ handCardIds, mulliganCount }, answer) {
      hud.open(
        mulliganCount ? `Your next hand (one of ${7 - mulliganCount})` : "Your opening hand",
        element("div", "cards", ...handCardIds.map((id) => hud.face(table.find(id)))),
        [
          ["Keep", () => answer({ type: "mulliganDecision", keep: true }), "main"],
          ["Mulligan", () => answer({ type: "mulliganDecision", keep: false })],
        ],
        mulliganCount ? `If you keep it, you put ${mulliganCount} on the bottom of your library.` : "",
      );
    },
    mulliganPutBack({ cards, count }, answer) {
      chooseCards(`Put ${count} on the bottom of your library`, cards, count, count, (cardIds) => answer({ type: "mulliganPutBackDecision", cardIds }));
    },
    chooseStartingPlayer(_, answer) {
      answer({ type: "chooseStartingPlayerDecision", playerId: you });
    },
    chooseAction({ actions }, answer, { refused }) {
      const { view } = table;
      const mine = view.activePlayerId === you;
      const quiet = view.stack.length === 0;
      if (options.ending === view.turn && mine && quiet) return answer({ type: "pass" });
      const by = new Map();
      for (const action of actions) by.set(action.cardId, [...(by.get(action.cardId) ?? []), action]);
      const lively = (id) => by.get(id)?.some((action) => !action.isManaAbility);
      const act = (action) => answer({ type: "act", actionId: action.id });
      open = {
        color: playable,
        lit: (id) => (lively(id) ? [table.zoneOf(id) === "hand" ? 0.8 : 1, playable] : options.control && by.has(id) ? [0.3, ready] : null),
        drag: (id) => by.has(id) && table.zoneOf(id) === "hand",
        pick(id) {
          const choices = by.get(id) ?? [];
          if (choices.length === 1) return act(choices[0]);
          const at = table.onPage(table.placeOf(id));
          hud.menu(
            at,
            choices.map((action) => [action.label ?? action.description, () => act(action)]),
          );
        },
      };
      const fighters = table.cardsIn("battlefield", you).some((card) => card.types?.includes("Creature") && !card.tapped && (!card.summoningSick || card.keywords.includes("Haste")));
      const pass = () => answer({ type: "pass" });
      const next = !quiet ? "Resolve" : !mine ? "Pass" : view.step === "main1" ? (fighters ? "To combat" : "End turn") : view.step === "main2" || view.step === "endOfTurn" ? "End turn" : "Pass";
      const end = () => {
        options.ending = view.turn;
        pass();
      };
      const title = !quiet ? "Respond, or let it resolve" : mine ? "Your move" : "You may act";
      hud.ask(title, [[next, next === "End turn" ? end : pass, "main"], mine && quiet && next !== "End turn" && ["End turn", end]], refused);
    },
    payManaCost({ cardName, manaCost, canConfirmFromPool, cancellable, actions }, answer, { refused }) {
      const by = new Map(actions.map((action) => [action.cardId, action]));
      open = { lit: (id) => (by.has(id) ? [1.2, kind] : null), pick: (id) => answer({ type: "act", actionId: by.get(id).id }) };
      const cost = element("span", "cost");
      for (const [, text] of manaCost.matchAll(/\{([^}]+)\}/g)) cost.append(pip(text));
      hud.ask(element("span", "", `Pay for ${cardName} `, cost), [["Pay", () => answer({ type: "pay", auto: !canConfirmFromPool }), "main"], cancellable && ["Cancel", () => answer({ type: "cancel" })]], refused);
    },
    chooseAttackers({ attackers, error }, answer, { refused }) {
      const { view } = table;
      const by = new Map(attackers.map((attacker) => [attacker.attackerId, attacker]));
      const sent = new Map(attackers.filter((a) => a.mustAttack).map((a) => [a.attackerId, a.validTargetIds[0]]));
      const go = () => {
        open = null;
        answer({ type: "declareAttackers", assignments: [...sent].map(([attackerId, targetId]) => ({ attackerId, targetId })) });
      };
      if (options.ending === view.turn && sent.size === 0) return go();
      const show = () => {
        table.chosen = new Set(sent.keys());
        table.arrange();
        light();
        table.point(new Map([...sent].map(([from, to]) => [`${from} ${to}`, [from, to, aimed]])));
        const all = sent.size === by.size;
        hud.ask(
          "Choose attackers",
          [
            [sent.size ? `Attack with ${sent.size}` : "No attack", go, "main"],
            !all && [
              "All in",
              () => {
                for (const [id, { validTargetIds }] of by) if (!sent.has(id)) sent.set(id, validTargetIds[0]);
                show();
              },
            ],
          ],
          refused ?? error,
        );
      };
      open = {
        color: aimed,
        lit: (id) => (by.has(id) ? (sent.has(id) ? [2, aimed] : [1, kind]) : pressed?.dragging && by.get(pressed.id)?.validTargetIds.includes(id) ? [1.5, aimed] : null),
        drag: (id) => by.has(id),
        drop(id, onto) {
          if (by.get(id)?.validTargetIds.includes(onto)) sent.set(id, onto);
          show();
        },
        pick(id) {
          const { validTargetIds, mustAttack } = by.get(id);
          if (sent.has(id)) {
            if (!mustAttack) sent.delete(id);
          } else if (validTargetIds.length > 1)
            return hud.menu(
              table.onPage(table.placeOf(id)),
              validTargetIds.map((target) => [
                target === foe ? "Attack your opponent" : `Attack ${table.find(target)?.identity.name}`,
                () => {
                  sent.set(id, target);
                  show();
                },
              ]),
            );
          else sent.set(id, validTargetIds[0]);
          show();
        },
      };
      refresh = show;
      show();
    },
    chooseBlockers({ attackers, availableBlockerIds, error }, answer, { refused }) {
      const allowed = (blocker, attacker) => attackers.find((a) => a.attackerId === attacker)?.validBlockerIds.includes(blocker);
      const blocks = [];
      let picking = null;
      const show = () => {
        table.aim = picking && { from: picking, color: kind };
        table.chosen = new Set(blocks.map(([blocker]) => blocker));
        table.arrange();
        light();
        table.point(new Map(blocks.map(([from, to]) => [`${from} ${to}`, [from, to, kind]])));
        hud.ask(
          picking ? "Choose what it blocks" : "Choose blockers",
          [
            [
              blocks.length ? "Block" : "No blocks",
              () => {
                open = table.aim = null;
                answer({ type: "declareBlockers", assignments: blocks.map(([blockerId, attackerId]) => ({ blockerId, attackerId })) });
              },
              "main",
            ],
          ],
          refused ?? error,
        );
      };
      const block = (blocker, attacker) => {
        picking = null;
        if (allowed(blocker, attacker) && !blocks.some(([b, a]) => b === blocker && a === attacker)) blocks.push([blocker, attacker]);
        show();
      };
      open = {
        color: kind,
        lit(id) {
          const from = picking ?? (pressed?.dragging && pressed.id);
          if (from && allowed(from, id)) return [2, aimed];
          if (availableBlockerIds.includes(id)) return [id === picking ? 2 : 1, kind];
          return null;
        },
        drag: (id) => availableBlockerIds.includes(id),
        drop: block,
        pick(id) {
          if (picking && allowed(picking, id)) return block(picking, id);
          const at = blocks.findIndex(([blocker]) => blocker === id);
          if (at >= 0) blocks.splice(at, 1);
          else picking = picking === id || !availableBlockerIds.includes(id) ? null : id;
          show();
        },
      };
      refresh = show;
      show();
    },
    chooseBoardTargets(input, answer, { refused, sourceId }) {
      const { candidates, hostile, minTargets, maxTargets, cancellable } = input;
      const title = words(input, "Choose a target");
      const cancel = cancellable ? () => answer({ type: "cancel" }) : null;
      const done = (ids) => {
        open = table.aim = null;
        answer({ type: "boardTargets", chosen: ids.map((id) => candidates.find((candidate) => candidate.id === id)).map(({ kind: what, id }) => ({ kind: what, id })) });
      };
      const away = candidates.filter(({ kind: what, id }) => what !== "player" && !["battlefield", "stack"].includes(table.zoneOf(id)));
      if (away.length && away.length === candidates.length)
        return chooseCards(
          title,
          candidates.map(({ id }) => table.find(id)),
          minTargets,
          maxTargets,
          done,
          { cancel },
        );
      const picked = new Set();
      const ids = new Set(candidates.map(({ id }) => id));
      const color = hostile ? aimed : playable;
      const show = () => {
        light();
        const from = table.placeOf(sourceId) ? sourceId : table.view.stack[0]?.id;
        table.aim = picked.size < maxTargets && from ? { from, color } : null;
        hud.ask(title, [(minTargets !== maxTargets || maxTargets !== 1) && picked.size >= minTargets && [picked.size ? "Done" : "No targets", () => done([...picked]), "main"], cancel && ["Cancel", cancel]], refused);
      };
      open = {
        color,
        lit: (id) => (ids.has(id) ? [picked.has(id) ? 2.6 : 1.3, color] : null),
        pick(id) {
          if (picked.has(id)) picked.delete(id);
          else if (picked.size < maxTargets) picked.add(id);
          if (maxTargets === 1 && picked.size === 1) return done([...picked]);
          show();
        },
      };
      show();
    },
    chooseCards(input, answer) {
      chooseCards(words(input, "Choose cards"), input.cards, input.min, input.max, (chosenCardIds) => answer({ type: "chooseCardsDecision", chosenCardIds }));
    },
    chooseBoolean(input, answer, { source }) {
      const choose = (value) => answer({ type: "decision", value });
      hud.open(words(input, "Well?"), source?.identity?.name ? element("div", "cards", hud.face(source)) : null, [
        [input.confirmLabel ?? "Yes", () => choose(true), "main"],
        [input.denyLabel ?? "No", () => choose(false)],
      ]);
    },
    chooseFromSelection(input, answer, { source }) {
      const { options: offered, minTotal, maxTotal } = input;
      const picked = [];
      const total = () => picked.reduce((sum, i) => sum + (offered[i].weight ?? 1), 0);
      const done = () => answer({ type: "selectionDecision", chosenIndices: picked });
      const single = minTotal === 1 && maxTotal === 1;
      const body = element("div", "options", ...(source?.identity?.name ? [element("div", "cards", hud.face(source))] : []));
      const rows = offered.map(({ label, canRepeat }, i) =>
        hud.button(label, "option", () => {
          if (picked.includes(i) && !canRepeat) picked.splice(picked.indexOf(i), 1);
          else if (total() + (offered[i].weight ?? 1) <= maxTotal) picked.push(i);
          if (single) return done();
          update();
        }),
      );
      body.append(element("div", "list", ...rows));
      const row = hud.open(words(input, "Choose"), body, [!single && ["Done", done, "main"]]);
      const update = () => {
        rows.forEach((button, i) => {
          const times = picked.filter((j) => j === i).length;
          button.classList.toggle("picked", times > 0);
          button.dataset.times = times > 1 ? `×${times}` : "";
        });
        const button = row.querySelector(".main");
        if (button) button.disabled = total() < minTotal;
      };
      update();
    },
    chooseColor(input, answer) {
      const body = element(
        "div",
        "colors",
        ...input.validColors.map((color) => {
          const button = element("button", "pip", pip(color, 72));
          button.type = "button";
          button.onclick = () => answer({ type: "colorDecision", chosenColors: { [color]: 1 } });
          return button;
        }),
      );
      hud.open(words(input, "Choose a color"), body, []);
    },
    chooseNumber(input, answer) {
      let chosen = input.max <= 30 ? input.max : input.min;
      const shown = element("output", "number", String(chosen));
      const slide = element("input", "");
      Object.assign(slide, { type: "range", min: input.min, max: Math.min(input.max, Math.max(input.min + 40, 40)), value: chosen });
      slide.oninput = () => {
        chosen = Number(slide.value);
        shown.textContent = slide.value;
      };
      hud.open(words(input, "Choose a number"), element("div", "amount", shown, slide), [["Choose", () => answer({ type: "numberDecision", chosenNumber: chosen }), "main"]]);
    },
    chooseCombatDamageAssignment({ attackerId, blockerIds, defenderId, totalDamage, attackerHasDeathtouch }, answer) {
      const to = [...blockerIds, ...(defenderId ? [defenderId] : [])];
      const given = new Map(to.map((id) => [id, 0]));
      // Lethal to each in turn (CR 702.2c), the rest to the last.
      let left = totalDamage;
      for (const id of blockerIds) {
        const { toughness, damage } = table.find(id);
        const enough = Math.min(left, attackerHasDeathtouch ? 1 : Math.max(Number(toughness) - damage, 0));
        given.set(id, enough);
        left -= enough;
      }
      given.set(to.at(-1), given.get(to.at(-1)) + left);
      const spare = () => totalDamage - [...given.values()].reduce((a, b) => a + b, 0);
      const counts = new Map();
      const body = element("div", "cards");
      for (const id of to) {
        const count = element("output", "number", "");
        counts.set(id, count);
        const change = (by) => () => {
          if (given.get(id) + by < 0 || spare() - by < 0) return;
          given.set(id, given.get(id) + by);
          update();
        };
        const what = blockerIds.includes(id) ? hud.face(table.find(id)) : element("div", "player", table.view.players.find((p) => p.id === id)?.name ?? table.find(id)?.identity.name);
        body.append(element("div", "deal", what, element("div", "amount", hud.button("−", "round", change(-1)), count, hud.button("+", "round", change(1)))));
      }
      const row = hud.open(`${table.find(attackerId)?.identity.name ?? "Your creature"} deals ${totalDamage} damage`, body, [["Deal it", () => answer({ type: "combatDamageAssignmentDecision", assignments: [...given].map(([assigneeId, damage]) => ({ assigneeId, damage })) }), "main"]]);
      const update = () => {
        for (const [id, count] of counts) count.textContent = given.get(id);
        row.querySelector(".main").disabled = spare() !== 0;
      };
      update();
    },
    reorder(input, answer) {
      const { items } = input;
      const order = [];
      const shown = items.map((item) => {
        const face = item.card ? hud.face({ ...item.card, text: item.oracle ?? item.card.text }) : element("button", "option", item.oracle ?? item.id);
        face.onclick = () => {
          const at = order.indexOf(item.id);
          if (at >= 0) order.splice(at, 1);
          else order.push(item.id);
          update();
        };
        return face;
      });
      const row = hud.open(words(input, "Choose an order"), element("div", "cards", ...shown), [["Done", () => answer({ type: "reorderDecision", orderedIds: [...order, ...items.map((item) => item.id).filter((id) => !order.includes(id))] }), "main"]], "Click them in order, the first first.");
      const update = () => {
        shown.forEach((face, i) => {
          const at = order.indexOf(items[i].id);
          face.classList.toggle("picked", at >= 0);
          face.dataset.times = at >= 0 ? String(at + 1) : "";
        });
        row.querySelector(".main").textContent = order.length === items.length ? "Done" : "Any order";
      };
      update();
    },
    scry(input, answer) {
      const { cards, zones } = input;
      const away = new Set();
      const other = zones[1] === "graveyard" ? "Graveyard" : "Bottom";
      const shown = cards.map((card) => {
        const face = hud.face(card);
        face.onclick = () => {
          if (!away.delete(card.id)) away.add(card.id);
          update();
        };
        return face;
      });
      const update = () =>
        shown.forEach((face, i) => {
          face.classList.toggle("away", away.has(cards[i].id));
          face.dataset.times = away.has(cards[i].id) ? other : "Top";
        });
      hud.open(words(input, "Look at the top of your library"), element("div", "cards", ...shown), [["Done", () => answer({ type: "scryDecision", zoneCardIds: [cards.filter((c) => !away.has(c.id)).map((c) => c.id), cards.filter((c) => away.has(c.id)).map((c) => c.id)] }), "main"]], `Click a card to send it to the ${other.toLowerCase()}.`);
      update();
    },
  };

  // Resolves to the answer, or to null if the match is conceded meanwhile.
  let quit = null;
  const ask = (asked) =>
    new Promise((resolve) => {
      const answer = (output) => {
        open = refresh = quit = null;
        table.aim = table.held = null;
        table.unlit();
        hud.ask("");
        hud.close();
        resolve(output);
      };
      quit = () => answer(null);
      const how = kinds[asked.input.type];
      if (!how) throw new Error(`No way to ask ${asked.input.type}`);
      how(asked.input, answer, asked);
      light();
    });
  return {
    ask,
    // Gives the match up if a question is open; whether one was.
    concede() {
      if (!quit) return false;
      quit();
      return true;
    },
  };
}

function pip(text, size = 22) {
  const canvas = element("canvas", "pip");
  canvas.width = canvas.height = size * 2;
  canvas.style.width = canvas.style.height = `${size}px`;
  symbol(canvas.getContext("2d"), text, 0, 0, size * 2);
  return canvas;
}
