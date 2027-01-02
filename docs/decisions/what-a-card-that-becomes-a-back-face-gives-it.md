# What a card that becomes a back face gives it

- **Question**: Werewhat exiles a creature card, which "becomes this creature's
  back face". Its rulings make the two a transforming double-faced card whose
  cards part as it leaves. What is the face like, and what of a permanent that
  is a token, a copy or two creatures combined?
- **Rules**: CR 202.3b, 701.27h, 702.145b, 707.2, 707.8a, 712.2 (CR of
  2026-11-06), and Werewhat's rulings.
- **Decision**: The face has the card's copiable values as a card in exile has
  them, nightbound added, and its own mana cost, with the front face's mana
  value (CR 202.3b), so a copy of that face has mana value 0. A flip or
  adventurer card gives its normal characteristics alone. The front face is
  whatever entered: a Clone's copy of Werewhat, or two creatures combined. A
  token's back face is a card still, which goes to the new zone as the token
  ceases to exist. Turned over, the permanent is a transformed one: CR 701.27h
  leaves out what more than one card represents, but the ruling calls this a
  double-faced card. The card is no longer exiled with Werewhat.
- **Rejected**: The mana value of the exiled card's own cost, since CR 202.3b
  asks nothing of what a back face prints. A Clone turning over as Werewhat
  still, as a double-faced card under a copy effect does: the card became the
  back face of the creature as it entered, copy and all.
- **Site**: `Parun.Engine.Event.Meld.becomeBackFace` and
  `Parun.Engine.Event.Copy.copiedFrom`, proved by data/scenarios/werewhat.
- **Issue**: #16913.
