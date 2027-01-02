# Whether targeting a card in a hand reveals it

- **Question**: Don't Worry About It has "Enchant card in your hand". Do the
  other players learn which card it targets, and which it then enchants?
- **Rules**: CR 303.4a, 400.2, 402.3, 601.2c, 701.20a; none says how a target in
  a hidden zone is announced, the card being a playtest one. It has no ruling.
- **Decision**: No. They see the Aura and that what it targets or enchants is a
  card in its controller's hand, not which: no view or log tells them, then or
  once the Aura comes off. The card's owner is told, and so is whoever sees the
  card where it is.
- **Rejected**: Revealing the card as it is targeted, since CR 601.2c has the
  target announced: no text says "reveal" (CR 701.20a), and a hand is hidden (CR
  400.2).
- **Site**: `Parun.Engine.Visibility.recipientAudience`, proved by
  `Parun.PlayerViewSpec`'s "an opponent is not told which card in a hand Don't
  Worry About It targets, enchants or came off".
- **Issue**: #16903.
