# In what order simultaneous events replaced by one "If you can't" row run

- **Question**: Two attackers deal alice 3 and 2 at once (CR 510.2), and
  Nefarious Lich replaces each event with "exile that many cards from your
  graveyard. If you can't, you lose the game." With four cards, whichever
  exile runs first succeeds and the other can't. Who orders them? Observable
  under Platinum Angel: one card stays or two.
- **Rules**: CR 101.4c, 510.2, 608.2f, 614.6, 616.1; Nefarious Lich's
  rulings say neither; CR of 2026-11-06.
- **Decision**: Alice, the affected player, orders the events (CR 101.4c),
  asked whenever two or more of her events meet such a row; each "can't" is
  then judged against the graveyard as the earlier exiles left it.
- **Rejected**: CR 616.1 forcing it: each event meets one replacement, so
  no CR 616.1 choice arises. A fixed engine order (batch or seat order):
  it makes alice's choice for her. One joint exile of the sum, judged
  together: CR 614.6 replaces each event separately, and CR 608.2f, by
  analogy, processes what can't be simultaneous one at a time in an order
  the player chooses. Force Bubble's ruling (2004-10-04) and CR 700.1
  make damage dealt at once one event for choosing WHICH effect applies
  (whether-one-choice-between-damage-replacements-covers-simultaneous-damage.md);
  they don't say how that effect's instructions are then carried out.
- **Site**: `Parun.Engine.Replacement.contestedResource`, proved by
  data/scenarios/nefarious-lich/nefarious-lich-hit-by-two-at-once-lets-alice-run-the-smaller-exile-first.json
  and its `--control`.
- **Issue**: #13055.
