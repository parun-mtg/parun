# How names are put in alphabetical order

- **Question**: Zzzyxas's Abyss destroys the nonland permanents "with the first
  name alphabetically". How do names with spaces, punctuation, digits or accents
  compare?
- **Rules**: CR 201.1, 201.2; CR of 2026-11-06. The card has no ruling.
- **Decision**: Word by word, as an index sorts: a space comes before every
  digit, and a digit before every letter. Case, punctuation and accents count
  for nothing, so "Éomer" sorts as "Eomer". Every word counts, "The" included. A
  permanent with several names stands at the first of them, and one with no name
  has none to be first, so it is passed over.
- **Rejected**: (a) By character code, which puts "Éomer" after "Zephyr Falcon"
  and a quotation mark before every letter. (b) Letter by letter with spaces
  dropped, which puts "Air Servant" after "Airborne Aid". (c) Setting "The"
  aside, which no Magic list does.
- **Site**: `Parun.Engine.NameWords.alphabeticalPlace`, proved by the scenarios
  `zzzyxas-abyss-passes-over-a-nameless-permanent-and-orders-names-word-by-word`
  and `zzzyxas-abyss-sorts-an-accented-letter-as-its-plain-one`.
- **Issue**: #16679.
