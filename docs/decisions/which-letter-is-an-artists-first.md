# Which letter is an artist's first

- **Question**: Abstract Iguanart notes "the first letter of its artist's name".
  Which is that for `3°C`, `6VCR` or `Álvaro Calvo Escudero`, and for
  `宋其金/Song Qijin`, credited in two scripts?
- **Rules**: No rule says. The card's rulings (2020-02-29) take the first letter
  of the name as credited; for an artist credited in a language other than
  English, the first character that appears, a letter there or not; and for
  several artists the first letter of each.
- **Decision**: The first character of the name that is a letter of any
  alphabet, in upper case: `3°C` notes C, `6VCR` V and a credit in Chinese its
  first character. An accented letter is another than the plain one, so Álvaro
  Calvo Escudero's Á is new where an A has been noted. The name is the one
  `docs/decisions/which-artists-credits-name-the-same-person.md` leaves, so Song
  Qijin's is S.
- **Rejected**: Noting a digit, which is no letter. Dropping the accent: the
  rulings read the character as it is printed. Song Qijin's 宋: the credit is in
  English too, which that ruling does not speak of.
- **Site**: `Parun.Engine.NameWords.firstLetter`. Proved by the scenario
  `abstract-iguanart-notes-the-first-letter-of-a-credit-accent-and-all`.
- **Issue**: #16846.
