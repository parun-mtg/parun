# Whether "if it's a permanent card" asks each card of a merged creature

- **Question**: Yarus, Roar of the Old Gods returns a face-down creature that
  died "if it's a permanent card". The creature was a manifested Soul Summons
  with Gemrazer merged under it. What returns?
- **Rules**: CR 731.3c, 713.8c, 110.4a; CR of 2026-11-06.
- **Decision**: Each card the creature became is asked about and moved by
  itself, so Gemrazer returns and the sorcery card stays. Cryptic Pursuit's "if
  it's an instant or sorcery card" is the reverse: it exiles Soul Summons alone.
- **Rejected**: One question for the whole pile. Answered yes when any card
  qualifies, it returns a sorcery card to the battlefield; answered yes only
  when all do, it leaves behind a card the ability describes.
- **Site**: `data/cards/yarus-roar-of-the-old-gods.json` and
  `data/cards/cryptic-pursuit.json`, proved by the scenarios
  `cr-731-3c-yarus-returns-only-the-permanent-cards-of-a-face-down-merged-creature`
  and
  `cr-731-3c-cryptic-pursuit-exiles-only-the-sorcery-card-of-a-face-down-merged-creature`.
- **Issue**: #15621.
