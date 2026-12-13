{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Trigger over zone changes: the graveyard, exile and command
-- zones, entering and leaving the battlefield, and CR 603.10a's look-back at
-- the game state the leaving object left behind. The machinery is
-- Parun.TriggerSpec.
module Parun.ZoneTriggerSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.ManaSpec as ManaSpec
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Binding as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Life as Event
import qualified Parun.Engine.Event.Limit as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BecameDesignated as BecameDesignated
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastUnderWay as CastUnderWay
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChapterMoment as ChapterMoment
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CounteredKind as CounteredKind
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DrawnUnder as DrawnUnder
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FacedDilemma as FacedDilemma
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlipOutcome as FlipOutcome
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LostPermanent as LostPermanent
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.MadnessCost as MadnessCost
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PaymentMoment as PaymentMoment
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlacesSticker as PlacesSticker
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerExpends as PlayerExpends
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealTiming as RevealTiming
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RevealedThisWay as RevealedThisWay
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Saddling as Saddling
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- Parun.Engine.Event.Limit.gatherTriggers runs in Game since CR 603.7b's second
-- sentence became a question for the controller of a delayed entry that matched
-- two SIMULTANEOUS occurrences. No board in this module arms a delayed entry at
-- all, so nothing here is ever asked; Parun.EventTriggerSpec's Synthetic Singular
-- Cure is where the question is.
gathered :: GameState.GameState -> [PendingTrigger.PendingTrigger]
gathered gs = fst (fst (S.runPureWith S.identityAnswer gs (Event.gatherTriggers Nothing (Event.unscannedGrouped gs) [] gs)))

-- CR 702.29c: "'When you cycle this card' means 'When you discard this card to
-- pay an activation cost of a cycling ability.' These abilities trigger from
-- whatever zone the card winds up in after it's cycled."
--
-- Windcaller Aven is the card: a {4}{U}{U} 4/3 with flying, Cycling {U}, and
-- "When you cycle this card, target creature gains flying until end of turn".
-- The trigger is mandatory and its effect is Serpent's Gift's exact shape, so
-- the only new thing any test below can be passing on is the trigger itself.
cyclingTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
cyclingTriggerSpec s registry =
  Spec.describe s "CyclingTrigger" $ do
    -- The discriminating twin, and the reason CR 702.29c needs an event of its
    -- own rather than matching the zone change the discard already records: an
    -- ORDINARY discard of the same card, through the same CR 400.7 funnel, is
    -- not cycling and fires nothing.
    Spec.it s "CR 702.29c discarding the Aven without cycling fires nothing" $ do
      aven <- S.printingOf s registry "Windcaller Aven"
      island <- S.printingOf s registry "Island"
      piker <- S.printingOf s registry "Goblin Piker"
      let (creature, g0) = S.addPermanent piker S.alice (S.landsInPlay island 1)
          (g1, _) = S.handOne aven g0
          gs =
            g1
              { GameState.turn =
                  (GameState.turn g1)
                    { TurnRegisters.priority = Just S.alice
                    }
              }
          -- The same card, the same graveyard, one component over: a cost that
          -- discards a card of the player's choice rather than this one.
          discarded = S.runPure S.identityAnswer gs (Cost.payComponent S.manaPerformer PaymentMoment.OutsideResolution Nothing Map.empty S.alice S.noSource (CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.Type.And []) CardSelection.ByChoice Nothing)))
          after = S.runPure S.identityAnswer discarded Engine.settleForPriority
      Spec.assertEqWith s "the Aven really did reach the graveyard" (length (Game.zoneMembers Zone.Graveyard S.alice discarded)) 1
      Spec.assertEqWith s "nothing was put on the stack" (TurnRegisters.stack (GameState.turn after)) []
      Spec.assertBool s (not (Projection.hasKeyword Keyword.Type.Flying creature after)) "and the Piker never gained flying"
    -- CR 613.1f in a graveyard: Yixlid Jailer ({1}{B} Creature -- Zombie Wizard
    -- 2/1, "Cards in graveyards lose all abilities." -- checked against
    -- api.scryfall.com 2026-09-29) strips the Aven's trigger in the zone it
    -- winds up in, so the cycling fires nothing. A pair of boards differing only
    -- in whether bob's Jailer is in play, added after the Piker so the Piker
    -- stays the least-id target either way.
    Spec.it s "CR 702.29c Yixlid Jailer leaves a cycled Windcaller Aven nothing to trigger" $ do
      aven <- S.printingOf s registry "Windcaller Aven"
      island <- S.printingOf s registry "Island"
      piker <- S.printingOf s registry "Goblin Piker"
      jailer <- S.printingOf s registry "Yixlid Jailer"
      let (creature, g0) = S.addPermanent piker S.alice (S.landsInPlay island 1)
          (g1, avenId) = S.handOne aven g0
          without =
            g1
              { GameState.turn =
                  (GameState.turn g1)
                    { TurnRegisters.priority = Just S.alice
                    }
              }
          withJailer = snd (S.addPermanent jailer S.bob without)
          flies gs = case Activatable.abilitiesFor avenId gs of
            [ability] ->
              let cycled = S.runPure S.identityAnswer gs (Activate.activateAbility S.alice avenId ability)
                  after = S.runPure S.identityAnswer cycled (Engine.settleForPriority >> Stack.resolveTop)
               in Just (Projection.hasKeyword Keyword.Type.Flying creature after)
            _ -> Nothing
      Spec.assertEqWith s "CR 613.1f under the Jailer the Piker never gains flying" (flies withJailer) (Just False)
      Spec.assertEqWith s "CR 702.29c without it the trigger resolves and the Piker flies" (flies without) (Just True)

-- CR 113.6k: "A trigger condition that can't trigger from the battlefield
-- functions in all zones it can trigger from." Narcomoeba's "When this card is
-- put into your graveyard from your library" is such a condition -- the bearer
-- is in a graveyard when it fires, never on the battlefield -- so the scan has
-- to look somewhere other than the battlefield to find it.
--
-- The two Narcomoeba proving pairs, Tome Scour's live boundary scan and Corpse
-- Churn's CR 608.2h last known information (Event.eventTriggers'
-- `leftGraveyard`), are the scenarios under data/scenarios/zone-trigger/.
--
-- The Meren case turns that source around and proves its FILTER: Come Back Wrong
-- buries a Meren of Clan Nel Toth and returns her in the same resolution, and CR
-- 113.6k is what keeps her battlefield-only dies trigger from seeing the very
-- death that buried her. The Bloodghast case after it offers the same source to
-- an EARLIER event than the card's departure, one that is not its arrival.
graveyardTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
graveyardTriggerSpec s registry =
  let namesIn zone pid gs =
        Set.fromList (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))
      narcomoebaName = CardName.MkCardName $ Text.pack "Narcomoeba"
   in -- Exercises Corpse Churn's OPTIONAL clause, pinned by clause index rather
      -- than answered blanket-yes: clause 1 is the "you may return", clause 0 the
      -- mandatory mill, and Narcomoeba's own printed "may" is a ChooseOptional too
      -- -- a blanket yes would conflate the two.
      -- Corpse Churn resolved returning the card pinned by id, then any trigger
      -- placed and resolved.
      Spec.describe s "GraveyardTrigger" $ do
        -- "from your library" doing real work, half one: the same card moved
        -- out of a HAND reaches the same graveyard and must not trigger.
        Spec.it s "CR 113.6k Narcomoeba put into the graveyard from the HAND does not trigger" $ do
          narcomoeba <- S.printingOf s registry "Narcomoeba"
          let (handCard, gs) = S.addHandCard narcomoeba S.alice (Setup.emptyGame S.bothPlayers)
              buried = S.runPure S.identityAnswer gs (Event.changeZone Settle.none handCard Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered buried)) []
          Spec.assertBool s (Set.member narcomoebaName (namesIn Zone.Graveyard S.alice buried)) "it is in the graveyard"
        -- "from your library" doing real work, half two: dying is a move to
        -- the same graveyard from the battlefield, and is not this trigger.
        Spec.it s "CR 113.6k Narcomoeba dying from the BATTLEFIELD does not trigger" $ do
          narcomoeba <- S.printingOf s registry "Narcomoeba"
          let (creature, gs) = S.addPermanent narcomoeba S.alice (Setup.emptyGame S.bothPlayers)
              died = S.runPure S.identityAnswer gs (Event.changeZone Settle.none creature Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered died)) []
          Spec.assertBool s (Set.member narcomoebaName (namesIn Zone.Graveyard S.alice died)) "it is in the graveyard"
        -- "This card": a Narcomoeba already in the graveyard does not see another
        -- card milled into it, which matches its zones exactly.
        Spec.it s "CR 113.6k Narcomoeba in the graveyard does not see ANOTHER card milled" $ do
          narcomoeba <- S.printingOf s registry "Narcomoeba"
          island <- S.printingOf s registry "Island"
          let (_, gs0) = S.addGraveyardCard narcomoeba S.alice (Setup.emptyGame S.bothPlayers)
              (islandCard, gs) = S.addLibraryCard island S.alice gs0
              milled = S.runPure S.identityAnswer gs (Event.changeZone Settle.none islandCard Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered milled)) []
          Spec.assertEqWith s "both cards are in the graveyard" (Set.size (namesIn Zone.Graveyard S.alice milled)) 2
        -- The zone half, isolated from the mill: a graveyard card whose only
        -- trigger functions on the battlefield (CR 113.6's default) is not
        -- scanned into firing by an event it would have seen from play.
        Spec.it s "CR 113.6 a battlefield-only trigger in a graveyard is not scanned" $ do
          soulWarden <- S.printingOf s registry "Soul Warden"
          piker <- S.printingOf s registry "Goblin Piker"
          let (wardenCard, gs0) = S.addLibraryCard soulWarden S.alice (Setup.emptyGame S.bothPlayers)
              buried = S.runPure S.identityAnswer gs0 (Event.changeZone Settle.none wardenCard Zone.Graveyard)
              (pikerCard, gs1) = S.addHandCard piker S.alice buried
              entered = S.runPure S.identityAnswer gs1 (Event.changeZone Settle.none pikerCard Zone.Battlefield)
          Spec.assertBool s (Set.member (CardName.MkCardName $ Text.pack "Soul Warden") (namesIn Zone.Graveyard S.alice entered)) "the Warden is in the graveyard"
          Spec.assertEqWith s "and a creature entering fires nothing" (fmap PendingTrigger.source (gathered entered)) []
        -- Bloodghast's second line, a static ability reading "an opponent has 10
        -- or less life": the greatest negated opponent life total is at least -10.
        -- alice's own life is the control, since "an opponent" excludes her.
        Spec.it s "Bloodghast has haste only while an opponent has 10 or less life" $ do
          bloodghast <- S.printingOf s registry "Bloodghast"
          let (ghast, gs) = S.addPermanent bloodghast S.alice (Setup.emptyGame S.bothPlayers)
              withLife alice bob = gs {GameState.players = Map.adjust (\p -> p {Player.life = bob}) S.bob (Map.adjust (\p -> p {Player.life = alice}) S.alice (GameState.players gs))}
          Spec.assertBool s (Projection.hasKeyword Keyword.Type.Haste ghast (withLife 20 10)) "an opponent at 10: haste"
          Spec.assertBool s (not (Projection.hasKeyword Keyword.Type.Haste ghast (withLife 5 11))) "an opponent at 11 and alice at 5: no haste"

-- Gaea's Blessing {1}{G} Sorcery, "Target player shuffles up to three target
-- cards from their graveyard into their library. Draw a card. When this card is
-- put into your graveyard from your library, shuffle your graveyard into your
-- library." (name, cost, type line and oracle text checked against Scryfall.)
--
-- Narcomoeba's CR 113.6k condition carrying rule 701.24's OTHER shape: a set
-- rather than named objects (Effect.ShuffleIntoLibrary over
-- ObjectRef.EachCardInGraveyard), which is CR 701.24d -- "if an effect would
-- cause a player to shuffle a set of objects into a library, that library is
-- shuffled even if there are no objects in that set". The set is empty when the
-- graveyard is emptied in response, and the library named by the effect is then
-- the only thing left saying which library to shuffle (#558).
gaeasBlessingSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
gaeasBlessingSpec s registry =
  let -- CR 701.24a leaves a shuffle observable only through the order it
      -- produces, so the interpreter REVERSES it (Parun.TargetSpec's Riftsweeper cases,
      -- for the same reason). What order a shuffle leaves is not asserted
      -- anywhere -- a real one has none.
      reversing :: Prompt.Prompt r -> r
      reversing p = case p of
        Prompt.Shuffle ids -> reverse ids
        _ -> S.identityAnswer p
   in Spec.describe s "GaeasBlessing" $ do
        -- CR 701.24d, off a PAIR of boards differing in exactly one thing:
        -- whether the graveyard was emptied between the trigger going on the
        -- stack and its resolution. With the set empty there is no object left to
        -- read an owner off, so only the library the effect NAMES can be shuffled
        -- -- and the reversal is what shows it was.
        --
        -- THREE SEATS: bob's library is seeded and untouched, so "your library"
        -- is told apart from every library. carol holds the third seat so that
        -- bob is not simply "the other player".
        Spec.it s "CR 701.24d the library is shuffled even when the graveyard has been emptied in response" $ do
          blessing <- S.printingOf s registry "Gaea's Blessing"
          piker <- S.printingOf s registry "Goblin Piker"
          bolt <- S.printingOf s registry "Lightning Bolt"
          -- S.addLibraryCard puts each card ON TOP, so the second of each pair
          -- heads the library and the first sits under it.
          let (blessingId, g1) = S.addLibraryCard blessing S.alice S.threePlayerGame
              (herDeeperId, g2) = S.addLibraryCard piker S.alice g1
              (herTopId, g3) = S.addLibraryCard bolt S.alice g2
              (hisDeeperId, g4) = S.addLibraryCard bolt S.bob g3
              (hisTopId, board) = S.addLibraryCard piker S.bob g4
              buried = S.runPure S.identityAnswer board (Event.changeZone Settle.none blessingId Zone.Graveyard)
              placed = S.runPure S.identityAnswer buried Engine.settleForPriority
              emptied = case Game.zoneMembers Zone.Graveyard S.alice placed of
                -- CR 400.7 minted a fresh id when the card arrived, so the
                -- graveyard's own member is the one to exile.
                [buriedId] -> S.runPure S.identityAnswer placed (Event.changeZone Settle.none buriedId Zone.Exile)
                _ -> placed
              withCard = S.runPure reversing placed Stack.resolveTop
              withoutCard = S.runPure reversing emptied Stack.resolveTop
          Spec.assertEqWith s "the trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
          Spec.assertEqWith s "the control: it shuffles the graveyard's one card in, leaving the graveyard empty" (Game.zoneMembers Zone.Graveyard S.alice withCard) []
          Spec.assertEqWith s "and her library three" (length (Game.zoneMembers Zone.Library S.alice withCard)) 3
          Spec.assertEqWith s "exiled in response, the graveyard is empty before the trigger resolves" (Game.zoneMembers Zone.Graveyard S.alice emptied) []
          Spec.assertEqWith
            s
            "CR 701.24d: her library is shuffled all the same, and gains nothing -- the reversal shows through"
            (Game.zoneMembers Zone.Library S.alice withoutCard)
            [herDeeperId, herTopId]
          Spec.assertEqWith s "with bob's library neither shuffled nor added to" (Game.zoneMembers Zone.Library S.bob withoutCard) [hisTopId, hisDeeperId]
          Spec.assertEqWith s "and the trigger off the stack" (length (TurnRegisters.stack (GameState.turn withoutCard))) 0

-- CR 113.6m for a TRIGGERED ability: "an ability whose cost or effect specifies
-- that it moves the object it's on out of a particular zone functions only in
-- that zone". The rule says "an ability", not "an activated ability", and
-- Parun.ActivateSpec's Reassembling Skeleton is the same sentence read off an
-- activated one.
--
-- Squee, Goblin Nabob {2}{R} Legendary Creature -- Goblin 1/1, "At the beginning
-- of your upkeep, you may return this card from your graveyard to your hand."
-- (name, cost, type line, P/T and oracle text checked against Scryfall.) The
-- printing that makes the rule bite, because CR 113.6k cannot reach it: "at the
-- beginning of your upkeep" is a condition that triggers perfectly well from the
-- battlefield, so the only thing that says "graveyard" is the effect's own
-- words.
--
-- The controls are built to leave the zone derivation as the sole difference:
--
--   * Bitterblossom sits in the SAME graveyard, with the SAME condition, and its
--     effect names no zone. CR 113.6's default keeps it on the battlefield, so
--     the upkeep that fires Squee must pass it over. Without it, a scan that
--     simply offered every graveyard card's every ability would pass.
--   * Squee ON the battlefield at the same upkeep fires nothing, which is the
--     "functions ONLY in that zone" half.
-- Drought's FIRST sentence, "At the beginning of your upkeep, sacrifice this
-- enchantment unless you pay {W}{W}" (Oracle text checked against Scryfall) --
-- CR 118.12a's gate over a MANA cost, where Circling Vultures' is over a
-- component. The other two sentences are data/scenarios/cast-restriction's and
-- data/scenarios/activate's.
--
-- THREE boards, and the third is what makes the gate a real choice: an
-- implementation that sacrificed unconditionally passes the first, one that
-- never sacrificed passes the second, and only declining a payment alice could
-- have made tells "she was asked" from "she was charged".
droughtUpkeepSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
droughtUpkeepSpec s registry =
  let upkeep = Phase.Beginning BeginningStep.Upkeep
      beginUpkeep gs =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.alice))
          ( gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = upkeep,
                      TurnRegisters.activePlayer = S.alice
                    }
              }
          )
      -- Drought under alice with `plains` Plains beside it, her upkeep begun and
      -- the trigger settled onto the stack.
      board plains n = do
        drought <- S.printingOf s registry "Drought"
        let (droughtId, g1) = S.addPermanent drought S.alice (S.landsFor plains S.alice n (Setup.emptyGame S.bothPlayers))
        pure (droughtId, S.runPure S.identityAnswer (beginUpkeep g1) Engine.settleForPriority)
   in Spec.describe s "DroughtUpkeep" $ do
        -- CR 118.3: no white mana, so the payment is not on offer at all and the
        -- "unless" branch runs.
        Spec.it s "CR 118.12a with no white mana Drought sacrifices itself" $ do
          plains <- S.printingOf s registry "Plains"
          (droughtId, onStack) <- board plains 0
          let after = S.runPure (paysFor S.alice) onStack Stack.resolveTop
          Spec.assertBool s (not (S.onBattlefield droughtId after)) "Drought was sacrificed"
          Spec.assertEqWith s "CR 701.21a into alice's graveyard" (length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
          Spec.assertBool s (not (null (TurnRegisters.stack (GameState.turn onStack)))) "and the upkeep trigger really reached the stack"
        Spec.it s "CR 118.12a paying {W}{W} keeps it on the battlefield" $ do
          plains <- S.printingOf s registry "Plains"
          (droughtId, onStack) <- board plains 2
          let after = S.runPure (paysFor S.alice) onStack Stack.resolveTop
          Spec.assertBool s (S.onBattlefield droughtId after) "Drought survived"
          Spec.assertEqWith s "both Plains paid for it" (S.tappedCount S.alice after) 2
          Spec.assertEqWith s "and nothing reached her graveyard" (length (Game.zoneMembers Zone.Graveyard S.alice after)) 0
        -- The same board, the other answer: the payment is a "may", so declining
        -- one alice could have made is what runs the branch.
        Spec.it s "CR 118.12a declining the payment sacrifices it even off two Plains" $ do
          plains <- S.printingOf s registry "Plains"
          (droughtId, onStack) <- board plains 2
          let after = S.runPure S.identityAnswer onStack Stack.resolveTop
          Spec.assertBool s (not (S.onBattlefield droughtId after)) "Drought was sacrificed"
          Spec.assertEqWith s "with both Plains still untapped" (S.tappedCount S.alice after) 0

graveyardEffectZoneTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
graveyardEffectZoneTriggerSpec s registry =
  let squeeName = CardName.MkCardName (Text.pack "Squee, Goblin Nabob")
      upkeep = Phase.Beginning BeginningStep.Upkeep
      beginUpkeep gs =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.alice))
          ( gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = upkeep,
                      TurnRegisters.activePlayer = S.alice
                    }
              }
          )
      settle :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      settle answer gs = S.runPure answer gs Engine.settleForPriority
      namesIn zone pid gs =
        Set.fromList (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))
      -- Takes every "may". Squee's is the only one `buriedBoard` can raise --
      -- Bitterblossom's mode is mandatory -- so this is not a blanket yes
      -- standing in for a specific answer.
      takeOptional :: Prompt.Prompt r -> r
      takeOptional p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        _ -> S.identityAnswer p
      -- alice's graveyard: Squee, and Bitterblossom as the control. Returns
      -- Squee's graveyard id and the board with alice's upkeep begun.
      buriedBoard = do
        squee <- S.printingOf s registry "Squee, Goblin Nabob"
        bitterblossom <- S.printingOf s registry "Bitterblossom"
        let (_, g1) = S.addGraveyardCard bitterblossom S.alice (Setup.emptyGame S.bothPlayers)
            (squeeId, g2) = S.addGraveyardCard squee S.alice g1
        pure (squeeId, beginUpkeep g2)
   in Spec.describe s "GraveyardEffectZoneTrigger" $ do
        -- End to end through the real engine: the trigger is placed, resolves,
        -- and CR 400.7's funnel moves the card to alice's hand.
        Spec.it s "CR 113.6m whole card: it resolves and Squee returns to its owner's hand" $ do
          (_, gs) <- buriedBoard
          let placed = settle takeOptional gs
              after = S.runPure takeOptional placed Stack.resolveTop
          Spec.assertEqWith s "the trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
          Spec.assertBool s (Set.member squeeName (namesIn Zone.Hand S.alice after)) "Squee is in hand"
          Spec.assertBool s (not (Set.member squeeName (namesIn Zone.Graveyard S.alice after))) "and no longer in the graveyard"
          -- The control, in the same graveyard and under the same condition:
          -- Bitterblossom's effect names no zone, so CR 113.6's default leaves it
          -- on the battlefield and its "you lose 1 life" never runs.
          Spec.assertEqWith s "the Bitterblossom in the graveyard cost alice nothing" (S.lifeOf S.alice after) (Just 20)
        -- CR 603.5: the "may" is a real choice. The trigger is placed either way,
        -- so declining tells the zone gate apart from the mode gate.
        Spec.it s "CR 603.5 declining the may leaves Squee in the graveyard" $ do
          (_, gs) <- buriedBoard
          let placed = settle S.identityAnswer gs
              after = S.runPure S.identityAnswer placed Stack.resolveTop
          Spec.assertEqWith s "the trigger reached the stack anyway" (length (TurnRegisters.stack (GameState.turn placed))) 1
          Spec.assertBool s (Set.member squeeName (namesIn Zone.Graveyard S.alice after)) "Squee is still in the graveyard"
          Spec.assertBool s (not (Set.member squeeName (namesIn Zone.Hand S.alice after))) "and not in hand"

