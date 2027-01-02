# Whether a permanent a cap keeps tapped was chosen not to untap

- **Question**: Grand Marshal Macie says "You may choose not to untap Grand
  Marshal Macie during your untap step. If you do, put a pause counter on it."
  Under Static Orb, her controller untaps two other permanents. Did they choose
  not to untap her?
- **Rules**: CR 101.2, 502.3; neither card has a ruling on it. CR of
  2026-11-06.
- **Decision**: No, where the permanents untapped left the cap no room for her:
  Static Orb kept her tapped. Where there was room, yes.
- **Rejected**: Yes, whenever she could have been one of the two. The choice
  Static Orb gives is which permanents untap, and hers is an option to decline an
  untap that would happen; reading the first as the second charges a counter and
  life for a choice her controller was not offered.
- **Site**: `Parun.Engine.Engine.determineUntap`, proved by the scenario
  `grand-marshal-macie-held-tapped-by-static-orb-gets-no-pause-counter`.
- **Issue**: #16844.
