{-# LANGUAGE Safe #-}

-- The wordings only one card has, each a fixed phrase and what it means, read and
-- worded like any other. docs/agents/card-data-tools.md says what earns an entry,
-- and Parun.OracleReadingSpec holds each to it.
module Parun.Oracle.Syntax.PhraseBook where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.Zone as Zone

-- | What a phrase stands for, by the place in the grammar it is offered at.
data Meaning
  = -- | A number: "where X is ...".
    Amount Quantity.Quantity
  | -- | A condition, after its "if" or "as long as".
    Asked Condition.Condition
  | -- | What is said of an object after its noun, one conjunct of its filter: one
    -- that is no disjunction is worded only once Noun.isQualifier knows it.
    Described (Filter.Filter Keyword.Keyword)
  | -- | An event, after its "when" or "whenever".
    Happens TriggerCondition.TriggerCondition
  | -- | An instruction.
    Instructed [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
  | -- | The set a card of the reference is picked from, by its code
    -- (Parun.Types.FromReference).
    FromSet Text.Text
  deriving (Eq, Ord, Show)

data Entry = MkEntry
  { -- | Cased as it reads in the middle of a sentence, the source being "~".
    phrase :: Text.Text,
    meaning :: Meaning
  }
  deriving (Eq, Ord, Show)

entries :: [Entry]
entries =
  [ entry "a Faerie is championed with ~" . Happens . TriggerCondition.CausedBy $
      CausedBy.MkCausedBy
        { CausedBy.controller = PlayerRelation.AnyPlayer,
          CausedBy.toController = False,
          CausedBy.sourceKeyword = Just KeywordFamily.Champion,
          CausedBy.sourceKind = Nothing,
          CausedBy.sourceFilter = Nothing,
          CausedBy.condition =
            TriggerCondition.Leaves
              LeavesTrigger.defaultValue
                { LeavesTrigger.permanent = LeavingPermanent.Matching (Filter.HasSubtype Subtype.Faerie),
                  LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Exile PlayerRelation.AnyPlayer)
                }
        },
    entry "a land's ability causes you to add one or more mana of the chosen color" (Happens (TriggerCondition.AbilityAddsMana AbilityAddsMana.MkAbilityAddsMana {AbilityAddsMana.player = PlayerRelation.You, AbilityAddsMana.source = Filter.HasCardType CardType.Land, AbilityAddsMana.mana = ManaSpecification.ChosenColor})),
    entry "as you cast spells from your hand this turn, they gain cascade" $
      Instructed
        [ Effect.AffectPlayers
            AffectPlayers.MkAffectPlayers
              { AffectPlayers.duration = Duration.UntilEndOfTurn,
                AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
                AffectPlayers.effect = PlayerEffect.SpellsYouCast (Filter.And [Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)]) [Keyword.Cascade]
              }
        ],
    entry "counter all abilities your opponents control" $
      Instructed [Effect.Counter Counter.MkCounter {Counter.ref = ObjectRef.EachAbility (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)), Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing}],
    -- CR 702.122c.
    entry "crewed by ~ this turn" (Described (Filter.ActedOnThisTurn (ActedOn.MkActedOn PairedAction.Crew Actor.Source))),
    -- CR 608.2i.
    entry "dealt damage this turn by a Spider you controlled" (Described (Past.damaged Nothing (Just (Filter.And [Filter.HasSubtype Subtype.Spider, Filter.IsInZone Zone.Battlefield, yours])) False)),
    entry "from the Lorwyn Eclipsed expansion" (FromSet (Text.pack "ECL")),
    entry "it was the second spell you cast this turn" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = you, CastFrom.from = Nothing, CastFrom.ordinal = Just 2})
        Comparison.AtLeast
        (Quantity.Literal 1),
    entry "a land you control enters from anywhere other than your hand" . Happens . TriggerCondition.Enters . EntersTrigger.matching $
      Filter.And
        [ Filter.HasCardType CardType.Land,
          yours,
          Filter.Not (Filter.And [Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.singleton Zone.Hand, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)])
        ],
    entry "one or more other cards are put into exile from anywhere" . Happens $
      TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Exile) {PutIntoZoneTrigger.card = ActingPermanent.Matching (Filter.And [Filter.IsCard, Filter.Not Filter.IsSource]), PutIntoZoneTrigger.batching = Batching.OneOrMore},
    entry "put four time counters on each of those cards that has suspend" $
      Instructed [Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.Time, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 4, PutCounters.ref = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = SlotName.MkSlotName (Text.pack "exiled"), EachCardFromAmong.filter = Filter.HasKeywordFamily KeywordFamily.Suspend}, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}],
    entry "that blocked or was blocked this turn" . Described $
      Filter.Or
        [ Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Blocked (Just (Filter.And []))),
          Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.BlockedBy Nothing)
        ],
    -- CR 106.3.
    entry "that mana from a Treasure was spent to cast" (Described (Filter.TagWasSpent (ProductionTag.Subtype Subtype.Treasure))),
    -- CR 500.9.
    entry "that player gets an additional upkeep step after this step" (Instructed [Effect.AddStep (Phase.Beginning BeginningStep.Upkeep)]),
    entry "that's an artifact or that has mana value 3 or less" (Described (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal 3))])),
    entry "the number of turns you have begun" (Amount (Quantity.TurnsBegun TurnKind.AnyTurn you)),
    entry "they attacked you and/or a planeswalker you control" . Asked . Condition.Compares $
      let attacked kind = Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.Attacked (Just kind) (Just PlayerRelation.You) Nothing)
       in Compares.MkCompares
            (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.InSlot Trigger.attackingPlayer)) (Filter.Or (fmap attacked [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) Aggregation.Members))
            Comparison.AtLeast
            (Quantity.Literal 1),
    -- CR 310.9e, with "each opponent" before it.
    entry "they protect" (Described (Filter.HeldBy Holder.Protector (ControllerRelation.Related PlayerRelation.Opponent))),
    -- CR 202.3.
    entry "with equal or lesser mana value than that spell" (Described (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.OfBound (BoundMeasure.MkBoundMeasure Trigger.castSpell Measure.ManaValue))))),
    -- CR 208.1, CR 202.3.
    entry "with power, toughness, or mana value 4" (Described (Filter.Or (fmap (\m -> Filter.Measures (Measures.MkMeasures m Comparison.Exactly (Operand.Literal 4))) [Measure.Power, Measure.Toughness, Measure.ManaValue]))),
    entry "you discard one or more cards at random, select one or more targets at random, choose one or more modes at random, flip one or more coins, or roll one or more dice" . Happens $
      TriggerCondition.AnyOf (fmap acts [PlayerAction.DiscardAtRandom, PlayerAction.SelectTargetAtRandom, PlayerAction.ChooseModeAtRandom, PlayerAction.FlipCoin, PlayerAction.RollDice]),
    entry "you and those players each draw a card, then discard a card at random" $
      let everyone = PlayerRef.Together (you :| [PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "thoseAttackedPlayers"))])
       in Instructed
            [ Effect.Draw Draw.MkDraw {Draw.player = everyone, Draw.quantity = Quantity.Literal 1, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False},
              Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Hand, RandomCard.player = everyone, RandomCard.filter = Filter.And [], RandomCard.count = Quantity.Literal 1}, TheseDiscard.discarded = Nothing})
            ],
    entry "you may play those cards until the end of your next turn. mana of any type can be spent to cast spells this way" $
      Instructed
        [ Effect.GrantPlayFromExile
            GrantPlayFromExile.MkGrantPlayFromExile
              { GrantPlayFromExile.duration = Duration.UntilEndOfYourNextTurn,
                GrantPlayFromExile.player = you,
                GrantPlayFromExile.ref = ObjectRef.InSlot Target.becameSlot,
                GrantPlayFromExile.spending = ManaSpending.AnyType,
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
        ],
    -- CR 706.1a.
    entry "you roll a die's highest natural result" . Happens $
      TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.Exactly, RollTrigger.result = RolledNumber.Highest, RollTrigger.roll = RollKind.AnyRoll, RollTrigger.reading = RollReading.NaturalResult}
  ]

