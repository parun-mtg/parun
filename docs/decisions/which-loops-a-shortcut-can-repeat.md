# Which loops a shortcut can repeat

- **Question**: CR 733.2a lets a player propose a sequence of choices "based on
  the current game state and the predictable results of the sequence of
  choices". Which results of a pass just played are predictable, and does a
  pass count when it asks something it didn't ask before?
- **Rules**: CR 733.2a, 400.2, 400.7; CR of 2026-11-06.
- **Decision**: A pass is offered only once the engine has repeated it, answer
  for answer, from where the game now stands: every question the same, every
  answer still on offer, as many new objects made. A pass that takes a card from a
  library, draws, mills, reveals, looks at a card or uncovers a choice made in
  secret is not predictable, whoever it shows the card to; nor is one with a
  coin, a die, a shuffle or any other random result. An answer names what its
  object has become since (CR 400.7). Where no repeat goes that way, and the
  decisions just before the pass were by the same players and made as many
  objects each, an object they made is read as the one the latest pass made at
  the same place. What the other players did and chose is repeated with it, on
  the same terms.
- **Rejected**: (a) Allowing a hidden card its player has already seen, such as
  a scry of a known top card: a proposal every player must be able to weigh
  would rest on what one of them knows. (b) Answering a new question with the
  pass's nearest answer: that is a player's choice, made by the engine.
  Kiki-Jiki, Mirror Breaker and Felidar Guardian ask nothing for the first
  target, the only one, and ask for every later one, so their loop is offered
  from its second pass. (c) Trying the choice CR 733.2a calls conditional: a
  pass that goes otherwise in its fifth repeat is offered for four. (d) Leaving
  a loop that uses up what its last pass made to a start that avoids it: Warren
  Soultrader beside Chatterfang, Squirrel General is one action long, so none
  does. (e) Reading it so after one pass: what that used up may be another
  action's, which nothing shows the loop makes again.
- **Site**: `Parun.Engine.Shortcut.passes`, `lap`, `passBefore` and
  `unpredictable`; proved by the scenarios
  shortcut/cr-733-2a-a-pass-that-mills-is-not-repeated,
  shortcut/cr-733-2a-a-pass-that-looks-at-a-hidden-card-is-not-repeated,
  shortcut/cr-733-2a-a-pass-that-would-ask-something-new-is-not-offered-until-it-repeats,
  shortcut/cr-733-2a-a-repeated-pass-uses-up-what-the-last-one-made and
  shortcut/cr-733-2a-a-pass-using-up-what-another-action-made-is-not-repeated.
- **Issue**: #878, #16284.
