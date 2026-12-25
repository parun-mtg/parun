# Which range a tally of what happened reads through

- **Question**: CR 801.11 hides events outside a controller's range; CR 800.4i
  and the rulings below keep a departed player's record. Under a limited range,
  (a) does a tally over an earlier turn use the range now or the range when the
  event happened, given CR 801.2c re-determines it as each turn begins and a
  player who left before this turn holds no seat? (b) Does damage or a loss
  count when its source is outside the range and the player it happened to is
  inside?
- **Rules**: CR 801.11, 801.2c, 801.7a, 800.4i, 801.18; CR of 2026-11-06.
  Rulings: Skewer the Critics (2024-01-12), Florian, Voldaren Scion
  (2021-09-24), Tymna the Weaver (2020-11-10), Chandra's Incinerator
  (2020-06-23), Feast on the Fallen (2014-07-18), Furious Spinesplitter
  (2024-02-02). None speaks to a limited range.
- **Decision**: (a) the range as the tally is read. A seat emptied this turn is
  judged by where it stood, CR 801.7a's reading; a player who left in an earlier
  turn is in nobody's range, so Feast on the Fallen does not see them, and
  Rampant Frogantua, which counts the players who have lost, sees one only for
  the turn they lost in. (b) The
  cut asks only about the player the tally names: "an opponent who was dealt
  damage" is information about that opponent, so an in-range opponent counts
  whoever dealt it, and "dealt damage by two or more creatures"
  (Inferno Trap) counts creatures outside the range. Damage a tally counts by
  its source alone is seen by the source's controller, and any other event
  (a death, a cast) by the controller of the object it happened to.
- **Rejected**: (a) the range when the event happened. The text allows it equally;
  it lost on cost, needing last turn's seats kept for a board needing both a
  limited range and a departure. (b) Requiring the whole event in range: that is
  CR 801.7's wording for a trigger event, and CR 801.11 does not repeat it.
- **Site**: `Parun.Engine.Count.historyPlayersFor` and `historyViews`; scenarios
  `feast-on-the-fallen-does-not-see-a-seat-emptied-last-turn-under-a-range`,
  `cr-801-11-rampant-frogantua-counts-only-losses-within-range`,
  `furious-spinesplitter-counts-damage-from-a-source-outside-range` and
  `cr-801-11-inferno-trap-counts-creatures-outside-the-range-that-dealt-its-controller-damage`.
- **Issue**: #5878, #15572.
