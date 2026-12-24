# Whether "one of them" reaches the cards of an enlarged draw

- **Question**: Soldevi Sage says "draw three cards, then discard one of them",
  and Quantum Riddler makes the three four. Is one of the four discarded?
- **Rules**: CR 121.2a, 121.6c, 614.11b; CR of 2026-11-06. Rules 121.6c and
  614.11b keep an additional action on a drawn card from the cards a
  replacement drew. Neither says whether a discard chosen from among the cards
  drawn is such an action, and none of the three cards that print it has a
  ruling on a replaced draw.
- **Decision**: Yes. The player discards one of the cards the instruction drew,
  at whatever count Quantum Riddler left it. "Draw a card and reveal it"
  (Fa'adiyah Seer, Jace, Mirror Mage) is the additional action the rules name,
  and reaches none of them.
- **Rejected**: No discard, as for the reveal. It would turn "draw three, then
  discard one" into four cards for nothing, on the strength of a rule written
  for an action on the one card drawn.
- **Site**: `Parun.Types.Draw.among` and
  `Parun.Engine.Resolve.Arms.Zones.draw`, proved by the scenario
  `krovikan-sorcerer-discards-one-of-the-three-cards-quantum-riddler-makes-it-draw`.
- **Issue**: #15517.
