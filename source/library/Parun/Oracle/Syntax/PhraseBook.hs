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
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BoundMeasure as BoundMeasure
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
import qualified Parun.Types.CommanderColors as CommanderColors
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlWindow as ControlWindow
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Create as Create
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Protection as Protection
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
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.WhichTurn as WhichTurn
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
    entry "from the Lorwyn Eclipsed expansion" (FromSet (Text.pack "ECL")),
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
    -- CR 500.9.
    entry "that player gets an additional upkeep step after this step" (Instructed [Effect.AddStep (Phase.Beginning BeginningStep.Upkeep)]),
    entry "the number of turns you have begun" (Amount (Quantity.TurnsBegun TurnKind.AnyTurn you)),
    entry "they attacked you and/or a planeswalker you control" . Asked . Condition.Compares $
      let attacked kind = Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.Attacked (Just kind) (Just PlayerRelation.You) Nothing)
       in Compares.MkCompares
            (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.InSlot Trigger.attackingPlayer)) (Filter.Or (fmap attacked [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) Aggregation.Members))
            Comparison.AtLeast
            (Quantity.Literal 1),
    entry "until end of turn, that creature's controller may play that card and they may spend mana as though it were mana of any color to cast that spell" $
      Instructed
        [playing Duration.UntilEndOfTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "thatDamager")) (ObjectRef.InSlot (slot "exiled")) (ManaSpending.AnyColor ManaFilter.Any)],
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
      TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.Exactly, RollTrigger.result = RolledNumber.Highest, RollTrigger.roll = RollKind.AnyRoll, RollTrigger.reading = RollReading.NaturalResult}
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

entry :: String -> Meaning -> Entry
entry = MkEntry . Text.pack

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

-- | What is done for each opponent of whom that holds, one after another or not.
foreach :: Bool -> Condition.Condition -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
foreach individually whose body =
  Effect.ForEach
    ForEach.MkForEach
      { ForEach.ref = ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Relative PlayerRelation.Opponent, PlayersWho.who = Nothing, PlayersWho.whose = Just whose},
        ForEach.members = LoopMembers.Every,
        ForEach.slot = SlotName.MkSlotName (Text.pack "that"),
        ForEach.body = Seq.fromList body,
        ForEach.individually = individually,
        ForEach.payGate = Nothing,
        ForEach.outcomes = Map.empty,
        ForEach.order = LoopOrder.Apnap
      }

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

keywords :: Grammar.Grammar Scope.Scope [(Condition.Condition, Keyword.Keyword)]
keywords = offered (\m -> case m of Gained ks -> Just ks; _ -> Nothing)

rules :: Grammar.Grammar Scope.Scope PlayerStaticAbility.PlayerStaticAbility
rules = offered (\m -> case m of Governed a -> Just a; _ -> Nothing)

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
