# Whether identical cards are two options because one was seen

- **Question**: An opponent has seen one of a player's two Elvish Spirit
  Guides, copies of one printing. Is the player offered one Guide to exile, or
  the seen one and the unseen one? And what does the opponent still know once
  one is gone?
- **Rules**: CR 400.2, 400.7, 602.2a, 701.20a, 701.20e (CR of 2026-11-06).
  No rule says what options a player is shown, or that a player is told which
  of two like cards left a hand.
- **Decision**: One offer. The opponent sees a Guide leave and makes their own
  deduction. Their view of the hand is sure only of what they could be: copies
  they were shown together are as many cards, a copy shown alone may be one
  shown before, and a copy leaving in the open is one fewer, whichever it was.
  Two printings are told apart
  (whether-two-printings-of-a-card-are-one-option.md).
- **Rejected**: Offering the seen and the unseen copy separately, since the
  opponent's knowledge differs. It differs only if the opponent is told which
  copy left, and nothing on the card tells them.
- **Site**: `Parun.Engine.PlayerView.knownHand`, and
  `Parun.Engine.Interchangeable.alike`, which reads no sight. Proved by
  `Parun.PlayerViewSpec`'s "CR 400.2 one of two identical cards leaving" cases.
- **Issue**: #15258.
