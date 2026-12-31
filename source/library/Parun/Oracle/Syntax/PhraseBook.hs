{-# LANGUAGE Safe #-}

-- The wordings only one card has, each a fixed phrase and what it means, read and
-- worded like any other. docs/agents/card-data-tools.md says what earns an entry,
-- and Parun.OracleReadingSpec holds each to it.
module Parun.Oracle.Syntax.PhraseBook where

import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CommanderColors as CommanderColors
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControlWindow as ControlWindow
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WhileLimit as WhileLimit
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
  | -- | Keywords, after "has", each had while its own condition holds.
    Gained [(Condition.Condition, Keyword.Keyword)]
  | -- | An event, after its "when" or "whenever".
    Happens TriggerCondition.TriggerCondition
  | -- | A rule for players (CR 604.1).
    Governed PlayerStaticAbility.PlayerStaticAbility
  | -- | A change to power and toughness, after "gets" or "get".
    Resized ModifyPowerToughness.ModifyPowerToughness
  | -- | An instruction.
    Instructed [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
  | -- | The set a card of the reference is picked from, by its code
    -- (Parun.Types.FromReference).
    FromSet Text.Text
  | -- | What it lets you do with it from your opening hand (CR 103.6), the whole
    -- passage but its period.
    Opens (HandAction.HandAction Card.Card)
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
  [ after [permanent] "activated abilities of that permanent can't be activated this turn" (Instructed [dormant]),
    after [exiled] "if the spell is countered this way, exile it with three time counters on it instead of putting it into its owner's graveyard. if it doesn't have suspend, it gains suspend" $
      let unsuspended = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = exiled, EachCardFromAmong.filter = Filter.Not (Filter.HasKeywordFamily KeywordFamily.Suspend)}
       in Instructed
            [ Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.Time, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 3, PutCounters.ref = ObjectRef.InSlot exiled, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []},
              Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.GainKeyword (Keyword.Suspend Nothing), ModifyTarget.ref = unsuspended, ModifyTarget.each = Nothing}
            ],
    after [permanent] "that permanent's activated abilities can't be activated this turn" (Instructed [dormant]),
    after [permanent] "destroy that artifact if it's on the battlefield" $
      Instructed [Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot permanent, Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}],
    after [permanent] "if an ability of an artifact, creature, or planeswalker is countered this way, that permanent loses all abilities for as long as ~ remains on the battlefield" $
      let kinds = Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Creature, CardType.Planeswalker])
          there = Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Filter.IsSource Aggregation.Members)) Comparison.Exactly (Quantity.Literal 1))
       in Instructed [Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.ForAsLongAs there WhileLimit.Unlimited, ModifyTarget.modification = Modification.LoseAllAbilities Nothing, ModifyTarget.ref = ObjectRef.EachMatching (Filter.And [Filter.IsBound permanent, kinds]), ModifyTarget.each = Nothing}],
    after [] "return it to the battlefield and it perpetually gets +1/+1" $
      Instructed
        [ placing (ObjectRef.InSlot Target.selfSlot) Zone.Battlefield (Just (slot "returned")) EntryRiders.defaultValue,
          Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 1) (Quantity.Literal 1)), ModifyTarget.ref = ObjectRef.InSlot (slot "returned"), ModifyTarget.each = Nothing}
        ],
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
              Effect.OfferCast (freely (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong exiled (Filter.Not (Filter.IsBound chosen))))) {OfferCast.repetition = CastRepetition.UpTo UpToCasts.MkUpToCasts {UpToCasts.casts = Quantity.Literal 2, UpToCasts.total = Nothing}}
            ],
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
                  placing (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong revealed sought)) Zone.Exile (Just exiledCards) EntryRiders.defaultValue
                ],
              placing (ObjectRef.InSlot exiledCards) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner},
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
    after [discarded] "each player who discarded a card with the greatest mana value among cards discarded this way loses life equal to that mana value" $
      let leaders = slot "leaders"
          greatest = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound discarded, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest (Quantity.Measure Measure.ManaValue)}
       in Instructed
            [ Effect.BindLeaders BindLeaders.MkBindLeaders {BindLeaders.among = discarded, BindLeaders.measure = Measure.ManaValue, BindLeaders.slot = leaders},
              Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = PlayerRef.EachInSlot leaders, LifeLoss.quantity = greatest, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}
            ],
    -- CR 303.4g: an Aura that could enchant nothing stays in exile.
    after [exiled] "starting with you, each player chooses one of the exiled cards and puts it onto the battlefield tapped under their control. repeat this process until all cards exiled this way have been chosen" $
      let picker = slot "picker"
          taken = slot "taken"
          away = Filter.IsInZone Zone.Exile
          one = ChosenCardFromAmong.MkChosenCardFromAmong {ChosenCardFromAmong.slot = exiled, ChosenCardFromAmong.filter = Filter.And [away, Filter.Or [Filter.HasSubtype Subtype.Aura, Filter.CanEnterBattlefield]], ChosenCardFromAmong.count = HowMany.one, ChosenCardFromAmong.total = Nothing, ChosenCardFromAmong.onePer = Nothing, ChosenCardFromAmong.differentIn = Set.empty, ChosenCardFromAmong.chooser = PlayerRef.InSlot picker, ChosenCardFromAmong.pileChooser = Nothing, ChosenCardFromAmong.faceUpPile = False, ChosenCardFromAmong.selection = CardSelection.ByChoice, ChosenCardFromAmong.rest = False}
          turn =
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.ChosenCardFromAmong one, BindObjects.slot = taken, BindObjects.act = Nothing},
              placing (ObjectRef.InSlot taken) Zone.Battlefield Nothing EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped, EntryRiders.under = EntryController.Instructed (PlayerRef.InSlot picker)}
            ]
          left = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [Filter.IsBound exiled, away, Filter.CanEnterBattlefield], Count.aggregation = Aggregation.Members}
          everyone = ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.AnyPlayer, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}
       in Instructed [Effect.RepeatIf RepeatIf.MkRepeatIf {RepeatIf.process = Seq.singleton (fromYou (loop everyone picker True turn)), RepeatIf.condition = least 1 left, RepeatIf.ifHolds = Seq.empty, RepeatIf.across = Set.empty}],
    -- CR 608.2c: once that spell was countered, which an "if" before it asks.
    entry "its controller may put a creature card from their hand onto the battlefield" $
      Instructed
        [ placing
            (ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = targetsController, ChosenCardInHand.filter = Filter.HasCardType CardType.Creature, ChosenCardInHand.count = HowMany.UpTo (Just (Quantity.Literal 1)), ChosenCardInHand.onePer = Nothing})
            Zone.Battlefield
            Nothing
            EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner}
        ],
    entry "its controller can't cast spells this turn" $
      Instructed [Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Named targetsController, AffectPlayers.effect = PlayerEffect.CantCastSpells}],
    entry "its mana value is X" (Asked (ofTarget (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.AmountInSlot Target.xSlot))))),
    entry "it has the same name as that card" (Asked (ofTarget (Filter.Shares Trait.Name (Anchor.Bound Nothing (slot "thatGraveyardedCard"))))),
    entry "it would destroy a land you control" (Asked (ofTarget (Filter.WouldDestroy (Filter.And [Filter.HasCardType CardType.Land, yours])))),
    entry "that spell targets a commander you control" (Asked (ofTarget (Filter.TargetsMatching (Filter.And [Filter.IsInZone Zone.Battlefield, Filter.IsCommander, yours])))),
    entry "you control more creatures than that spell's controller" . Asked . least 1 $
      Quantity.Count
        Count.MkCount
          { Count.scope = Scope.Type.OverPlayers targetsController,
            Count.filter = Filter.Not (Filter.Controls (ControlMargin.MoreThanYou 0) (Filter.HasCardType CardType.Creature)),
            Count.aggregation = Aggregation.Members
          },
    entry "one or more permanents were sacrificed to activate it" (Asked (least 1 (Quantity.WasBound (slot "thatSacrificedPermanent")))),
    -- CR 115.7d.
    entry "you may choose new targets for any number of other spells and/or abilities" $
      Instructed [Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets (ObjectRef.EachOnStack (Filter.And [])) you)],
    entry "seven minus the number of those card types" $
      Amount (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 7) (Quantity.Arithmetic (Arithmetic.Negate (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Graveyard you)) (Filter.And []) (Aggregation.Distinct DistinctOf.CardTypes)))))))),
    entry "when each opponent casts their first spell of the game, counter that spell unless that player pays {1}" $
      let opponent = slot "opponent"
          cast = TriggerCondition.SpellCast (SpellCast.matching (Filter.HeldByBound Holder.Controller opponent))
          price = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []}
       in Instructed
            [ loop
                (ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.Opponent, PlayersWho.who = Nothing, PlayersWho.whose = Nothing})
                opponent
                False
                [Reflexive.delay ((Onset.Immediately, Nothing), cast) Nothing (taxing (ObjectRef.InSlot Trigger.castSpell) (PlayerRef.InSlot Trigger.thatPlayer) price)]
            ],
    entry "If ~ is in your opening hand and you're not the starting player, you may begin the game with ~ on the battlefield with a luck counter on it. If you do, exile a card from your hand" $
      let lucky = EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.unconditional (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "luck")))) (Quantity.Literal 1)}
          card = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = you, ChosenCardInHand.filter = Filter.And [], ChosenCardInHand.count = HowMany.one, ChosenCardInHand.onePer = Nothing}
       in Opens
            HandAction.MkHandAction
              { HandAction.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.IsStartingPlayer you) Comparison.Exactly (Quantity.Literal 0))),
                HandAction.effects = [placing (ObjectRef.InSlot Target.selfSlot) Zone.Battlefield Nothing lucky, placing card Zone.Exile Nothing EntryRiders.defaultValue]
              },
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
    entry "an Assassin crewed it this turn" . Asked . least 1 $
      recorded EventShape.TappedToPay [Filter.HasSubtype Subtype.Assassin, Filter.TappedToPaySourceThisTurn (Just KeywordFamily.Crew) Nothing],
    entry "create a Treasure token for each opponent who had two or more lands enter the battlefield under their control this turn" $
      Instructed
        [ foreach
            False
            ( let arrived = EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Battlefield, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn}
                  landed = recorded arrived [Filter.HasCardType CardType.Land, Filter.HeldByRecipient Holder.Controller]
               in least 2 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers PlayerRef.Candidate, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest landed})
            )
            (fmap (Effect.Create . created) (Foldable.toList (lookup (Text.pack "Treasure") Predefined.tokens)))
        ],
    -- CR 508.5.
    entry "defending player controls three or more creatures that share a creature type" . Asked . least 3 $
      Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Filter.And [Filter.HasCardType CardType.Creature, Filter.ControlledByRole PlayerRole.Defending], Count.aggregation = Aggregation.MostSharing Trait.CreatureType},
    entry "each player other than its controller creates a token that's a copy of it" $
      let others = PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.AnyPlayer, PlayersWho.who = Just (Filter.Not (Filter.IsControllerOfBound (slot "target"))), PlayersWho.whose = Nothing}
       in Instructed [loop (ObjectRef.Players others) (slot "player") False [Effect.CreateCopy (copied (CopyOriginal.OfObject (ObjectRef.InSlot (slot "target"))) (PlayerRef.InSlot (slot "player")))]],
    entry "draw a card for each opponent who drew two or more cards this turn" $
      Instructed
        [ foreach
            True
            (least 2 (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) PlayerRef.Candidate))
            [Effect.Draw Draw.MkDraw {Draw.player = you, Draw.quantity = Quantity.Literal 1, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}]
        ],
    entry "each opponent who lost life this turn sacrifices a creature with the greatest power among creatures they control" $
      Instructed
        [ Effect.PlayerSacrifices
            PlayerSacrifices.MkPlayerSacrifices
              { PlayerSacrifices.players = PlayerRef.Relative PlayerRelation.Opponent,
                PlayerSacrifices.who = Just Filter.LostLifeThisTurn,
                PlayerSacrifices.filter = Filter.And [Filter.HasCardType CardType.Creature, Filter.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.Power CandidateScope.SameController)))],
                PlayerSacrifices.also = [],
                PlayerSacrifices.quantity = Quantity.Literal 1,
                PlayerSacrifices.permanents = Nothing,
                PlayerSacrifices.buried = Nothing,
                PlayerSacrifices.selection = CardSelection.ByChoice
              }
        ],
    entry "each player who has cast a nonartifact spell this turn can't cast additional nonartifact spells" $
      let nonartifact = Filter.Not (Filter.HasCardType CardType.Artifact)
       in Governed
            PlayerStaticAbility.MkPlayerStaticAbility
              { PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
                PlayerStaticAbility.condition = Just (least 1 (recorded (EventShape.SpellCast CastWindow.ThisTurn) [Filter.HeldByRecipient Holder.Controller, nonartifact])),
                PlayerStaticAbility.functionsFrom = Set.empty,
                PlayerStaticAbility.name = Nothing,
                PlayerStaticAbility.effect = PlayerEffect.CantCastMatching nonartifact Nothing
              },
    entry "it came under your control this turn" (Asked (least 1 (Quantity.ControlGained ControlWindow.ThisTurn you))),
    entry "a land's ability causes you to add one or more mana of the chosen color" (Happens (TriggerCondition.AbilityAddsMana AbilityAddsMana.MkAbilityAddsMana {AbilityAddsMana.player = PlayerRelation.You, AbilityAddsMana.source = Filter.HasCardType CardType.Land, AbilityAddsMana.mana = ManaSpecification.ChosenColor})),
    entry "choose a card name that hasn't been chosen from among Disenchant, Braingeyser, Terror, Shivan Dragon, Regrowth, and Black Lotus. create a copy of the card with the chosen name. you may cast the copy" $
      Instructed
        [ Effect.OfferNamedCopy
            OfferNamedCopy.MkOfferNamedCopy
              { OfferNamedCopy.names = NamedCopySource.Unchosen (fmap (CardName.MkCardName . Text.pack) ("Disenchant" :| ["Braingeyser", "Terror", "Shivan Dragon", "Regrowth", "Black Lotus"])),
                OfferNamedCopy.count = 1,
                OfferNamedCopy.offer = casting,
                OfferNamedCopy.payGate = Nothing,
                OfferNamedCopy.choice = CopyChoice.CastOne
              }
        ],
    -- CR 608.2d.
    entry "an opponent chooses up to two nonland permanents they control and returns them to their owner's hand" $
      let holder = slot "opponent"
          picks = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.HeldByBound Holder.Controller holder], ChosenPermanents.chooser = PlayerRef.InSlot holder, ChosenPermanents.count = HowMany.UpTo (Just (Quantity.Literal 2)), ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}
       in Instructed
            [ Effect.ChoosePlayer ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = holder, ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = you, ChoosePlayer.perspective = you},
              Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = picks, ChoosePermanents.slot = chosen, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False},
              moving Zone.Hand (ObjectRef.InSlot chosen) Nothing LibraryPlacement.defaultValue
            ],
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
    entry "distribute X +1/+1 counters among it and any number of commanders" $
      let grown = SlotName.MkSlotName (Text.pack "grown")
       in Instructed
            [ Effect.Divide
                Divide.MkDivide
                  { Divide.quantity = Quantity.InSlot Target.xSlot,
                    Divide.among = ObjectRef.EachMatching (Filter.Or [Filter.IsSource, Filter.IsCommander]),
                    Divide.chooser = you,
                    Divide.slot = grown,
                    Divide.fewest = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Filter.IsSource Aggregation.Members)
                  },
              Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.PlusOnePlusOne, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Share grown, PutCounters.ref = ObjectRef.InSlot grown, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}
            ],
    -- CR 903.4: from each color while that identity lacks it.
    entry "protection from each color that's not in your commander's color identity" $
      Gained (fmap (\color -> (Condition.Compares (Compares.MkCompares (Quantity.CommanderColors (CommanderColors.MkCommanderColors you (Set.singleton color))) Comparison.Exactly (Quantity.Literal 0)), Keyword.Protection (Protection.MkProtection (Filter.Unwritten (Filter.HasColor color)) Nothing))) [minBound .. maxBound]),
    -- Of each, where there are two (CR 903.3).
    entry "it deals damage equal to your commander's mana value to each noncommander creature your opponents control" $
      let commander = SlotName.MkSlotName (Text.pack "commander")
       in Instructed
            [ Effect.ForEach
                ForEach.MkForEach
                  { ForEach.ref = ObjectRef.EachCard commanders,
                    ForEach.members = LoopMembers.One,
                    ForEach.slot = commander,
                    ForEach.body = Seq.singleton (Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent), Filter.Not Filter.IsCommander])) (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot commander (Quantity.Measure Measure.ManaValue)))), DealDamage.dealer = Nothing, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False}),
                    ForEach.individually = False,
                    ForEach.payGate = Nothing,
                    ForEach.outcomes = Map.empty,
                    ForEach.order = LoopOrder.Apnap
                  }
            ],
    entry "put all commanders you own from the command zone and from your graveyard into your hand" (Instructed [Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ObjectRef.EachCard (Filter.And [Filter.IsCommander, owned, Filter.Or (fmap Filter.IsInZone [Zone.Command, Zone.Graveyard])]), MoveToZone.zone = Zone.Hand, MoveToZone.riders = EntryRiders.defaultValue, MoveToZone.slot = Nothing, MoveToZone.origin = Nothing, MoveToZone.placement = LibraryPlacement.defaultValue, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}]),
    entry "the mana value of a commander you own on the battlefield or in the command zone" (Amount (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot chosenCommander (Quantity.Measure Measure.ManaValue)))),
    -- CR 608.2i.
    entry "dealt damage this turn by a Spider you controlled" (Described (Past.damaged Nothing (Just (Filter.And [Filter.HasSubtype Subtype.Spider, Filter.IsInZone Zone.Battlefield, yours])) False)),
    entry "for each opponent, choose a creature with the greatest power among creatures that player controls. destroy those creatures" $
      Instructed
        [ Effect.ForEach
            ForEach.MkForEach
              { ForEach.ref = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing Nothing),
                ForEach.members = LoopMembers.Every,
                ForEach.slot = slot "player",
                ForEach.body =
                  Seq.singleton $
                    Effect.ChoosePermanents
                      ChoosePermanents.MkChoosePermanents
                        { ChoosePermanents.permanents =
                            anyOne $
                              Filter.And
                                [ Filter.HasCardType CardType.Creature,
                                  Filter.HeldByBound Holder.Controller (slot "player"),
                                  Filter.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.Power CandidateScope.SameController)))
                                ],
                          ChoosePermanents.slot = slot "chosen",
                          ChoosePermanents.pileChooser = Nothing,
                          ChoosePermanents.rest = Nothing,
                          ChoosePermanents.linked = False,
                          ChoosePermanents.act = Nothing,
                          ChoosePermanents.secret = False
                        },
                ForEach.individually = False,
                ForEach.payGate = Nothing,
                ForEach.outcomes = Map.empty,
                ForEach.order = LoopOrder.Apnap
              },
          Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.InSlot (slot "chosen"), Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}
        ],
    entry "from the Lorwyn Eclipsed expansion" (FromSet (Text.pack "ECL")),
    entry "it and other creatures you control that share a creature type with it each get +2/+0 and gain undying until end of turn" $
      let kin = Filter.Or [Filter.IsSource, Filter.And [Filter.HasCardType CardType.Creature, yours, Filter.Shares Trait.CreatureType (Anchor.Bound Nothing Target.selfSlot)]]
          modify m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = m, ModifyTarget.ref = ObjectRef.EachMatching kin, ModifyTarget.each = Nothing}
       in Instructed [modify (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 2) (Quantity.Literal 0))), modify (Modification.GainKeyword Keyword.Undying)],
    entry "it was the second spell you cast this turn" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = you, CastFrom.from = Nothing, CastFrom.ordinal = Just 2})
        Comparison.AtLeast
        (Quantity.Literal 1),
    entry "one of their opponents was dealt damage this turn" . Asked . least 1 $
      Quantity.PlayersDealtDamage
        DamageTally.MkDamageTally
          { DamageTally.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.RelativeToBound PlayerRelation.Opponent Trigger.thatPlayer, DealtDamage.kind = Nothing, DealtDamage.by = Nothing},
            DamageTally.turn = WhichTurn.ThisTurn
          },
    entry "a land you control enters from anywhere other than your hand" . Happens . TriggerCondition.Enters . EntersTrigger.matching $
      Filter.And
        [ Filter.HasCardType CardType.Land,
          yours,
          Filter.Not (Filter.And [Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.singleton Zone.Hand, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)])
        ],
    entry "each opponent attacking that player untaps all nonland permanents they control" $
      let player = slot "player"
          attackers = PlayerRef.Attacking (AttackingPlayers.MkAttackingPlayers PlayerRelation.Opponent Trigger.thatPlayer)
          theirs = Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.HeldByBound Holder.Controller player]
       in Instructed [loop (ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = attackers, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}) player False [Effect.Untap (ObjectRef.EachMatching theirs)]],
    entry "enchanted permanent is a creature with the greatest power among creatures on the battlefield" . Asked $
      let creature = Filter.HasCardType CardType.Creature
          counting f aggregation = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) f aggregation)
          host = Filter.And [creature, Filter.IsHostOfSource]
          power = Quantity.Measure Measure.Power
       in Condition.All [least 1 (counting host Aggregation.Members), Condition.Compares (Compares.MkCompares (counting host (Aggregation.Total power)) Comparison.AtLeast (counting creature (Aggregation.Greatest power)))],
    -- CR 605.1a, CR 606.2.
    entry "enchanted player can't activate abilities that aren't mana abilities or loyalty abilities" $
      Governed
        PlayerStaticAbility.MkPlayerStaticAbility
          { PlayerStaticAbility.scope = PlayerScope.NamedBySource SourcePlayer.Enchanted,
            PlayerStaticAbility.condition = Nothing,
            PlayerStaticAbility.functionsFrom = Set.empty,
            PlayerStaticAbility.name = Nothing,
            PlayerStaticAbility.effect = PlayerEffect.CantActivateAbilities (Filter.And []) ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility, ActivationCriteria.whichLoyalty = Just LoyaltyKind.NonLoyaltyAbility, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
          },
    entry "prevent all combat damage that would be dealt this turn except combat damage that would be dealt by enchanted creatures and enchantment creatures" $
      let creature = Filter.HasCardType CardType.Creature
          spared = Filter.Or [Filter.And [Filter.HasAttached (Filter.HasSubtype Subtype.Aura), creature], Filter.And [Filter.HasCardType CardType.Enchantment, creature]]
       in Instructed
            [ Effect.Replace
                Replace.MkReplace
                  { Replace.duration = Duration.UntilEndOfTurn,
                    Replace.uses = Uses.Unlimited,
                    Replace.origin = ReplacementOrigin.Other,
                    Replace.condition = Nothing,
                    Replace.effect =
                      ReplacementEffect.DamageR
                        DamageR.MkDamageR
                          { DamageR.matching = DamagePattern.MkDamagePattern (Just DamageKind.Combat) (Filter.Not spared) Nothing Nothing Nothing Nothing Nothing Nothing,
                            DamageR.rewrite = DamageRewrite.PreventAll,
                            DamageR.riders = Seq.empty,
                            DamageR.optional = False,
                            DamageR.eachSource = False
                          }
                  }
            ],
    -- docs/decisions/whether-an-aura-whose-host-left-first-still-reads-that-hosts-controller.md
    entry "~ deals 2 damage to enchanted artifact's controller" $
      let host = slot "host"
          whose = PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.HolderOfBound Holder.Controller Hop.Itself host, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}
       in Instructed
            [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing False), BindObjects.slot = host, BindObjects.act = Nothing},
              Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart (ObjectRef.Players whose) (Quantity.Literal 2)), DealDamage.dealer = Nothing, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False}
            ],
    -- CR 608.2i.
    entry "the number of cards put into their graveyard from anywhere this turn" . Amount $
      recorded
        (EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Graveyard, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn})
        [Filter.IsCard, Filter.HeldBy Holder.Owner (ControllerRelation.NamedBySource SourcePlayer.Enchanted)],
    entry "+1/+1 for each creature you control and +1/+1 for each Aura you control" $
      let counting f = Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And [f, yours]) Aggregation.Members)
          both_ = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (counting (Filter.HasCardType CardType.Creature)) (counting (Filter.HasSubtype Subtype.Aura))))
       in Resized (ModifyPowerToughness.MkModifyPowerToughness both_ both_),
    entry "untap the creature" (Instructed [Effect.Untap (ObjectRef.InSlot Target.hostSlot)]),
    entry "it's the first time that creature has become tapped this turn" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Trigger.tappedPermanent (Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.BecameTapped WhichTurn.ThisTurn))))
        Comparison.Exactly
        (Quantity.Literal 1),
    entry "of the other type" . Described $
      Filter.Or (fmap (\kind -> Filter.And [Filter.HasCardType kind, Filter.Not (Filter.Shares (Trait.CardType (Just (Set.singleton kind))) (Anchor.Bound Nothing (slot "thatSpell")))]) [CardType.Instant, CardType.Sorcery]),
    entry "one or more other cards are put into exile from anywhere" . Happens $
      TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Exile) {PutIntoZoneTrigger.card = ActingPermanent.Matching (Filter.And [Filter.IsCard, Filter.Not Filter.IsSource]), PutIntoZoneTrigger.batching = Batching.OneOrMore},
    entry "put any of those cards you didn't play into your graveyard" $
      Instructed [moving Zone.Graveyard (ObjectRef.InSlot (slot "exiled")) (Just Zone.Exile) LibraryPlacement.defaultValue],
    entry "put the exiled instant and sorcery cards that weren't cast this way into your hand and the rest on the bottom of your library in a random order" $
      Instructed
        [ moving Zone.Hand (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (slot "exiled") (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]))) Nothing LibraryPlacement.defaultValue,
          moving Zone.Library (ObjectRef.InSlot (slot "exiled")) Nothing (LibraryPlacement.RandomOrder LibraryPosition.Bottom)
        ],
    entry "put four time counters on each of those cards that has suspend" $
      Instructed [Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = CounterKind.Time, PutCounters.alternatives = [], PutCounters.quantity = Quantity.Literal 4, PutCounters.ref = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = SlotName.MkSlotName (Text.pack "exiled"), EachCardFromAmong.filter = Filter.HasKeywordFamily KeywordFamily.Suspend}, PutCounters.totalAtMost = Nothing, PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}],
    -- CR 118.9.
    entry "rather than pay the mana cost for a spell, its controller may discard a card that shares a color with that spell" $
      Governed
        PlayerStaticAbility.MkPlayerStaticAbility
          { PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            PlayerStaticAbility.condition = Nothing,
            PlayerStaticAbility.functionsFrom = Set.empty,
            PlayerStaticAbility.name = Nothing,
            PlayerStaticAbility.effect =
              PlayerEffect.PayRatherThanManaCost
                FreeCast.MkFreeCast
                  { FreeCast.spells = Filter.And [],
                    FreeCast.price = PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []),
                    FreeCast.instead = [CostComponent.DiscardCards DiscardCards.MkDiscardCards {DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 1), DiscardCards.whichCards = Filter.Shares Trait.Color Anchor.Source, DiscardCards.selection = CardSelection.ByChoice, DiscardCards.sharing = Nothing, DiscardCards.differentIn = Set.empty}],
                    FreeCast.amount = Nothing,
                    FreeCast.from = Nothing,
                    FreeCast.onlyNth = Nothing,
                    FreeCast.limit = PermissionLimit.Unlimited,
                    FreeCast.asThoughFlash = False
                  }
          },
    -- CR 701.23b.
    entry "search your library for exactly two cards not named ~ that have different names. if you do, reveal those cards. an opponent chooses one of them. put the chosen card into your hand and the other into your graveyard, then shuffle" $
      Instructed
        [ Effect.Search (searchFor (Filter.Not (Filter.HasName (CardName.MkCardName (Text.pack "Burning-Rune Demon")))) 2) {Search.destination = SearchDestination.Reveal, Search.exactly = True},
          moving Zone.Hand (conceding found) Nothing LibraryPlacement.defaultValue,
          moving Zone.Graveyard (ObjectRef.InSlot found) Nothing LibraryPlacement.defaultValue,
          Effect.Shuffle you
        ],
    -- One shuffle, once the card is back.
    entry "search your library for up to three monocolored cards with different names and exile them. an opponent chooses one of those cards. shuffle that card into your library. you may cast the other cards without paying their mana costs" $
      Instructed
        [ Effect.Search (searchFor (Filter.Measures (Measures.MkMeasures Measure.ColorCount Comparison.Exactly (Operand.Literal 1))) 3) {Search.destination = SearchDestination.Stay, Search.upTo = True},
          placing (ObjectRef.InSlot found) Zone.Exile (Just exiled) EntryRiders.defaultValue,
          moving Zone.Library (conceding exiled) Nothing LibraryPlacement.defaultValue,
          Effect.Shuffle you,
          Effect.OfferCast (freely (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong exiled (Filter.And [])))) {OfferCast.repetition = CastRepetition.AnyNumber}
        ],
    entry "that blocked or was blocked this turn" . Described $
      Filter.Or
        [ Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Blocked (Just (Filter.And []))),
          Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.BlockedBy Nothing)
        ],
    entry "that didn't attack or enter this turn" . Described . Filter.Not $
      Filter.Or
        [ Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Attacked Nothing Nothing Nothing),
          Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.empty, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}
        ],
    entry "the number of creatures that were exiled under your opponents' control this turn" . Amount $
      recorded
        (EventShape.MovedBetween MovedBetween.MkMovedBetween {MovedBetween.from = Zone.Battlefield, MovedBetween.to = Zone.Exile})
        [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)],
    entry "the number of your opponents who were dealt combat damage by ~ or a Dragon this turn" . Amount $
      Quantity.Count
        Count.MkCount
          { Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent),
            Count.filter = Filter.DealtDamageThisTurn (Just DamageKind.Combat) (Just (Filter.Or [Filter.IsSource, Filter.HasSubtype Subtype.Dragon])) False 1 Lookback.ThisTurn,
            Count.aggregation = Aggregation.Members
          },
    entry "you cast a spell, if it's the second creature spell you cast this turn" . Happens . TriggerCondition.SpellCast $
      (SpellCast.matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])) {SpellCast.ordinal = Just 2},
    -- CR 105.2, CR 202.3.
    entry "that shares a color or mana value with the exiled card" . Described . Filter.Or $
      fmap (\trait -> Filter.Shares trait (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.IsExiledWithSource ExiledPile.OwnAbilities))) [Trait.Color, Trait.ManaValue],
    after [slot "thatTappedPermanent"] "that shares a creature type with each creature tapped this way" . Described $
      Filter.Shares Trait.CreatureType (Anchor.AnyObject GroupQuantifier.EachMember (AnchorPool.BoundAt (slot "thatTappedPermanent")) SelfInclusion.IncludesCandidate (Filter.And [])),
    entry "that doesn't share a creature type with a creature you control or a creature card in your graveyard" . Described . Filter.Not . Filter.Or $
      fmap
        (\(pool, whose) -> Filter.Shares Trait.CreatureType (Anchor.AnyObject GroupQuantifier.AnyMember pool SelfInclusion.IncludesCandidate (Filter.And [Filter.HasCardType CardType.Creature, whose])))
        [(AnchorPool.Permanents, yours), (AnchorPool.GraveyardCards, owned)],
    -- CR 106.3.
    entry "that mana from a Treasure was spent to cast" (Described (Filter.TagWasSpent (ProductionTag.Subtype Subtype.Treasure))),
    -- CR 500.9.
    entry "that player gets an additional upkeep step after this step" (Instructed [Effect.AddStep (Phase.Beginning BeginningStep.Upkeep)]),
    -- CR 903.3.
    entry "the greatest mana value of a commander they own on the battlefield or in the command zone" . Amount . Quantity.Count $
      Count.MkCount Scope.Type.Anywhere (Filter.And [Filter.IsCommander, Filter.HeldByRecipient Holder.Owner, Filter.Or [Filter.IsInZone Zone.Battlefield, Filter.IsInZone Zone.Command]]) (Aggregation.Greatest (Quantity.Measure Measure.ManaValue)),
    entry "that's an artifact or that has mana value 3 or less" (Described (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal 3))])),
    entry "the number of turns you have begun" (Amount (Quantity.TurnsBegun TurnKind.AnyTurn you)),
    entry "the power of the creature they exiled" . Amount . Quantity.Count $
      Count.MkCount (Scope.Type.OverBound BoundReading.AsBound (slot "chosen")) (Filter.HeldByRecipient Holder.Controller) (Aggregation.Total (Quantity.Measure Measure.Power)),
    entry "they may play those cards until the end of their next turn" $
      Instructed
        [let they = PlayerRef.HolderOfBound Holder.Controller Hop.Itself Target.becameSlot in playing (Duration.UntilEndOfNextTurnOf they) they (ObjectRef.InSlot (slot "exiled")) ManaSpending.AsProduced],
    entry "they attacked you and/or a planeswalker you control" . Asked . Condition.Compares $
      let attacked kind = Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.Attacked (Just kind) (Just PlayerRelation.You) Nothing)
       in Compares.MkCompares
            (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.InSlot Trigger.attackingPlayer)) (Filter.Or (fmap attacked [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) Aggregation.Members))
            Comparison.AtLeast
            (Quantity.Literal 1),
    -- CR 310.9e, with "each opponent" before it.
    entry "they protect" (Described (Filter.HeldBy Holder.Protector (ControllerRelation.Related PlayerRelation.Opponent))),
    entry "until end of turn, that creature's controller may play that card and they may spend mana as though it were mana of any color to cast that spell" $
      Instructed
        [playing Duration.UntilEndOfTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "thatDamager")) (ObjectRef.InSlot (slot "exiled")) (ManaSpending.AnyColor ManaFilter.Any)],
    -- CR 500.5.
    entry "until end of turn, you don't lose unspent red mana as steps and phases end" $
      Instructed
        [ Effect.AffectPlayers
            AffectPlayers.MkAffectPlayers
              { AffectPlayers.duration = Duration.UntilEndOfTurn,
                AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
                AffectPlayers.effect = PlayerEffect.DontLoseUnspentMana (ManaFilter.OfType (ManaType.Colored Color.Red)) Nothing
              }
        ],
    -- CR 202.3.
    entry "with equal or lesser mana value than that spell" (Described (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.OfBound (BoundMeasure.MkBoundMeasure Trigger.castSpell Measure.ManaValue))))),
    -- CR 208.1, CR 202.3.
    entry "with power, toughness, or mana value 4" (Described (Filter.Or (fmap (\m -> Filter.Measures (Measures.MkMeasures m Comparison.Exactly (Operand.Literal 4))) [Measure.Power, Measure.Toughness, Measure.ManaValue]))),
    -- CR 606.2.
    entry "you've activated a loyalty ability this turn" . Asked . least 1 . Quantity.ActivationsThisTurn $
      ActivationsThisTurn.MkActivationsThisTurn
        { ActivationsThisTurn.activator = you,
          ActivationsThisTurn.source = Filter.And [],
          ActivationsThisTurn.criteria = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
        },
    entry "you discard one or more cards at random, select one or more targets at random, choose one or more modes at random, flip one or more coins, or roll one or more dice" . Happens $
      TriggerCondition.AnyOf (fmap acts [PlayerAction.DiscardAtRandom, PlayerAction.SelectTargetAtRandom, PlayerAction.ChooseModeAtRandom, PlayerAction.FlipCoin, PlayerAction.RollDice]),
    entry "you and those players each draw a card, then discard a card at random" $
      let everyone = PlayerRef.Together (you :| [PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "thoseAttackedPlayers"))])
       in Instructed
            [ Effect.Draw Draw.MkDraw {Draw.player = everyone, Draw.quantity = Quantity.Literal 1, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False},
              Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Hand, RandomCard.player = everyone, RandomCard.filter = Filter.And [], RandomCard.count = Quantity.Literal 1}, TheseDiscard.discarded = Nothing})
            ],
    -- CR 701.54a.
    entry "you don't control a Ring-bearer" . Asked . Condition.Compares $
      Compares.MkCompares
        (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And [Filter.IsRingBearer, yours]) Aggregation.Members))
        Comparison.Exactly
        (Quantity.Literal 0),
    entry "you may play a land from the top of your library or cast a spell with mana value less than or equal to the damage dealt from the top of your library without paying its mana cost" $
      Instructed
        [ Effect.OfferCast
            (offering (slot "looked"))
              { OfferCast.verb = PermissionVerb.Play,
                OfferCast.offer = casting {CastOffer.withoutPayingManaCost = True, CastOffer.restriction = Just (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.AmountInSlot (slot "thatMuch"))))}
              }
        ],
    entry "you may play those cards until the end of your next turn. mana of any type can be spent to cast spells this way" $
      Instructed
        [playing Duration.UntilEndOfYourNextTurn you (ObjectRef.InSlot Target.becameSlot) ManaSpending.AnyType],
    -- CR 706.1a.
    entry "you roll a die's highest natural result" . Happens $
      TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.Exactly, RollTrigger.result = RolledNumber.Highest, RollTrigger.roll = RollKind.AnyRoll, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.NaturalResult}
  ]

