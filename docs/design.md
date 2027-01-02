# parun

## A Magic: The Gathering rules engine in Haskell — design approach and implementation path

> *parun* (n.) — the catch in a ratchet mechanism that permits motion in one direction only.

---

## 1. Thesis

**This is a virtual machine, not a game.**

| VM concept | MTG equivalent |
|---|---|
| The machine | The comprehensive rules: turn structure, priority, the stack, zones, layers, state-based actions |
| The instruction set (ISA) | The effect DSL |
| Opcode implementations | Effect semantics (`DealDamage`, `Mill`, `ChangeZone`, …) |
| Programs | The ~28,000 cards |

Four pieces, not three. The DSL is the one that's easy to leave off the list and the one everything else depends on. Changing an opcode's shape invalidates the interpreter *and* every card that uses it. Version it from day one; expect the first year to be churn.

### The closed half vs. the open half

**Closed half** — everything in the comprehensive rules that never names a card. Turn structure, phases and steps, priority, the stack, zones, timestamps, mana, combat, state-based actions (704), replacement effects, the layer system (613), targeting legality, copy rules, keyword abilities (702). This is **finite**. It will not grow. You can genuinely finish it.

**Open half** — the effect vocabulary. Grows forever. Additive, so that's fine.

**The invariant that keeps them apart:**

> The closed half depends on a *classification* of effects, never on the *identity* of effects.

The rules core legitimately needs to know things about an effect: which layer a continuous effect applies in, whether an ability is a mana ability (which changes the priority rules), whether it targets, how timestamps order it. It must never contain `case effect of DealDamage{} -> ...`.

That classification is your **ABI**. Design the metadata before you design the opcodes. Fusing these two halves is the single failure mode that turns this project into Forge — an engine that grows a special case every time a set drops.

### Turing completeness cuts *toward* a boring DSL

Magic is Turing complete (Churchill, Biderman & Herrick). Look at how the construction works: the tape is creatures on the battlefield, the transition table is a pile of Rotlung Reanimators distinguished by creature type. Every card in it is trivially first-order — *"whenever a thing dies, make a token."* No card contains a loop, a branch, or a recursive call.

**The cards are the transition table. The engine is the head and the tape.** The computation is emergent from trigger cascades under the turn structure.

So: the closed half is Turing complete whether you like it or not. The DSL stays first-order, non-recursive, and analyzable. This is where the VM analogy deliberately breaks — real bytecode has jumps, and yours must not.

---

## 2. Architectural decisions

These are the expensive-to-change ones. Everything else can be discovered along the way.

### 2.1 The engine is pure; choices are suspensions

```haskell
data Prompt r where
  ChooseAction   :: Decider -> PlayerId -> [LegalAction] -> Prompt LegalAction
  ChooseTargets  :: Decider -> PlayerId -> TargetSlot   -> Prompt [EntityId]
  OrderTriggers  :: Decider -> PlayerId -> [EntityId]   -> Prompt [EntityId]
  OrderGraveyard :: Decider -> PlayerId -> [EntityId]   -> Prompt [EntityId]
  Shuffle        :: [EntityId] -> Prompt [EntityId]
  CoinFlip       :: PlayerId   -> Prompt Bool
  RollDie        :: Int        -> Prompt Int

type Game = StateT GameState (Program Prompt)
```

Everything the engine cannot decide for itself becomes a suspension. One pure core, swappable interpreters: WebSocket for humans, MCTS for a bot, JSON replay for tests, deterministic script for the card test suite. Compile the same core to WASM for the browser.

### 2.2 Randomness is a prompt

`Shuffle` and `CoinFlip` sit next to the player choices deliberately. The engine *requests* randomness; it never generates it.

This buys, for free:
- deterministic replay
- seeded reproduction of any bug
- **determinization for MCTS** — a bot doesn't need a *state*, it needs an *information set*: "sample an opponent's hand consistent with what I've observed"

Bake a shuffled library into `GameState` on day one and you will fight this forever.

### 2.3 Decider ≠ player

