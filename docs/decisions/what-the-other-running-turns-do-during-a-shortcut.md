# What the other running turns do during a shortcut

- **Question**: In a Grand Melee several turns run at once, each over its own
  stack (CR 807.4b, 807.5). A shortcut is "a sequence of game choices, for all
  players" (CR 733.2a). What does one proposed at one turn's stack say of the
  choices made at the others, who may stop it, and how far may it go?
- **Rules**: CR 733.2a, 733.2b, 807.4b, 807.4d, 807.5, 807.5a; CR of 2026-11-06.
- **Decision**: The other turns stand still. The sequence is the decisions at
  the proposer's stack alone, taken back to back; no player acts or passes at
  another stack until it ends, and then the turns go round as before
  (in-what-order-grand-melees-running-turns-are-asked.md). What the other turns
  did between the decisions of the pass just played is no part of it: a card
  drawn there doesn't keep the pass from being repeated. Every player still
  reviews it, and one with priority only at another stack can only accept. It may
  go through later steps, and into the turn the same marker brings next, but ends
  where that turn can't begin until another has moved on (CR 807.4d).
- **Rejected**: (a) Repeating the other stacks' decisions too: nobody at the
  proposer's stack can say what they will be, and they differ each time, as those
  turns move on. (b) Having every other player pass meanwhile: that ends their
  steps for them, which is a choice they weren't asked for. (c) Offering a
  shortcut only where no other turn could touch it: the rules give no order to
  decisions at different stacks, so one stack's all coming first is already a
  sequence that may legally be taken. (d) Letting a player stop it for a choice
  at another stack: the shortcut proposes none there, so none can differ from it
  (CR 733.2b), and theirs is waiting when it ends.
- **Site**: `Parun.Engine.Shortcut.passes`, `passable` and `renamed`, and
  `Parun.Engine.Engine.passingDecision`; proved by `Parun.ShortcutSpec`'s "CR
  807.4b" and "CR 807.4d" cases and its "CR 733.2b only where they have priority
  on the shortcut's stack does a player stop it, whatever priority they have on
  another".
- **Issue**: #16267.
