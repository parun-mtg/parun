# Whether players finish voting when every voter abstains

- **Question**: "Whenever players finish voting" (Model of Unity) after a vote
  "for up to one creature" (Vault 11: Voter's Dilemma) in which every player
  votes for nothing, or in which there is no creature to vote for. Did players
  vote?
- **Rules**: CR 701.38a, 101.3, 603.2g; CR of 2026-11-06.
- **Decision**: Yes. Voting for none is how each player carried out the
  instruction, so the vote took place and finished. A vote that lets nobody
  abstain and lists nothing (Council's Judgment with no permanent to name) was
  impossible for every player, so it never happened and nothing triggers.
- **Rejected**: No. CR 701.38a's "to vote, each player ... chooses one of those
  choices" read strictly makes an abstention no vote, but it would leave a
  finished "each player secretly votes" that no player finished.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.vote`'s `cast`; scenarios
  `model-of-unity-triggers-when-every-voter-abstains`,
  `model-of-unity-triggers-when-an-up-to-one-vote-lists-nothing` and
  `model-of-unity-does-not-trigger-on-a-vote-with-nothing-to-vote-for`.
- **Issue**: #15355.
