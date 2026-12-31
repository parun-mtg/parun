{-# LANGUAGE Safe #-}

-- The wordings only one card has, each a fixed phrase and what it means, read and
-- worded like any other. docs/agents/card-data-tools.md says what earns an entry,
-- and Parun.OracleReadingSpec holds each to it.
module Parun.Oracle.Syntax.PhraseBook where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerCondition as TriggerCondition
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
    entry "counter all abilities your opponents control" $
      Instructed [Effect.Counter Counter.MkCounter {Counter.ref = ObjectRef.EachAbility (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)), Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing}],
    entry "choose a card name that hasn't been chosen from among Disenchant, Braingeyser, Terror, Shivan Dragon, Regrowth, and Black Lotus. create a copy of the card with the chosen name. you may cast the copy" $
      Instructed
        [ Effect.OfferNamedCopy
            OfferNamedCopy.MkOfferNamedCopy
              { OfferNamedCopy.names = NamedCopySource.Unchosen (fmap (CardName.MkCardName . Text.pack) ("Disenchant" NonEmpty.:| ["Braingeyser", "Terror", "Shivan Dragon", "Regrowth", "Black Lotus"])),
                OfferNamedCopy.count = 1,
                OfferNamedCopy.offer = casting,
                OfferNamedCopy.payGate = Nothing,
                OfferNamedCopy.choice = CopyChoice.CastOne
              }
        ],
    entry "it was the second spell you cast this turn" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = you, CastFrom.from = Nothing, CastFrom.ordinal = Just 2})
        Comparison.AtLeast
        (Quantity.Literal 1),
    entry "of the other type" . Described $
      Filter.Or (fmap (\kind -> Filter.And [Filter.HasCardType kind, Filter.Not (Filter.Shares (Trait.CardType (Just (Set.singleton kind))) (Anchor.Bound Nothing (slot "thatSpell")))]) [CardType.Instant, CardType.Sorcery]),
    entry "put any of those cards you didn't play into your graveyard" $
      Instructed [moving Zone.Graveyard (ObjectRef.InSlot (slot "exiled")) (Just Zone.Exile) LibraryPlacement.defaultValue],
    entry "put the exiled instant and sorcery cards that weren't cast this way into your hand and the rest on the bottom of your library in a random order" $
      Instructed
        [ moving Zone.Hand (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (slot "exiled") (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]))) Nothing LibraryPlacement.defaultValue,
          moving Zone.Library (ObjectRef.InSlot (slot "exiled")) Nothing (LibraryPlacement.RandomOrder LibraryPosition.Bottom)
        ],
    entry "that blocked or was blocked this turn" . Described $
      Filter.Or
        [ Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Blocked (Just (Filter.And []))),
          Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.BlockedBy Nothing)
        ],
    entry "the number of turns you have begun" (Amount (Quantity.TurnsBegun TurnKind.AnyTurn you)),
    entry "until end of turn, that creature's controller may play that card and they may spend mana as though it were mana of any color to cast that spell" $
      Instructed
        [ Effect.GrantPlayFromExile
            GrantPlayFromExile.MkGrantPlayFromExile
              { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
                GrantPlayFromExile.player = PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "thatDamager"),
                GrantPlayFromExile.ref = ObjectRef.InSlot (slot "exiled"),
                GrantPlayFromExile.spending = ManaSpending.AnyColor ManaFilter.Any,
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
    entry "you may play a land from the top of your library or cast a spell with mana value less than or equal to the damage dealt from the top of your library without paying its mana cost" $
      Instructed
        [ Effect.OfferCast
            (offering (slot "looked"))
              { OfferCast.verb = PermissionVerb.Play,
                OfferCast.offer = casting {CastOffer.withoutPayingManaCost = True, CastOffer.restriction = Just (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.AmountInSlot (slot "thatMuch"))))}
              }
        ]
  ]

-- | The slot an instruction or an event before the phrase put it in, by the name
-- the grammar gives it.
slot :: String -> SlotName.SlotName
slot = SlotName.MkSlotName . Text.pack

-- | An offer to cast what the slot holds, for its cost.
offering :: SlotName.SlotName -> OfferCast.OfferCast
offering held = OfferCast.MkOfferCast {OfferCast.ref = Just (ObjectRef.InSlot held), OfferCast.outsideTheGame = False, OfferCast.caster = you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = casting, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.slot = Nothing}

casting :: CastOffer.CastOffer
casting = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = False, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing}

moving :: Zone.Zone -> ObjectRef.ObjectRef -> Maybe Zone.Zone -> LibraryPlacement.LibraryPlacement -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
moving zone ref origin placement = Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ref, MoveToZone.zone = zone, MoveToZone.riders = EntryRiders.defaultValue, MoveToZone.slot = Nothing, MoveToZone.origin = origin, MoveToZone.placement = placement, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}

entry :: String -> Meaning -> Entry
entry = MkEntry . Text.pack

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
