-- CR 205.3's disjoint subtype families over Parun.Types.Subtype: which family a
-- subtype belongs to.
-- The rulebook owns these lists outright (CR 205.3i and CR 205.3m name the land
-- types and the creature types by name), so casing on a Subtype here is the
-- same kind of act as casing on a Phase -- it is a subtype's IDENTITY, never an
-- effect's.
module Parun.Engine.Subtype where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Printed as Printed
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

-- | CR 305.6: the mana an object with the land card type and this basic land
-- type has an intrinsic "{T}: Add [mana symbol]" ability for, or Nothing for
-- every other subtype.
--
-- Here rather than in Parun.Engine.Mana, whose CR 305.6 reader it used to live in,
-- because Parun.Engine.Projection.View needs it too -- Filter.HasActivatedAbility
-- must see this ability on a card off the battlefield, and Mana imports
-- Projection, so the list had to sit below both. `isLandType` above is the wider
-- CR 205.3i family, not these five.
subtypeMana :: Subtype.Subtype -> Maybe ManaType.ManaType
subtypeMana subtype = case subtype of
  Subtype.Mountain -> Just (ManaType.Colored Color.Red)
  Subtype.Swamp -> Just (ManaType.Colored Color.Black)
  Subtype.Forest -> Just (ManaType.Colored Color.Green)
  Subtype.Island -> Just (ManaType.Colored Color.Blue)
  Subtype.Plains -> Just (ManaType.Colored Color.White)
  _ -> Nothing

-- | CR 305.6 \/ 602.1: which intrinsic "{T}: Add [mana symbol]" activated
-- abilities does an object with these card types and these subtypes have -- the
-- ones rule 305.6 gives it "even if the text box doesn't actually contain that text"?
--
-- Both halves are needed: rule 305.6 gives it to "an object with the land card
-- type AND a basic land type", so a Dryad Arbor that stopped being a land would
-- lose it and a creature named for a basic land type never had it.
--
-- THE PRINTED question, asked by Parun.Engine.Projection.View's viewOfCard, which
-- describes a card with no object to project and so no layer 6 to consult.
-- Every projected reader goes through intrinsicManaOf below instead;
-- Parun.ProjectionSpec's "CR 305.6 / 602.1 a Mountain has an activated ability in
-- every view builder" is what holds the three builders to one answer.
--
-- The mana each such ability adds, one entry per ability in ascending order:
-- CR 305.6 gives one per basic land type, so a Dryad Arbor has one and a dual
-- with two types has two (Parun.Types.Measure's ActivatedAbilityCount counts
-- them), and none at all is empty.
intrinsicMana :: Set.Set CardType.CardType -> Set.Set Subtype.Subtype -> [ManaType.ManaType]
intrinsicMana cardTypes subtypes =
  if Set.member CardType.Land cardTypes
    then Maybe.mapMaybe subtypeMana (Set.toAscList subtypes)
    else []

-- | The same CR 305.6 question asked of a PROJECTED object: rule 305.6's ability
-- is an ability of the land, so CR 613.1f's layer-6 "loses all abilities" takes
-- it with the printed ones and a Dryad Arbor under Humility taps for nothing.
--
-- THE ONE READER of that for every projected view there is --
-- Parun.Engine.Projection.View's viewOfCharacteristics, Parun.Engine.Count's
-- viewOfSnapshot and Parun.Engine.Mana.manaRoutesOfGiven -- so that
-- Filter.HasActivatedAbility and the mana route cannot disagree about one
-- object. CR 305.7's layer-4 strip needs no clause here: it rewrites `subtypes`,
-- which this reads.
intrinsicManaOf :: PC.ProjectedCharacteristics -> [ManaType.ManaType]
intrinsicManaOf pc =
  if PC.lostAllAbilities pc
    then []
    else intrinsicMana (PC.cardTypes pc) (PC.subtypes pc)

-- | CR 205.3a: the subtypes `pc` gives an object, those its copiable type line
-- prints first (PC.printedSubtypes), as printed, then the rest ascending.
inPrintedOrder :: PC.ProjectedCharacteristics -> [Subtype.Subtype]
inPrintedOrder pc = filter (`Set.member` PC.subtypes pc) (PC.printedSubtypes pc) <> Set.toAscList (Set.difference (PC.subtypes pc) (Set.fromList (PC.printedSubtypes pc)))