-- | Of that permanent, no activated ability may be activated this turn.
dormant :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
dormant = Effect.Prohibit Prohibit.MkProhibit {Prohibit.duration = Duration.UntilEndOfTurn, Prohibit.affected = RestrictedCreatures.Named (ObjectRef.InSlot permanent), Prohibit.what = Prohibition.Activate}

-- | Who controls the one target, and what is so of it.
targetsController :: PlayerRef.PlayerRef
targetsController = PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "target")

ofTarget :: Filter.Filter Keyword.Keyword -> Condition.Condition
ofTarget f = least 1 (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound (slot "target"), Count.filter = f, Count.aggregation = Aggregation.Members})

-- | Counter that unless the player pays (CR 118.12a).
taxing :: ObjectRef.ObjectRef -> PlayerRef.PlayerRef -> Cost.Cost Keyword.Keyword -> Reflexive.Payload
taxing ref who price =
  let countering = Reflexive.taking [Effect.Counter Counter.MkCounter {Counter.ref = ref, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing}]
      gated c = c {Clause.payGate = Just PayGate.MkPayGate {PayGate.payer = who, PayGate.grouping = PayerGrouping.Severally, PayGate.cost = CostChoice.MkCostChoice (price :| []), PayGate.basis = Nothing, PayGate.branch = PayBranch.IfNotPaid, PayGate.obligation = PayObligation.Optional, PayGate.perEach = Nothing, PayGate.x = Nothing, PayGate.offeredAt = Nothing, PayGate.marks = Map.empty}}
   in countering {Modal.modes = fmap (\m -> m {Mode.clauses = fmap gated (Mode.clauses m)}) (Modal.modes countering)}

