# Sets

What the set runs did (`docs/agents/orchestrating.md`), one row a run. A set
is complete when `data/decks/sets/<set>/all.txt` lists it: the suite reads
every list, so its cards stay in the pool. `data/decks/sets.json` holds each
set's name and release date. The rest of a run's record (its issues, PRs,
audits, readings and cost) is on its tracker; the page each set had here until
2026-12-28 is in git history, as `docs/sets/<set>.md`.

A finish adds its row, anything the set left out, and any audit lead nobody
filed.

## Left out

The owner's calls. Every other card of these sets is in the pool.

| Set | Left out |
| --- | --- |
| Unlimited (2ED) | Chaos Orb, a dexterity card (#250) |
| Legends (LEG) | Falling Star, a dexterity card |
| Conspiracy (CNS), no list | 9 conspiracies; 7 cards that matter only in the draft (#15834) |
| Conspiracy: Take the Crown (CN2), no list | 11 conspiracies; 5 cards that matter only in the draft (#15834) |
| Secret Lair Drop (SLD), no list | 6 un-cards: Applejack, Blacker Lotus, Fluttershy, Pinkie Pie, Rainbow Dash and the sticker sheet (#15834) |
| The List (PLST), no list | The conspiracies Hymn of the Wilds and Iterative Analysis; Agent of Acquisitions and Cogwork Librarian, which matter only while drafting (#15834) |
| Mystery Booster 2 (MB2), no list | Its 115 playtest cards (#15834) |
| Black Lotus Unknown Planechase (OUNK), Secret Lair Showcase Planes (PSSC) | Every plane printed only there (#9989) |

## Unfiled leads

What an audit or unit noted and nobody filed. None was verified against a
board unless it says so, and the code may have moved since: check one before
acting on it, and delete it here once it is settled.

- An optional cost is offered only if payable at announcement, though a mana
  ability drawing a card during payment could make it payable (#7165).
- An offered cast may not be offered when only paying Phyrexian mana with life
  makes it affordable (#7922).
- An optional connive is offered to a player who can't draw; no ruling
  (#7194).
- `TransformR` effects queued on the day/night settle road drain after that
  pass's state-based actions; no card produces one (#7660).
- `Replacement.halfLeft`'s tally keying across a batch, shared with `floorLeft`
  and `ceilingLeft`, is suspect (#11338).
- A repeated refused answer to an uncapped search is taken as it stands
  (#12190).
- Filling All Suns' Dawn's targets, one card can take two slots, against CR
  601.2c; no game state differs (#12333).
- Runesword's "deals damage after resolution only" reads
  `DealtDamageThisTurn`, so earlier damage that turn counts too (#13734).
- `ChooseDiscard` lists every nonland card, so picking two differently named
  ones fails payment and reverses the activation (#11308).
- `Count.boundRead` may over-count (#8368).
- Lapsed `While` rows apply on the non-player carriers until the sweep
  (#11971).
- A scenario's scripted answer that no prompt asked for may not fail (Magic
  Origins, #5798).
- Nothing proves: a teammate's planeswalker or battle attacked by Tromokratis
  (#11199), Eldrazi Temple's `activations` half (#11537), Liege of the Tangle's
  per-land expiry (#11510), Surgical Extraction's basic-land exclusion
  (#11456).

## Runs

Cards added, by how: `parun read` (or the translator before it) at the census,
by hand in a batch, or behind a capability. 6,407 cards were read, 20,482
written by hand and 1,489 waited on a capability or fix, the pooled run
included. Cards a run added from other sets are not counted, and a blank tracker
means the run had none of its own.

| Set | Code | Finished | Tracker | Read | By hand | Capability |
| --- | --- | --- | --- | --- | --- | --- |
| Seventh Edition | 7ED | 2026-10-23 |  | 60 | 39 | 10 |
| Sixth Edition | 6ED | 2026-10-23 |  | 105 | 75 | 21 |
| Eighth Edition | 8ED | 2026-10-24 |  | 57 | 56 | 7 |
| Ninth Edition | 9ED | 2026-10-24 |  | 48 | 45 | 5 |
| Magic 2010 | M10 | 2026-10-25 |  | 51 | 43 | 7 |
| Magic 2011 | M11 | 2026-10-25 |  | 40 | 46 | 5 |
| Tenth Edition | 10E | 2026-10-25 |  | 52 | 71 | 11 |
| Magic 2012 | M12 | 2026-10-27 |  | 37 | 59 | 9 |
| Magic 2013 | M13 | 2026-10-27 |  | 46 | 61 | 4 |
| Magic 2014 | M14 | 2026-10-27 |  | 49 | 70 | 3 |
| Magic 2015 | M15 | 2026-10-29 |  | 68 | 74 | 15 |
| Core Set 2019 | M19 | 2026-10-31 |  | 97 | 101 | 7 |
| Magic Origins | ORI | 2026-10-31 | #5798 | 76 | 105 | 17 |
| Core Set 2020 | M20 | 2026-11-01 |  | 79 | 126 | 15 |
| Core Set 2021 | M21 | 2026-11-01 |  | 54 | 147 | 10 |
| Foundations | FDN | 2026-11-03 |  | 112 | 217 | 18 |
| Fifth Edition | 5ED | 2026-11-04 |  | 40 | 104 | 25 |
| Fourth Edition | 4ED | 2026-11-04 |  | 19 | 48 | 10 |
| Revised Edition | 3ED | 2026-11-05 |  | 8 | 13 | 5 |
| Unlimited Edition | 2ED | 2026-11-06 |  | 8 | 5 | 6 |
| Reality Fracture | FRA | 2026-11-08 |  | 54 | 188 | 30 |
| The Hobbit | HOB | 2026-11-09 |  | 23 | 141 | 10 |
| Marvel Super Heroes | MSH | 2026-11-10 |  | 26 | 188 | 44 |
| Secrets of Strixhaven | SOS | 2026-11-11 | #6902 | 40 | 195 | 10 |
| Teenage Mutant Ninja Turtles | TMT | 2026-11-12 | #7055 | 32 | 138 | 6 |
| Avatar: The Last Airbender | TLA | 2026-11-13 | #7224 | 45 | 185 | 19 |
| Lorwyn Eclipsed | ECL | 2026-11-13 | #7101 | 37 | 171 | 30 |
| Edge of Eternities | EOE | 2026-11-14 | #7464 | 32 | 207 | 8 |
| Marvel's Spider-Man | SPM | 2026-11-14 | #7362 | 29 | 128 | 15 |
| Aetherdrift | DFT | 2026-11-15 | #7744 | 16 | 193 | 23 |
| Duskmourn: House of Horror | DSK | 2026-11-15 | #7844 | 22 | 200 | 23 |
| Final Fantasy | FIN | 2026-11-15 | #7568 | 43 | 226 | 17 |
| Tarkir: Dragonstorm | TDM | 2026-11-15 | #7692 | 36 | 187 | 7 |
| Bloomburrow | BLB | 2026-11-16 | #7966 | 42 | 177 | 19 |
| Outlaws of Thunder Junction | OTJ | 2026-11-16 | #8026 | 31 | 202 | 12 |
| The Big Score | BIG | 2026-11-16 | #8115 | 1 | 23 | 2 |
| Murders at Karlov Manor | MKM | 2026-11-17 | #8146 | 9 | 204 | 20 |
| The Lost Caverns of Ixalan | LCI | 2026-11-17 | #8300 | 34 | 199 | 24 |
| Wilds of Eldraine | WOE | 2026-11-17 | #8330 | 19 | 221 | 11 |
| Foundations Commander | FDC | 2026-11-18 | #8425 | 34 | 125 | 5 |
| March of the Machine | MOM | 2026-11-18 | #8595 | 29 | 194 | 20 |
| March of the Machine: The Aftermath | MAT | 2026-11-18 | #8509 | 1 | 39 | 2 |
| Star Trek | TRK | 2026-11-18 | #8379 | 16 | 242 | 20 |
| Star Trek Commander | TRC | 2026-11-18 | #8510 | 45 | 183 | 16 |
| Stardates | SDS | 2026-11-18 | #8510 | 3 | 17 | 1 |
| Dominaria United | DMU | 2026-11-19 | #8873 | 43 | 141 | 11 |
| Phyrexia: All Will Be One | ONE | 2026-11-19 | #8735 | 34 | 184 | 7 |
| Reality Fracture Commander | FRC | 2026-11-19 | #8733 | 9 | 29 | 8 |
| The Brothers' War | BRO | 2026-11-19 | #8823 | 42 | 183 | 9 |
| Kamigawa: Neon Dynasty | NEO | 2026-11-20 | #9023 | 19 | 205 | 12 |
| Streets of New Capenna | SNC | 2026-11-20 | #8932 | 34 | 180 | 12 |
| Innistrad: Crimson Vow | VOW | 2026-11-21 | #9113 | 31 | 175 | 10 |
| Innistrad: Midnight Hunt | MID | 2026-11-21 | #9196 | 32 | 179 | 14 |
| Adventures in the Forgotten Realms | AFR | 2026-11-22 | #9312 | 35 | 181 | 12 |
| Strixhaven: School of Mages | STX | 2026-11-22 | #9483 | 42 | 183 | 9 |
| Magic Online Avatars | PMOA | 2026-11-26 | #9812 | 13 | 32 | 29 |
| Vanguard Series | PVAN | 2026-11-26 | #9810 | 11 | 17 | 0 |
| Archenemy schemes | schemes | 2026-11-27 | #9927 | 4 | 78 | 13 |
| Kaldheim | KHM | 2026-11-28 | #10120 | 37 | 185 | 12 |
| Planechase planes | OHOP, OPC2, OPCA | 2026-11-28 | #9989 | 5 | 84 | 29 |
| Zendikar Rising | ZNR | 2026-11-28 | #10174 | 35 | 186 | 9 |
| Ikoria: Lair of Behemoths | IKO | 2026-11-29 | #10254 | 23 | 160 | 22 |
| Theros Beyond Death | THB | 2026-11-29 | #10303 | 48 | 174 | 5 |
| Throne of Eldraine | ELD | 2026-11-29 | #10337 | 45 | 176 | 3 |
| Dominaria | DOM | 2026-11-30 | #10501 | 44 | 138 | 3 |
| Guilds of Ravnica | GRN | 2026-11-30 | #10462 | 57 | 133 | 5 |
| Ravnica Allegiance | RNA | 2026-11-30 | #10416 | 57 | 136 | 8 |
| Rivals of Ixalan | RIX | 2026-11-30 | #10560 | 34 | 111 | 5 |
| War of the Spark | WAR | 2026-11-30 | #10362 | 37 | 155 | 10 |
| Amonkhet | AKH | 2026-12-01 | #10675 | 50 | 136 | 5 |
| Hour of Devastation | HOU | 2026-12-01 | #10633 | 33 | 117 | 3 |
| Ixalan | XLN | 2026-12-01 | #10612 | 67 | 128 | 1 |
| Aether Revolt | AER | 2026-12-03 | #10743 | 36 | 121 | 1 |
| Kaladesh | KLD | 2026-12-03 | #10783 | 50 | 133 | 4 |
| Eldritch Moon | EMN | 2026-12-04 | #10834 | 43 | 126 | 2 |
| Oath of the Gatewatch | OGW | 2026-12-04 | #10968 | 20 | 123 | 2 |
| Shadows over Innistrad | SOI | 2026-12-04 | #10889 | 45 | 171 | 6 |
| Battle for Zendikar | BFZ | 2026-12-05 | #11001 | 49 | 150 | 3 |
| Dragons of Tarkir | DTK | 2026-12-05 | #11051 | 44 | 138 | 6 |
| Fate Reforged | FRF | 2026-12-05 | #11093 | 35 | 87 | 3 |
| Khans of Tarkir | KTK | 2026-12-05 | #11125 | 49 | 114 | 0 |
| Born of the Gods | BNG | 2026-12-06 | #11172 | 22 | 109 | 5 |
| Dragon's Maze | DGM | 2026-12-06 | #11241 | 34 | 82 | 2 |
| Gatecrash | GTC | 2026-12-06 | #11264 | 49 | 135 | 1 |
| Journey into Nyx | JOU | 2026-12-06 | #11146 | 31 | 106 | 2 |
| Theros | THS | 2026-12-06 | #11206 | 54 | 116 | 2 |
| Avacyn Restored | AVR | 2026-12-07 | #11314 | 44 | 100 | 7 |
| Dark Ascension | DKA | 2026-12-07 | #11348 | 39 | 74 | 5 |
| Innistrad | ISD | 2026-12-07 | #11384 | 60 | 114 | 5 |
| Mirrodin Besieged | MBS | 2026-12-07 | #11466 | 40 | 69 | 0 |
| New Phyrexia | NPH | 2026-12-07 | #11433 | 41 | 73 | 3 |
| Return to Ravnica | RTR | 2026-12-07 | #11292 | 46 | 119 | 2 |
| The Hobbit Eternal | HOC | 2026-12-07 | #11378 | 12 | 74 | 2 |
| Alara Reborn | ARB | 2026-12-08 | #11601 | 32 | 88 | 3 |
| Rise of the Eldrazi | ROE | 2026-12-08 | #11516 | 46 | 123 | 4 |
| Scars of Mirrodin | SOM | 2026-12-08 | #11500 | 71 | 97 | 0 |
| Worldwake | WWK | 2026-12-08 | #11547 | 22 | 94 | 2 |
| Zendikar | ZEN | 2026-12-08 | #11565 | 49 | 130 | 3 |
| Conflux | CON | 2026-12-09 | #11641 | 50 | 61 | 2 |
| Eventide | EVE | 2026-12-09 | #11679 | 58 | 93 | 3 |
| Shadowmoor | SHM | 2026-12-09 | #11702 | 88 | 127 | 6 |
| Shards of Alara | ALA | 2026-12-09 | #11655 | 66 | 103 | 2 |
| Future Sight | FUT | 2026-12-10 | #11954 | 28 | 88 | 6 |
| Lorwyn | LRW | 2026-12-10 | #11793 | 73 | 147 | 10 |
| Morningtide | MOR | 2026-12-10 | #11745 | 15 | 98 | 5 |
| Ravnica: City of Guilds | RAV | 2026-12-10 | #11826 | 73 | 138 | 4 |
| Time Spiral | TSP | 2026-12-10 | #11829 | 52 | 172 | 8 |
| Urza's Saga | USG | 2026-12-10 | #11828 | 55 | 133 | 5 |
| Champions of Kamigawa | CHK | 2026-12-11 | #12212 | 54 | 169 | 3 |
| Coldsnap | CSP | 2026-12-11 |  | 34 | 86 | 10 |
| Dissension | DIS | 2026-12-11 | #12144 | 26 | 110 | 6 |
| Guildpact | GPT | 2026-12-11 | #12195 | 38 | 97 | 0 |
| Planar Chaos | PLC | 2026-12-11 | #12011 | 36 | 91 | 4 |
| Time Spiral Timeshifted | TSB | 2026-12-11 | #12077 | 20 | 52 | 2 |
| Betrayers of Kamigawa | BOK | 2026-12-12 | #12264 | 19 | 124 | 4 |
| Darksteel | DST | 2026-12-12 | #12337 | 28 | 96 | 3 |
| Fifth Dawn | 5DN | 2026-12-12 | #12324 | 36 | 79 | 0 |
| Saviors of Kamigawa | SOK | 2026-12-12 | #12301 | 24 | 112 | 3 |
| Judgment | JUD | 2026-12-13 | #12906 | 26 | 77 | 7 |
| Legions | LGN | 2026-12-13 | #12789 | 23 | 77 | 0 |
| Mirrodin | MRD | 2026-12-13 | #12618 | 62 | 121 | 7 |
| Onslaught | ONS | 2026-12-13 | #12802 | 38 | 189 | 13 |
| Scourge | SCG | 2026-12-13 | #12672 | 17 | 90 | 4 |
| Apocalypse | APC | 2026-12-14 | #13056 | 36 | 63 | 9 |
| Odyssey | ODY | 2026-12-14 | #12984 | 104 | 144 | 14 |
| Planeshift | PLS | 2026-12-14 | #13095 | 24 | 89 | 4 |
| Torment | TOR | 2026-12-14 | #12948 | 23 | 90 | 5 |
| Invasion | INV | 2026-12-15 | #13134 | 86 | 161 | 5 |
| Mercadian Masques | MMQ | 2026-12-17 | #13232 | 79 | 161 | 5 |
| Nemesis | NEM | 2026-12-17 | #13205 | 34 | 77 | 4 |
| Prophecy | PCY | 2026-12-17 | #13182 | 25 | 79 | 3 |
| Exodus | EXO | 2026-12-18 | #13320 | 38 | 49 | 12 |
| Stronghold | STH | 2026-12-18 | #13343 | 35 | 59 | 3 |
| Tempest | TMP | 2026-12-18 | #13367 | 70 | 125 | 5 |
| Urza's Destiny | UDS | 2026-12-18 | #13268 | 32 | 61 | 0 |
| Urza's Legacy | ULG | 2026-12-18 | #13279 | 32 | 66 | 2 |
| Alliances | ALL | 2026-12-19 | #13564 | 15 | 75 | 14 |
| Homelands | HML | 2026-12-19 | #13609 | 28 | 39 | 1 |
| Mirage | MIR | 2026-12-19 | #13517 | 55 | 124 | 10 |
| Visions | VIS | 2026-12-19 | #13457 | 13 | 76 | 7 |
| Weatherlight | WTH | 2026-12-19 | #13411 | 23 | 69 | 12 |
| Antiquities | ATQ | 2026-12-20 | #13818 | 10 | 12 | 7 |
| Fallen Empires | FEM | 2026-12-20 | #13694 | 15 | 46 | 2 |
| Ice Age | ICE | 2026-12-20 | #13625 | 55 | 121 | 20 |
| Legends | LEG | 2026-12-20 | #13748 | 34 | 105 | 21 |
| The Dark | DRK | 2026-12-20 | #13715 | 18 | 30 | 4 |
| Arabian Nights | ARN | 2026-12-21 | #13843 | 6 | 16 | 1 |
| Lorwyn Eclipsed Commander | ECC | 2026-12-21 | #13978 | 4 | 26 | 1 |
| Marvel Super Heroes Commander | MSC | 2026-12-21 | #13983 | 63 | 305 | 10 |
| Secrets of Strixhaven Commander | SOC | 2026-12-21 | #13908 | 10 | 102 | 11 |
| Teenage Mutant Ninja Turtles Eternal | TMC | 2026-12-21 | #13954 | 5 | 72 | 1 |
| The Lord of the Rings: Tales of Middle-earth | LTR | 2026-12-21 | #13871 | 14 | 179 | 9 |
| Avatar: The Last Airbender Eternal | TLE | 2026-12-22 | #14474 | 32 | 80 | 1 |
| Commander Legends: Battle for Baldur's Gate | CLB | 2026-12-22 | #14414 | 57 | 271 | 22 |
| Doctor Who | WHO | 2026-12-22 | #14080 | 9 | 142 | 22 |
| Fallout | PIP | 2026-12-22 | #14256 | 6 | 125 | 15 |
| Final Fantasy Commander | FIC | 2026-12-22 | #14351 | 8 | 109 | 6 |
| Modern Horizons 2 | MH2 | 2026-12-22 | #14449 | 61 | 142 | 7 |
| Modern Horizons 3 | MH3 | 2026-12-22 | #14078 | 11 | 219 | 12 |
| Warhammer 40,000 Commander | 40K | 2026-12-22 | #14107 | 26 | 129 | 6 |
| Commander Legends | CMR | 2026-12-23 | #15073 | 30 | 113 | 12 |
| Commander Masters | CMM | 2026-12-23 | #15189 | 7 | 72 | 6 |
| Modern Horizons | MH1 | 2026-12-23 | #14927 | 71 | 86 | 3 |
| Assassin's Creed | ACR | 2026-12-24 |  | 24 | 73 | 3 |
| Edge of Eternities Commander | EOC | 2026-12-24 | #15753 | 4 | 26 | 3 |
| Marvel's Spider-Man Eternal | SPE | 2026-12-24 |  | 10 | 12 | 0 |
| Tales of Middle-earth Commander | LTC | 2026-12-24 |  | 12 | 64 | 8 |
| Pooled ring-one run, below | | 2026-12-26 | #15834 | 225 | 1138 | 99 |

SDS ran on TRC's tracker. The Archenemy run covered every scheme and the
Planechase run every plane and phenomenon, whichever set printed them.

## The pooled run

One tracker (#15834) for 71 supplemental sets whose missing cards
overlapped: its 1462 cards filled 2141 places in their lists.

SOA, PZA, FCA, TDC, DRC, J25, DSC, BLC, OTC, CLU, MKC, LCC, REX, WOT, WOC,
MUL, MOC, ONC, BRC, BOT, DMC, NCC, NEC, VOC, MIC, AFC, KHC, ZNC, G18, MPS,
MBC, SLZ, MAR, INR, M3C, RVR, SPG, SCD, J22, SLC, GN3, 2X2, SLX, C21, TSR,
2XM, JMP, C20, GN2, C19, SS2, GNT, MED, C18, GS1, BBD, CM2, A25, E02, IMA,
C17, CMA, C16, EMA, C15, V15, C14, DDN, C13, CM1, CMD.

- Of the 24 capability issues its batches filed, eight needed no engine code:
  try a card with the lint aside before filing its capability.
- A batch PR cost about three times a capability PR's cache reads (16M against
  5M) and added about 19 cards to its one.
- Reversible printings (`X // X`) sent 63 cards already in the pool to a
  census: name them once.

## Complete without a run

Other work had already brought every card of these.

EOS, OTP, BRR, STA, ZNE, MP2, EXP, CP3, CP2, CP1, CST, MGB, H2R, DMR, DBL,
CC2, Q06, H1R, CC1, SS3, SLU, GK2, UMA, PUMA, GK1, SS1, DDU, V17, DDT, G17,
W17, DDS, MM3, DDR, V16, W16, DDQ, DDP, MM2, DDO, JVC, GVL, EVG, DVD, V14,
MD1, DDM, DDL, V13, MMA, DDK, DDJ, V12, DDI, PD3, DDH, V11, DDG, PS11, PD2,
DDF, V10, DPA, DDE, H09, DDD, V09, DDC, DD2, DRB, DD1, PHUK, PSAL, DKM, BTD,
BRB, ATH, RQS, RIN, REN, CHR, BCHR, ARC, HOP, OM1, PA1, PIO, EA3, SIS, SIR,
EA2, EA1, HA5, KLR, AKR, AJMP, HA3, HA2, HA1, TPR, TD2, ME4, TD0, ME3, ME1.

The Portal and Starter sets (POR, P02, PTK, S99, S00) and ITP were completed
in October and November 2026, before runs had trackers.
