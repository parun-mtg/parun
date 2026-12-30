# Calibration

`script/calibrate.sh` checks the bots' win rates against real ones (#9346).
The bot will trail skilled humans; what it checks is whether the ordering of
matchups and the direction of each edge agree, and whether one deck's gap
leans one way across its matchups.

- Matchups: `data/calibration/pauper.tsv`, three Pauper decks
  (`data/decks/pauper/`): two aggro decks and a control deck. Real game win
  rates come from MTGO Challenge rounds since 2025-07-01, as pauperdata
  (pinned in the table's header) records them. `script/calibrate.sh real`
  recounts them.
- Known gaps: real games 2 and 3 are played after sideboarding. `parun match`
  plays main decks only. The lists are from 2026-11, and the real games come
  from the year before.

## Running it

A full run is long (1 to 3 minutes a game with both seats searching, on an
optimized build), so it belongs on a quiet machine:

```
cabal build -O1 --builddir=_scratch/dist-opt exe:parun
PARUN="$(cabal list-bin -O1 --builddir=_scratch/dist-opt exe:parun)" \
  script/calibrate.sh run -j 3 -- --games 200 --search 1 --search 2 \
  --seed 9346000000000000000000000000000000000000000000000000000000000000
```

## Smoke run, 2026-11-22

This run played the first games of the seed above, both seats searching at the
default budget, on a shared host, and was cut short. The search bot is
deterministic per game, so a longer run with that seed replays these games
first.

| Deck | Against | Real | Simulated | Gap | Same side of 50% |
| --- | --- | --- | --- | --- | --- |
| mono-red-madness | rakdos-madness | 0.406 [0.360, 0.454] (421 games) | 0.174 [0.070, 0.371] (23 games) | -0.232 | yes |
| mono-red-madness | jeskai-ephemerate | 0.525 [0.452, 0.596] (181 games) | 0.364 [0.152, 0.646] (11 games) | -0.161 | no |
| rakdos-madness | jeskai-ephemerate | 0.643 [0.492, 0.770] (42 games) | 0.714 [0.359, 0.918] (7 games) | +0.071 | yes |

2 of 3 matchups land on the same side of 50%, and all 3 pairs of matchups are
ordered alike.

| Deck | Mean signed gap | Matchups |
| --- | --- | --- |
| mono-red-madness | -0.197 | 2 |
| rakdos-madness | +0.152 | 2 |
| jeskai-ephemerate | +0.045 | 2 |

Skew: Mono Red Madness is under-rated. Its gap against Rakdos Madness falls
outside both intervals. Games are also far too long for these decks: 21 to
32 turns on average. Both are gone (Mono Red again, below). Only the first matchup has
enough games to say anything; the rest needs a full run.

## Standard deck pool

`data/decks/standard/<yyyy-mm>/` holds one frozen Standard snapshot for
measuring bot changes (#11035): main decks only, from the top 8 of one
tournament, so the lists survived the same field. A snapshot is replaced on
purpose, never kept current; rotated cards stay in the pool, so an old one
keeps playing.

`2026-11/` is the MTGO Standard Challenge 16 of 2026-11-29 (37 players):

| Deck | Finish | Style |
| --- | --- | --- |
| `red-deck-wins` | 1st | aggro |
| `mono-green-landfall` | 2nd | ramp |
| `azorius-momo` | 3rd–4th | tempo, flicker engine |
| `azorius-control` | 3rd–4th | control |
| `dimir-control` | 5th–8th | creature-heavy control, the midrange slot |

Pairings are drawn per batch from the ten, as `precon`'s are, rather than
fixed as `pauper`'s are: no two decks stand for the format.

### Smoke run, 2026-12-05

Every pairing, both seats searching at the default budget, on an optimized
build, four at once on a shared host. Seed
`1103500000000000000000000000000000000000000000000000000000000000`; seat 1
plays first in odd games. Four games a pairing, short of that where
Azorius Momo met a control deck: those games took 25 to 50 minutes each.
Each pairing played both seats first. No game stopped or failed.

| Seat 1 | Seat 2 | Wins | Won on the play | Turns |
| --- | --- | --- | --- | --- |
| `azorius-control` | `azorius-momo` | 1–1 | 0 of 2 | 29.0 |
| `azorius-control` | `dimir-control` | 3–1 | 1 of 4 | 23.8 |
| `azorius-control` | `mono-green-landfall` | 2–2 | 0 of 4 | 18.0 |
| `azorius-control` | `red-deck-wins` | 0–4 | 2 of 4 | 13.5 |
| `azorius-momo` | `dimir-control` | 2–1 | 3 of 3 | 22.3 |
| `azorius-momo` | `mono-green-landfall` | 1–3 | 1 of 4 | 13.2 |
| `azorius-momo` | `red-deck-wins` | 1–3 | 3 of 4 | 10.2 |
| `dimir-control` | `mono-green-landfall` | 1–3 | 1 of 4 | 13.2 |
| `dimir-control` | `red-deck-wins` | 0–4 | 2 of 4 | 11.2 |
| `mono-green-landfall` | `red-deck-wins` | 3–1 | 3 of 4 | 13.2 |

| Deck | Won |
| --- | --- |
| `red-deck-wins` | 12 of 16 |
| `mono-green-landfall` | 11 of 16 |
| `azorius-control` | 6 of 14 |
| `azorius-momo` | 5 of 13 |
| `dimir-control` | 3 of 15 |

The seat on the play won 16 of 37. The proactive decks beat the reactive ones;
the search bot then answering some control prompts at random may
explain part of it. Red Deck Wins swept both control decks, so those two
pairings measure little until the bot plays control better; a draw over the
ten pairings should weigh against them, or leave them out, once a full run
confirms it.

## Tactical playouts, 2026-12-22

The default budget (tactical playouts, `--margin 1`, `--finals 4`) against the
one before it (`--playout polar --margin 0 --finals 0`), each deal played twice
with the seats swapped, over five aggro and ramp pairings of the Pauper and
Standard decks: 29 of 46 games won. Of the 22 deals finished in both seats, it
won 7 both ways and lost 2 both ways; the rest went to one seat. The leaning is
its way, but 46 games do not settle it.

The final samples about double a turn's thinking (3.4 seconds against 1.8, two
games each), so `parun play` and the web client played 2 of them, not 4, until
the next section dropped them.

## Play's budget, 2026-12-22

`parun play` and the web client cut a playout off after 40 prompts. Five deals
of Mono Red against Rakdos Madness at that cutoff, both seats searching:

| Bot | CPU seconds a turn |
| --- | --- |
| before, `--finals 2` | 6.9 |
| X, divisions, picks, trigger and cost orders by rule, `--finals 2` | 3.1 |
| the same, `--finals 0` | 2.4 |

Most of the gain is the cost order: a Blood token sacrificed before it is
tapped reversed the activation (CR 734.1), and each reversal digested the game
for loop detection.

`--finals 2` against `--finals 0`, each deal played with the seats swapped, won
66 of 125 games over three mirrors (31 of 60 Mono Red, 18 of 36 Mono-Green
Landfall, 17 of 29 Rakdos). That could be chance, so play drops the finals for
the shorter wait; `parun match` keeps 4.

The web client runs about ten times slower than a native build (one random
game took 60 to 70 seconds against 6), whatever `wasm-opt` level or nursery
size it is given. In Chromium a bot's turn took about 8 to 16 seconds before
the finals were dropped, over a few games too unalike to compare builds by.

Cheaper priority menus and projections (#16347), 2026-12-28, the same games
move for move at `--cutoff 40 --finals 0`: two games of each pairing, seed
`16347` and 59 zeros, `+RTS -N1` on an idle host, the median of three runs:

| Pairing | CPU seconds a turn before | After |
| --- | --- | --- |
| Pauper, Mono Red against Rakdos Madness | 2.69 | 1.73 |
| Magic 2010, Death's Minions against Nature's Fury | 1.15 | 0.92 |

One run strays up to 20% from the median. No function is over 5% of the
profile now.

## Mono Red again, 2026-12-22

`parun match`'s default budget with those rules, an optimized build, three or
four at once on a shared host, seeds `9472` to `9478` and 60 zeros:

| Deck | Against | Real | Simulated | Turns |
| --- | --- | --- | --- | --- |
| mono-red-madness | rakdos-madness | 0.406 [0.360, 0.454] | 0.407 [0.311, 0.509] (91 games) | 14.6 |
| mono-red-madness | jeskai-ephemerate | 0.525 [0.452, 0.596] | 0.640 [0.445, 0.798] (25 games) | 17.0 |

The under-rating of the first smoke run is gone against Rakdos. 25 games say
little of Jeskai, whose real rate is inside the interval. The turns count both players', so
a game lasts about 7 or 8 of each.

## Measuring a bot change

`parun ab` tests whether a change makes the search bot win more (#10578). When
a PR needs a run:

- A change to how the bot plays at large (the default weights, a budget, a
  playout policy, the search method) reports a run of its own, its verdict and
  deals.
- A fix for a clear mistake on a board needs none: a test puts the bot on that
  board, and `-p Search -p Parun.Play` passes. Such a fix touches few games, so
  hours of them say little ("Staying home from a losing race" and "Counting
  mana sources" below).
- Mistake fixes are measured together: now and then, one run with a batch of
  them against without, a throwaway patch turning them off for one seat where
  no flag does. Split the batch only if it loses.

Seat 1's flags are the change, seat 2's the bot it is measured against, a flag
for neither both's:

```
$PARUN ab --jobs 4 --decks precon --cutoff 40 --finals 1=2 --finals 2=0 finals-2-against-0
```

- Each deal is played twice, the change in each seat. It counts only if the
  change won, or lost, both; a deal one seat won twice is split, and says
  nothing. Many split deals mean a pairing the deck or the draw decides.
- After each batch a sequential probability ratio test over the deals that
  count stops at "better" or "not better", or at "undecided" once the batches
  run out. `--p1`, `--alpha`, `--beta`, `--batch` and `--max-batches` set it.
  A test that stops early overstates how much better the change is, and "not
  better" is not "worse": it says 70% (`--p1`) of the deals is too much to
  believe.
- `--decks` is `pauper` (Mono Red against Jeskai, and the Mono Red mirror, a
  weak test), `precon` (two pairings a batch among the core sets' decks) or
  `standard` (two among the snapshot above's).
- The name seeds the deals, so the same name replays the same games and two
  names share none. Finished batches are kept in `_scratch/ab/NAME`, and a
  killed run picks up from them; other settings under a used name are refused.
  The build is not checked: give each build's experiment its own name.
- `--jobs N` plays N batches at once and looks after each N, so it can play up
  to N - 1 batches too many. A smaller `--batch` makes up for it.
- A game that stopped, crashed or outlasted `--limit` (two hours by the clock)
  is no draw: its deal is left out, and counted as such. Standard error names
  each deal's seed and game number, which `parun match --seed` replays.
- Both bots come from one build. Two versions of the code need two.

### Finals at the play budget, 2026-12-23

`--finals 2` against `--finals 0` at `--cutoff 40`, over core-set precons,
stopped after about two hours of games on four cores:

```
parun ab --jobs 16 --decks precon --batch 2 --max-batches 16 --limit 1200 \
  --cutoff 40 --finals 1=2 --finals 2=0 finals-2-against-0
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| undecided | 64 | 5 | 9 | 49 | 1 | 46.8% | 0.424 |

The log likelihood ratio, -2.92, ends just short of "not better" at -2.94. So
nothing here says finals help, and 14 deals that count can't say they hurt. The
deal left out holds a game that never finished (#15013). 49 of the 63 deals
finished were split, over 32 pairings: most of these games go to the deck or the draw. The
batches were played in several sittings, up to 4, 8 or 16 at once.

What finals cost, both seats at the same setting and the two settings side by
side on one machine, the CPU time including loading the cards:

| Decks | Games each | CPU seconds a turn, `--finals 2` | `--finals 0` |
| --- | --- | --- | --- |
| Mono Red against Rakdos Madness | 8 | 3.6 | 1.8 |
| Mystical Might against Vampire Onslaught (M12) | 6 | 1.8 | 1.2 |
| Nature's Fury against Presence of Mind (M10) | 6 | 2.6 | 1.8 |

`parun play` and the web client keep playing without finals.

### Samples at the play budget, 2026-12-28

8 and 4 samples of every option, each against 2, over core-set precons, on an
optimized build of `87c51ded2` (tactical playouts, `--margin 1`), alone on four
cores; the second command is the first with `--samples 1=4` and its name
changed to match:

```
parun ab --jobs 4 --decks precon --batch 2 --max-batches 32 --limit 2400 \
  --cutoff 40 --finals 0 --samples 1=8 --samples 2=2 samples-8-against-2
```

| Samples | Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p | Log likelihood ratio |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 8 against 2 | better | 128 | 22 | 8 | 94 | 4 | 55.6% | 0.016 | 3.32 |
| 4 against 2 | undecided | 128 | 15 | 9 | 104 | 0 | 52.3% | 0.307 | 0.45 |

Each deal left out holds a game with no result in 40 minutes, the bot
activating an {X} ability for X = 0 again and again or playing out every set of
targets (see #16365); neither happens since.

What samples cost, both seats at the same setting and the three settings side
by side on one machine, a core each, the CPU time including loading the cards:

| Decks | Games each | CPU seconds a turn, 2 samples | 4 | 8 |
| --- | --- | --- | --- | --- |
| Mono Red against Rakdos Madness | 8 | 2.1 | 6.2 | 9.2 |
| Mystical Might against Vampire Onslaught (M12) | 6 | 1.4 | 2.3 | 5.0 |
| Nature's Fury against Presence of Mind (M10) | 6 | 2.2 | 3.2 | 8.6 |
| All | 20 | 1.9 | 3.9 | 7.5 |

How many decisions reach `parun play`'s limit of 5 seconds, over three `parun
play` games of each of those pairings, both seats bots:

| Samples | Decisions | Reached 5 seconds |
| --- | --- | --- |
| 2 | 593 | 5 (0.8%) |
| 4 | 617 | 10 (1.6%) |
| 8 | 689 | 48 (7.0%) |

`parun ab` has no such limit, so 8 may gain less in play. The rule
set beforehand was the largest count that is better and takes at most three
times the CPU a turn of 2. Neither meets it: 8 takes 4.0 times, and 4 isn't
shown to be better. `parun play`, the web client and `parun match` keep 2.

The build predates #16352, which plays the same games for a fifth to a third
less CPU a turn. The verdicts carry over, the times above don't, and the ratio
between the counts wasn't measured again.

### The search tree at the play budget, 2026-12-28

`--method 1=tree` against `flat` at `--cutoff 40 --finals 0`, over core-set
precons, on four cores in one sitting of about an hour and a half, built from
`87c51ded2`:

```
parun ab --jobs 4 --decks precon --batch 2 --max-batches 32 --limit 1200 \
  --cutoff 40 --finals 0 --method 1=tree tree-against-flat
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| not better | 64 | 4 | 9 | 51 | 0 | 46.1% | 0.267 |

The test stopped after 16 batches at a log likelihood ratio of -3.25, past
"not better" at -2.94. 13 deals that count can't say the tree is worse. `flat`
stays the default, and `--method tree` stays available.

### Looking past an attack, 2026-12-28

At the play budget a playout ends before the opponent's next turn, so the bot
at 3 life attacks with its only creature into a tapped Hill Giant that then
kills it (#16348). The change answers 60 more prompts, through one more turn,
when declaring attackers, and stays home on that board. It was a `--swings`
flag in `ea4ef5060`, on the branch of the PR adding this section. Against none,
over core-set precons, on four cores in three sittings:

```
parun ab --jobs 4 --decks precon --batch 1 --max-batches 64 --limit 1200 \
  --cutoff 40 --finals 0 --swings 1=60 --swings 2=0 swings-60-against-0
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| not better | 128 | 6 | 10 | 109 | 3 | 48.4% | 0.454 |

The log likelihood ratio was -3.09, past "not better" at -2.94, after the last
batch. 16 deals that count can't say the change is worse. The three deals left
out each hold a game that outlasted 20 minutes, all with the change in seat 1
and all with Magic 2015's Fate and Fury deck. The flag was not kept.

### Staying home from a losing race, 2026-12-29

`Tactics.prudent`, which drops an attack that lets the swing back kill (#16348),
against the bot without it, over core-set precons, on four cores in about three
hours, from `6fcb9fab7` with the change and a throwaway patch that turned it on
only at a cutoff of 41, played as 40:

```
parun ab --jobs 4 --decks precon --batch 1 --max-batches 128 --limit 1200 \
  --cutoff 1=41 --cutoff 2=40 --finals 0 prudent-against-none
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| undecided | 256 | 3 | 4 | 248 | 1 | 49.8% | 1.000 |

It rarely decides a game: 7 deals that count can't say whether it helps. It is
kept for the mistake it stops, not for wins.

### Counting mana sources, 2026-12-29

The evaluation counts a player's nonland mana sources (`manaSources`), so that a
mana rock is worth its card (see #16382). At weight 1 against weight 0, over core-set
precons, on four cores in two sittings of 3 hours 20 minutes in all, from
`b48633622`; `without.json` is `Weights.neutral` with `manaSources` 0:

```
parun ab --jobs 4 --decks precon --batch 1 --max-batches 64 --limit 1200 \
  --cutoff 40 --finals 0 --weights 2=without.json mana-sources-against-none
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| undecided | 128 | 0 | 3 | 124 | 1 | 48.8% | 0.250 |

The log likelihood ratio was -1.53. 42 of the 160 core-set decks hold a source,
so few games turn on it, and 3 deals that count can't say whether it helps or
hurts. It is kept for the mistake it stops, not for wins. Two games of Nature's
Fury against Death's Minions (M10) took the same CPU time with the count and
without.

### A batch of mistake fixes, 2026-12-30

Six fixes for clear mistakes together against none of them, over core-set
precons, on four cores in one sitting of 40 minutes, from `20c901404` with a
throwaway patch that turned them off, in play and in playouts, at a cutoff of
41, played as 40:

- a turn further looked before tapping a creature (see #16383)
- no creature thrown away to block (see #16387)
- no pump of a creature not fighting (see #16388)
- nothing done in the upkeep or draw step that the main phase would offer
  (see #16390)
- no pump spell cast that helps nothing of its own (see #16391)
- the commander's return, colours and types picked by rule (see #16392)

```
parun ab --jobs 4 --decks precon --batch 2 --max-batches 32 --limit 1200 \
  --cutoff 1=40 --cutoff 2=41 --finals 0 mistake-fixes-against-none
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| undecided | 128 | 14 | 4 | 110 | 0 | 53.9% | 0.031 |

The log likelihood ratio, 2.67, ends just short of "better" at 2.94. It leans
the batch's way, so the batch was not split, and says nothing of any one fix.

A seventh, not repeating an ability activated for nothing (see #16365), stayed
on for both seats: without it, Blades of Victory, whose Vengeful Archon has an
{X} ability, against Red Deck A (M11) had finished 1 game when stopped after
about 200 seconds, and with it finished 6 in 61.

### Paying for spells in playouts, 2026-12-30

Every seat of a playout pays for each spell and ability as the search bot does
(`Search.paymentAnswer`), not with sources at random (see #16406). Against paying so
for the weighed option alone, over core-set precons, on a shared four-core host
in one sitting, from `1c6ab4159` with the change and a throwaway patch that
turned it off at a cutoff of 41, played as 40:

```
parun ab --jobs 3 --decks precon --batch 2 --max-batches 32 --limit 1200 \
  --cutoff 1=40 --cutoff 2=41 --finals 0 playouts-pay-against-random
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| undecided | 128 | 19 | 11 | 98 | 0 | 53.1% | 0.200 |

The log likelihood ratio was 0.77. It leans the change's way, but 30 deals that
count can't say it helps. The build lacked the last fix, a land not tapped for
mana toward its own {T} ability.

What it costs, both seats at the same setting, a core each, the CPU time
including loading the cards:

| Decks | Games each | CPU seconds a turn before | After |
| --- | --- | --- | --- |
| Fury against Hit the Ground Running (M15), `--samples 2=8` | 2 | 10.2 | 5.8 |
| Mono Red against Rakdos Madness | 3 | 0.9 | 0.9 |
| Nature's Fury against Presence of Mind (M10) | 3 | 1.1 | 1.5 |
| Nature's Fury against Death's Minions (M10) | 4 | 1.6 | 1.6 |
| Mystical Might against Vampire Onslaught (M12) | 4 | 0.6 | 0.8 |

The first pairing's Nykthos, Shrine to Nyx was what failed payments most: its
playouts took back 3668 mana abilities before (CR 734.1), and none after.

### Leaving concessions out of the cutoff, 2026-12-30

A playout's cutoff no longer counts `Prompt.Concede` (`Rollout.counting`), two
of every three prompts in a two-player game, so 40 prompts reach combat damage
(see #16431). Cutoffs in the sections above counted them. Against counting
them, over core-set precons, on four cores in one sitting of under two hours,
from `e90698f80` and a throwaway patch that counted them at a cutoff of 41,
played as 40:

```
parun ab --jobs 4 --decks precon --batch 2 --max-batches 64 --limit 1200 \
  --cutoff 1=40 --cutoff 2=41 --finals 0 concessions-free-against-counted
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| undecided | 256 | 32 | 19 | 205 | 0 | 52.5% | 0.092 |

The log likelihood ratio was 1.06. It leans the change's way, but 51 deals that
count can't say it helps.

What it costs, both seats at the same setting, a core each, 4 games a pairing,
the CPU time including loading the cards:

| Decks | CPU seconds a turn, 40 counting concessions | 20 without | 40 without |
| --- | --- | --- | --- |
| Mono Red against Rakdos Madness | 0.84 | 1.06 | 1.10 |
| Nature's Fury against Presence of Mind (M10) | 1.11 | 0.87 | 1.39 |
| Mystical Might against Vampire Onslaught (M12) | 0.69 | 0.91 | 1.03 |

40 takes a third more CPU time in all, 20 about 6% more. 20 was not measured
for strength.

### Playing out only close decisions further, 2026-12-30

`--finals` spends its playouts on the leading options whether or not the choice
is close. The change, in `a25d4ff78` on the branch of the PR adding this
section, plays one more round at a time of the options within two standard
errors of the best, up to 14, and stops once one is left or all score alike.
Over core-set precons, on four cores in one sitting of under an hour, a few builds beside it,
from `c514e78b2` with the change:

```
parun ab --jobs 4 --decks precon --batch 2 --max-batches 32 --limit 1200 \
  --cutoff 40 --finals 1=14 --finals 2=0 close-14-against-0
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| not better | 80 | 5 | 10 | 65 | 0 | 46.9% | 0.302 |

The log likelihood ratio was -3.43, past "not better" at -2.94, after 20
batches. 15 deals that count can't say the change is worse. It was not kept.

It does pick what the playouts score best more often. A throwaway patch played
every option of 482 searched decisions, from 10 precon games, some cut short, 48 times. Each
rule then chose from 16 of those rounds, twice, and the other 32 scored its
choice. A clear mistake is a choice they put at least 1 point and three standard
errors below the best:

| Rule | Clear mistakes of 964 | Playouts a decision |
| --- | --- | --- |
| 2 samples | 15 | 7.4 |
| 2 samples, `--finals 2` as it is | 12 | 13.4 |
| 4 samples | 11 | 14.8 |
| 2 samples, up to 14 more where close | 6 | 11.3 |

The scores are the playouts' own, so a better choice by them need not win more.

What it costs, both seats at the same setting, a core each, 4 games a pairing,
the CPU time including loading the cards:

| Decks | CPU seconds a turn, 2 samples | Up to 14 more where close |
| --- | --- | --- |
| Mono Red against Rakdos Madness | 1.36 | 2.65 |
| Nature's Fury against Presence of Mind (M10) | 1.59 | 1.88 |
| Mystical Might against Vampire Onslaught (M12) | 1.12 | 1.91 |

The mistakes that asked for it (see #16393) were looked for on small boards built
like them, 24 seeds each at 2 samples: a land and a castable Hill Giant in hand
after combat, Infuriate with only the opponent's Grizzly Bears to cast it on, and
Noble Templar's plainscycling in the draw step. None was made. 2 samples still
miss a gamble that usually pays: Erratic Explosion at a Hill Giant, with eight
Hill Giants and two Ornithopters in the library, was passed up on 7 of 24 seeds,
and on none with the change or with 16 samples.

## Fitting the evaluation weights

`parun fit` fits the search bot's evaluation weights (`Parun.Types.Weights`)
to how games end (#9724): a logistic regression of each position's winner on
both players' features, the positions `parun match --positions` writes at
every decision at priority. Each game weighs 1 however many positions it
holds. A ridge, chosen by five-fold cross-validation over games, holds the
weights toward `Weights.neutral`'s shape, every feature alike. Each loss it
reports is on games held out of the fit scoring them. A coefficient `b`
becomes the weight `500 b`, so a fitted file works as it is written:
`Parun.Play.Search.Evaluation.cut` scores a cut-off playout by its expected
result, 1000 (2p - 1) = 1000 tanh (evaluation / 1000), short of a win's 1000
however large the evaluation (#10117). With two seats every position is
counted from both sides, so `ours` and `theirs` come out alike.

The fit keeps a land on the battlefield, `lands` and `permanents` together, at
least 20 above a card in `hand` (`Fit.landLead`). Free of that it can weigh
the land less, and the bot then holds its lands (below).

A full collection, on a quiet machine:

```
for m in "mono-red-madness rakdos-madness" "mono-red-madness jeskai-ephemerate" "rakdos-madness jeskai-ephemerate"; do
  set -- $m
  $PARUN match --games 200 --search 1 --search 2 --positions _scratch/positions/$1--$2.tsv \
    data/decks/pauper/$1.txt data/decks/pauper/$2.txt &
done; wait
$PARUN fit --out _scratch/weights.json _scratch/positions/*.tsv
```

Then measure playing strength with `--weights=1=_scratch/weights.json`
against the default.

### Smoke run, 2026-11-26

Eight games of each matchup, both seats searching at the default budget:
11645 positions from 24 games.

| Evaluation | Log loss |
| --- | --- |
| `Weights.neutral` as it stands | 0.6862 |
| `Weights.neutral` at its best scale, held out | 0.5465 |
| Fitted, held out | 0.5894 |
| Fitted with a damage clock, held out | 0.5549 |

Cross-validation chose the largest ridge, so the fit was `Weights.neutral`'s
shape at 68 a unit. All of the gain is scale. 24 games cannot tell one feature
from another, and on them the damage clock does not beat the six features
weighted alike.

### Fitted to the current bot, 2026-12-29

1010 games at the default budget with `--cutoff 40 --finals 0`, built from
`87c51ded2`: 840 over 420 pairings of core-set precons and 170 over the three
Pauper matchups, 423294 positions. Held-out log loss:

| Evaluation | Log loss |
| --- | --- |
| `Weights.neutral` as it stands | 0.6861 |
| `Weights.neutral` at its best scale | 0.5471 |
| Fitted | 0.5422 |
| Fitted with a damage clock | 0.5409 |

The losses come from a script that reproduces `parun fit`'s weights, whose own
report was cut short after an hour and a half.

| Weights | Life | Hand | Power | Toughness | Lands | Permanents |
| --- | --- | --- | --- | --- | --- | --- |
| Free | 66 | 74 | 81 | 33 | 40 | 36 |
| A land 20 over a card | 65 | 68 | 80 | 32 | 49 | 39 |

The lead costs nothing the games can show: at the same ridge the loss is
0.5419 with it and without. It is 20 because less is not enough. The turns of 14
precon games, the same deals for each, on which the bot could play a land and
did not:

| Weights | Held |
| --- | --- |
| `Weights.neutral` | 12 of 201 (6.0%) |
| Free | 95 of 232 (40.9%) |
| A land 2 over a card | 34 of 217 (15.7%) |
| A land 20 over a card | 20 of 209 (9.6%) |

A probe of the menus, not kept, counted them. The free weights and the lead of 2
are a fit at half the ridge, up to 6 from the table above.

The weights with the lead of 20 against `Weights.neutral`, over core-set
precons, on four cores in one sitting of about an hour and a quarter, on deals
the fit never saw, from the same commit:

```
parun ab --jobs 4 --decks precon --batch 2 --max-batches 32 --limit 1200 \
  --cutoff 40 --finals 0 --weights 1=FILE fitted-land-lead-against-neutral
```

| Verdict | Deals | Won both ways | Lost both ways | Split | Left out | Game win rate | Sign test p |
| --- | --- | --- | --- | --- | --- | --- | --- |
| not better | 112 | 8 | 12 | 92 | 0 | 48.2% | 0.503 |

The test stopped after 28 batches at a log likelihood ratio of -3.44, past
"not better" at -2.94. 20 deals that count can't say the weights are worse.
`Weights.neutral` stays the default.

What a position feature the evaluation lacks would take off the fitted loss,
0.5419, each added alone:

| Feature | Loss less by | Standard error |
| --- | --- | --- |
| Power of untapped creatures | 0.0016 | 0.0007 |
| Untapped creatures | 0.0014 | 0.0007 |
| Damage clock | 0.0012 | 0.0009 |
| Power of evasive creatures | 0.0006 | 0.0010 |

None clearly does: the first is two standard errors among several tried, and
the fit's own 0.005 over neutral won no games.