-- | The slot an instruction or an event before the phrase put it in, by the name
-- the grammar gives it.
slot :: String -> SlotName.SlotName
slot = SlotName.MkSlotName . Text.pack

-- | An offer to cast what the slot holds, for its cost.
offering :: SlotName.SlotName -> OfferCast.OfferCast
offering held = OfferCast.MkOfferCast {OfferCast.ref = Just (ObjectRef.InSlot held), OfferCast.outsideTheGame = False, OfferCast.caster = you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = casting, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.slot = Nothing}

casting :: CastOffer.CastOffer
casting = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = False, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing}

-- | Leave to play those cards in exile.
playing :: Duration.Duration -> PlayerRef.PlayerRef -> ObjectRef.ObjectRef -> ManaSpending.ManaSpending -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
playing duration who cards how =
  Effect.GrantPlayFromExile
    GrantPlayFromExile.MkGrantPlayFromExile
      { GrantPlayFromExile.duration = duration,
        GrantPlayFromExile.player = who,
        GrantPlayFromExile.ref = cards,
        GrantPlayFromExile.spending = how,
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

moving :: Zone.Zone -> ObjectRef.ObjectRef -> Maybe Zone.Zone -> LibraryPlacement.LibraryPlacement -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
moving zone ref origin placement = Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ref, MoveToZone.zone = zone, MoveToZone.riders = EntryRiders.defaultValue, MoveToZone.slot = Nothing, MoveToZone.origin = origin, MoveToZone.placement = placement, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}

