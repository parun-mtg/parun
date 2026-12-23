# Whose draws count as cards drawn this way

- **Question**: A replacement draws cards in the place of one an instruction
  told a player to draw. Does a later "for each card drawn this way", "if you
  drew" or "when you do" of that instruction count them, and does it where the
  replacement had another player draw?
- **Rules**: CR 121.2, 121.6b, 121.6c, 603.12, 614.6, 614.11a; CR of
  2026-11-06. Rule 121.6c keeps a replacement's cards from an additional action
  on the drawn card and says nothing of a count. The Royal Scions' rulings
  (2019-10-04) count eight cards drawn for four, and Cut a Deal's (2022-06-10)
  call a second card drawn "due to a replacement effect" drawn this way.
  Neither speaks of a draw another player takes.
- **Decision**: A player's cards drawn this way are the ones they drew while
  carrying out their own instruction, a replacement's included: two under
  Thought Reflection, none for a dredge. A card another player drew instead
  counts for nobody, so Struggle for Project Purity draws nothing for a draw its
  controller's own Notion Thief took.
- **Rejected**: Counting only draws nothing replaced, which The Royal Scions'
  ruling refutes. Counting the other player's card, which that player was not
  told to draw: under Truce it would take from the life a Notion Thief's
  controller gains for the cards they chose not to draw.
- **Site**: `Parun.Types.Draw.counted` and
  `Parun.Engine.Resolve.Arms.Zones.draw`, proved by the scenarios
  `rise-of-the-deathbringer-loses-life-for-each-card-a-doubled-draw-drew` and
  `struggle-for-project-purity-draws-nothing-for-a-draw-notion-thief-took`.
- **Issue**: #14787.
