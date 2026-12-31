{-# LANGUAGE Safe #-}

-- The wordings only one card has, each a fixed phrase and what it means, read and
-- worded like any other. docs/agents/card-data-tools.md says what earns an entry,
-- and Parun.OracleReadingSpec holds each to it.
module Parun.Oracle.Syntax.PhraseBook where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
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
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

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
    meaning :: Meaning,
    -- | The slots it reads, which the words before it filled.
    heeds :: [SlotName.SlotName]
  }
  deriving (Eq, Ord, Show)

entries :: [Entry]
entries =
  [ after [slot "permanent"] "activated abilities of that permanent can't be activated this turn" $
      Instructed [Effect.Prohibit Prohibit.MkProhibit {Prohibit.duration = Duration.UntilEndOfTurn, Prohibit.affected = RestrictedCreatures.Named (ObjectRef.InSlot (slot "permanent")), Prohibit.what = Prohibition.Activate}],
    after [destroyed] "a permanent you controlled or a token was destroyed this way" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound destroyed, Count.filter = Filter.Or [yours, Filter.IsToken], Count.aggregation = Aggregation.Members})
        Comparison.AtLeast
        (Quantity.Literal 1),
    after [exiled] "an opponent chooses a nonland card exiled this way. you may cast up to two spells from among the other cards exiled this way without paying their mana costs" $
      let nonland = Filter.Not (Filter.HasCardType CardType.Land)
          picks = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.And [Filter.IsBound exiled, nonland], ChosenPermanents.chooser = PlayerRef.Relative PlayerRelation.Opponent, ChosenPermanents.count = HowMany.one, ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Exile, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}
       in Instructed
            [ Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = picks, ChoosePermanents.slot = chosen, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False},
              Effect.OfferCast (casting (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong exiled (Filter.Not (Filter.IsBound chosen))))) {OfferCast.repetition = CastRepetition.UpTo UpToCasts.MkUpToCasts {UpToCasts.casts = Quantity.Literal 2, UpToCasts.total = Nothing}}
            ],
    after [exiled] "choose an instant or sorcery card exiled this way and copy it three times. you may cast the copies without paying their mana costs" $
      let copy = Effect.OfferCast (casting (ObjectRef.InSlot chosen)) {OfferCast.copied = True}
       in Instructed [loop (ObjectRef.ChosenCardFromAmong (among exiled (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]))) chosen True [copy, copy, copy]],
    after [destroyed] "for each permanent destroyed this way, its controller reveals cards from the top of their library until an artifact or creature card is revealed and exiles that card. those players put the exiled cards onto the battlefield, then shuffle" $
      let victim = slot "victim"
          revealed = slot "revealed"
          sought = Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Creature]
          whose = PlayerRef.HolderOfBound Holder.Controller Hop.Itself victim
          exiledCards = slot "exiledCards"
          walked = ObjectRef.TopOfLibraryUntil TopOfLibraryUntil.MkTopOfLibraryUntil {TopOfLibraryUntil.player = whose, TopOfLibraryUntil.filter = sought, TopOfLibraryUntil.weight = Quantity.Literal 1, TopOfLibraryUntil.count = Quantity.Literal 1, TopOfLibraryUntil.cap = Nothing, TopOfLibraryUntil.deck = Nothing}
       in Instructed
            [ loop
                (ObjectRef.InSlot destroyed)
                victim
                True
                [ Effect.Reveal Reveal.MkReveal {Reveal.ref = walked, Reveal.slot = Just revealed, Reveal.revealer = Nothing},
                  moving (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong revealed sought)) Zone.Exile (Just exiledCards) EntryRiders.defaultValue
                ],
              moving (ObjectRef.InSlot exiledCards) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner},
              Effect.Shuffle (PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (destroyed :| []))
            ],
    after [destroyed] "for each player who controlled a permanent destroyed this way, search your library for a basic land card or a Desert card. put those cards onto the battlefield tapped, then shuffle" $
      let held = Filter.HoldsBoundAtLeast HoldsBound.MkHoldsBound {HoldsBound.holder = Holder.Controller, HoldsBound.reading = BoundReading.AsBound, HoldsBound.atLeast = 1, HoldsBound.slot = destroyed, HoldsBound.filter = Filter.And []}
       in Instructed
            [ Effect.Search
                Search.MkSearch
                  { Search.searcher = you,
                    Search.owner = you,
                    Search.zones = Set.singleton Zone.Library,
                    Search.outsideTheGame = False,
                    Search.quantity = Just (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.AnyPlayer), Count.filter = held, Count.aggregation = Aggregation.Members}),
                    Search.filter = Filter.Or [Filter.And [Filter.HasCardType CardType.Land, Filter.HasSupertype Supertype.Basic], Filter.HasSubtype Subtype.Desert],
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
            ],
    after [exiled] "each player discards their hand and returns to their hand each card they exiled this way" $
      Instructed
        [ Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = everywhere, EachCardInHiddenZone.filter = Nothing}, TheseDiscard.discarded = Nothing}),
          moving (ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Just (Filter.IsBound exiled), EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}) Zone.Hand Nothing EntryRiders.defaultValue
        ],
    after [discarded] "each player who discarded a card with the greatest mana value among cards discarded this way loses life equal to that mana value" $
      let leaders = slot "leaders"
          greatest = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound discarded, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest (Quantity.Measure Measure.ManaValue)}
       in Instructed
            [ Effect.BindLeaders BindLeaders.MkBindLeaders {BindLeaders.among = discarded, BindLeaders.measure = Measure.ManaValue, BindLeaders.slot = leaders},
              Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.EachInSlot leaders, LifeLoss.quantity = greatest, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}
            ],
    entry "a Faerie is championed with ~" . Happens . TriggerCondition.CausedBy $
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
    entry "counter all abilities your opponents control" $
      Instructed [Effect.Counter Counter.MkCounter {Counter.ref = ObjectRef.EachAbility (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)), Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing}],
    -- CR 702.122c.
    entry "crewed by ~ this turn" (Described (Filter.ActedOnThisTurn (ActedOn.MkActedOn PairedAction.Crew Actor.Source))),
    -- CR 608.2i.
    entry "dealt damage this turn by a Spider you controlled" (Described (Past.damaged Nothing (Just (Filter.And [Filter.HasSubtype Subtype.Spider, Filter.IsInZone Zone.Battlefield, yours])) False)),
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
    entry "that blocked or was blocked this turn" . Described $
      Filter.Or
        [ Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Blocked (Just (Filter.And []))),
          Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.BlockedBy Nothing)
        ],
    -- CR 500.9.
    entry "that player gets an additional upkeep step after this step" (Instructed [Effect.AddStep (Phase.Beginning BeginningStep.Upkeep)]),
    entry "the number of turns you have begun" (Amount (Quantity.TurnsBegun TurnKind.AnyTurn you)),
    entry "they attacked you and/or a planeswalker you control" . Asked . Condition.Compares $
      let attacked kind = Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.Attacked (Just kind) (Just PlayerRelation.You) Nothing)
       in Compares.MkCompares
            (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.InSlot Trigger.attackingPlayer)) (Filter.Or (fmap attacked [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) Aggregation.Members))
            Comparison.AtLeast
            (Quantity.Literal 1),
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
entry literal m = MkEntry {phrase = Text.pack literal, meaning = m, heeds = []}