-- | CR 205.3i / 305.6: Forest, Island, Mountain, Plains or Swamp -- the five
-- `subtypeMana` names, so the list exists once.
isBasicLandType :: Subtype.Subtype -> Bool
isBasicLandType = Maybe.isJust . subtypeMana

-- | CR 205.3j: read off correlatedCardTypes below, so the list exists once.
isPlaneswalkerType :: Subtype.Subtype -> Bool
isPlaneswalkerType = Set.member CardType.Planeswalker . correlatedCardTypes

-- | CR 205.3: is this subtype on the family's list.
inFamily :: SubtypeFamily.SubtypeFamily -> Subtype.Subtype -> Bool
inFamily family = case family of
  SubtypeFamily.BasicLandType -> isBasicLandType
  SubtypeFamily.LandType -> isLandType
  SubtypeFamily.NonbasicLandType -> \subtype -> isLandType subtype && not (isBasicLandType subtype)
  SubtypeFamily.CreatureType -> isCreatureType
  SubtypeFamily.PlaneswalkerType -> isPlaneswalkerType

-- | CR 205.3: is this subtype one a Prompt.ChooseSubtype offers: the listed
-- ones where the card lists them (Eclipsed Realms), else all of the family.
offered :: SubtypeFamily.SubtypeFamily -> Maybe (NonEmpty.NonEmpty Subtype.Subtype) -> Subtype.Subtype -> Bool
offered family = maybe (inFamily family) (flip elem)

-- | CR 205.3i
isLandType :: Subtype.Subtype -> Bool
isLandType subtype = case subtype of
  Subtype.Cave -> True
  Subtype.Desert -> True
  Subtype.Forest -> True
  Subtype.Gate -> True
  Subtype.Island -> True
  Subtype.Lair -> True
  Subtype.Locus -> True
  Subtype.Mine -> True
  Subtype.Mountain -> True
  Subtype.Plains -> True
  Subtype.Planet -> True
  Subtype.PowerPlant -> True
  Subtype.Sphere -> True
  Subtype.Swamp -> True
  Subtype.Tower -> True
  Subtype.Town -> True
  Subtype.Urzas -> True
  _ -> False

-- | CR 205.3m's list: the creature type's printed word (Parun.Printed), and
-- Nothing for a subtype of any other family.
--
-- The word is what CR 612.2a needs and a family test cannot supply: a token's
-- NAME is text, so swapping the creature type that defines it means writing the
-- new word out (Parun.Engine.Projection.Rewrite.rewriteCard).
creatureTypeWord :: Subtype.Subtype -> Maybe Text.Text
creatureTypeWord subtype = if isCreatureType subtype then Just (Printed.subtypeWord subtype) else Nothing

