# Whether "them" includes a permanent whose control could not be gained

- **Question**: Broadcast Takeover says "Gain control of all artifacts your
  opponents control until end of turn. Untap them. They gain haste until end
  of turn." My Crushing Masterstroke says "those permanents" and "each of
  them". If Guardian Beast stops one from being gained, is it among them?
- **Rules**: CR 101.2, 101.3, 608.2c, 609.3; CR of 2026-11-06. Broadcast
  Takeover has no ruling, and My Crushing Masterstroke's of 2024-09-20 don't
  address it.
- **Decision**: Yes. "Them" is every permanent the first sentence names, so
  the protected one untaps and gains haste under its own controller. Only the
  part that is impossible is ignored (CR 101.3, 609.3).
- **Rejected**: Only the permanents gained. Cards that mean that say so:
  Coveted Falcon's "for each one they gained control of this way". Kiora
  Bests the Sea God's "Untap it" is the target whatever became of its
  control, and a group reads no differently.
- **Site**: `Parun.Oracle.Syntax.Control`'s `seized`, which reads such a group as
  bound before control of it is gained, and every card whose later sentence
  names the group, Mob Rule and Insurrection among them; proved by the scenarios
  `broadcast-takeover-untaps-an-artifact-guardian-beast-keeps-from-it` and
  `my-crushing-masterstroke-untaps-an-artifact-guardian-beast-keeps-from-it`.
- **Issue**: #15604.
