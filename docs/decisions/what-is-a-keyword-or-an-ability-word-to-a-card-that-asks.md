# What is a keyword or an ability word to a card that asks

- **Question**: Second Stage of Magic Design asks whether two objects share "a
  keyword or ability word", and The Horizon Seeker how many "different named
  keyword and ability word" are among some. Which words are those, and when does
  an object have one?
- **Rules**: CR 207.2a, 207.2c, 207.2d, 305.7, 613.1f, 701.1, 702.1, 707.2; CR of 2026-11-06.
  Neither card has a ruling. The Seeker's reminder text counts "flying, landfall,
  and scry", and not flavor words, "enchant creature" or "mana".
- **Decision**: The ability words of CR 207.2c, the keyword abilities of CR 702
  but enchant, and the keyword actions of CR 701, every one: scry is one of
  them, and nothing sets "destroy" or "cast" apart from it. A word is its name
  alone, whatever its number, cost or quality: cycling and plainscycling are
  one, as are every landwalk, and "partner with" and partner. A class level is
  none.
  Legacy is a keyword ability too, and a player choosing one may choose enchant:
  Inspirational Antelope's rulings (2019-11-12) name the first and allow "any
  keyword ability". They bar it a keyword action.
  An object has the keyword abilities it has now, gained ones too and lost ones
  not. It has the ability words heading a line of its rules text, and the
  actions its text names, until it loses its abilities. Reminder text, flavor
  words and its own name name nothing. An action is named in whatever form does
  it or says it was done ("scries", "destroyed"), but not by a word for what
  something is: tapped, untapped, attached, an activated ability, a counter, the
  exile zone, double strike.
- **Rejected**: Keyword abilities alone: the Seeker's own example is an action.
  Only the actions with reminder text on cards: no rule draws that line. Enchant
  as a keyword ability, which CR 702.5 makes it: the one card that says calls it
  a game term, and the two cards, of one set, mean one thing. A keyword its text
  gives to something else ("target creature gains flying"): the object doesn't
  have it.
- **Site**: `Parun.Engine.RulesText.keywordNames`, `namesIn`, `phrases` and
  `everyNamed`.
  Proved by `Parun.RulesTextSpec` and the scenarios named
  `second-stage-of-magic-design-*` and `the-horizon-seeker-*`.
- **Issue**: #16916, #16925.