-- CR 113.6m's exemption and CR 113.6k's second sentence, per trigger condition:
-- data/cards/synthetic-homing-nabob.json, "When this creature dies or at the
-- beginning of your upkeep, return this card from your graveyard to your hand."
-- Synthetic: Scryfall `o:"dies or" o:"from your graveyard"`, 2026-09-23, finds
-- only Kaya the Inexorable, whose "return it" names no origin; a printing of
-- that shape with an origin would replace this card.
--
-- The dies half names the graveyard card through `became` and the upkeep half
-- through the source slot, so the payload moves it under either.
--
-- The dies half is exempted to the battlefield; the upkeep half is not, and
-- functions only in the graveyard. The graveyard leg is the one an
-- ability-wide exemption loses.
anyOfEffectZoneTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
anyOfEffectZoneTriggerSpec s registry =
  let nabobName = CardName.MkCardName (Text.pack "Synthetic Homing Nabob")
      upkeep = Phase.Beginning BeginningStep.Upkeep
      beginUpkeep gs =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.alice))
          ( gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = upkeep,
                      TurnRegisters.activePlayer = S.alice
                    }
              }
          )
      settle gs = S.runPure S.identityAnswer gs Engine.settleForPriority
      resolveTop gs = S.runPure S.identityAnswer gs Stack.resolveTop
      namesIn zone pid gs =
        Set.fromList (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))
   in Spec.describe s "AnyOfEffectZoneTrigger" $ do
        Spec.it s "CR 113.6m the upkeep half triggers from the graveyard and returns the card" $ do
          nabob <- S.printingOf s registry "Synthetic Homing Nabob"
          let (_, g1) = S.addGraveyardCard nabob S.alice (Setup.emptyGame S.bothPlayers)
              placed = settle (beginUpkeep g1)
              after = resolveTop placed
          Spec.assertBool s (Set.member nabobName (namesIn Zone.Hand S.alice after)) "the Nabob is in alice's hand"
          Spec.assertBool s (not (Set.member nabobName (namesIn Zone.Graveyard S.alice after))) "and no longer in her graveyard"
          Spec.assertEqWith s "the trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
        -- Only the MATCH is narrowed to the upkeep half: the pending trigger
        -- carries the printed ability, which CR 707.9a's "except it has this
        -- ability" copies off the stack.
        Spec.it s "CR 113.6k the trigger carries the whole printed ability" $ do
          nabob <- S.printingOf s registry "Synthetic Homing Nabob"
          let (_, g1) = S.addGraveyardCard nabob S.alice (Setup.emptyGame S.bothPlayers)
          Spec.assertEqWith
            s
            "both halves of the AnyOf"
            (fmap (TriggeredAbility.condition . PendingTrigger.ability) (gathered (beginUpkeep g1)))
            (fmap TriggeredAbility.condition (Face.triggeredAbilities (S.combinedFace nabob)))
        Spec.it s "CR 113.6m the dies half is exempted, triggers once from the battlefield, and returns the card" $ do
          nabob <- S.printingOf s registry "Synthetic Homing Nabob"
          let (victim, g1) = S.addPermanent nabob S.alice (Setup.emptyGame S.bothPlayers)
              placed = settle (S.runPure S.identityAnswer g1 (Event.destroy Settle.none Regenerability.Regenerable [victim]))
              after = resolveTop placed
          Spec.assertEqWith s "exactly one trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
          Spec.assertBool s (Set.member nabobName (namesIn Zone.Hand S.alice after)) "the Nabob is in alice's hand"
          Spec.assertEqWith s "the creature really died first" (Game.lookupObject victim placed) Nothing

-- CR 114.4: "abilities of emblems function in the command zone" -- the third zone
-- Parun.Engine.Event.Trigger.eventTriggers scans, and the only one whose membership is
-- decided by the OBJECT rather than by the trigger condition (CR 113.6p).
--
-- Ajani, Adversary of Tyrants {2}{W}{W} Legendary Planeswalker -- Ajani, loyalty
-- 4. "-7: You get an emblem with \"At the beginning of your end step, create three
-- 1/1 white Cat creature tokens with lifelink.\"" (Name, cost, type line, loyalty
-- and oracle text checked against Scryfall.) The pool's first emblem with a
-- triggered ability, so before this the ability was authorable and inert.
--
-- The board holds the vacuity traps down:
--
--   * The emblem is the ONLY bearer, and CR 114.1 keeps it in the command zone
--     for its whole existence -- there is no battlefield reading of this ability
--     for the assertion to be passing on instead.
--
-- The trigger's gathering and resolution, and the other seat's end step, are
-- scenarios under data/scenarios/zone-trigger.
commandZoneTriggerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
commandZoneTriggerSpec s registry =
  let catName = CardName.MkCardName (Text.pack "Cat Token")
      cats gs = length (filter (\oid -> fmap Face.name (Game.faceOf oid gs) == Just catName) (Set.toList (GameState.battlefield gs)))
      ultimate = 2 :: Int
      -- alice's Ajani at seven loyalty, its ultimate activated and resolved, at
      -- three seats. The loyalty is a fixture rather than seven turns of +1: CR
      -- 306.5b's counters are what the ability's cost pays, and how they got there
      -- is no part of what this asks.
      emblemBoard = do
        ajani <- S.printingOf s registry "Ajani, Adversary of Tyrants"
        let (ajaniId, g1) = S.addPermanent ajani S.alice S.threePlayerGame
            armed = S.addCounter CounterKind.Loyalty 7 ajaniId g1
            used = case drop ultimate (Face.activatedAbilities (S.combinedFace ajani)) of
              ability : _ -> S.runPure S.identityAnswer armed (do Activate.activateAbility S.alice ajaniId ability; Stack.resolveTop)
              [] -> armed
        pure (Set.toList (GameState.command used), used)
   in Spec.describe s "CommandZoneTrigger" $ do
        -- The premise, asserted rather than assumed: CR 114.2 put one emblem in
        -- the command zone, and it is on nobody's battlefield.
        Spec.it s "CR 114.2 the ultimate puts one emblem in the command zone" $ do
          (emblems, gs) <- emblemBoard
          Spec.assertEqWith s "one emblem" (length emblems) 1
          Spec.assertEqWith s "no Cats yet" (cats gs) 0

