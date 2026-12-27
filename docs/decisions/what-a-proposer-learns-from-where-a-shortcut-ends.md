# What a proposer learns from where a shortcut ends

- **Question**: A player may propose that everyone passes until the stack is
  empty (CR 733.2a), a sequence that "can't include conditional actions" and
  rests on "predictable results". Where does it end if something but a pass
  comes up first, and what is the proposer told about why?
- **Rules**: CR 733.2a, 733.2b, 104.4b, 400.2; CR of 2026-11-06.
- **Decision**: It ends at the last place a player has priority before a
  question other than priority, a hidden card or random result (as for a
  repeat, which-loops-a-shortcut-can-repeat.md), or the end of the game. That
  may be another player's priority, as CR 733.2a allows. The proposer is shown
  the passes, and told before proposing if the stack will not be empty, but not
  why. Where the first pass is already such a place there is nothing to propose:
  the player is asked again, without the offer. It is offered whenever something
  is on the stack, on a menu of Pass alone too, and is no optional action for CR
  104.4b: it does only what passing would.
- **Rejected**: (a) Saying why it ends: the reason could be another player's
  choice, or a card only they may look at. (b) Asking the question that comes up
  as part of the proposal: that is a sequence nobody has played, #16287. (c)
  Offering it only where it goes somewhere: that would resolve the top of the
  stack on every menu to find out.
- **Site**: `Parun.Engine.Shortcut.passing`, `proposePassing` and `passable`;
  proved by the scenarios
  shortcut/cr-733-2a-every-player-passes-until-the-stack-is-empty,
  shortcut/cr-733-2a-everyone-passing-ends-before-a-hidden-card-is-shown,
  shortcut/cr-733-2a-everyone-passing-ends-before-a-player-is-asked-anything and
  shortcut/cr-733-2a-everyone-passing-is-not-offered-again-where-it-goes-nowhere,
  and by `Parun.ShortcutSpec`.
- **Issue**: #16285.
