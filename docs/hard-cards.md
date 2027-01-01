# Hard cards

Cards that are especially hard for a rules engine, one per mechanism. Each
entry names what it stresses, where that is proven, or what is missing. A card
earns a row only for an axis no other row covers; a second card that stresses
the same thing doesn't. Paper cards only: Alchemy, Un-cards and playtest cards
are out of scope here even where they are hard.

A card need not be in `data/cards/` to be listed. A missing capability gets an
issue; an expressible card not yet in the pool is a plain card add.

| Card | What it stresses | Status |
|---|---|---|
| Opalescence + Humility | Layer 4 animating a layer 6 ability remover; timestamp order within layer 7b (CR 613.6, 613.7, 613.8a) | Proven: `data/scenarios/projection/` "cr-613-humility-opalescence" and "cr-613-7-humility-opalescence" scenarios |
| Blood Moon | Setting a basic land type strips abilities; dependency overrides timestamps (CR 305.7, 613.8) | Proven: `data/scenarios/projection/` Urborg, Ashaya and Life and Limb scenarios, `data/scenarios/mana/cr-305-7-blood-moon-*` |
| Dryad Arbor | One object that is a land and a creature; played, never cast (CR 305.9, 302.6) | Proven: `CastPermissionSpec`, `data/scenarios/mana/` Humility scenario |
| Painter's Servant | A battlefield static that colours cards in every zone, hidden ones included (CR 611.3a, 613.1e) | Proven: spells and emblems proven in `ColorSpec`; hand, graveyard and exile by `data/scenarios/color/`'s CR 613.1e Endurance, Revive and Culmination of Studies scenarios, library by `data/scenarios/cast-permission/`'s Mystic Forge one |
| Maskwood Nexus | Every creature type at once, on creatures, creature spells and creature cards in other zones, plus tokens with changeling (CR 205.3m, 613.1d, 702.73a) | Proven: `data/scenarios/projection/cr-613-1d-maskwood-nexus-*` and `cr-613-1-maskwood-nexus-*`, `data/scenarios/cost/cr-613-1d-maskwood-nexus-*`; changeling itself by `data/scenarios/dragon-hunter-blocks-a-changeling-only-reach-may-block.json` |
| Vesuvan Doppelganger | Copy with an exception and a self-reproducing added ability (CR 707.9a, 707.9c) | Proven: `data/scenarios/copy/` Vesuvan Doppelganger scenarios; forgetting linked choices on re-copy by `data/scenarios/copy/`'s CR 607.5 and 607.5a scenarios |
| Volrath's Shapeshifter | Graveyard order driving a full-text change (CR 612.6, 404.3) | Proven: `data/scenarios/projection/` "cr-612-6" scenarios, `ZoneChangeSpec` |
| Magical Hack | Swapping a land-type word wherever the text uses it as one: filters, landwalk, mana, counters, shields, durations (CR 612.1, 612.2) | Proven: `data/scenarios/cast/cr-601-2c-magical-hack-*`, `data/scenarios/counterspell/cr-608-2d-a-countered-magical-hack-*`, `CounterspellSpec` `magicalHackTimingSpec`, `data/scenarios/projection/` |
| Artificial Evolution | A creature-type swap that renames the tokens the text creates, under a word the card forbids (CR 612.2a) | Proven: `data/scenarios/counterspell/cr-612-2a-*`; the forbidden word refused by `CounterspellSpec` `textSwapLegalitySpec` |
| Sleight of Mind | Swapping a colour word in a spell's or permanent's text: filters, protection, set colours, token colours, written mana types (CR 612.2) | Proven: `data/scenarios/text-change/`, a Clone of the changed permanent keeping the printed word (CR 707.2) |
| Ixidron | Mass face-down on entry; a count of face-down creatures as P/T (CR 708.2, 614.1c, 614.12) | Proven: `data/scenarios/face-down` |
| Hanweir Battlements + Hanweir Garrison | Meld: two cards, one permanent, leaving as two (CR 701.42, 713.1, 713.8) | Proven: `MeldSpec` and `data/scenarios/meld/` |
| Cubwarden | Mutate: a spell merging over or under a permanent already in play, which stays the same object and keeps every component's abilities (CR 702.140, 731.2, 731.3) | Proven: `MutateSpec` and `data/scenarios/mutate/` |
| Teferi's Protection | Player protection from everything, a life lock and mass phasing, all until your next turn (CR 702.16j, 119.7, 119.8, 702.26) | Proven: `data/scenarios/teferis-protection-*` |
| Karn Liberated | Restarting the game, sparing linked exiles (CR 728, 607.2a) | Proven: `GameSpec` "CR 728.5/728.4 gameplay" |
| Shahrazad | A subgame inside a resolution (CR 730) | Proven: `data/scenarios/game/` CR 730, 407.2 and 104.2c Shahrazad scenarios, and `GameSpec` "CR 730" gameplay cases |
| Burning Wish | Cards from outside the game, including the main game from inside a subgame (CR 400.11, 730.4a) | Proven: `OutsideTheGameSpec` and `data/scenarios/outside-the-game/`, with meld and merge via Living Wish |
| Word of Command | Controlling another player for one resolution, mid-spell (CR 724.2, 724.7) | Proven: `data/scenarios/game/cr-723-*` |
| Time Stop | Ending the turn: exiling the stack, skipping to cleanup (CR 725.1) | Proven: `TurnSpec` `endTurnSpec`; a trigger during the process is untested (#4785) |
| Sphinx of the Second Sun | An extra beginning phase: a second untap, upkeep and draw in one turn (CR 500.8, 302.6, 305.2) | Proven: `data/scenarios/sphinx-of-the-second-sun-*` |
| Gemstone Caverns | A pregame action from the opening hand, gated on the starting player (CR 103.6) | Proven: `data/scenarios/mulligan/`, `data/scenarios/mana/` |
| Serum Powder | An action taken inside the mulligan procedure, any time a player could mulligan (CR 103.5b) | Proven: `data/scenarios/mulligan/` |
| Tovolar, Dire Overlord | Day and night: a game designation switched at untap, forced by a card, transforming daybound permanents (CR 732, 702.145) | Proven: `DaytimeSpec`, `data/scenarios/daytime/` |
| Palace Jailer | The monarch, and a duration that waits for an opponent to be crowned, outliving its source (CR 726, 610.3d) | Proven: `LibraryOrderSpec` "CR 726" cases, `GameSpec` M5.6d gate, `data/scenarios/expiry/` (CR 726.4 departure) |
| Acererak the Archlich | Dungeons: command-zone cards, completion read by name behind an intervening "if" (CR 309.7, 701.49, 603.4) | Proven: `data/scenarios/dungeon/cr-309-7-acererak-*`; its attack trigger is untested (#4788) |
| Melira, Sylvok Outcast | Poison: a "can't" overriding infect's results while the damage is still dealt (CR 101.2, 702.90, 702.15b) | Partial: `CounterRestrictionSpec` and `data/scenarios/counter-restriction/` with spell-placed counters; infect damage untested (#4789) |
| Worldgorger Dragon + Animate Dead | A mandatory loop making new objects each pass; a draw only with no optional action (CR 104.4b, 733.4, 303.4f) | Proven: the axis by `Parun.GameSpec`'s "a mandatory loop (CR 104.4b)" with Sporemound; the Dragon's exile and return by `data/scenarios/worldgorger-dragon-*` |
| Lich's Mirror | Replacing a loss of the game (CR 614.1a, 104.3, 104.4a) | Proven: `data/scenarios/game-outcome/*lich-s-mirror*`, `data/scenarios/team/cr-810-8a-lich-s-mirror-*`; a permanent the same check moves goes where its controller chooses (`cr-616-1-lich-s-mirror-*`) |
| Panglacial Wurm | Casting from a hidden zone mid-resolution, while searching (CR 601.3, 608.2g) | Proven: `CastSpec`, `data/scenarios/cast/cr-601-3-*` |
| Stifle | Countering an ability on the stack (CR 701.6a, 113.9) | Proven: `data/scenarios/counterspell/cr-701-6a-whole-cards-stifle-*`, `cr-608-2b-a-stifle-*` |
| Chains of Mephistopheles | A draw replacement whose replacement draws again; per-draw-step exception (CR 614.5, 616.1f) | Proven: `data/scenarios/replacement/*chains-of-mephistopheles*` |
| Knowledge Pool | A cast trigger exiling the spell into a linked pool, then the caster casting another pooled card mid-resolution (CR 601.2i, 607.2a, 608.2g, 118.12) | Proven: `data/scenarios/knowledge-pool-*`, the CR 118.12 gate by the countered spell |
| Doubling Season | Effect-only replacements on tokens and counters, ordered by the affected player against others; costs untouched (CR 614.16, 616.1) | Proven: `data/scenarios/replacement/cr-616-1-*`, `data/scenarios/shield-counter/cr-616-1-*` with Hardened Scales, `data/scenarios/planeswalker/cr-614-16-*` and `cr-614-1-*` (loyalty cost against Vorinclex) |
| Rest in Peace | Sending a card to another zone than the one an effect or cost looks for it in, against other replacements of the same move (CR 614.6, 616.1e) | Proven: `data/scenarios/cast/cr-616-1e-*rest-in-peace*`, `data/scenarios/cost/cr-614-6-gurmag-angler-*rest-in-peace*`, `data/scenarios/dread-summons-makes-no-zombie-*` |
| Wear // Tear | Split-card characteristics varying by zone; fuse casting both halves from hand (CR 709.4, 702.102) | Proven: `data/scenarios/cast-restriction/` (`cr-702-102c-*`, `cr-601-2c-the-fused-*`), `CastRestrictionSpec` `wearTearSpec`; hand-only gate untested (#4791) |
| Nacatl War-Pride | A requirement obeyed only by exactly one blocker, maximised across token copies (CR 509.1c) | Proven: `data/scenarios/nacatl-war-pride-*` |
| Deflection | Changing a spell's single target (CR 115.7a, 601.2c) | Proven: `TargetSpec` `deflectionSpec` |
| Fork | Copying a spell with a colour exception and new targets (CR 707.10, 707.9b) | Proven: `data/scenarios/fork-copies-a-green-spell-as-red-with-a-new-target.json` |
| Isochron Scepter | Linked imprint; casting a copy of an exiled card, repeatably (CR 607.2a, 707.12) | Proven: `data/scenarios/isochron-scepter-*` |
| Ashnod's Altar | A mana ability that changes the board mid-payment, eating what the cost, the convoke or the attack counted on (CR 601.2g, 605.3a, 118.3) | Proven: `data/scenarios/cost/cr-118-3-the-altar-eats-*` and `cr-601-2g-*ashnod-s-altar*`, `data/scenarios/mana/cr-702-51a-*ashnod-s-altar*`, `data/scenarios/combat-cost/cr-508-1k-*ghostly-prison-*` |
| Brightclimb Pathway | A modal double-faced card with two land faces, played as either (CR 712.9) | Proven: `data/scenarios/brightclimb-pathway-*` |

## Rules written for one card

The comprehensive rules name some cards outright: "One card (X) ...". Each is
machinery the rules carve out for a single printing. Find them with `grep -nE
'(One|Two) cards? \(' data/comprehensive-rules.txt`. Rules naming a card already
in the table above (Karn Liberated, Volrath's Shapeshifter, Shahrazad, Word of
Command) are not repeated.

| Rule | Card | Status |
|---|---|---|
| CR 103.1c | Power Play | Tested in `data/scenarios/conspiracy/` |
| CR 106.13 | Drain Power | Tested in `ManaSpec`, `data/scenarios/mana/cr-106-13-*` |
| CR 116.2e | Circling Vultures | Tested in `CostSpec`, `CounterspellSpec`, `SplitSecondSpec`, `data/scenarios/cost` |
| CR 206.3a-c | City in a Bottle, Golgothian Sylex, Apocalypse Chime | Tested in `FilterSpec`, `BoardEffectSpec`, `data/scenarios/board-effect/`, `data/scenarios/cast-prohibition/` |
| CR 207.5 | Cryptic Spires | Tested in `ManaSpec`, `DeckListSpec`, `LegalitySpec`, `data/scenarios/mana/cr-207-5-*`, `data/scenarios/commander/cr-207-5-*` |
| CR 612.5, 701.12h | Exchange of Words | Tested in `data/scenarios/projection/` |
| CR 612.7 | Spy Kit | Tested in `CastProhibitionSpec`, `DamageSpec`, `data/scenarios/damage/`, `data/scenarios/cast-prohibition/cr-612-7-*` |
| CR 702.158 | Space Beleren | Tested in `data/scenarios/space-sculptor/`, `SpaceSculptorSpec` |
| CR 706.5 | Celebr-8000 | Tested in `data/scenarios/dice/cr-706-5-*` |
| CR 706.8 | Centaur of Attention | Tested in `data/scenarios/dice/cr-706-8-*` |
| CR 707.13 | Garth One-Eye | Tested in `CopySpec`, `data/scenarios/copy/cr-400-11-*` |
| CR 707.14 | Magar of the Magic Strings | Tested in `CopySpec`, `data/scenarios/copy/` |
| CR 724.2 | Opposition Agent | Gap (#3348) |
| CR 725.2 | Mandate of Peace | Tested in `TurnSpec`, `data/scenarios/turn/cr-725-2*` |

## Considered and left out

- Emrakul, the Promised End and Mindslaver: Word of Command is the harder form
  of controlling a player.
- Life and Limb: Dryad Arbor covers the land creature.
- Banding: it moves who assigns combat damage, not a new mechanism.
- Flip cards, modal double-faced cards and the other layouts: once one
  alternate layout works, the rest follow from it.
- Fiend Hunter: linked abilities split across two triggers are too narrow.
- Dexterity: only Chaos Orb and Falling Star are in scope (#250); see
  `docs/design.md` section 6.
- Ante: out of scope for the same reason as Un-cards, until Parun implements it.
