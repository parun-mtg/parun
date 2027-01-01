# Missing cards

Every card known to be out of the pool, one to a row, under its MTGJSON name.
Brackets tell it from a card that shares its name.

- **Impossible**: the engine can't know or hold what the card asks for, or the
  card breaks something every subsystem relies on. The owner's call, and no
  issue is open for it.
- **Not yet**: nothing rules it out. Most need something the engine lacks. An
  issue is named where one is open; a card without one needs none until someone
  starts on it.

A PR that adds a card deletes its row. One that leaves a card out adds a row
saying what it needs. Only the owner calls a card impossible. `docs/design.md`
section 6 says what is out of scope and why.

| Card | Sets | Status | Why not, or what it needs | Issue |
| --- | --- | --- | --- | --- |
| A Container of Booster Packs | UNK | Impossible | Opening a booster pack |  |
| A Girl and Her Dogs | MB2 | Not yet | A token its creator names | #16673 |
| A Good Thing | CMB1, CMB2 | Not yet | Spells and abilities you control can't destroy, exile or target it, or make you sacrifice it | #16663 |
| A Real Handful | UNF | Impossible | What a player says, does, knows or is |  |
| Abbot of the Sacred Meeple | MB2 | Impossible | Another board game's rules |  |
| Abian, Luvion Usurper | CMB1, CMB2 | Impossible | A player who is also a permanent, their life its loyalty |  |
| Abstract Iguanart | UND | Not yet | A card's artist, and a letter noted | #16625 |
| Abyssal Lotus | NAU | Not yet | Its release: the set is not out yet |  |
| "Ach! Hans, Run!" | UNH | Impossible | What a player says, does, knows or is |  |
| Acornelia, Fashionable Filcher | ULST, UND | Impossible | Its art |  |
| Across the Multiverse | UNK | Not yet | What is printed on the card's printings | #16705 |
| Advanced Tactics | UNK | Impossible | A 5x5 grid of creatures, moved a space at a time, and blocks only between neighbours |  |
| Adventurer Beguiler | UNK | Not yet | A target card on an adventure, which is then on an adventure for another player instead | #16705 |
| Aesthetic Consultation | UNH | Not yet | A card's artist | #16625 |
| Aggressive Detective | UNK | Not yet | Commanders kept secret until first cast, and whether all of yours have been revealed | #16705 |
| Agoraphobic Phyrexian | UNK | Impossible | The plane effects of one 2023 event, which no game has |  |
| Alesha, Who Makes History | PUNK | Impossible | Which characters are trans, which no card data holds |  |
| Alexander Clamilton | ULST, UND | Impossible | Printed lines of text |  |
| All-Star Kicker | MB2 | Not yet | Assist kicker, a kicker cost another player may help pay, and passing the ball: a teammate given control of a permanent or a card in hand | #16673 |
| All-You-Can-Eat Buffet | PF25 | Impossible | A Food sacrificed from a library, against CR 701.21a |  |
| Altar of Mogis | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Ambiguity | UNH | Impossible | Its Oracle text parses several ways; a reading first |  |
| Amped Up | UNF | Impossible | The players' surroundings or belongings |  |
| An Incident Has Occurred | UNF | Impossible | What a player says, does, knows or is |  |
| Animate Graveyard | UNF | Impossible | Animate Library's case, for a graveyard that is a creature, with the text boxes of the creature cards in it |  |
| Animate Library | ULST, UST | Impossible | A library that is also an artifact creature on the battlefield |  |
| Animate Object | UNF | Not yet | A blank token that takes stickers; the object itself never matters (its rulings) |  |
| Applejack | SLD | Impossible | A physical act or object (a toy) |  |
| Art Appreciation | UNF | Impossible | People outside the game |  |
| Artful Looter | UNH | Not yet | A card's artist | #16625 |
| Artist Alley | UNK | Impossible | A physical act or object (signatures on the card) |  |
| Ashiok, Genderfear | PUNK | Not yet | Loyalty removed from your planeswalkers, spent as mana | #16652 |
| Ashnod's Coupon | PAL04, UGL | Impossible | A physical act or object (a drink) |  |
| Ass Whuppin' | PUNH, UNH | Impossible | People outside the game |  |
| Assembled Ensemble | UNF | Impossible | Its art |  |
| Assquatch | UNH | Impossible | ½ power or toughness; every amount is a finite whole number |  |
| Astroquarium | UNF | Impossible | Its art |  |
| At Least It's a Dry Heat | UNK | Impossible | Damage that can't be compared to the east coast's, a clause no game can read |  |
| Atinlay Igpay | UNH | Impossible | What a player says, does, knows or is |  |
| A-Town | UNK | Impossible | The players' surroundings or belongings (the city) |  |
| Autograph Book | UNF | Impossible | People outside the game |  |
| Avatar of Me | ULST, UND, UNH | Impossible | What a player says, does, knows or is |  |
| Awoken Nephilim | UNK | Not yet | A name or a number chosen in deck building and written on the card | #16705 |
| AWOL | UND, UNH | Not yet | A place a card goes to that no effect returns it from | #16630 |
| Axe of the Warmonger | THP3 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Azra Matchthrower | UNK | Not yet | Battlebond, soulbond with a battle | #16705 |
| Bad Ass | UNH | Impossible | What a player says, does, knows or is |  |
| Bad Knight | UNK | Impossible | Which team (Mirran or Phyrexian) a player was on at one 2023 event, and a point scored for it |  |
| Bag Check | UNF | Impossible | People outside the game |  |
| Banned Eldraine Card | UNK | Not yet | An additional cost whose choice makes the card another card in every zone for the rest of the game | #16705 |
| Bar Entry | UNF | Impossible | Its art |  |
| Barce, Friend Finder | UNK | Not yet | Partner given to any other legend of one color or fewer, and a dead legend that takes the place of ONE of your commanders | #16705 |
| Baron Von Count | ULST, UST | Not yet | A counter at a numeral, and which numerals a spell's text holds | #16689 |
| Bat- | UND | Not yet | Augment: a card combined with a host | #16624 |
| Bear with Set's Mechanic | CMB1, CMB2 | Not yet | Aggressive, an additional combat phase after the first where only creatures with aggressive attack, added only if you control one as the first ends | #16663 |
| Better Than One | ULST, UST | Impossible | People outside the game |  |
| B.F.M. (Big Furry Monster) | UGL | Not yet | Two cards cast together as one spell and one 99/99 permanent | #16669 |
| Bicycle Elemental | PF26 | Impossible | Whether letters spell a word, which the players settle |  |
| Bin Chicken | UNK | Not yet | Food tokens treated as though they were Junk, and the reverse, at their controller's choice | #16705 |
| Bind // Liberate | CMB1, CMB2 | Not yet | A name another card has, which `Parun.Registry` refuses | #16663 |
| B-I-N-G-O | ULST, UND, UNH | Not yet | Counters on numbers printed on a card | #16629 |
| Biting Remark | CMB1, CMB2 | Not yet | Scrycast, a cast in the middle of a scry | #16663 |
| Blacker Lotus | OLEP, SLD, UGL | Impossible | A physical act or object (the card torn up) |  |
| Blood Poet | CMB1, CMB2 | Not yet | Spark, loyalty-like abilities paid in spark counters, one a turn among all your permanents | #16663 |
| Blu, Mansion Prince | UNK | Not yet | A token copy of one half of a random Room card, unlocked | #16705 |
| Blue Ribbon | UNF | Impossible | People outside the game |  |
| Blue Screen of Death | UNK | Impossible | A physical act or object (the seconds taken) |  |
| Blufferfish | UNF | Impossible | What a player says, does, knows or is |  |
| Blurry Beeble | UST | Impossible | What a player says, does, knows or is |  |
| Blurry Visionary | MB2 | Impossible | A physical act or object (two cards in one sleeve) |  |
| Blustering Barnyard | UNK | Not yet | Storm on a land that is played, and pawprint modes counted by the spells cast this turn on an activated ability | #16705 |
| B.O.B. (Bevy of Beebles) | ULST, UND | Not yet | A planeswalker whose loyalty is a count of tokens | #16634 |
| Bog Humbugs | HHO | Impossible | What a player says, does, knows or is |  |
| Boltfire | MB2 | Not yet | Flashforward, an alternative cost from exile alone, the spell put on the bottom of the library whenever it leaves the stack | #16673 |
| Bone Rattler | CMB1, CMB2 | Impossible | Token cards, both token and card, put into a graveyard |  |
| Boomstacker | UND | Impossible | A physical act or object |  |
| Booster Tutor | PAL04, UND, UNH | Impossible | Opening a booster pack |  |
| Border Guardian | UST | Not yet | The border of a spell's card | #16689 |
| Bosom Buddy | UNH | Impossible | ½ damage or life; every amount is a finite whole number |  |
| Boulder Jockey | MB2 | Not yet | {D}, paid by giving up a land play, on casting and in a trigger | #16673 |
| Bow of the Hunter | THP3 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Brigid, Who's Seen Some Stuff | MB2 | Not yet | Thoughtweft, all printed keywords of other creatures you control with thoughtweft | #16673 |
| "Brims" Barone, Midway Mobster | UNF | Impossible | What a player says, does, knows or is |  |
| Bringer of Green Zenith's Twilight | UNK | Not yet | An alternative cost that fixes X at 5, so that the spell's mana value reads it too | #16705 |
| Bronze Calendar | UGL, UND | Impossible | What a player says, does, knows or is |  |
| Brushstroke Paintermage | UNH | Not yet | A card's artist, and changing it | #16625 |
| Bucket List | CMB1, CMB2 | Not yet | Counters on a tracker list, no object, one for each of five card types | #16663 |
| Built Bear | MB2 | Not yet | Legacy, options circled in deck building that change the card's own text and mana cost | #16673 |
| Bureaucracy | UGL | Impossible | What a player says, does, knows or is |  |
| Burning Cinder Fury of Crimson Chaos Fire | UGL | Not yet | "if that player didn't tap any nonland permanents that turn" | #16669 |
| Bursting Beebles | UNH | Not yet | A card's artist | #16625 |
| Buzzing Whack-a-Doodle | UST | Not yet | Two players' secret choices as a permanent enters, deciding its ability | #16689 |
| By Gnome Means | ULST, UST | Not yet | A counter of any kind a printed card refers to, an open choice | #16689 |
| Byode, Inverse Sun | PH21 | Impossible | Which universe a card is from |  |
| Calmwater Mentor | NAU | Not yet | Its release: the set is not out yet |  |
| capital offense | UST | Not yet | The capital letters in a rules text | #16626 |
| Captain (Rank) | OUNK | Not yet | The card type Rank, which no rule defines | #16509 |
| Cardpecker | UNH | Impossible | What a player says, does, knows or is |  |
| Carnival Barker | UNF | Impossible | People outside the game |  |
| Carnivorous Death-Parrot | UND, UNH | Impossible | What a player says, does, knows or is |  |
| Catch of the Day | MB2 | Not yet | A triggered ability picked as it enters that copies as part of the card (its ruling) | #16673 |
| Censorship | UGL | Impossible | What a player says, does, knows or is |  |
| Centrifuge | UNF | Not yet | Each player draws from the library of the player to their right, so a hand holds a card that is not its owner's (its rulings) | #16689 |
| Champion of the Hareish | MB2 | Not yet | A buddy list, creature types a player keeps for the game | #16673 |
| Chandra's Dragonmech | UNK | Impossible | Which team (Cloudspire or Speed Demons) a player was on at one 2025 event |  |
| Chaos Confetti | UGL | Impossible | A physical act or object |  |
| Chaos Orb | 2ED, 30A, CED, CEI, LEA, LEB, O90P | Not yet | A flip that can miss, and the permanent it lands on | #250 |
| Chaos Wrap | HHO | Impossible | A physical act or object |  |
| Charm School | UGL | Impossible | A physical act or object |  |
| Chatzuk, Mighty Guitarist | MB2 | Not yet | A trigger on creatures attacking in a band, reading the band | #16673 |
| Cheap Ass | UNH | Impossible | ½ generic mana in a cost, and ½ toughness; every amount is a finite whole number |  |
| Cheatyface | UND, UNH | Impossible | What a player says, does, knows or is |  |
| Cheer | HHO | Impossible | What a player says, does, knows or is |  |
| Chicago Loop | UNK | Not yet | Paying X speed as a cost, and an orange Bear | #16705 |
| Chief Engineer (Rank) | OUNK | Not yet | The card type Rank, which no rule defines | #16509 |
| Chief Medical Officer (Rank) | OUNK | Not yet | The card type Rank, which no rule defines | #16509 |
| Chivalrous Chevalier | UST | Impossible | What a player says, does, knows or is |  |
| Chronobot | CMB1, CMB2 | Not yet | Two players switch upkeep steps | #16663 |
| Circle of Protection: Art | PAL04, UNH | Not yet | A card's artist | #16625 |
| City of Ass | UNH | Impossible | One and one-half mana of any one color; every amount is a finite whole number |  |
| Claire D'Loon, Joy Sculptor | UNF | Impossible | Tokens you own become cards that are still tokens, and go on existing in any zone |  |
| Clam Session | UGL | Impossible | What a player says, does, knows or is |  |
| Clamilton Estate | OUNK | Impossible | Printed lines of text |  |
| Clay Pigeon | UGL | Impossible | A physical act or object |  |
| Clear, Fair Magic | UNK | Not yet | Targets that are no permanent: an emblem, a dungeon, the monarchy | #16691 |
| Clear, the Mind | UNK | Not yet | Two card names that make one file name, Clear the Mind being the other | #16705 |
| Cleaver Blow | MB2 | Not yet | Multicleave, any of six bracketed passages removed | #16673 |
| Clever Combo | UST | Not yet | Whether a card has augment | #16624 |
| Cloak of the Philosopher | THP3 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Clocknapper | ULST, UST | Not yet | One phase of another player's turn taken as your own | #16689 |
| Collectigull // Only the Best | PH19 | Not yet | Protection from common, so rarity, and Booster Fun cards, a frame treatment the printing table doesn't hold | #16682 |
| Collector Protector | UNH | Not yet | A cost that gives an opponent a card from outside the game | #16682 |
| Command From the Shadows | UNK | Not yet | Commanders kept secret until first cast, and whether all of yours have been revealed | #16705 |
| Command the Chaff | CMB1, CMB2 | Not yet | Looking at an opponent's sideboard and casting a card from it | #16663 |
| Common Courtesy | UGL, UND | Impossible | What a player says, does, knows or is |  |
| Common Curve Filler | UNK | Not yet | A name or a number chosen in deck building and written on the card | #16705 |
| Compleated Clone Shell | UNK | Not yet | Four random cards of the sideboard looked at, one exiled face down | #16705 |
| Consuming Rage | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Convention Maro | PF24 | Not yet | Artists, watermarks and a card's orientation | #16625 |
| Cover the Spot | UNF | Impossible | A physical act or object |  |
| Cramped Bunker | ULST, UST | Impossible | A physical act or object |  |
| Creature Guy | UNH | Impossible | What a player says, does, knows or is |  |
| Crux of Mirrodin | UNK | Not yet | The sets a card was first printed in | #16705 |
| Curse of the Fire Penguin // Curse of the Fire Penguin Creature | UNH | Not yet | An Aura that flips and gives its lower half to the creature it enchants, which then returns the card as it dies | #16682 |
| D00-DL, Caricaturist | UNF | Impossible | A physical act or object |  |
| Dance of Flame | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Dance of Panic | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Dart Throw | UNF | Impossible | A physical act or object |  |
| Deadhead | UGL | Impossible | What a player says, does, knows or is |  |
| Deal Damage | UNH | Impossible | What a player says, does, knows or is |  |
| Decorated Knight // Present Arms | HHO | Impossible | The players' surroundings or belongings (another deck brought) |  |
| Defective Detective | UST | Impossible | People outside the game |  |
| Defender of the Queue | MB2 | Not yet | Creatures kept in an order from left to right | #16673 |
| Delphia, Undecided | UNK | Impossible | Which team won one 2023 event |  |
| Demo Tables | OUNK | Impossible | What a player says, does, knows or is |  |
| Demon Detective | UNK | Not yet | Commanders kept secret until first cast, and whether all of yours have been revealed | #16705 |
| Descend on the Prey | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Devil K. Nevil | UNF | Impossible | A physical act or object |  |
| Disorienting Glower | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Distract the Hydra | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Dockbreacher | UNK | Not yet | An opponent's Treasures beyond the first each turn replaced by your drawing a card | #16705 |
| Do-It-Yourself Seraph | ULST, UST | Not yet | The whole text box of each exiled card, not only its activated abilities | #16689 |
| Domesticated Mammoth | CMB1, CMB2 | Not yet | Enters with a token attached, at the same time (its ruling) | #16663 |
| Don't Try This at Home | UNF | Impossible | Its art |  |
| Don't Worry About It | MB2 | Not yet | An Aura enchanting a card in a hand | #16673 |
| Do-Over | CMB1, CMB2 | Impossible | Restarting the turn from its beginning |  |
| Double Cross | UGL | Impossible | An effect that waits for the next game |  |
| Double Deal | UGL | Impossible | An effect that waits for the next game |  |
| Double Dip | UGL | Impossible | An effect that waits for the next game |  |
| Double Play | UGL | Impossible | An effect that waits for the next game |  |
| Double Take | UGL | Impossible | An effect that waits for the next game |  |
| Dr. Julius Jumblemorph | ULST, UST | Not yet | Augment: a card combined with a host | #16624 |
| Draw Team Lines | UNK | Impossible | Which team (Cloudspire or Speed Demons) a player was on at one 2025 event |  |
| Drawn Together | UNH | Not yet | A card's artist | #16625 |
| Drive to Work | UNK | Impossible | What a player says, does, knows or is (a story told) |  |
| Druid of the Sacred Beaker | UST | Not yet | Watermarks | #16689 |
| Duelists' Convocation International | MB2 | Not yet | A written-down number whose digits are crossed out one by one | #16673 |
| Duh | UND, UNH | Not yet | Whether a creature's own printing has reminder text | #16626 |
| Dumb Ass | UNH | Impossible | ½ power or toughness; every amount is a finite whole number |  |
| Earl of Squirrel | PUST, ULST, UST | Not yet | Squirrellink, by its ruling tokens made at the same time as the damage is dealt, so not a trigger | #16646 |
| Educated Detective | UNK | Not yet | Whether all of your commanders have been revealed, and opponents revealing theirs | #16705 |
| Eggnogger's 'Stache | HHO | Impossible | What a player says, does, knows or is |  |
| Elusen, the Giving | PH22 | Not yet | "Whenever a player donates a permanent to another player." A trigger on control given away, not taken | #16697 |
| Elvish House Party | UNH | Impossible | The players' surroundings or belongings (the hour of the day) |  |
| Emcee | UND, UNH | Impossible | What a player says, does, knows or is |  |
| Enolc, Perfect Clone | UNK | Not yet | A commander that is a copy of its partner commander, or is cast as though a copy of any of your commanders | #16714 |
| Enroll in the Coalition | CMB1, CMB2 | Not yet | A player who is a Flagbearer | #16663 |
| Enter the Eternities | YFRA | Impossible | Three pools of abilities to draft from, which no published list names |  |
| Entirely Normal Armchair | UND, UST | Impossible | A physical act or object |  |
| Erase (Not the Urza's Legacy One) | UNH | Not yet | A card's artist | #16625 |
| Ersta, Friend to All | PH21 | Impossible | One of the five cards it copies by name is Booster Tutor, which opens a booster pack |  |
| Everythingamajig | ULST, UST | Not yet | A way to tell the variants apart (a collector number, say); one variant has a player say a card's flavor text, and one reads a border | #16689 |
| Evil Presents | HHO | Not yet | A creature that attacks its own controller | #16646 |
| Evy, Fang Keeper | UNK | Impossible | What a player says, does, knows or is |  |
| Exit Through the Grift Shop | UNF | Impossible | What a player says, does, knows or is |  |
| Experiment Five | CMB1, CMB2 | Not yet | {Z}, one mana from a source that could produce two or more colors | #16663 |
| Explore the Local Scene | OUNK | Impossible | What a player says, does, knows or is |  |
| Eye to Eye | UNH | Impossible | What a player says, does, knows or is |  |
| Faerie Dragon | PAST | Impossible | Random effects no published list names |  |
| Falling Star | LEG | Not yet | A flip that can miss, and the creatures it lands on | #250 |
| Far Out | UNF | Not yet | "you may choose one or more modes" in place of the number printed | #16708 |
| Farewell to Arms | UNH | Impossible | What a player says, does, knows or is |  |
| Fascist Art Director | UNH | Not yet | A card's artist | #16625 |
| Fast // Furious (Unknown Event) | UNK | Not yet | A name another card has, which `Parun.Registry` refuses | #16663 |
| Fat Ass | UNH | Impossible | What a player says, does, knows or is |  |
| Fear of Going 0-2 Drop | UNK | Impossible | A player's record in an event |  |
| Fear of the Unknown | UNK | Not yet | A playtest card from outside the game, exiled, then castable | #16714 |
| Fear of Unsleeved Decks | UNK | Impossible | A physical act or object (whether the deck is sleeved) |  |
| Feldon's Candy Cane | HHO | Impossible | What a player says, does, knows or is |  |
| Ferris Wheel | UNF | Not yet | A creature phases out "until you roll a 3 or less while rolling to visit your Attractions", a new `MoveDuration` and `ReturnEnding` (CR 610.4) | #16708 |
| Fifth Stage of Magic Design | UNK | Impossible | People outside the game |  |
| Fioran Reformist | UNK | Not yet | A monarchy removed, so that nobody is the monarch, and a democracy in effect until it leaves, one however many Reformists there are | #16714 |
| First Come, First Served | UNH | Not yet | The lowest collector number in combat | #16682 |
| First Officer (Rank) | OUNK | Not yet | The card type Rank, which no rule defines | #16509 |
| Five Kids in a Trenchcoat | CMB1, CMB2 | Not yet | One creature that counts as five where creatures you control are counted, and as one where they are acted on | #16663 |
| Five-Finger Discount | UST | Not yet | A card in a hand that isn't its owner's | #16689 |
| Flaccify | UNH | Impossible | ½ generic mana in a cost; every amount is a finite whole number |  |
| Flavor Judge | ULST, UND | Impossible | People outside the game |  |
| Fleem-for-All | OUNK | Impossible | A token whose characteristics were never published |  |
| Fluttershy | SLD | Impossible | Its art |  |
| Focused Funambulist | UNF | Impossible | People outside the game |  |
| Form of the Approach of the Second Sun | UNF | Impossible | A physical act or object |  |
| Form of the Mulldrifter | CMB1, CMB2 | Not yet | Casting creature cards as the card Mulldrifter, evoke included | #16663 |
| Fourth Stage of Magic Design | UNK | Not yet | Any nonland card cast as another of the same mana cost, as Form of the Mulldrifter casts creatures; the name is the player's choice, never one twice | #16663 |
| Fraction Jackson | UNH | Impossible | ½ power or toughness, and a card with a ½ on it; every amount is a finite whole number |  |
| Framed! | UNH | Not yet | A card's artist | #16625 |
| Frankie Peanuts | ULST, UND, UNH | Impossible | What a player says, does, knows or is |  |
| Fraternal Exaltation | PCEL | Impossible | What a player says, does, knows or is |  |
| Frazzled Editor | UNH | Impossible | Printed lines of text |  |
| Friarball | MB2 | Not yet | Coststorm, the distinct mana values among other spells cast and lands played this turn | #16673 |
| Furnace Oriflamme | UNK | Impossible | Which team (Mirran or Phyrexian) a player was on at one 2023 event |  |
| Game Knights Live | OUNK | Impossible | What a player says, does, knows or is |  |
| Garbage Elemental | UST | Not yet | A way to tell the variants apart (a collector number, say); one variant reads printed lines of text, and one the figures in a card's art | #16689 |
| Gargantos, the Endbringer | MDC | Not yet | Its release: the set is not out yet |  |
| Garruk the Slayer | PPC1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Gather, the Townsfolk | UNK | Not yet | One slug with Gather the Townsfolk, as Clear, the Mind has with Clear the Mind | #16705 |
| Gen, Confider of Ages | UNK | Not yet | The different years your other nontoken permanents' printings were released in | #16682 |
| Geometric Weird | CMB1, CMB2 | Not yet | The most different sources the stack held at once this turn, which nothing records | #16663 |
| Get Your Head in the Game | UNF | Impossible | What a player says, does, knows or is |  |
| Ghazbán Ogress | UGL | Impossible | Games won that day |  |
| Giant Fan | UGL | Not yet | A moved counter becomes a kind "the second permanent refers to" | #16669 |
| Gift Shop | UNF | Not yet | A pink token | #16628 |
| Gigi Wellplayed | UNK | Not yet | Experiment Five's {Z} | #16663 |
| Gimme Five | UST | Impossible | What a player says, does, knows or is |  |
| Glade of the Pump Spells | MB2 | Not yet | A land whose mana cost is paid to play it | #16673 |
| Gleemox | PRM | Not yet | "This card is banned", which card data has no way to say |  |
| Glimpse, the Unthinkable | MB2 | Not yet | A permanent, and a card name, that can't be chosen; and one slug with Glimpse the Unthinkable | #16673 |
| Gluetius Maximus | UNH | Impossible | What a player says, does, knows or is |  |
| Goblin Blastronauts | UNF | Not yet | "copy the spell, ability, or Attraction visit that caused you to roll that die" | #16718 |
| Goblin Bowling Team | UGL | Not yet | Damage "plus the result of a six-sided die roll" instead | #16669 |
| Goblin Cruciverbalist | UNF | Impossible | Whether letters spell a word, which the players settle |  |
| Goblin Girder Gang | UNF | Impossible | Its art |  |
| Goblin Haberdasher | UND, UST | Impossible | Its art |  |
| Goblin Mime | PAL04, UNH | Impossible | What a player says, does, knows or is |  |
| Goblin Sleigh Ride | HHO | Impossible | A physical act or object |  |
| Goblin S.W.A.T. Team | UND, UNH | Impossible | What a player says, does, knows or is |  |
| Gobsmacked | UNF | Impossible | People outside the game |  |
| Gold Mine | CMB1, CMB2 | Impossible | Marks kept on the card from game to game |  |
| Good Knight | UNK | Impossible | Which team (Mirran or Phyrexian) a player was on at one 2023 event, and a point scored for it |  |
| Goramou the Coral-Taken | NAU | Not yet | Its release: the set is not out yet |  |
| Grand Marshal Macie | UNF | Not yet | A chosen "until end of turn" or "this turn" effect that doesn't end while Macie stays tapped | #16718 |
| Granny's Payback | PAL04, UNH | Impossible | What a player says, does, knows or is |  |
| Graphic Violence | UNH | Not yet | A card's artist | #16625 |
| Graveyard Busybody | ULST, UST | Not yet | Flavor text, and every graveyard being also yours | #16689 |
| Greater Morphling | UNH | Not yet | A card's artist and expansion symbol, and changing both | #16625 |
| Greatest Show in the Multiverse | UNF | Not yet | A card's artist | #16625 |
| Grimlock, Dinobot Leader // Grimlock, Ferocious King | H17 | Impossible | A physical act or object (a toy) |  |
| Growing Detective | UNK | Not yet | Whether all of your commanders have been revealed, and opponents revealing theirs | #16705 |
| Grown from the Stump | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Grusilda, Monster Masher | ULST, UST | Not yet | Two creature cards combined into one creature | #16624 |
| Guess Who it Is! | UNK | Impossible | What a player says, does, knows or is |  |
| Guess Your Fate | UNF | Impossible | People outside the game |  |
| Guilded Lotus | UNK | Not yet | Pledge, a two-colored guild joined for the rest of the game, and mana of its colors | #16714 |
| Guildmark | UNK | Not yet | Pledge, a two-colored guild joined for the rest of the game, and mana of its colors | #16714 |
| Gunk Slug | CMB1, CMB2 | Impossible | Token cards, both token and card, shuffled into a library |  |
| Gus | UGL | Impossible | Games lost to an opponent before this one |  |
| Haberthrasher | UNF | Impossible | Its art |  |
| Half-Kitten, Half- | UST | Not yet | Augment: a card combined with a host | #16624 |
| Half-Orc, Half- | UST | Not yet | Augment: a card combined with a host | #16624 |
| Half-Shark, Half- | UST | Not yet | Augment: a card combined with a host | #16624 |
| Half-Squirrel, Half- | UND, UST | Not yet | Augment: a card combined with a host | #16624 |
| Ham Sandwich | UNK | Not yet | Whenever \*you\* untap another permanent, by an effect or a cost | #16714 |
| Hammerfest Boomtacular | UST | Not yet | Watermarks | #16689 |
| Handcuffs | UGL | Impossible | What a player says, does, knows or is |  |
| Handy Dandy Clone Machine | ULST, UST | Impossible | A physical act or object |  |
| Hangman | UST | Impossible | Whether letters spell a word, which the players settle |  |
| Hardy of Myra's Marvels | UNF | Impossible | Printed lines of text |  |
| Hat Trick | UNF | Impossible | Its art |  |
| Hazmat Suit (Used) | UST | Impossible | What a player says, does, knows or is |  |
| Head of Security (Rank) | OUNK | Not yet | The card type Rank, which no rule defines | #16509 |
| Head to Head | UNH | Impossible | What a player says, does, knows or is |  |
| Heart of a Duelist | MB2 | Not yet | Drawing from any place in your library | #16673 |
| Hela, Mistress of Darkness // Dark Tutor | MDD | Not yet | Its release: the set is not out yet |  |
| Hela's Arcanum | MDD | Not yet | Its release: the set is not out yet |  |
| Heroes of Bloomburrow | HHO | Not yet | A keyword chosen from those an animal creature on the battlefield has, then granted by a static ability | #16646 |
| Heroes of Kamigawa | PH22 | Impossible | Opens a Kamigawa booster pack into a booster pile |  |
| Hero's Uncle | UNK | Impossible | Whether a card shows two characters teamed up |  |
| High Noon At Thunder Junction | OUNK | Impossible | What a player says, does, knows or is |  |
| High Troller | CMB1, CMB2 | Not yet | Every targeted spell and ability has its targets chosen randomly | #16663 |
| Higher Level Zone Monster | UNK | Not yet | Entering as a copy with colors of your choice | #16714 |
| Hoisted Hireling | UND, UST | Impossible | A physical act or object |  |
| Hot Fix | ULST, UST | Impossible | What a player says, does, knows or is |  |
| Huge Truck | UNK | Not yet | A trigger on a backup ability's target, and that backup's abilities gained for good | #16714 |
| Humming- | UND, UST | Not yet | Augment: a card combined with a host | #16624 |
| Hurloon Wrangler | UGL | Impossible | What a player says, does, knows or is |  |
| Hydra's Impenetrable Hide | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Icing Manipulator | UNF | Not yet | Each +1/+1 counter on a creature you control "is also a Food token" | #16718 |
| Ignacio of Myra's Marvels | UNF | Impossible | Its art |  |
| Illuminating Detective | UNK | Not yet | Whether all of your commanders have been revealed, and opponents revealing theirs | #16705 |
| I'm Rubber, You're Glue | UGL | Impossible | What a player says, does, knows or is |  |
| Imaginary Friends (Plane) | PSSC | Not yet | A spell cast as another card legal in the format | #16507 |
| Immersturm Battlefield | MB2 | Not yet | Hosting, an attachment the other way round, any number of creatures on one Realm | #16673 |
| Impatient Iguana | CMB1, CMB2 | Not yet | Revealed from an opening hand to become the starting player, and what follows when several are | #16663 |
| Impounding Lot-Bot | UNF | Impossible | What a player says, does, knows or is |  |
| Impulsive Charge | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Impulsive Destruction | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Impulsive Return | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| In Residence | PF26 | Impossible | What a player says, does, knows or is |  |
| Incubation Triformer | UNK | Not yet | A third side for a transformed token | #16714 |
| Ineffable Blessing | ULST, UST | Not yet | A way to tell the variants apart (a collector number, say); variants read a border, flavor text, an artist, rarity, collector numbers and the words of a name | #16689 |
| Infernal Spawn of Evil | OLEP, UGL, UND | Impossible | What a player says, does, knows or is |  |
| Infernal Spawn of Infernal Spawn of Evil | ULST, UND, UNH | Impossible | What a player says, does, knows or is |  |
| Infernius Spawnington III, Esq. | ULST, UND | Impossible | What a player says, does, knows or is |  |
| Infinity Elemental | ULST, UND, UST | Impossible | Infinite power; every amount is a finite whole number |  |
| Inspirational Antelope | CMB1, CMB2 | Not yet | Legacy, a keyword or ability word chosen before the game and written on the card | #16663 |
| Intangible Vibes | MB2 | Impossible | Nontoken creatures that are tokens, and cease to exist as one does |  |
| Interplanar Brushwagg | CMB1, CMB2 | Impossible | A permanent nobody controls |  |
| Interrogation Robot | UNK | Not yet | A name chosen on resolution among Who, What, When, Where and Why, none twice, and a copy of the card with it | #16714 |
| Intervention of Keranos | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Investi-Gate | UNK | Not yet | Two of ten guilds named on resolution, and one creation of both Guildgates' copies | #16714 |
| Irrefutable Evidence | UNK | Not yet | A mana value of 10 in a graveyard, which no `Modification` sets, and a trigger on the card itself being exiled to collect evidence | #16714 |
| It Came from Planet Glurg | UNF | Not yet | A copy of several creatures at once, their sizes and text summed | #8550 |
| It That Gets Left Hanging | UST | Impossible | People outside the game |  |
| Item Crate | UNK | Not yet | Tokens with no card type | #16714 |
| Jermane, Pride of the Circus | UNF | Impossible | Its art |  |
| Jester's Sombrero | UGL | Not yet | Sideboard cards removed for the whole match | #16630 |
| Jiffy, Vehicle Repairer | UNK | Not yet | Spells cast with jump-start that aren't exiled | #16714 |
| Joven and Chandler (Unknown Event) | UNK | Not yet | A name another card has, which `Parun.Registry` refuses | #16663 |
| Juggletron | UNF | Impossible | Its art |  |
| Just Desserts | UST | Impossible | π damage; every amount is a finite whole number |  |
| Kallist Rhoka | UNK | Not yet | A spell and a permanent that become copies of each other at once | #16714 |
| Kaya, Ghost Haunter | CMB1, CMB2 | Not yet | Exiled haunting a creature until it leaves, and a filter for a haunted creature | #16663 |
| Keeper of the Crown // Coronation of the Wilds | MB2 | Not yet | {L}, one mana from a legendary source | #16673 |
| Keeper of the Sacred Word | UNH | Impossible | What a player says, does, knows or is |  |
| Keeper of the Secret Lair | PH19 | Not yet | Secret Lair spells | #16682 |
| Kharis & the Beholder | PH18 | Not yet | One d20 read both with its modifiers and as a natural 20 | #16697 |
| Kill! Destroy! | UNH | Impossible | What a player says, does, knows or is |  |
| Kindly Cognician | UST | Not yet | Whether a spell's rules text has a word | #16689 |
| Kindslaver | ULST, UST | Impossible | People outside the game |  |
| Knife and Death | UNF | Impossible | A physical act or object |  |
| Knight of Lost Causes | MB2 | Not yet | Whether an opponent was ahead at any point this turn, which nothing records | #16673 |
| Knight of the Hokey Pokey | UGL, UND | Impossible | What a player says, does, knows or is |  |
| Knight of the Kitchen Sink | UST | Not yet | A way to tell the variants apart (a collector number, say); variants read borders, collector numbers and watermarks, and one an open mouth in a card's art | #16689 |
| Knight of the Widget | UST | Not yet | Watermarks | #16689 |
| Kozilek, Compleated | MB2 | Not yet | {C/P}. `ManaSymbol.Phyrexian` takes a `Color` | #16673 |
| Labro Bot | UST | Not yet | Whether a card has augment | #16624 |
| Ladies' Knight | UNH | Impossible | What a player says, does, knows or is |  |
| Land Aid '04 | UNH | Impossible | What a player says, does, knows or is |  |
| Landfill | UGL | Impossible | A physical act or object |  |
| Largepox | CMB1, CMB2 | Not yet | Each player removes a counter from a permanent they control | #16663 |
| Lash of the Tyrant | THP3 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Last-Minute Chopping | HHO | Impossible | What a player says, does, knows or is |  |
| Laughing Hyena | UNH | Impossible | What a player says, does, knows or is |  |
| Lava, Axe | UNK | Not yet | One slug with Lava Axe, Rampant Growth and Ransack the Lab | #16705 |
| Lazier Goblin | CMB1, CMB2 | Not yet | Motivate, a special action paid once for each controller before the creature can attack or block | #16663 |
| Learned Learner | CMB1, CMB2 | Not yet | Whether your maximum hand size is other than seven, asked as a static ability's condition | #16663 |
| Leech Medic | UNK | Impossible | A token card put into a hand, as Bone Rattler and Gunk Slug want |  |
| Letter Bomb | UNH | Impossible | A physical act or object (a signature on the card) |  |
| Lexivore | UGL | Impossible | Printed lines of text |  |
| Lich's Duel Mastery | MB2 | Not yet | Effects run in place of a life loss | #16673 |
| Lifening Elemental | MB2 | Not yet | Splice from a creature card, adding its keyword to the spell | #16673 |
| Lila, Hospitality Hostess | UNF | Not yet | Rarity | #16682 |
| Little Girl | UNH | Impossible | ½ power or toughness; every amount is a finite whole number |  |
| LobbyCon | OUNK | Impossible | What a player says, does, knows or is |  |
| Log Flume | UNF | Not yet | Creatures "in a log" until end of turn | #16718 |
| Lona, Tracker of the Known | UNK | Not yet | How many different English-language releases a card was printed in | #16727 |
| Look at Me, I'm R&D | UND, UNH | Not yet | A number changed everywhere in the text of every card | #16631 |
| Look at Me, I'm the DCI | UGL, UND | Not yet | A card banned for the rest of the match | #16630 |
| Loopy Lobster | CMB1, CMB2 | Not yet | Four-faced, stages with their own size and abilities that advance as it becomes tapped | #16663 |
| Loose Lips | UNH | Impossible | What a player says, does, knows or is |  |
| Lord of Atlanta | UNK | Not yet | Whether a card is a playtest card, which neither card data nor a filter records (Fear of the Unknown on #16714 wants the same) | #16727 |
| Lutri, Pauper Otter | MB2 | Impossible | The colors of expansion symbols, which its ruling tells apart from rarity |  |
| Magic Designer | UNK | Not yet | Whether a card is a playtest card, which neither card data nor a filter records (Fear of the Unknown on #16714 wants the same) | #16727 |
| Magic Word | UND, UST | Impossible | What a player says, does, knows or is |  |
| Magical Hacker | UNH | Not yet | A text change of + to -, in abilities, loyalty costs and counters | #16682 |
| Magik, Illyana Rasputin // Darkchild, Demon Uncaged | MDD | Not yet | Its release: the set is not out yet |  |
| Man of Measure | UNH | Impossible | What a player says, does, knows or is |  |
| Mana Abundance | CMB1, CMB2 | Not yet | Mana a player would add goes to every player instead, restrictions and riders with it | #16678 |
| Mana Flair | UNH | Not yet | A card's artist | #16625 |
| Map to Lorthos's Temple | MB2 | Not yet | Three objectives checked off on the card itself, and what happens once all are | #16691 |
| Marchesa's Surprise Party | MB2 | Not yet | A secret mission, chosen before the game, revealed as its condition is met, the card then turned face down | #16691 |
| Margle, Cousin of Yargle | UNK | Not yet | Creatures that lose all abilities and can't gain any | #16691 |
| Mark Ritual | UNK | Impossible | A physical act or object (a signature on the card) |  |
| Maro's Gone Nuts | CMB1, CMB2 | Not yet | Every effect that doubles quadruples | #16678 |
| Mary O'Kill | ULST, UST | Not yet | A permanent and a card in hand switched in place, status, counters and attachments kept | #16689 |
| Massacre Totem | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Masterful Ninja | ULST, UST | Impossible | One card in two zones |  |
| May of the Machine | UNK | Impossible | The players' surroundings or belongings (today's date) |  |
| Meddling Kids | UNH | Impossible | Whether letters spell a word, which the players settle |  |
| Meet and Greet "Sisay" | UNF | Impossible | Printed lines of text |  |
| Memnarchitect | UNK | Not yet | Affinity for artifact creatures that weren't originally artifact creatures | #16727 |
| Memory Bank | CMB1, CMB2 | Not yet | Bank, a card exiled until the match ends and cast in a later game | #16678 |
| Memory Test | UNF | Not yet | Naming five face-down exiled cards from memory, a card exiled twice named twice, then "if you named them correctly" | #16718 |
| Mesa Chicken | UGL | Impossible | What a player says, does, knows or is |  |
| Metagamer | CMB1, CMB2 | Impossible | The deck that won the latest major tournament |  |
| Minnea, Planar Tourist | UNK | Impossible | Its art (a card's plane) |  |
| Mirror Mirror | OLEP, UGL | Not yet | Two players exchange hands, libraries and graveyards | #16669 |
| Mirrored Lotus | CMB1, CMB2 | Not yet | Reflect, a payment offered to each opponent as the permanent enters, each payment creating a token copy that lacks reflect | #16678 |
| Mishra's Toy Workshop | HHO | Not yet | Mana spendable only on spells and abilities that put tokens onto the battlefield | #16646 |
| Miss Demeanor | UGL | Impossible | What a player says, does, knows or is |  |
| Mistakes Were Made | UNF | Impossible | The players' surroundings or belongings |  |
| Mobile Clone | UNF | Impossible | A physical act or object |  |
| Modular Monstrosity | ULST, UST | Impossible | What a player says, does, knows or is |  |
| Moniker Mage | UNH | Impossible | What a player says, does, knows or is |  |
| Monkey- | UST | Not yet | Augment: a card combined with a host | #16624 |
| Mons's Goblin Waiters | UNH | Impossible | Half a red mana; every amount is a finite whole number |  |
| Monster Mash-Up | UNK | Not yet | Two creature cards put onto the battlefield combined into one creature, with the text, types and summed size of both | #8550 |
| More or Less | UST | Not yet | A number changed in a text | #16631 |
| Mother of Goons | UNH | Impossible | What a player says, does, knows or is |  |
| Mouth to Mouth | UNH | Impossible | What a player says, does, knows or is |  |
| Mox Lotus | UNH | Impossible | Infinite mana; every amount is a finite whole number |  |
| Multi-Headed | UST | Not yet | Augment: a card combined with a host | #16624 |
| Multiversal Field Trip | OUNK | Impossible | What a player says, does, knows or is |  |
| Multiversal High Council | OUNK | Impossible | Which universe a card is from |  |
| Muraganda Eldrazi | MB2 | Not yet | Deworded, a card with abilities that counts as having none, everywhere; and a counter whose creature loses all abilities and can't gain any | #16691 |
| Must Be Knights | UNK | Not yet | Whether a permanent is an Enchanting Tale (WOT), the set the card was printed in, as Across the Multiverse | #16705 |
| My First Tome | UNH | Impossible | What a player says, does, knows or is |  |
| Myntasha, Honored One | PH19 | Impossible | Opens a sealed pack as an additional cost, onto a booster pile, a deck that is no player's library, which booster cascade exiles from |  |
| Mysterious Hero | UNK | Impossible | A physical act or object (another card hidden in its sleeve) |  |
| Name Dropping | UNH | Impossible | What a player says, does, knows or is |  |
| Naming Screen | UNK | Not yet | A token its creator names, in up to four letters | #16673 |
| National Museum | OUNK | Impossible | What a player says, does, knows or is (their favorite art, and a curator's voice) |  |
| Naturalize 2 | MB2 | Not yet | Destroying an emblem, a dungeon, the monarchy, the city's blessing, day and night, or the initiative | #16691 |
| Navigator (Rank) | OUNK | Not yet | The card type Rank, which no rule defines | #16509 |
| Neck Tangle | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Necro-Impotence | UNH | Impossible | ½ damage or life; every amount is a finite whole number |  |
| Need for Speed (Not the Odyssey One) | UNK | Not yet | Super haste, a creature put onto the battlefield attacking whose mana cost is owed by the end of your next turn | #16727 |
| Nerf War | H17 | Impossible | A physical act or object |  |
| Neural Network | UST | Not yet | A target's power compared with its own controller's graveyard; an `Operand` reads only "yours" (`Operand.Yours`) | #16689 |
| New Magic Game Plus | UNK | Not yet | Lands and Equipment left on the battlefield as the game restarts | #16727 |
| New Player's Journey | OUNK | Impossible | What a player says, does, knows or is |  |
| Nightmare Moon // Princess Luna | PTG | Impossible | Its art |  |
| Ninja | UST | Not yet | Augment: a card combined with a host | #16624 |
| Niv-Mizzet's Diary | UNK | Not yet | A copy whose effects can't cause you to take extra turns | #16727 |
| No Way Out (Plane) | OUNK | Not yet | A name another card has, which `Parun.Registry` refuses |  |
| Nocturno of Myra's Marvels | UNF | Impossible | Whether letters spell a word, which the players settle |  |
| Now THIS Is Aether Racing | UNK | Impossible | Which team (Cloudspire or Speed Demons) a player was on at one 2025 event |  |
| Now You See Me . . . | UNF | Impossible | The players' surroundings or belongings |  |
| Noxious Hydra Breath | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Noyd, Keeper of the Void | UNK | Impossible | The players' surroundings or belongings (a 30-minute timer) |  |
| Number Crunch | UNH | Impossible | What a player says, does, knows or is |  |
| Occupation of Kulrath | UNK | Not yet | The battle type Control Point, a battle its controller protects, which returns under the control of the opponent who defeats it | #16727 |
| Occupation of Llanowar | UNK | Not yet | The battle type Control Point, a battle its controller protects, which returns under the control of the opponent who defeats it | #16727 |
| Octo Opus | UNF | Impossible | A physical act or object (a token folded in half) |  |
| Oddric, Lunar Marquis | MB2 | Not yet | Creatures gain the activated ability "Sacrifice this creature: Add {C}" if one of yours has it | #16691 |
| Ol' Buzzbark | ULST, UST | Impossible | A physical act or object |  |
| Old Guard | UND, UST | Not yet | Whether a creature's own printing has reminder text | #16626 |
| Old-Fashioned Vampire | UST | Impossible | The players' surroundings or belongings (whether it is dark outdoors) |  |
| Omega-Level Threat | OUNK | Impossible | What a player says, does, knows or is |  |
| Omniclown Colossus // Pie-roclasm | UNF | Impossible | π damage; every amount is a finite whole number |  |
| Omnipresent Impostor | MB2 | Not yet | Found in place of any card a search looks for | #16691 |
| Oozeavite | UNK | Not yet | Keyword counters that are also +1/+1 counters | #16727 |
| Opening Ceremony | UNF | Impossible | Opening a booster pack |  |
| Orb of Origin | MB2 | Not yet | The mono, poly and continuous supertypes | #16691 |
| Orcish Catapult | PAST | Not yet | "Randomly distribute X -0/-1 counters among a random number of random target creatures." It needs the count (one through the lesser of X and the creatures, CR 601.2d) and the division drawn too | #16619 |
| Orcish Paratroopers | UNH | Impossible | A physical act or object |  |
| Ormacar, Relic Wraith | PH23 | Not yet | Precious: a second commander that is a legendary noncreature artifact, "your Precious", whose mana value sizes Ormacar | #16697 |
| Our Market Research Shows That Players Like Really Long Card Names So We Made this Card to Have the Absolute Longest Card Name Ever Elemental | UNH | Impossible | Its art |  |
| Over My Dead Bodies | ULST, UST | Impossible | Cards in graveyards attacking and blocking |  |
| Ow | UGL | Impossible | What a player says, does, knows or is |  |
| Panglacial Shinobi | MB2 | Not yet | Library ninjutsu, an activated ability used in the middle of a search | #16691 |
| Park Map | UNF | Not yet | Whether two cards have the same art, a fact of the printing as the artist is | #16625 |
| Park Re-Entry | UNF | Impossible | Its art |  |
| Party Crasher | UST | Not yet | An attack in an opponent's combat | #16689 |
| Penance Stare | MDD | Not yet | Its release: the set is not out yet |  |
| Persecute Artist | UNH | Not yet | A card's artist | #16625 |
| Phila, Unsealed | UNK | Impossible | Which team won one 2023 event |  |
| Phoebe, Head of S.N.E.A.K. | ULST, UST | Not yet | Flavor text, and a text box moved for good from one creature to another | #16689 |
| Phoenix Heart | PCEL | Impossible | What a player says, does, knows or is |  |
| Phone a Friend | UNF | Impossible | People outside the game |  |
| Photo Op | UNF | Impossible | People outside the game |  |
| Phyrexian Incubator | UNK | Not yet | A search for cards by their back faces | #16727 |
| Phyrexian Librarian | UNH | Impossible | A physical act or object |  |
| Phyrexian Seedling | MB2 | Not yet | Proliferatelink, a proliferation as part of the damage's results, its choices made before lethal damage is checked | #16691 |
| Pick Your Poison (playtest) | CMB1, CMB2 | Not yet | A name another card has, which `Parun.Registry` refuses |  |
| Pie-Eating Contest | UNF | Impossible | What a player says, does, knows or is |  |
| Pietra, Crafter of Clowns | UNF | Impossible | People outside the game |  |
| Pin Collector's Booth | OUNK | Impossible | What a player says, does, knows or is |  |
| Pin Trading | OUNK | Impossible | What a player says, does, knows or is |  |
| Pinkie Pie | SLD | Impossible | Its art |  |
| Pirk, Heroic Captain | UNK | Not yet | A token its creator names (A Girl and Her Dogs on #16673), and a trigger on a Spacecraft reaching its highest station number | #16727 |
| Pithing Spyglass | CMB1, CMB2 | Not yet | Naming a keyword or an ability word, and removing its abilities from every card in every zone | #16678 |
| Plant a Sapling // Fully-Grown Treefolk | MB2 | Impossible | A physical act or object (a card turned over in its sleeve) |  |
| Plate Spinning | UNF | Impossible | A physical act or object |  |
| Playtest Wish | UNK | Not yet | Whether a card is a playtest card, which neither card data nor a filter records (Fear of the Unknown on #16714 wants the same) | #16727 |
| Plot Armor | UNF | Not yet | Flavor text | #16689 |
| Plundered Statue | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Pointy Finger of Doom | UND, UNH | Impossible | A physical act or object |  |
| Polis the Planeshifter | UNK | Not yet | A random plane of the reference, whose abilities a permanent has, and its chaos ability run by an effect | #16727 |
| Power Struggle | PAST | Not yet | A random target whose type depends on another random target | #16619 |
| Prismatic Wardrobe | UGL | Impossible | What a player says, does, knows or is |  |
| Problematic Volcano | CMB1, CMB2 | Not yet | Each creature on the left or right of one permanent, chosen by its controller, creatures entering later included, and a block restriction reading it | #16678 |
| Proper Laboratory Attire | UST | Not yet | Protection from what lets a player roll a die, a classification of abilities | #16689 |
| Proposal | PCEL | Impossible | What a player says, does, knows or is |  |
| Punctuate | UNH | Not yet | The punctuation marks in a text box | #16682 |
| Puresteel Angel | CMB1, CMB2 | Not yet | An emblem that its own replacement effect takes away | #16678 |
| Push Your Luck | UNF | Not yet | A pink token | #16628 |
| Pygmy Giant | UNH | Not yet | A number in a text box | #16682 |
| Question Elemental? | UNH | Impossible | What a player says, does, knows or is |  |
| Questionable Cuisine | UNF | Impossible | The players' surroundings or belongings |  |
| Rafi, Retro Racer | UNK | Impossible | Combat damage that uses the stack, as Stack of Paperwork |  |
| Rainbow Dash | SLD | Not yet | A percentage of coolness each player has from 0%, raised 20 at a time, tested at 100% and reset | #16646 |
| Ral's Vanguard | CMB1, CMB2 | Not yet | A requirement on the starting deck, and one more card or damage where a spell would draw or deal any | #16678 |
| Rampant, Growth | UNK | Not yet | One slug with Lava Axe, Rampant Growth and Ransack the Lab | #16705 |
| Ransack, the Lab | UNK | Not yet | One slug with Lava Axe, Rampant Growth and Ransack the Lab | #16705 |
| Rare-B-Gone | UNH | Not yet | Rarity, which `Parun.Registry` knows and `Printing` doesn't carry | #16682 |
| Rarity | PTG | Impossible | What a player says, does, knows or is |  |
| Rat in the Hat | UNF | Impossible | Its art |  |
| R&D's Secret Lair | UNH | Impossible | Every permanent as its own printing words it |  |
| Really Epic Punch | UST | Not yet | Whether a creature is a host or has augment | #16624 |
| Red Herring (playtest) | CMB1, CMB2 | Not yet | A name another card has, which `Parun.Registry` refuses |  |
| Red-Hot Hottie | UNH | Impossible | What a player says, does, knows or is |  |
| Refreshing Elixir | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Remodel | UNH | Not yet | A card's artist | #16625 |
| Retto, Family Racer | UNK | Impossible | What a player says, does, knows or is (a phrase said aloud) |  |
| Reverse Ninja | UNK | Not yet | Ustujnin, entering the battlefield blocking the creature that the returned blocker was blocking | #16727 |
| Rhino- | UST | Not yet | Augment: a card combined with a host | #16624 |
| Richard Garfield, Ph.D. | P30M, ULST, UND, UNH | Not yet | A spell cast as another card of the same mana cost | #16507 |
| Rift | CMB1, CMB2 | Not yet | A card put into the opening hand before the draw, for one fewer card | #16678 |
| Ring of Unity | NAU | Not yet | Its release: the set is not out yet |  |
| Ring Out | UNK | Not yet | A cast from a search of the library whose target is fixed | #16727 |
| Rings a Bell | UND | Impossible | What a player says, does, knows or is |  |
| Rinta, Cousin of Sitka | UNK | Not yet | Whether a card is a playtest card, which neither card data nor a filter records (Fear of the Unknown on #16714 wants the same) | #16727 |
| Rip to Pieces | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Rise from the Nether | MDD | Not yet | Its release: the set is not out yet |  |
| Robo- | UST | Not yet | Augment: a card combined with a host | #16624 |
| Rock Star | UNF | Impossible | People outside the game |  |
| Rocket-Powered Turbo Slug | UNH | Not yet | Put onto the battlefield attacking, from the hand, in the declare attackers step, as no ability; then its mana cost owed by the end of the next turn | #16682 |
| Rod of Spanking | UNH | Impossible | What a player says, does, knows or is |  |
| Royal Booster | OUNK | Impossible | A booster pack opened as a deck the monarch draws from |  |
| Ruff, Underdog Champ | CMB1, CMB2 | Not yet | Whether you have lost a game this match, and errata making Hound mean Dog once it is revealed | #16678 |
| Rule with an Even Hand | MB2 | Not yet | No attack with an odd number of creatures | #16691 |
| "Rumors of My Death . . ." | UST | Not yet | Watermarks | #16689 |
| Runed Terror | MB2 | Impossible | Players take their phases in turn, so several turns are under way at once |  |
| Sacrifice Play | UST | Impossible | People outside the game |  |
| Saga of Krark Losing His Thumb | UNK | Not yet | Flip ahead, a coin flipped in place of a lore counter, the chapter repeated on a loss | #16731 |
| Salinae, the Ocean Mother | NAU | Not yet | Its release: the set is not out yet |  |
| Sauté | UNH | Impossible | ½ damage or life; every amount is a finite whole number |  |
| Save Life | UNH | Impossible | What a player says, does, knows or is |  |
| Scavenger Hunt | UNF | Impossible | Its art |  |
| Scooch | UNF | Not yet | A spell cast in the middle of a die roll, targeting its result, by its ruling with priority inside whatever is resolving | #16726 |
| Seasonal Sequels | HHO | Impossible | What a player says, does, knows or is |  |
| Seasoned Weaponsmith | CMB1, CMB2 | Impossible | Tasty, a creature that can be attacked, with damage dealt both ways |  |
| Second Stage of Magic Design | UNK | Not yet | Whether two objects share a keyword or an ability word | #16731 |
| Secret Base | UST | Not yet | Watermarks | #16689 |
| Secret Lair | OUNK | Impossible | Foils |  |
| Seek Bolas's Counsel | CMB1, CMB2 | Not yet | Planeswalking to a named plane outside a Planechase game, and an emblem that lets nonland cards be cast from the sideboard | #16678 |
| Selfie Preservation | UST | Impossible | Its art |  |
| Serpentine | ULST, UST | Not yet | Augment: a card combined with a host | #16624 |
| Seventh Stage of Magic Design | UNK | Impossible | Every spell, activated ability and triggered ability of yours doubled as a static rule, mana abilities included |  |
| Sex Appeal | UGL | Impossible | What a player says, does, knows or is |  |
| Shadowmoor Draw Spell | UNK | Not yet | Untap convoke, tapped creatures untapped to pay | #16731 |
| Sharp Eraser | UNK | Impossible | A card's text with words erased by its player, so long as it still makes sense |  |
| Shellephant | UST | Impossible | An ability working in every zone that sets power and toughness there for good, and "and/or" creature types |  |
| Shen, Wish Granter | UNK | Impossible | Seven token cards shuffled into a library, as Bone Rattler and Gunk Slug want, once a game for each player |  |
| Sheoldred's Terror | UNK | Not yet | The names first printed in the seven Argentum expansions, as Crux of Mirrodin wants | #16705 |
| Shimmering Citadel | NAU | Not yet | Its release: the set is not out yet |  |
| Shoe Tree | UNH | Not yet | Shoe counters; the shoes on them never matter |  |
| Shrinking Plane | OUNK | Impossible | A physical act or object |  |
| Side Quest | UST | Impossible | People outside the game |  |
| Side to Side | UNH | Impossible | What a player says, does, knows or is |  |
| Simic, Value Engine | UNK | Not yet | The lands an opponent had enter in their last turn | #16731 |
| Sixth Stage of Magic Design | UNK | Impossible | The colors of expansion symbols, as Lutri, Pauper Otter |  |
| Skull Saucer | UND, UST | Impossible | What a player says, does, knows or is |  |
| Skyshroud Ambush | J21 | Not yet | Whether a creature won a fight | #16616 |
| Slaying Mantis | UND, UST | Impossible | A physical act or object |  |
| Slobad, Actually Just Fine | UNK | Not yet | A creature sacrificed where an artifact is asked for, and the reverse | #16731 |
| Sly Spy | UST | Not yet | A way to tell the variants apart (a collector number, say); two variants read which way a creature faces in its art, and one takes a player's finger out of the game | #16689 |
| Smart Ass | UNH | Impossible | ½ power or toughness; every amount is a finite whole number |  |
| Smelt // Herd // Saw | CMB1, CMB2 | Not yet | A name another card has, which `Parun.Registry` refuses |  |
| Snap Judgment | MB2 | Not yet | The winner of the game wins the match | #16691 |
| Snapsail Rider | UNK | Impossible | A match's tournament points |  |
| S.N.E.A.K. Dispatcher | UST | Not yet | Watermarks | #16689 |
| S.N.O.T. | UNH | Not yet | A creature entering merged with another by its own words | #16682 |
| Socketed Sprocketer | UST | Not yet | A stored result used for another roll; `RollDie.store` stores them and only a count or reroll reads them | #16689 |
| Sol, Advocate Eternal | PH18 | Not yet | Legendary partner, beside any creature, which becomes legendary; "attack or block with both Sol and its partner" | #16697 |
| Solaflora, Intergalactic Icon | UNF | Impossible | Auras, Equipment, counters and stickers on it affect other creatures as though they were on them, with nothing in fact attached to or on those (its rulings) |  |
| Sole Performer | UNF | Not yet | {T} as something a player has and spends for a {T} cost in place of tapping, though not under CR 302.6 and only for the symbol (its rulings) | #16726 |
| Some Disassembly Required | HHO | Impossible | The players' surroundings or belongings (whether it is December) |  |
| Sorin's Remastered Manor | OUNK | Impossible | Which creatures could be a horror movie monster |  |
| Sorry | UGL | Impossible | What a player says, does, knows or is |  |
| Sort of \_\_\_\_\_ and \_\_\_\_\_ | UNK | Not yet | Halves of two Swords' triggers, taken at random | #16731 |
| Soul Drainer | UNK | Not yet | Commander damage taken back | #16731 |
| Soulmates | CMB1, CMB2 | Not yet | Enchant two creatures | #16678 |
| Southport Keep | PH23 | Not yet | A mana ability choosing a hybrid symbol "on a permanent" and adding one mana of each of its colors | #16697 |
| Souvenir T-Shirt | UNF | Impossible | What a player says, does, knows or is |  |
| Spare Changeling | UNK | Not yet | A trigger on paying an additional cost | #16731 |
| Spatula of the Ages | UGL | Not yet | Whether a card is silver-bordered or acorn | #16636 |
| Spear of the General | THP3 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Spell Counter | UNH | Impossible | What a player says, does, knows or is |  |
| Spelling Bee | UNF | Impossible | What a player says, does, knows or is |  |
| Spellmorph Raise Dead | CMB1, CMB2 | Not yet | An instant face down on the battlefield as a 2/2, cast from there for its spellmorph cost | #16678 |
| Spice Rack | UNK | Not yet | A limit on the commanders in a command zone | #16731 |
| Spike, Tournament Grinder | ULST, UST | Not yet | Whether a card was ever banned or restricted in a Constructed format | #16689 |
| Spirit of the Season | UND | Impossible | The players' surroundings or belongings (the season) |  |
| Splendid Genesis | PCEL | Impossible | People outside the game |  |
| Split into Three Parts | UNK | Not yet | Token copies made in exile, suspended | #16731 |
| Split Screen | ULST, UST | Impossible | Four libraries |  |
| Spuzzem Strategist | MB2 | Not yet | An ability saying only what the rules already do, its ruling says, but for a game with R&D's Secret Lair | #16691 |
| Spy Eye | UST | Not yet | A card in a hand that isn't its owner's | #16689 |
| Squidnapper | CMB1, CMB2 | Not yet | Control until the source leaves or that player pays a ransom, an ability the source can lose | #16678 |
| Squirrel Dealer | UST | Impossible | People outside the game |  |
| Squirrel Farm | OLEP, UGL, UND | Not yet | A card's artist, guessed | #16625 |
| Squirrel Stack | UNF | Impossible | A physical act or object |  |
| Stack of Paperwork | CMB1, CMB2 | Impossible | Combat damage as an object on the stack that no player controls |  |
| Stamp of Approval | UST | Not yet | Watermarks | #16689 |
| Standard Procedure | UNF | Not yet | A card that becomes another card legal in Standard | #16507 |
| Standing Army | UNH | Impossible | What a player says, does, knows or is |  |
| Start // Fire | CMB1, CMB2 | Not yet | Two names other cards have (Start // Finish, Fire // Ice), which `Parun.Registry` refuses |  |
| Starting Town NPC | MB2 | Not yet | Creature cards in a hand given an Adventure, and a counter on a creature cast from exile | #16691 |
| Steam-Powered | UST | Not yet | Augment: a card combined with a host | #16624 |
| Stet, Draconic Proofreader | UND | Not yet | The letters of a name | #16632 |
| Sticker sheet | SLD | Impossible | Stickers published nowhere |  |
| Stika, Playtestress | UNK | Not yet | Whether a card is a playtest card | #16727 |
| Stocking Tiger | HHO | Impossible | Opening a booster pack |  |
| Stone-Cold Basilisk | UNH | Impossible | What a player says, does, knows or is |  |
| Stop That | UNH | Impossible | What a player says, does, knows or is |  |
| Strike the Weak Spot | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Stroopwafel Cafe | OUNK | Impossible | A Food sacrificed from a library, against CR 701.21a |  |
| Strutting Turkey | UND | Not yet | Augment: a card combined with a host | #16624 |
| Subcontract | UST | Impossible | People outside the game |  |
| Success! | UST | Not yet | Whether a creature is a host or has augment | #16624 |
| Sue, Everlasting Dinosaur | UNK | Not yet | Fossilize, given to cards at their mana cost less {2} | #16731 |
| Summon the Pack | ULST, UST | Impossible | Opening a booster pack |  |
| Sunimret | CMB1, CMB2 | Not yet | Reverse miracle, a cast from the bottom of the library as you begin to search it, for its own cost | #16678 |
| Super Secret Tech | UNH | Impossible | Foils |  |
| Super-Duper Lost | UNF | Impossible | The players' surroundings or belongings |  |
| Supersize | UNH | Impossible | ½ power or toughness; every amount is a finite whole number |  |
| Surgeon General Commander | ULST, UND | Not yet | Augment: a card combined with a host | #16624 |
| Surprise, Nerd! | UNK | Not yet | A bonus until end of turn turned into a penalty as it would apply | #16731 |
| Surprise Party | UNF | Impossible | A physical act or object |  |
| Swallow the Hero Whole | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Swarm of Locus | CMB1, CMB2 | Not yet | A creature type Locus apart from the land type, which its ruling keeps out of what the other counts (Cloudpost) | #16678 |
| Sword of Dungeons & Dragons | H17, ULST, UND, UST | Not yet | A gold token | #16628 |
| Symbol Status | UNH | Not yet | The different expansion symbols among your permanents | #16682 |
| Syr Cadian, Knight Owl | ULST, UND | Impossible | The players' surroundings or belongings (sunrise and sunset) |  |
| Syx, Robot Overlord | UNK | Not yet | Names written down in secret before the game by a commander, and a guess at one (Retto on #16727 is near) | #16731 |
| Tainted Monkey | UNH | Impossible | Whether letters spell a word, which the players settle |  |
| Take the High Ground | UNK | Impossible | A point scored for a team at one 2023 event |  |
| T.A.P.P.E.R. | UNF | Impossible | Its art |  |
| Taught by Bruce Tarl | UNK | Not yet | Commander enchantment, an Aura that stays attached to a commander through every face-up zone and can be cast on one in the command zone | #16731 |
| Taught by Narset | UNK | Not yet | Commander enchantment, an Aura that stays attached to a commander through every face-up zone and can be cast on one in the command zone | #16731 |
| Taught by Serra | UNK | Not yet | Commander enchantment, an Aura that stays attached to a commander through every face-up zone and can be cast on one in the command zone | #16731 |
| Taught by Surrak | UNK | Not yet | Commander enchantment, an Aura that stays attached to a commander through every face-up zone and can be cast on one in the command zone | #16731 |
| Taught by Vito | UNK | Not yet | Commander enchantment, an Aura that stays attached to a commander through every face-up zone and can be cast on one in the command zone | #16731 |
| Tax Taker | MB2 | Not yet | A trigger on a tax paid, and its amount | #16691 |
| Tchotchke Elemental | UNF | Not yet | Knickknack counters; the items on them never matter |  |
| Teacher's Pet | UST | Not yet | Augment: a card combined with a host | #16624 |
| Team Acceleration | UNK | Impossible | Which team (Cloudspire or Speed Demons) a player was on at one 2025 event |  |
| Team Mage | UNK | Impossible | Which team (Cloudspire or Speed Demons) a player was on at one 2025 event |  |
| Team Perseverance | UNK | Impossible | Which team (Cloudspire or Speed Demons) a player was on at one 2025 event |  |
| Tecton, Malignant Ruin | NAU | Not yet | Its release: the set is not out yet |  |
| Temple of Khonshu | MDD | Not yet | Its release: the set is not out yet |  |
| That Which Was Compleated | UNK | Not yet | {C/P}, colorless Phyrexian mana | #16731 |
| The Actualizer | UNK | Impossible | What a player says, does, knows or is (a lie told) |  |
| The Alien Spellslayer | UNK | Not yet | Experiment Five's {Z} | #16663 |
| The Ancient Dingus | UNK | Impossible | The players' surroundings or belongings (a stack of unsleeved cards brought) |  |
| The Archenemy's Charm | UNK | Not yet | A named scheme set in motion that is in no scheme deck | #16731 |
| The Art of Magic | OUNK | Impossible | What a player says, does, knows or is (their favorite art) |  |
| The Asker of More Mana | UNK | Not yet | {1} more for every payment of mana, whatever asked for it | #16731 |
| The Avenger | THP1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Battle of Dragon Brothers // Fate Reforged | UNK | Not yet | A word chosen by the front face that the back face's chapters read, the card having been cast between | #16731 |
| The Beleaguered Boxer | UNK | Impossible | Cards swapped out of the deck for good |  |
| The Big Aquarium | OUNK | Impossible | Which creatures are marine animals |  |
| The Big Idea | ULST, UST | Not yet | The next six-sided die replaced by the total of two, each of them still a roll | #16689 |
| The Big Top | UNF | Impossible | The players' surroundings or belongings |  |
| The Bird Pool | UNK | Not yet | A land that costs mana to play | #16731 |
| The Brewing Chef | UNK | Not yet | Whether a card creates a token | #16731 |
| The Champion | THP3 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Chaos Keeper | UNK | Impossible | Enters with a sealed pack its owner brought under it, and puts a card of it into their hand |  |
| The Charitable Drafter | UNK | Impossible | Every player drafts one pack face up |  |
| The Charitable Kids | UNK | Not yet | A card given to an opponent from outside the game, and a trigger on giving a gift | #16731 |
| The Clever Magician | UNK | Impossible | What a player says, does, knows or is (a rule the players agree to) |  |
| The Collector | UNK | Impossible | A physical act or object (signatures) |  |
| The Colossal Dreadmaw | MB2, UNK | Not yet | Creature cards cast as the card Colossal Dreadmaw | #16691 |
| The Commander Recommender | UNK | Impossible | The players' surroundings or belongings (another deck brought) |  |
| The Companion of the Wilds | UNK | Not yet | A companion whose deck is of two sets and playtest cards, castable from outside the game | #16727 |
| The Convention Enthusiast | UNK | Impossible | The players' surroundings or belongings (other games' cards) |  |
| The Convincing General | UNK | Not yet | Two creature types treated as one, everywhere | #16731 |
| The Cosplayzer | UNK | Not yet | An ability copied the first time each turn it is activated or triggers, and a name with its first letter changed | #16731 |
| The Countering Runner | UNK | Not yet | Psychic damage, which causes no loss of life and loses the game at 20 | #16731 |
| The Curve Keeper | UNK | Not yet | The longest run of consecutive mana values among permanents | #16731 |
| The Darkhold | MDD | Not yet | Its release: the set is not out yet |  |
| The Destined | THP3 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Disciple of Nissa | UNK | Not yet | X different cards of the reference copied at random | #16731 |
| The Egotistical Velociraptor | UNK | Impossible | People outside the game |  |
| The Explorer | THP2 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Fact Checker | UNK | Impossible | A guess replaced by choosing its outcome |  |
| The Faction Dragon | UNK | Not yet | A faction chosen in deck building, which gives the card its mana cost, and a watermark filter | #16705 |
| The Fearsome Flock | UNK | Not yet | Split second on a level up ability, and abilities of opponents' artifacts activated as your own | #16731 |
| The Fifth Alias | UNK | Impossible | What a player says, does, knows or is (a name exclaimed) |  |
| The Fish Brewer | UNK | Not yet | Permanents tapped as an ability triggers, for as many additional times | #16731 |
| The Five Stages of Grief | UNK | Not yet | Epic given to the next spell you cast, whichever turn | #16731 |
| The Flavormancer | UNK | Impossible | Which characters are Heroes or Villains, which no card data holds |  |
| The Game-Changing Host | UNK | Not yet | Effects that apply to a permanent entering after they were done, and the list of game changers | #16731 |
| The Gaming Explainer | UNK | Not yet | Whether a spell, permanent or ability has reminder text | #16731 |
| The General | THP2 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Generational Historian | UNK | Not yet | A year chosen before the game, and the year each printing was released | #16731 |
| The Good Gamers | UNK | Not yet | Names given on resolution, and any damage counted as a commander's | #16731 |
| The Good Time Sleuth | UNK | Not yet | A pile of permanents and a library card shuffled and manifested, and one chosen in secret to turn into a Demon | #16731 |
| The Grand Calcutron | ULST, UST | Impossible | A hand that is an ordered row of revealed cards |  |
| The Harvester | THP1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Herald of Numot | UNK | Impossible | A token card shuffled into a library, as Bone Rattler and Gunk Slug want |  |
| The Highland Runner | UNK | Not yet | A commander that stops being one, shuffled into a library | #16731 |
| The Horizon Seeker | UNK | Not yet | How many differently named keywords and ability words are among some objects | #16731 |
| The Hunter | THP1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Inspector Inspector | UNK | Not yet | Entering as a copy of a card of the reference | #16731 |
| The Judge of Height | UNK | Not yet | A count of creatures by the sum of toughness and mana value | #16731 |
| The Kami Knight | UNK | Not yet | Whatever an Equipment gives its wearer, given to others too, and creatures that can't be goaded | #16731 |
| The Keeper of Dark Pacts | UNK | Not yet | A number doubled for the rest of the game by an ability of any object of the name | #16731 |
| The Keeper of Favorite Cards | UNK | Not yet | A list of card names a player keeps for the rest of the game | #16731 |
| The Keeper of Kaldra | UNK | Not yet | Three companions gained during the game | #16731 |
| The Kinnan Hirer | UNK | Not yet | An ability of another permanent activated by an effect | #16731 |
| The Knight of Commentary | UNK | Impossible | People outside the game |  |
| The Local Guides | UNK | Impossible | The players' surroundings or belongings (the city) |  |
| The Lorwyn Lizard | UNK | Not yet | Whether a spell has one of eight creature types that no creature of yours has, one at a time | #16731 |
| The Majestic Duo | UNK | Impossible | What a player says, does, knows or is (good luck wished, and a high-five) |  |
| The Many Deeds of Belzenlok | MB2 | Not yet | A copy of one chapter ability of a card in exile, put onto the stack | #16691 |
| The Meld Hound | UNK | Not yet | A spell melded with an exiled card, whatever the two are | #16731 |
| The Miniaturizer | UNK | Not yet | Soospected, a mark of its own, and a copy of a creature as an Equipment whose equip cost is its mana cost | #16731 |
| The Mox Painter | UNK | Impossible | A Mox Lotus token, whose mana is infinite; every amount is a finite whole number |  |
| The Multifaceted Phyrexian | UNK | Not yet | Commander ninjutsu taxed, with a card discarded | #16731 |
| The Multiplayer Nitpickers | UNK | Not yet | One more player or opponent wherever an effect counts them | #16731 |
| The Mysterious Sphere | UNK | Not yet | Copies of every nonland card of a pile offered, with haste and a sacrifice for a creature spell | #16731 |
| The Mystery Booster | UNK | Not yet | A deck rule and an offered cast, both by set | #16727 |
| The Mystery Raceway | UNK | Impossible | Which team won a race at one 2023 event |  |
| The No Mana Bard | UNK | Not yet | A token's creation replaced by something else than tokens | #16731 |
| The Noble Serpent | NAC | Not yet | Its release: the set is not out yet |  |
| The Octopus Official | UNK | Not yet | Four piles of two cards kept as a bracket, and one card cast four times | #16731 |
| The Philosopher | THP1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Playful Winners | UNK | Impossible | A tally mark kept from game to game |  |
| The Pleasant Taxer | UNK | Not yet | A tax on searching a library, and one on a draw | #16731 |
| The Policy Maker | UNK | Impossible | People outside the game |  |
| The Pro Tour | OUNK | Impossible | A card drafted from a booster pack |  |
| The Protector | THP1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Provider | THP2 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Rebellious Intelligence | UNK | Not yet | A random card from outside the game | #16731 |
| The Rhystic Friends | UNK | Not yet | A trigger on any optional cost of {1} not paid, the reverse of Tax Taker | #16691 |
| The Rhystic Storyteller | UNK | Impossible | A physical act or object (a deck that can't use sleeves) |  |
| The River Warlock | UNK | Not yet | The mana values of the two cards that two players discarded, compared | #16731 |
| The Roaming Guild Pack | UNK | Not yet | A guild joined, and left for another | #16714 |
| The Sabertooth Wizard | UNK | Not yet | A name beginning with a word | #16731 |
| The Sad Creaturez | UNK | Not yet | A mark that a creature shared its feelings | #16731 |
| The Salubrious Philosopher | UNK | Not yet | Cards sorted by what they do: mana base, removal or win condition | #16731 |
| The Savant | THP2 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Sayer of Don't | UNK | Not yet | Experiment Five's {Z}, and whether it was spent to cast a spell | #16663 |
| The Secret Lair | PH20 | Impossible | What a player says, does, knows or is (a secret word) |  |
| The Slayer | THP1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Snapstone Wielder | UNK | Not yet | A deck rule without lands, counters spent as mana, and a random card cast with random targets | #16731 |
| The Sprinkler of Stardust | UNK | Not yet | An instant or sorcery card on the battlefield, which CR 304.4 and 307.4 forbid | #16731 |
| The Strixhaven-Lorwyn Rover | UNK | Not yet | A college and a creature type chosen before the game, the college giving its color identity | #16705 |
| The Stylish Spellslayer | UNK | Not yet | Experiment Five's {Z} | #16663 |
| The Superlatorium | UNF | Impossible | People outside the game |  |
| The Tale of Jimothy | UNK | Not yet | A token that is your commander | #16731 |
| The Tokenator | UNK | Not yet | A token whose creator chooses its color, type and how a sum divides between power and toughness | #16731 |
| The Traveling Postman | UNK | Not yet | Which tokens a card can create | #16731 |
| The Trivia Mastermind | UNK | Not yet | A guess at the power, toughness or mana value of a card named | #16727 |
| The Tyrant | THP2 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Ultimate Nightmare of Wizards of the Coast® Customer Service | UGL | Not yet | {X}{Y}{Z}. CR 107.3p has Y follow X's rules | #16669 |
| The Underworld Fantasy Queen | UNK | Not yet | Seasons that follow one another, each with an ability | #16731 |
| The Unknown Wizard | UNK | Not yet | Whether a card is a playtest card | #16727 |
| The Urza Finder | UNK | Not yet | A random card legal in a format | #16731 |
| The Vanquisher | THP2 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Vast Scrier | UNK | Not yet | "whenever this creature attacks" triggering for a creature that enters attacking | #16731 |
| The Vegetable Car | UNK | Not yet | Onionfect, damage dealt as Food tokens | #16731 |
| The Waffle Restaurant | UNK | Not yet | A deck rule for cards that can create Food tokens | #16731 |
| The Warmonger | THP2 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Warrior | THP1 | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| The Weekly Princess | UNK | Not yet | It stops being day or night | #16731 |
| The Wheeling Runner | UNK | Not yet | Four random cards legal in Vintage, and mana of any type for cards not from your deck | #16731 |
| The Whiteboarder | UNK | Not yet | A permanent's border color, and abilities noted to be given to a token | #16731 |
| The Wizardly Barge | UNK | Not yet | A random tournament-legal card, as The Urza Finder wants | #16731 |
| The Wondrous Architect | UNK | Not yet | Basic lands that become other cards before the game begins | #16731 |
| The Zabulous Cosplayer | UNK | Not yet | Entering as a copy of a random tournament-legal card of the reference | #16731 |
| The Zassacre Zirl | UNK | Not yet | One of two commanders that stops being one | #16731 |
| The Zonian Brawler | UNK | Not yet | A commander that changes the starting life total and the minimum deck size, and a trigger on lethal damage from a fight or a bite | #16731 |
| Theopholos, Order Acolyte | UNK | Not yet | A starting life total raised by a commander, for a deck of one color | #16731 |
| Third Stage of Magic Design | UNK | Impossible | Whether letters spell a word, which the players settle |  |
| Thopter Pie Network | HHO | Impossible | What a player says, does, knows or is |  |
| Thought Partition | YEOE | Not yet | An effect that sets a card's mana cost | #16748 |
| Throat Wolf | CMB1, CMB2 | Not yet | Firstest strike, a third combat damage step, and an opponent's combat phase in your turn | #16678 |
| Through the Wormhole | OUNK | Impossible | What a player says, does, knows or is |  |
| Ticking Mime Bomb | UNF | Impossible | People outside the game |  |
| Time Machine | UNH | Impossible | An effect that waits for the next game |  |
| Time Sidewalk | CMB1, CMB2 | Impossible | Token cards, as Bone Rattler and Gunk Slug want |  |
| Tinfoil Helm | UNK | Not yet | Protection from hybrid mana, and a player with a conspiracy in the command zone | #16731 |
| Toofer, Keeper of the Full Grip | MB2 | Not yet | Card advantage, each player's cards counted before a spell was cast and after it resolves | #16691 |
| Topdeck the Halls | HHO | Impossible | Foils, promos and alternate frames or art |  |
| Torn Between Heads | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Touch and Go | UNH | Impossible | What a player says, does, knows or is |  |
| Touch of the Horned God | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Toy Boat | UNH | Impossible | What a player says, does, knows or is |  |
| Trampled Lotus | UNK | Not yet | An opponent's lands tapped for mana that you get, and splitter second | #16731 |
| Trapeze Artist | UNF | Impossible | A physical act or object |  |
| Trash Panda | UNK | Not yet | A card put into a graveyard that isn't its owner's, and dredge for an opponent | #16731 |
| Treizeci, Sun of Serra | PH22 | Not yet | Retro frames, which the printing table doesn't hold, in a companion condition and a cast trigger | #16682 |
| Trial and Error | CMB1, CMB2 | Impossible | The card type Elemental with its own subtype Fire, and a trigger for a spell that is countered or doesn't resolve for want of a legal target |  |
| Tricky Mage | UNK | Impossible | Which team (Mirran or Phyrexian) a player was on at one 2023 event |  |
| Trigger Happy | UNF | Not yet | A triggered ability of target permanent, chosen, triggers with no event, under your control | #16726 |
| Triple Threat | UNK | Not yet | Commander damage counted three times | #16731 |
| Trivia Contest | UNF | Impossible | What a player says, does, knows or is |  |
| Truss, Chief Engineer | UNF | Not yet | A number changed in a text | #16631 |
| Tug of War | UNF | Not yet | A subgame that begins with up to three permanent cards of each library, with different names, on the battlefield; the winner then puts one of them onto the main battlefield, wherever the subgame left it | #16726 |
| Twenty Lessons | UNK | Not yet | The X of a spell cast without paying its mana cost set to 3 | #16731 |
| Uh, Squen & Cragg Made a Card | UNK | Not yet | What +1/+1 and -1/-1 counters give, exchanged | #16731 |
| Unclaimed Battle Axe | UNK | Impossible | Which team (Mirran or Phyrexian) a player was on at one 2023 event |  |
| Unclaimed Bird | UNK | Impossible | Which team a player was on at one 2023 event |  |
| Unclaimed Blessing | UNK | Impossible | Which team (Mirran or Phyrexian) a player was on at one 2023 event |  |
| Unclaimed Cat | UNK | Impossible | Which team (Mirran or Phyrexian) a player was on at one 2023 event |  |
| Unclaimed Tanadon | UNK | Impossible | Which team a player was on at one 2023 event |  |
| Underdog Racer | UNK | Impossible | How a team stood at one 2023 event |  |
| Underdome | UND | Not yet | Mana spendable only on un-card costs | #16636 |
| Unicycling Automaton | UNK | Not yet | Backup from a hand onto a card in a hand | #16731 |
| Unified Lunge | TFTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Unknown Event | OUNK | Impossible | Opening a booster pack |  |
| Unknown Event Shores | UNK | Not yet | One color circled in deck building | #16705 |
| Unquenchable Fury (challenge deck) | TBTH | Not yet | A challenge deck that plays itself, and a name another card has, which `Parun.Registry` refuses | #16379 |
| Unstickerify | UNK | Impossible | A physical act or object (the card under a playtest sticker) |  |
| Urza, Academy Headmaster | UST | Impossible | The players' surroundings or belongings (abilities on a website) |  |
| Urza's Contact Lenses | UGL | Impossible | What a player says, does, knows or is |  |
| Urza's Fun House | UNF | Impossible | The players' surroundings or belongings (effects on a website) |  |
| Vamping Vampire | UNK | Not yet | Counters on a card in exile, read by the permanent it became | #16731 |
| Vedalken Squirrel-Whacker | UNF | Not yet | After a roll of d6s, exchange one result with its base power or toughness (CR 706.7 names such an exchange): a `RollModifier` arm beside `Shift`, with a prompt of its own, one exchange a roll however many dice | #16726 |
| Very Cryptic Command | UST | Not yet | A way to tell the variants apart (a collector number, say); variants read an artist, a border, watermarks and a number in a card's text | #16689 |
| Vile Bile | UNH | Impossible | What a player says, does, knows or is |  |
| Vitality Salve | TBTH | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Volrath's Motion Sensor | UGL | Impossible | A physical act or object |  |
| Vorthos, Steward of Myth | UNF | Impossible | Its art |  |
| War of the Spark | PH19 | Not yet | Chapter I takes a planeswalker or Zombie card "from War of the Spark" | #16682 |
| Water Gun Balloon Game | UND, UNF, UNH | Not yet | Counters on numbers printed on a card, and a pink token | #16629 |
| Watermarket | ULST, UST | Not yet | Watermarks | #16689 |
| Weaponized Scrap | CMB1, CMB2 | Impossible | Upgrade, a card that moves onto a permanent without entering and stays joined to it |  |
| Welcome to Australia | UNK | Not yet | Libraries flipped over, and every power and toughness switched by a static ability | #16731 |
| Well Done | UNF | Not yet | Rarity | #16682 |
| Werewhat | MB2 | Not yet | A card exiled as it enters becomes its back face, and the two are one double-faced permanent until it leaves | #16691 |
| Wet Willie of the Damned | UNH | Impossible | ½ damage or life; every amount is a finite whole number |  |
| Whammy Burn | CMB1, CMB2 | Not yet | A whammy deck, and revealing cards one at a time until its owner stops | #16678 |
| Wheel of Not Ideal | UNK | Not yet | A library passed to the next player, who draws from it | #16731 |
| Whimsy | PAST | Impossible | Random effects no published list names |  |
| Windmill Farm | OUNK | Impossible | A physical act or object |  |
| Windy City Aven | UNK | Impossible | What a player says, does, knows or is (a convention attended) |  |
| Windy City Elemental | UNK | Impossible | What a player says, does, knows or is (a convention attended) |  |
| Winter's Demonmech | UNK | Impossible | Which team (Cloudspire or Speed Demons) a player was on at one 2025 event |  |
| Wizard from Beyond | PH22 | Not yet | A Background any nonlegendary creature can choose, which becomes legendary and can be a commander | #16697 |
| Wizened Arbiter | CMB1, CMB2 | Not yet | Exchanging a card from outside the game for one in hand | #16678 |
| Working Stiff | UNH | Impossible | What a player says, does, knows or is |  |
| World-Bottling Kit | UNH | Not yet | A choice of a set, and the permanents with its symbol | #16682 |
| Wormhole Warp | MB2 | Not yet | Another player's sideboard revealed at random until a nonland card, which that player may cast | #16691 |
| X | ULST, UST | Not yet | A card cast from an opponent's hand | #16689 |
| X, Mystery Racer | UNK | Not yet | What a card does from an opponent's hand, abilities of their permanents activated among it | #16731 |
| Xantcha, Contains Multitudes | PUNK | Not yet | "She is the chosen type and has the chosen name", and an ability that chooses another name | #16652 |
| Xeketh, Revenist Faithful | NAC | Not yet | Its release: the set is not out yet |  |
| Xenagos's Scorn | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Xenagos's Strike | TDAG | Not yet | A challenge deck that plays itself, or a Hero card beside one | #16379 |
| Xerex Squire | UNK | Not yet | A square root, rounded up | #16731 |
| Yawgmoth's Day Planner | MB2 | Not yet | Mana that only an ability which cost you life may have made | #16691 |
| Yeah Nah // Nah Yeah | UNK | Not yet | A spell that resolves at once, out of turn, and a copy for each player by a vote | #16731 |
| Yet Another Aether Vortex | ULST, UND, UNH | Impossible | The top cards of libraries, also on the battlefield |  |
| Yet Another Night in Vegas | UNK | Not yet | Modes already chosen that can be chosen again | #16731 |
| You, Iterative Playtester | UNK | Not yet | One number on one object, changed by 1 while it is on the stack or battlefield, and a playtest card filter (#16727) | #16631 |
| You, Magic Playtester | UNK | Not yet | One number on one object, changed by 1 while it is on the stack or battlefield, and a playtest card filter (#16727) | #16631 |
| Your Favorite Character | UNK | Impossible | Which names are characters of the Magic storyline, which no list holds |  |
| Your Favorite Missing Character | UNK | Not yet | Colors, creature types, a name and an ability chosen in deck building | #16705 |
| Your Wish Is My Command | MB2 | Not yet | An additional mode for a modal spell cast this way | #16691 |
| You're Toast! | UNK | Not yet | Manifesting bread, a face-down Food that is no creature | #16731 |
| Yule Ooze | HHO | Impossible | What a player says, does, knows or is |  |
| Zombie Fanboy | UNH | Not yet | A card's artist | #16625 |
| Zombified | UST | Not yet | Augment: a card combined with a host | #16624 |
| Zone of Flame | MB2 | Not yet | An Aura enchanting a zone | #16691 |
| Zyym, Mesmeric Lord | CMB1, CMB2 | Not yet | An opponent orders their hand and reveals it one card at a time until you say stop | #16678 |
| \_\_\_\_\_ | UNH | Not yet | A name that becomes any, at any time and from any zone | #16682 |
| \_\_\_\_\_\_ | UNK | Impossible | What a player says, does, knows or is |  |