-- | An entry for words that speak of what an instruction before did, in the slots
-- named as the grammar names them.
after :: [SlotName.SlotName] -> String -> Meaning -> Entry
after slots literal m = (entry literal m) {heeds = slots}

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

-- | The slots the instructions these entries follow fill, and one of their own.
exiled, destroyed, discarded, chosen :: SlotName.SlotName
exiled = slot "exiled"
destroyed = slot "destroyed"
discarded = slot "discarded"
chosen = slot "chosen"

slot :: String -> SlotName.SlotName
slot = SlotName.MkSlotName . Text.pack

everywhere :: ZoneScope.ZoneScope
everywhere = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)

-- | One card you pick of those a slot holds.
among :: SlotName.SlotName -> Filter.Filter Keyword.Keyword -> ChosenCardFromAmong.ChosenCardFromAmong
among from f = ChosenCardFromAmong.MkChosenCardFromAmong {ChosenCardFromAmong.slot = from, ChosenCardFromAmong.filter = f, ChosenCardFromAmong.count = HowMany.one, ChosenCardFromAmong.total = Nothing, ChosenCardFromAmong.onePer = Nothing, ChosenCardFromAmong.differentIn = Set.empty, ChosenCardFromAmong.chooser = you, ChosenCardFromAmong.pileChooser = Nothing, ChosenCardFromAmong.faceUpPile = False, ChosenCardFromAmong.selection = CardSelection.ByChoice, ChosenCardFromAmong.rest = False}