-- CR 603.8 on an emblem: a STATE trigger, which Parun.Engine.Event.Trigger.stateTriggers
-- gathers rather than eventTriggers, from the command zone CR 114.4 names.
--
-- Synthetic Empty Hand Idol {2} Artifact. "{T}: You get an emblem with \"When you
-- have no cards in hand, each opponent loses 3 life.\"" Synthetic because no
-- printing reaches it: MTGJSON's 2026-08-23 dump, every emblem text and every
-- Emblem, Vanguard, Conspiracy, Dungeon, Plane and Scheme card scanned for a line
-- opening "When " that is not an event, finds only the plane Aretopolis ("When
-- Aretopolis has ten or more scroll counters on it, planeswalk."), which needs
-- counters on a plane (#5203).
--
-- Three seats, and only alice's hand decides: bob's and carol's are empty on
-- both boards, so a scan reading "you" as any player would fire on the negative.
emblemStateTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
emblemStateTriggerSpec s registry =
  let settle gs = snd (Engine.runGamePure S.identityAnswer gs Engine.settleForPriority)
      -- alice's Idol activated and resolved, optionally with one card in her hand.
      emblemBoard holding = do
        idol <- S.printingOf s registry "Synthetic Empty Hand Idol"
        swamp <- S.printingOf s registry "Swamp"
        let (idolId, g0) = S.addPermanent idol S.alice S.threePlayerGame
            g1 = if holding then snd (S.addHandCard swamp S.alice g0) else g0
            used = case Face.activatedAbilities (S.combinedFace idol) of
              ability : _ -> S.runPure S.identityAnswer g1 (do Activate.activateAbility S.alice idolId ability; Stack.resolveTop)
              [] -> g1
        pure (Set.toList (GameState.command used), used)
   in Spec.describe s "CommandZoneStateTrigger" $ do
        Spec.it s "CR 114.4 / 603.8 whole card: an empty hand makes each opponent lose 3" $ do
          (emblems, gs) <- emblemBoard False
          let placed = settle gs
              after = S.runPure S.identityAnswer placed Stack.resolveTop
          Spec.assertEqWith s "bob and carol lost 3, alice nothing" (fmap (\x -> S.lifeOf x after) [S.alice, S.bob, S.carol]) [Just 20, Just 17, Just 17]
          Spec.assertEqWith s "one emblem" (length emblems) 1
        -- CR 603.8: armed again only once THIS instance leaves the stack.
        Spec.it s "CR 603.8 a second settle pass leaves one instance on the stack" $ do
          (_, gs) <- emblemBoard False
          Spec.assertEqWith s "one instance" (length (TurnRegisters.stack (GameState.turn (settle (settle gs))))) 1
        -- The negative: the same board, alice holding one card.
        Spec.it s "CR 109.5 a card in its controller's hand arms nothing" $ do
          (_, gs) <- emblemBoard True
          Spec.assertEqWith s "nothing triggered" (length (TurnRegisters.stack (GameState.turn (settle gs)))) 0

-- Serra Avatar ({4}{W}{W}{W} Creature -- Avatar, printed */*), second line: "When
-- Serra Avatar is put into a graveyard from anywhere, shuffle it into its
-- owner's library." Oracle text verified against Scryfall. Its first line, the
-- CR 604.3 life-total P/T, is Parun.PowerToughnessSpec's half.
--
-- CR 603.6c's LAST sentence is the whole reason this is a condition of its own:
-- "An ability that triggers when a card is put into a certain zone 'from
-- anywhere' is never treated as a leaves-the-battlefield ability, even if an
-- object is put into that zone from the battlefield." Two things follow that
-- a self death gets the other way round, and the tests below are built to tell them
-- apart:
--
--   * a NON-battlefield origin fires it. A discarded or milled Serra Avatar
--     never left the battlefield, and encoding this trigger as a death would
--     leave it in the graveyard.
--   * no CR 603.10a look-back. Not being a leaves-the-battlefield ability, this
--     condition is absent from that rule's list of exceptions, so CR 603.10's
--     normal reading applies and the bearer is the CR 400.7 incarnation that
--     ARRIVED in the graveyard -- which is also the card the shuffle has to move,
--     so "self" names it directly and no `became` slot is needed.
--
-- CR 113.6k puts the ability in the graveyard, exactly as it does Narcomoeba's
-- above, and for a nearer reason: this condition can never trigger with its
-- bearer on the battlefield, however the card got to the graveyard.
serraAvatarSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
serraAvatarSpec s registry =
  let avatarName = CardName.MkCardName (Text.pack "Serra Avatar")
      namesIn zone pid gs =
        Set.fromList (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))
      -- Settle so any trigger reaches the stack, then resolve it.
      fireTrigger gs =
        let placed = S.runPure S.identityAnswer gs Engine.settleForPriority
         in (placed, S.runPure S.identityAnswer placed Stack.resolveTop)
      -- One Serra Avatar in a zone of alice's, with priority so
      -- Engine.settleForPriority has somewhere to give it.
      cardIn place = do
        avatar <- S.printingOf s registry "Serra Avatar"
        let (oid, gs) = place avatar S.alice (Setup.emptyGame S.bothPlayers)
        pure
          ( oid,
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.priority = Just S.alice
                    }
              }
          )
   in Spec.describe s "Serra Avatar" $ do
        -- "FROM ANYWHERE" doing real work, half one, and the falsifier for
        -- encoding this trigger as a death: a discarded Serra Avatar never
        -- touched the battlefield, and CR 700.4's "dies" would have nothing to
        -- say about it.
        Spec.it s "CR 603.6 a Serra Avatar put into the graveyard from the HAND triggers" $ do
          (handCard, gs) <- cardIn S.addHandCard
          let discarded = S.runPure S.identityAnswer gs (Event.changeZone Settle.none handCard Zone.Graveyard)
              (placed, after) = fireTrigger discarded
          Spec.assertEqWith s "the trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
          Spec.assertBool s (Set.member avatarName (namesIn Zone.Library S.alice after)) "it is in its owner's library"
          Spec.assertBool s (not (Set.member avatarName (namesIn Zone.Graveyard S.alice after))) "and no longer in the graveyard"
        -- Half two, and the falsifier for the other direction -- collapsing this
        -- condition into Narcomoeba's library origin. A mill
        -- fires BOTH conditions; the hand case above is what only this one sees.
        Spec.it s "CR 603.6 a Serra Avatar milled from the LIBRARY triggers" $ do
          (libraryCard, gs) <- cardIn S.addLibraryCard
          let milled = S.runPure S.identityAnswer gs (Event.changeZone Settle.none libraryCard Zone.Graveyard)
              (placed, after) = fireTrigger milled
          Spec.assertEqWith s "the trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
          Spec.assertBool s (Set.member avatarName (namesIn Zone.Library S.alice after)) "it is back in its owner's library"
        -- The DESTINATION is the whole condition, so it has to be load-bearing:
        -- an Avatar exiled off the battlefield left the battlefield just as
        -- surely and reached no graveyard, so this must stay silent where
        -- a self Leaves would fire.
        --
        -- Asserted against Event.matchesTrigger DIRECTLY, and deliberately not
        -- through a gathered scan: an exiled card is not among the graveyard
        -- candidates eventTriggers offers, so a scan-level assertion would pass
        -- whether or not this condition reads the destination at all. Both
        -- destinations are asserted from the one event shape, so the True side is
        -- what makes the False side mean something.
        Spec.it s "CR 603.6 only a GRAVEYARD destination matches: exile does not" $ do
          (creature, gs) <- cardIn S.addPermanent
          let moveTo to = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange creature creature Zone.Battlefield to) S.emptyCharacteristics)
              matches = Event.matchesTrigger gs creature S.alice (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard))
          Spec.assertBool s (matches (moveTo Zone.Graveyard)) "a graveyard-bound move matches"
          Spec.assertBool s (not (matches (moveTo Zone.Exile))) "an exile-bound move does not"
        -- The gameplay-level companion to the pair above: an Avatar exiled off
        -- the battlefield really does leave nothing on the stack.
        Spec.it s "CR 603.6 a Serra Avatar EXILED from the battlefield triggers nothing" $ do
          (creature, gs) <- cardIn S.addPermanent
          let exiled = S.runPure S.identityAnswer gs (Event.changeZone Settle.none creature Zone.Exile)
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered exiled)) []
          Spec.assertBool s (Set.member avatarName (namesIn Zone.Exile S.alice exiled)) "it is in exile"

-- Planar Void ({B} Enchantment): "Whenever another card is put into a graveyard
-- from anywhere, exile that card." Oracle text verified against Scryfall
-- 2026-09-02. The bystander reading of the condition Serra Avatar prints
-- self-scoped above, and the pool's producer for CR 713.8's Example, whose meld
-- board is Parun.MeldSpec's.
--
-- Three things separate it from the conditions on either side of it, one test
-- each below:
--
--   * the ARRIVING card is what the payload acts on -- "exile that card" reads
--     CR 400.7e's `became` slot, and the departed id CR 400.7 deleted would move
--     nothing.
--   * a NON-battlefield origin fires it, CR 603.6c's last sentence again, so
--     a bystander's death would leave the discarded card in the graveyard.
--   * "another" excludes the Void's own arrival, and by CR 603.10's first
--     sentence rather than by the Filter: a permanent put into a graveyard is
--     not among the objects that exist immediately after the event that put it
--     there.
planarVoidSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
planarVoidSpec s registry =
  let namesIn zone pid gs =
        Set.fromList (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))
      pikerName = CardName.MkCardName (Text.pack "Goblin Piker")
      voidName = CardName.MkCardName (Text.pack "Planar Void")
      -- Planar Void on alice's battlefield, with priority so
      -- Engine.settleForPriority has somewhere to give a trigger.
      withVoid = do
        void <- S.printingOf s registry "Planar Void"
        let (voidId, gs) = S.addPermanent void S.alice (Setup.emptyGame S.bothPlayers)
        pure
          ( voidId,
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.priority = Just S.alice
                    }
              }
          )
      fireTrigger gs =
        let placed = S.runPure S.identityAnswer gs Engine.settleForPriority
         in (placed, S.runPure S.identityAnswer placed Stack.resolveTop)
   in Spec.describe s "Planar Void" $ do
        -- The gameplay-level proof: a creature dies with the Void out, and the
        -- card it became is exiled out of the graveyard rather than left there.
        Spec.it s "CR 603.6 whole card: a destroyed creature's card is exiled out of the graveyard" $ do
          piker <- S.printingOf s registry "Goblin Piker"
          (_, board) <- withVoid
          let (pikerId, gs) = S.addPermanent piker S.alice board
              died = S.runPure S.identityAnswer gs (Event.destroy Settle.none Regenerability.Regenerable [pikerId])
              (placed, after) = fireTrigger died
          Spec.assertBool s (Set.member pikerName (namesIn Zone.Exile S.alice after)) "CR 603.6 the arriving card was exiled"
          Spec.assertBool s (not (Set.member pikerName (namesIn Zone.Graveyard S.alice after))) "and left the graveyard"
          -- The proxies, kept after the behaviour: the card really did reach the
          -- graveyard first, and exactly one trigger did the exiling.
          Spec.assertBool s (Set.member pikerName (namesIn Zone.Graveyard S.alice died)) "setup: it died into the graveyard"
          Spec.assertEqWith s "one trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
        -- "FROM ANYWHERE" doing real work: a discarded card never left the
        -- battlefield, so a bystander's death would say nothing about it.
        Spec.it s "CR 603.6 a card put into the graveyard from the HAND is exiled too" $ do
          piker <- S.printingOf s registry "Goblin Piker"
          (_, board) <- withVoid
          let (handCard, gs) = S.addHandCard piker S.alice board
              discarded = S.runPure S.identityAnswer gs (Event.changeZone Settle.none handCard Zone.Graveyard)
              (placed, after) = fireTrigger discarded
          Spec.assertBool s (Set.member pikerName (namesIn Zone.Exile S.alice after)) "CR 603.6 the discarded card was exiled"
          Spec.assertEqWith s "one trigger reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 1
        -- The printed "another", and the negative half of the pair above: the
        -- SAME board minus the second permanent. CR 603.10's first sentence is
        -- what declines it -- the Void is not on the battlefield immediately
        -- after the event that put it into the graveyard -- so nothing is
        -- gathered at all and its own card stays where it landed.
        Spec.it s "CR 603.10 the Void's OWN arrival in the graveyard triggers nothing" $ do
          (voidId, board) <- withVoid
          let died = S.runPure S.identityAnswer board (Event.destroy Settle.none Regenerability.Regenerable [voidId])
              settled = S.runPure S.identityAnswer died Engine.settleForPriority
              -- Resolved as well as settled, so the exile assertion below is
              -- about a trigger that DIDN'T FIRE rather than one that merely sat
              -- on the stack unresolved. Stack.resolveTop over the empty stack
              -- this board leaves is a no-op.
              after = S.runPure S.identityAnswer settled Stack.resolveTop
          Spec.assertBool s (not (Set.member voidName (namesIn Zone.Exile S.alice after))) "CR 603.10 it does not exile its own card"
          Spec.assertBool s (Set.member voidName (namesIn Zone.Graveyard S.alice after)) "CR 603.10 which stays in the graveyard"
          -- The proxies, kept after the behaviour: nothing was gathered and
          -- nothing reached the stack, so the card above is unexiled because the
          -- condition declined rather than because a trigger went unresolved.
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered died)) []
          Spec.assertEqWith s "and nothing reached the stack" (length (TurnRegisters.stack (GameState.turn settled))) 0

-- CR 603.6c: leaves-the-battlefield abilities "trigger when a permanent moves
-- from the battlefield to another zone ... written as, but aren't limited to,
-- 'When [this object] leaves the battlefield, . . .' or 'Whenever [something]
-- is put into a graveyard from the battlefield, . . . .'" Doomed Traveler
-- prints the second of those in its abbreviated form: CR 700.4 says "the term
-- dies means 'is put into a graveyard from the battlefield.'"
--
-- CR 603.10a is what makes it more than a tenth condition: "Some zone-change
-- triggers look back in time. These are leaves-the-battlefield abilities ...",
-- so the match is against the game as it was IMMEDIATELY BEFORE the event. By
-- the time the scan runs, the Traveler is a card in a graveyard with a fresh id
-- (CR 400.7) and nothing is on the battlefield to find -- which is what makes
-- the token appearing at all the discriminating assertion here.
diesTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
diesTriggerSpec s registry =
  let -- alice: one Mountain (Lightning Bolt's {R}), a Doomed Traveler in play,
      namesIn zone pid gs =
        Set.fromList (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))
      travelerName = CardName.MkCardName $ Text.pack "Doomed Traveler"
   in Spec.describe s "DiesTrigger" $ do
        -- CR 700.4 doing real work: "dies" is NARROWER than CR 603.6c's
        -- leaves-the-battlefield. The same permanent moved from the
        -- battlefield to EXILE has left the battlefield and has not died.
        Spec.it s "CR 700.4 a Traveler exiled from the battlefield does not trigger" $ do
          doomedTraveler <- S.printingOf s registry "Doomed Traveler"
          let (traveler, gs) = S.addPermanent doomedTraveler S.alice (Setup.emptyGame S.bothPlayers)
              exiled = S.runPure S.identityAnswer gs (Event.changeZone Settle.none traveler Zone.Exile)
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered exiled)) []
          Spec.assertBool s (Set.member travelerName (namesIn Zone.Exile S.alice exiled)) "it is in exile"
        -- The other half of "from the battlefield": the same card discarded
        -- reaches the same graveyard and has not died (CR 700.4).
        Spec.it s "CR 700.4 a Traveler discarded from the HAND does not trigger" $ do
          doomedTraveler <- S.printingOf s registry "Doomed Traveler"
          let (traveler, gs) = S.addHandCard doomedTraveler S.alice (Setup.emptyGame S.bothPlayers)
              discarded = S.runPure S.identityAnswer gs (Event.changeZone Settle.none traveler Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered discarded)) []
        -- Self-scoped: SOME OTHER creature dying is not this Traveler's
        -- death, even though the Traveler is right there to see it.
        Spec.it s "CR 603.6c another creature dying does not fire the Traveler's trigger" $ do
          doomedTraveler <- S.printingOf s registry "Doomed Traveler"
          piker <- S.printingOf s registry "Goblin Piker"
          let (_, withTraveler) = S.addPermanent doomedTraveler S.alice (Setup.emptyGame S.bothPlayers)
              (pikerId, gs) = S.addPermanent piker S.alice withTraveler
              died = S.runPure S.identityAnswer gs (Event.changeZone Settle.none pikerId Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (fmap PendingTrigger.source (gathered died)) []
        -- CR 603.3a through CR 603.10a's look-back: "the player who controlled
        -- the ability's source at the time it triggered" is read from the game
        -- as it was immediately BEFORE the death, so a Traveler bob owns but
        -- alice has stolen with Control Magic hands ALICE the Spirit. Reading
        -- the graveyard card's owner instead would answer bob.
        Spec.it s "CR 603.3a the trigger is controlled by whoever controlled the Traveler as it died" $ do
          doomedTraveler <- S.printingOf s registry "Doomed Traveler"
          controlMagic <- S.printingOf s registry "Control Magic"
          let (traveler, withTraveler) = S.addPermanent doomedTraveler S.bob (Setup.emptyGame S.bothPlayers)
              (aura, withAura) = S.addPermanent controlMagic S.alice withTraveler
              stolen = S.attach aura traveler withAura
              died = S.runPure S.identityAnswer stolen (Event.changeZone Settle.none traveler Zone.Graveyard)
          Spec.assertEqWith s "alice controlled it as it died" (Projection.controllerOf traveler stolen) (Just S.alice)
          Spec.assertEqWith s "so the trigger is hers, not its owner's" (fmap PendingTrigger.controller (gathered died)) [S.alice]

-- CR 603.6c's SECOND written form with a BYSTANDER bearer -- "Whenever
-- [something] is put into a graveyard from the battlefield", narrowed by CR
-- 700.4's "dies" -- and Meren of Clan Nel Toth {2}{B}{G} Legendary Creature --
-- Human Shaman 3/4, "Whenever another creature you control dies, you get an
-- experience counter", the card that proves it.
--
-- diesTriggerSpec above is the SELF-scoped half of the same rule: there the
-- bearer IS the permanent that died. Here the bearer watches, so the three
-- printed words that narrow the watching are three arms of the condition's own
-- Filter, exactly as Soul Warden's "another" is (#163) -- "creature" is
-- HasCardType, "you control" is HeldBy Controller You read against CR 109.5's you
-- (the ability's controller, CR 603.3a), and "another" is Not IsSource. Each
-- gets a falsifier below, because a condition that ignored any one of them
-- would still pass the whole-card case.
--
-- The dying permanent is read from CR 608.2h last known information, which is
-- not an implementation convenience but CR 603.10a ("some zone-change triggers
-- look back in time. These are leaves-the-battlefield abilities ...") read
-- through CR 603.10's own definition of looking back: "using the existence of
-- those abilities and the appearance of objects immediately prior to the
-- event." By the CR 117.5 boundary the creature is a card in a graveyard,
-- CR 108.4 says "a card doesn't have a controller unless that card represents a
-- permanent or spell", and CR 108.4a would hand a matcher reading the graveyard
-- card its OWNER instead -- so a creature its controller had stolen would be
-- credited back to the player who no longer had it. The Control Magic case at
-- the end is that falsifier.
--
-- Meren's SECOND ability -- the end-step reanimation -- is `merenEndStepSpec`
-- below; the last assertion in this group is what keeps the two from drifting
-- onto different cards.
--
-- Two cases here kill the bearer and another creature in one batch, and they are
-- a PAIR: CR 704.3 makes Day of Judgment's deaths one event, so Meren sees the
-- Piker that died alongside her, while a Salt Road Skirmish that destroys her and
-- then buries two tokens later in the same batch is a sequence, and she sees
-- neither. Both are needed -- admitting the whole batch passes the first and
-- answers the second 2 -- and the first is asserted for BOTH object-id orders,
-- since that is what makes it a test of the rule rather than of the id minting.
permanentDiesSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
permanentDiesSpec s registry =
  let anotherCreatureYouControl =
        Filter.Type.And
          [ Filter.Type.HasCardType CardType.Creature,
            Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You),
            Filter.Type.Not Filter.Type.IsSource
          ]
      sourcesOf gs = fmap PendingTrigger.source (gathered gs)
      experienceOf = S.playerCounterOf PlayerCounterKind.Experience
      -- alice's Meren beside one creature of `victim`'s printing, controlled by
      -- `owner`.
      merenBeside victim owner gs0 = do
        meren <- S.printingOf s registry "Meren of Clan Nel Toth"
        printing <- S.printingOf s registry victim
        let (merenId, withMeren) = S.addPermanent meren S.alice gs0
            (victimId, gs) = S.addPermanent printing owner withMeren
        pure (merenId, victimId, gs)
   in Spec.describe s "PermanentDies" $ do
        -- The control that keeps the case above from being answered by simply
        -- admitting everything in the batch. Three groups, ONE batch: alice's
        -- Salt Road Skirmish destroys her own Meren (CR 701.8), then creates two
        -- 1/1 Warrior tokens later in that same resolution, and the CR 117.5
        -- settle's first state-based-action pass buries both as 0/0 under Night
        -- of Souls' Betrayal (CR 704.5f). TurnRegisters.scannedThrough is not bumped
        -- until the trigger scan, so all three share a batch -- and none of them
        -- shares Meren's event.
        --
        -- ZERO counters is the rules answer: two creatures alice controls die
        -- STRICTLY AFTER Meren left, so CR 603.10a's "immediately prior to the
        -- event" reads a board she is not on. A look-back that took the whole
        -- batch rather than the event's own group would answer 2.
        --
        -- The target is pinned by ObjectId rather than left to
        -- S.identityAnswer's least Recipient, the way the Bolt above is.
        Spec.it s "CR 603.10a a Meren who died earlier in the batch sees neither token buried later in it" $ do
          swamp <- S.printingOf s registry "Swamp"
          meren <- S.printingOf s registry "Meren of Clan Nel Toth"
          night <- S.printingOf s registry "Night of Souls' Betrayal"
          skirmish <- S.printingOf s registry "Salt Road Skirmish"
          let (merenId, withMeren) = S.addPermanent meren S.alice (Setup.emptyGame S.bothPlayers)
              (_, withNight) = S.addPermanent night S.alice withMeren
              withLands = List.foldl' (\gs _ -> snd (S.addPermanent swamp S.alice gs)) withNight [1 :: Int .. 4]
              (withSpell, spell) = S.handOne skirmish withLands
              answer :: Prompt.Prompt r -> r
              answer p = case p of
                Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature merenId))) sets
                _ -> S.identityAnswer p
              afterCast = S.runPure answer withSpell (S.cast S.alice spell)
              resolved = S.runPure answer afterCast Stack.resolveTop
              settled = S.runPure answer resolved Engine.settleForPriority
          Spec.assertEqWith s "Meren was destroyed by her controller's own spell" (Game.lookupObject merenId settled) Nothing
          Spec.assertEqWith s "the two tokens entered and were buried as 0/0" (length (filter (\zc -> ZoneChange.from zc == Zone.Battlefield && ZoneChange.to zc == Zone.Graveyard) (S.zoneChangesOf settled))) 3
          Spec.assertEqWith s "nothing reached the stack" (length (TurnRegisters.stack (GameState.turn settled))) 0
          Spec.assertEqWith s "and alice has no experience counters at all" (experienceOf S.alice settled) 0
        -- "ANOTHER", the Filter's Not IsSource arm. Meren's own death IS a
        -- creature alice controls dying, so the silence has to come from the
        -- exclusion rather than from the condition failing to see the death at
        -- all -- and the second pair of assertions is what tells those apart:
        -- the same bearer, the same event, and a Filter differing only in the
        -- exclusion fires. That also exercises the CR 608.2h read on a bearer
        -- and a candidate that are one departed object.
        Spec.it s "CR 603.6c another: Meren's own death does not give her controller a counter" $ do
          meren <- S.printingOf s registry "Meren of Clan Nel Toth"
          let anyCreatureYouControl =
                Filter.Type.And
                  [ Filter.Type.HasCardType CardType.Creature,
                    Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
                  ]
              (merenId, gs) = S.addPermanent meren S.alice (Setup.emptyGame S.bothPlayers)
              died = S.runPure S.identityAnswer gs (Event.changeZone Settle.none merenId Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (sourcesOf died) []
          case Event.unscannedEvents died of
            [death] -> do
              Spec.assertBool s (Event.matchesTrigger died merenId S.alice (TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching anyCreatureYouControl))) death) "a Filter without the exclusion admits Meren's own death"
              Spec.assertBool s (not (Event.matchesTrigger died merenId S.alice (TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching anotherCreatureYouControl))) death)) "so the printed \"another\" is the only thing declining it"
            other -> Spec.assertFailure s ("expected exactly one event, got " <> show (length other))
        -- "YOU CONTROL", the HeldBy Controller arm, read through CR 109.5 against
        -- the ability's controller (CR 603.3a). bob's creature dying in front
        -- of alice's Meren is not it.
        Spec.it s "CR 109.5 you control: an opponent's creature dying fires nothing" $ do
          (_, pikerId, gs) <- merenBeside "Goblin Piker" S.bob (Setup.emptyGame S.bothPlayers)
          let died = S.runPure S.identityAnswer gs (Event.changeZone Settle.none pikerId Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (sourcesOf died) []
        -- "CREATURE", the HasCardType arm. A land alice controls reaching the
        -- same graveyard from the same battlefield is not a creature dying.
        Spec.it s "CR 205.2a creature: a land of alice's dying fires nothing" $ do
          (_, landId, gs) <- merenBeside "Mountain" S.alice (Setup.emptyGame S.bothPlayers)
          let died = S.runPure S.identityAnswer gs (Event.changeZone Settle.none landId Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (sourcesOf died) []
        -- CR 700.4 doing the same work it does for a self death: "dies" is
        -- narrower than CR 603.6c's leaves-the-battlefield. alice's own
        -- creature EXILED off the battlefield has left it without dying.
        Spec.it s "CR 700.4 a creature of alice's exiled from the battlefield fires nothing" $ do
          (_, pikerId, gs) <- merenBeside "Goblin Piker" S.alice (Setup.emptyGame S.bothPlayers)
          let exiled = S.runPure S.identityAnswer gs (Event.changeZone Settle.none pikerId Zone.Exile)
          Spec.assertEqWith s "nothing triggered" (sourcesOf exiled) []
        -- The same card discarded from a HAND reaches the same graveyard and
        -- has not died: the `from` half of CR 700.4.
        Spec.it s "CR 700.4 a creature card discarded from alice's hand fires nothing" $ do
          meren <- S.printingOf s registry "Meren of Clan Nel Toth"
          piker <- S.printingOf s registry "Goblin Piker"
          let (_, withMeren) = S.addPermanent meren S.alice (Setup.emptyGame S.bothPlayers)
              (handCard, gs) = S.addHandCard piker S.alice withMeren
              discarded = S.runPure S.identityAnswer gs (Event.changeZone Settle.none handCard Zone.Graveyard)
          Spec.assertEqWith s "nothing triggered" (sourcesOf discarded) []
        -- CR 603.10a / CR 608.2h: the dying creature is read as it was
        -- IMMEDIATELY PRIOR to the event. bob owns the Piker, alice has stolen
        -- it with Control Magic, and it dies -- so "a creature YOU control"
        -- holds for alice. A matcher reading the card that landed in the
        -- graveyard would take CR 108.4a's substitute for CR 108.4's missing
        -- controller -- its owner, bob -- and answer no.
        Spec.it s "CR 608.2h a stolen creature dying is read with the controller it had as it left" $ do
          meren <- S.printingOf s registry "Meren of Clan Nel Toth"
          piker <- S.printingOf s registry "Goblin Piker"
          controlMagic <- S.printingOf s registry "Control Magic"
          let (merenId, withMeren) = S.addPermanent meren S.alice (Setup.emptyGame S.bothPlayers)
              (pikerId, withPiker) = S.addPermanent piker S.bob withMeren
              (aura, withAura) = S.addPermanent controlMagic S.alice withPiker
              stolen = S.attach aura pikerId withAura
              died = S.runPure S.identityAnswer stolen (Event.changeZone Settle.none pikerId Zone.Graveyard)
          Spec.assertEqWith s "alice controlled it as it died" (Projection.controllerOf pikerId stolen) (Just S.alice)
          Spec.assertEqWith s "so her Meren triggered" (sourcesOf died) [TriggerSource.OfObject merenId]
        -- The condition is the card's, not this spec's: the printed Filter is
        -- what the matcher is asked about everywhere above. The second entry is
        -- the end-step ability merenEndStepSpec below plays out, and it is
        -- asserted here so the two groups cannot drift onto different cards.
        Spec.it s "Meren's printed condition is a death of another creature you control" $ do
          meren <- S.printingOf s registry "Meren of Clan Nel Toth"
          Spec.assertEqWith
            s
            "two triggered abilities, the first with that condition"
            (fmap TriggeredAbility.condition (Face.triggeredAbilities (S.combinedFace meren)))
            [ TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching anotherCreatureYouControl)),
              TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))
            ]

-- CR 603.2c's two sentences, and the fork they force on the written form
-- permanentDiesSpec above proves the other side of. Vengeful Townsfolk's
-- "whenever ONE OR MORE other creatures you control die" names the whole CR 704.3
-- batch as its trigger event, so a state-based-action pass that buries three
-- creatures contains ONE occurrence of it -- where Meren's "whenever another
-- creature you control dies" names each death, and the rule's own Example fires
-- that once per member.
--
-- Three boards prove the arity, and all three are load-bearing:
--
--   * one batch of three, answering ONE counter. TWO of alice's rather than one,
--     because a lone death makes the two readings agree and the board could not
--     discriminate at all; bob's third, because without a creature dying under
--     another controller in the same batch the Filter's "you control" half cannot
--     be observed false.
--   * a SECOND batch later, answering a second counter. Without it an
--     implementation that fired once per TURN passes the first board.
--   * two death GROUPS inside ONE CR 117.5 scan, answering two counters:
--     data/scenarios/zone-trigger/cr-704-3-two-death-groups-in-one-trigger-scan-are-two-trigger-events.json.
--
-- The same arity over a swept Effect.MoveToZone, one instruction one event
-- however many it takes and two instructions two, is
-- data/scenarios/zone-trigger/cr-608-2f-four-goblins-swept-into-graveyards-give-the-townsfolk-one-counter.json
-- and its CR 608.2c pair, both with Synthetic Twofold Interment.
--
-- Lethal damage settled through Engine.settleForPriority rather than a sweeper on
-- the two boards here: a sweeper kills the bearer too, and this card's payload
-- acts on itself, so there would be nothing left to read the counter off. The
-- deaths are one event either way -- Sba.performStateBasedActions is one
-- Event.simultaneously bracket.
--
-- Three more boards follow, on the Filter and on CR 603.10a: the arity boards
-- cannot see either half of "other creatures YOU CONTROL", since once the batch is
-- deduped to one trigger, admitting an extra dying creature changes no counter.
-- Each is the first board with exactly one thing changed.
permanentsDieSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
permanentsDieSpec s registry =
  let -- The distinct EventGroups the log's battlefield-to-graveyard moves carry.
      -- The precondition every case below rests on: were the deaths not one group,
      -- "once for the batch" and "once per turn" would be the same claim, and the
      -- gameplay assertion would prove the weaker one.
      deathGroups gs =
        Set.fromList
          ( Maybe.mapMaybe
              ( \logged -> case LoggedEvent.event logged of
                  GameEvent.Moved (Moved.MkMoved zc _ _ _ _ _ _ _ _ _ _)
                    | ZoneChange.from zc == Zone.Battlefield && ZoneChange.to zc == Zone.Graveyard -> Just (LoggedEvent.group logged)
                  _ -> Nothing
              )
              (Foldable.toList (TurnRegisters.events (GameState.turn gs)))
          )
      -- alice's Vengeful Townsfolk, three Goblin Pikers of hers and one of bob's.
      -- The Townsfolk takes no damage on any board here, so the bearer is standing
      -- when the counter is read -- Parun.Support's builders settle what they place,
      -- so nothing else about it needs arranging.
      townsfolkBoard = do
        townsfolk <- S.printingOf s registry "Vengeful Townsfolk"
        piker <- S.printingOf s registry "Goblin Piker"
        let (bearer, withBearer) = S.addPermanent townsfolk S.alice (Setup.emptyGame S.bothPlayers)
            (aliceFirst, withFirst) = S.addPermanent piker S.alice withBearer
            (aliceSecond, withSecond) = S.addPermanent piker S.alice withFirst
            (aliceThird, withThird) = S.addPermanent piker S.alice withSecond
            (bobs, gs) = S.addPermanent piker S.bob withThird
        pure (bearer, aliceFirst, aliceSecond, aliceThird, bobs, gs)
      -- Every trigger the settle put on the stack, resolved. Resolving only the TOP
      -- would leave the power/toughness assertions below vacuous: a broken engine's
      -- extra triggers would still be sitting on the stack, unread, and the bearer
      -- would answer the correct number either way. The stack strictly shrinks --
      -- nothing here is a settle, and a +1/+1 counter puts nothing back on.
      resolveWholeStack gs =
        if null (TurnRegisters.stack (GameState.turn gs))
          then gs
          else resolveWholeStack (S.runPure S.identityAnswer gs Stack.resolveTop)
      -- A Goblin Piker is a 2/1, so one marked damage is CR 704.5g lethal.
      lethal = 1 :: Natural.Natural
   in Spec.describe s "PermanentsDie" $ do
        -- The proving case. Three creatures die in one CR 704.3 pass, two of them
        -- alice's, and her Townsfolk grows by exactly one.
        --
        -- 4/4 is the whole discrimination: 5/5 is the per-object reading (one
        -- counter per creature of hers that died) and 3/3 is silence.
        Spec.it s "CR 603.2c three creatures dying in one batch give the Townsfolk one counter" $ do
          (bearer, aliceFirst, aliceSecond, _, bobs, board) <- townsfolkBoard
          let damaged = S.markDamage aliceFirst lethal (S.markDamage aliceSecond lethal (S.markDamage bobs lethal board))
              settled = S.runPure S.identityAnswer damaged Engine.settleForPriority
              after = resolveWholeStack settled
          Spec.assertEqWith s "the Townsfolk is a 4/4: one +1/+1 counter for the whole batch" (S.powerToughnessOf bearer after) (Just (4, 4))
          Spec.assertEqWith s "it was a 3/3 before the batch" (S.powerToughnessOf bearer board) (Just (3, 3))
          Spec.assertEqWith s "all three creatures died" (fmap (\oid -> Game.lookupObject oid settled) [aliceFirst, aliceSecond, bobs]) [Nothing, Nothing, Nothing]
          Spec.assertEqWith s "and they died as one event group" (Set.size (deathGroups settled)) 1
          Spec.assertEqWith s "so exactly one trigger reached the stack" (length (TurnRegisters.stack (GameState.turn settled))) 1
        -- The other half, without which "fires once per turn" answers the board
        -- above correctly. A second batch, in the same turn, is a second trigger
        -- event: 5/5, where a once-per-turn limiter leaves the 4/4 above standing.
        --
        -- One death this time rather than two, which is the point: the first board
        -- is what proves a batch of several fires once, so this one only has to be
        -- a second batch.
        Spec.it s "CR 603.2c a second batch in the same turn is a second trigger event" $ do
          (bearer, aliceFirst, aliceSecond, aliceThird, bobs, board) <- townsfolkBoard
          let damaged = S.markDamage aliceFirst lethal (S.markDamage aliceSecond lethal (S.markDamage bobs lethal board))
              settled = S.runPure S.identityAnswer damaged Engine.settleForPriority
              after = resolveWholeStack settled
              again = S.runPure S.identityAnswer (S.markDamage aliceThird lethal after) Engine.settleForPriority
              afterAgain = resolveWholeStack again
          Spec.assertEqWith s "the Townsfolk is a 5/5 after the second batch" (S.powerToughnessOf bearer afterAgain) (Just (5, 5))
          Spec.assertEqWith s "it was a 4/4 after the first" (S.powerToughnessOf bearer after) (Just (4, 4))
          Spec.assertEqWith s "the third Piker died in a group of its own" (Set.size (deathGroups again)) 2
          Spec.assertEqWith s "and one more trigger reached the stack" (length (TurnRegisters.stack (GameState.turn again))) 1
        -- "YOU CONTROL", the HeldBy Controller arm (CR 109.5 against the ability's
        -- controller, CR 603.3a). The pair to the first board, differing in exactly
        -- one thing: the same fixture, the same settle, and only bob's Piker
        -- damaged. Its own board cannot prove this and the first board cannot
        -- either -- once the batch is deduped to one trigger, admitting bob's
        -- creature alongside alice's two changes no counter.
        Spec.it s "CR 109.5 you control: a batch holding only an opponent's creature fires nothing" $ do
          (bearer, _, _, _, bobs, board) <- townsfolkBoard
          let settled = S.runPure S.identityAnswer (S.markDamage bobs lethal board) Engine.settleForPriority
              after = resolveWholeStack settled
          Spec.assertEqWith s "the Townsfolk is still a 3/3 once the stack is drained" (S.powerToughnessOf bearer after) (Just (3, 3))
          Spec.assertEqWith s "though bob's Piker did die" (Game.lookupObject bobs settled) Nothing
          Spec.assertEqWith s "and nothing reached the stack" (length (TurnRegisters.stack (GameState.turn settled))) 0
        -- "OTHER", the Filter's Not IsSource arm, and the pair to the board below:
        -- the Townsfolk's own death IS a creature alice controls dying, so the
        -- silence has to come from the exclusion.
        --
        -- The stack rather than a counter, here and below, for the same reason: this
        -- card's payload acts on itself and the bearer is gone, so "the ability
        -- triggered" is the whole of what a board can show.
        Spec.it s "CR 603.6c other: the Townsfolk dying alone fires nothing" $ do
          (bearer, _, _, _, _, board) <- townsfolkBoard
          let settled = S.runPure S.identityAnswer (S.markDamage bearer 3 board) Engine.settleForPriority
          Spec.assertEqWith s "the Townsfolk died" (Game.lookupObject bearer settled) Nothing
          Spec.assertEqWith s "and nothing reached the stack" (length (TurnRegisters.stack (GameState.turn settled))) 0
        -- CR 603.10a's own Example, on the batch reading: the bearer swept up in the
        -- very batch it is watching still sees its group-mates, because the rule
        -- reads "the appearance of objects immediately prior to the event" and both
        -- were standing then. One damaged Piker apart from the board above, so the
        -- two differ in exactly one thing.
        --
        -- The stack rather than a counter, and necessarily: this card's payload acts
        -- on itself, and there is no permanent left to carry one.
        Spec.it s "CR 603.10a the Townsfolk dying in the batch still sees the Piker beside it" $ do
          (bearer, aliceFirst, _, _, _, board) <- townsfolkBoard
          let settled = S.runPure S.identityAnswer (S.markDamage bearer 3 (S.markDamage aliceFirst lethal board)) Engine.settleForPriority
          Spec.assertEqWith s "one trigger reached the stack" (length (TurnRegisters.stack (GameState.turn settled))) 1
          Spec.assertEqWith s "both died" (fmap (\oid -> Game.lookupObject oid settled) [bearer, aliceFirst]) [Nothing, Nothing]
          Spec.assertEqWith s "in one event group" (Set.size (deathGroups settled)) 1
        -- The condition is the card's rather than this spec's, as it is for Meren:
        -- what the three boards above played out is the printed Filter, and a
        -- transcription that drifted to EachOccurrence would answer 5/5 above.
        Spec.it s "Vengeful Townsfolk's printed condition is a batch death of another creature you control" $ do
          townsfolk <- S.printingOf s registry "Vengeful Townsfolk"
          Spec.assertEqWith
            s
            "one triggered ability, batch-scoped"
            (fmap TriggeredAbility.condition (Face.triggeredAbilities (S.combinedFace townsfolk)))
            [ TriggerCondition.Leaves
                (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.Type.Not Filter.Type.IsSource])))
                  { LeavesTrigger.batching = Batching.OneOrMore
                  }
            ]

-- Meren of Clan Nel Toth's SECOND ability, the half permanentDiesSpec above does
-- not cover: "At the beginning of your end step, choose target
-- creature card in your graveyard. If that card's mana value is less than or
-- equal to the number of experience counters you have, return it to the
-- battlefield. Otherwise, put it into your hand."
--
-- A CR 603.2b step trigger on CR 513's end step, a CR 115.2 clause (a) target in
-- a graveyard (Raise Dead's pool), and a destination that depends on a
-- comparison. That last part is the reason this card sat half-transcribed: the
-- ISA has no branch, and #614 proposed a purpose-built two-destination opcode
-- for it. It needs no such opcode. CR 608.2e's clause is already the unit a condition
-- rides (Parun.Types.Clause.condition), so the printed sentence is TWO clauses of
-- one mode sharing one target slot, each gated by one half of the comparison --
-- and Resolve.gateHolds reads each gate as its own clause is applied (CR
-- 608.2c's written order), never once up front.
--
-- The two gates are exclusive by ARITHMETIC rather than by negation: CR 202.3's
-- mana value and a counter tally are whole numbers, so "greater than n" is
-- "at least n + 1", which is how Parun.Engine.Keyword.evolve spells rule 702.100a's
-- own strict comparison. Parun.Types.Condition has no Not, and wanting one here
-- would be the wrong instinct anyway: Condition.holds reads an unanswerable
-- quantity as False, so a negated gate would fire on the very board where the
-- first clause had already moved the card out from under it.
--
-- That same ordering makes the "+ 1" itself UNOBSERVABLE, and no case below
-- proves it: on the one board where strict and non-strict differ -- an equal
-- mana value and count -- the first clause has already moved the card, so the
-- second clause's slot names an id CR 400.7 retired and the move is a no-op
-- either way. Dropping the "+ 1" leaves this whole group green. It is written
-- strictly because that is what the card says, not because a case fences it.
--
-- The cases below vary ONE thing, the experience-counter count -- 3, then 1, then
-- 2 -- over one board and one target of mana value 2, and the branches land the
-- card in different ZONES, so no arithmetic slip can make one read as the other.
-- On the count-of-3 board every other number differs from it: Meren's own mana
-- value is 4, the Thragtusk beside the target in the graveyard is 5, the Bonded
-- Construct on the battlefield is 1, and alice controls 2 creatures -- so a gate
-- reading the SOURCE's mana value, the wrong slot's, or the board's population
-- rather than the counters lands in a zone that case does not accept. The
-- count-of-1 board is the otherwise branch and the count-of-2 board the printed
-- boundary.
merenEndStepSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
merenEndStepSpec s registry =
  let experienceOf = S.playerCounterOf PlayerCounterKind.Experience
      pikerName = CardName.MkCardName (Text.pack "Goblin Piker")
      -- alice's end step, staged directly as Parun.EventTriggerSpec's
      -- ezuriExperienceSpec stages its beginning of combat: Engine.runStep is what writes the CR 603.2b
      -- StepBegan record this trigger matches.
      atEndStep pid gs =
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = Phase.Ending EndingStep.EndStep,
                  TurnRegisters.activePlayer = pid,
                  TurnRegisters.priority = Just pid
                }
          }
      -- alice's Meren and a Bonded Construct on the battlefield, her Goblin Piker
      -- (mana value 2) and Thragtusk (mana value 5) in her graveyard, her hand
      -- empty. Everything is ARRANGED rather than cast, so no entry gives out an
      -- experience counter of its own and every counter is one a case put there.
      board = do
        meren <- S.printingOf s registry "Meren of Clan Nel Toth"
        construct <- S.printingOf s registry "Bonded Construct"
        piker <- S.printingOf s registry "Goblin Piker"
        thragtusk <- S.printingOf s registry "Thragtusk"
        let (_, withMeren) = S.addPermanent meren S.alice (Setup.emptyGame S.bothPlayers)
            (_, withConstruct) = S.addPermanent construct S.alice withMeren
            (pikerId, withPiker) = S.addGraveyardCard piker S.alice withConstruct
            (thragtuskId, gs) = S.addGraveyardCard thragtusk S.alice withPiker
        pure (pikerId, thragtuskId, gs)
      -- The Piker by id rather than by S.identityAnswer's least Recipient, which
      -- would take whichever graveyard card sorts first.
      aimAt :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      aimAt oid p = case p of
        Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToObject oid))) sets
        _ -> S.identityAnswer p
      -- The one knob: how many experience counters alice has as her end step
      -- begins. Everything else about the two boards is the same object graph.
      withExperience n = do
        (pikerId, thragtuskId, base) <- board
        let gs = S.addPlayerCounter PlayerCounterKind.Experience n S.alice base
        pure (pikerId, thragtuskId, gs, S.runPure (aimAt pikerId) (atEndStep S.alice gs) (Engine.runStep >> Engine.priorityLoop))
   in Spec.describe s "Meren of Clan Nel Toth's end step" $ do
        -- The mana value is AT MOST the count, so the first clause's gate holds
        -- and the card is reanimated. The second clause's gate -- 2 at least 4 --
        -- is then false, and the hand stays empty. That assertion is about the
        -- BOARD rather than about the gate: per the note above, a second gate that
        -- held would no-op anyway on the id the first clause retired.
        Spec.it s "CR 603.2b mana value 2 against three experience counters returns the card to the battlefield" $ do
          (pikerId, thragtuskId, before, after) <- withExperience 3
          Spec.assertEqWith s "alice has three experience counters as the step begins" (experienceOf S.alice before) 3
          Spec.assertBool s (notElem pikerId (Game.zoneMembers Zone.Graveyard S.alice after)) "the targeted card left the graveyard (CR 400.7)"
          Spec.assertEqWith s "and a Goblin Piker is on the battlefield under her control" (S.countOnBattlefieldByName pikerName S.alice after) 1
          Spec.assertEqWith s "her hand is still empty, so the otherwise clause did not also fire" (S.handSize S.alice after) 0
          Spec.assertBool s (elem thragtuskId (Game.zoneMembers Zone.Graveyard S.alice after)) "the untargeted Thragtusk stayed in the graveyard"
          Spec.assertEqWith s "and reading the counters did not spend them" (experienceOf S.alice after) 3
        -- The other branch, one counter instead of three: 2 is not at most 1, so
        -- the first gate fails and the second -- 2 is at least 1 + 1 -- carries
        -- the card to the hand instead. The battlefield assertion is what makes
        -- this the OTHER branch rather than a trigger that did nothing.
        Spec.it s "CR 603.2b the same card against one experience counter goes to the hand instead" $ do
          (pikerId, thragtuskId, before, after) <- withExperience 1
          Spec.assertEqWith s "alice has one experience counter as the step begins" (experienceOf S.alice before) 1
          Spec.assertBool s (notElem pikerId (Game.zoneMembers Zone.Graveyard S.alice after)) "the targeted card left the graveyard"
          Spec.assertEqWith s "no Goblin Piker reached the battlefield" (S.countOnBattlefieldByName pikerName S.alice after) 0
          Spec.assertEqWith s "alice's hand holds exactly one card" (S.handSize S.alice after) 1
          Spec.assertEqWith s "and it is the Piker" (S.countByName pikerName S.alice after) 1
          Spec.assertBool s (elem thragtuskId (Game.zoneMembers Zone.Graveyard S.alice after)) "the untargeted Thragtusk stayed in the graveyard"
        -- The BOUNDARY the printed "less than or equal to" names, which neither
        -- case above sits on: the count equals the mana value, and the card is
        -- reanimated rather than bounced. This case alone does not discriminate a
        -- gate that counted the board -- 2 is also alice's creature count, and
        -- deliberately so, since the boundary is what fixes the number -- which is
        -- what the two cases above are for.
        Spec.it s "CR 603.2b an equal mana value and count take the battlefield branch, not the otherwise one" $ do
          (pikerId, _, _, after) <- withExperience 2
          Spec.assertBool s (notElem pikerId (Game.zoneMembers Zone.Graveyard S.alice after)) "the targeted card left the graveyard"
          Spec.assertEqWith s "a Goblin Piker is on the battlefield" (S.countOnBattlefieldByName pikerName S.alice after) 1
          Spec.assertEqWith s "and her hand is empty" (S.handSize S.alice after) 0
        -- CR 115.2 clause (a) and CR 603.3d, which hands a triggered ability's
        -- targeting to CR 601.2c: the choice is a real one. Both
        -- creature cards in alice's own graveyard are offered and nothing else
        -- is, so the cases above are answered by the pinned target rather than by
        -- a pool with one member the engine could not get wrong.
        Spec.it s "CR 115.2 both creature cards in her graveyard are offered, and neither of bob's" $ do
          (pikerId, thragtuskId, base) <- board
          bolt <- S.printingOf s registry "Lightning Bolt"
          piker <- S.printingOf s registry "Goblin Piker"
          let (_, withBolt) = S.addGraveyardCard bolt S.alice base
              (theirs, gs) = S.addGraveyardCard piker S.bob withBolt
              recordTargets :: Prompt.Prompt r -> State.State [Map.Map SlotName.SlotName (Natural.Natural, Set.Set Recipient.Recipient)] r
              recordTargets p = case p of
                Prompt.ChooseTargets _ _ _ sets -> do
                  State.modify' (<> [sets])
                  pure (aimAt pikerId p)
                _ -> pure (aimAt pikerId p)
              (_, offered) =
                State.runState (Engine.runGame recordTargets (atEndStep S.alice gs) (Engine.runStep >> Engine.priorityLoop)) []
          Spec.assertEqWith
            s
            "one target slot, offering exactly the two creature cards in alice's graveyard"
            (fmap (fmap snd . Map.elems) offered)
            [[Set.fromList [Recipient.ToObject pikerId, Recipient.ToObject thragtuskId]]]
          Spec.assertBool s (elem theirs (Game.zoneMembers Zone.Graveyard S.bob gs)) "bob's identical Piker was in his graveyard to be excluded (CR 400.1)"

-- CR 603.6c's FIRST written form, and the whole of its first clause:
-- "Leaves-the-battlefield abilities trigger when a permanent moves from the
-- battlefield to another zone ... written as, but aren't limited to, 'When
-- [this object] leaves the battlefield, . . . .'" ANY other zone -- which is the
-- whole of what separates it from the SECOND written form, the one CR 700.4
-- abbreviates as "dies" and diesTriggerSpec above covers.
--
-- Thragtusk, {4}{G} Creature -- Beast 5/3: "When this creature enters, you gain
-- 5 life. When this creature leaves the battlefield, create a 3/3 green Beast
-- creature token." That the enters trigger alone sees its arrival is
-- data/scenarios/zone-trigger/cr-603-6a-whole-card-casting-thragtusk-gains-5-life-and-its-leaves-trigger-stays-silent-on-the.json.
--
-- Unsummon is what makes CR 400.7e's public-zone proviso a real test rather
-- than one satisfied by construction, which is all it could be while a death
-- was the only look-back condition: a bounced Synthetic Persistent Roaches, whose
-- "return it" reads that slot (CR 609.7a), HAS left the
-- battlefield, so the ability triggers, but it went to a hand, which CR 400.2
-- makes a hidden zone -- so "can find the new object that it became in the zone
-- it moved to when the ability triggered, IF THAT ZONE IS A PUBLIC ZONE"
-- withholds Parun.Engine.Binding.became.
--
-- Doomed Traveler bounced is the regression guard on the other side: the two
-- conditions must not be conflated, so the card that prints "dies" must stay
-- silent for exactly the event that fires the card that prints "leaves the
-- battlefield".
leavesBattlefieldSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
leavesBattlefieldSpec s registry =
  let -- alice: one Mountain (Lightning Bolt's {R}), the creature the caller
      -- names in play, and the Bolt in hand. S.identityAnswer targets the least
      -- Recipient, and Recipient.ToCreature sorts before Recipient.ToPlayer, so
      -- the one creature on the board is the target without a bespoke
      -- interpreter. Three damage is lethal to a 5/3 or a 2/2 (CR 704.5g).
      boltBoard printing = do
        mountain <- S.printingOf s registry "Mountain"
        lightningBolt <- S.printingOf s registry "Lightning Bolt"
        victim <- S.printingOf s registry printing
        let (oid, withVictim) = S.addPermanent victim S.alice (S.landsInPlay mountain 1)
        pure (oid, S.handOne lightningBolt withVictim)
      -- The same board with a bounce spell instead of a burn spell, for the
      -- creature the caller names. One Island pays Unsummon's {U}.
      bounceBoard printing = do
        island <- S.printingOf s registry "Island"
        unsummon <- S.printingOf s registry "Unsummon"
        victim <- S.printingOf s registry printing
        let (oid, withVictim) = S.addPermanent victim S.alice (S.landsInPlay island 1)
        pure (oid, S.handOne unsummon withVictim)
      -- Cast the one spell in hand, resolve it, then settle -- CR 117.5's
      -- boundary is where state-based actions run and the trigger scan sees the
      -- departure -- and hand back both the settled state (the trigger on the
      -- stack) and the state after the trigger itself resolves.
      castIt (gs, spellId) =
        let cast = S.runPure S.identityAnswer gs (S.cast S.alice spellId)
            resolved = S.runPure S.identityAnswer cast Stack.resolveTop
            settled = S.runPure S.identityAnswer resolved Engine.settleForPriority
         in (settled, S.runPure S.identityAnswer settled Stack.resolveTop)
      -- Its trigger returns "it", so it reads `became` (CR 609.7a keeps the
      -- slot only for a trigger that does, Event.Trigger.arrivalsIfRead).
      roaches = "Synthetic Persistent Roaches"
      -- Every slot stamped on every object currently on the stack, which for
      -- these boards is the one placed trigger.
      stackSlots gs =
        concatMap (Map.toList . Binding.oneBySlot . Binding.targetsOf . maybe Map.empty Object.bindings . flip Game.lookupObject gs) (TurnRegisters.stack (GameState.turn gs))
   in Spec.describe s "LeavesTheBattlefield" $ do
        -- CR 400.7e's proviso, which is the new plumbing this condition needed:
        -- "can find the new object that it became in the zone it moved to when
        -- the ability triggered, IF THAT ZONE IS A PUBLIC ZONE." A hand is not
        -- one (CR 400.2), so the slot must be ABSENT -- naming the card in hand
        -- would hand the ability an object the rule does not let it find.
        --
        -- CR 113.7a's source slot is still stamped, and is asserted here so
        -- that the absence above is read as a decision about `became` rather
        -- than as a trigger that was placed with no bindings at all.
        Spec.it s "CR 400.7e a bounce to a HIDDEN zone binds no became slot, though the source slot is still stamped" $ do
          (victim, board) <- bounceBoard roaches
          let (settled, _) = castIt board
              slots = stackSlots settled
          Spec.assertEqWith s "the departed permanent is CR 113.7a's source" (lookup Binding.triggerSource slots) (Just (Recipient.ToObject victim))
          Spec.assertEqWith s "and CR 400.7e's became is absent for a hidden destination" (lookup Binding.became slots) Nothing
        -- The public destination, side by side with the hidden one: the same
        -- condition, the same card, and the slot IS bound -- so its absence
        -- above is CR 400.7e's proviso doing work rather than the condition
        -- simply never binding anything.
        Spec.it s "CR 400.7e a death to a PUBLIC zone does bind became, for the same condition" $ do
          (victim, board) <- boltBoard roaches
          let (settled, _) = castIt board
              slots = stackSlots settled
          Spec.assertEqWith s "the departed permanent is still CR 113.7a's source" (lookup Binding.triggerSource slots) (Just (Recipient.ToObject victim))
          case lookup Binding.became slots of
            Just (Recipient.ToObject graveyardId) -> do
              Spec.assertBool s (graveyardId /= victim) "became is the CR 400.7 incarnation, a different id"
              Spec.assertEqWith s "and it is the graveyard card" (fmap Face.name (Game.faceOf graveyardId settled)) (Just (CardName.MkCardName (Text.pack roaches)))
            other -> Spec.assertFailure s ("expected became to name an object, got " <> show other)
        -- CR 609.7a: Thragtusk's "create a 3/3 Beast" never names the card
        -- its death made, so the same public destination leaves `became`
        -- unbound and the card is no source the trigger refers to.
        Spec.it s "CR 609.7a a death to a public zone binds no became for a trigger that never reads it" $ do
          (tusk, board) <- boltBoard "Thragtusk"
          let (settled, _) = castIt board
              slots = stackSlots settled
          Spec.assertEqWith s "the departed permanent is still CR 113.7a's source" (lookup Binding.triggerSource slots) (Just (Recipient.ToObject tusk))
          Spec.assertEqWith s "and became is unbound" (lookup Binding.became slots) Nothing
        -- CR 400.7e's proviso in isolation, one case per zone CR 400.2
        -- classifies, so the branch is pinned to the RULE rather than to the two
        -- destinations the boards above happen to reach. "Graveyard,
        -- battlefield, stack, exile, ante, and command are public zones ...
        -- Library and hand are hidden zones."
        Spec.it s "CR 400.2 eventBindings binds became for every PUBLIC destination and for no hidden one" $ do
          let departed = ObjectId.MkObjectId 1
              arrived = ObjectId.MkObjectId 2
              leftFor to = Event.eventBindings (Setup.emptyGame S.bothPlayers) Nothing Map.empty (ObjectId.MkObjectId 0) S.alice (TriggerCondition.Leaves LeavesTrigger.defaultValue) (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed arrived Zone.Battlefield to) S.emptyCharacteristics))
              bound = Map.singleton Binding.became (Binding.toObject arrived)
          Spec.assertEqWith s "a graveyard is public" (leftFor Zone.Graveyard) bound
          Spec.assertEqWith s "exile is public" (leftFor Zone.Exile) bound
          Spec.assertEqWith s "the stack is public" (leftFor Zone.Stack) bound
          Spec.assertEqWith s "the command zone is public" (leftFor Zone.Command) bound
          Spec.assertEqWith s "the ante is public" (leftFor Zone.Ante) bound
          Spec.assertEqWith s "CR 400.2 Game.isHiddenZone calls the ante public" (Game.isHiddenZone Zone.Ante) False
          Spec.assertEqWith s "a hand is hidden" (leftFor Zone.Hand) Map.empty
          Spec.assertEqWith s "a library is hidden" (leftFor Zone.Library) Map.empty
        -- CR 603.6c's "to ANOTHER zone", which is the one destination this
        -- condition rejects. Parun.Engine.Event.recordTokenEntry files a
        -- battlefield-to-battlefield pseudo-move whose departed id is the new
        -- token's own, so a token bearing this ability would fire on its own
        -- creation if the guard were dropped -- and no card in the pool makes
        -- such a token, which is exactly why the guard needs a test of its own.
        Spec.it s "CR 603.6c a battlefield-to-battlefield pseudo-move is not a departure" $ do
          let token = ObjectId.MkObjectId 1
              entry = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange token token Zone.Battlefield Zone.Battlefield) S.emptyCharacteristics)
              gone = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange token (ObjectId.MkObjectId 2) Zone.Battlefield Zone.Exile) S.emptyCharacteristics)
              matches = Event.matchesTrigger (Setup.emptyGame S.bothPlayers) token S.alice (TriggerCondition.Leaves LeavesTrigger.defaultValue)
          Spec.assertBool s (not (matches entry)) "a token's own entry is not a departure"
          Spec.assertBool s (matches gone) "but the same token being exiled is"

-- The events a trigger condition GENUINELY fires on (Event.matchesTrigger's own
-- arms are the spec), so eventBindings is exercised through its matching arm
-- rather than through its `_ -> Map.empty` fallthrough. A pair that did not
-- match would pin nothing: both sides would read empty for every condition.
--
-- The INHERENT conditions are the exception, and it is the rules' rather than an
-- oversight: CR 726.2's and CR 702.179d's abilities hang on no card, so
-- Event.matchesTrigger answers False for them whatever the event and their real
-- matchers live in Parun.Engine.Monarch and Parun.Engine.Speed. Their arms below
-- name the event the RULE names anyway. What the pin says of those two is
-- therefore weaker but not vacuous -- that neither claims a slot the log could
-- never bind -- and it is what fails if either grows a binding arm here without
-- eventBindingSlots being told.
--
-- A NON-EMPTY LIST rather than one event, because Event.eventBindingSlots
-- answers the guaranteed FLOOR -- the slots bound for every event a condition
-- admits -- and a condition that binds a slot for some of its events and not
-- others cannot be pinned by any single one of them. Most conditions are
-- represented by a one-element list, for which the floor is that event's exact
-- keyset. The exceptions are a Leaves naming no destination, whose destinations
-- differ because CR 400.7e binds `became` for the public one and withholds it
-- for the hidden one (CR 400.2); PermanentSacrificed, whose two rows differ over
-- the ARRIVAL TABLE rather than over the event (see below); IsDealtDamage,
-- which admits both of CR 120.3's damage kinds; and SelfBecomesBlockedByOneOrMore
-- and CreatureBecomesBlockedByAtLeast, which each admit rule 509.3e's two
-- producers under two different event constructors.
--
-- EACH ROW CARRIES ITS OWN ARRIVAL TABLE, Event.eventBindings' CR 400.7e
-- argument, because one condition's floor turns on that rather than on the event:
-- CR 603.10a records a sacrifice BEFORE the move, so the arrival is nowhere on
-- GameEvent.PermanentSacrificed and a CR 614.1 replacement can leave the table
-- without the row. Empty for every other row, none of whose arms reads it.
--
-- Exhaustive with no wildcard, which is half of what keeps the pin honest -- a
-- new TriggerCondition fails to compile here. The other half, the list below, is
-- hand-kept and cannot be forced; add the new constructor there too.
--
-- The departing id every Moved event here carries, shared with the pin so that
-- the state it hands Event.eventBindings can file CR 608.2h's record under it.
-- Nothing is ever stocked under the ARRIVING id, deliberately: see the pin.
representativeDeparted :: ObjectId.ObjectId
representativeDeparted = ObjectId.MkObjectId 1

-- The one arrival the pin DOES stock, attached to `representativeHost`: a
-- Self Enters' second row arrives as it, for CR 603.6a's host, which that arm
-- binds off the live board and so claims only sometimes, and a Matching
-- Enters' row, for its controller.
representativeEntrant :: ObjectId.ObjectId
representativeEntrant = ObjectId.MkObjectId 7

-- What `representativeEntrant` is attached to on the pinning board.
representativeHost :: ObjectId.ObjectId
representativeHost = ObjectId.MkObjectId 5

-- A triggered ability with this condition and no payload, for the representative
-- GameEvent.AbilityTriggered below. The record names the ABILITY beside its
-- source, and that arm's floor does not depend on what the ability does.
bareAbility :: TriggerCondition.TriggerCondition -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
bareAbility condition =
  Mint.triggerOf
    condition
    Nothing
    (Mint.oneModeOf Map.empty Seq.empty)

representativeEvents :: TriggerCondition.TriggerCondition -> NonEmpty.NonEmpty (Map.Map ObjectId.ObjectId ObjectId.ObjectId, GameEvent.GameEvent)
representativeEvents cond =
  let departed = representativeDeparted
      arrived = ObjectId.MkObjectId 2
      moved from to = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed arrived from to) S.emptyCharacteristics)
      -- CR 730.4a's crossing: the zone left, and no destination.
      leftTheGameFrom from = GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame departed from GameExit.IntoSubgame True)
      -- CR 608.2n's own move: the same shape with Moved.duringResolution set,
      -- which is the only thing the condition one rule over reads.
      resolvedIntoGraveyard = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed arrived Zone.Stack Zone.Graveyard) S.emptyCharacteristics) {Moved.duringResolution = True}
      combatDamage =
        GameEvent.DamageDealt
          (DamageEvent.MkDamageEvent departed (Recipient.ToPlayer S.bob) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False)
      combatDamageToAlice =
        GameEvent.DamageDealt
          (DamageEvent.MkDamageEvent departed (Recipient.ToPlayer S.alice) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False)
      -- A row whose arm reads no arrival table, which is every arm but one.
      noTable e = (Map.empty, e)
      one e = noTable e :| []
      becameTargetEvents c =
        let targeting recipient = noTable (GameEvent.BecameTarget (BecameTarget.MkBecameTarget recipient arrived (Maybe.fromMaybe StackObjectKind.Spell (Set.lookupMin (BecomesTargetedTrigger.kinds c))) S.bob (BecomesTargetedTrigger.sourceKeyword c)))
         in targeting (Recipient.ToObject departed) :| (Monad.guard (Maybe.isJust (TargetedSubject.playerOf (BecomesTargetedTrigger.subject c))) *> [targeting (Recipient.ToPlayer S.alice)])
      -- The batch's CR 400.7e table, with the sacrificed permanent's graveyard
      -- arrival in it -- Event.Trigger.eventTriggersGiven's `becameInGraveyard` for a sacrifice
      -- that reached a graveyard.
      buried = Map.singleton departed arrived
      -- CR 614.5's identity for a shield the BEARER's own resolution installed,
      -- which is what "prevented this way" compares against.
      preventedByBearer = CandidateId.OfFloating (FloatingCandidate.MkFloatingCandidate departed (Timestamp.MkTimestamp 1))
   in case cond of
        -- CR 603.6a: an entrant with no object on the pinning board, and one
        -- stocked there attached to a host, so the host is bound for some
        -- entries only. A Matching entrant is the stocked one, whose
        -- controller is CR 603.2's "that player".
        TriggerCondition.Enters t -> case EntersTrigger.permanent t of
          ActingPermanent.Self ->
            noTable (moved Zone.Stack Zone.Battlefield)
              :| [noTable (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed representativeEntrant Zone.Stack Zone.Battlefield) S.emptyCharacteristics))]
          ActingPermanent.Matching _ -> one (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed representativeEntrant Zone.Stack Zone.Battlefield) S.emptyCharacteristics))
        TriggerCondition.StepBegins (StepBegins.MkStepBegins phase _ _) -> one (GameEvent.StepBegan (StepBegan.MkStepBegan phase S.alice))
        -- CR 603.8: a state trigger matches a game STATE, so no log entry fires
        -- it at all (Event.matchesTrigger's StateIs arm answers False for every
        -- event). Any event is therefore as representative as any other.
        TriggerCondition.StateIs _ -> one (GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) S.alice))
        -- One event per damage kind and recipient the trigger admits, so a floor
        -- claimed for one would come apart on another. Naming no recipient
        -- admits a player and a creature alike.
        TriggerCondition.DealsDamage watched ->
          let kinds = maybe [DamageKind.Noncombat, DamageKind.Combat] pure (DamageTrigger.kind watched)
              recipients = case Set.toList (DamageTrigger.recipients watched) of
                [] -> [Recipient.ToPlayer S.bob, Recipient.ToCreature arrived]
                named -> damaged <$> named
              damaged recipient = case recipient of
                DamageRecipient.Player _ -> Recipient.ToPlayer S.bob
                DamageRecipient.Permanent CardType.Planeswalker _ -> Recipient.ToPlaneswalker arrived
                DamageRecipient.Permanent CardType.Battle _ -> Recipient.ToBattle arrived
                DamageRecipient.Permanent {} -> Recipient.ToCreature arrived
              events = do
                kind <- kinds
                recipient <- recipients
                pure (noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent departed recipient 3 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing kind False)))
           in case events of
                event : rest -> event :| rest
                [] -> one combatDamage
        -- CR 120.3's event pointed the other way, at the BEARER -- so the pair
        -- really matches. TWO of them, combat and noncombat, because this
        -- condition admits both, as the arm above does: a floor claimed for one
        -- kind and not the other would come apart here.
        TriggerCondition.IsDealtDamage _ ->
          noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent arrived (Recipient.ToCreature departed) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Noncombat False))
            :| [noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent arrived (Recipient.ToCreature departed) 3 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False))]
        -- CR 120.3's event pointed at a player, alice being the "you", in both
        -- kinds for the arm above's reason. A reading that admits the player's
        -- planeswalkers admits damage to one too, so its second event names one.
        TriggerCondition.PlayerIsDealtDamage watched
          | PlayerIsDealtDamage.orTheirPlaneswalkers watched ->
              noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent arrived (Recipient.ToPlayer S.alice) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False))
                :| [noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent arrived (Recipient.ToPlaneswalker departed) 3 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False))]
        TriggerCondition.PlayerIsDealtDamage _ ->
          noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent arrived (Recipient.ToPlayer S.alice) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Noncombat False))
            :| [noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent arrived (Recipient.ToPlayer S.alice) 3 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False))]
        -- The same one event, and NOT because the batch reading matches nothing:
        -- Event.matchesTrigger answers alike for both (its batch arm delegates to
        -- DealsDamage's), CR 603.2c's once-per-step scoping living in
        -- Event.eventTriggers instead -- a OneOrMore Leaves' posture above. "Or
        -- battle" adds damage to a battle, which binds the battle and no player.
        TriggerCondition.PermanentsDealDamageToPlayer p
          | PermanentsDealDamageToPlayer.orBattle p ->
              noTable combatDamage
                :| [noTable (GameEvent.DamageDealt (DamageEvent.MkDamageEvent departed (Recipient.ToBattle arrived) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False))]
        TriggerCondition.PermanentsDealDamageToPlayer _ -> one combatDamage
        -- CR 726.2's and CR 727.2's damage, dealt to alice: the inherent
        -- abilities' "you" is the monarch or the holder, the player hit.
        TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> one combatDamageToAlice
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> one combatDamageToAlice
        -- CR 727.2's third ability is controlled by the taker, so alice's take.
        TriggerCondition.PlayerTookInitiative -> one (GameEvent.TookInitiative S.alice)
        -- CR 702.179d's own event, an opponent's loss.
        -- CR 702.94a's cause, so the event is one this condition genuinely
        -- admits; an Ordinary reveal would pin nothing.
        TriggerCondition.SelfRevealedForMiracle -> one (GameEvent.Revealed (Revealed.MkRevealed S.alice departed (RevealCause.ForMiracle (Cost.Type.MkCost {Cost.Type.mana = Nothing, Cost.Type.components = []})) S.emptyCharacteristics))
        TriggerCondition.RevealedThisWay _ -> one (GameEvent.Revealed (Revealed.MkRevealed S.alice departed (RevealCause.AsDrawnUnder (DrawnUnder.MkDrawnUnder departed RevealTiming.AsDrawn)) S.emptyCharacteristics))
        -- Each way gets the events it genuinely admits, an event it rejected
        -- pinning nothing (eventBindings is consulted only for a match): BOTH
        -- causes for AnyDiscard, since CR 702.29a makes cycling a discard; the
        -- cycling cause alone for Cycled; and for ExiledForMadness the madness
        -- set NON-EMPTY, the cause being irrelevant to it. A OneOrMore batch
        -- binds its one card as its amount. Each way's discard paying a cost
        -- that announced X (CR 107.3e; reinforce X's for madness) beside one
        -- with none, the X a Self trigger binds only sometimes.
        TriggerCondition.Discards discardTrigger ->
          let discarded cause madness announcedX = GameEvent.Discarded (Discarded.MkDiscarded S.alice departed cause madness Nothing announcedX)
           in case DiscardTrigger.way discardTrigger of
                DiscardWay.AnyDiscard ->
                  noTable (discarded DiscardCause.Ordinary Nothing Nothing)
                    :| [noTable (discarded DiscardCause.ToPayCyclingCost Nothing Nothing), noTable (discarded DiscardCause.ToPayCyclingCost Nothing (Just 2))]
                DiscardWay.Cycled ->
                  noTable (discarded DiscardCause.ToPayCyclingCost Nothing Nothing)
                    :| [noTable (discarded DiscardCause.ToPayCyclingCost Nothing (Just 2))]
                DiscardWay.ExiledForMadness ->
                  noTable (discarded DiscardCause.Ordinary (Just MadnessCost.OwnManaCost) Nothing)
                    :| [noTable (discarded DiscardCause.Ordinary (Just MadnessCost.OwnManaCost) (Just 2))]
        -- The ordinal matches the condition's own, so the event is one this
        -- condition genuinely admits -- an event it rejected would pin nothing,
        -- eventBindings being consulted only for a match.
        TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard _ nth _ _) -> one (GameEvent.Drew (Drew.MkDrew S.alice (Maybe.fromMaybe 1 nth) False))
        -- CR 508.3: one shape of event per arity, and per field the slots read.
        TriggerCondition.Attacks trigger -> case trigger of
          -- CR 508.5's defending player, and deliberately NOT the attacker's
          -- own controller: eventBindings binds this field under `thatPlayer`,
          -- so an arm that bound the attacking side instead would still agree
          -- with eventBindingSlots here if the two coincided.
          AttackTrigger.Attacker _ -> one (GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared departed S.carol (AttackTarget.OfPlayer S.carol) 1 S.alice (S.permanentSnapshot departed S.alice 0)))
          -- CR 508.3e's ATTACKED player is bob here and not the carol who
          -- declared, so an arm that bound the attacking side under `thatPlayer`
          -- would disagree with eventBindingSlots on this event. A Source
          -- subject is the bearer, matched by identity and bound under nothing.
          AttackTrigger.Attacked t -> case AttackedTrigger.attacked t of
            AttackedSubject.Source -> one (GameEvent.BecameAttacked (BecameAttacked.MkBecameAttacked S.carol (AttackTarget.OfPlaneswalker departed)))
            -- A subject a planeswalker answers binds `thatPlayer` for an
            -- attacked player only, so its floor is pinned by both events.
            AttackedSubject.Related _ kinds
              | Set.member AttackTargetKind.OfPlaneswalker kinds ->
                  noTable (GameEvent.BecameAttacked (BecameAttacked.MkBecameAttacked S.carol (AttackTarget.OfPlayer S.bob)))
                    :| [noTable (GameEvent.BecameAttacked (BecameAttacked.MkBecameAttacked S.carol (AttackTarget.OfPlaneswalker departed)))]
            _ -> one (GameEvent.BecameAttacked (BecameAttacked.MkBecameAttacked S.carol (AttackTarget.OfPlayer S.bob)))
          -- CR 508.3d's once-per-DECLARATION event, naming the player who
          -- declared, which is the ONLY thing it carries.
          AttackTrigger.Declaration _ -> one (GameEvent.AttackersDeclared S.carol)
          -- The declaration's unblocked branch, which carries the attacker and
          -- CR 508.5's defending player.
          AttackTrigger.Unblocked _ -> one (GameEvent.AttackerUnblocked (AttackerUnblocked.MkAttackerUnblocked departed S.carol))
        -- CR 509.3: one shape of event per role and count.
        TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role _ count _ _) -> case (role, count) of
          -- The GROUPED blocking event, which is CR 509.3a's arity and CR
          -- 509.3e's: one per blocking creature, whatever it was declared
          -- against. The blocker is what both bind.
          (BlockRole.Blocker, BlockCount.Once) -> one (GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared departed (Set.singleton (ObjectId.MkObjectId 41))))
          (BlockRole.Blocker, BlockCount.AtLeast {}) -> one (GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared departed (Set.fromList [ObjectId.MkObjectId 41, ObjectId.MkObjectId 42])))
          -- The PAIRWISE event instead: CR 509.3b's named creature is the
          -- BLOCKER, and the attacker beside it is what this one binds. The
          -- blocker is the departed id, since eventBindings binds only where the
          -- named end has a view.
          (BlockRole.Blocker, BlockCount.EachCreature _) -> one (GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = departed, BecameBlocking.attacker = ObjectId.MkObjectId 41, BecameBlocking.producer = BlockProducer.Declared, BecameBlocking.attackerWasBlocked = False, BecameBlocking.blockersBefore = Set.empty, BecameBlocking.blockerSnapshot = S.permanentSnapshot departed S.alice 0, BecameBlocking.attackerSnapshot = S.permanentSnapshot (ObjectId.MkObjectId 41) S.alice 0}))
          -- CR 508.5's defending player, and carol for the Attacker arm's reason above:
          -- eventBindings binds this field under `thatPlayer`.
          (BlockRole.Attacker, BlockCount.Once) -> one (GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked departed S.carol (Set.singleton (ObjectId.MkObjectId 41))))
          -- The pairwise event with the ids the other way round: the ATTACKER is
          -- the named end here, and the blocker is what it binds.
          (BlockRole.Attacker, BlockCount.EachCreature _) -> one (GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = ObjectId.MkObjectId 41, BecameBlocking.attacker = departed, BecameBlocking.producer = BlockProducer.Declared, BecameBlocking.attackerWasBlocked = False, BecameBlocking.blockersBefore = Set.empty, BecameBlocking.blockerSnapshot = S.permanentSnapshot (ObjectId.MkObjectId 41) S.alice 0, BecameBlocking.attackerSnapshot = S.permanentSnapshot departed S.alice 0}))
          -- BOTH of rule 509.3e's attacking-side producers: the becoming, and the
          -- arrival of a creature put onto the battlefield blocking an attacker
          -- that was already blocked, under a different event constructor. An
          -- eventBindings arm forgotten for the second would bind nothing, and
          -- Seifer's "that attacking creature" would resolve to nothing -- so the
          -- intersection is the fence for exactly that.
          (BlockRole.Attacker, BlockCount.AtLeast {}) ->
            noTable (GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked departed S.carol (Set.singleton (ObjectId.MkObjectId 41))))
              :| [noTable (GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = ObjectId.MkObjectId 42, BecameBlocking.attacker = departed, BecameBlocking.producer = BlockProducer.PutOntoBattlefield, BecameBlocking.attackerWasBlocked = True, BecameBlocking.blockersBefore = Set.singleton (ObjectId.MkObjectId 43), BecameBlocking.blockerSnapshot = S.permanentSnapshot (ObjectId.MkObjectId 42) S.alice 0, BecameBlocking.attackerSnapshot = S.permanentSnapshot departed S.alice 0}))]
        -- CR 603.6: one move into the zone the trigger names, from the first
        -- origin it admits, and CR 713.8's second card, which a CardArrived
        -- event announces rather than a Moved one: the floor has to hold for
        -- each. CR 608.2n's narrowing admits the spell's own resolution move
        -- alone. Every destination here is public, so CR 400.7e withholds
        -- nothing, and a batch or a Self subject binds nothing at all.
        TriggerCondition.PutIntoZone t
          | PutIntoZoneTrigger.duringResolution t -> one resolvedIntoGraveyard
          | otherwise ->
              let origin = maybe Zone.Hand fst (Set.minView (PutIntoZoneTrigger.from t))
                  to = PutIntoZoneTrigger.to t
               in noTable (moved origin to) :| [noTable (GameEvent.CardArrived (ZoneChange.MkZoneChange departed arrived Zone.Battlefield to))]
        -- CR 603.6c: one departure for each destination the trigger names, the
        -- floor having to hold for every one. With none named, two public and a
        -- hidden destination and CR 800.4a's departure from the game, the roads
        -- it has to survive: CR 400.7e withholds the arrival for the last two. The two ids are distinct, so an arm binding the arrival where the
        -- departed permanent was meant (or, for an Attached subject, the
        -- bearer's own CR 400.7f arrival) would not agree by coincidence. The
        -- same events for a OneOrMore batch: Event.matchesTrigger answers alike,
        -- CR 603.2c's scoping living in Event.eventTriggers instead. An
        -- excluded zone's departure is dropped, the trigger refusing it, so a
        -- second public destination stands in for a refused graveyard.
        TriggerCondition.Leaves t -> case NonEmpty.nonEmpty (fmap (noTable . moved Zone.Battlefield . OwnedZone.zone) (Set.toList (LeavesTrigger.destinations t))) of
          Just events -> events
          Nothing ->
            noTable (leftTheGameFrom Zone.Battlefield) :| fmap (noTable . moved Zone.Battlefield) (filter (\zone -> notElem zone (Set.map OwnedZone.zone (LeavesTrigger.excluded t))) [Zone.Graveyard, Zone.Exile, Zone.Hand])
        -- The zone read on the DEPARTURE side instead: every destination the
        -- trigger admits has the same floor, so one event out of the zone it
        -- names says as much as a list would. With none named, a move reaching
        -- a hand, which binds Binding.handArrival for a single card, and CR
        -- 730.4a's crossing out of the zone, which reaches none. A batch binds
        -- each event's share of CR 603.2c's "that many" off every one.
        TriggerCondition.LeavesZone t ->
          let from = LeavesZoneTrigger.from t
           in case LeavesZoneTrigger.to t of
                Just to -> one (moved from to)
                Nothing -> noTable (moved from Zone.Battlefield) :| [noTable (moved from Zone.Hand), noTable (leftTheGameFrom from)]
        -- CR 701.6a's event for the kind: both arms carry the same record, so
        -- the floor is the same for each -- empty, the condition binding nothing.
        TriggerCondition.Countered t ->
          let countering = Countering.MkCountering departed arrived S.alice (Just S.alice)
           in one $ case CounteringTrigger.countered t of
                CounteredKind.Spell -> GameEvent.SpellCountered countering
                CounteredKind.Ability -> GameEvent.AbilityCountered countering
        -- CR 615.13: the recipient has to be a PLAYER, this condition being
        -- scoped to damage that would be dealt to one -- an event naming a
        -- creature matches nothing and would pin the floor at empty.
        TriggerCondition.DamageToPlayerPrevented _ -> one (GameEvent.DamagePrevented (DamagePrevented.MkDamagePrevented preventedByBearer (Map.singleton arrived (Map.singleton (Recipient.ToPlayer S.bob) 2))))
        -- The same event read for its IDENTITY instead: rule 615.13's "this way"
        -- needs the prevention to be the BEARER's own, and an event naming
        -- another object matches nothing and would pin the floor at empty. The
        -- condition's own Filter is the trivial one in everyTriggerCondition
        -- below, so the damage's source may be any id.
        TriggerCondition.SelfPreventsDamage _ -> one (GameEvent.DamagePrevented (DamagePrevented.MkDamagePrevented preventedByBearer (Map.singleton arrived (Map.singleton (Recipient.ToCreature departed) 2))))
        -- CR 119.3's own event in the condition's direction, and the only one it
        -- admits: the payload is a player and an amount, and the amount is the
        -- floor. A batch admits the same event: the two differ in
        -- Event.batchScoped, never in the matcher.
        TriggerCondition.LifeChanges lifeTrigger -> one (Event.lifeChangeEvent (LifeTrigger.direction lifeTrigger) (LifeChange.MkLifeChange S.bob 2 True (LifeTrigger.whichCause lifeTrigger) Nothing))
        -- CR 122's own event on `departed`, the id Event.matchesTrigger is asked
        -- about below as both the bearer and the trivially filtered holder, the
        -- way the counters moved and with counts crossing any threshold, so the
        -- event really matches. With no threshold the removal does NOT reach
        -- zero, so a matcher that had read `after` anyway would find nothing
        -- and the eventBindingSlots pin below would see nothing stamped.
        --
        -- A holder admitting players adds a placement on bob, which a kind-free
        -- placement alone reaches.
        TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger which motion holder threshold _ _ _) ->
          -- Any kind admits a +1/+1 counter.
          let kind = case which of
                Right (WhichCounters.OfKind k) -> k
                Right WhichCounters.OfAnyKind -> CounterKind.PlusOnePlusOne
                Left _ -> CounterKind.PlusOnePlusOne
              onPermanent = case (motion, threshold) of
                (CounterMotion.Put _, Just n) -> GameEvent.CountersPut (CountersPlaced.MkCountersPlaced S.alice departed kind 0 n (S.permanentSnapshot departed S.alice 0))
                (CounterMotion.Put _, Nothing) -> GameEvent.CountersPut (CountersPlaced.MkCountersPlaced S.alice departed kind 0 1 (S.permanentSnapshot departed S.alice 0))
                (CounterMotion.Removed, Just n) -> GameEvent.CountersRemoved (CounterChange.MkCounterChange departed kind (n + 2) n (S.permanentSnapshot departed S.alice 0))
                (CounterMotion.Removed, Nothing) -> GameEvent.CountersRemoved (CounterChange.MkCounterChange departed kind 3 1 (S.permanentSnapshot departed S.alice 0))
              onPlayer playerKind = GameEvent.PlayerCountersPut (PlayerCountersPlaced.MkPlayerCountersPlaced S.alice S.bob playerKind 0 (Maybe.fromMaybe 1 threshold))
           in case (holder, motion, which) of
                (CounterHolder.Permanent _ (Just _), CounterMotion.Put _, Right WhichCounters.OfAnyKind) -> noTable onPermanent :| [noTable (onPlayer PlayerCounterKind.Poison)]
                -- A player's kind reaches no permanent.
                (CounterHolder.Permanent _ (Just _), CounterMotion.Put _, Left playerKind) -> one (onPlayer playerKind)
                _ -> one onPermanent
        -- CR 717.2a's own event, on `departed` and not the bearer, the arm above's
        -- shape: the pair does not match, which is what pins the floor.
        TriggerCondition.SelfBecomesClassLevel n -> one (GameEvent.ClassLevelSet (ClassLevelChange.MkClassLevelChange departed (ClassLevel.MkClassLevel 1) n))
        -- CR 601.2i's own event, CR 707.10's copy, or both, as the condition
        -- watches. Both halves are bound whichever ids the event
        -- names -- the spell under `thatSpell`, the caster or copier under
        -- `thatPlayer` -- so the two sides agree on the pair. A Self subject binds
        -- nothing whichever ids the event names, since the spell IS the bearer.
        TriggerCondition.SpellCast (SpellCast.MkSpellCast _ _ _ _ _ copies _) ->
          let cast = noTable (GameEvent.SpellCast (SpellWasCast.MkSpellWasCast S.alice arrived S.emptyCharacteristics (Just Zone.Hand) Nothing Map.empty Set.empty Nothing []))
              copied = noTable (GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied S.alice arrived))
           in case copies of
                Copies.NoCopies -> cast :| []
                Copies.AlsoCopies -> cast :| [copied]
                Copies.OnlyCopies -> copied :| []
        -- CR 602.2b's activation, binding the ability and its activator.
        TriggerCondition.AbilityActivated _ -> one (GameEvent.AbilityActivated (AbilityWasActivated.MkAbilityWasActivated S.alice (Just arrived) departed (AbilityFacts.MkAbilityFacts Nothing Nothing AbilityKind.NonManaAbility LoyaltyKind.NonLoyaltyAbility) Nothing))
        -- CR 601.2i / 602.2b / 603.3 / 707.10: each arrival, binding the object and
        -- its controller.
        TriggerCondition.PutOntoStack _ ->
          noTable (GameEvent.SpellCast (SpellWasCast.MkSpellWasCast S.alice arrived S.emptyCharacteristics (Just Zone.Hand) Nothing Map.empty Set.empty Nothing []))
            :| [ noTable (GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied S.alice arrived)),
                 noTable (GameEvent.AbilityActivated (AbilityWasActivated.MkAbilityWasActivated S.alice (Just arrived) departed (AbilityFacts.MkAbilityFacts Nothing Nothing AbilityKind.NonManaAbility LoyaltyKind.NonLoyaltyAbility) Nothing)),
                 noTable (GameEvent.AbilityPutOntoStack (AbilityPutOntoStack.MkAbilityPutOntoStack S.alice arrived))
               ]
        -- CR 601.2c's event. Under a Self subject, the bearer is the targeted
        -- object and alice the targeting object's controller -- an event BOTH
        -- relations admit, since matchesTrigger reads `you` from the bearer's
        -- side and this list pins the binding rather than the match.
        --
        -- Under a Matching subject, the kind is taken FROM the condition so each
        -- inhabitant listed below gets an event it genuinely admits: Professor
        -- Hojo's Just ActivatedAbility. A batch binds only the targeting player,
        -- CR 603.2c's batch naming no one permanent, and the floor below pins
        -- that. With "you" included, alice herself is a recipient too, so the
        -- floor is read on the path where no permanent is named as well.
        --
        -- Under a Player subject, a targeted PLAYER and nothing else, the kind
        -- taken from the condition for the same reason -- Dormant Gomazoa's Spell
        -- and Amulet of Safekeeping's every kind, for which Spell is as
        -- representative as Ability. The controller is bob, an opponent of the
        -- targeted alice.
        TriggerCondition.BecomesTargeted c -> case BecomesTargetedTrigger.subject c of
          TargetedSubject.Permanent ActingPermanent.Self -> one (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToObject departed) arrived StackObjectKind.ActivatedAbility S.alice (BecomesTargetedTrigger.sourceKeyword c)))
          TargetedSubject.PlayerOrPermanent _ ActingPermanent.Self -> one (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToObject departed) arrived StackObjectKind.ActivatedAbility S.alice (BecomesTargetedTrigger.sourceKeyword c)))
          TargetedSubject.NamedBySource _ -> one (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToPlayer S.alice) arrived (Maybe.fromMaybe StackObjectKind.Spell (Set.lookupMin (BecomesTargetedTrigger.kinds c))) S.bob (BecomesTargetedTrigger.sourceKeyword c)))
          TargetedSubject.Player _ -> one (GameEvent.BecameTarget (BecameTarget.MkBecameTarget (Recipient.ToPlayer S.alice) arrived (Maybe.fromMaybe StackObjectKind.Spell (Set.lookupMin (BecomesTargetedTrigger.kinds c))) S.bob (BecomesTargetedTrigger.sourceKeyword c)))
          TargetedSubject.Permanent (ActingPermanent.Matching _) -> becameTargetEvents c
          TargetedSubject.PlayerOrPermanent _ (ActingPermanent.Matching _) -> becameTargetEvents c
        -- CR 709.5h's own event, on the BEARER and naming the same door the
        -- condition does, so the pair really matches -- the door below is the one
        -- everyTriggerCondition names.
        TriggerCondition.SelfHalfUnlocked half -> one (GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked departed S.alice half False))
        -- CR 709.5i's own event, with the flag SET and alice as the player who
        -- unlocked -- an unset flag, or an actor the relation refuses, matches
        -- nothing, and would pin the floor against an event this condition does
        -- not admit.
        TriggerCondition.RoomFullyUnlocked _ -> one (GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked departed S.alice (CardName.MkCardName (Text.pack "Steaming Sauna")) True))
        -- EVERY event any branch admits, concatenated, which is what makes the
        -- intersection below the honest floor for an AnyOf: a slot one branch
        -- binds and another does not must not be claimed.
        TriggerCondition.AnyOf conditions -> case conditions of
          [] -> one (GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) S.alice))
          c : cs -> Foldable.foldr1 (<>) (fmap representativeEvents (c :| cs))
        -- The narrowed condition's own events: the cause narrows which of them
        -- match, never what a matched one binds.
        TriggerCondition.CausedBy narrowed -> representativeEvents (CausedBy.condition narrowed)
        -- CR 708.7's own event, and the only one this condition admits, on
        -- `departed`, the BEARER -- so the pair really matches under either
        -- subject, the Matching one's Filter below being the trivial one, which
        -- admits whatever the id resolves to. A Self subject's twice: with CR
        -- 107.3d's X chosen for the cost and without, the one key eventBindings
        -- stamps only sometimes.
        TriggerCondition.TurnedFaceUp trigger -> case TurnedFaceUpTrigger.permanent trigger of
          ActingPermanent.Self ->
            noTable (GameEvent.TurnedFaceUp TurnedFaceUp.MkTurnedFaceUp {TurnedFaceUp.object = departed, TurnedFaceUp.player = S.alice, TurnedFaceUp.announcedX = Just 3})
              :| [noTable (GameEvent.TurnedFaceUp TurnedFaceUp.MkTurnedFaceUp {TurnedFaceUp.object = departed, TurnedFaceUp.player = S.alice, TurnedFaceUp.announcedX = Nothing})]
          ActingPermanent.Matching _ -> one (GameEvent.TurnedFaceUp TurnedFaceUp.MkTurnedFaceUp {TurnedFaceUp.object = departed, TurnedFaceUp.player = S.alice, TurnedFaceUp.announcedX = Just 3})
        -- CR 701.27a's own event, and the only one this condition admits, on
        -- `departed`, the BEARER, naming under intoItself the Goblin Piker the
        -- pin files under `departed` -- so the pair really matches under either
        -- subject, the Matching one's Filter below being the trivial one, which
        -- the sampled characteristics satisfy however empty they are.
        TriggerCondition.Transforms t -> one (GameEvent.Transformed Transformed.MkTransformed {Transformed.object = departed, Transformed.characteristics = S.emptyCharacteristics {PC.names = if TransformTrigger.intoItself t then Set.singleton (CardName.MkCardName (Text.pack "Goblin Piker")) else Set.empty}, Transformed.controller = Nothing, Transformed.attachments = Set.empty, Transformed.lapsedGrants = Set.empty})
        -- CR 603.2's own event, carrying the watched action, on `departed`: under
        -- the trivial Filter the pair really matches, and under Self it does not,
        -- which pins the floor for a matching pair too. Once spending no mana and
        -- once spending some, a PayGate.marks payment's (Binding.paidMana), by Alice.
        TriggerCondition.PermanentActs watched ->
          let acted spent payers = noTable (GameEvent.PermanentActed (PermanentActed.MkPermanentActed (PermanentActed.action (PermanentActsTrigger.acted watched)) departed Nothing spent payers))
           in acted Nothing [] :| [acted (Just (Mana.MkMana [ManaSpec.plain ManaType.Colorless])) [S.alice]]
        -- CR 708.9's reveal, the only event this condition admits.
        TriggerCondition.FaceDownPermanentLeavesRevealed -> one (GameEvent.Revealed (Revealed.MkRevealed S.alice departed RevealCause.LeavingFaceDown S.emptyCharacteristics))
        -- CR 702.112b's own event, and the only one this condition admits, on
        -- `departed` for the arm above's reason.
        TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated d _) -> one (GameEvent.BecameDesignated (BecameDesignated.MkBecameDesignated d departed))
        -- CR 702.134c's own event, and the only one this condition admits. TWO
        -- distinct ids, which is what the pin needs here: eventBindings stamps the
        -- SECOND under `thatMentoredCreature`, so an arm that bound the mentor
        -- instead would still agree with eventBindingSlots if the two coincided.
        -- Whether the pair matches on the board below does not matter, eventBindings
        -- reading the event rather than the attachment.
        TriggerCondition.AttachedCreatureMentors -> one (GameEvent.Mentored (Mentored.MkMentored departed arrived))
        -- CR 701.26's own event for the watched direction, and the only one
        -- this condition admits. Whether the permanent is the bearer's host does
        -- not matter here: eventBindings claims nothing either way, and the
        -- floor is what this pins.
        -- A paying condition admits only CR 601.2h's TappedToPay for its keyword.
        TriggerCondition.BecomesTapState watched -> case (BecomesTapState.status watched, BecomesTapState.paying watched) of
          (TapState.Tapped, Just family) -> one (GameEvent.TappedToPay (TappedToPay.MkTappedToPay {TappedToPay.permanent = departed, TappedToPay.keyword = family}))
          (TapState.Tapped, Nothing) -> one (GameEvent.BecameTapped (BecameTapped.MkBecameTapped departed S.alice (Maybe.fromMaybe TapCause.OtherTap (BecomesTapState.cause watched))))
          (TapState.Untapped, _) -> one (GameEvent.BecameUntapped departed)
        -- CR 106.12a's own event, on `departed` under either subject: the arm
        -- stamps the tapped permanent under every relation it admits, so the floor
        -- is the same whether the pair matches.
        TriggerCondition.TappedForMana _ -> one (GameEvent.TappedForMana (TappedForMana.MkTappedForMana {TappedForMana.permanent = departed, TappedForMana.mana = Set.singleton (ManaType.Colored Color.Green), TappedForMana.player = S.alice, TappedForMana.snapshot = S.permanentSnapshot departed S.alice 0}))
        -- CR 605.1b's mana-added event, on `departed` for the arm above's
        -- reason; the arm binds nothing either way.
        TriggerCondition.AbilityAddsMana {} -> one (GameEvent.ManaAdded (ManaAdded.MkManaAdded {ManaAdded.player = S.alice, ManaAdded.source = departed, ManaAdded.mana = Set.singleton (ManaType.Colored Color.Green), ManaAdded.cause = ManaAddedCause.ManaAbility}))
        TriggerCondition.SelfManaAbilityResolves -> one (GameEvent.ManaAbilityResolved (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = departed, ManaAbilityResolved.amount = 1}))
        -- CR 702.110b's own event, and the only one this condition admits, on
        -- `departed`, which is not the bearer. BOTH ids are `departed`, so the
        -- exploiter side matches whichever way the arm reads the pair; a Self
        -- exploiter declines it, a Matching one under the trivial Filter admits it.
        TriggerCondition.Exploits {} -> one (GameEvent.Exploited (Exploited.MkExploited departed departed))
        -- CR 702.122e's own event, and the only one this condition admits, on
        -- `departed`, which is not the bearer.
        -- CR 702.122b's own event for a crewing Crewer and CR 702.171c's for a
        -- saddling one, with `departed` on BOTH sides so the pair matches
        -- whichever side the arm reads; CR 702.154c's for an Enlister likewise.
        TriggerCondition.Crews role -> one $ case role of
          CrewRole.Vehicle _ -> GameEvent.BecameCrewed (Crewing.MkCrewing departed (Set.singleton departed))
          CrewRole.Crewer KeywordFamily.Saddle -> GameEvent.Saddled (Saddling.MkSaddling departed (Set.singleton departed))
          CrewRole.Crewer _ -> GameEvent.Crewed (Crewing.MkCrewing departed (Set.singleton departed))
          CrewRole.Enlister -> GameEvent.Enlisted (Enlisted.MkEnlisted departed departed)
        -- CR 701.21a's own event, and the only one this condition admits. The
        -- pair need not actually match -- `departed` is no artifact on the empty
        -- board -- which is fine for what this pins: the arm binds the event's
        -- player under every relation the condition admits, so the floor is the
        -- same either way.
        --
        -- TWO ROWS OFF ONE EVENT, the only arm here whose pair differs in the
        -- ARRIVAL TABLE rather than in the event. CR 400.7e's new object is not
        -- on this event at all -- CR 603.10a records the sacrifice before the
        -- move -- so the second row is the CR 614.1 case (Rest in Peace redirects
        -- it, or delayedPending scans no batch) and the floor has to hold for it
        -- as well as for the ordinary burial.
        --
        -- The event carries the cause the condition narrows to, so a devour row
        -- (Kresh the Bloodbraided Avatar) is offered a sacrifice it admits, and
        -- the cast a cast-keyword row names (Foul Emissary).
        TriggerCondition.PermanentSacrificed t ->
          let underWay = case SacrificeTrigger.whileCasting t of
                Just (KeywordDesignator.OfKeyword keyword) -> [CastUnderWay.MkCastUnderWay S.alice (Set.singleton keyword)]
                _ -> []
              sacrificed = GameEvent.PermanentSacrificed (PermanentWasSacrificed.MkPermanentWasSacrificed S.alice departed (Maybe.fromMaybe SacrificeCause.Ordinary (SacrificeTrigger.cause t)) underWay)
           in (buried, sacrificed) :| [noTable sacrificed]
        -- CR 603.3b's own event, and the only one this condition admits. The
        -- pair does NOT actually match here -- `departed` projects as no Saga on
        -- the empty board Event.matchesTrigger is asked about -- which is fine
        -- for what this pins: eventBindings reads CR 113.7's source and CR
        -- 603.3a's controller straight off the record, and the record carries
        -- both whatever the projection says. The source is TriggerSource.OfObject
        -- deliberately, that being the only shape matchesTrigger accepts; a
        -- Sourceless one would pin the empty floor and say nothing.
        -- CR 608.2n's end of the resolution carries the same record, for the
        -- Resolves moment.
        -- A watcher of the TRIGGERING reads the id Engine.reactions reserved,
        -- which every record that function mints carries; CR 608.2n's names
        -- none. The source is among the attackers, the one shape
        -- CausedByOwnAttack accepts, and among the entrants, CausedByEntry's.
        TriggerCondition.AbilityWatch watcher ->
          let record =
                AbilityTriggered.MkAbilityTriggered
                  { AbilityTriggered.source = TriggerSource.OfObject departed,
                    AbilityTriggered.controller = S.alice,
                    AbilityTriggered.ability = bareAbility (TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Lore)) (CounterMotion.Put PlayerRelation.AnyPlayer) CounterHolder.Self (Just 3) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))),
                    AbilityTriggered.stackObject = Nothing,
                    AbilityTriggered.causers = Map.fromList [(TriggeringMove.Attacking, Set.singleton departed), (TriggeringMove.Entering, Set.singleton departed)]
                  }
              triggering = GameEvent.AbilityTriggered record {AbilityTriggered.stackObject = Just (ObjectId.MkObjectId 9)}
           in one $ case AbilityWatch.ability watcher of
                WatchedAbility.SagaFinalChapter ChapterMoment.Triggers -> triggering
                WatchedAbility.SagaFinalChapter ChapterMoment.Resolves -> GameEvent.TriggeredAbilityFinished record
                WatchedAbility.CausedByOwnAttack -> triggering
                WatchedAbility.CausedByEntry -> triggering
        -- CR 726.1's own event, and the only one this condition admits. CR 726.3
        -- makes it name exactly one player, so there is no second shape of the
        -- event for the floor to differ on. bob rather than the perspective
        -- player, on the Attacker arm's reasoning: an arm that stamped CR
        -- 109.5's "you" instead of the crowned player would still agree with
        -- eventBindingSlots here if the two coincided.
        TriggerCondition.PlayerBecomesMonarch _ -> one (GameEvent.BecameMonarch (Crowned.MkCrowned Crown.Monarch S.bob))
        -- CR 603.7's own event, and the only shape of it: Event.sampleControl mints
        -- a ControlChanged only where the two players differ, so there is no
        -- same-player shape for the floor to come apart on. The ids and seats are
        -- arbitrary -- this condition binds nothing from the log, which is what
        -- Event.eventBindingSlots claims for it.
        -- The same event for a Self subject, the bearer's own, and a Matching
        -- one's: they too bind nothing.
        TriggerCondition.LosesControl _ -> one (GameEvent.ControlChanged (ControlChanged.MkControlChanged departed S.alice S.bob))
        -- CR 309.4c's own event. The dungeon id and the room are arbitrary: this
        -- condition binds nothing from the log, which is what
        -- Event.eventBindingSlots claims for it.
        TriggerCondition.RoomEntered _ -> one (GameEvent.VentureMarkerEntered (VentureMarkerEntered.MkVentureMarkerEntered S.alice departed RoomIndex.topmost))
        -- CR 603.2's own event, carrying the watched action. bob rather than the
        -- perspective player, on the PlayerBecomesMonarch arm's reasoning: an arm
        -- that stamped CR 109.5's "you" instead of the acting player would still
        -- agree with eventBindingSlots here if the two coincided.
        -- A counted act is its own event, carrying the count: CR 701.57b's N.
        TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger watched _) | Set.member (PlayerActed.action watched) Game.countedActions -> one (GameEvent.CountedAct (CountedAct.MkCountedAct (PlayerActed.action watched) S.bob 3))
        -- TWO for a roll: the planar die's, which has no number (CR 901.9d), and
        -- a numbered roll's, carrying its highest result.
        TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger watched _)
          | PlayerActed.action watched == PlayerAction.RollDice ->
              noTable (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.RollDice S.bob))
                :| [noTable (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.RollDice S.bob 13))]
        TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger watched _) -> one (GameEvent.PlayerActed (PlayerActed.MkPlayerActed (PlayerActed.action watched) S.bob))
        -- CR 603.9's own event, the PlayerActs arm's shape and reasoning.
        TriggerCondition.PlayerLosesGame _ -> one (GameEvent.LostTheGame S.bob)
        TriggerCondition.PlacesSticker _ -> one (GameEvent.StickerPut StickerPut.MkStickerPut {StickerPut.placer = S.bob, StickerPut.object = departed, StickerPut.kind = StickerKind.Art})
        -- CR 305.1's own event, binding its player and land.
        TriggerCondition.PlayerPlaysLand p -> one (GameEvent.LandPlayed (LandPlayed.MkLandPlayed S.bob departed (CastOrigin.FromZone (Maybe.fromMaybe Zone.Hand (PlaysLand.from p))) Nothing))
        -- TWO: CR 701.62b's manifest dread that binned nothing, and one that
        -- binned a card, which is what parts the floor from the ceiling.
        TriggerCondition.PlayerManifestsDread _ ->
          noTable (GameEvent.ManifestedDread (ManifestedDread.MkManifestedDread S.bob Seq.empty))
            :| [noTable (GameEvent.ManifestedDread (ManifestedDread.MkManifestedDread S.bob (Seq.singleton arrived)))]
        -- CR 700.17's own event: facing a dilemma binds nothing.
        TriggerCondition.PlayerFacesDilemma _ -> one (GameEvent.FacedDilemma (FacedDilemma.MkFacedDilemma S.bob departed))
        -- CR 700.13's own event: committing a crime binds nothing.
        TriggerCondition.PlayerCommitsCrime _ -> one (GameEvent.CommittedCrime (CommittedCrime.MkCommittedCrime S.bob departed))
        -- CR 700.14's own event, crossing the amount the condition states.
        TriggerCondition.PlayerExpends e -> one (GameEvent.Expended Expended.MkExpended {Expended.player = S.bob, Expended.before = 0, Expended.after = PlayerExpends.amount e})
        -- CR 706.2's per-die event, or CR 701.52a's for a roll to visit,
        -- carrying the number the condition states, read as it reads it.
        TriggerCondition.PlayerRollsResult watched ->
          let rolled = DieResult.MkDieResult {DieResult.roller = S.bob, DieResult.result = RollTrigger.result watched, DieResult.reading = RollTrigger.reading watched}
           in case RollTrigger.roll watched of
                RollKind.AnyRoll -> one (GameEvent.DieResultSettled rolled)
                RollKind.ToVisit -> one (GameEvent.RolledToVisit rolled)
        -- CR 701.52a's own event, and the only one this condition admits.
        TriggerCondition.Visit -> one (GameEvent.RolledToVisit DieResult.MkDieResult {DieResult.roller = S.bob, DieResult.result = 3, DieResult.reading = RollReading.FinalResult})
        -- CR 311.7's own event, chaos ensuing.
        TriggerCondition.ChaosEnsues -> one (GameEvent.ChaosEnsued Nothing)
        -- CR 732.1a's own event, day becoming night.
        TriggerCondition.DaytimeChanges -> one (GameEvent.DaytimeChanged Daytime.Night)
        TriggerCondition.GameBegins -> one GameEvent.GameBegan
        -- CR 901.9's own event, carrying the stated face as the roll's result,
        -- or none, a reroll's, where the condition states none.
        TriggerCondition.PlayerRollsPlanarDie wanted -> one (GameEvent.PlanarDieRolled (PlanarDieRolled.MkPlanarDieRolled S.bob (PlanarDieTrigger.face wanted) PlanarRollCause.SpecialAction))
        -- CR 701.32's own event, and the only one this condition admits.
        TriggerCondition.TurnedUpOffDeck _ -> one (GameEvent.TurnedUpOffDeck (TurnedUpOffDeck.MkTurnedUpOffDeck SideDeck.Scheme S.bob departed Set.empty))
        -- CR 701.31d's own event, naming the bearer among the planes walked
        -- away from, and the only one this condition admits.
        TriggerCondition.SelfPlaneswalkedAwayFrom -> one (GameEvent.TurnedUpOffDeck (TurnedUpOffDeck.MkTurnedUpOffDeck SideDeck.Planar S.bob arrived (Set.singleton departed)))
        -- CR 705.2's own event, and the only one each outcome admits: a WON flip
        -- for Won and a flip bob called and missed (Just False rather than
        -- Nothing, which CR 705.2's first sentence leaves unmatched) for Lost --
        -- and bob rather than the perspective player, on the PlayerActs arm's
        -- reasoning.
        TriggerCondition.FlipsCoin t -> one (GameEvent.CoinFlipped CoinFlipped.MkCoinFlipped {CoinFlipped.flipper = S.bob, CoinFlipped.won = Just (CoinFlipTrigger.outcome t == FlipOutcome.Won)})
        -- CR 702.170a's own event, and the only one this condition admits. On
        -- `departed`, which is not the bearer on the board below -- so the pair
        -- does not match, which pins the floor for a matching pair too, this
        -- condition binding nothing either way.
        TriggerCondition.SelfBecomesPlotted -> one (GameEvent.Plotted departed)
        -- CR 701.3a's own event, and the only one this condition admits. The HOST
        -- is `departed`, the bearer position, so the pair really matches; the
        -- attachment is `arrived`, and the Filter this condition is instantiated
        -- with below is the trivial one, which admits whatever that id resolves
        -- to.
        --
        -- An Attachment end reads the same event from the other end: there
        -- `departed` is the ATTACHMENT, the bearer position, and `arrived` is the
        -- host the slot names. CR 701.3d's own event is the mirror for Unattaches.
        -- A Neither end compares no id, so the Host end's pair serves, both
        -- trivial Filters admitting it.
        TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger end direction _) ->
          let (attachment, host) = case end of
                AttachmentEnd.Host -> (arrived, departed)
                AttachmentEnd.Attachment -> (departed, arrived)
                AttachmentEnd.Neither _ -> (arrived, departed)
           in one $ case direction of
                AttachDirection.Attaches -> GameEvent.BecameAttached (BecameAttached.MkBecameAttached attachment (Recipient.ToCreature host))
                AttachDirection.Unattaches -> GameEvent.BecameUnattached (BecameUnattached.MkBecameUnattached attachment (Recipient.ToCreature host))
        -- CR 603.12: a reflexive matches no log entry at all
        -- (Event.matchesTrigger's Reflexive arm answers False for every event),
        -- so any event is as representative as any other -- StateIs' arm above.
        TriggerCondition.Reflexive -> one (GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) S.alice))

-- Every TriggerCondition, one inhabitant each. The payloads are arbitrary:
-- eventBindings and eventBindingSlots both ignore them, which is itself part of
-- what the pin asserts -- save a Matching Enters' IsAttacking conjunct, which
-- adds Binding.attackingCreature (Event.entersSlots).
everyTriggerCondition :: [TriggerCondition.TriggerCondition]
everyTriggerCondition =
  [ TriggerCondition.Enters EntersTrigger.defaultValue,
    TriggerCondition.Enters EntersTrigger.defaultValue {EntersTrigger.batching = Batching.OneOrMore},
    TriggerCondition.Enters (EntersTrigger.matching Filter.Type.IsSource),
    TriggerCondition.Enters (EntersTrigger.matching Filter.Type.IsSource) {EntersTrigger.batching = Batching.OneOrMore},
    TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching Filter.Type.IsSource)),
    TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching Filter.Type.IsSource)) {LeavesTrigger.batching = Batching.OneOrMore},
    TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Beginning BeginningStep.Upkeep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.StateIs (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Literal 0) Comparison.Exactly (Quantity.Type.Literal 0))),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer))) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self (Just DamageKind.Combat) (Set.fromList [DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer), DamageRecipient.Permanent CardType.Battle (Filter.Type.And [])]) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self (Just DamageKind.Combat) Set.empty 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.And [])) (Just DamageKind.Combat) Set.empty 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer))) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.And [])) Nothing (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.Opponent))) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.And [])) (Just DamageKind.Noncombat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.Opponent))) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing (Set.singleton (DamageRecipient.Permanent CardType.Creature (Filter.Type.And []))) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing (Set.singleton (DamageRecipient.Permanent CardType.Creature (Filter.Type.And []))) 0 TriggerFrequency.EveryTime Batching.OneOrMore),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Permanent CardType.Creature (Filter.Type.And []))) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing Set.empty 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.HasAttached Filter.Type.IsSource)) Nothing Set.empty 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.And [])) (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer))) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.And [])) (Just DamageKind.Combat) (Set.fromList [DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer), DamageRecipient.Permanent CardType.Planeswalker (Filter.Type.And [])]) 0 TriggerFrequency.EveryTime Batching.EachOccurrence),
    TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False 0),
    TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.EachOccurrence False False 0),
    TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage (ActingPermanent.Matching (Filter.Type.And [])) Nothing Nothing) Batching.OneOrMore False False 0),
    TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage (ActingPermanent.Matching (Filter.Type.And [])) Nothing Nothing) Batching.OneOrMore False True 0),
    TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage (ActingPermanent.Matching (Filter.Type.And [])) (Just DamageKind.Noncombat) Nothing) Batching.OneOrMore True True 0),
    TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self (Just DamageKind.Combat) Nothing) Batching.OneOrMore False False 0),
    TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.MkPlayerIsDealtDamage (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.You) Nothing Nothing) False Batching.EachOccurrence (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.MkPlayerIsDealtDamage (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.You) (Just DamageKind.Noncombat) Nothing) False Batching.EachOccurrence (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.MkPlayerIsDealtDamage (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.You) (Just DamageKind.Combat) Nothing) True Batching.EachOccurrence (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.MkPlayerIsDealtDamage (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.Opponent) (Just DamageKind.Combat) Nothing) False Batching.OneOrMore (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))),
    TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer (Filter.Type.And []) (Just DamageKind.Combat) PlayerRelation.AnyPlayer False False False Nothing),
    TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer (Filter.Type.And []) (Just DamageKind.Combat) PlayerRelation.AnyPlayer False True False Nothing),
    TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer (Filter.Type.And []) (Just DamageKind.Combat) PlayerRelation.AnyPlayer False False True Nothing),
    -- And Tamiyo, Upriser Crowned's "while", a state that stamps nothing of its own.
    TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer (Filter.Type.And []) (Just DamageKind.Combat) PlayerRelation.AnyPlayer False True False (Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Literal 0) Comparison.Exactly (Quantity.Type.Literal 0))))),
    TriggerCondition.CreatureDealtCombatDamageToMonarch Crown.Monarch,
    TriggerCondition.CreaturesDealtCombatDamageToInitiative,
    TriggerCondition.PlayerTookInitiative,
    TriggerCondition.SelfRevealedForMiracle,
    TriggerCondition.RevealedThisWay (RevealedThisWay.MkRevealedThisWay (Filter.Type.And []) Nothing),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.AnyDiscard Batching.EachOccurrence TriggerFrequency.EveryTime),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.ExiledForMadness Batching.EachOccurrence TriggerFrequency.EveryTime),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.Opponent (Filter.Type.And []))) DiscardWay.AnyDiscard Batching.EachOccurrence TriggerFrequency.EveryTime),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.And []))) DiscardWay.AnyDiscard Batching.OneOrMore TriggerFrequency.EveryTime),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.And []))) DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.Opponent (Filter.Type.And []))) DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime),
    TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.And []))) DiscardWay.AnyDiscard Batching.OneOrMore TriggerFrequency.FirstTimeEachTurn),
    TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.You) (Just 2) Nothing False),
    TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.You) Nothing Nothing False),
    TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.You) Nothing Nothing True),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue),
    -- Each field away from its default, so an arm that had cased on one and
    -- stamped nothing under it would go unseen if only the default were listed.
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = Filter.Type.And []}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.target = AttackerTarget.Defending PlayerRelation.You}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.target = AttackerTarget.Permanent (Filter.Type.And [])}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.target = AttackerTarget.PlayerWithMostLife}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.company = AttackCompany.Alone AloneAmong.EveryAttacker}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.company = AttackCompany.Alone AloneAmong.AttackersOfItsPlayer}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.company = AttackCompany.WithAnother (Filter.Type.And [])}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.frequency = TriggerFrequency.FirstTimeEachTurn}),
    TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.while = Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Literal 0) Comparison.Exactly (Quantity.Type.Literal 0)))}),
    -- Every subject, with and without an attacking player: the slots are a
    -- function of both.
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger Nothing (AttackedSubject.NamedBySource SourcePlayer.Enchanted) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger Nothing (AttackedSubject.NamedBySource SourcePlayer.Chosen) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger Nothing AttackedSubject.Source Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger Nothing (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.singleton AttackTargetKind.OfPlayer)) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.singleton AttackTargetKind.OfPlayer)) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.Opponent) (AttackedSubject.Related PlayerRelation.You (Set.singleton AttackTargetKind.OfPlayer)) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.AnyPlayer) (AttackedSubject.Related PlayerRelation.Opponent (Set.singleton AttackTargetKind.OfPlayer)) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.NamedBySource SourcePlayer.Enchanted) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.NamedBySource SourcePlayer.Chosen) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) AttackedSubject.Source Nothing)),
    -- A count with and without an attacking player: eventBindings stamps the
    -- admitted creatures in place of every creature attacking the target.
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger Nothing (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.singleton AttackTargetKind.OfPlayer)) (Just (AttackCount.MkAttackCount AttackMeasure.Creatures 1 (Filter.Type.And []))))),
    TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.singleton AttackTargetKind.OfPlayer)) (Just (AttackCount.MkAttackCount AttackMeasure.Creatures 1 (Filter.Type.And []))))),
    -- ALL THREE relations, each with and without a count: an eventBindings arm
    -- that had cased on the relation and stamped nothing under one of them
    -- would go unseen if only one were listed.
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You Nothing TriggerFrequency.EveryTime Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.Opponent Nothing TriggerFrequency.EveryTime Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.AnyPlayer Nothing TriggerFrequency.EveryTime Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You (Just (AttackCount.MkAttackCount AttackMeasure.Creatures 1 (Filter.Type.And []))) TriggerFrequency.EveryTime Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.Opponent (Just (AttackCount.MkAttackCount AttackMeasure.Creatures 1 (Filter.Type.And []))) TriggerFrequency.EveryTime Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.AnyPlayer (Just (AttackCount.MkAttackCount AttackMeasure.Creatures 2 (Filter.Type.And []))) TriggerFrequency.EveryTime Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You (Just (AttackCount.MkAttackCount AttackMeasure.TotalPower 12 (Filter.Type.And []))) TriggerFrequency.FirstTimeEachTurn Nothing)),
    TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You Nothing TriggerFrequency.EveryTime (Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Literal 0) Comparison.Exactly (Quantity.Type.Literal 0)))))),
    TriggerCondition.Attacks (AttackTrigger.Unblocked (Filter.Type.And [])),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.Type.IsSource BlockCount.Once Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker (Filter.Type.And []) BlockCount.Once Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.Type.IsSource (BlockCount.AtLeast 2 (Filter.Type.And [])) Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker (Filter.Type.And []) (BlockCount.EachCreature (Filter.Type.And [])) Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.Type.And []) BlockCount.Once Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.Type.IsSource (BlockCount.AtLeast 1 (Filter.Type.And [])) Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.Type.And []) (BlockCount.EachCreature (Filter.Type.And [])) Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker Filter.Type.IsSource (BlockCount.AtLeast 1 (Filter.Type.And [])) Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.Type.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.Opponent)) (BlockCount.AtLeast 2 (Filter.Type.And [])) Batching.EachOccurrence Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.Type.And []) BlockCount.Once Batching.OneOrMore Nothing),
    TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.Type.IsSource BlockCount.Once Batching.EachOccurrence (Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Literal 0) Comparison.Exactly (Quantity.Type.Literal 0))))),
    -- CR 603.6's arrival: each subject, origins named and not, CR 608.2n's
    -- narrowing, a batch into a hidden zone, and a batch from the battlefield.
    TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard),
    TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.from = Set.singleton Zone.Library},
    TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.duringResolution = True},
    TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource},
    TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource, PutIntoZoneTrigger.from = Set.fromList [Zone.Library, Zone.Hand]},
    TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Library) {PutIntoZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource, PutIntoZoneTrigger.batching = Batching.OneOrMore},
    TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Exile) {PutIntoZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource, PutIntoZoneTrigger.from = Set.fromList [Zone.Graveyard, Zone.Battlefield], PutIntoZoneTrigger.batching = Batching.OneOrMore},
    TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self),
    TriggerCondition.Leaves LeavesTrigger.defaultValue,
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.You)},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Exile PlayerRelation.AnyPlayer)},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching Filter.Type.IsSource},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching Filter.Type.IsSource, LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Hand PlayerRelation.AnyPlayer)},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching Filter.Type.IsSource, LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Hand PlayerRelation.AnyPlayer), LeavesTrigger.batching = Batching.OneOrMore},
    -- CR 400.7's departure: each subject, a pile, a hand destination, and a
    -- batch out of a graveyard and out of exile.
    TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard),
    TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource},
    TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource, LeavesZoneTrigger.whose = Just PlayerRelation.You, LeavesZoneTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)},
    TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Library) {LeavesZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource, LeavesZoneTrigger.to = Just Zone.Hand},
    TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource, LeavesZoneTrigger.batching = Batching.OneOrMore},
    TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Exile) {LeavesZoneTrigger.card = ActingPermanent.Matching Filter.Type.IsSource, LeavesZoneTrigger.batching = Batching.OneOrMore},
    TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Haunted),
    -- CR 603.6c's fields off the shapes card data prints: a hidden destination
    -- alone, public and hidden together, a bystander, bound or chosen subject
    -- naming no destination, a batch naming none, and a haunted creature leaving
    -- anywhere.
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Hand PlayerRelation.AnyPlayer)},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching Filter.Type.IsSource, LeavesTrigger.destinations = Set.fromList [OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.AnyPlayer, OwnedZone.MkOwnedZone Zone.Library PlayerRelation.You]},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Bound (SlotName.MkSlotName (Text.pack "target"))},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Chosen},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching Filter.Type.IsSource, LeavesTrigger.batching = Batching.OneOrMore},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Haunted},
    -- "Without dying": a refused graveyard, for the source and for a batch.
    TriggerCondition.Leaves (LeavesTrigger.withoutDying LeavingPermanent.Self),
    TriggerCondition.Leaves (LeavesTrigger.withoutDying (LeavingPermanent.Matching Filter.Type.IsSource)) {LeavesTrigger.batching = Batching.OneOrMore},
    TriggerCondition.Countered (CounteringTrigger.MkCounteringTrigger CounteredKind.Spell PlayerRelation.You PlayerRelation.You),
    TriggerCondition.Countered (CounteringTrigger.MkCounteringTrigger CounteredKind.Ability PlayerRelation.AnyPlayer PlayerRelation.AnyPlayer),
    TriggerCondition.DamageToPlayerPrevented PlayerRelation.You,
    TriggerCondition.SelfPreventsDamage (Filter.Type.And []),
    TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Gained PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing),
    TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Gained PlayerRelation.AnyPlayer (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.OneOrMore TriggerFrequency.EveryTime Nothing Nothing),
    TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.Opponent (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing),
    TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.Opponent (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) Batching.OneOrMore TriggerFrequency.EveryTime Nothing Nothing),
    TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing (Just LifeLossCause.ByPayment)),
    -- One per grouping, holder and threshold the pool prints, plus a
    -- per-counter Permanent holder, whose `became` no printing claims yet, The
    -- Great Goblin's kind-free one and Stalwart Successor's first-time one.
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Lore)) (CounterMotion.Put PlayerRelation.AnyPlayer) CounterHolder.Self (Just 1) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.SelfBecomesClassLevel (ClassLevel.MkClassLevel 2),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Defense)) CounterMotion.Removed CounterHolder.Self (Just 0) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Loyalty)) CounterMotion.Removed CounterHolder.Self Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.PlusOnePlusOne)) CounterMotion.Removed CounterHolder.Self Nothing CounterGrouping.EachCounter TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.MinusOneMinusOne)) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.And []) Nothing) Nothing CounterGrouping.EachBatch TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.MinusOneMinusOne)) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.And []) Nothing) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.MinusOneMinusOne)) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.And []) Nothing) Nothing CounterGrouping.EachCounter TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right WhichCounters.OfAnyKind) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.And []) Nothing) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right WhichCounters.OfAnyKind) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.And []) Nothing) Nothing CounterGrouping.EachPermanent TriggerFrequency.FirstTimeEachTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    -- All Will Be One's "a permanent or player", whose player half binds
    -- neither `became` nor the floor's object.
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right WhichCounters.OfAnyKind) (CounterMotion.Put PlayerRelation.You) (CounterHolder.Permanent (Filter.Type.And []) (Just PlayerRelation.AnyPlayer)) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    -- Fabrication Module's "you get one or more {E}": a player's kind, on no
    -- permanent.
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Left PlayerCounterKind.Energy) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.Or []) (Just PlayerRelation.You)) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))),
    -- Brotherhood Scribe's "during your turn".
    TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Left PlayerCounterKind.Energy) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Type.Or []) (Just PlayerRelation.You)) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))),
    -- BOTH scopes, unlike StepBegins' one above: the TurnScope is new on this
    -- condition, and the pin below asserts eventBindingSlots against what
    -- eventBindings stamps for every event -- so an arm that had cased on the
    -- scope and stamped nothing under one of them would go unseen if only one
    -- were listed.
    TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching Filter.Type.IsSource) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Nothing Nothing Nothing Copies.NoCopies Nothing),
    TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching Filter.Type.IsSource) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent)) Nothing Nothing Nothing Copies.NoCopies Nothing),
    -- And the zone axis, listed for the TurnScope pair's reason one field over:
    -- an arm that cased on the zone and stamped nothing when one was named would
    -- go unseen if every entry here left it Nothing.
    TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching Filter.Type.IsSource) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) (Just Zone.Hand) Nothing Nothing Copies.NoCopies Nothing),
    -- And the ordinal axis, for the same reason again: Clarion Spirit's "your
    -- second spell each turn" narrows which cast fires the ability and stamps
    -- nothing of its own, which an entry leaving it Nothing could not show.
    TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching Filter.Type.IsSource) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Nothing (Just 2) Nothing Copies.NoCopies Nothing),
    -- And the phase axis, Zuko, Firebending Master's "during combat".
    TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching Filter.Type.IsSource) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Nothing Nothing (Just PhaseSelector.CombatPhase) Copies.NoCopies Nothing),
    -- And magecraft's "or copy", whose second event binds the same pair, and
    -- Curse of Shaken Faith's copy alone.
    TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching Filter.Type.IsSource) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Nothing Nothing Nothing Copies.AlsoCopies Nothing),
    TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching Filter.Type.IsSource) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Nothing Nothing Nothing Copies.OnlyCopies Nothing),
    TriggerCondition.SpellCast SpellCast.self,
    -- And Social Snub's "while", a state that stamps nothing of its own.
    TriggerCondition.SpellCast SpellCast.self {SpellCast.while = Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Literal 0) Comparison.Exactly (Quantity.Type.Literal 0)))},
    TriggerCondition.AbilityActivated (Filter.Type.And []),
    TriggerCondition.PutOntoStack (Filter.Type.And []),
    -- BOTH relations, for the SpellCast pair's reason just above: the arm cases
    -- on the relation, and one that stamped nothing under the other half would go
    -- unseen if only rule 702.21a's own Opponent were listed.
    TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.relation = PlayerRelation.Opponent},
    TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.relation = PlayerRelation.You},
    -- Valiant's first time each turn, which reads the turn's targetings.
    TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.relation = PlayerRelation.You, BecomesTargetedTrigger.frequency = TriggerFrequency.FirstTimeEachTurn},
    -- A Player subject, for the Self pair's reason just above and one axis more: it
    -- narrows on a relation AND on a kind. Amulet of Safekeeping's pair first,
    -- then Dormant Gomazoa's.
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.Player PlayerRelation.You) PlayerRelation.Opponent (BecomesTargetedTrigger.kinds BecomesTargetedTrigger.defaultValue) Batching.EachOccurrence (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.Player PlayerRelation.You) PlayerRelation.AnyPlayer (Set.singleton StackObjectKind.Spell) Batching.EachOccurrence (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    -- Professor Hojo's own: a Filter beside the pair above's relation and kind.
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.Permanent (ActingPermanent.Matching Filter.Type.IsSource)) PlayerRelation.AnyPlayer (Set.singleton StackObjectKind.ActivatedAbility) Batching.OneOrMore (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    -- Venerated Rotpriest's per-creature twin, and Diffusion Sliver's: both
    -- relations, for the Self BecomesTargeted pair's reason.
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.Permanent (ActingPermanent.Matching Filter.Type.IsSource)) PlayerRelation.AnyPlayer (Set.singleton StackObjectKind.Spell) Batching.EachOccurrence (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.Permanent (ActingPermanent.Matching Filter.Type.IsSource)) PlayerRelation.Opponent (BecomesTargetedTrigger.kinds BecomesTargetedTrigger.defaultValue) Batching.EachOccurrence (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    -- Surrak, Elusive Hunter's: the stack beside the battlefield.
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.Permanent (ActingPermanent.Matching Filter.Type.IsSource)) PlayerRelation.Opponent (BecomesTargetedTrigger.kinds BecomesTargetedTrigger.defaultValue) Batching.EachOccurrence (Set.fromList [Zone.Battlefield, Zone.Stack]) TriggerFrequency.EveryTime Nothing Nothing),
    -- Leyline of Combustion's and Unsettled Mariner's, "you" included: their
    -- representative events name alice as well, the path only these admit.
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.PlayerOrPermanent PlayerRelation.You (ActingPermanent.Matching Filter.Type.IsSource)) PlayerRelation.Opponent (BecomesTargetedTrigger.kinds BecomesTargetedTrigger.defaultValue) Batching.OneOrMore (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.PlayerOrPermanent PlayerRelation.You (ActingPermanent.Matching Filter.Type.IsSource)) PlayerRelation.Opponent (BecomesTargetedTrigger.kinds BecomesTargetedTrigger.defaultValue) Batching.EachOccurrence (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    -- Loki, God of Mischief's any player beside any permanent, an ability of
    -- either kind.
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.MkBecomesTargetedTrigger (TargetedSubject.PlayerOrPermanent PlayerRelation.AnyPlayer (ActingPermanent.Matching Filter.Type.IsSource)) PlayerRelation.AnyPlayer (Set.fromList [StackObjectKind.ActivatedAbility, StackObjectKind.TriggeredAbility]) Batching.EachOccurrence (BecomesTargetedTrigger.zones BecomesTargetedTrigger.defaultValue) TriggerFrequency.EveryTime Nothing Nothing),
    -- Mirror-Shield Hoplite's: a creature you control, aimed at by a backup ability.
    TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.matching Filter.Type.IsSource) {BecomesTargetedTrigger.sourceKeyword = Just KeywordFamily.Backup},
    -- Imprison This Insolent Wretch's "the chosen player ... becomes the
    -- target", and the enchanted player beside it.
    TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = TargetedSubject.NamedBySource SourcePlayer.Chosen},
    TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = TargetedSubject.NamedBySource SourcePlayer.Enchanted},
    -- Brine Comber's: the targeting object narrowed by a Filter.
    TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.sourceFilter = Just (Filter.Type.And [])},
    TriggerCondition.SelfHalfUnlocked (CardName.MkCardName (Text.pack "Steaming Sauna")),
    TriggerCondition.RoomFullyUnlocked PlayerRelation.You,
    -- Balemurk Leech's own pair, and not an arbitrary one: a Matching Enters binds
    -- `became` while RoomFullyUnlocked binds nothing, so the intersection is
    -- EMPTY -- which is the case the union-versus-intersection call in
    -- Event.eventBindingSlots turns on. A union would claim `became` here and the
    -- pin below would catch it.
    TriggerCondition.AnyOf [TriggerCondition.Enters (EntersTrigger.matching Filter.Type.IsSource), TriggerCondition.RoomFullyUnlocked PlayerRelation.You],
    -- Case of the Pilfered Proof's own pair, and the other side of that call:
    -- both branches bind `became`, so the intersection is NON-EMPTY and the pin
    -- below is what says eventBindings fills it for each branch's event in turn.
    -- The empty pair alone would leave the AnyOf arm free to stamp nothing.
    TriggerCondition.AnyOf [TriggerCondition.Enters (EntersTrigger.matching (Filter.Type.And [])), TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.matching (Filter.Type.And []))],
    -- Arni Metalbrow's pair: an attacker and an entrant required to be
    -- attacking share Binding.attackingCreature, so the intersection names it.
    TriggerCondition.AnyOf [TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = Filter.Type.And []}), TriggerCondition.Enters (EntersTrigger.matching (Filter.Type.And [Filter.Type.IsAttacking Nothing]))],
    -- Sacred Ground's narrowing, over the condition whose bindings it keeps.
    TriggerCondition.CausedBy CausedBy.MkCausedBy {CausedBy.controller = PlayerRelation.Opponent, CausedBy.sourceKeyword = Nothing, CausedBy.sourceKind = Nothing, CausedBy.sourceFilter = Nothing, CausedBy.condition = TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.Type.And [])))},
    -- Firesong and Sunspeaker's, narrowed by kind and source Filter as well.
    TriggerCondition.CausedBy CausedBy.MkCausedBy {CausedBy.controller = PlayerRelation.AnyPlayer, CausedBy.sourceKeyword = Nothing, CausedBy.sourceKind = Just StackObjectKind.Spell, CausedBy.sourceFilter = Just (Filter.Type.And []), CausedBy.condition = TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Gained PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing)},
    TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue,
    TriggerCondition.Transforms TransformTrigger.defaultValue,
    TriggerCondition.Transforms TransformTrigger.defaultValue {TransformTrigger.intoItself = True},
    TriggerCondition.Transforms TransformTrigger.defaultValue {TransformTrigger.permanent = ActingPermanent.Matching (Filter.Type.And [])},
    TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.matching (Filter.Type.And [])),
    TriggerCondition.FaceDownPermanentLeavesRevealed,
    TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated Designation.Renowned (Filter.Type.And [])),
    TriggerCondition.AttachedCreatureMentors,
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Attached},
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Attached, LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.AnyPlayer)},
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped ActingPermanent.Self Batching.EachOccurrence Nothing Nothing Nothing Nothing),
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching (Filter.Type.HasAttached Filter.Type.IsSource)) Batching.EachOccurrence Nothing Nothing Nothing Nothing),
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Untapped ActingPermanent.Self Batching.EachOccurrence Nothing Nothing Nothing Nothing),
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Untapped (ActingPermanent.Matching (Filter.Type.And [])) Batching.EachOccurrence Nothing Nothing Nothing Nothing),
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching (Filter.Type.And [])) Batching.OneOrMore Nothing Nothing Nothing Nothing),
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped ActingPermanent.Self Batching.EachOccurrence (Just KeywordFamily.Teamwork) Nothing Nothing Nothing),
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching (Filter.Type.And [])) Batching.EachOccurrence Nothing (Just PlayerRelation.You) Nothing Nothing),
    TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching (Filter.Type.And [])) Batching.EachOccurrence Nothing Nothing (Just TapCause.OtherTap) Nothing),
    TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger TappedPermanent.Attached PlayerRelation.AnyPlayer ManaSpecification.AnyMana),
    -- ALL THREE relations, on the PermanentSacrificed rows' reasoning below:
    -- an eventBindings arm that had cased on the relation and stamped nothing
    -- under one of them would go unseen if only one were listed. Autumn Willow,
    -- Harmony prints the You form.
    TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching (Filter.Type.And [])) PlayerRelation.You ManaSpecification.AnyMana),
    TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching (Filter.Type.And [])) PlayerRelation.Opponent ManaSpecification.AnyMana),
    TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching (Filter.Type.And [])) PlayerRelation.AnyPlayer ManaSpecification.AnyMana),
    -- CR 106.12a's narrowed forms beside the three above, listed for their
    -- reason applied to the other field: an eventBindings arm that had cased on
    -- the specification and stamped nothing under this one would go unseen.
    -- Gauntlet of Power prints the ChosenColor form, Ultima, Origin of
    -- Oblivion the OfType one.
    TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching (Filter.Type.And [])) PlayerRelation.AnyPlayer ManaSpecification.ChosenColor),
    TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching (Filter.Type.And [])) PlayerRelation.You (ManaSpecification.OfType ManaType.Colorless)),
    -- CR 605.1b's mana-added condition under each relation and both
    -- specifications, for the TappedForMana rows' reason. Caged Sun
    -- prints the You, ChosenColor form.
    TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana PlayerRelation.You (Filter.Type.And []) ManaSpecification.ChosenColor),
    TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana PlayerRelation.Opponent (Filter.Type.And []) ManaSpecification.AnyMana),
    TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana PlayerRelation.AnyPlayer (Filter.Type.And []) ManaSpecification.AnyMana),
    TriggerCondition.SelfManaAbilityResolves,
    TriggerCondition.Exploits ExploitTrigger.defaultValue,
    TriggerCondition.Exploits (ExploitTrigger.MkExploitTrigger (ActingPermanent.Matching (Filter.Type.And [])) (Filter.Type.And [])),
    TriggerCondition.Crews (CrewRole.Vehicle TriggerFrequency.EveryTime),
    TriggerCondition.Crews (CrewRole.Crewer KeywordFamily.Crew),
    TriggerCondition.Crews (CrewRole.Crewer KeywordFamily.Saddle),
    TriggerCondition.Crews CrewRole.Enlister,
    -- ALL THREE relations, on the Declaration rows' reasoning above: an
    -- eventBindings arm that had cased on the relation and stamped nothing under
    -- one of them would go unseen if only one were listed. Vengeful Tracker
    -- prints the Opponent form and Mayhem Devil the AnyPlayer one. The
    -- OneOrMore row (Camellia, the Seedmiser) stamps a different set.
    TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.And [])) Batching.EachOccurrence Nothing Nothing),
    TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.Opponent (Filter.Type.And [])) Batching.EachOccurrence Nothing Nothing),
    TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.AnyPlayer (Filter.Type.And [])) Batching.EachOccurrence Nothing Nothing),
    TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.And [])) Batching.OneOrMore Nothing Nothing),
    -- CR 702.82b's "is devoured" (Kresh the Bloodbraided Avatar).
    TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.And [])) Batching.EachOccurrence (Just SacrificeCause.Devour) Nothing),
    -- CR 601.2's "while casting a spell with [keyword]" (Foul Emissary).
    TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.Type.And [])) Batching.EachOccurrence Nothing (Just (KeywordDesignator.OfKeyword Keyword.Type.Flying))),
    TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch (WatchedAbility.SagaFinalChapter ChapterMoment.Triggers) PlayerRelation.You),
    TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch (WatchedAbility.SagaFinalChapter ChapterMoment.Resolves) PlayerRelation.You),
    TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch WatchedAbility.CausedByOwnAttack PlayerRelation.You),
    TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch WatchedAbility.CausedByEntry PlayerRelation.AnyPlayer),
    -- BOTH relations, on the SpellCast pair's reasoning above: an eventBindings
    -- arm that had cased on the relation and stamped nothing under one of them
    -- would go unseen if only one were listed. Custodi Lich prints the You form
    -- and Garland, Royal Kidnapper the Opponent one, and both stamp the crowned
    -- player -- which is the claim this list exists to keep honest.
    TriggerCondition.PlayerBecomesMonarch PlayerRelation.You,
    TriggerCondition.PlayerBecomesMonarch PlayerRelation.Opponent,
    TriggerCondition.LosesControl (LostPermanent.Bound (SlotName.MkSlotName (Text.pack "target"))),
    TriggerCondition.LosesControl LostPermanent.Self,
    TriggerCondition.LosesControl (LostPermanent.Matching (PlayerActsOn.MkPlayerActsOn PlayerRelation.Opponent (Filter.Type.And []))),
    TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Bound (SlotName.MkSlotName (Text.pack "target")), LeavesTrigger.destinations = Set.fromList [OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.AnyPlayer, OwnedZone.MkOwnedZone Zone.Exile PlayerRelation.AnyPlayer]},
    TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Bound (SlotName.MkSlotName (Text.pack "target")))),
    TriggerCondition.RoomEntered RoomIndex.topmost,
    -- Withengar Unbound's relation and Share the Spoils', on the
    -- PlayerBecomesMonarch pair's reasoning, and Shinryu, Transcendent Rival's
    -- chosen player.
    TriggerCondition.PlayerLosesGame (PlayerScope.Related PlayerRelation.AnyPlayer),
    TriggerCondition.PlayerLosesGame (PlayerScope.Related PlayerRelation.Opponent),
    TriggerCondition.PlayerLosesGame (PlayerScope.NamedBySource SourcePlayer.Chosen),
    TriggerCondition.PlayerPlaysLand (PlaysLand.MkPlaysLand PlayerRelation.You (Just Zone.Exile) (Filter.Type.And [])),
    -- Fastbond's play from any zone.
    TriggerCondition.PlayerPlaysLand (PlaysLand.MkPlaysLand PlayerRelation.You Nothing (Filter.Type.And [])),
    TriggerCondition.PlayerManifestsDread PlayerRelation.You,
    TriggerCondition.PlayerManifestsDread PlayerRelation.Opponent,
    TriggerCondition.PlayerFacesDilemma PlayerRelation.You,
    TriggerCondition.PlayerCommitsCrime PlayerRelation.You,
    TriggerCondition.PlayerExpends (PlayerExpends.MkPlayerExpends PlayerRelation.You 4),
    TriggerCondition.PlayerRollsResult (RollTrigger.MkRollTrigger PlayerRelation.You 6 RollKind.AnyRoll RollReading.FinalResult),
    TriggerCondition.PlayerRollsResult (RollTrigger.MkRollTrigger PlayerRelation.Opponent 6 RollKind.AnyRoll RollReading.FinalResult),
    -- Critical Hit's natural 20.
    TriggerCondition.PlayerRollsResult (RollTrigger.MkRollTrigger PlayerRelation.You 20 RollKind.AnyRoll RollReading.NaturalResult),
    -- "Lifetime" Pass Holder's roll to visit.
    TriggerCondition.PlayerRollsResult (RollTrigger.MkRollTrigger PlayerRelation.You 6 RollKind.ToVisit RollReading.FinalResult),
    TriggerCondition.Visit,
    TriggerCondition.ChaosEnsues,
    TriggerCondition.DaytimeChanges,
    TriggerCondition.GameBegins,
    TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You (Just PlanarDieFace.Planeswalker)),
    -- Pompeii's blank roll.
    TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You (Just PlanarDieFace.Blank)),
    TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.Opponent Nothing),
    TriggerCondition.TurnedUpOffDeck ActingPermanent.Self,
    TriggerCondition.TurnedUpOffDeck (ActingPermanent.Matching (Filter.Type.And [])),
    TriggerCondition.SelfPlaneswalkedAwayFrom,
    TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Won),
    TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.Opponent FlipOutcome.Won),
    TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Lost),
    TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.Opponent FlipOutcome.Lost),
    TriggerCondition.SelfBecomesPlotted,
    TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Host AttachDirection.Attaches (Filter.Type.And [])),
    TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Attaches (Filter.Type.And [])),
    TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Unattaches (Filter.Type.And [])),
    TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger (AttachmentEnd.Neither (Filter.Type.And [])) AttachDirection.Attaches (Filter.Type.And [])),
    TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger (AttachmentEnd.Neither (Filter.Type.And [])) AttachDirection.Unattaches (Filter.Type.And [])),
    TriggerCondition.Reflexive,
    TriggerCondition.PlacesSticker (PlacesSticker.MkPlacesSticker PlayerRelation.You (Set.singleton StickerKind.Art) (Filter.Type.And []))
  ]
    -- EVERY action under EVERY relation, on the PlayerBecomesMonarch pair's
    -- reasoning: an eventBindings arm that had cased on either field and stamped
    -- nothing under one value would go unseen if only one were listed. Each
    -- frequency too, for the same reason.
    <> do
      action <- [minBound .. maxBound]
      relation <- [minBound .. maxBound]
      frequency <- [minBound .. maxBound]
      pure (TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed action relation) frequency))
    -- EVERY permanent action under both subjects, for the same reason.
    <> do
      action <- [minBound .. maxBound]
      subject <- [ActingPermanent.Self, ActingPermanent.Matching (Filter.Type.And [])]
      batching <- [minBound .. maxBound]
      pure (TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed action subject Nothing () Nothing) batching))

-- CR 702.46 soulshift N, the first minted keyword ability that TARGETS A CARD IN
-- A GRAVEYARD -- CR 115.2's clause (a) pool, which until now only card data
-- (Raise Dead) reached. Its dies condition is afterlife's and its optional
-- targeted clause is provoke's; what is new is the pool and the filter.
--
-- Kami of Empty Graves, {3}{B} Creature -- Spirit 4/1, whose entire text box is
-- "Soulshift 3". Murder does the killing, modularSpec's reason.
--
-- Alice's graveyard is seeded so that every way the minted filter could be wrong
-- picks a DIFFERENT card, and each wrong card has a SMALLER ObjectId than the
-- right one -- S.identityAnswer takes the least legal recipient, so a widened
-- filter is not merely permitted to go wrong, it is made to:
--
--   * Goblin Piker -- in the graveyard, not a Spirit. Drops out on the subtype.
--   * Shimatsu the Bloodcloaked -- a Spirit, mana value 4. Drops out on rule
--     702.46a's "N or less", which here is 3.
--   * bob's own Disowned Ancestor -- a Spirit of mana value 1 in the WRONG
--     graveyard (CR 400.1), which is what makes PlayerScope.Related You load-bearing.
--
-- leaving alice's Disowned Ancestor ({B} Creature -- Spirit Warrior) as the only
-- legal target. The dead Kami's own graveyard incarnation is a Spirit too and is
-- excluded by its mana value of 4 rather than by an "another" the rule does not
-- print.
-- Pays wherever `who` is offered a resolution cost, and answers everything else
-- as S.identityAnswer does -- so a transcript with no ChooseToPay in it says the
-- prompt was never raised rather than that the offer was refused. The Decider is
-- checked alongside the player because CR 724.1 can part the two; nothing in
-- these fixtures controls anybody, so they must agree.
paysFor :: PlayerId.PlayerId -> Prompt.Prompt r -> r
paysFor who p = case p of
  Prompt.ChooseToPay (Decider.MkDecider d) player _ _ _ _
    | d == who && player == who ->
        PaymentDecision.Pays
  _ -> S.identityAnswer p

-- CR 603.6c narrowed to one destination, a CR 603.10a look-back. Each board moves
-- the bearer off the battlefield by the one door every destroy, sacrifice and
-- exile goes through, then drains the stack.
selfPutFromBattlefieldIntoSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
selfPutFromBattlefieldIntoSpec s registry =
  let -- Oketra's "you may" taken; S.identityAnswer declines it.
      exercises :: Prompt.Prompt r -> r
      exercises p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        _ -> S.identityAnswer p
      drain gs =
        let placed = S.runPure exercises gs Engine.settleForPriority
         in if null (TurnRegisters.stack (GameState.turn placed)) then placed else drain (S.runPure exercises placed Stack.resolveTop)
      -- Five Swamps in the owner's library, so "third from the top" is not the
      -- middle read from either end.
      moveOff :: (Stack.HasCallStack) => String -> PlayerId.PlayerId -> PlayerId.PlayerId -> Zone.Zone -> m GameState.GameState
      moveOff printingName owner controller zone = do
        swamp <- S.printingOf s registry "Swamp"
        card <- S.printingOf s registry printingName
        let (oid, g1) = S.addPermanent card owner (S.landsInPlay swamp 1)
            g2 = if owner == controller then g1 else S.giveControl oid controller g1
            g3 :: GameState.GameState
            g3 = iterate (snd . S.addLibraryCard swamp owner) g2 !! 5
            (_, moved) = S.runPureWith S.identityAnswer g3 (Event.changeZoneReturning Settle.none oid zone)
        pure (drain moved)
      namesOf zone pid gs = Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs)
      depthOf name pid gs = List.elemIndex (CardName.MkCardName (Text.pack name)) (namesOf Zone.Library pid gs)
   in Spec.describe s "SelfPutFromBattlefieldInto" $ do
        -- Enigma Sphinx's "put into your graveyard from the battlefield". The
        -- three boards differ in one thing each from the first: who OWNS it (CR
        -- 400.3 sends a stolen Sphinx to bob's graveyard, which is not its
        -- controller's), and where it went (exile is not a graveyard).
        Spec.it s "CR 400.3 Enigma Sphinx triggers only on reaching its controller's own graveyard" $ do
          owned <- moveOff "Enigma Sphinx" S.alice S.alice Zone.Graveyard
          stolen <- moveOff "Enigma Sphinx" S.bob S.alice Zone.Graveyard
          exiled <- moveOff "Enigma Sphinx" S.alice S.alice Zone.Exile
          Spec.assertEqWith s "CR 401.7 alice's own Sphinx is third from the top of her library" (depthOf "Enigma Sphinx" S.alice owned) (Just 2)
          Spec.assertEqWith s "CR 400.3 the stolen Sphinx stays in bob's graveyard" (depthOf "Enigma Sphinx" S.bob stolen, List.elem (CardName.MkCardName (Text.pack "Enigma Sphinx")) (namesOf Zone.Graveyard S.bob stolen)) (Nothing, True)
          Spec.assertEqWith s "CR 603.6c an exiled Sphinx stays in exile" (depthOf "Enigma Sphinx" S.alice exiled) Nothing
        -- God-Eternal Oketra's "dies or is put into exile from the battlefield":
        -- both branches of the AnyOf.
        Spec.it s "CR 603.10a God-Eternal Oketra goes third from the top from exile or the graveyard" $ do
          exiled <- moveOff "God-Eternal Oketra" S.alice S.alice Zone.Exile
          died <- moveOff "God-Eternal Oketra" S.alice S.alice Zone.Graveyard
          Spec.assertEqWith s "CR 401.7 the exiled Oketra is third from the top" (depthOf "God-Eternal Oketra" S.alice exiled) (Just 2)
          Spec.assertEqWith s "CR 700.4 so is the one that died" (depthOf "God-Eternal Oketra" S.alice died) (Just 2)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Trigger" $ do
  cyclingTriggerSpec s registry
  graveyardTriggerSpec s registry
  gaeasBlessingSpec s registry
  graveyardEffectZoneTriggerSpec s registry
  anyOfEffectZoneTriggerSpec s registry
  droughtUpkeepSpec s registry
  commandZoneTriggerSpec s registry
  emblemStateTriggerSpec s registry
  serraAvatarSpec s registry
  planarVoidSpec s registry
  diesTriggerSpec s registry
  permanentDiesSpec s registry
  permanentsDieSpec s registry
  merenEndStepSpec s registry
  leavesBattlefieldSpec s registry
  selfPutFromBattlefieldIntoSpec s registry
