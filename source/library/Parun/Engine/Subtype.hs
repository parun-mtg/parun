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
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.UnlistedSubtype as UnlistedSubtype

-- | CR 305.6: the mana this basic land type's intrinsic ability adds, or Nothing
-- for every other subtype. Here rather than in Parun.Engine.Mana because
-- Parun.Engine.Projection.View needs it too, and Mana imports Projection.
subtypeMana :: Subtype.Subtype -> Maybe ManaType.ManaType
subtypeMana subtype = case subtype of
  Subtype.Listed ListedSubtype.Mountain -> Just (ManaType.Colored Color.Red)
  Subtype.Listed ListedSubtype.Swamp -> Just (ManaType.Colored Color.Black)
  Subtype.Listed ListedSubtype.Forest -> Just (ManaType.Colored Color.Green)
  Subtype.Listed ListedSubtype.Island -> Just (ManaType.Colored Color.Blue)
  Subtype.Listed ListedSubtype.Plains -> Just (ManaType.Colored Color.White)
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
offered family among subtype = case among of
  Nothing -> Set.member subtype (everyInFamily family)
  Just listed -> Foldable.elem subtype listed

-- | CR 205.3i
isLandType :: Subtype.Subtype -> Bool
isLandType subtype = case subtype of
  Subtype.Unlisted x -> Set.member CardType.Land (UnlistedSubtype.cardTypes x)
  Subtype.Listed x -> case x of
    ListedSubtype.Cave -> True
    ListedSubtype.Desert -> True
    ListedSubtype.Forest -> True
    ListedSubtype.Gate -> True
    ListedSubtype.Island -> True
    ListedSubtype.Lair -> True
    ListedSubtype.Locus -> True
    ListedSubtype.Mine -> True
    ListedSubtype.Mountain -> True
    ListedSubtype.Plains -> True
    ListedSubtype.Planet -> True
    ListedSubtype.PowerPlant -> True
    ListedSubtype.Sphere -> True
    ListedSubtype.Swamp -> True
    ListedSubtype.Tower -> True
    ListedSubtype.Town -> True
    ListedSubtype.Urzas -> True
    _ -> False

-- | CR 205.3m
isCreatureType :: Subtype.Subtype -> Bool
isCreatureType = Maybe.isJust . Subtype.creatureTypeWord

-- | CR 205.3: a family's list as a SET -- what "every creature type" (CR
-- 702.73a) or "every land type" means, so UnlistedSubtype's Clamfolk and
-- Die are not in it. A map, so each family's list is sieved once.
everyInFamily :: SubtypeFamily.SubtypeFamily -> Set.Set Subtype.Subtype
everyInFamily family = Map.findWithDefault Set.empty family everyByFamily

