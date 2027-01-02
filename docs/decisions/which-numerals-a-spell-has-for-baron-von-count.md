# Which numerals a spell has for Baron Von Count

- **Question**: Baron Von Count looks for a numeral "in its mana cost, text
  box, power, or toughness" of a spell as it is cast. Is the number a star
  stands for one of them, and is a numeral in reminder text?
- **Rules**: CR 207.1, 207.2, 208.2a, 708.4; its 2018-01-19 rulings make a
  numeral a digit, 12 holding a 1 and a 2, and a number word none; CR of
  2026-11-06.
- **Decision**: The digits written on the spell as it was cast. A star holds
  none, and a box of 1+* holds a 1. Reminder text is in the text box, so its
  digits count, as do those of mana symbols and abilities there. The face cast
  is the one read, and a face-down spell is a 2/2 with no text. No text change
  moves a digit, since none changes a number.
- **Rejected**: (a) The number a star has (CR 208.2a): a numeral is what is
  written, and a Dungrove Elder prints none there. (b) Leaving reminder text
  out: it has no effect on play, but the card asks what the box holds.
- **Site**: `Parun.Engine.Numeral.shown`; proved by the scenarios
  `a-dungrove-elder-cast-at-five-five-has-no-five-for-baron-von-count` and
  `baron-von-count-counts-down-by-numerals-and-destroys-a-player`.
- **Issue**: #16922.
