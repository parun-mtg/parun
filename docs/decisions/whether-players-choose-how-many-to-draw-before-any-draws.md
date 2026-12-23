# Whether players choose how many to draw before any draws

- **Question**: "Each player may draw up to two cards" (Truce). Do all the
  players choose before anyone draws, or does each choose and draw in turn? It
  shows where a draw reveals something to a later chooser: a card dredged back.
- **Rules**: CR 101.4, 608.2e, 121.2c; CR of 2026-11-06. Diminishing Returns'
  ruling of 2016-06-08 has each player choose, "then draws those cards, then
  each other player in turn order does the same". Shah of Naar Isle's of
  2007-05-01 has each opponent choose in turn order and doesn't say when they
  draw. Indentured Djinn, Truce, Temporary Truce, Heartwood Storyteller and The
  Second Doctor have no ruling on it.
- **Decision**: Every player chooses first, in APNAP order, then each draws in
  that order. Diminishing Returns follows its ruling.
- **Rejected**: Reading Diminishing Returns' ruling onto every card worded like
  it. CR 608.2e puts an action's choices before the action, and CR 121.2c orders
  only the draws.
- **Site**: `data/cards/indentured-djinn.json` and the other cards named, held
  by `Parun.CardSpec`'s "no loop over players hides a choice inside its action";
  proved by the scenario
  `indentured-djinn-asks-every-player-for-a-number-before-anyone-draws`.
- **Issue**: #14553.
