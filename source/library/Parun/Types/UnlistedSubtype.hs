{-# LANGUAGE Safe #-}

module Parun.Types.UnlistedSubtype where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.CardType as CardType

-- | A subtype in no CR 205.3 list, each beside a card printing it: an un-card,
-- a playtest card or a digital one.
data UnlistedSubtype
  = -- The artifact types.
    Key -- Corrupted Key
  | Nail -- The Countess of Counterspells' token
  | Note -- Saheeli, Poet's Muse's token
  | Scrap -- The Crafter's token
  | -- The battle types.
    ControlPoint -- Occupation of Kulrath
  | -- The enchantment types.
    Quest -- Map to Lorthos's Temple
  | Realm -- Immersturm Battlefield
  | -- The land types.
    Barnyard -- Blustering Barnyard
  | Cloud -- Barry's Land
  | Omenpath -- Omenpath to Naya
  | Ulamogs -- Processing Plant
  | -- The planeswalker types.
    Bob -- B.O.B. (Bevy of Beebles)
  | Deb -- Deb Thomas
  | DungeonType -- Dungeon Master
  | Duck -- Personal Decoy
  | Inzerva -- Inzerva, Master of Insights
  | Luxior -- Luxior, Ignited
  | Master -- Dungeon Master
  | Monopoly -- Mr. Monopoly, On the Go
  | Svega -- Svega, the Unconventional
  | You -- Liliana's Undead Minion
  | -- The spell types.
    Chorus -- Ribald Shanty
  | Gunk -- Fludge, Gunk Guardian's card
  | -- The conspiracy types (CR 315.4 knows none).
    SecretMission -- Marchesa's Surprise Party
  | -- The creature types.
    Alicorn -- Princess Twilight Sparkle
  | Armored -- Bolshack Dragon
  | Art -- Abstract Iguanart
  | Artist -- The Magical City, New
  | Athlete -- Jeskai Baller
  | Attendee -- Svega, the Unconventional
  | Autobot -- Optimus Prime, Inspiring Leader
  | Booster -- The Mystery Booster
  | Brainiac -- Painiac
  | Bureaucrat -- Stet, Draconic Proofreader
  | Cephalid -- Khod, Etlan Shiis Envoy
  | Chameleon -- Surgeon General Commander
  | Chef -- The Master of Cuisine
  | Chicken -- Robot Chicken
  | Clamfolk -- Clam-I-Am
  | Cow -- Krazy Kow
  | Critter -- Critter, Behind the Camera
  | Cyborg -- Rules Lawyer
  | Deer -- Druid of the Sacred Beaker
  | Designer -- Richard Garfield, Ph.D.
  | Die -- Pippa, Duchess of Dice's token
  | Donkey -- Grek the Ogre's token
  | Elves -- Elvish Impersonators
  | ExpansionSymbol -- Symbol Status' token
  | Fan -- The Sphere's token
  | Fighter -- Dungeon Master's token
  | Gorilla -- Gorilla Tactics' token
  | Half -- Smelt // Herd // Saw's token
  | Hawk -- The Cobra King
  | HumanQuestionMark -- The Good Time Sleuth
  | Judge -- The Wise Sable
  | Killbot -- Curious Killbot
  | Koala -- Drop Bear
  | LocusCreature -- Swarm of Locus
  | Mammoth -- Domesticated Mammoth
  | Naga -- Hish of the Snake Cult's text
  | Nautilid -- Khod, Etlan Shiis Envoy
  | Penguin -- Curse of the Fire Penguin
  | Pigeon -- New Coopenna
  | Pony -- Princess Twilight Sparkle
  | Scotsman -- The Urza Finder
  | Shrimp -- Auspicious Aquarium's list
  | StainedGlass -- Sagrada Familiar's token
  | Teddy -- Gift Shop's token
  | Tree -- Maître Tree
  | Windmill -- Windmill Slam's token
  | Zonian -- The Zonian Brawler
  | -- The planar types (Mojave Desert).
    Amsterdam
  | Atlanta
  | BlindEternities
  | Bloomburrow
  | Chicago
  | CityInABottle
  | Clashablanca
  | Duskmourn
  | Hell
  | LasVegas
  | MagicCon
  | NewCapenna
  | NewCoopenna
  | NewYork
  | Schoolyard
  | SecretLair
  | SerrasJacesRealm
  | SotheraSystem
  | ThunderJunction
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The subtype's word as a type line prints it ("City in a Bottle").
word :: UnlistedSubtype -> Text.Text
word subtype = case subtype of
  Key -> Text.pack "Key"
  Nail -> Text.pack "Nail"
  Note -> Text.pack "Note"
  Scrap -> Text.pack "Scrap"
  ControlPoint -> Text.pack "Control Point"
  Quest -> Text.pack "Quest"
  Realm -> Text.pack "Realm"
  Barnyard -> Text.pack "Barnyard"
  Cloud -> Text.pack "Cloud"
  Omenpath -> Text.pack "Omenpath"
  Ulamogs -> Text.pack "Ulamog's"
  Bob -> Text.pack "B.O.B."
  Deb -> Text.pack "Deb"
  DungeonType -> Text.pack "Dungeon"
  Duck -> Text.pack "Duck"
  Inzerva -> Text.pack "Inzerva"
  Luxior -> Text.pack "Luxior"
  Master -> Text.pack "Master"
  Monopoly -> Text.pack "Monopoly"
  Svega -> Text.pack "Svega"
  You -> Text.pack "You"
  Chorus -> Text.pack "Chorus"
  Gunk -> Text.pack "Gunk"
  SecretMission -> Text.pack "Secret Mission"
  Alicorn -> Text.pack "Alicorn"
  Armored -> Text.pack "Armored"
  Art -> Text.pack "Art"
  Artist -> Text.pack "Artist"
  Athlete -> Text.pack "Athlete"
  Attendee -> Text.pack "Attendee"
  Autobot -> Text.pack "Autobot"
  Booster -> Text.pack "Booster"
  Brainiac -> Text.pack "Brainiac"
  Bureaucrat -> Text.pack "Bureaucrat"
  Cephalid -> Text.pack "Cephalid"
  Chameleon -> Text.pack "Chameleon"
  Chef -> Text.pack "Chef"
  Chicken -> Text.pack "Chicken"
  Clamfolk -> Text.pack "Clamfolk"
  Cow -> Text.pack "Cow"
  Critter -> Text.pack "Critter"
  Cyborg -> Text.pack "Cyborg"
  Deer -> Text.pack "Deer"
  Designer -> Text.pack "Designer"
  Die -> Text.pack "Die"
  Donkey -> Text.pack "Donkey"
  Elves -> Text.pack "Elves"
  ExpansionSymbol -> Text.pack "Expansion-Symbol"
  Fan -> Text.pack "Fan"
  Fighter -> Text.pack "Fighter"
  Gorilla -> Text.pack "Gorilla"
  Half -> Text.pack "Half"
  Hawk -> Text.pack "Hawk"
  HumanQuestionMark -> Text.pack "Human?"
  Judge -> Text.pack "Judge"
  Killbot -> Text.pack "Killbot"
  Koala -> Text.pack "Koala"
  LocusCreature -> Text.pack "Locus"
  Mammoth -> Text.pack "Mammoth"
  Naga -> Text.pack "Naga"
  Nautilid -> Text.pack "Nautilid"
  Penguin -> Text.pack "Penguin"
  Pigeon -> Text.pack "Pigeon"
  Pony -> Text.pack "Pony"
  Scotsman -> Text.pack "Scotsman"
  Shrimp -> Text.pack "Shrimp"
  StainedGlass -> Text.pack "Stained Glass"
  Teddy -> Text.pack "Teddy"
  Tree -> Text.pack "Tree"
  Windmill -> Text.pack "Windmill"
  Zonian -> Text.pack "Zonian"
  Amsterdam -> Text.pack "Amsterdam"
  Atlanta -> Text.pack "Atlanta"
  BlindEternities -> Text.pack "Blind Eternities"
  Bloomburrow -> Text.pack "Bloomburrow"
  Chicago -> Text.pack "Chicago"
  CityInABottle -> Text.pack "City in a Bottle"
  Clashablanca -> Text.pack "Clashablanca"
  Duskmourn -> Text.pack "Duskmourn"
  Hell -> Text.pack "Hell"
  LasVegas -> Text.pack "Las Vegas"
  MagicCon -> Text.pack "MagicCon"
  NewCapenna -> Text.pack "New Capenna"
  NewCoopenna -> Text.pack "New Coopenna"
  NewYork -> Text.pack "New York"
  Schoolyard -> Text.pack "Schoolyard"
  SecretLair -> Text.pack "Secret Lair"
  SerrasJacesRealm -> Text.pack "Serra's Jace's Realm"
  SotheraSystem -> Text.pack "Sothera System"
  ThunderJunction -> Text.pack "Thunder Junction"

-- | The card types the subtype is printed on, standing in for the CR 205.3 list
-- it is missing from (CR 205.1a).
cardTypes :: UnlistedSubtype -> Set.Set CardType.CardType
cardTypes subtype = case subtype of
  Key -> Set.singleton CardType.Artifact
  Nail -> Set.singleton CardType.Artifact
  Note -> Set.singleton CardType.Artifact
  Scrap -> Set.singleton CardType.Artifact
  ControlPoint -> Set.singleton CardType.Battle
  Quest -> Set.singleton CardType.Enchantment
  Realm -> Set.singleton CardType.Enchantment
  Barnyard -> Set.singleton CardType.Land
  Cloud -> Set.singleton CardType.Land
  Omenpath -> Set.singleton CardType.Land
  Ulamogs -> Set.singleton CardType.Land
  Bob -> Set.singleton CardType.Planeswalker
  Deb -> Set.singleton CardType.Planeswalker
  DungeonType -> Set.singleton CardType.Planeswalker
  Duck -> Set.singleton CardType.Planeswalker
  Inzerva -> Set.singleton CardType.Planeswalker
  Luxior -> Set.singleton CardType.Planeswalker
  Master -> Set.singleton CardType.Planeswalker
  Monopoly -> Set.singleton CardType.Planeswalker
  Svega -> Set.singleton CardType.Planeswalker
  You -> Set.singleton CardType.Planeswalker
  Chorus -> Set.fromList [CardType.Instant, CardType.Sorcery]
  Gunk -> Set.fromList [CardType.Instant, CardType.Sorcery]
  SecretMission -> Set.singleton CardType.Conspiracy
  Alicorn -> Set.fromList [CardType.Creature, CardType.Kindred]
  Armored -> Set.fromList [CardType.Creature, CardType.Kindred]
  Art -> Set.fromList [CardType.Creature, CardType.Kindred]
  Artist -> Set.fromList [CardType.Creature, CardType.Kindred]
  Athlete -> Set.fromList [CardType.Creature, CardType.Kindred]
  Attendee -> Set.fromList [CardType.Creature, CardType.Kindred]
  Autobot -> Set.fromList [CardType.Creature, CardType.Kindred]
  Booster -> Set.fromList [CardType.Creature, CardType.Kindred]
  Brainiac -> Set.fromList [CardType.Creature, CardType.Kindred]
  Bureaucrat -> Set.fromList [CardType.Creature, CardType.Kindred]
  Cephalid -> Set.fromList [CardType.Creature, CardType.Kindred]
  Chameleon -> Set.fromList [CardType.Creature, CardType.Kindred]
  Chef -> Set.fromList [CardType.Creature, CardType.Kindred]
  Chicken -> Set.fromList [CardType.Creature, CardType.Kindred]
  Clamfolk -> Set.fromList [CardType.Creature, CardType.Kindred]
  Cow -> Set.fromList [CardType.Creature, CardType.Kindred]
  Critter -> Set.fromList [CardType.Creature, CardType.Kindred]
  Cyborg -> Set.fromList [CardType.Creature, CardType.Kindred]
  Deer -> Set.fromList [CardType.Creature, CardType.Kindred]
  Designer -> Set.fromList [CardType.Creature, CardType.Kindred]
  Die -> Set.fromList [CardType.Creature, CardType.Kindred]
  Donkey -> Set.fromList [CardType.Creature, CardType.Kindred]
  Elves -> Set.fromList [CardType.Creature, CardType.Kindred]
  ExpansionSymbol -> Set.fromList [CardType.Creature, CardType.Kindred]
  Fan -> Set.fromList [CardType.Creature, CardType.Kindred]
  Fighter -> Set.fromList [CardType.Creature, CardType.Kindred]
  Gorilla -> Set.fromList [CardType.Creature, CardType.Kindred]
  Half -> Set.fromList [CardType.Creature, CardType.Kindred]
  Hawk -> Set.fromList [CardType.Creature, CardType.Kindred]
  HumanQuestionMark -> Set.fromList [CardType.Creature, CardType.Kindred]
  Judge -> Set.fromList [CardType.Creature, CardType.Kindred]
  Killbot -> Set.fromList [CardType.Creature, CardType.Kindred]
  Koala -> Set.fromList [CardType.Creature, CardType.Kindred]
  LocusCreature -> Set.fromList [CardType.Creature, CardType.Kindred]
  Mammoth -> Set.fromList [CardType.Creature, CardType.Kindred]
  Naga -> Set.fromList [CardType.Creature, CardType.Kindred]
  Nautilid -> Set.fromList [CardType.Creature, CardType.Kindred]
  Penguin -> Set.fromList [CardType.Creature, CardType.Kindred]
  Pigeon -> Set.fromList [CardType.Creature, CardType.Kindred]
  Pony -> Set.fromList [CardType.Creature, CardType.Kindred]
  Scotsman -> Set.fromList [CardType.Creature, CardType.Kindred]
  Shrimp -> Set.fromList [CardType.Creature, CardType.Kindred]
  StainedGlass -> Set.fromList [CardType.Creature, CardType.Kindred]
  Teddy -> Set.fromList [CardType.Creature, CardType.Kindred]
  Tree -> Set.fromList [CardType.Creature, CardType.Kindred]
  Windmill -> Set.fromList [CardType.Creature, CardType.Kindred]
  Zonian -> Set.fromList [CardType.Creature, CardType.Kindred]
  Amsterdam -> Set.singleton CardType.Plane
  Atlanta -> Set.singleton CardType.Plane
  BlindEternities -> Set.singleton CardType.Plane
  Bloomburrow -> Set.singleton CardType.Plane
  Chicago -> Set.singleton CardType.Plane
  CityInABottle -> Set.singleton CardType.Plane
  Clashablanca -> Set.singleton CardType.Plane
  Duskmourn -> Set.singleton CardType.Plane
  Hell -> Set.singleton CardType.Plane
  LasVegas -> Set.singleton CardType.Plane
  MagicCon -> Set.singleton CardType.Plane
  NewCapenna -> Set.singleton CardType.Plane
  NewCoopenna -> Set.singleton CardType.Plane
  NewYork -> Set.singleton CardType.Plane
  Schoolyard -> Set.singleton CardType.Plane
  SecretLair -> Set.singleton CardType.Plane
  SerrasJacesRealm -> Set.singleton CardType.Plane
  SotheraSystem -> Set.singleton CardType.Plane
  ThunderJunction -> Set.singleton CardType.Plane
