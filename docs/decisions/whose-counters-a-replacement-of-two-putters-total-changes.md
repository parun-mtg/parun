# Whose counters a replacement of two putters' total changes

- **Question**: In Two-Headed Giant carol's and dave's infect blockers each put
  a -1/-1 counter on alice's Hill Giant at once, and her Vizier of Remedies
  makes the two counters one. Whose is it? Nest of Scarabs, "whenever you put
  one or more -1/-1 counters on a creature", observes it.
- **Rules**: CR 101.4, 120.3b, 120.3d, 122.6, 510.2, 614.5; Vizier of Remedies'
  ruling of 2017-04-18 has it apply once to simultaneous damage; CR of
  2026-11-06. None says whose counter is saved or added.
- **Decision**: In APNAP order each putter keeps as many of their own counters
  as the new total has room for, and the first puts any the replacement adds.
  So the last putter in that order loses the counter, and the first puts Winding
  Constrictor's or Hardened Scales' additional one. A replacement naming a
  player ("if an opponent would put", Vorinclex, Monstrous Raider) changes each
  such player's counters on their own, and a doubling doubles each share.
- **Rejected**: Asking a player: no rule gives anyone the choice, CR 616.1's
  being between effects. One application per putter: it makes the ruling's one
  counter fewer two. Counting the total as every putter's: "that many" would
  then count one counter twice.
- **Site**: `Parun.Engine.Replacement.reshare`, proved by the scenarios
  "cr-510-2-vizier-of-remedies-saves-one-counter-from-two-teammates-infect-blockers"
  and
  "hardened-scales-adds-one-to-ornitharch-s-tribute-and-master-biomancer-counters-together",
  and the per-player reading at `Parun.Engine.Replacement.scaleShares`, proved
  by
  "cr-510-2-vorinclex-halves-each-teammate-s-share-of-the-poison-two-infect-attackers-give".
- **Issue**: #15007.