-- | CR 205.3m
isCreatureType :: Subtype.Subtype -> Bool
isCreatureType subtype = case subtype of
  Subtype.Advisor -> True
  Subtype.Aenar -> True
  Subtype.Aetherborn -> True
  Subtype.Alien -> True
  Subtype.Ally -> True
  Subtype.Andorian -> True
  Subtype.Android -> True
  Subtype.Angel -> True
  Subtype.Antelope -> True
  Subtype.Ape -> True
  Subtype.Archer -> True
  Subtype.Archon -> True
  Subtype.Armadillo -> True
  Subtype.Army -> True
  Subtype.Artificer -> True
  Subtype.Assassin -> True
  Subtype.AssemblyWorker -> True
  Subtype.Astartes -> True
  Subtype.Atog -> True
  Subtype.Aurochs -> True
  Subtype.Avatar -> True
  Subtype.Azra -> True
  Subtype.Badger -> True
  Subtype.Bajoran -> True
  Subtype.Balloon -> True
  Subtype.Barbarian -> True
  Subtype.Bard -> True
  Subtype.Basilisk -> True
  Subtype.Bat -> True
  Subtype.Bear -> True
  Subtype.Beast -> True
  Subtype.Beaver -> True
  Subtype.Beeble -> True
  Subtype.Beholder -> True
  Subtype.Berserker -> True
  Subtype.Betazoid -> True
  Subtype.Bird -> True
  Subtype.Bison -> True
  Subtype.Blinkmoth -> True
  Subtype.Boar -> True
  Subtype.Bolian -> True
  Subtype.Borg -> True
  Subtype.Brikar -> True
  Subtype.Bringer -> True
  Subtype.Brushwagg -> True
  Subtype.Caitian -> True
  Subtype.Camarid -> True
  Subtype.Camel -> True
  Subtype.Capybara -> True
  Subtype.Cardassian -> True
  Subtype.Caribou -> True
  Subtype.Carrier -> True
  Subtype.Cat -> True
  Subtype.Centaur -> True
  Subtype.Child -> True
  Subtype.Chimera -> True
  Subtype.Citizen -> True
  Subtype.Clamfolk -> True
  Subtype.Cleric -> True
  Subtype.Clown -> True
  Subtype.Cockatrice -> True
  Subtype.Construct -> True
  Subtype.Coward -> True
  Subtype.Coyote -> True
  Subtype.Crab -> True
  Subtype.Crocodile -> True
  Subtype.Ctan -> True
  Subtype.Custodes -> True
  Subtype.Cyberman -> True
  Subtype.Cyclops -> True
  Subtype.Dalek -> True
  Subtype.Dauthi -> True
  Subtype.Demigod -> True
  Subtype.Demon -> True
  Subtype.Denobulan -> True
  Subtype.Deserter -> True
  Subtype.Detective -> True
  Subtype.Devil -> True
  Subtype.Die -> True
  Subtype.Dinosaur -> True
  Subtype.Djinn -> True
  Subtype.Doctor -> True
  Subtype.Dog -> True
  Subtype.Dragon -> True
  Subtype.Drake -> True
  Subtype.Dreadnought -> True
  Subtype.Drix -> True
  Subtype.Drone -> True
  Subtype.Druid -> True
  Subtype.Dryad -> True
  Subtype.Dwarf -> True
  Subtype.Echidna -> True
  Subtype.Edosian -> True
  Subtype.Efreet -> True
  Subtype.Egg -> True
  Subtype.ElAurian -> True
  Subtype.Elder -> True
  Subtype.Eldrazi -> True
  Subtype.Elemental -> True
  Subtype.Elephant -> True
  Subtype.Elf -> True
  Subtype.Elk -> True
  Subtype.Employee -> True
  Subtype.Eternal -> True
  Subtype.Excalbian -> True
  Subtype.Eye -> True
  Subtype.Faerie -> True
  Subtype.Ferengi -> True
  Subtype.Ferret -> True
  Subtype.Fish -> True
  Subtype.Flagbearer -> True
  Subtype.Fox -> True
  Subtype.Fractal -> True
  Subtype.Frog -> True
  Subtype.Fungus -> True
  Subtype.Gamer -> True
  Subtype.Gamma -> True
  Subtype.Gargoyle -> True
  Subtype.Germ -> True
  Subtype.Giant -> True
  Subtype.Giraffe -> True
  Subtype.Gith -> True
  Subtype.Glimmer -> True
  Subtype.Gnoll -> True
  Subtype.Gnome -> True
  Subtype.Goat -> True
  Subtype.Goblin -> True
  Subtype.God -> True
  Subtype.Golem -> True
  Subtype.Gorgon -> True
  Subtype.Gorn -> True
  Subtype.Graveborn -> True
  Subtype.Gremlin -> True
  Subtype.Griffin -> True
  Subtype.Guest -> True
  Subtype.Hag -> True
  Subtype.Halfling -> True
  Subtype.Hamster -> True
  Subtype.Harpy -> True
  Subtype.Hedgehog -> True
  Subtype.Hellion -> True
  Subtype.Hero -> True
  Subtype.Hippo -> True
  Subtype.Hippogriff -> True
  Subtype.Hirogen -> True
  Subtype.Homarid -> True
  Subtype.Homunculus -> True
  Subtype.Horror -> True
  Subtype.Horse -> True
  Subtype.Human -> True
  Subtype.Hydra -> True
  Subtype.Hyena -> True
  Subtype.Illusion -> True
  Subtype.Illyrian -> True
  Subtype.Imp -> True
  Subtype.Incarnation -> True
  Subtype.Inhuman -> True
  Subtype.Inkling -> True
  Subtype.Inquisitor -> True
  Subtype.Insect -> True
  Subtype.Jackal -> True
  Subtype.Jellyfish -> True
  Subtype.JemHadar -> True
  Subtype.Juggernaut -> True
  Subtype.Kangaroo -> True
  Subtype.Kavu -> True
  Subtype.Kelpien -> True
  Subtype.Kirin -> True
  Subtype.Kithkin -> True
  Subtype.Klingon -> True
  Subtype.Knight -> True
  Subtype.Kobold -> True
  Subtype.Kor -> True
  Subtype.Kraken -> True
  Subtype.Kree -> True
  Subtype.Kwejian -> True
  Subtype.Lanthanite -> True
  Subtype.Llama -> True
  Subtype.Lamia -> True
  Subtype.Lammasu -> True
  Subtype.Leech -> True
  Subtype.Lemur -> True
  Subtype.Leviathan -> True
  Subtype.Lhurgoyf -> True
  Subtype.Licid -> True
  Subtype.Lizard -> True
  Subtype.Lobster -> True
  Subtype.Manticore -> True
  Subtype.Masticore -> True
  Subtype.Medusan -> True
  Subtype.Melkotian -> True
  Subtype.Mercenary -> True
  Subtype.Merfolk -> True
  Subtype.Metathran -> True
  Subtype.Minion -> True
  Subtype.Minotaur -> True
  Subtype.Mite -> True
  Subtype.Mole -> True
  Subtype.Monger -> True
  Subtype.Mongoose -> True
  Subtype.Monk -> True
  Subtype.Monkey -> True
  Subtype.Moogle -> True
  Subtype.Moonfolk -> True
  Subtype.Mount -> True
  Subtype.Mouse -> True
  Subtype.Mutant -> True
  Subtype.Myr -> True
  Subtype.Mystic -> True
  Subtype.Nakuhl -> True
  Subtype.Nautilus -> True
  Subtype.Necron -> True
  Subtype.Nephilim -> True
  Subtype.Nightmare -> True
  Subtype.Nightstalker -> True
  Subtype.Ninja -> True
  Subtype.Noble -> True
  Subtype.Noggle -> True
  Subtype.Nomad -> True
  Subtype.Nymph -> True
  Subtype.Ocampa -> True
  Subtype.Octopus -> True
  Subtype.Officer -> True
  Subtype.Ogre -> True
  Subtype.Ooze -> True
  Subtype.Orb -> True
  Subtype.Orc -> True
  Subtype.Orgg -> True
  Subtype.Orion -> True
  Subtype.Otter -> True
  Subtype.Ouphe -> True
  Subtype.Ox -> True
  Subtype.Oyster -> True
  Subtype.Pangolin -> True
  Subtype.Peasant -> True
  Subtype.Pegasus -> True
  Subtype.Pentavite -> True
  Subtype.Performer -> True
  Subtype.Pest -> True
  Subtype.Phelddagrif -> True
  Subtype.Phoenix -> True
  Subtype.Phyrexian -> True
  Subtype.Pilot -> True
  Subtype.Pincher -> True
  Subtype.Pirate -> True
  Subtype.Plant -> True
  Subtype.Platypus -> True
  Subtype.Porcupine -> True
  Subtype.Possum -> True
  Subtype.Praetor -> True
  Subtype.Primarch -> True
  Subtype.Prism -> True
  Subtype.Processor -> True
  Subtype.Q -> True
  Subtype.Qu -> True
  Subtype.Rabbit -> True
  Subtype.Raccoon -> True
  Subtype.Ranger -> True
  Subtype.Rat -> True
  Subtype.Rebel -> True
  Subtype.Reflection -> True
  Subtype.Rhino -> True
  Subtype.Rigger -> True
  Subtype.Robot -> True
  Subtype.Rogue -> True
  Subtype.Romulan -> True
  Subtype.Sable -> True
  Subtype.Salamander -> True
  Subtype.Samurai -> True
  Subtype.Sand -> True
  Subtype.Saproling -> True
  Subtype.Satyr -> True
  Subtype.Scarecrow -> True
  Subtype.Scientist -> True
  Subtype.Scion -> True
  Subtype.Scorpion -> True
  Subtype.Scout -> True
  Subtype.Sculpture -> True
  Subtype.Seal -> True
  Subtype.Serf -> True
  Subtype.Serpent -> True
  Subtype.Servo -> True
  Subtype.Shade -> True
  Subtype.Shaman -> True
  Subtype.Shapeshifter -> True
  Subtype.Shark -> True
  Subtype.Sheep -> True
  Subtype.Shiar -> True
  Subtype.Siren -> True
  Subtype.Skeleton -> True
  Subtype.Skrull -> True
  Subtype.Skunk -> True
  Subtype.Slith -> True
  Subtype.Sliver -> True
  Subtype.Sloth -> True
  Subtype.Slug -> True
  Subtype.Snail -> True
  Subtype.Snake -> True
  Subtype.Soldier -> True
  Subtype.Soltari -> True
  Subtype.Sorcerer -> True
  Subtype.Spawn -> True
  Subtype.Specter -> True
  Subtype.Spellshaper -> True
  Subtype.Sphinx -> True
  Subtype.Spider -> True
  Subtype.Spike -> True
  Subtype.Spirit -> True
  Subtype.Splinter -> True
  Subtype.Sponge -> True
  Subtype.Spy -> True
  Subtype.Squid -> True
  Subtype.Squirrel -> True
  Subtype.Starfish -> True
  Subtype.Surrakar -> True
  Subtype.Survivor -> True
  Subtype.Symbiote -> True
  Subtype.Synth -> True
  Subtype.Talaxian -> True
  Subtype.Talosian -> True
  Subtype.Tamarian -> True
  Subtype.Tellarite -> True
  Subtype.Tentacle -> True
  Subtype.Tetravite -> True
  Subtype.Thalakos -> True
  Subtype.Tholian -> True
  Subtype.Thopter -> True
  Subtype.Thrull -> True
  Subtype.Tiefling -> True
  Subtype.TimeLord -> True
  Subtype.Tosk -> True
  Subtype.Toy -> True
  Subtype.Treefolk -> True
  Subtype.Tribble -> True
  Subtype.Trill -> True
  Subtype.Trilobite -> True
  Subtype.Triskelavite -> True
  Subtype.Troll -> True
  Subtype.Turtle -> True
  Subtype.Tyranid -> True
  Subtype.Unicorn -> True
  Subtype.Utrom -> True
  Subtype.Vampire -> True
  Subtype.Varmint -> True
  Subtype.VauNAkat -> True
  Subtype.Vedalken -> True
  Subtype.Villain -> True
  Subtype.Volver -> True
  Subtype.Vorta -> True
  Subtype.Vulcan -> True
  Subtype.Wall -> True
  Subtype.Walrus -> True
  Subtype.Warlock -> True
  Subtype.Warrior -> True
  Subtype.Weasel -> True
  Subtype.Weird -> True
  Subtype.Werewolf -> True
  Subtype.Whale -> True
  Subtype.Wizard -> True
  Subtype.Wolf -> True
  Subtype.Wolverine -> True
  Subtype.Wombat -> True
  Subtype.Worm -> True
  Subtype.Wraith -> True
  Subtype.Wurm -> True
  Subtype.Xindi -> True
  Subtype.Yeti -> True
  Subtype.Zombie -> True
  Subtype.Zubera -> True
  _ -> False

