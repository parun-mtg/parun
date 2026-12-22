# Which simultaneous hits the chosen of two one-use replacements covers

- **Question**: Alice has activated Glarecaster twice, naming bob and carol,
  and two attackers damage her, or her and Glarecaster, at once. Each redirect
  reaches both hits. Does she choose once for both, or once per hit, spending
  both?
- **Rules**: CR 510.2, 614.3, 616.1, 616.1f, 700.1; Glarecaster's ruling
  (2004-10-04) has one redirect only; CR of 2026-11-06.
- **Decision**: Once. The redirect chosen takes every hit it reaches, and the
  other keeps its use. A hit the chosen one doesn't reach (a redirect naming
  another source) still meets the other. Where two players' damage meets the
  same two rows (bob has taken control of Glarecaster), each chooses for their
  own. A one-use prevention reaching both hits (Circle of Solace) is one of
  these rows.
- **Rejected**: Once per hit, or per recipient: the effect defines the event
  it looks for (CR 700.1), here everything dealt at once, so the redirect
  applied first leaves the second nothing to modify (CR 616.1f). Gideon's
  Sacrifice's ruling (2019-05-03) says of two copies that the damage dealt at
  once to "you and/or permanents you control" can't be split between them. One
  answer for every player: CR 616.1 gives each affected player a choice.
- **Site**: `Parun.Engine.Replacement.withoutPassedOver`, proved by the
  scenarios "glarecaster-activated-twice-spends-one-redirect-on-two-simultaneous-hits",
  "glarecaster-activated-twice-cannot-split-damage-to-itself-from-damage-to-its-controller",
  "glarecaster-taking-one-hit-leaves-another-to-a-redirect-naming-its-source",
  "glarecaster-activated-twice-still-meets-the-hit-a-redirect-naming-another-source-left",
  "glarecaster-activated-twice-then-stolen-lets-each-player-choose-for-their-own-damage"
  and "circle-of-solace-chosen-over-glarecaster-prevents-both-hits-and-leaves-the-redirect".
- **Issue**: #14534.