-- | You may cast it without paying its mana cost.
casting :: ObjectRef.ObjectRef -> OfferCast.OfferCast
casting ref = OfferCast.MkOfferCast {OfferCast.ref = Just ref, OfferCast.outsideTheGame = False, OfferCast.caster = you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = True, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing}, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.slot = Nothing}

moving :: ObjectRef.ObjectRef -> Zone.Zone -> Maybe SlotName.SlotName -> EntryRiders.EntryRiders Quantity.Quantity (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
moving ref zone to riders = Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ref, MoveToZone.zone = zone, MoveToZone.riders = riders, MoveToZone.slot = to, MoveToZone.origin = Nothing, MoveToZone.placement = LibraryPlacement.defaultValue, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}

-- | The same for each of some objects, in turn or not.
loop :: ObjectRef.ObjectRef -> SlotName.SlotName -> Bool -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
loop ref each inTurn body = Effect.ForEach ForEach.MkForEach {ForEach.ref = ref, ForEach.members = LoopMembers.Every, ForEach.slot = each, ForEach.body = Seq.fromList body, ForEach.individually = inTurn, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}

-- | What is known once the words have been read.
noting :: (a -> Scope.Scope -> Scope.Scope) -> Grammar.Grammar Scope.Scope a -> Grammar.Grammar Scope.Scope a
noting after_ g = g {Grammar.parse = \s t -> fmap (\(a, s1, rest) -> (a, after_ a s1, rest)) (Grammar.parse g s t), Grammar.render = \s a -> fmap (fmap (after_ a)) (Grammar.render g s a)}

-- | The entries of one kind. 'Grammar.rather' puts them after the grammar's own
-- wordings.
offered :: (Ord a) => (Meaning -> Maybe a) -> Grammar.Grammar Scope.Scope a
offered kind =
  let kept = Maybe.mapMaybe (\e -> fmap ((,) (phrase e)) (kind (meaning e))) entries
      heeded = Map.fromList (fmap (\e -> (phrase e, Set.fromList (heeds e))) entries)
      -- What it speaks of was done.
      told p s = maybe True (\slots -> Set.isSubsetOf slots (Set.union (Scope.filled s) (Set.fromList (fmap Scope.done (Scope.wrought s))))) (Map.lookup p heeded)
      heeding p s = s {Scope.unread = Set.difference (Scope.unread s) (Map.findWithDefault Set.empty p heeded)}
      meanings = Map.fromList kept
      phrases = Map.fromList (fmap (\(p, a) -> (a, p)) kept)
   in Grammar.partial (\p -> Map.lookup p meanings) (\a -> Map.lookup a phrases)
        . noting heeding
        . Grammar.admitting (\s p -> Scope.forgone s /= Just p && told p s)
        $ Grammar.spelled (fmap (\(p, _) -> (p, p)) kept)
