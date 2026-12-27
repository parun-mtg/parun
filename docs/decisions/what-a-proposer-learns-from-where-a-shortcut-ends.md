# What a proposer learns from where a shortcut ends

- **Question**: A player may propose that everyone passes up to a later place
  (CR 733.2a), a sequence that "can't include conditional actions" and rests on
  "predictable results". Which places may they name, where does it end if
  something but a pass comes up first, and what are they told about why?
- **Rules**: CR 733.2a, 733.2b, 104.4b, 400.2, 500.1; CR of 2026-11-06.
- **Decision**: They may name the stack empty, if anything is on it; the
  beginning of each later step a player gets priority in, the first of each
  name, until the step they are in comes round again; and, once a later step is
  reached, the farthest place passing goes. That is the last place a player has
  priority before a question other than priority, a hidden card or random result
  (as for a repeat, which-loops-a-shortcut-can-repeat.md), or the end of the
  game. It may be another player's priority, as CR 733.2a allows: in CR 733.2b's
  example, the nonactive player's in the beginning of combat step, before
  attackers are declared. The proposer is shown the passes and only the places
  reached. The farthest place, or one with the stack not empty, says that it
  goes no further, but not why. Where the first pass is already such a place, or
  leads to none of these, there is nothing to propose: the player is asked
  again, without the offer. It is offered at every priority, on a menu of Pass
  alone too, and is no optional action for CR 104.4b: it does only what passing
  would.
- **Rejected**: (a) Saying why it ends: the reason could be another player's
  choice, or a card only they may look at. (b) Asking the question that comes up
  as part of the proposal: that is a sequence nobody has played, #16287. (c)
  Offering it only where it goes somewhere: that would play on to a later step
  on every menu to find out. (d) Naming any step, and ending early if it isn't
  reached: the proposer would name a place the shortcut doesn't have. (e)
  Naming steps of turns after that: from there it can be proposed again.
- **Site**: `Parun.Engine.Shortcut.passing`, `proposePassing` and `passable`,
  and `Parun.Engine.Engine.passingDecision`; proved by the scenarios
  shortcut/cr-733-2a-every-player-passes-until-the-stack-is-empty,
  shortcut/cr-733-2a-everyone-passing-ends-before-a-hidden-card-is-shown,
  shortcut/cr-733-2a-everyone-passing-ends-before-a-player-is-asked-anything,
  shortcut/cr-733-2a-everyone-passing-to-a-later-turn-ends-what-lasts-until-end-of-turn and
  shortcut/cr-733-2b-go-ends-where-the-other-player-casts-into-the-fray,
  and by `Parun.ShortcutSpec`.
- **Issue**: #16285, #16286.
