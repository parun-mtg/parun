{-# LANGUAGE Safe #-}

module Parun.Types.Subtype where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text

-- | CR 205.3
data Subtype
  = -- CR 205.3g
    Attraction
  | Blood
  | Bobblehead
  | Book
  | Clue
  | Communicator
  | Contraption
  | Equipment
  | Food
  | Fortification
  | Gold
  | Heartwood
  | Incubator
  | Infinity
  | Junk
  | Key
  | Lander
  | Map
  | Mutagen
  | Nail
  | Note
  | Powerstone
  | Scrap
  | Spacecraft
  | Stone
  | Treasure
  | Vehicle
  | Vibranium
  | -- CR 205.3h
    Aura
  | Background
  | Cartouche
  | Case
  | Class
  | Curse
  | Plan
  | Role
  | Room
  | Rune
  | Saga
  | Shard
  | Shrine
  | -- CR 205.3i
    Cave
  | Cloud
  | Desert
  | Forest
  | Gate
  | Island
  | Lair
  | Locus
  | Mine
  | Mountain
  | Omenpath
  | Plains
  | Planet
  | PowerPlant
  | Sphere
  | Swamp
  | Tower
  | Town
  | Ulamogs
  | Urzas
  | -- CR 205.3j
    Ajani
  | Aminatou
  | Angrath
  | Arlinn
  | Arzakon
  | Ashiok
  | Bahamut
  | Basri
  | Bolas
  | Calix
  | Chandra
  | Comet
  | Dack
  | Dakkon
  | Daretti
  | Davriel
  | Deb
  | Dellian
  | Dihada
  | Domri
  | Dovin
  | DungeonType
  | Duck
  | Dyfed
  | Ellywick
  | Elminster
  | Elspeth
  | Estrid
  | Feroz
  | Freyalise
  | Garruk
  | Gideon
  | Greensleeves
  | Grist
  | Guff
  | Huatli
  | Inzerva
  | Jace
  | Jared
  | Jaya
  | Jeska
  | Kaito
  | Karn
  | Kasmina
  | Kaya
  | Kiora
  | Koth
  | Liliana
  | Lolth
  | Lukka
  | Luxior
  | Master
  | Minsc
  | Monopoly
  | Mordenkainen
  | Nahiri
  | Narset
  | Niko
  | Nissa
  | Nixilis
  | Oko
  | Quintorius
  | Ral
  | Rowan
  | Saheeli
  | Samut
  | Sarkhan
  | Serra
  | Sifa
  | Sivitri
  | Sorin
  | Svega
  | Szat
  | Tamiyo
  | Tasha
  | Teferi
  | Teyo
  | Tezzeret
  | Thomil
  | Tibalt
  | Tyvar
  | Ugin
  | Urza
  | Venser
  | Vivien
  | Vraska
  | Vronos
  | Will
  | Windgrace
  | Worzel
  | Wrenn
  | Xenagos
  | Yanggu
  | Yanling
  | You
  | Zariel
  | -- CR 205.3k
    Adventure
  | Arcane
  | Chorus
  | Gunk
  | Lesson
  | Omen
  | Trap
  | -- CR 205.3m
    Advisor
  | Aenar
  | Aetherborn
  | Alicorn
  | Alien
  | Ally
  | Andorian
  | Android
  | Angel
  | Antelope
  | Ape
  | Archer
  | Archon
  | Armadillo
  | Armored
  | Army
  | Artificer
  | Artist
  | Assassin
  | AssemblyWorker
  | Astartes
  | Athlete
  | Atog
  | Attendee
  | Aurochs
  | Autobot
  | Avatar
  | Azra
  | Badger
  | Bajoran
  | Balloon
  | Barbarian
  | Bard
  | Basilisk
  | Bat
  | Bear
  | Beast
  | Beaver
  | Beeble
  | Beholder
  | Berserker
  | Betazoid
  | Bird
  | Bison
  | Blinkmoth
  | Boar
  | Bolian
  | Borg
  | Brainiac
  | Brikar
  | Bringer
  | Brushwagg
  | Caitian
  | Camarid
  | Camel
  | Capybara
  | Cardassian
  | Caribou
  | Carrier
  | Cat
  | Centaur
  | Cephalid
  | Chef
  | Chicken
  | Child
  | Chimera
  | Citizen
  | Clamfolk
  | Cleric
  | Clown
  | Cockatrice
  | Construct
  | Cow
  | Critter
  | Coward
  | Coyote
  | Crab
  | Crocodile
  | Ctan
  | Custodes
  | Cyberman
  | Cyborg
  | Cyclops
  | Dalek
  | Dauthi
  | Demigod
  | Demon
  | Denobulan
  | Deserter
  | Detective
  | Devil
  | Die
  | Dinosaur
  | Djinn
  | Doctor
  | Dog
  | Donkey
  | Dragon
  | Drake
  | Dreadnought
  | Drix
  | Drone
  | Druid
  | Dryad
  | Dwarf
  | Echidna
  | Edosian
  | Efreet
  | Egg
  | ElAurian
  | Elder
  | Eldrazi
  | Elemental
  | Elephant
  | Elf
  | Elk
  | Elves
  | Employee
  | Eternal
  | Excalbian
  | Eye
  | Faerie
  | Fan
  | Ferengi
  | Ferret
  | Fighter
  | Fish
  | Flagbearer
  | Fox
  | Fractal
  | Frog
  | Fungus
  | Gamer
  | Gamma
  | Gargoyle
  | Germ
  | Giant
  | Giraffe
  | Gith
  | Glimmer
  | Gnoll
  | Gnome
  | Goat
  | Goblin
  | God
  | Golem
  | Gorgon
  | Gorilla
  | Gorn
  | Graveborn
  | Gremlin
  | Griffin
  | Guest
  | Hag
  | Halfling
  | Hamster
  | Harpy
  | Hawk
  | Hedgehog
  | Hellion
  | Hero
  | Hippo
  | Hippogriff
  | Hirogen
  | Homarid
  | Homunculus
  | Horror
  | Horse
  | Human
  | Hydra
  | Hyena
  | Illusion
  | Illyrian
  | Imp
  | Incarnation
  | Inhuman
  | Inkling
  | Inquisitor
  | Insect
  | Jackal
  | Jellyfish
  | JemHadar
  | Judge
  | Juggernaut
  | Kangaroo
  | Kavu
  | Kelpien
  | Killbot
  | Koala
  | Kirin
  | Kithkin
  | Klingon
  | Knight
  | Kobold
  | Kor
  | Kraken
  | Kree
  | Kwejian
  | Lanthanite
  | Llama
  | Lamia
  | Lammasu
  | Leech
  | Lemur
  | Leviathan
  | Lhurgoyf
  | Licid
  | Lizard
  | Lobster
  | Manticore
  | Masticore
  | Medusan
  | Melkotian
  | Mercenary
  | Merfolk
  | Metathran
  | Minion
  | Minotaur
  | Mite
  | Mole
  | Monger
  | Mongoose
  | Monk
  | Monkey
  | Moogle
  | Moonfolk
  | Mount
  | Mouse
  | Mutant
  | Myr
  | Mystic
  | Naga
  | Nakuhl
  | Nautilid
  | Nautilus
  | Necron
  | Nephilim
  | Nightmare
  | Nightstalker
  | Ninja
  | Noble
  | Noggle
  | Nomad
  | Nymph
  | Ocampa
  | Octopus
  | Officer
  | Ogre
  | Ooze
  | Orb
  | Orc
  | Orgg
  | Orion
  | Otter
  | Ouphe
  | Ox
  | Oyster
  | Pangolin
  | Peasant
  | Pegasus
  | Pentavite
  | Performer
  | Pest
  | Phelddagrif
  | Phoenix
  | Phyrexian
  | Pigeon
  | Pilot
  | Pincher
  | Pirate
  | Plant
  | Platypus
  | Pony
  | Porcupine
  | Possum
  | Praetor
  | Primarch
  | Prism
  | Processor
  | Q
  | Qu
  | Rabbit
  | Raccoon
  | Ranger
  | Rat
  | Rebel
  | Reflection
  | Rhino
  | Rigger
  | Robot
  | Rogue
  | Romulan
  | Sable
  | Salamander
  | Samurai
  | Sand
  | Saproling
  | Satyr
  | Scarecrow
  | Scientist
  | Scion
  | Scorpion
  | Scotsman
  | Scout
  | Sculpture
  | Seal
  | Serf
  | Serpent
  | Servo
  | Shade
  | Shaman
  | Shapeshifter
  | Shark
  | Sheep
  | Shrimp
  | Shiar
  | Siren
  | Skeleton
  | Skrull
  | Skunk
  | Slith
  | Sliver
  | Sloth
  | Slug
  | Snail
  | Snake
  | Soldier
  | Soltari
  | Sorcerer
  | Spawn
  | Specter
  | Spellshaper
  | Sphinx
  | Spider
  | Spike
  | Spirit
  | Splinter
  | Sponge
  | Spy
  | Squid
  | Squirrel
  | StainedGlass
  | Starfish
  | Surrakar
  | Survivor
  | Symbiote
  | Synth
  | Talaxian
  | Talosian
  | Tamarian
  | Tellarite
  | Tentacle
  | Tetravite
  | Thalakos
  | Tholian
  | Thopter
  | Thrull
  | Tiefling
  | TimeLord
  | Tosk
  | Toy
  | Tree
  | Treefolk
  | Tribble
  | Trill
  | Trilobite
  | Triskelavite
  | Troll
  | Turtle
  | Tyranid
  | Unicorn
  | Utrom
  | Vampire
  | Varmint
  | VauNAkat
  | Vedalken
  | Villain
  | Volver
  | Vorta
  | Vulcan
  | Wall
  | Walrus
  | Warlock
  | Warrior
  | Weasel
  | Weird
  | Werewolf
  | Whale
  | Windmill
  | Wizard
  | Wolf
  | Wolverine
  | Wombat
  | Worm
  | Wraith
  | Wurm
  | Xindi
  | Yeti
  | Zombie
  | Zubera
  | -- CR 205.3n, less Spacecraft, which is an artifact subtype above.
    TheAbyss
  | Alara
  | AlfavaMetraxis
  | Amonkhet
  | Amsterdam
  | AndrozaniMinor
  | Antausia
  | Apalapucia
  | Arcavios
  | Arkhos
  | Atlanta
  | Avishkar
  | Azgol
  | Belenon
  | BlindEternities
  | Bloomburrow
  | BolassMeditationRealm
  | Capenna
  | Chicago
  | CityInABottle
  | Clashablanca
  | Cridhe
  | TheDalekAsylum
  | Darillium
  | Dominaria
  | Duskmourn
  | Earth
  | Echoir
  | Eldraine
  | Equilor
  | Ergamon
  | Fabacin
  | Fiora
  | Gallifrey
  | Gargantikar
  | Gobakhan
  | Hell
  | HorseheadNebula
  | Ikoria
  | Innistrad
  | Iquatana
  | Ir
  | Ixalan
  | Kaldheim
  | Kamigawa
  | Kandoka
  | Karsus
  | Kephalai
  | Kinshala
  | Kolbahan
  | Kylem
  | Kyneth
  | LasVegas
  | TheLibrary
  | Lorwyn
  | Luvion
  | MagicCon
  | Mars
  | Mercadia
  | Mirrodin
  | Moag
  | Mongseng
  | Moon
  | Muraganda
  | Necros
  | NewCapenna
  | NewCoopenna
  | NewEarth
  | NewPhyrexia
  | NewYork
  | OutsideMuttersSpiral
  | Phyrexia
  | Pyrulea
  | Rabiah
  | Rath
  | Ravnica
  | Regatha
  | Schoolyard
  | SecretLair
  | Segovia
  | SerrasJacesRealm
  | SerrasRealm
  | Shadowmoor
  | Shandalar
  | Shenmeng
  | Skaro
  | SotheraSystem
  | Tarkir
  | Theros
  | ThunderJunction
  | Time
  | Trenzalore
  | Ulgrotha
  | UnknownPlanet
  | Valla
  | Vryn
  | Wildfire
  | Xerex
  | Zendikar
  | Zhalfir
  | -- CR 205.3p
    Undercity
  | -- CR 205.3q
    Siege
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | CR 205.3: a subtype's word as a type line prints it ("Urza's", "Time
-- Lord"), with Oracle's straight apostrophe for the CR's curly one
-- (Parun.SubtypeSpec).
subtypeWord :: Subtype -> Text.Text
subtypeWord subtype = case subtype of
  -- CR 205.3g: the artifact types.
  Attraction -> Text.pack "Attraction"
  Blood -> Text.pack "Blood"
  Bobblehead -> Text.pack "Bobblehead"
  Book -> Text.pack "Book"
  Clue -> Text.pack "Clue"
  Communicator -> Text.pack "Communicator"
  Contraption -> Text.pack "Contraption"
  Equipment -> Text.pack "Equipment"
  Food -> Text.pack "Food"
  Fortification -> Text.pack "Fortification"
  Gold -> Text.pack "Gold"
  Heartwood -> Text.pack "Heartwood"
  Incubator -> Text.pack "Incubator"
  Infinity -> Text.pack "Infinity"
  Junk -> Text.pack "Junk"
  Key -> Text.pack "Key"
  Lander -> Text.pack "Lander"
  Map -> Text.pack "Map"
  Mutagen -> Text.pack "Mutagen"
  Nail -> Text.pack "Nail"
  Note -> Text.pack "Note"
  Powerstone -> Text.pack "Powerstone"
  Scrap -> Text.pack "Scrap"
  Spacecraft -> Text.pack "Spacecraft"
  Stone -> Text.pack "Stone"
  Treasure -> Text.pack "Treasure"
  Vehicle -> Text.pack "Vehicle"
  Vibranium -> Text.pack "Vibranium"
  -- CR 205.3h: the enchantment types.
  Aura -> Text.pack "Aura"
  Background -> Text.pack "Background"
  Cartouche -> Text.pack "Cartouche"
  Case -> Text.pack "Case"
  Class -> Text.pack "Class"
  Curse -> Text.pack "Curse"
  Plan -> Text.pack "Plan"
  Role -> Text.pack "Role"
  Room -> Text.pack "Room"
  Rune -> Text.pack "Rune"
  Saga -> Text.pack "Saga"
  Shard -> Text.pack "Shard"
  Shrine -> Text.pack "Shrine"
  -- CR 205.3i: the land types.
  Cave -> Text.pack "Cave"
  Cloud -> Text.pack "Cloud"
  Desert -> Text.pack "Desert"
  Forest -> Text.pack "Forest"
  Gate -> Text.pack "Gate"
  Island -> Text.pack "Island"
  Lair -> Text.pack "Lair"
  Locus -> Text.pack "Locus"
  Mine -> Text.pack "Mine"
  Mountain -> Text.pack "Mountain"
  Omenpath -> Text.pack "Omenpath"
  Plains -> Text.pack "Plains"
  Planet -> Text.pack "Planet"
  PowerPlant -> Text.pack "Power-Plant"
  Sphere -> Text.pack "Sphere"
  Swamp -> Text.pack "Swamp"
  Tower -> Text.pack "Tower"
  Town -> Text.pack "Town"
  Ulamogs -> Text.pack "Ulamog's"
  Urzas -> Text.pack "Urza's"
  -- CR 205.3j: the planeswalker types.
  Ajani -> Text.pack "Ajani"
  Aminatou -> Text.pack "Aminatou"
  Angrath -> Text.pack "Angrath"
  Arlinn -> Text.pack "Arlinn"
  Arzakon -> Text.pack "Arzakon"
  Ashiok -> Text.pack "Ashiok"
  Bahamut -> Text.pack "Bahamut"
  Basri -> Text.pack "Basri"
  Bolas -> Text.pack "Bolas"
  Calix -> Text.pack "Calix"
  Chandra -> Text.pack "Chandra"
  Comet -> Text.pack "Comet"
  Dack -> Text.pack "Dack"
  Dakkon -> Text.pack "Dakkon"
  Daretti -> Text.pack "Daretti"
  Davriel -> Text.pack "Davriel"
  Deb -> Text.pack "Deb"
  Dellian -> Text.pack "Dellian"
  Dihada -> Text.pack "Dihada"
  Domri -> Text.pack "Domri"
  Dovin -> Text.pack "Dovin"
  DungeonType -> Text.pack "Dungeon"
  Duck -> Text.pack "Duck"
  Dyfed -> Text.pack "Dyfed"
  Ellywick -> Text.pack "Ellywick"
  Elminster -> Text.pack "Elminster"
  Elspeth -> Text.pack "Elspeth"
  Estrid -> Text.pack "Estrid"
  Feroz -> Text.pack "Feroz"
  Freyalise -> Text.pack "Freyalise"
  Garruk -> Text.pack "Garruk"
  Gideon -> Text.pack "Gideon"
  Greensleeves -> Text.pack "Greensleeves"
  Grist -> Text.pack "Grist"
  Guff -> Text.pack "Guff"
  Huatli -> Text.pack "Huatli"
  Inzerva -> Text.pack "Inzerva"
  Jace -> Text.pack "Jace"
  Jared -> Text.pack "Jared"
  Jaya -> Text.pack "Jaya"
  Jeska -> Text.pack "Jeska"
  Kaito -> Text.pack "Kaito"
  Karn -> Text.pack "Karn"
  Kasmina -> Text.pack "Kasmina"
  Kaya -> Text.pack "Kaya"
  Kiora -> Text.pack "Kiora"
  Koth -> Text.pack "Koth"
  Liliana -> Text.pack "Liliana"
  Lolth -> Text.pack "Lolth"
  Lukka -> Text.pack "Lukka"
  Luxior -> Text.pack "Luxior"
  Master -> Text.pack "Master"
  Minsc -> Text.pack "Minsc"
  Monopoly -> Text.pack "Monopoly"
  Mordenkainen -> Text.pack "Mordenkainen"
  Nahiri -> Text.pack "Nahiri"
  Narset -> Text.pack "Narset"
  Niko -> Text.pack "Niko"
  Nissa -> Text.pack "Nissa"
  Nixilis -> Text.pack "Nixilis"
  Oko -> Text.pack "Oko"
  Quintorius -> Text.pack "Quintorius"
  Ral -> Text.pack "Ral"
  Rowan -> Text.pack "Rowan"
  Saheeli -> Text.pack "Saheeli"
  Samut -> Text.pack "Samut"
  Sarkhan -> Text.pack "Sarkhan"
  Serra -> Text.pack "Serra"
  Sifa -> Text.pack "Sifa"
  Sivitri -> Text.pack "Sivitri"
  Sorin -> Text.pack "Sorin"
  Svega -> Text.pack "Svega"
  Szat -> Text.pack "Szat"
  Tamiyo -> Text.pack "Tamiyo"
  Tasha -> Text.pack "Tasha"
  Teferi -> Text.pack "Teferi"
  Teyo -> Text.pack "Teyo"
  Tezzeret -> Text.pack "Tezzeret"
  Thomil -> Text.pack "Thomil"
  Tibalt -> Text.pack "Tibalt"
  Tyvar -> Text.pack "Tyvar"
  Ugin -> Text.pack "Ugin"
  Urza -> Text.pack "Urza"
  Venser -> Text.pack "Venser"
  Vivien -> Text.pack "Vivien"
  Vraska -> Text.pack "Vraska"
  Vronos -> Text.pack "Vronos"
  Will -> Text.pack "Will"
  Windgrace -> Text.pack "Windgrace"
  Worzel -> Text.pack "Worzel"
  Wrenn -> Text.pack "Wrenn"
  Xenagos -> Text.pack "Xenagos"
  Yanggu -> Text.pack "Yanggu"
  Yanling -> Text.pack "Yanling"
  You -> Text.pack "You"
  Zariel -> Text.pack "Zariel"
  -- CR 205.3k: the spell types.
  Adventure -> Text.pack "Adventure"
  Arcane -> Text.pack "Arcane"
  Chorus -> Text.pack "Chorus"
  Gunk -> Text.pack "Gunk"
  Lesson -> Text.pack "Lesson"
  Omen -> Text.pack "Omen"
  Trap -> Text.pack "Trap"
  -- CR 205.3n: the planar types.
  TheAbyss -> Text.pack "The Abyss"
  Alara -> Text.pack "Alara"
  AlfavaMetraxis -> Text.pack "Alfava Metraxis"
  Amonkhet -> Text.pack "Amonkhet"
  Amsterdam -> Text.pack "Amsterdam"
  AndrozaniMinor -> Text.pack "Androzani Minor"
  Antausia -> Text.pack "Antausia"
  Apalapucia -> Text.pack "Apalapucia"
  Arcavios -> Text.pack "Arcavios"
  Arkhos -> Text.pack "Arkhos"
  Atlanta -> Text.pack "Atlanta"
  Avishkar -> Text.pack "Avishkar"
  Azgol -> Text.pack "Azgol"
  Belenon -> Text.pack "Belenon"
  BlindEternities -> Text.pack "Blind Eternities"
  Bloomburrow -> Text.pack "Bloomburrow"
  BolassMeditationRealm -> Text.pack "Bolas's Meditation Realm"
  Capenna -> Text.pack "Capenna"
  Chicago -> Text.pack "Chicago"
  CityInABottle -> Text.pack "City in a Bottle"
  Clashablanca -> Text.pack "Clashablanca"
  Cridhe -> Text.pack "Cridhe"
  TheDalekAsylum -> Text.pack "The Dalek Asylum"
  Darillium -> Text.pack "Darillium"
  Dominaria -> Text.pack "Dominaria"
  Duskmourn -> Text.pack "Duskmourn"
  Earth -> Text.pack "Earth"
  Echoir -> Text.pack "Echoir"
  Eldraine -> Text.pack "Eldraine"
  Equilor -> Text.pack "Equilor"
  Ergamon -> Text.pack "Ergamon"
  Fabacin -> Text.pack "Fabacin"
  Fiora -> Text.pack "Fiora"
  Gallifrey -> Text.pack "Gallifrey"
  Gargantikar -> Text.pack "Gargantikar"
  Gobakhan -> Text.pack "Gobakhan"
  Hell -> Text.pack "Hell"
  HorseheadNebula -> Text.pack "Horsehead Nebula"
  Ikoria -> Text.pack "Ikoria"
  Innistrad -> Text.pack "Innistrad"
  Iquatana -> Text.pack "Iquatana"
  Ir -> Text.pack "Ir"
  Ixalan -> Text.pack "Ixalan"
  Kaldheim -> Text.pack "Kaldheim"
  Kamigawa -> Text.pack "Kamigawa"
  Kandoka -> Text.pack "Kandoka"
  Karsus -> Text.pack "Karsus"
  Kephalai -> Text.pack "Kephalai"
  Kinshala -> Text.pack "Kinshala"
  Kolbahan -> Text.pack "Kolbahan"
  Kylem -> Text.pack "Kylem"
  Kyneth -> Text.pack "Kyneth"
  TheLibrary -> Text.pack "The Library"
  Lorwyn -> Text.pack "Lorwyn"
  Luvion -> Text.pack "Luvion"
  MagicCon -> Text.pack "MagicCon"
  Mars -> Text.pack "Mars"
  Mercadia -> Text.pack "Mercadia"
  Mirrodin -> Text.pack "Mirrodin"
  Moag -> Text.pack "Moag"
  Mongseng -> Text.pack "Mongseng"
  Moon -> Text.pack "Moon"
  Muraganda -> Text.pack "Muraganda"
  Necros -> Text.pack "Necros"
  NewCapenna -> Text.pack "New Capenna"
  NewCoopenna -> Text.pack "New Coopenna"
  NewEarth -> Text.pack "New Earth"
  NewPhyrexia -> Text.pack "New Phyrexia"
  NewYork -> Text.pack "New York"
  OutsideMuttersSpiral -> Text.pack "Outside Mutter's Spiral"
  Phyrexia -> Text.pack "Phyrexia"
  Pyrulea -> Text.pack "Pyrulea"
  Rabiah -> Text.pack "Rabiah"
  Rath -> Text.pack "Rath"
  Ravnica -> Text.pack "Ravnica"
  Regatha -> Text.pack "Regatha"
  Schoolyard -> Text.pack "Schoolyard"
  SecretLair -> Text.pack "Secret Lair"
  Segovia -> Text.pack "Segovia"
  SerrasJacesRealm -> Text.pack "Serra's Jace's Realm"
  SerrasRealm -> Text.pack "Serra's Realm"
  Shadowmoor -> Text.pack "Shadowmoor"
  Shandalar -> Text.pack "Shandalar"
  Shenmeng -> Text.pack "Shenmeng"
  Skaro -> Text.pack "Skaro"
  -- Spacecraft is listed above.
  SotheraSystem -> Text.pack "Sothera System"
  Tarkir -> Text.pack "Tarkir"
  Theros -> Text.pack "Theros"
  ThunderJunction -> Text.pack "Thunder Junction"
  Time -> Text.pack "Time"
  Trenzalore -> Text.pack "Trenzalore"
  Ulgrotha -> Text.pack "Ulgrotha"
  UnknownPlanet -> Text.pack "Unknown Planet"
  -- Printed on Mojave Desert, an un-plane, and in no CR 205.3 list.
  LasVegas -> Text.pack "Las Vegas"
  Valla -> Text.pack "Valla"
  Vryn -> Text.pack "Vryn"
  Wildfire -> Text.pack "Wildfire"
  Xerex -> Text.pack "Xerex"
  Zendikar -> Text.pack "Zendikar"
  Zhalfir -> Text.pack "Zhalfir"
  -- CR 205.3p: the dungeon types.
  Undercity -> Text.pack "Undercity"
  -- CR 205.3q: the battle types.
  Siege -> Text.pack "Siege"
  -- CR 205.3m: the creature types, each spelled by creatureTypeWord; no
  -- constructor reaches the show.
  _ -> Maybe.fromMaybe (Text.pack (show subtype)) (creatureTypeWord subtype)

-- | CR 205.3m: each creature type's printed word, which a token's name needs
-- (CR 612.2a), and Nothing for any other subtype.
-- Parun.Engine.Subtype.isCreatureType reads this, so an arm here makes a
-- creature type.
creatureTypeWord :: Subtype -> Maybe Text.Text
creatureTypeWord subtype = case subtype of
  Advisor -> Just (Text.pack "Advisor")
  Aenar -> Just (Text.pack "Aenar")
  Aetherborn -> Just (Text.pack "Aetherborn")
  Alicorn -> Just (Text.pack "Alicorn")
  Alien -> Just (Text.pack "Alien")
  Ally -> Just (Text.pack "Ally")
  Andorian -> Just (Text.pack "Andorian")
  Android -> Just (Text.pack "Android")
  Angel -> Just (Text.pack "Angel")
  Antelope -> Just (Text.pack "Antelope")
  Ape -> Just (Text.pack "Ape")
  Archer -> Just (Text.pack "Archer")
  Archon -> Just (Text.pack "Archon")
  Armadillo -> Just (Text.pack "Armadillo")
  Armored -> Just (Text.pack "Armored")
  Army -> Just (Text.pack "Army")
  Artificer -> Just (Text.pack "Artificer")
  Artist -> Just (Text.pack "Artist")
  Assassin -> Just (Text.pack "Assassin")
  AssemblyWorker -> Just (Text.pack "Assembly-Worker")
  Astartes -> Just (Text.pack "Astartes")
  Athlete -> Just (Text.pack "Athlete")
  Atog -> Just (Text.pack "Atog")
  Attendee -> Just (Text.pack "Attendee")
  Aurochs -> Just (Text.pack "Aurochs")
  Autobot -> Just (Text.pack "Autobot")
  Avatar -> Just (Text.pack "Avatar")
  Azra -> Just (Text.pack "Azra")
  Badger -> Just (Text.pack "Badger")
  Bajoran -> Just (Text.pack "Bajoran")
  Balloon -> Just (Text.pack "Balloon")
  Barbarian -> Just (Text.pack "Barbarian")
  Bard -> Just (Text.pack "Bard")
  Basilisk -> Just (Text.pack "Basilisk")
  Bat -> Just (Text.pack "Bat")
  Bear -> Just (Text.pack "Bear")
  Beast -> Just (Text.pack "Beast")
  Beaver -> Just (Text.pack "Beaver")
  Beeble -> Just (Text.pack "Beeble")
  Beholder -> Just (Text.pack "Beholder")
  Berserker -> Just (Text.pack "Berserker")
  Betazoid -> Just (Text.pack "Betazoid")
  Bird -> Just (Text.pack "Bird")
  Bison -> Just (Text.pack "Bison")
  Blinkmoth -> Just (Text.pack "Blinkmoth")
  Boar -> Just (Text.pack "Boar")
  Bolian -> Just (Text.pack "Bolian")
  Borg -> Just (Text.pack "Borg")
  Brainiac -> Just (Text.pack "Brainiac")
  Brikar -> Just (Text.pack "Brikar")
  Bringer -> Just (Text.pack "Bringer")
  Brushwagg -> Just (Text.pack "Brushwagg")
  Caitian -> Just (Text.pack "Caitian")
  Camarid -> Just (Text.pack "Camarid")
  Camel -> Just (Text.pack "Camel")
  Capybara -> Just (Text.pack "Capybara")
  Cardassian -> Just (Text.pack "Cardassian")
  Caribou -> Just (Text.pack "Caribou")
  Carrier -> Just (Text.pack "Carrier")
  Cat -> Just (Text.pack "Cat")
  Centaur -> Just (Text.pack "Centaur")
  Cephalid -> Just (Text.pack "Cephalid")
  Chef -> Just (Text.pack "Chef")
  Chicken -> Just (Text.pack "Chicken")
  Child -> Just (Text.pack "Child")
  Chimera -> Just (Text.pack "Chimera")
  Citizen -> Just (Text.pack "Citizen")
  Clamfolk -> Just (Text.pack "Clamfolk")
  Cleric -> Just (Text.pack "Cleric")
  Clown -> Just (Text.pack "Clown")
  Cockatrice -> Just (Text.pack "Cockatrice")
  Construct -> Just (Text.pack "Construct")
  Cow -> Just (Text.pack "Cow")
  Critter -> Just (Text.pack "Critter")
  Coward -> Just (Text.pack "Coward")
  Coyote -> Just (Text.pack "Coyote")
  Crab -> Just (Text.pack "Crab")
  Crocodile -> Just (Text.pack "Crocodile")
  Ctan -> Just (Text.pack "C'tan")
  Custodes -> Just (Text.pack "Custodes")
  Cyberman -> Just (Text.pack "Cyberman")
  Cyborg -> Just (Text.pack "Cyborg")
  Cyclops -> Just (Text.pack "Cyclops")
  Dalek -> Just (Text.pack "Dalek")
  Dauthi -> Just (Text.pack "Dauthi")
  Demigod -> Just (Text.pack "Demigod")
  Demon -> Just (Text.pack "Demon")
  Denobulan -> Just (Text.pack "Denobulan")
  Deserter -> Just (Text.pack "Deserter")
  Detective -> Just (Text.pack "Detective")
  Devil -> Just (Text.pack "Devil")
  Die -> Just (Text.pack "Die")
  Dinosaur -> Just (Text.pack "Dinosaur")
  Djinn -> Just (Text.pack "Djinn")
  Doctor -> Just (Text.pack "Doctor")
  Dog -> Just (Text.pack "Dog")
  Donkey -> Just (Text.pack "Donkey")
  Dragon -> Just (Text.pack "Dragon")
  Drake -> Just (Text.pack "Drake")
  Dreadnought -> Just (Text.pack "Dreadnought")
  Drix -> Just (Text.pack "Drix")
  Drone -> Just (Text.pack "Drone")
  Druid -> Just (Text.pack "Druid")
  Dryad -> Just (Text.pack "Dryad")
  Dwarf -> Just (Text.pack "Dwarf")
  Echidna -> Just (Text.pack "Echidna")
  Edosian -> Just (Text.pack "Edosian")
  Efreet -> Just (Text.pack "Efreet")
  Egg -> Just (Text.pack "Egg")
  ElAurian -> Just (Text.pack "El-Aurian")
  Elder -> Just (Text.pack "Elder")
  Eldrazi -> Just (Text.pack "Eldrazi")
  Elemental -> Just (Text.pack "Elemental")
  Elephant -> Just (Text.pack "Elephant")
  Elf -> Just (Text.pack "Elf")
  Elk -> Just (Text.pack "Elk")
  Elves -> Just (Text.pack "Elves")
  Employee -> Just (Text.pack "Employee")
  Eternal -> Just (Text.pack "Eternal")
  Excalbian -> Just (Text.pack "Excalbian")
  Eye -> Just (Text.pack "Eye")
  Faerie -> Just (Text.pack "Faerie")
  Fan -> Just (Text.pack "Fan")
  Ferengi -> Just (Text.pack "Ferengi")
  Ferret -> Just (Text.pack "Ferret")
  Fighter -> Just (Text.pack "Fighter")
  Fish -> Just (Text.pack "Fish")
  Flagbearer -> Just (Text.pack "Flagbearer")
  Fox -> Just (Text.pack "Fox")
  Fractal -> Just (Text.pack "Fractal")
  Frog -> Just (Text.pack "Frog")
  Fungus -> Just (Text.pack "Fungus")
  Gamer -> Just (Text.pack "Gamer")
  Gamma -> Just (Text.pack "Gamma")
  Gargoyle -> Just (Text.pack "Gargoyle")
  Germ -> Just (Text.pack "Germ")
  Giant -> Just (Text.pack "Giant")
  Giraffe -> Just (Text.pack "Giraffe")
  Gith -> Just (Text.pack "Gith")
  Glimmer -> Just (Text.pack "Glimmer")
  Gnoll -> Just (Text.pack "Gnoll")
  Gnome -> Just (Text.pack "Gnome")
  Goat -> Just (Text.pack "Goat")
  Goblin -> Just (Text.pack "Goblin")
  God -> Just (Text.pack "God")
  Golem -> Just (Text.pack "Golem")
  Gorgon -> Just (Text.pack "Gorgon")
  Gorilla -> Just (Text.pack "Gorilla")
  Gorn -> Just (Text.pack "Gorn")
  Graveborn -> Just (Text.pack "Graveborn")
  Gremlin -> Just (Text.pack "Gremlin")
  Griffin -> Just (Text.pack "Griffin")
  Guest -> Just (Text.pack "Guest")
  Hag -> Just (Text.pack "Hag")
  Halfling -> Just (Text.pack "Halfling")
  Hamster -> Just (Text.pack "Hamster")
  Harpy -> Just (Text.pack "Harpy")
  Hawk -> Just (Text.pack "Hawk")
  Hedgehog -> Just (Text.pack "Hedgehog")
  Hellion -> Just (Text.pack "Hellion")
  Hero -> Just (Text.pack "Hero")
  Hippo -> Just (Text.pack "Hippo")
  Hippogriff -> Just (Text.pack "Hippogriff")
  Hirogen -> Just (Text.pack "Hirogen")
  Homarid -> Just (Text.pack "Homarid")
  Homunculus -> Just (Text.pack "Homunculus")
  Horror -> Just (Text.pack "Horror")
  Horse -> Just (Text.pack "Horse")
  Human -> Just (Text.pack "Human")
  Hydra -> Just (Text.pack "Hydra")
  Hyena -> Just (Text.pack "Hyena")
  Illusion -> Just (Text.pack "Illusion")
  Illyrian -> Just (Text.pack "Illyrian")
  Imp -> Just (Text.pack "Imp")
  Incarnation -> Just (Text.pack "Incarnation")
  Inhuman -> Just (Text.pack "Inhuman")
  Inkling -> Just (Text.pack "Inkling")
  Inquisitor -> Just (Text.pack "Inquisitor")
  Insect -> Just (Text.pack "Insect")
  Jackal -> Just (Text.pack "Jackal")
  Jellyfish -> Just (Text.pack "Jellyfish")
  JemHadar -> Just (Text.pack "Jem'Hadar")
  Judge -> Just (Text.pack "Judge")
  Juggernaut -> Just (Text.pack "Juggernaut")
  Kangaroo -> Just (Text.pack "Kangaroo")
  Kavu -> Just (Text.pack "Kavu")
  Kelpien -> Just (Text.pack "Kelpien")
  Killbot -> Just (Text.pack "Killbot")
  Koala -> Just (Text.pack "Koala")
  Kirin -> Just (Text.pack "Kirin")
  Kithkin -> Just (Text.pack "Kithkin")
  Klingon -> Just (Text.pack "Klingon")
  Knight -> Just (Text.pack "Knight")
  Kobold -> Just (Text.pack "Kobold")
  Kor -> Just (Text.pack "Kor")
  Kraken -> Just (Text.pack "Kraken")
  Kree -> Just (Text.pack "Kree")
  Kwejian -> Just (Text.pack "Kwejian")
  Lanthanite -> Just (Text.pack "Lanthanite")
  Llama -> Just (Text.pack "Llama")
  Lamia -> Just (Text.pack "Lamia")
  Lammasu -> Just (Text.pack "Lammasu")
  Leech -> Just (Text.pack "Leech")
  Lemur -> Just (Text.pack "Lemur")
  Leviathan -> Just (Text.pack "Leviathan")
  Lhurgoyf -> Just (Text.pack "Lhurgoyf")
  Licid -> Just (Text.pack "Licid")
  Lizard -> Just (Text.pack "Lizard")
  Lobster -> Just (Text.pack "Lobster")
  Manticore -> Just (Text.pack "Manticore")
  Masticore -> Just (Text.pack "Masticore")
  Medusan -> Just (Text.pack "Medusan")
  Melkotian -> Just (Text.pack "Melkotian")
  Mercenary -> Just (Text.pack "Mercenary")
  Merfolk -> Just (Text.pack "Merfolk")
  Metathran -> Just (Text.pack "Metathran")
  Minion -> Just (Text.pack "Minion")
  Minotaur -> Just (Text.pack "Minotaur")
  Mite -> Just (Text.pack "Mite")
  Mole -> Just (Text.pack "Mole")
  Monger -> Just (Text.pack "Monger")
  Mongoose -> Just (Text.pack "Mongoose")
  Monk -> Just (Text.pack "Monk")
  Monkey -> Just (Text.pack "Monkey")
  Moogle -> Just (Text.pack "Moogle")
  Moonfolk -> Just (Text.pack "Moonfolk")
  Mount -> Just (Text.pack "Mount")
  Mouse -> Just (Text.pack "Mouse")
  Mutant -> Just (Text.pack "Mutant")
  Myr -> Just (Text.pack "Myr")
  Mystic -> Just (Text.pack "Mystic")
  Naga -> Just (Text.pack "Naga")
  Nakuhl -> Just (Text.pack "Na'kuhl")
  Nautilid -> Just (Text.pack "Nautilid")
  Nautilus -> Just (Text.pack "Nautilus")
  Necron -> Just (Text.pack "Necron")
  Nephilim -> Just (Text.pack "Nephilim")
  Nightmare -> Just (Text.pack "Nightmare")
  Nightstalker -> Just (Text.pack "Nightstalker")
  Ninja -> Just (Text.pack "Ninja")
  Noble -> Just (Text.pack "Noble")
  Noggle -> Just (Text.pack "Noggle")
  Nomad -> Just (Text.pack "Nomad")
  Nymph -> Just (Text.pack "Nymph")
  Ocampa -> Just (Text.pack "Ocampa")
  Octopus -> Just (Text.pack "Octopus")
  Officer -> Just (Text.pack "Officer")
  Ogre -> Just (Text.pack "Ogre")
  Ooze -> Just (Text.pack "Ooze")
  Orb -> Just (Text.pack "Orb")
  Orc -> Just (Text.pack "Orc")
  Orgg -> Just (Text.pack "Orgg")
  Orion -> Just (Text.pack "Orion")
  Otter -> Just (Text.pack "Otter")
  Ouphe -> Just (Text.pack "Ouphe")
  Ox -> Just (Text.pack "Ox")
  Oyster -> Just (Text.pack "Oyster")
  Pangolin -> Just (Text.pack "Pangolin")
  Peasant -> Just (Text.pack "Peasant")
  Pegasus -> Just (Text.pack "Pegasus")
  Pentavite -> Just (Text.pack "Pentavite")
  Performer -> Just (Text.pack "Performer")
  Pest -> Just (Text.pack "Pest")
  Phelddagrif -> Just (Text.pack "Phelddagrif")
  Phoenix -> Just (Text.pack "Phoenix")
  Phyrexian -> Just (Text.pack "Phyrexian")
  Pigeon -> Just (Text.pack "Pigeon")
  Pilot -> Just (Text.pack "Pilot")
  Pincher -> Just (Text.pack "Pincher")
  Pirate -> Just (Text.pack "Pirate")
  Plant -> Just (Text.pack "Plant")
  Platypus -> Just (Text.pack "Platypus")
  Pony -> Just (Text.pack "Pony")
  Porcupine -> Just (Text.pack "Porcupine")
  Possum -> Just (Text.pack "Possum")
  Praetor -> Just (Text.pack "Praetor")
  Primarch -> Just (Text.pack "Primarch")
  Prism -> Just (Text.pack "Prism")
  Processor -> Just (Text.pack "Processor")
  Q -> Just (Text.pack "Q")
  Qu -> Just (Text.pack "Qu")
  Rabbit -> Just (Text.pack "Rabbit")
  Raccoon -> Just (Text.pack "Raccoon")
  Ranger -> Just (Text.pack "Ranger")
  Rat -> Just (Text.pack "Rat")
  Rebel -> Just (Text.pack "Rebel")
  Reflection -> Just (Text.pack "Reflection")
  Rhino -> Just (Text.pack "Rhino")
  Rigger -> Just (Text.pack "Rigger")
  Robot -> Just (Text.pack "Robot")
  Rogue -> Just (Text.pack "Rogue")
  Romulan -> Just (Text.pack "Romulan")
  Sable -> Just (Text.pack "Sable")
  Salamander -> Just (Text.pack "Salamander")
  Samurai -> Just (Text.pack "Samurai")
  Sand -> Just (Text.pack "Sand")
  Saproling -> Just (Text.pack "Saproling")
  Satyr -> Just (Text.pack "Satyr")
  Scarecrow -> Just (Text.pack "Scarecrow")
  Scientist -> Just (Text.pack "Scientist")
  Scion -> Just (Text.pack "Scion")
  Scorpion -> Just (Text.pack "Scorpion")
  Scotsman -> Just (Text.pack "Scotsman")
  Scout -> Just (Text.pack "Scout")
  Sculpture -> Just (Text.pack "Sculpture")
  Seal -> Just (Text.pack "Seal")
  Serf -> Just (Text.pack "Serf")
  Serpent -> Just (Text.pack "Serpent")
  Servo -> Just (Text.pack "Servo")
  Shade -> Just (Text.pack "Shade")
  Shaman -> Just (Text.pack "Shaman")
  Shapeshifter -> Just (Text.pack "Shapeshifter")
  Shark -> Just (Text.pack "Shark")
  Sheep -> Just (Text.pack "Sheep")
  Shrimp -> Just (Text.pack "Shrimp")
  Shiar -> Just (Text.pack "Shi'ar")
  Siren -> Just (Text.pack "Siren")
  Skeleton -> Just (Text.pack "Skeleton")
  Skrull -> Just (Text.pack "Skrull")
  Skunk -> Just (Text.pack "Skunk")
  Slith -> Just (Text.pack "Slith")
  Sliver -> Just (Text.pack "Sliver")
  Sloth -> Just (Text.pack "Sloth")
  Slug -> Just (Text.pack "Slug")
  Snail -> Just (Text.pack "Snail")
  Snake -> Just (Text.pack "Snake")
  Soldier -> Just (Text.pack "Soldier")
  Soltari -> Just (Text.pack "Soltari")
  Sorcerer -> Just (Text.pack "Sorcerer")
  Spawn -> Just (Text.pack "Spawn")
  Specter -> Just (Text.pack "Specter")
  Spellshaper -> Just (Text.pack "Spellshaper")
  Sphinx -> Just (Text.pack "Sphinx")
  Spider -> Just (Text.pack "Spider")
  Spike -> Just (Text.pack "Spike")
  Spirit -> Just (Text.pack "Spirit")
  Splinter -> Just (Text.pack "Splinter")
  Sponge -> Just (Text.pack "Sponge")
  Spy -> Just (Text.pack "Spy")
  Squid -> Just (Text.pack "Squid")
  Squirrel -> Just (Text.pack "Squirrel")
  StainedGlass -> Just (Text.pack "Stained Glass")
  Starfish -> Just (Text.pack "Starfish")
  Surrakar -> Just (Text.pack "Surrakar")
  Survivor -> Just (Text.pack "Survivor")
  Symbiote -> Just (Text.pack "Symbiote")
  Synth -> Just (Text.pack "Synth")
  Talaxian -> Just (Text.pack "Talaxian")
  Talosian -> Just (Text.pack "Talosian")
  Tamarian -> Just (Text.pack "Tamarian")
  Tellarite -> Just (Text.pack "Tellarite")
  Tentacle -> Just (Text.pack "Tentacle")
  Tetravite -> Just (Text.pack "Tetravite")
  Thalakos -> Just (Text.pack "Thalakos")
  Tholian -> Just (Text.pack "Tholian")
  Thopter -> Just (Text.pack "Thopter")
  Thrull -> Just (Text.pack "Thrull")
  Tiefling -> Just (Text.pack "Tiefling")
  TimeLord -> Just (Text.pack "Time Lord")
  Tosk -> Just (Text.pack "Tosk")
  Toy -> Just (Text.pack "Toy")
  Tree -> Just (Text.pack "Tree")
  Treefolk -> Just (Text.pack "Treefolk")
  Tribble -> Just (Text.pack "Tribble")
  Trill -> Just (Text.pack "Trill")
  Trilobite -> Just (Text.pack "Trilobite")
  Triskelavite -> Just (Text.pack "Triskelavite")
  Troll -> Just (Text.pack "Troll")
  Turtle -> Just (Text.pack "Turtle")
  Tyranid -> Just (Text.pack "Tyranid")
  Unicorn -> Just (Text.pack "Unicorn")
  Utrom -> Just (Text.pack "Utrom")
  Vampire -> Just (Text.pack "Vampire")
  Varmint -> Just (Text.pack "Varmint")
  VauNAkat -> Just (Text.pack "Vau-N'Akat")
  Vedalken -> Just (Text.pack "Vedalken")
  Villain -> Just (Text.pack "Villain")
  Volver -> Just (Text.pack "Volver")
  Vorta -> Just (Text.pack "Vorta")
  Vulcan -> Just (Text.pack "Vulcan")
  Wall -> Just (Text.pack "Wall")
  Walrus -> Just (Text.pack "Walrus")
  Warlock -> Just (Text.pack "Warlock")
  Warrior -> Just (Text.pack "Warrior")
  Weasel -> Just (Text.pack "Weasel")
  Weird -> Just (Text.pack "Weird")
  Werewolf -> Just (Text.pack "Werewolf")
  Whale -> Just (Text.pack "Whale")
  Windmill -> Just (Text.pack "Windmill")
  Wizard -> Just (Text.pack "Wizard")
  Wolf -> Just (Text.pack "Wolf")
  Wolverine -> Just (Text.pack "Wolverine")
  Wombat -> Just (Text.pack "Wombat")
  Worm -> Just (Text.pack "Worm")
  Wraith -> Just (Text.pack "Wraith")
  Wurm -> Just (Text.pack "Wurm")
  Xindi -> Just (Text.pack "Xindi")
  Yeti -> Just (Text.pack "Yeti")
  Zombie -> Just (Text.pack "Zombie")
  Zubera -> Just (Text.pack "Zubera")
  _ -> Nothing
