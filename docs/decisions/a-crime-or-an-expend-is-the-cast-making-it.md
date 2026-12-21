# A crime or an expend is the cast making it

- **Question**: Veyran, Voice of Duality doubles a triggered ability that "you
  casting or copying an instant or sorcery spell causes" to trigger. Casting
  such a spell can commit a crime, expend N, or make something a target. Does
  it cause "whenever you commit a crime" (At Knifepoint), "whenever you expend
  4" (Teapot Slinger) or "becomes the target of a spell" (Illuminator Virtuoso)
  abilities to trigger?
- **Rules**: CR 603.2d, 601.2c, 601.2h, 601.2i, 115.7, 700.13, 700.14; CR of
  2026-11-06. No ruling: Veyran's rulings (2021-04-16) name only magecraft.
- **Decision**: A crime and an expend, yes; becoming a target, no. CR 700.13
  defines a crime only as a player casting a spell (or activating or putting
  on the stack an ability) that targets an opponent or what they control, and
  CR 700.14 an expend only as paying a cost to cast a spell: neither exists
  apart from the cast, so the cast is what makes it. A crime an ability makes
  is no cast, and Veyran's instant-or-sorcery filter refuses it.
- **Rejected**: Doubling becoming a target too. It happens as the spell is
  cast (CR 601.2c) but is an event of its own, also made by a copy and by a
  change of targets (CR 115.7), so the cast is at most its occasion, as an
  entry is of the counters a permanent enters with
  (an-entrys-own-triggers-are-the-zone-changes.md). Doubling no crime or
  expend either, reading "casting" as CR 601.2i's event alone: that makes
  Veyran's "causes" no wider than "whenever you cast", which magecraft's own
  "cast or copy" condition already names.
- **Site**: `Parun.Engine.Event.Match.additionalPlayerTriggers`. Proved by the
  scenarios veyran-voice-of-duality-doubles-a-crime-your-instant-commits and
  veyran-voice-of-duality-doubles-an-expend-your-sorcery-makes.
- **Issue**: #13938.
