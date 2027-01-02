# Which Lessons Twenty Lessons draws among

- **Question**: Twenty Lessons says "Cast a random Lesson spell without paying
  its mana cost", and its reminder text counts 20 Lessons "as of today". Is the
  random spell one of those 20 or of every Lesson there is, and is it drawn
  among those that can be cast?
- **Rules**: CR 108.1, 207.2, 601.2c, 608.2g, 707.13; CR of 2026-11-06. The card
  has no rulings, and no rule says how a spell not already a card in the game is
  picked at random.
- **Decision**: Among every Lesson card of the Oracle card reference, each name
  as likely. The copy drawn is created outside the game and its cast is
  instructed; where it can't be cast, nothing is, and no other is drawn.
- **Rejected**: The 20 of the day it was printed, which reminder text can't fix
  (CR 207.2) and which its own "as of today" disowns. Drawing among the castable
  ones, or again: the instruction names one random spell, drawn before its modes,
  targets and costs are looked at.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.offerNamedCopy`, on
  `data/cards/twenty-lessons.json`, proved by the scenario
  `twenty-lessons-drawing-confront-the-past-with-no-target-casts-nothing`.
- **Issue**: #16834.