-- | One permanent of your choice.
anyOne :: Filter.Filter Keyword.Keyword -> ChosenPermanents.ChosenPermanents
anyOne f = ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = f, ChosenPermanents.chooser = you, ChosenPermanents.count = HowMany.one, ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}

entry :: String -> Meaning -> Entry
entry literal m = MkEntry {phrase = Text.pack literal, meaning = m, heeds = []}

-- | An entry for words that speak of what an instruction before did, in the slots
-- named as the grammar names them.
after :: [SlotName.SlotName] -> String -> Meaning -> Entry
after slots literal m = (entry literal m) {heeds = slots}

owned :: Filter.Filter Keyword.Keyword
owned = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)

-- | The slot of the one 'Sentence.commanded' has chosen.
chosenCommander :: SlotName.SlotName
chosenCommander = SlotName.MkSlotName (Text.pack "commander")

-- | Yours, wherever they are (CR 903.3).
commanders :: Filter.Filter Keyword.Keyword
commanders = Filter.And [Filter.IsCommander, owned]

yours :: Filter.Filter Keyword.Keyword
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)

acts :: PlayerAction.PlayerAction -> TriggerCondition.TriggerCondition
acts action = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = PlayerRelation.You, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime)

you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

least :: Integer -> Quantity.Quantity -> Condition.Condition
least k q = Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal k))

