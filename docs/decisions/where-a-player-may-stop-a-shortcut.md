# Where a player may stop a shortcut

- **Question**: CR 733.2b lets each other player shorten a shortcut "by naming a
  place where they will make a game choice that's different than what's been
  proposed". Which places are those, and what must the player then do (CR
  733.2c)?
- **Rules**: CR 733.2a, 733.2b, 733.2c, 104.3a, 605.3a, 734.1; CR of 2026-11-06.
- **Decision**: A place is a decision, in any repeat, where that player has
  priority and is offered something besides Pass; a mana ability counts. The
  shortcut proposes that they pass, so after stopping it there Pass is off
  their menu until an action of theirs stands: one reversed whole (CR 734.1)
  leaves it off, and one leaving a mana ability its payer keeps does not.
  Conceding stays open. A player with no such place is still asked, and can only
  accept. Whoever reviews later sees the sequence as shortened, and can only
  shorten it further.
- **Rejected**: (a) Offering a place where the player can only pass: CR 733.2c
  would then demand a choice that doesn't exist. (b) Skipping the question for a
  player with no place to stop it: the others would learn that they could do
  nothing. (c) Leaving Pass off after a kept mana ability: activating one is
  itself a different choice (CR 605.3a), and passes are counted afresh after it
  too (whether-a-reversed-action-restarts-the-pass-count.md).
- **Site**: `Parun.Engine.Shortcut.reviewed` and `record`, and the menu in
  `Parun.Engine.Engine.priorityDecision`; proved by the scenario
  shortcut/cr-733-2b-733-2c-a-player-stops-a-shortcut-where-they-can-act-and-may-not-pass-there
  and by `Parun.ShortcutSpec`.
- **Issue**: #878.
