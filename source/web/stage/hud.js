// What is drawn flat over the stage: buttons, banners, the card looked at, the
// log and the questions asked with cards or words.
import { play as sound } from "./audio.js";
import { drawFull, full } from "./faces.js";
import { element } from "./util.js";

export function createHud(root) {
  const banner = element("div", "banner");
  const steps = element("ol", "steps");
  const say = element("p", "say");
  const buttons = element("div", "buttons");
  const command = element("div", "command", say, buttons);
  const looked = element("canvas", "looked");
  const log = element("div", "log");
  const veil = element("div", "veil");
  const thinking = element("div", "thinking", "Your opponent is thinking");
  command.append(steps);
  root.append(banner, command, looked, log, veil, thinking);

  const phases = [
    ["Main", ["untap", "upkeep", "draw", "main1"]],
    ["Attack", ["combatBegin", "combatDeclareAttackers"]],
    ["Block", ["combatDeclareBlockers"]],
    ["Damage", ["combatFirstStrikeDamage", "combatDamage", "combatEnd"]],
    ["Second main", ["main2"]],
    ["End", ["endOfTurn", "cleanup"]],
  ];
  const marks = phases.map(() => steps.appendChild(element("li", "")));
  const named = steps.appendChild(element("span", ""));

  const hud = { root, primary: null };
  hud.step = (step, mine) => {
    steps.classList.toggle("theirs", !mine);
    phases.forEach(([name, names], i) => {
      const now = names.includes(step);
      marks[i].classList.toggle("now", now);
      if (now) named.textContent = name;
    });
  };
  hud.button = (text, kind, act) => {
    const button = element("button", kind, text);
    button.type = "button";
    button.onclick = () => {
      sound("click");
      act();
    };
    return button;
  };
  // What is asked and the answers to it, the first the one a key gives.
  hud.ask = (text, choices = [], refused = "") => {
    say.replaceChildren(text, ...(refused ? [element("em", "", refused)] : []));
    buttons.replaceChildren(...choices.filter(Boolean).map(([name, act, kind]) => hud.button(name, kind ?? "plain", act)));
    hud.primary = buttons.querySelector(".main");
    command.classList.toggle("asking", Boolean(text || buttons.children.length));
  };
  hud.banner = async (text, kind = "", lasting = 1500) => {
    banner.className = "banner";
    void banner.offsetWidth;
    banner.replaceChildren(element("span", "", text));
    banner.className = `banner shown ${kind}`;
    if (!lasting) return;
    await new Promise((resolve) => setTimeout(resolve, lasting * 0.55));
    setTimeout(() => banner.classList.remove("shown"), lasting * 0.45);
  };
  hud.unbanner = () => banner.classList.remove("shown");
  hud.thinking = (on) => thinking.classList.toggle("shown", on);

  // A card seen large, beside where it lies.
  let seen = "";
  hud.look = (card, left) => {
    looked.classList.toggle("shown", Boolean(card));
    if (!card) {
      seen = "";
      return;
    }
    looked.classList.toggle("left", left);
    const now = JSON.stringify([card.id, card.power, card.toughness, card.text, card.counters]);
    if (now === seen) return;
    seen = now;
    const draw = () => seen === now && drawFull(looked, card, draw);
    draw();
  };
  hud.write = (lines) => {
    for (const { turn, text } of lines) log.append(element("p", turn ? "turn" : "", text));
    while (log.children.length > 300) log.firstChild.remove();
    log.scrollTop = log.scrollHeight;
  };
  hud.toggleLog = () => log.classList.toggle("shown");

  hud.close = () => {
    veil.classList.remove("shown");
    veil.replaceChildren();
  };
  // A panel over the stage.
  hud.open = (title, body, choices, note) => {
    const row = element("div", "buttons", ...choices.filter(Boolean).map(([name, act, kind]) => hud.button(name, kind ?? "plain", act)));
    const panel = element("section", "panel", element("h2", "", title), ...(note ? [element("p", "note", note)] : []), ...(body ? [body] : []), row);
    veil.replaceChildren(panel);
    veil.classList.add("shown");
    hud.primary = row.querySelector(".main");
    return row;
  };
  hud.face = (card) => {
    const canvas = element("canvas", "face");
    canvas.width = full.width;
    canvas.height = full.height;
    const draw = () => drawFull(canvas, card, draw);
    draw();
    const button = element("button", "pick", canvas);
    button.type = "button";
    return button;
  };
  // A short list of answers beside a card.
  hud.menu = ([x, y], choices) => {
    const menu = element("div", "menu");
    const shut = () => {
      menu.remove();
      removeEventListener("pointerdown", outside, true);
    };
    const outside = (event) => menu.contains(event.target) || shut();
    menu.append(
      ...choices.map(([name, act]) =>
        hud.button(name, "plain", () => {
          shut();
          act();
        }),
      ),
    );
    root.append(menu);
    const { width, height } = menu.getBoundingClientRect();
    menu.style.left = `${Math.max(8, Math.min(innerWidth - width - 8, x - width / 2))}px`;
    menu.style.top = `${Math.max(8, Math.min(innerHeight - height - 8, y - height))}px`;
    addEventListener("pointerdown", outside, true);
  };
  addEventListener("keydown", (event) => {
    if ((event.key !== " " && event.key !== "Enter") || event.repeat || event.target.closest?.("button, input, select")) return;
    event.preventDefault();
    hud.primary?.click();
  });
  return hud;
}