-- | CR 205.3m's list as a SET -- what CR 702.73a's "every creature type" means.
--
-- Sieved out of the Subtype enumeration through isCreatureType rather than
-- written out, so it cannot disagree with isCreatureType above; a subtype
-- added there joins this set in the same edit. That is the opposite call from
-- Parun.Engine.Mana's five colours, and the reason is size: CR 105.1 names five,
-- where CR 205.3m names hundreds and parun already holds the list once.
everyCreatureType :: Set.Set Subtype.Subtype
everyCreatureType = Set.fromList (filter isCreatureType [minBound ..])

-- | CR 205.3: the card types whose subtype list this subtype belongs to. CR
-- 205.1a's removal clause is one caller -- a subtype stays with an object only
-- while the object still has one of the card types its family correlates with
-- -- and CR 205.3d's rejection clause is the other direction of the same
-- question; Parun.Engine.Projection.correspondsTo asks both through this.
--
-- A SET rather than one card type, because two families are shared: CR 205.3m
-- gives the creature types to creatures and kindreds alike, and CR 205.3k the
-- spell types to instants and sorceries. A single answer would have to pick one
-- and would strip a Kindred permanent's creature types. Spacecraft is the one
-- word two unshared families both list (CR 205.3g, 205.3n).
--
-- The two big families delegate rather than restate. isCreatureType and
-- isLandType already hold CR 205.3m's and CR 205.3i's lists, and everyCreatureType
-- makes the point in the other direction: a second hand-kept copy is free to
-- drift.
--
-- The fallthrough answers with the EMPTY set, which the caller reads as "no
-- family known, so no card type can strip it" -- the conservative direction, and
-- isLandType's own posture toward a subtype it does not name. Unreachable today:
-- the arms below plus the two guards cover every constructor, and
-- Parun.SubtypeSpec holds each family to its CR 205.3 list.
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
      Subtype.Lander -> Set.singleton CardType.Artifact
      Subtype.Map -> Set.singleton CardType.Artifact
      Subtype.Mutagen -> Set.singleton CardType.Artifact
      Subtype.Powerstone -> Set.singleton CardType.Artifact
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
      Subtype.Dellian -> Set.singleton CardType.Planeswalker
      Subtype.Dihada -> Set.singleton CardType.Planeswalker
      Subtype.Domri -> Set.singleton CardType.Planeswalker
      Subtype.Dovin -> Set.singleton CardType.Planeswalker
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
      Subtype.Minsc -> Set.singleton CardType.Planeswalker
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
      Subtype.Zariel -> Set.singleton CardType.Planeswalker
      -- CR 205.3n's planar types.
      Subtype.TheAbyss -> Set.singleton CardType.Plane
      Subtype.Alara -> Set.singleton CardType.Plane
      Subtype.AlfavaMetraxis -> Set.singleton CardType.Plane
      Subtype.Amonkhet -> Set.singleton CardType.Plane
      Subtype.AndrozaniMinor -> Set.singleton CardType.Plane
      Subtype.Antausia -> Set.singleton CardType.Plane
      Subtype.Apalapucia -> Set.singleton CardType.Plane
      Subtype.Arcavios -> Set.singleton CardType.Plane
      Subtype.Arkhos -> Set.singleton CardType.Plane
      Subtype.Avishkar -> Set.singleton CardType.Plane
      Subtype.Azgol -> Set.singleton CardType.Plane
      Subtype.Belenon -> Set.singleton CardType.Plane
      Subtype.BolassMeditationRealm -> Set.singleton CardType.Plane
      Subtype.Capenna -> Set.singleton CardType.Plane
      Subtype.Cridhe -> Set.singleton CardType.Plane
      Subtype.TheDalekAsylum -> Set.singleton CardType.Plane
      Subtype.Darillium -> Set.singleton CardType.Plane
      Subtype.Dominaria -> Set.singleton CardType.Plane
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
      Subtype.Mars -> Set.singleton CardType.Plane
      Subtype.Mercadia -> Set.singleton CardType.Plane
      Subtype.Mirrodin -> Set.singleton CardType.Plane
      Subtype.Moag -> Set.singleton CardType.Plane
      Subtype.Mongseng -> Set.singleton CardType.Plane
      Subtype.Moon -> Set.singleton CardType.Plane
      Subtype.Muraganda -> Set.singleton CardType.Plane
      Subtype.Necros -> Set.singleton CardType.Plane
      Subtype.NewEarth -> Set.singleton CardType.Plane
      Subtype.NewPhyrexia -> Set.singleton CardType.Plane
      Subtype.OutsideMuttersSpiral -> Set.singleton CardType.Plane
      Subtype.Phyrexia -> Set.singleton CardType.Plane
      Subtype.Pyrulea -> Set.singleton CardType.Plane
      Subtype.Rabiah -> Set.singleton CardType.Plane
      Subtype.Rath -> Set.singleton CardType.Plane
      Subtype.Ravnica -> Set.singleton CardType.Plane
      Subtype.Regatha -> Set.singleton CardType.Plane
      Subtype.Segovia -> Set.singleton CardType.Plane
      Subtype.SerrasRealm -> Set.singleton CardType.Plane
      Subtype.Shadowmoor -> Set.singleton CardType.Plane
      Subtype.Shandalar -> Set.singleton CardType.Plane
      Subtype.Shenmeng -> Set.singleton CardType.Plane
      Subtype.Skaro -> Set.singleton CardType.Plane
      Subtype.Tarkir -> Set.singleton CardType.Plane
      Subtype.Theros -> Set.singleton CardType.Plane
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
      -- CR 205.3k: instants and sorceries SHARE the spell types, so a spell
      -- type answers with both.
      Subtype.Adventure -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Arcane -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Lesson -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Omen -> Set.fromList [CardType.Instant, CardType.Sorcery]
      Subtype.Trap -> Set.fromList [CardType.Instant, CardType.Sorcery]
      _ -> Set.empty
