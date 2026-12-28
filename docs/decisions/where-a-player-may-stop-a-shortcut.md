# Where a player may stop a shortcut

- **Question**: CR 733.2b lets each other player shorten a shortcut "by naming a
  place where they will make a game choice that's different than what's been
  proposed". Which places are those, where does the shortcut then end if the
  choice isn't made with priority, and what must the player then do (CR 733.2c)?
- **Rules**: CR 733.2a, 733.2b, 733.2c, 104.3a, 605.3a, 734.1; CR of 2026-11-06.
- **Decision**: A place is a decision at priority, in any repeat, of one of two
  kinds: that player has priority and is offered something besides what the
  shortcut has them do, a mana ability included; or it has them choose something
  later, before the next player gets priority -- a target, a "may" as an ability
  resolves, blocks as the next step begins -- whoever has priority in it. Either way the shortcut ends as the
  decision begins, the last place before the choice where a player has priority
  (CR 733.2a), and play goes on by hand. Where what they did with priority was
  all they chose in it, that action is off their menu until one of theirs
  stands: one reversed whole (CR 734.1) leaves it off, and one leaving a mana
  ability its payer keeps does not. Where they chose something later, nothing is
  barred, and nobody holds them to a different answer. Conceding stays open. A
  player with no such place is still asked, and can only accept. Whoever reviews
  later sees the sequence as shortened, and can only shorten it further.
- **Rejected**: (a) Offering a place where the player has nothing else to do and
  chooses nothing later: CR 733.2c would demand a choice that doesn't exist.
  (b) Skipping the question for a player with no place to stop it: the others
  would learn that they could do nothing. (c) Leaving the action off after a kept
  mana ability: activating one is itself a different choice (CR 605.3a), and
  passes are counted afresh after it too
  (whether-a-reversed-action-restarts-the-pass-count.md). (d) Only places where
  the player has priority: one whose "may" is proposed a hundred times could
  never stop it. (e) Asking a later choice again until its answer differs: CR
  733.2c binds "the player who now has priority", who may be someone else; a
  "may" would have one answer; and a client that keeps its answer would hang the
  game. The cost is that a player can stop a shortcut and then do as it
  proposed, which the proposer answers by proposing it again.
- **Site**: `Parun.Engine.Shortcut.reviewed` and `record`, and the menu in
  `Parun.Engine.Engine.priorityDecision`; proved by the scenarios
  shortcut/cr-733-2b-733-2c-a-player-stops-a-shortcut-where-they-can-act-and-may-not-pass-there,
  shortcut/cr-733-2b-733-2c-a-player-stops-a-shortcut-where-they-acted-and-may-not-act-so-there,
  shortcut/cr-733-2b-a-player-stops-a-shortcut-before-a-choice-they-make-without-priority,
  shortcut/cr-733-2b-a-player-stops-a-shortcut-before-declaring-blockers-in-a-later-combat and
  shortcut/cr-733-2a-733-2b-a-player-stops-a-shortcut-before-a-choice-where-its-proposer-has-priority,
  and by `Parun.ShortcutSpec`.
- **Issue**: #878, #15460, #16305.
