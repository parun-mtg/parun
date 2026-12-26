{-# LANGUAGE Safe #-}

-- The tokens the rules define, which an instruction creates by name alone
-- (CR 111.10): "create a Treasure token".
module Parun.Oracle.Predefined where

import qualified Control.Monad as Monad
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Face as Face
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

type Ability = ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)

-- | The predefined tokens some card creates by name, but for the Roles, each
-- under its name.
tokens :: [(Text.Text, Card.Card)]
tokens =
  let sacrificed = [CostComponent.TapThis, CostComponent.SacrificeThis]
      discard = CostComponent.DiscardCards DiscardCards.MkDiscardCards {DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 1), DiscardCards.whichCards = Filter.And [], DiscardCards.selection = CardSelection.ByChoice, DiscardCards.sharing = Nothing, DiscardCards.differentIn = Set.empty}
      artifact subtype = named CardType.Artifact subtype []
      named kind subtype keywords abilities = (Subtype.subtypeWord subtype, card Layout.Normal (face kind subtype keywords abilities :| []))
      sorcery a = a {ActivatedAbility.restrictions = [ActivationRestriction.SorcerySpeed]}
   in [ artifact Subtype.Treasure [ability 0 sacrificed [[anyColor]]],
        artifact Subtype.Food [ability 2 sacrificed [[Effect.GainLife (PlayerQuantity.MkPlayerQuantity you (Quantity.Literal 3))]]],
        artifact Subtype.Gold [ability 0 [CostComponent.SacrificeThis] [[anyColor]]],
        named CardType.Enchantment Subtype.Shard [] [ability 2 [CostComponent.SacrificeThis] [[Effect.Scry (PlayerQuantity.MkPlayerQuantity you (Quantity.Literal 1))], [draw]]],
        (Subtype.subtypeWord Subtype.Clue, clue),
        artifact Subtype.Blood [ability 1 [CostComponent.TapThis, discard, CostComponent.SacrificeThis] [[draw]]],
        artifact Subtype.Powerstone [ability 0 [CostComponent.TapThis] [[notForSpells]]],
        artifact Subtype.Map [sorcery (targeting (Just yours) (ability 1 sacrificed [[Effect.Explore (ObjectRef.InSlot target)]]))],
        artifact Subtype.Junk [sorcery (ability 0 sacrificed [[exileTop, playExiled]])],
        artifact Subtype.Lander [ability 2 sacrificed [[fetch]]],
        artifact Subtype.Mutagen [sorcery (targeting Nothing (ability 1 sacrificed [[grow]]))],
        named CardType.Artifact Subtype.Vibranium [Keyword.Indestructible] [ability 0 [CostComponent.TapThis] [[notForSpells]]],
        (Text.pack "Walker", walker)
      ]

-- | CR 111.10d's Walker.
walker :: Card.Card
walker =
  let line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton CardType.Creature, TypeLine.subtypes = [Subtype.Zombie]}
      name = CardName.MkCardName (Text.pack "Walker")
   in card Layout.Normal (Face.bare name Nothing Nothing (Set.singleton Color.Black) line (Just (Power.MkPower (Quantity.Literal 2))) (Just (Toughness.MkToughness (Quantity.Literal 2))) Map.empty :| [])

-- | What investigating creates (CR 701.16a, CR 111.10f).
clue :: Card.Card
clue = card Layout.Normal (face CardType.Artifact Subtype.Clue [] [ability 2 [CostComponent.SacrificeThis] [[draw]]] :| [])

-- | What incubating creates (CR 701.53a, CR 111.10i).
incubator :: Card.Card
incubator =
  let front = face CardType.Artifact Subtype.Incubator [] [ability 2 [] [[Effect.Transform (ObjectRef.InSlot Target.selfSlot)]]]
      line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.fromList [CardType.Artifact, CardType.Creature], TypeLine.subtypes = [Subtype.Phyrexian]}
      back = Face.bare (CardName.MkCardName (Text.pack "Phyrexian Token")) Nothing Nothing Set.empty line (Just (Power.MkPower (Quantity.Literal 0))) (Just (Toughness.MkToughness (Quantity.Literal 0))) Map.empty
   in card Layout.Transforming (front :| [back])

card :: Layout.Layout -> NonEmpty (Face.Type.Face Card.Card) -> Card.Card
card layout faces = Card.MkCard {Card.synthetic = False, Card.layout = layout, Card.faces = faces}

-- | A colorless face of one type and subtype, named for the latter (CR 111.4).
face :: CardType.CardType -> Subtype.Subtype -> [Keyword.Keyword] -> [Ability] -> Face.Type.Face Card.Card
face kind subtype keywords abilities =
  let line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton kind, TypeLine.subtypes = [subtype]}
      name = CardName.MkCardName (Subtype.subtypeWord subtype <> Text.pack " Token")
   in (Face.bare name Nothing Nothing Set.empty line Nothing Nothing (Map.fromList (fmap (\k -> (k, 1)) keywords))) {Face.Type.activatedAbilities = abilities}

