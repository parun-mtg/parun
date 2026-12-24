# Whether Super-Adaptoid takes variant counters

- **Question**: Super-Adaptoid puts a haste counter on itself if its target has
  haste and it doesn't, then says "Do the same for" a list that includes trample.
  Choosing Thrasta, Tempest's Roar, does it also take a counter of trample over
  planeswalkers?
- **Rules**: CR 122.1b, 702.1c, 702.19c; CR of 2026-11-06. The card has no ruling.
- **Decision**: Yes, a counter of each variant of trample the target has, provided
  the Adaptoid has no trample ability of either kind.
- **Rejected**: A plain trample counter alone, reading CR 702.1c's "the same is
  true for ... or similar" as that phrase only. "Do the same for" introduces the
  same kind of list, and that rule covers "counters of that keyword", which CR
  122.1b lets be of a variant. Also rejected: judging each variant on its own, so
  that an Adaptoid with trample takes the variant's counter. The card asks whether
  it has trample, not which kind.
- **Site**: `data/cards/super-adaptoid.json`, proved by the scenarios
  `super-adaptoid-takes-a-trample-over-planeswalkers-counter-beside-the-trample-one`
  and `super-adaptoid-with-trample-takes-no-trample-over-planeswalkers-counter`.
- **Issue**: #15580.
