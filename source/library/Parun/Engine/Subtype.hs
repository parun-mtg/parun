{-# LANGUAGE Safe #-}

-- CR 205.3's disjoint subtype families over Parun.Types.Subtype. The printed
-- words are Parun.Types.Subtype's, where the oracle library reaches them too.
-- The rulebook owns these lists outright (CR 205.3i, 205.3m), so casing on a
-- Subtype here is the same kind of act as casing on a Phase -- it is a
-- subtype's IDENTITY, never an effect's.
module Parun.Engine.Subtype where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

-- | CR 305.6: the mana this basic land type's intrinsic ability adds, or Nothing
-- for every other subtype. Here rather than in Parun.Engine.Mana because
-- Parun.Engine.Projection.View needs it too, and Mana imports Projection.
subtypeMana :: Subtype.Subtype -> Maybe ManaType.ManaType
subtypeMana subtype = case subtype of
  Subtype.Mountain -> Just (ManaType.Colored Color.Red)
  Subtype.Swamp -> Just (ManaType.Colored Color.Black)
  Subtype.Forest -> Just (ManaType.Colored Color.Green)
  Subtype.Island -> Just (ManaType.Colored Color.Blue)
  Subtype.Plains -> Just (ManaType.Colored Color.White)
  _ -> Nothing

-- | CR 305.6 / 602.1: the mana each intrinsic "{T}: Add [mana symbol]" ability of
-- an object with these card types and these subtypes adds, one entry per
-- ability in ascending order.
--
-- The PRINTED question, asked by Parun.Engine.Projection.View's viewOfCard,
-- which has no layer 6 to consult. Every projected reader goes through
-- intrinsicManaOf below (Parun.ProjectionSpec's "CR 305.6 / 602.1 a Mountain
-- has an activated ability in every view builder").
intrinsicMana :: Set.Set CardType.CardType -> Set.Set Subtype.Subtype -> [ManaType.ManaType]
intrinsicMana cardTypes subtypes =
  if Set.member CardType.Land cardTypes
    then Maybe.mapMaybe subtypeMana (Set.toAscList subtypes)
    else []

-- | The same CR 305.6 question asked of a PROJECTED object: CR 613.1f's layer-6
-- "loses all abilities" takes this ability with the printed ones. Every
-- projected view reads it here, so that Filter.HasActivatedAbility and the mana
-- route cannot disagree about one object. CR 305.7's layer-4 strip needs no
-- clause: it rewrites `subtypes`.
intrinsicManaOf :: PC.ProjectedCharacteristics -> [ManaType.ManaType]
intrinsicManaOf pc =
  if Set.member AbilityKind.ManaAbility (PC.lostAbilities pc)
    then []
    else intrinsicMana (PC.cardTypes pc) (PC.subtypes pc)

-- | CR 205.3a: the subtypes `pc` gives an object, those its copiable type line
-- prints first (PC.printedSubtypes), as printed, then the rest ascending.
inPrintedOrder :: PC.ProjectedCharacteristics -> [Subtype.Subtype]
inPrintedOrder pc = filter (\x -> Set.member x (PC.subtypes pc)) (PC.printedSubtypes pc) <> Set.toAscList (Set.difference (PC.subtypes pc) (Set.fromList (PC.printedSubtypes pc)))

-- | CR 205.3i / 305.6, off `subtypeMana`, so the list exists once.
isBasicLandType :: Subtype.Subtype -> Bool
isBasicLandType = Maybe.isJust . subtypeMana

-- | CR 205.3j: read off correlatedCardTypes below, so the list exists once.
isPlaneswalkerType :: Subtype.Subtype -> Bool
isPlaneswalkerType = Set.member CardType.Planeswalker . correlatedCardTypes

inFamily :: SubtypeFamily.SubtypeFamily -> Subtype.Subtype -> Bool
inFamily family = case family of
  SubtypeFamily.BasicLandType -> isBasicLandType
  SubtypeFamily.LandType -> isLandType
  SubtypeFamily.NonbasicLandType -> \subtype -> isLandType subtype && not (isBasicLandType subtype)
  SubtypeFamily.CreatureType -> isCreatureType
  SubtypeFamily.PlaneswalkerType -> isPlaneswalkerType

-- | CR 205.3: is this subtype one a Prompt.ChooseSubtype offers: the listed
-- ones where the card lists them (Eclipsed Realms), else all of the family
-- that some CR 205.3 list names.
offered :: SubtypeFamily.SubtypeFamily -> Maybe (NonEmpty.NonEmpty Subtype.Subtype) -> Subtype.Subtype -> Bool
offered family = maybe (\subtype -> inFamily family subtype && inRules subtype) (flip Foldable.elem)

-- | Printed on an un-card, a playtest card or a digital card, in no CR 205.3
-- list. An object printed with one keeps it, but no enumeration of a family
-- reaches it.
printedOnly :: Set.Set Subtype.Subtype
printedOnly =
  Set.fromList
    [ Subtype.Alicorn, -- Princess Twilight Sparkle
      Subtype.Armored, -- Bolshack Dragon
      Subtype.Artist, -- The Magical City, New
      Subtype.Athlete, -- Jeskai Baller
      Subtype.Attendee, -- Svega, the Unconventional
      Subtype.Autobot, -- Optimus Prime, Inspiring Leader
      Subtype.Brainiac, -- Painiac
      Subtype.Cephalid, -- Khod, Etlan Shiis Envoy
      Subtype.Chef, -- The Master of Cuisine
      Subtype.Chicken, -- Robot Chicken
      Subtype.Chorus, -- Ribald Shanty
      Subtype.Clamfolk, -- Clam-I-Am
      Subtype.Cloud, -- Barry's Land
      Subtype.Cow, -- Krazy Kow
      Subtype.Critter, -- Critter, Behind the Camera
      Subtype.Cyborg, -- Rules Lawyer
      Subtype.Deb, -- Deb Thomas
      Subtype.Die, -- Pippa, Duchess of Dice's token
      Subtype.Donkey, -- Grek the Ogre's token
      Subtype.DungeonType, -- Dungeon Master
      Subtype.Duck, -- Personal Decoy
      Subtype.Elves, -- Elvish Impersonators
      Subtype.Fan, -- The Sphere's token
      Subtype.Fighter, -- Dungeon Master's token
      Subtype.Gorilla, -- Gorilla Tactics' token
      Subtype.Gunk, -- Fludge, Gunk Guardian's card
      Subtype.Hawk, -- The Cobra King
      Subtype.Inzerva, -- Inzerva, Master of Insights
      Subtype.Judge, -- The Wise Sable
      Subtype.Key, -- Corrupted Key
      Subtype.Killbot, -- Curious Killbot
      Subtype.Koala, -- Drop Bear
      Subtype.Luxior, -- Luxior, Ignited
      Subtype.Master, -- Dungeon Master
      Subtype.Monopoly, -- Mr. Monopoly, On the Go
      Subtype.Naga, -- Hish of the Snake Cult's text
      Subtype.Nail, -- The Countess of Counterspells' token
      Subtype.Nautilid, -- Khod, Etlan Shiis Envoy
      Subtype.Note, -- Saheeli, Poet's Muse's token
      Subtype.Omenpath, -- Omenpath to Naya
      Subtype.Pigeon, -- New Coopenna
      Subtype.Pony, -- Princess Twilight Sparkle
      Subtype.Scrap, -- The Crafter's token
      Subtype.Scotsman, -- The Urza Finder
      Subtype.Shrimp, -- Auspicious Aquarium's list
      Subtype.StainedGlass, -- Sagrada Familiar's token
      Subtype.Svega, -- Svega, the Unconventional
      Subtype.Tree, -- Maître Tree
      Subtype.Ulamogs, -- Processing Plant
      Subtype.Windmill, -- Windmill Slam's token
      Subtype.You, -- Liliana's Undead Minion
      -- The planar types (Mojave Desert).
      Subtype.Amsterdam,
      Subtype.Atlanta,
      Subtype.BlindEternities,
      Subtype.Bloomburrow,
      Subtype.Chicago,
      Subtype.CityInABottle,
      Subtype.Clashablanca,
      Subtype.Duskmourn,
      Subtype.Hell,
      Subtype.LasVegas,
      Subtype.MagicCon,
      Subtype.NewCapenna,
      Subtype.NewCoopenna,
      Subtype.NewYork,
      Subtype.Schoolyard,
      Subtype.SecretLair,
      Subtype.SerrasJacesRealm,
      Subtype.SotheraSystem,
      Subtype.ThunderJunction
    ]

inRules :: Subtype.Subtype -> Bool
inRules x = Set.notMember x printedOnly

everyInRules :: [Subtype.Subtype]
everyInRules = filter inRules [minBound ..]

-- | CR 205.3i
isLandType :: Subtype.Subtype -> Bool
isLandType subtype = case subtype of
  Subtype.Cave -> True
  Subtype.Cloud -> True
  Subtype.Desert -> True
  Subtype.Forest -> True
  Subtype.Gate -> True
  Subtype.Island -> True
  Subtype.Lair -> True
  Subtype.Locus -> True
  Subtype.Mine -> True
  Subtype.Mountain -> True
  Subtype.Omenpath -> True
  Subtype.Plains -> True
  Subtype.Planet -> True
  Subtype.PowerPlant -> True
  Subtype.Sphere -> True
  Subtype.Swamp -> True
  Subtype.Tower -> True
  Subtype.Town -> True
  Subtype.Ulamogs -> True
  Subtype.Urzas -> True
  _ -> False

-- | CR 205.3m
isCreatureType :: Subtype.Subtype -> Bool
isCreatureType = Maybe.isJust . Subtype.creatureTypeWord

-- | CR 205.3: a family's list as a SET -- what "every creature type" (CR
-- 702.73a) or "every land type" means, so printedOnly's Clamfolk and Die are
-- not in it. A map, so each family's list is sieved once.
everyInFamily :: SubtypeFamily.SubtypeFamily -> Set.Set Subtype.Subtype
everyInFamily family = Map.findWithDefault Set.empty family everyByFamily

everyByFamily :: Map.Map SubtypeFamily.SubtypeFamily (Set.Set Subtype.Subtype)
everyByFamily = Map.fromList (fmap (\family -> (family, Set.fromList (filter (inFamily family) everyInRules))) [minBound ..])

-- | CR 205.3m's list, sieved through isCreatureType rather than written out, so
-- it cannot disagree with Parun.Types.Subtype.creatureTypeWord.
everyCreatureType :: Set.Set Subtype.Subtype
everyCreatureType = everyInFamily SubtypeFamily.CreatureType

-- | CR 205.3: the card types whose subtype list this subtype belongs to, for CR
-- 205.1a's removal clause and CR 205.3d's rejection clause
-- (Parun.Engine.Projection.View.correspondsTo).
--
-- A SET, because two families are shared: creatures and kindreds (CR 205.3m),
-- instants and sorceries (CR 205.3k). A single answer would strip a Kindred
-- permanent's creature types.
--
-- The fallthrough answers the EMPTY set, which the caller reads as "no family
-- known, so no card type can strip it". Unreachable: Parun.SubtypeSpec holds
-- each family to its CR 205.3 list.
correlatedCardTypes :: Subtype.Subtype -> Set.Set CardType.CardType
correlatedCardTypes subtype
  | isCreatureType subtype = Set.fromList [CardType.Creature, CardType.Kindred]
  | isLandType subtype = Set.singleton CardType.Land
  | otherwise = case subtype of
      -- CR 205.3g's artifact types.
      Subtype.Attraction -> Set.singleton CardType.Artifact
      Subtype.Blood -> Set.singleton CardType.Artifact
      Subtype.Bobblehead -> Set.singleton CardType.Artifact
      Subtype.Book -> Set.singleton CardType.Artifact
      Subtype.Clue -> Set.singleton CardType.Artifact
      Subtype.Communicator -> Set.singleton CardType.Artifact
      Subtype.Contraption -> Set.singleton CardType.Artifact
      Subtype.Equipment -> Set.singleton CardType.Artifact
      Subtype.Food -> Set.singleton CardType.Artifact
      Subtype.Fortification -> Set.singleton CardType.Artifact
      Subtype.Gold -> Set.singleton CardType.Artifact
      Subtype.Heartwood -> Set.singleton CardType.Artifact
      Subtype.Incubator -> Set.singleton CardType.Artifact
      Subtype.Infinity -> Set.singleton CardType.Artifact
      Subtype.Junk -> Set.singleton CardType.Artifact
      Subtype.Key -> Set.singleton CardType.Artifact
      Subtype.Lander -> Set.singleton CardType.Artifact
      Subtype.Map -> Set.singleton CardType.Artifact
      Subtype.Mutagen -> Set.singleton CardType.Artifact
      Subtype.Nail -> Set.singleton CardType.Artifact
      Subtype.Note -> Set.singleton CardType.Artifact
      Subtype.Powerstone -> Set.singleton CardType.Artifact
      Subtype.Scrap -> Set.singleton CardType.Artifact
      -- CR 205.3n names Spacecraft a planar type too: one word, both families.
      Subtype.Spacecraft -> Set.fromList [CardType.Artifact, CardType.Plane]
      Subtype.Stone -> Set.singleton CardType.Artifact
      Subtype.Treasure -> Set.singleton CardType.Artifact
      Subtype.Vehicle -> Set.singleton CardType.Artifact
      Subtype.Vibranium -> Set.singleton CardType.Artifact
      -- CR 205.3h's enchantment types.
      Subtype.Aura -> Set.singleton CardType.Enchantment
      Subtype.Background -> Set.singleton CardType.Enchantment
      Subtype.Cartouche -> Set.singleton CardType.Enchantment
      Subtype.Case -> Set.singleton CardType.Enchantment
      Subtype.Class -> Set.singleton CardType.Enchantment
      Subtype.Curse -> Set.singleton CardType.Enchantment
      Subtype.Plan -> Set.singleton CardType.Enchantment
      Subtype.Role -> Set.singleton CardType.Enchantment
      Subtype.Room -> Set.singleton CardType.Enchantment
      Subtype.Rune -> Set.singleton CardType.Enchantment
      Subtype.Saga -> Set.singleton CardType.Enchantment
      Subtype.Shard -> Set.singleton CardType.Enchantment
      Subtype.Shrine -> Set.singleton CardType.Enchantment
      -- CR 205.3j's planeswalker types.
      Subtype.Ajani -> Set.singleton CardType.Planeswalker
      Subtype.Aminatou -> Set.singleton CardType.Planeswalker
      Subtype.Angrath -> Set.singleton CardType.Planeswalker
      Subtype.Arlinn -> Set.singleton CardType.Planeswalker
      Subtype.Arzakon -> Set.singleton CardType.Planeswalker
      Subtype.Ashiok -> Set.singleton CardType.Planeswalker
      Subtype.Bahamut -> Set.singleton CardType.Planeswalker
      Subtype.Basri -> Set.singleton CardType.Planeswalker
      Subtype.Bolas -> Set.singleton CardType.Planeswalker
      Subtype.Calix -> Set.singleton CardType.Planeswalker
      Subtype.Chandra -> Set.singleton CardType.Planeswalker
      Subtype.Comet -> Set.singleton CardType.Planeswalker
      Subtype.Dack -> Set.singleton CardType.Planeswalker
      Subtype.Dakkon -> Set.singleton CardType.Planeswalker
      Subtype.Daretti -> Set.singleton CardType.Planeswalker
      Subtype.Davriel -> Set.singleton CardType.Planeswalker
      Subtype.Deb -> Set.singleton CardType.Planeswalker
      Subtype.Dellian -> Set.singleton CardType.Planeswalker
      Subtype.Dihada -> Set.singleton CardType.Planeswalker
      Subtype.Domri -> Set.singleton CardType.Planeswalker
      Subtype.Dovin -> Set.singleton CardType.Planeswalker
      Subtype.DungeonType -> Set.singleton CardType.Planeswalker
      Subtype.Duck -> Set.singleton CardType.Planeswalker
      Subtype.Dyfed -> Set.singleton CardType.Planeswalker
      Subtype.Ellywick -> Set.singleton CardType.Planeswalker
      Subtype.Elminster -> Set.singleton CardType.Planeswalker
      Subtype.Elspeth -> Set.singleton CardType.Planeswalker
      Subtype.Estrid -> Set.singleton CardType.Planeswalker
      Subtype.Feroz -> Set.singleton CardType.Planeswalker
      Subtype.Freyalise -> Set.singleton CardType.Planeswalker
      Subtype.Garruk -> Set.singleton CardType.Planeswalker
      Subtype.Gideon -> Set.singleton CardType.Planeswalker
      Subtype.Greensleeves -> Set.singleton CardType.Planeswalker
      Subtype.Grist -> Set.singleton CardType.Planeswalker
      Subtype.Guff -> Set.singleton CardType.Planeswalker
      Subtype.Huatli -> Set.singleton CardType.Planeswalker
      Subtype.Inzerva -> Set.singleton CardType.Planeswalker
      Subtype.Jace -> Set.singleton CardType.Planeswalker
      Subtype.Jared -> Set.singleton CardType.Planeswalker
      Subtype.Jaya -> Set.singleton CardType.Planeswalker
      Subtype.Jeska -> Set.singleton CardType.Planeswalker
      Subtype.Kaito -> Set.singleton CardType.Planeswalker
      Subtype.Karn -> Set.singleton CardType.Planeswalker
      Subtype.Kasmina -> Set.singleton CardType.Planeswalker
      Subtype.Kaya -> Set.singleton CardType.Planeswalker
      Subtype.Kiora -> Set.singleton CardType.Planeswalker
      Subtype.Koth -> Set.singleton CardType.Planeswalker
      Subtype.Liliana -> Set.singleton CardType.Planeswalker
      Subtype.Lolth -> Set.singleton CardType.Planeswalker
      Subtype.Lukka -> Set.singleton CardType.Planeswalker
      Subtype.Luxior -> Set.singleton CardType.Planeswalker
      Subtype.Master -> Set.singleton CardType.Planeswalker
      Subtype.Minsc -> Set.singleton CardType.Planeswalker
      Subtype.Monopoly -> Set.singleton CardType.Planeswalker
      Subtype.Mordenkainen -> Set.singleton CardType.Planeswalker
      Subtype.Nahiri -> Set.singleton CardType.Planeswalker
      Subtype.Narset -> Set.singleton CardType.Planeswalker
      Subtype.Niko -> Set.singleton CardType.Planeswalker
      Subtype.Nissa -> Set.singleton CardType.Planeswalker
      Subtype.Nixilis -> Set.singleton CardType.Planeswalker
      Subtype.Oko -> Set.singleton CardType.Planeswalker
      Subtype.Quintorius -> Set.singleton CardType.Planeswalker
      Subtype.Ral -> Set.singleton CardType.Planeswalker
      Subtype.Rowan -> Set.singleton CardType.Planeswalker
      Subtype.Saheeli -> Set.singleton CardType.Planeswalker
      Subtype.Samut -> Set.singleton CardType.Planeswalker
      Subtype.Sarkhan -> Set.singleton CardType.Planeswalker
      Subtype.Serra -> Set.singleton CardType.Planeswalker
      Subtype.Sifa -> Set.singleton CardType.Planeswalker
      Subtype.Sivitri -> Set.singleton CardType.Planeswalker
      Subtype.Sorin -> Set.singleton CardType.Planeswalker
      Subtype.Svega -> Set.singleton CardType.Planeswalker
      Subtype.Szat -> Set.singleton CardType.Planeswalker
      Subtype.Tamiyo -> Set.singleton CardType.Planeswalker
      Subtype.Tasha -> Set.singleton CardType.Planeswalker
      Subtype.Teferi -> Set.singleton CardType.Planeswalker
      Subtype.Teyo -> Set.singleton CardType.Planeswalker
      Subtype.Tezzeret -> Set.singleton CardType.Planeswalker
      Subtype.Thomil -> Set.singleton CardType.Planeswalker
      Subtype.Tibalt -> Set.singleton CardType.Planeswalker
      Subtype.Tyvar -> Set.singleton CardType.Planeswalker
      Subtype.Ugin -> Set.singleton CardType.Planeswalker
      Subtype.Urza -> Set.singleton CardType.Planeswalker
      Subtype.Venser -> Set.singleton CardType.Planeswalker
      Subtype.Vivien -> Set.singleton CardType.Planeswalker
      Subtype.Vraska -> Set.singleton CardType.Planeswalker
      Subtype.Vronos -> Set.singleton CardType.Planeswalker
      Subtype.Will -> Set.singleton CardType.Planeswalker
      Subtype.Windgrace -> Set.singleton CardType.Planeswalker
      Subtype.Worzel -> Set.singleton CardType.Planeswalker
      Subtype.Wrenn -> Set.singleton CardType.Planeswalker
      Subtype.Xenagos -> Set.singleton CardType.Planeswalker
      Subtype.Yanggu -> Set.singleton CardType.Planeswalker
      Subtype.Yanling -> Set.singleton CardType.Planeswalker
      Subtype.You -> Set.singleton CardType.Planeswalker
      Subtype.Zariel -> Set.singleton CardType.Planeswalker
      -- CR 205.3n's planar types.
      Subtype.TheAbyss -> Set.singleton CardType.Plane
      Subtype.Alara -> Set.singleton CardType.Plane
      Subtype.AlfavaMetraxis -> Set.singleton CardType.Plane
      Subtype.Amonkhet -> Set.singleton CardType.Plane
      Subtype.Amsterdam -> Set.singleton CardType.Plane
      Subtype.AndrozaniMinor -> Set.singleton CardType.Plane
      Subtype.Antausia -> Set.singleton CardType.Plane
      Subtype.Apalapucia -> Set.singleton CardType.Plane
      Subtype.Arcavios -> Set.singleton CardType.Plane
      Subtype.Arkhos -> Set.singleton CardType.Plane
      Subtype.Atlanta -> Set.singleton CardType.Plane
      Subtype.Avishkar -> Set.singleton CardType.Plane
      Subtype.Azgol -> Set.singleton CardType.Plane
      Subtype.Belenon -> Set.singleton CardType.Plane
      Subtype.BlindEternities -> Set.singleton CardType.Plane
      Subtype.Bloomburrow -> Set.singleton CardType.Plane
      Subtype.BolassMeditationRealm -> Set.singleton CardType.Plane
      Subtype.Capenna -> Set.singleton CardType.Plane
      Subtype.Chicago -> Set.singleton CardType.Plane
      Subtype.CityInABottle -> Set.singleton CardType.Plane
      Subtype.Clashablanca -> Set.singleton CardType.Plane
      Subtype.Cridhe -> Set.singleton CardType.Plane
      Subtype.TheDalekAsylum -> Set.singleton CardType.Plane
      Subtype.Darillium -> Set.singleton CardType.Plane
      Subtype.Dominaria -> Set.singleton CardType.Plane
      Subtype.Duskmourn -> Set.singleton CardType.Plane
      Subtype.Earth -> Set.singleton CardType.Plane
      Subtype.Echoir -> Set.singleton CardType.Plane
      Subtype.Eldraine -> Set.singleton CardType.Plane
      Subtype.Equilor -> Set.singleton CardType.Plane
      Subtype.Ergamon -> Set.singleton CardType.Plane
      Subtype.Fabacin -> Set.singleton CardType.Plane
      Subtype.Fiora -> Set.singleton CardType.Plane
      Subtype.Gallifrey -> Set.singleton CardType.Plane
      Subtype.Gargantikar -> Set.singleton CardType.Plane
      Subtype.Gobakhan -> Set.singleton CardType.Plane
      Subtype.Hell -> Set.singleton CardType.Plane
      Subtype.HorseheadNebula -> Set.singleton CardType.Plane
      Subtype.Ikoria -> Set.singleton CardType.Plane
      Subtype.Innistrad -> Set.singleton CardType.Plane
      Subtype.Iquatana -> Set.singleton CardType.Plane
      Subtype.Ir -> Set.singleton CardType.Plane
      Subtype.Ixalan -> Set.singleton CardType.Plane
      Subtype.Kaldheim -> Set.singleton CardType.Plane
      Subtype.Kamigawa -> Set.singleton CardType.Plane
      Subtype.Kandoka -> Set.singleton CardType.Plane
      Subtype.Karsus -> Set.singleton CardType.Plane
      Subtype.Kephalai -> Set.singleton CardType.Plane
      Subtype.Kinshala -> Set.singleton CardType.Plane
      Subtype.Kolbahan -> Set.singleton CardType.Plane
      Subtype.Kylem -> Set.singleton CardType.Plane
      Subtype.Kyneth -> Set.singleton CardType.Plane
      Subtype.LasVegas -> Set.singleton CardType.Plane
      Subtype.TheLibrary -> Set.singleton CardType.Plane
      Subtype.Lorwyn -> Set.singleton CardType.Plane
      Subtype.Luvion -> Set.singleton CardType.Plane
      Subtype.MagicCon -> Set.singleton CardType.Plane
      Subtype.Mars -> Set.singleton CardType.Plane
      Subtype.Mercadia -> Set.singleton CardType.Plane
      Subtype.Mirrodin -> Set.singleton CardType.Plane
      Subtype.Moag -> Set.singleton CardType.Plane
      Subtype.Mongseng -> Set.singleton CardType.Plane
      Subtype.Moon -> Set.singleton CardType.Plane
      Subtype.Muraganda -> Set.singleton CardType.Plane
      Subtype.Necros -> Set.singleton CardType.Plane
      Subtype.NewCapenna -> Set.singleton CardType.Plane
      Subtype.NewCoopenna -> Set.singleton CardType.Plane
      Subtype.NewEarth -> Set.singleton CardType.Plane
      Subtype.NewPhyrexia -> Set.singleton CardType.Plane
      Subtype.NewYork -> Set.singleton CardType.Plane
      Subtype.OutsideMuttersSpiral -> Set.singleton CardType.Plane
      Subtype.Phyrexia -> Set.singleton CardType.Plane
      Subtype.Pyrulea -> Set.singleton CardType.Plane
      Subtype.Rabiah -> Set.singleton CardType.Plane
      Subtype.Rath -> Set.singleton CardType.Plane
      Subtype.Ravnica -> Set.singleton CardType.Plane
      Subtype.Regatha -> Set.singleton CardType.Plane
      Subtype.Schoolyard -> Set.singleton CardType.Plane
      Subtype.SecretLair -> Set.singleton CardType.Plane
      Subtype.Segovia -> Set.singleton CardType.Plane
      Subtype.SerrasJacesRealm -> Set.singleton CardType.Plane
      Subtype.SerrasRealm -> Set.singleton CardType.Plane
      Subtype.Shadowmoor -> Set.singleton CardType.Plane
      Subtype.Shandalar -> Set.singleton CardType.Plane
      Subtype.Shenmeng -> Set.singleton CardType.Plane
      Subtype.Skaro -> Set.singleton CardType.Plane
      Subtype.SotheraSystem -> Set.singleton CardType.Plane
      Subtype.Tarkir -> Set.singleton CardType.Plane
      Subtype.Theros -> Set.singleton CardType.Plane
      Subtype.ThunderJunction -> Set.singleton CardType.Plane
      Subtype.Time -> Set.singleton CardType.Plane
      Subtype.Trenzalore -> Set.singleton CardType.Plane
      Subtype.Ulgrotha -> Set.singleton CardType.Plane
      Subtype.UnknownPlanet -> Set.singleton CardType.Plane
      Subtype.Valla -> Set.singleton CardType.Plane
      Subtype.Vryn -> Set.singleton CardType.Plane
      Subtype.Wildfire -> Set.singleton CardType.Plane
      Subtype.Xerex -> Set.singleton CardType.Plane
      Subtype.Zendikar -> Set.singleton CardType.Plane
      Subtype.Zhalfir -> Set.singleton CardType.Plane
      -- CR 205.3p's one dungeon type.
      Subtype.Undercity -> Set.singleton CardType.Dungeon
      -- CR 205.3q's one battle type.
      Subtype.Siege -> Set.singleton CardType.Battle
      -- CR 205.3k: instants and sorceries SHARE the spell types.
      Subtype.Adventure -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Arcane -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Chorus -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Gunk -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Lesson -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Omen -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Trap -> Set.fromList [CardType.Instant, CardType.Sorcery]
      _ -> Set.empty
