# Which draw is the first one drawn in a draw step

- **Question**: Chains of Mephistopheles, Alhammarret's Archive and Orcish
  Bowmasters' trigger except "the first one [they/you] draw in each of
  [their/your] draw steps". When a replacement
  took the drawer's CR 504.1 draw (dredge, a paid Zur's Weirding), is the next draw
  of that step the exempt one?
- **Rules**: CR 504.1, 121.1, 614.6; Chains' rulings of 2004-10-04 and 2007-09-16;
  CR of 2026-11-06.
- **Decision**: No. The exempt draw is the drawer's own CR 504.1 draw, on every
  card with this wording, so a replaced normal draw still uses the exemption up.
- **Rejected**: Counting the cards actually drawn, which the Oracle text, CR 614.6
  and Chains' 2004 ruling all allow: alice dredges her normal draw and Think
  Twice's draw is then the first she draws. It lost to Chains' 2007 ruling, "All
  other draws will be affected", which never mentions a replaced draw and so
  doesn't settle it.
- **Site**: `Parun.Engine.Replacement.matchesPrinted`'s `DrawR` arm, and
  `Parun.Engine.Event.Match`'s `PlayerDrawsNthCard` arm off `Drew.turnBased`.
  The scenarios
  `cr-504-1-chains-of-mephistopheles-takes-alice-s-think-twice-draw-after-she-dredged-her-normal`
  and
  `cr-504-1-orcish-bowmasters-shoots-on-think-twice-after-bob-dredged-his-draw-step-s-draw`
  prove it.
- **Issue**: #4781.
