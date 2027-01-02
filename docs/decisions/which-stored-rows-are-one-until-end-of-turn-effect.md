# Which stored rows are one "until end of turn" effect

- **Question**: Grand Marshal Macie chooses "an 'until end of turn' or 'this
  turn' effect" to keep. Where one spell or ability makes several changes, which
  of them are one effect?
- **Rules**: CR 514.2, 611.1, 611.2, 611.2c ("a single continuous effect has
  parts"), 613.7b; her rulings of 2022-10-07 don't say. CR of 2026-11-06.
- **Decision**: What one source stored at one timestamp, with what it stored at
  the very next one for the same objects, players and duration. So Angelic
  Blessing's +3/+3 and flying are one effect, and a spell pumping one creature
  and shrinking another makes two. A permission to play several cards one
  resolution exiled is one effect.
- **Rejected**: Each change alone, which splits "gets +3/+3 and gains flying
  until end of turn" though it states one duration. All that one resolution
  made, which would keep changes to different objects together that the card
  states apart, and so give her controller more than one effect.
- **Site**: `Parun.Engine.TurnEffect.offered`, proved by the scenarios
  `grand-marshal-macie-keeps-both-halves-of-angelic-blessing` and
  `grand-marshal-macie-keeps-an-opponents-giant-growth-and-not-her-own-spell`.
- **Issue**: #16844.