Note the `Decider` field, separate from `PlayerId`. Rule **724 (Controlling Another Player)** is a rules section, not a card hack. Mindslaver, Word of Command, and Sen Triplets all fall out of getting this type right on day one and are a rewrite if you don't.

### 2.4 Multiplayer from the start

APNAP ordering, **801 (Limited Range of Influence)**, the monarch. A hardcoded two-player assumption is a rewrite, and it costs almost nothing to avoid up front.

**Half vindicated, once a third player was seated.** The data model needed nothing: `turnOrder`, `players`, `Departure.outcomeAfterLeaving`, `Count.playersFor`, and `emptyGame` were all N-player-shaped throughout, and `PlayerRelation.Opponent` — the piece this bet's own wording would have predicted was largest — turned out not to be a piece at all; every site that resolves an opponent relation was already set-shaped. What the bet missed: the *control flow* around a player's departure was two-player-shaped in four concentrated places (turn handoff, priority, CR 800.4a's object removal, and combat's defending-player choice), because a departure had always ended a two-player game before any of the four ran.

### 2.5 Immutable state, base vs. projected

Store the **base state**. Compute the **projected state** by applying continuous effects in layer order. When Giant Growth wears off you remove the effect and recalculate — you never undo anything, because the base state never changed.

Consequences worth naming:
- **Last known information** is just an older value you kept a reference to. Free in Haskell via sharing; a nightmare of defensive copies in a mutable engine.
- **Rule 400.7** (an object changing zones becomes a new object) means entity IDs need real discipline. Decide the identity model early.
- **Rule 104.4b** — a mandatory loop with no choices is a draw. With immutable states, hash and compare. Nearly free. (XMage doesn't attempt this properly at all: it uses a heuristic loop counter plus a "draw game?" prompt — `GameImpl.java:1904` — not state comparison. Its deep-copy machinery is real but reserved for AI search.) (Turing completeness caps this: you cannot decide it in general. But the rule only asks about *mandatory* loops, which is exactly the tractable fragment.)

### 2.6 Layer dependency resolution

Layers 1–7 with sublayers in 7. The hard part is dependency: sometimes effect A changes whether effect B applies, which changes whether A applies. Use trial application — apply tentatively, detect dependencies, establish order, apply for real.

**Layer 3 (text-changing) is the one that kills engines.** See §5.

### 2.7 Cards are runtime data, never Haskell modules

A deep-embedded AST, loaded from files at runtime. Non-negotiable, for four reasons:

1. 28k Haskell modules destroys Nix build times
2. An LLM can emit card definitions without a rebuild
3. Cards become inspectable, serializable, generable
4. **Layer 3 becomes a tree transformation on a value you already have** — see §5

The JSON files under `data/cards/` are the source of truth, and the suite's
round trip over them keeps a closure out of the card model.

### 2.8 `Card` vs. `Printing`

`Printing = Card + metadata`. This is not a convenience — it is the rules' own abstraction boundary. Artist, art, and expansion symbol are **not characteristics** of an object; the rules' list of characteristics (name, mana cost, color, type line, P/T, …) deliberately excludes them. The "artist matters" cards are silver-bordered *precisely because* they reach across that line.

MTGJSON already models this split exactly: **Card (Atomic)** holds evergreen properties that never change from printing to printing; **Card (Set)** holds printing-specific data. Their own example of the excluded field is `artist`. The data source hands you both halves, keyed correctly.

Consequences:

- **Printing belongs to the physical card, not the game object.** Under 400.7 a card changing zones becomes a new object with no memory — but its printing is a physical fact that persists. `Printing` is immutable identity attached to the card; game objects reference it.
- **Decklists are lists of printings**, not cards. Matters for a draft client; irrelevant for deckbuilding.
- **Round-trip (§4) targets atomic `text`** (oracle), never `originalText` (as-printed). Old printings have wildly different wording and would generate thousands of false failures.
- This moves most of XMage's *"artist/art/expansion symbol matters"* category **into scope** — see §6.

### 2.9 Prompt elision by static pool analysis

Many prompts are dead weight in most games. Ordering N cards is N! orderings; a Wrath killing eight creatures is 40,320 branches in an MCTS tree, essentially all meaningless. That's not a UI problem — it's a search-space problem in the hot path.

Because the DSL is first-order and analyzable (§1), you can ask *"does any card in this pool reference graveyard order?"* and, if not, emit a canonical order and never prompt.

**This is the first concrete cash-out of the non-Turing-complete DSL, and it generalizes to many prompts.**

Precedent: WotC ships exactly this as policy. The tournament rules state that in formats involving only cards from Urza's Saga and later, players may change graveyard order at any time — a static analysis of the legal card pool. Rosewater's informal version: the default is that it doesn't matter unless someone speaks up at the start of the game.

### 2.10 Three serialization types, not one

| Type | Purpose |
|---|---|
| `GameState` | Internal. Never leaves the process. |
| `PlayerView` | Projected through layers *and* filtered for hidden information. What the browser client gets. |
| Scenario | What `parun play --save` writes: answers pinned to a turn, a step and a seat, checked against what the engine offers. **The one replayable artifact that outlives a run.** |

Snapshots become a derived optimization rather than the source of truth.

### 2.11 Never bake arity into the card model

`faces :: NonEmpty Face` plus a `Layout` tag. Not `left`/`right`.

The comprehensive rules contain a numbered enumeration of card layouts, all closed half, all specced: **709** Split, **710** Flip, **711** Leveler, **712** Double-Faced, **713** Meld, **715** Saga, **716** Adventurer, **717** Class, **718** Attraction, **719** Prototype, **720** Case, **721** Omen, **722** Station.

Get the shape right once and that whole block becomes tractable together. Who // What // When // Where // Why — XMage's only *"Miscellaneous"* entry, a five-part split card — is then a test case, not a feature. It is rule 709 with N=5.

The same discipline applies to modes, targets, and colors. **Fixed arity is the recurring root cause behind XMage's list** (§6).

### 2.12 The numeric tower

**P/T and mana are not `Int`.**

MTGJSON already concedes this: `power` is typed as a *string*, explicitly because some cards have powers like `1+*`. That's a data model surrendering to the problem.

The tower must accommodate at least: integers, `*` (characteristic-defining), `X`, `1+*`. It holds no fractions and no infinity: every amount is a finite whole number, and the un-cards that need `½`, `π` or `{∞}` are out of scope (section 6).

This is load-bearing, not a party trick. Discovering it halfway through the vocabulary is expensive; deciding it up front is nearly free.

---

## 3. Implementation path

The milestones that built the engine, M0 (a game with no cards) through M5.6
(multiplayer), are complete; their plan is in git history. Work is issue-driven
now (`CONTRIBUTING.md`). What they settled that still binds:

- **One funnel per observable mutation.** One helper performs the change, emits
  its event and owns the rule that a change to nothing is no event (CR 603.2e,
  603.2g).
- **Effect and event are one vocabulary.** An event is a value: proposed,
  rewritten by replacement effects (CR 614), applied, then read by triggers (CR
  603).
- **Choices bind to named slots.** A first-order effect refers to an earlier
  choice or payment by slot, never by a lambda.
- **Targets bind late.** They are symbolic until resolution re-checks them (CR
  608.2b).
- **The turn is data.** Extra and skipped phases and steps splice a sequence
  (CR 500.8, 500.9, 500.11), and a step's condition is asked of the projection
  as the step is reached.
- **A subgame is a function call** (CR 730): a program nested in a program,
  which a suspension makes possible.

### Interpreters

`parun play` is the first interpreter: seats played by the search bot or over a stdio line protocol (`--json`) that is the server's first form; people play in the browser, through the web client or the stage beside it (`source/web/stage.html`), a demo that draws one match against the search bot in 3D. `parun match` is the headless harness: seeded bot-vs-bot games, the random or search bot in each seat (`--search`), the decks taking turns to play first, tallied; the search bot deals the cards it cannot see from the known lists, with `--meta` from a meta file's decks weighed by what it has seen, or with `--pool` from a format's pool; `parun play`'s and the web client's bot seats, no list being known there, take the same `--meta` and `--pool` and otherwise deal from the game's format's pool, with `--candidates` weighs the worlds it deals by how likely each made the plays its opponents made at priority, and with `--method tree` spends its playouts on one information-set tree over every seat's decisions, shared by the worlds it cannot tell apart, rather than on each option alike. `--level` names a difficulty (fewer samples, and a rate of taking the option scored next below the best) and `--persona` an evaluation's weights (`Parun.Play.Opponent`); each takes a `SEAT=` prefix to set one seat's alone, and the web client's lobby offers both on each bot's seat. `parun meta` plays a deck, or two versions of one over the same seeds, against each deck of a meta file and reports each matchup's win rate and the share-weighted overall rate, each with a 95% confidence interval. `parun ab` tests a change to the search bot against the bot without it, each deal played with the change in each seat, until a sequential test settles it (`docs/calibration.md`). `parun match --positions` writes both seats' features at each decision at priority, and `parun fit` fits the evaluation's weights to which seat went on to win (`docs/calibration.md`). `script/calibrate.sh` plays the matchups of `data/calibration/pauper.tsv`, Pauper decks with real MTGO win rates, and sets the bots' rates beside the real ones (`docs/calibration.md`).

---

## 4. Testing strategy

**Three pieces, three oracles — and one has none.** This asymmetry is the most important thing to internalize.

| Piece | Oracle | Scales? |
|---|---|---|
| Closed half | The comprehensive rules. Numbered, finite, citable. Name tests after rule numbers → free coverage map. | Yes |
| Cards | **Round-trip against MTGJSON.** Pretty-print AST → oracle text, diff against MTGJSON's `text` field for all 28k. | Yes, automatically |
| **Open half** | **Nothing complete. The one partial oracle is official rulings — below.** | **No** |

**The trap:** if `DealDamage` is implemented wrong, every card using it round-trips *perfectly* and every card is *wrong*. The round-trip validates that a card **says** the right thing. It says nothing about whether the interpreter **does** the right thing.

So the open half needs hand-written scenario tests per opcode. That work doesn't scale and doesn't parallelize with an LLM. It's the real cost center — not the cards.

### Breadth over depth, and the opcode definition-of-done

*(Added 2026-07-18.)*

Two coupled commitments about how the open half is populated.

**An effect is not done until a card exercises it in a gameplay-level test.**
Not a unit test of the executor in isolation — a scenario that casts or resolves
the effect through the stack and asserts on the resulting game state. Prefer a
**real, recognizable** card (the `tests-prefer-real-cards` discipline). A
labeled synthetic is the last resort, when no printed card reaches the behaviour
(`CLAUDE.md`). This is the §1 invariant's testing corollary: coverage is
per-*classification*/opcode, and the card is how you prove the interpreter
**does** the right thing — the round-trip proves only that the card **says** it
(the central trap above).

**Breadth is the progress signal; card count is not.** What to optimize is
effect coverage — how many distinct opcodes have a card and a passing
gameplay test. 200 cards spanning removal, draw, lifelink, counters, tokens,
sacrifice, bounce and mill are worth far more than 2,000 near-duplicate vanilla
creatures. **The card-count metric is deliberately deferred:** it graduates to a
tracked health number *eventually* (beside §6's compiled-in count and the
round-trip %), once the vocabulary makes volume meaningful —
but chasing it early manufactures motion without progress and is a burnout trap.
Cheap JSON card files are what make breadth low-friction to pursue when
that time comes.

### Errata and rulings — the partial oracle for the open half

*(Added 2026-07-17. Counts measured against MTGJSON AllPrintings 5.3.0+20260717, English printings.)*

The "no oracle" cell above is slightly too strong, and the exception is worth engineering around. **Gatherer rulings are dated, official WotC statements of expected behavior** — many are literally "in this situation, X happens": scenario tests someone at Wizards already wrote. They ride along in the data source already chosen for the round-trip: **19,801 of 34,652 card names (57%) carry at least one ruling.** Rulings don't validate the interpreter automatically — someone still transcribes each into a scenario — but they answer *which scenarios matter*, which is the expensive half of hand-written tests. **The discipline: when an opcode lands, pull the rulings for the cards that use it and transcribe the Q&A-shaped ones.**

Where the errata trail lives, in decreasing order of authority:

- **Oracle (Gatherer)** — the authoritative current text; errata's end state, no history. Already the round-trip target via MTGJSON `text`.
- **Update Bulletins** (magic.wizards.com announcements) — official per-set articles documenting Oracle and CR changes *with rationale*, labeling each change functional vs. non-functional. Published regularly until fall 2023, sporadically since; judges' unofficial bulletins (The Name of the Rule, blogs.magicjudges.org) fill the gap at judge-grade quality but without WotC authority.
- **Per-set Release Notes** (magic.wizards.com/en/rules) — still published for every set; the card-specific notes are pre-written tricky-interaction tests for each new mechanic.

**The computable corpus is already in hand, and it is mostly noise by construction:** `originalText ≠ text` on **47,831 printings — 22,585 distinct names, 65% of all cards**. That 65% is not "two-thirds of Magic has errata"; it is templating churn (the 2024 "enters the battlefield" → "enters" sweep alone touches most of the game). The functional subset is small, and the Update Bulletins are its labels. Don't diff-mine first; read the bulletins, then use the diff to locate printings.

Two operational consequences:

- **Oracle text moves.** Pin the MTGJSON snapshot the round-trip runs against and re-baseline deliberately, the same way the AST is versioned. A round-trip failure after a data refresh may be an errata event, not a regression.
- **Rulings move too.** WotC prunes and rewrites them — Humility, the poster child for layer confusion, carries only **3** rulings today; its infamous longer list was retired as the layer rules matured. A transcribed scenario test outlives the ruling that inspired it, so record the ruling's date in the test name.

`tests/nightmares/` gains a category: **the functional-errata sagas** — cards whose printed text Oracle itself couldn't honor without patching. Candidates: Time Vault (erratad repeatedly across two decades), the Grand Creature Type Update (2007), Lotus Vale and its kin. Each is a documented case of WotC debugging a card against the rules, usually with a bulletin explaining the intended semantics — verify each specific history against the bulletins before transcribing, per §9 of `prior-art-lessons.md`: never cite a doc (including this one) as evidence of behavior.

**Coverage metric:** % of cards that transpile and round-trip. Let it tell you where the tail actually hurts.

**`tests/nightmares/`** — transcribe XMage's *"List of cards that will not be implemented"* now, one file per **category**, all marked pending. It's a ready-made architectural roadmap written by people who lost.

---

## 5. Why layer 3 is the canary

**XMage lists text-changing effects as "very unlikely."** Magical Hack, Sleight of Mind, Artificial Evolution, Swirl the Mists, Crystal Spray, Mind Bend, Glamerdye — 15 cards, punted. That's layer 3, sitting in the middle of the layer system, and a mature 15-year-old engine can't do it.

Why: layers 1–2 and 4–7 rewrite *game state*. **Layer 3 rewrites card text** — the rules of an object, mid-game. In XMage every card is a Java class. It *can* rewrite structured characteristics — subtypes, colors — at runtime (that's ordinary layer 3; see `NewBlood.java:147`). But the *words* that make up an ability live inside compiled Java logic, and there is nothing there to rewrite. That's the precise blocker: not the absence of a mutation mechanism, but rules encoded as code. (The named text-changers — Magical Hack, Sleight of Mind, Artificial Evolution, Mind Bend, Glamerdye — are simply absent from the repo.)

In this design, cards are a data AST loaded at runtime. Text-changing is a tree transformation on a value you already have. **The decision made for build-time reasons (§2.7) is the same decision that unlocks the category that beat XMage.**

The proof is Magical Hack (`Parun.CounterspellSpec`).

Related datapoint, now corrected: **Mutate** (~40 Ikoria cards) is often cited as an XMage limitation (issue #6390) — but the issue was resolved. XMage implements Mutate today (`PermanentImpl.mutate():737`), and did it with exactly the list-based merged-permanent model §2.11 argues for. The failure got fixed; the lesson didn't change — fixed arity was the root cause, a list was the cure. Read it as evidence *for* §2.11, not as an XMage impossibility.

---

## 6. Escape hatches and non-goals

### The compiled-in card list

There will be a few dozen cards where the DSL is the wrong tool and contorting it to fit them makes it worse for the other 27,950. Word of Command. Shahrazad. Illusionary Mask.

The temptation is to make the DSL Turing complete so it can express them. **Resist.** The moment cards can compute arbitrarily, you've lost the analyzability that made cards-as-data worth having.

Instead: allow a small set of hand-written, compiled-in cards alongside the loaded ones. Forge effectively does this. **Track the count as a metric.** Growing → your DSL has a real gap. Stable around 30–50 → that's just Magic being Magic.

### Scope: four rings, worked in order

Finish one ring before broadening to the next. Within a ring, rank work by **downstream leverage** (see silver border below): a capability that forces a decision paying off elsewhere comes before a leaf.

1. **Basic Magic** — the rules and features regular paper cards need.
2. **Paper extras** — multiplayer and variants (Commander, Planechase, Archenemy, Two-Headed Giant), shortcuts (CR 733), ante, and un-set mechanics (stickers, Contraptions).
3. **Digital-only** — Alchemy: perpetual, seek, conjure, boons, covercast, intensity. The CR defines none of these, so there is no rules ground truth: derive behaviour from the cards' own text, their official rulings (Tenacious Pup's defines a one-time boon), and Arena's published descriptions, and say so where it lands.
4. **Non-engine** — deck building and format legality, clients, tooling.

Ring-2 notes that still hold:

- **Contraptions** — two extra zones (Contraption deck, scrapyard), a battlefield subzone (three sprockets), a wrapping CRANK! counter, one turn-based action at upkeep. They share a substrate with **Attractions (rule 718)** — separate deck, junkyard, scheduled triggers, "roll to visit" — so Attractions bring Contraptions nearly free. Rule 701.45a notes Unstable cards and mechanics aren't in the rules; derive them from the cards, as for Alchemy. Steamflogger Boss's Contraption clause is a replacement effect that can never fire without them.

**Out of scope — no data, or no ground truth:**

- **Art-content matters** — cards caring about what is *depicted*. No dataset has this, and it's arguably subjective, so even manual annotation has no ground truth.
- **Cards that track what people are/do/have/say** — the Unglued/Unhinged social cards
- **People from outside the game** — Kindslaver, Subcontract
- **Fractions, π and infinity** — Little Girl (`½`), Just Desserts (`π`), Mox Lotus (`{∞}`). Every amount is a finite whole number (§2.12), and one that isn't would reach every part of the engine.
- **Dexterity** — the un-set cards that are flipped, thrown, dropped or balanced. The outcome happens on the table, not in the game: the CR has no rule for it, and the engine can neither compute nor check the answer. Chaos Orb and Falling Star, the two that are no un-cards, are the exception (#250): their flip can be chance, answered by the host as a die roll is. Alchemy and Contraptions are also outside the CR, but their state is game state derived from card text. A card that only asks for an object is in scope when nothing reads the object: Animate Object's is a blank token.

`docs/missing-cards.md` says of each missing card whether it is out of scope.

**Draft matters** (the Conspiracy cards). A draft is not a game: no zones, no stack, no priority. It is played by `Parun.Play.Draft`, outside the rules core. Cards that *note something during the draft and use it in the game* (Aether Searcher) read a `Draft Notes` section of the deck list, the same discipline as `Printing` (§2.8). Cards that *act during the draft* (Cogwork Librarian, Agent of Acquisitions, Lore Seeker) say so in `Face.draftAbilities`, which `Parun.Play.Draft` acts on (CR 905.2), never the core; it writes the notes the deck list then carries.

**Nothing needs banning.** Chaos Orb, Falling Star and Shahrazad are banned in every format WotC runs; format legality (MTGJSON's `legalities`) removes them through the same door as any other card. No engine flag.

**Digital-only cards are in scope** (ring 3). Arena and Alchemy printings are real cards, and the formats that exclude them do it through `legalities`. A rule whose only producer is a digital-only card is reachable by a real printing, not a candidate for a synthetic one.

**Prefer card sources in this order: regular, Arena, playtest, un-set, synthetic.** All five are acceptable; Mystery Booster playtest cards (Slivdrazi Monstrosity and friends) are ordinary gate cards. The order ranks candidates when more than one card could prove a rule, rather than banning the tail. Synthetic stays the last resort, and if a better-ranked printing turns up for a rule a worse-ranked one already proves, swap it in. This is about which card proves a rule, not about which rules are worth doing: the rings and the leverage criterion pick *what* to implement and are untouched by it.

### Silver border: canaries, not flexes

Sorting rule: **do the un-cards whose difficulty is shared with black border.**

| Un-card | Black-border twin | What it stresses |
|---|---|---|
| Magical Hacker | Magical Hack | Layer 3 (§5) |
| Enter the Dungeon, The Countdown Is at One | Shahrazad | 730 subgames |
| Who // What // When // Where // Why | Every modal / split / DFC card | §2.11 layout arity |

These aren't flexes — they're canaries wearing funny hats, and they're *sharper* than their black-border twins because un-sets are deliberately designed to attack the rules. A free adversarial test suite written by the people who wrote the rules.

The criterion is **downstream leverage**, not border color — border color is only a proxy, and it breaks both ways (Chaos Orb is black border and out of scope). Ask instead: *does implementing this force a decision that pays off elsewhere?*

### Reclaimed from XMage's list

Two categories XMage punts that this architecture gets cheaply.

**Artist / expansion symbol matters** — in scope, via §2.8. XMage is class-per-card; there is nowhere to put an artist. That's a symptom of *their* data model, not an inherent difficulty. Artist is a string, expansion symbol is a rarity enum, and "Our Market Research Shows That Players Like Really Long Card Names…" needs `length`. Roughly two-thirds of the category is free. Only art-*content* stays out.

**Graveyard order** — in scope, via `Prompt.ArrangeGraveyardCards`, asked of a batch's owner only when their standing `Player.graveyardOrder` setting says the order matters to them, and always of a player an effect lets reorder their graveyard (Fossil Find). Bounded and closed: only 21 cards ever cared, the last being Volrath's Shapeshifter in Stronghold, and Rosewater rates it a 10 on the Storm Scale. It cannot grow on you.

Note rule **404.3**: when multiple cards hit a graveyard simultaneously, the owner *chooses the order*. Cast Wrath of God and you arrange everything that died however you like, then Wrath goes on top (a resolving sorcery is the last thing to arrive). So graveyard order isn't a list — it's a `Prompt`, fired on every mass removal spell. The engine does not elide it by analysing the card pool. Each player declares up front whether the order matters to them, like an auto-yield, and the default is that it does not. That keeps the choice the player's: one who left the setting off chose the move order in advance, and one who turned it on may still answer "any order" for a batch. A client may turn the setting on from a deck's contents; the engine never does.

---

## 7. Risk register

| Risk | Mitigation |
|---|---|
| **Fusing the halves** | The §1 invariant. Audit for `case effect of` in the rules core. Watch the axis Argentum fused on: the mana subsystem grew 26 + 11 `is AddMana*Effect ->` branches because `Effect` carried no `manaProduced()` classification. **For every question the core must answer about an effect *before* executing it (produces mana? redirects a zone change?), add an explicit ABI classification — or the core will grow the switch.** |
| **Trial application unproven in all prior art** | This is the single hardest bet in the design. **No studied engine actually does it.** Argentum *documented* full 613.8 trial application and shipped a hardcoded whitelist (`EffectSorter.dependsOn`, ~2 `Modification` subtypes; else → timestamp) — it couldn't even represent "Blood Moon removes Urborg's ability." Do not trust any doc, blog post, or `CLAUDE.md` claiming otherwise. **Mitigation: build the dependency test set — Blood Moon + Urborg, Humility + Opalescence, Magical Hack (layer 3) — *before* the resolver, and make the incompleteness a failing test, never a doc footnote.** The edge is real: immutable + memoized state makes the re-projection step of trial application cheaper for parun than for any copy-on-write engine — this is the unclaimed territory the substrate is built for. |
| **DSL churn** | Expected. Version the AST from commit one. |
| **Effects that reference prior choices and payments** | "If {B} was spent to cast this," "for each," modal back-references, X. mtg-pure hit this wall in a first-order model and punted (its cost-continuation warning, `prior-art-lessons.md` §10.1). Mitigation: named binding slots in the DSL, decided alongside the first opcodes (D4 in `prior-art-lessons.md` §3); a mana unit's provenance is the closed-half half of the answer. |
| **Thunk leaks** | Strict fields, `Data.IntMap.Strict` keyed by entity ID. A 100-turn game must not build a thunk chain the size of the match. Exception: the projected state should be a lazy field, shared per state — that's a genuine laziness win. Profile the goldfish loop. |
| **Action enumeration underestimated** | Generating the legal action set (priority, targeting legality, X values, modal choices, trigger ordering, alternate cost payments) is roughly as much work as resolution. Budget for it as a peer of the resolver, not a helper. |
| **Simulation throughput** | Target thousands of games/sec. For reference, MageZero aspires to ~1,000 games/**hour** on XMage. The bar is low. |

---

## 8. Reference material

- **Comprehensive Rules** — Yawgatog's hyperlinked version is the practical one to work from
- **XMage, "List of cards that will not be implemented"** — `github.com/magefree/mage/wiki` — the best taxonomy of engine failure modes in existence
- **Forge, "Missing Cards in Forge"** + `res/cardsfolder` — reference semantics; check the license
- **MTGJSON** — `AtomicCards` for the static shell and the round-trip oracle. Note: `power` is a *string* (`1+*`). Nothing in MTGJSON is executable.
- **Argentum** (`github.com/wingedsheep/argentum-engine`) — the Kotlin prior art; the project that spurred this one. Base/projected split: **confirmed in code.** Trial-application dependency resolution: **documented, never built** — the real resolver (`EffectSorter.dependsOn`) is a hardcoded whitelist of ~2 `Modification` subtypes; everything else falls to timestamp, while the docs and `CLAUDE.md` still describe the trial application it doesn't do. A *cautionary* datapoint on 613.8, not a positive one. No AI, small pool. MIT — portable with attribution. Full study: `docs/prior-art-lessons.md`.
- **mtg-pure** (`github.com/thomaseding/mtg-pure`, BSD-3) — the other Haskell engine, and the opposite fork on both central bets: cards as a type-indexed EDSL compiled as modules (~5,200 LOC of type-level object plumbing plus a mandatory codegen step), choices as IO callbacks (no snapshot/resume — Mindslaver is a `-- TODO`). Stalled after six months of real work, at exactly the layers/replacement/subgames boundary parun probes. Study: `prior-art-lessons.md` §10.1.
- **MedeaMelana's Magic** (`github.com/MedeaMelana/Magic`, BSD-3) — the design point one step short of parun: free-monad `Interact` prompts and `Layer1..7e` as data, but card effects are `Contextual (Magic ())` closures. Source of the effect≡event pipeline parun adopts. Study: `prior-art-lessons.md` §10.2.
- **Churchill, Biderman & Herrick**, *Magic: The Gathering is Turing Complete*

---

## 9. The one-paragraph version

Build a pure Haskell VM whose closed half is the comprehensive rules and whose open half is a first-order, non-recursive effect DSL loaded as runtime data. Model every decision — including shuffling — as a suspension in a free monad, so one engine serves humans, bots, replays, and WASM. Prove the ABI at ~12 opcodes against Magical Hack, Humility/Opalescence, Panglacial Wurm and Mindslaver before writing card #13. Get to a complete game with zero cards, then French vanilla with zero opcodes, then let rule 701 hand you the instruction set. Test the closed half against numbered rules, the cards against MTGJSON round-trips, and accept that the open half will need hand-written scenario tests forever. Keep a compiled-in escape hatch for the three dozen cards that deserve it, and watch its size as a health metric.
