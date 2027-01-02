# What a permanent originally was

- **Question**: Memnarchitect counts artifact creatures "that weren't originally
  artifact creatures". What was a Clone of one, a token, a face-down permanent
  or a transformed one, originally?
- **Rules**: CR 111.3, 707.2, 708.2a, 712.1, none of which defines "originally";
  CR of 2026-11-06. Memnarchitect has no rulings.
- **Decision**: What represents it, before any effect. A card is its printed
  face, its front one where it is double-faced, so a Clone of an artifact
  creature counts. A face-down card is the face it hides: its controller knows
  it, and no prompt says it. A token is what it was created with, so a token copy
  of an artifact creature doesn't count. A merged permanent is its topmost
  component, and a melded one its combined face.
- **Rejected**: Copiable values, by which a Clone would have been whatever it
  copies now. Answering nothing for a token, by which every artifact creature
  token would count. The face showing, by which transforming would change what a
  permanent once was.
- **Site**: `CardSide.Original`, filled in
  `Parun.Engine.Projection.View.viewOfCharacteristics`, proved by the
  `memnarchitect-*` scenarios.
- **Issue**: #16836.