everyByFamily :: Map.Map SubtypeFamily.SubtypeFamily (Set.Set Subtype.Subtype)
everyByFamily = Map.fromList (fmap (\family -> (family, Set.fromList (filter (inFamily family) Subtype.everyListed))) [minBound ..])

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
-- each family to its CR 205.3 list. An unlisted subtype names its own.
correlatedCardTypes :: Subtype.Subtype -> Set.Set CardType.CardType
correlatedCardTypes subtype = case subtype of
  Subtype.Unlisted x -> UnlistedSubtype.cardTypes x
  Subtype.Listed x
    | isCreatureType subtype -> Set.fromList [CardType.Creature, CardType.Kindred]
    | isLandType subtype -> Set.singleton CardType.Land
    | otherwise -> case x of
        -- CR 205.3g's artifact types.
        ListedSubtype.Attraction -> Set.singleton CardType.Artifact
        ListedSubtype.Blood -> Set.singleton CardType.Artifact
        ListedSubtype.Bobblehead -> Set.singleton CardType.Artifact
        ListedSubtype.Book -> Set.singleton CardType.Artifact
        ListedSubtype.Clue -> Set.singleton CardType.Artifact
        ListedSubtype.Communicator -> Set.singleton CardType.Artifact
        ListedSubtype.Contraption -> Set.singleton CardType.Artifact
        ListedSubtype.Equipment -> Set.singleton CardType.Artifact
        ListedSubtype.Food -> Set.singleton CardType.Artifact
        ListedSubtype.Fortification -> Set.singleton CardType.Artifact
        ListedSubtype.Gold -> Set.singleton CardType.Artifact
        ListedSubtype.Heartwood -> Set.singleton CardType.Artifact
        ListedSubtype.Incubator -> Set.singleton CardType.Artifact
        ListedSubtype.Infinity -> Set.singleton CardType.Artifact
        ListedSubtype.Junk -> Set.singleton CardType.Artifact
        ListedSubtype.Lander -> Set.singleton CardType.Artifact
        ListedSubtype.Map -> Set.singleton CardType.Artifact
        ListedSubtype.Mutagen -> Set.singleton CardType.Artifact
        ListedSubtype.Powerstone -> Set.singleton CardType.Artifact
        -- CR 205.3n names Spacecraft a planar type too: one word, both families.
        ListedSubtype.Spacecraft -> Set.fromList [CardType.Artifact, CardType.Plane]
        ListedSubtype.Stone -> Set.singleton CardType.Artifact
        ListedSubtype.Treasure -> Set.singleton CardType.Artifact
        ListedSubtype.Vehicle -> Set.singleton CardType.Artifact
        ListedSubtype.Vibranium -> Set.singleton CardType.Artifact
        -- CR 205.3h's enchantment types.
        ListedSubtype.Aura -> Set.singleton CardType.Enchantment
        ListedSubtype.Background -> Set.singleton CardType.Enchantment
        ListedSubtype.Cartouche -> Set.singleton CardType.Enchantment
        ListedSubtype.Case -> Set.singleton CardType.Enchantment
        ListedSubtype.Class -> Set.singleton CardType.Enchantment
        ListedSubtype.Curse -> Set.singleton CardType.Enchantment
        ListedSubtype.Plan -> Set.singleton CardType.Enchantment
        ListedSubtype.Role -> Set.singleton CardType.Enchantment
        ListedSubtype.Room -> Set.singleton CardType.Enchantment
        ListedSubtype.Rune -> Set.singleton CardType.Enchantment
        ListedSubtype.Saga -> Set.singleton CardType.Enchantment
        ListedSubtype.Shard -> Set.singleton CardType.Enchantment
        ListedSubtype.Shrine -> Set.singleton CardType.Enchantment
        -- CR 205.3j's planeswalker types.
        ListedSubtype.Ajani -> Set.singleton CardType.Planeswalker
        ListedSubtype.Aminatou -> Set.singleton CardType.Planeswalker
        ListedSubtype.Angrath -> Set.singleton CardType.Planeswalker
        ListedSubtype.Arlinn -> Set.singleton CardType.Planeswalker
        ListedSubtype.Arzakon -> Set.singleton CardType.Planeswalker
        ListedSubtype.Ashiok -> Set.singleton CardType.Planeswalker
        ListedSubtype.Bahamut -> Set.singleton CardType.Planeswalker
        ListedSubtype.Basri -> Set.singleton CardType.Planeswalker
        ListedSubtype.Bolas -> Set.singleton CardType.Planeswalker
        ListedSubtype.Calix -> Set.singleton CardType.Planeswalker
        ListedSubtype.Chandra -> Set.singleton CardType.Planeswalker
        ListedSubtype.Comet -> Set.singleton CardType.Planeswalker
        ListedSubtype.Dack -> Set.singleton CardType.Planeswalker
        ListedSubtype.Dakkon -> Set.singleton CardType.Planeswalker
        ListedSubtype.Daretti -> Set.singleton CardType.Planeswalker
        ListedSubtype.Davriel -> Set.singleton CardType.Planeswalker
        ListedSubtype.Dellian -> Set.singleton CardType.Planeswalker
        ListedSubtype.Dihada -> Set.singleton CardType.Planeswalker
        ListedSubtype.Domri -> Set.singleton CardType.Planeswalker
        ListedSubtype.Dovin -> Set.singleton CardType.Planeswalker
        ListedSubtype.Dyfed -> Set.singleton CardType.Planeswalker
        ListedSubtype.Ellywick -> Set.singleton CardType.Planeswalker
        ListedSubtype.Elminster -> Set.singleton CardType.Planeswalker
        ListedSubtype.Elspeth -> Set.singleton CardType.Planeswalker
        ListedSubtype.Estrid -> Set.singleton CardType.Planeswalker
        ListedSubtype.Feroz -> Set.singleton CardType.Planeswalker
        ListedSubtype.Freyalise -> Set.singleton CardType.Planeswalker
        ListedSubtype.Garruk -> Set.singleton CardType.Planeswalker
        ListedSubtype.Gideon -> Set.singleton CardType.Planeswalker
        ListedSubtype.Greensleeves -> Set.singleton CardType.Planeswalker
        ListedSubtype.Grist -> Set.singleton CardType.Planeswalker
        ListedSubtype.Guff -> Set.singleton CardType.Planeswalker
        ListedSubtype.Huatli -> Set.singleton CardType.Planeswalker
        ListedSubtype.Jace -> Set.singleton CardType.Planeswalker
        ListedSubtype.Jared -> Set.singleton CardType.Planeswalker
        ListedSubtype.Jaya -> Set.singleton CardType.Planeswalker
        ListedSubtype.Jeska -> Set.singleton CardType.Planeswalker
        ListedSubtype.Kaito -> Set.singleton CardType.Planeswalker
        ListedSubtype.Karn -> Set.singleton CardType.Planeswalker
        ListedSubtype.Kasmina -> Set.singleton CardType.Planeswalker
        ListedSubtype.Kaya -> Set.singleton CardType.Planeswalker
        ListedSubtype.Kiora -> Set.singleton CardType.Planeswalker
        ListedSubtype.Koth -> Set.singleton CardType.Planeswalker
        ListedSubtype.Liliana -> Set.singleton CardType.Planeswalker
        ListedSubtype.Lolth -> Set.singleton CardType.Planeswalker
        ListedSubtype.Lukka -> Set.singleton CardType.Planeswalker
        ListedSubtype.Minsc -> Set.singleton CardType.Planeswalker
        ListedSubtype.Mordenkainen -> Set.singleton CardType.Planeswalker
        ListedSubtype.Nahiri -> Set.singleton CardType.Planeswalker
        ListedSubtype.Narset -> Set.singleton CardType.Planeswalker
        ListedSubtype.Niko -> Set.singleton CardType.Planeswalker
        ListedSubtype.Nissa -> Set.singleton CardType.Planeswalker
        ListedSubtype.Nixilis -> Set.singleton CardType.Planeswalker
        ListedSubtype.Oko -> Set.singleton CardType.Planeswalker
        ListedSubtype.Quintorius -> Set.singleton CardType.Planeswalker
        ListedSubtype.Ral -> Set.singleton CardType.Planeswalker
        ListedSubtype.Rowan -> Set.singleton CardType.Planeswalker
        ListedSubtype.Saheeli -> Set.singleton CardType.Planeswalker
        ListedSubtype.Samut -> Set.singleton CardType.Planeswalker
        ListedSubtype.Sarkhan -> Set.singleton CardType.Planeswalker
        ListedSubtype.Serra -> Set.singleton CardType.Planeswalker
        ListedSubtype.Sifa -> Set.singleton CardType.Planeswalker
        ListedSubtype.Sivitri -> Set.singleton CardType.Planeswalker
        ListedSubtype.Sorin -> Set.singleton CardType.Planeswalker
        ListedSubtype.Szat -> Set.singleton CardType.Planeswalker
        ListedSubtype.Tamiyo -> Set.singleton CardType.Planeswalker
        ListedSubtype.Tasha -> Set.singleton CardType.Planeswalker
        ListedSubtype.Teferi -> Set.singleton CardType.Planeswalker
        ListedSubtype.Teyo -> Set.singleton CardType.Planeswalker
        ListedSubtype.Tezzeret -> Set.singleton CardType.Planeswalker
        ListedSubtype.Thomil -> Set.singleton CardType.Planeswalker
        ListedSubtype.Tibalt -> Set.singleton CardType.Planeswalker
        ListedSubtype.Tyvar -> Set.singleton CardType.Planeswalker
        ListedSubtype.Ugin -> Set.singleton CardType.Planeswalker
        ListedSubtype.Urza -> Set.singleton CardType.Planeswalker
        ListedSubtype.Venser -> Set.singleton CardType.Planeswalker
        ListedSubtype.Vivien -> Set.singleton CardType.Planeswalker
        ListedSubtype.Vraska -> Set.singleton CardType.Planeswalker
        ListedSubtype.Vronos -> Set.singleton CardType.Planeswalker
        ListedSubtype.Will -> Set.singleton CardType.Planeswalker
        ListedSubtype.Windgrace -> Set.singleton CardType.Planeswalker
        ListedSubtype.Worzel -> Set.singleton CardType.Planeswalker
        ListedSubtype.Wrenn -> Set.singleton CardType.Planeswalker
        ListedSubtype.Xenagos -> Set.singleton CardType.Planeswalker
        ListedSubtype.Yanggu -> Set.singleton CardType.Planeswalker
        ListedSubtype.Yanling -> Set.singleton CardType.Planeswalker
        ListedSubtype.Zariel -> Set.singleton CardType.Planeswalker
        -- CR 205.3n's planar types.
        ListedSubtype.TheAbyss -> Set.singleton CardType.Plane
        ListedSubtype.Alara -> Set.singleton CardType.Plane
        ListedSubtype.AlfavaMetraxis -> Set.singleton CardType.Plane
        ListedSubtype.Amonkhet -> Set.singleton CardType.Plane
        ListedSubtype.AndrozaniMinor -> Set.singleton CardType.Plane
        ListedSubtype.Antausia -> Set.singleton CardType.Plane
        ListedSubtype.Apalapucia -> Set.singleton CardType.Plane
        ListedSubtype.Arcavios -> Set.singleton CardType.Plane
        ListedSubtype.Arkhos -> Set.singleton CardType.Plane
        ListedSubtype.Avishkar -> Set.singleton CardType.Plane
        ListedSubtype.Azgol -> Set.singleton CardType.Plane
        ListedSubtype.Belenon -> Set.singleton CardType.Plane
        ListedSubtype.BolassMeditationRealm -> Set.singleton CardType.Plane
        ListedSubtype.Capenna -> Set.singleton CardType.Plane
        ListedSubtype.Cridhe -> Set.singleton CardType.Plane
        ListedSubtype.TheDalekAsylum -> Set.singleton CardType.Plane
        ListedSubtype.Darillium -> Set.singleton CardType.Plane
        ListedSubtype.Dominaria -> Set.singleton CardType.Plane
        ListedSubtype.Earth -> Set.singleton CardType.Plane
        ListedSubtype.Echoir -> Set.singleton CardType.Plane
        ListedSubtype.Eldraine -> Set.singleton CardType.Plane
        ListedSubtype.Equilor -> Set.singleton CardType.Plane
        ListedSubtype.Ergamon -> Set.singleton CardType.Plane
        ListedSubtype.Fabacin -> Set.singleton CardType.Plane
        ListedSubtype.Fiora -> Set.singleton CardType.Plane
        ListedSubtype.Gallifrey -> Set.singleton CardType.Plane
        ListedSubtype.Gargantikar -> Set.singleton CardType.Plane
        ListedSubtype.Gobakhan -> Set.singleton CardType.Plane
        ListedSubtype.HorseheadNebula -> Set.singleton CardType.Plane
        ListedSubtype.Ikoria -> Set.singleton CardType.Plane
        ListedSubtype.Innistrad -> Set.singleton CardType.Plane
        ListedSubtype.Iquatana -> Set.singleton CardType.Plane
        ListedSubtype.Ir -> Set.singleton CardType.Plane
        ListedSubtype.Ixalan -> Set.singleton CardType.Plane
        ListedSubtype.Kaldheim -> Set.singleton CardType.Plane
        ListedSubtype.Kamigawa -> Set.singleton CardType.Plane
        ListedSubtype.Kandoka -> Set.singleton CardType.Plane
        ListedSubtype.Karsus -> Set.singleton CardType.Plane
        ListedSubtype.Kephalai -> Set.singleton CardType.Plane
        ListedSubtype.Kinshala -> Set.singleton CardType.Plane
        ListedSubtype.Kolbahan -> Set.singleton CardType.Plane
        ListedSubtype.Kylem -> Set.singleton CardType.Plane
        ListedSubtype.Kyneth -> Set.singleton CardType.Plane
        ListedSubtype.TheLibrary -> Set.singleton CardType.Plane
        ListedSubtype.Lorwyn -> Set.singleton CardType.Plane
        ListedSubtype.Luvion -> Set.singleton CardType.Plane
        ListedSubtype.Mars -> Set.singleton CardType.Plane
        ListedSubtype.Mercadia -> Set.singleton CardType.Plane
        ListedSubtype.Mirrodin -> Set.singleton CardType.Plane
        ListedSubtype.Moag -> Set.singleton CardType.Plane
        ListedSubtype.Mongseng -> Set.singleton CardType.Plane
        ListedSubtype.Moon -> Set.singleton CardType.Plane
        ListedSubtype.Muraganda -> Set.singleton CardType.Plane
        ListedSubtype.Necros -> Set.singleton CardType.Plane
        ListedSubtype.NewEarth -> Set.singleton CardType.Plane
        ListedSubtype.NewPhyrexia -> Set.singleton CardType.Plane
        ListedSubtype.OutsideMuttersSpiral -> Set.singleton CardType.Plane
        ListedSubtype.Phyrexia -> Set.singleton CardType.Plane
        ListedSubtype.Pyrulea -> Set.singleton CardType.Plane
        ListedSubtype.Rabiah -> Set.singleton CardType.Plane
        ListedSubtype.Rath -> Set.singleton CardType.Plane
        ListedSubtype.Ravnica -> Set.singleton CardType.Plane
        ListedSubtype.Regatha -> Set.singleton CardType.Plane
        ListedSubtype.Segovia -> Set.singleton CardType.Plane
        ListedSubtype.SerrasRealm -> Set.singleton CardType.Plane
        ListedSubtype.Shadowmoor -> Set.singleton CardType.Plane
        ListedSubtype.Shandalar -> Set.singleton CardType.Plane
        ListedSubtype.Shenmeng -> Set.singleton CardType.Plane
        ListedSubtype.Skaro -> Set.singleton CardType.Plane
        ListedSubtype.Tarkir -> Set.singleton CardType.Plane
        ListedSubtype.Theros -> Set.singleton CardType.Plane
        ListedSubtype.Time -> Set.singleton CardType.Plane
        ListedSubtype.Trenzalore -> Set.singleton CardType.Plane
        ListedSubtype.Ulgrotha -> Set.singleton CardType.Plane
        ListedSubtype.UnknownPlanet -> Set.singleton CardType.Plane
        ListedSubtype.Valla -> Set.singleton CardType.Plane
        ListedSubtype.Vryn -> Set.singleton CardType.Plane
        ListedSubtype.Wildfire -> Set.singleton CardType.Plane
        ListedSubtype.Xerex -> Set.singleton CardType.Plane
        ListedSubtype.Zendikar -> Set.singleton CardType.Plane
        ListedSubtype.Zhalfir -> Set.singleton CardType.Plane
        -- CR 205.3p's one dungeon type.
        ListedSubtype.Undercity -> Set.singleton CardType.Dungeon
        -- CR 205.3q's one battle type.
        ListedSubtype.Siege -> Set.singleton CardType.Battle
        -- CR 205.3k: instants and sorceries SHARE the spell types.
        ListedSubtype.Adventure -> Set.fromList [CardType.Instant, CardType.Sorcery]
        ListedSubtype.Arcane -> Set.fromList [CardType.Instant, CardType.Sorcery]
        ListedSubtype.Lesson -> Set.fromList [CardType.Instant, CardType.Sorcery]
        ListedSubtype.Omen -> Set.fromList [CardType.Instant, CardType.Sorcery]
        ListedSubtype.Trap -> Set.fromList [CardType.Instant, CardType.Sorcery]
        _ -> Set.empty
