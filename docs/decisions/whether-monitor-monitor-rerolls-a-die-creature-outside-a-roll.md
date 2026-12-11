# Whether Monitor Monitor rerolls a Die creature outside a roll

- **Question**: Pippa, Duchess of Dice's rulings let "effects of cards like Wall
  of Fortune" reroll a Die creature at any time. Monitor Monitor's ruling says
  its reroll is decided right after the roll, "You can't wait and use it to
  reroll that die later". Can it reroll a Die creature at priority?
- **Rules**: CR 706.2, 706.2b; Pippa's rulings of 2020-02-29, Monitor
  Monitor's of 2022-10-07. CR of 2026-11-06.
- **Decision**: No. Only a modifier rerolling that one die and stating no
  number reaches a Die creature outside a roll: Wall of Fortune's shape. Monitor
  Monitor's reroll of "one or more dice you rolled" stays inside a roll.
- **Rejected**: Offering every reroll modifier stating no number: Monitor
  Monitor's own, later ruling forbids using it on a die after its roll.
- **Site**: `Parun.Engine.Dice.shownDieRerolls`'s `RerollReach.ThatDie`, proved
  by the scenario `monitor-monitor-does-not-reroll-a-die-creature-at-priority`.
- **Issue**: #8521.