-- | How many the turn's record has of a description (CR 608.2i).
recorded :: EventShape.EventShape Keyword.Keyword -> [Filter.Filter Keyword.Keyword] -> Quantity.Quantity
recorded shape fs = Quantity.Count Count.MkCount {Count.scope = Scope.Type.InHistory shape, Count.filter = Filter.And fs, Count.aggregation = Aggregation.Members}

-- | One such token, created by you.
created :: Card.Card -> Create.Create Card.Card (GrantedAbility.GrantedAbility Card.Card)
created card = Create.MkCreate {Create.quantity = Quantity.Literal 1, Create.card = card, Create.riders = EntryRiders.defaultValue, Create.slot = Nothing, Create.creator = you, Create.linked = False, Create.investigate = False, Create.die = Nothing, Create.triggeredAbilitiesOf = Nothing, Create.individually = False, Create.also = []}

-- | One token that is a copy of that (CR 707.2), created by whom.
copied :: CopyOriginal.CopyOriginal Card.Card -> PlayerRef.PlayerRef -> CreateCopy.CreateCopy Card.Card (GrantedAbility.GrantedAbility Card.Card)
copied original who = CreateCopy.MkCreateCopy {CreateCopy.quantity = Quantity.Literal 1, CreateCopy.original = original, CreateCopy.riders = EntryRiders.defaultValue, CreateCopy.slot = Nothing, CreateCopy.exceptions = [], CreateCopy.creator = who, CreateCopy.linked = False, CreateCopy.linkExiled = Nothing}