-- | An ability costing so much generic mana and the rest given, with a clause for
-- each list of effects.
ability :: Natural.Natural -> [CostComponent.CostComponent Keyword.Keyword] -> [[Effect]] -> Ability
ability generic components clauses =
  let clause effects = Clause.MkClause {Clause.ifTaken = Nothing, Clause.condition = Nothing, Clause.orElse = Nothing, Clause.optionality = Optionality.Mandatory, Clause.payGate = Nothing, Clause.simultaneous = False, Clause.effects = Seq.fromList effects}
      mode = Mode.MkMode {Mode.clauses = Seq.fromList (fmap clause clauses), Mode.targetSlots = Map.empty}
   in ActivatedAbility.MkActivatedAbility
        { ActivatedAbility.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost (Monad.guard (generic > 0) *> [ManaSymbol.Generic generic])), Cost.components = components},
          ActivatedAbility.costChoices = [],
          ActivatedAbility.maximumX = [],
          ActivatedAbility.definedX = Nothing,
          ActivatedAbility.modal = Modal.MkModal {Modal.modes = Seq.singleton mode, Modal.selection = ModeSelection.ChooseExactly 1, Modal.memory = ModeMemory.NoMemory, Modal.shared = Seq.empty},
          ActivatedAbility.restrictions = [],
          ActivatedAbility.activator = Activator.Related PlayerRelation.You,
          ActivatedAbility.condition = Nothing,
          ActivatedAbility.name = Nothing,
          ActivatedAbility.keyword = Nothing,
          ActivatedAbility.copyability = Copyability.Copyable,
          ActivatedAbility.chosenPlayer = Nothing
        }

-- | The ability with one target creature.
targeting :: Maybe (Filter.Filter Keyword.Keyword) -> Ability -> Ability
targeting f a =
  let slots = Map.singleton target (TargetSlot.required Pool.Creatures f)
      modal = ActivatedAbility.modal a
   in a {ActivatedAbility.modal = modal {Modal.modes = fmap (\m -> m {Mode.targetSlots = slots}) (Modal.modes modal)}}

you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

target, exiled :: SlotName.SlotName
target = SlotName.MkSlotName (Text.pack "target")
exiled = SlotName.MkSlotName (Text.pack "exiled")

yours :: Filter.Filter Keyword.Keyword
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)

draw, anyColor, notForSpells, exileTop, playExiled, fetch, grow :: Effect
draw = Effect.Draw Draw.MkDraw {Draw.player = you, Draw.quantity = Quantity.Literal 1, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing}
anyColor = mana (ManaProduction.AnyColor ColorSpread.OneColor) Nothing
-- "This mana can't be spent to cast a nonartifact spell."
notForSpells = mana (ManaProduction.OfType ManaType.Colorless) (Just (ManaRestriction.onlyCasts (Filter.Not (Filter.HasCardType CardType.Artifact))) {ManaRestriction.prohibits = True})
exileTop =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = you, TopOfLibrary.count = Quantity.Literal 1, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Top},
        MoveToZone.zone = Zone.Exile,
        MoveToZone.riders = EntryRiders.defaultValue,
        MoveToZone.slot = Just exiled,
        MoveToZone.origin = Nothing,
        MoveToZone.placement = LibraryPlacement.defaultValue,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }
playExiled =
  Effect.GrantPlayFromExile
    GrantPlayFromExile.MkGrantPlayFromExile
      { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
        GrantPlayFromExile.player = you,
        GrantPlayFromExile.ref = ObjectRef.InSlot exiled,
        GrantPlayFromExile.spending = ManaSpending.AsProduced,
        GrantPlayFromExile.alternativeCost = Nothing,
        GrantPlayFromExile.condition = Nothing,
        GrantPlayFromExile.verb = PermissionVerb.Play,
        GrantPlayFromExile.increase = 0,
        GrantPlayFromExile.increaseUnless = Nothing,
        GrantPlayFromExile.landEnters = TapState.Untapped,
        GrantPlayFromExile.spellEnters = TapState.Untapped,
        GrantPlayFromExile.upTo = Nothing,
        GrantPlayFromExile.keywords = [],
        GrantPlayFromExile.zone = GrantZone.Exile,
        GrantPlayFromExile.matching = Filter.And []
      }
fetch =
  Effect.Search
    Search.MkSearch
      { Search.searcher = you,
        Search.owner = you,
        Search.zones = Set.singleton Zone.Library,
        Search.outsideTheGame = False,
        Search.quantity = Just (Quantity.Literal 1),
        Search.filter = Filter.And [Filter.HasCardType CardType.Land, Filter.HasSupertype Supertype.Basic],
        Search.descriptions = Seq.empty,
        Search.upTo = False,
        Search.destination = SearchDestination.BattlefieldTapped,
        Search.counters = Map.empty,
        Search.under = Nothing,
        Search.subject = Nothing,
        Search.slot = Nothing,
        Search.handSlot = Nothing,
        Search.librarySlot = Nothing,
        Search.differentIn = Set.empty,
        Search.exactly = False,
        Search.andOr = False,
        Search.portion = Nothing,
        Search.selection = CardSelection.ByChoice,
        Search.total = Nothing,
        Search.sharing = Nothing
      }
grow =
  Effect.PutCounters
    PutCounters.MkPutCounters
      { PutCounters.kind = CounterKind.PlusOnePlusOne,
        PutCounters.alternatives = [],
        PutCounters.quantity = Quantity.Literal 1,
        PutCounters.ref = ObjectRef.InSlot target,
        PutCounters.totalAtMost = Nothing,
        PutCounters.slot = Nothing,
        PutCounters.putter = Nothing,
        PutCounters.also = []
      }

mana :: ManaProduction.ManaProduction -> Maybe ManaRestriction.ManaRestriction -> Effect
mana production restriction =
  Effect.AddMana
    ManaAddition.MkManaAddition
      { ManaAddition.player = you,
        ManaAddition.production = production,
        ManaAddition.count = Quantity.Literal 1,
        ManaAddition.retention = ManaRetention.Ordinary,
        ManaAddition.restriction = restriction,
        ManaAddition.rider = Nothing,
        ManaAddition.whenSpent = Nothing,
        ManaAddition.choosesColor = False
      }