entry :: String -> Meaning -> Entry
entry = MkEntry . Text.pack

yours :: Filter.Filter Keyword.Keyword
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)

acts :: PlayerAction.PlayerAction -> TriggerCondition.TriggerCondition
acts action = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = PlayerRelation.You, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime)

you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

amounts :: Grammar.Grammar Scope.Scope Quantity.Quantity
amounts = offered (\m -> case m of Amount q -> Just q; _ -> Nothing)

conditions :: Grammar.Grammar Scope.Scope Condition.Condition
conditions = offered (\m -> case m of Asked c -> Just c; _ -> Nothing)

descriptions :: Grammar.Grammar Scope.Scope (Filter.Filter Keyword.Keyword)
descriptions = offered (\m -> case m of Described f -> Just f; _ -> Nothing)

events :: Grammar.Grammar Scope.Scope TriggerCondition.TriggerCondition
events = offered (\m -> case m of Happens c -> Just c; _ -> Nothing)

instructions :: Grammar.Grammar Scope.Scope [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
instructions = offered (\m -> case m of Instructed es -> Just es; _ -> Nothing)

sets :: Grammar.Grammar Scope.Scope Text.Text
sets = offered (\m -> case m of FromSet code -> Just code; _ -> Nothing)

-- | The entries of one kind. 'Grammar.rather' puts them after the grammar's own
-- wordings.
offered :: (Ord a) => (Meaning -> Maybe a) -> Grammar.Grammar Scope.Scope a
offered kind =
  let kept = Maybe.mapMaybe (\e -> fmap ((,) (phrase e)) (kind (meaning e))) entries
      meanings = Map.fromList kept
      phrases = Map.fromList (fmap (\(p, a) -> (a, p)) kept)
   in Grammar.partial (\p -> Map.lookup p meanings) (\a -> Map.lookup a phrases)
        . Grammar.admitting (\s p -> Scope.forgone s /= Just p)
        $ Grammar.spelled (fmap (\(p, _) -> (p, p)) kept)