-- | What is done for each opponent of whom that holds, one after another or not.
foreach :: Bool -> Condition.Condition -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
foreach individually whose =
  loop (ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.Opponent, PlayersWho.who = Nothing, PlayersWho.whose = Just whose}) (slot "that") individually

amounts :: Grammar.Grammar Scope.Scope Quantity.Quantity
amounts = offered (\m -> case m of Amount q -> Just q; _ -> Nothing)

conditions :: Grammar.Grammar Scope.Scope Condition.Condition
conditions = offered (\m -> case m of Asked c -> Just c; _ -> Nothing)

descriptions :: Grammar.Grammar Scope.Scope (Filter.Filter Keyword.Keyword)
descriptions = offered (\m -> case m of Described f -> Just f; _ -> Nothing)

openings :: Grammar.Grammar Scope.Scope (HandAction.HandAction Card.Card)
openings = offered (\m -> case m of Opens h -> Just h; _ -> Nothing)

events :: Grammar.Grammar Scope.Scope TriggerCondition.TriggerCondition
events = offered (\m -> case m of Happens c -> Just c; _ -> Nothing)

instructions :: Grammar.Grammar Scope.Scope [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
instructions = offered (\m -> case m of Instructed es -> Just es; _ -> Nothing)

keywords :: Grammar.Grammar Scope.Scope [(Condition.Condition, Keyword.Keyword)]
keywords = offered (\m -> case m of Gained ks -> Just ks; _ -> Nothing)

-- | A search of your library for so many cards with different names.
searchFor :: Filter.Filter Keyword.Keyword -> Integer -> Search.Search
searchFor f n =
  Search.MkSearch
    { Search.searcher = you,
      Search.owner = you,
      Search.zones = Set.singleton Zone.Library,
      Search.outsideTheGame = False,
      Search.quantity = Just (Quantity.Literal n),
      Search.filter = f,
      Search.descriptions = Seq.empty,
      Search.upTo = False,
      Search.destination = SearchDestination.Stay,
      Search.counters = Map.empty,
      Search.under = Nothing,
      Search.subject = Nothing,
      Search.slot = Just found,
      Search.handSlot = Nothing,
      Search.librarySlot = Nothing,
      Search.differentIn = Set.singleton DifferentIn.Names,
      Search.exactly = False,
      Search.andOr = False,
      Search.portion = Nothing,
      Search.selection = CardSelection.ByChoice,
      Search.total = Nothing,
      Search.sharing = Nothing
    }

-- | One of the slot's cards, an opponent's choice.
conceding :: SlotName.SlotName -> ObjectRef.ObjectRef
conceding held =
  ObjectRef.ChosenCardFromAmong
    ChosenCardFromAmong.MkChosenCardFromAmong
      { ChosenCardFromAmong.slot = held,
        ChosenCardFromAmong.filter = Filter.And [],
        ChosenCardFromAmong.count = HowMany.one,
        ChosenCardFromAmong.total = Nothing,
        ChosenCardFromAmong.onePer = Nothing,
        ChosenCardFromAmong.differentIn = Set.empty,
        ChosenCardFromAmong.chooser = PlayerRef.Relative PlayerRelation.Opponent,
        ChosenCardFromAmong.pileChooser = Nothing,
        ChosenCardFromAmong.faceUpPile = False,
        ChosenCardFromAmong.selection = CardSelection.ByChoice,
        ChosenCardFromAmong.rest = False
      }

-- | The slots the instructions these entries follow fill, and two of their own.
exiled, permanent, destroyed, discarded, chosen, found :: SlotName.SlotName
found = slot "found"
exiled = slot "exiled"
permanent = slot "permanent"
destroyed = slot "destroyed"
discarded = slot "discarded"
chosen = slot "chosen"

-- | You may cast it without paying its mana cost.
freely :: ObjectRef.ObjectRef -> OfferCast.OfferCast
freely ref = (offering chosen) {OfferCast.ref = Just ref, OfferCast.offer = casting {CastOffer.withoutPayingManaCost = True}}

-- | 'moving', into a slot and with what a permanent enters with.
placing :: ObjectRef.ObjectRef -> Zone.Zone -> Maybe SlotName.SlotName -> EntryRiders.EntryRiders Quantity.Quantity (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
placing ref zone to riders = case moving zone ref Nothing LibraryPlacement.defaultValue of
  Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = to, MoveToZone.riders = riders}
  e -> e

-- | The same for each of some objects, in turn or not.
loop :: ObjectRef.ObjectRef -> SlotName.SlotName -> Bool -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
loop ref each inTurn body = Effect.ForEach ForEach.MkForEach {ForEach.ref = ref, ForEach.members = LoopMembers.Every, ForEach.slot = each, ForEach.body = Seq.fromList body, ForEach.individually = inTurn, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}

-- | "Starting with you", in turn order.
fromYou :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
fromYou e = case e of
  Effect.ForEach f -> Effect.ForEach f {ForEach.order = LoopOrder.StartingWith you Nothing}
  _ -> e

-- | What is known once the words have been read.
noting :: (a -> Scope.Scope -> Scope.Scope) -> Grammar.Grammar Scope.Scope a -> Grammar.Grammar Scope.Scope a
noting after_ g = g {Grammar.parse = \s t -> fmap (\(a, s1, rest) -> (a, after_ a s1, rest)) (Grammar.parse g s t), Grammar.render = \s a -> fmap (fmap (after_ a)) (Grammar.render g s a)}

changes :: Grammar.Grammar Scope.Scope ModifyPowerToughness.ModifyPowerToughness
changes = offered (\m -> case m of Resized c -> Just c; _ -> Nothing)

rules :: Grammar.Grammar Scope.Scope PlayerStaticAbility.PlayerStaticAbility
rules = offered (\m -> case m of Governed a -> Just a; _ -> Nothing)

sets :: Grammar.Grammar Scope.Scope Text.Text
sets = offered (\m -> case m of FromSet code -> Just code; _ -> Nothing)

-- | The entries of one kind. 'Grammar.rather' puts them after the grammar's own
-- wordings.
offered :: (Ord a) => (Meaning -> Maybe a) -> Grammar.Grammar Scope.Scope a
offered kind =
  let kept = Maybe.mapMaybe (\e -> fmap ((,) (phrase e)) (kind (meaning e))) entries
      heeded = Map.fromList (fmap (\e -> (phrase e, Set.fromList (heeds e))) entries)
      -- What it speaks of was done, or paid.
      told p s = maybe True (\slots -> Set.isSubsetOf slots (Set.unions [Scope.filled s, Set.fromList (fmap Scope.done (Scope.wrought s)), Set.fromList (fmap snd (Scope.yielded s))])) (Map.lookup p heeded)
      heeding p s = s {Scope.unread = Set.difference (Scope.unread s) (Map.findWithDefault Set.empty p heeded)}
      meanings = Map.fromList kept
      -- Two may mean the same.
      phrases = Map.fromListWith (flip (<>)) (fmap (\(p, a) -> (a, [p])) kept)
      spelled = noting heeding . Grammar.admitting (\s p -> Scope.forgone s /= Just p && told p s) $ Grammar.spelled (fmap (\(p, _) -> (p, p)) kept)
   in (Grammar.partial (\p -> Map.lookup p meanings) (const Nothing) spelled) {Grammar.render = \s a -> Foldable.concatMap (Grammar.render spelled s) (Map.findWithDefault [] a phrases)}
