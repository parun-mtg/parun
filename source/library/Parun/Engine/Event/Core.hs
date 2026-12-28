{-# LANGUAGE Safe #-}

-- The core of the event pipeline (CR 603/614/616): the single zone-change
-- funnel, CR 616.1's loop, the `apply` that carries out a chosen replacement,
-- and what is mutually recursive with them. Nothing else belongs here. The
-- sibling Parun.Engine.Event.* modules below this one hold what it calls and
-- does not recurse through (Record, Counters, Mint, ...); the ones above it
-- (Move, Destruction, Create, ...) are entry points over it. The trigger side
-- lives beside it: the sole casing on TriggerCondition is
-- Parun.Engine.Event.Match, what a match binds is Parun.Engine.Event.Binding,
-- and the scan that gathers triggers is Parun.Engine.Event.Trigger. Callers
-- import each module they use under the one Event alias.
--
-- The loop and the funnel share a module because the rules make them mutually
-- recursive, not because either is convenient here: a zone change raises its
-- event through the loop, because CR 614.1's replacement effects "watch for a
-- particular event that would happen" and a zone change is one of those events,
-- and applying a chosen rewrite can itself
-- change zones -- CR 614.1c's "as this permanent enters, sacrifice any number of
-- permanents" is a replacement whose application is a CR 701.21a sacrifice. The
-- SELECTION half -- which effects exist, which apply, how they bucket, who
-- chooses, how a row is spent -- stays in Parun.Engine.Replacement, which this
-- module calls down into and which must never import this one.
--
-- changeZone lives here rather than in Parun.Engine.Game so it can read the
-- projection -- Projection imports Game, so a Game.changeZone reading it would be
-- an import cycle.
module Parun.Engine.Event.Core where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), (<|), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Coin as Coin
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.EntryRestriction as EntryRestriction
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Choice as Choice
import qualified Parun.Engine.Event.CommandZone as CommandZone
import qualified Parun.Engine.Event.Copy as Copy
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Event.Damage as Damage
import qualified Parun.Engine.Event.Entry as Entry
import qualified Parun.Engine.Event.Flip as Flip
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Library as Library
import qualified Parun.Engine.Event.Life as Life
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Outside as Outside
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Reveal as Reveal
import qualified Parun.Engine.Event.Status as Status
import qualified Parun.Engine.Event.Step as Step
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.Shown as Shown
import qualified Parun.Engine.SpaceSculptor as SpaceSculptor
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Throwing as Throwing
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.ArrivalEnd as ArrivalEnd
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.CastUnderWay as CastUnderWay
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.CounterLossR as CounterLossR
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DrawCountR as DrawCountR
import qualified Parun.Types.DrawCountRewrite as DrawCountRewrite
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.EntryFlip as EntryFlip
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryOrigin as EntryOrigin
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRefusal as EntryRefusal
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LandOrNonland as LandOrNonland
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.OwedDraw as OwedDraw
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PayToEnterBy as PayToEnterBy
import qualified Parun.Types.PayerAnswer as PayerAnswer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PendingOrigin as PendingOrigin
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PendingSkipEffect as PendingSkipEffect
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PlaneswalkR as PlaneswalkR
import qualified Parun.Types.PlaneswalkRewrite as PlaneswalkRewrite
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.ReplacementBucket as ReplacementBucket
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealTiming as RevealTiming
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sight as Sight
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.ThrowKind as ThrowKind
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TokenKinds as TokenKinds
import qualified Parun.Types.TokenLot as TokenLot
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TransformRewrite as TransformRewrite
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnUpEvent as TurnUpEvent
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- | CR 701.27a / 701.27i: the tail of every road that turns a permanent over,
-- called once the faces are written with the ids that ACTUALLY turned. Each
-- permanent's "as [this permanent] transforms" abilities are applied while it
-- transforms -- off the face it now shows, which is the one CR 701.27i asks
-- about -- and then recordTransformed writes CR 701.27b's event.
transformed :: [ObjectId.ObjectId] -> Game.Type.Game ()
transformed oids = do
  Foldable.traverse_ (applyReplacements . ProposedEvent.WouldTransform) oids
  State.modify' (Status.recordTransformed oids)

-- CR 701.27a: turn one permanent over as a replacement's instruction, answering
-- whether it turned. No CR 701.27g gate: that rule asks of an activated or
-- triggered ability, and a replacement is neither.
transformSource :: ObjectId.ObjectId -> Game.Type.Game Bool
transformSource oid = do
  gs <- State.get
  if Status.restrictsTransform (Projection.projectAll gs) gs oid
    then pure False
    else do
      let (now, g1) = Game.freshTimestamp gs
          g2 = Game.turnFaceOver now oid g1
          turned = Game.facesTurned (GameState.objects g1) (GameState.objects g2) [oid]
      State.put g2
      transformed turned
      pure (not (Foldable.null turned))

-- CR 119.4: the payment is subtracted from the player's life total. The CR 704.5a
-- state-based action that may follow is the existing one in Parun.Engine.Sba --
-- paying to exactly 0 is a legal payment, not a barred one.
--
-- CR 119.4's own last clause, "in other words, the player loses that much life",
-- is why this goes through resolveLifeLoss, CR 614.1's funnel for the class, and
-- carries LifeLossCause.ByPayment: a replacement that watches life loss reaches a
-- payment, and one scoped to damage does not. What is SUBTRACTED is the settled
-- loss, which a row may have grown, shrunk, or removed outright -- Ashiok, Wicked
-- Manipulator exiles cards instead and no life moves at all (CR 614.6). What the
-- cost CHARGED is unchanged either way, and is `canPayLife`'s business rather than
-- this function's, which is Ashiok's own ruling: its ability "doesn't allow you to
-- attempt to pay an amount of life greater than your current life total".
--
-- Monadic, unlike the pure writes beside it, because applying a replacement can
-- ask a player a CR 616.1 question. All four callers -- the mana-and-life
-- settlement and the CostComponent.PayLife arm in Parun.Engine.Cost, and the CR
-- 614.1c pay-or-enter-tapped and pay-any-amount rewrites below -- already run in
-- Game.
--
-- CR 119.4b's always-payable 0 loses nothing: resolveLifeLoss declines a zero
-- itself, so it records nothing and writes nothing.
--
-- `settle` is drawSeries', for the draws Lich makes in place of the gain Strong,
-- the Brutish Thespian makes in the payment's place.
--
-- The loss it records and returns is the settled one, carrying ByPayment, which
-- is what Font of Agonies counts and Plague of Vermin's "life they paid this
-- way" reads: docs/decisions/how-much-life-a-replaced-payment-pays.md.
payLife :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
payLife settle pid n = do
  settled <- resolveLifeLoss settle LifeLossCause.ByPayment pid n
  Life.loseLifeTotal LifeLossCause.ByPayment pid settled
  pure settled

-- The turning-over itself, once whatever allowed it has allowed it: the status
-- write, CR 708.11's replacement loop, and CR 708.7's event, in that order and
-- for the reasons the notes below give.
--
-- ONE funnel for every road up. The special action above reaches it after CR
-- 116.2b's payment; an Effect.TurnFaceUp reaches it through turnFaceUpByEffect,
-- having paid nothing. CR 701.40g is the whole reason the two share a body
-- rather than each writing the status: the rule replaces the TURNING OVER and
-- says nothing about what proposed it, so a guard on one road would leave the
-- other one wrong.
--
-- The procedure and the cost it paid are Maybe for that same asymmetry -- see
-- Parun.Types.ProposedEvent.
--
-- CR 708.8 falls out of the shape and is not implemented anywhere: "any effects
-- that have been applied to the face-down permanent still apply to the face-up
-- permanent", and this writes one status field on one object -- no CR 400.7
-- incarnation is minted, so damage, counters, attachments, Auras and every
-- continuous effect naming the object ride through untouched. Its last sentence
-- is the same non-event: nothing here is a battlefield entry, so no
-- enters-the-battlefield ability is offered one.
--
-- The TIMESTAMP is the exception on that list, and CR 613.7f is why: "a permanent
-- receives a new timestamp each time it turns face up or face down". Game.turnFacing
-- writes it, so this road and Parun.Engine.Resolve's Effect.TurnFaceDown arm cannot
-- disagree about the rule.
--
-- CR 708.11 is the one thing here that is NOT a bare write: "if a face-down
-- permanent would have an 'As [this permanent] is turned face up . . .' ability
-- after it's turned face up, that ability is applied WHILE that permanent is
-- being turned face up, NOT AFTERWARD". That is why the CR 616.1 loop runs
-- between the two writes below rather than after both -- see the note at the
-- call.
performTurnFaceUp :: PlayerId.PlayerId -> Maybe (TurnUpProcedure.TurnUpProcedure, Cost.Cost Keyword.Type.Keyword) -> Maybe Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game ()
performTurnFaceUp pid road announcedX oid = do
  gs <- State.get
  if Status.revealsInsteadOfTurningUp oid gs
    then
      -- CR 701.40g / 731.2g: its controller reveals it, it stays face down,
      -- and NOTHING below runs. The rule's second sentence -- "abilities that
      -- trigger whenever a permanent is turned face up won't trigger" -- is
      -- exactly the GameEvent.TurnedFaceUp that is never recorded, and CR
      -- 614.1e's loop is skipped with it, since a permanent that did not turn
      -- over was never being turned over. data/scenarios/visibility's CR
      -- 701.40g case proves the reveal.
      Foldable.for_ (Projection.controllerOf oid gs) $ \controller ->
        Reveal.reveal RevealCause.Ordinary controller oid
    else do
      -- CR 708.8: the copiable values revert, which for parun is the status
      -- flipping -- Game.faceOf reads it, so the substitution simply stops
      -- applying and the card's own face answers again. Through Game.turnFacing,
      -- which carries CR 613.7f's new timestamp with the write.
      State.modify' (Game.turnFacing Facing.FaceUp oid)
      -- CR 708.11 / 614.1e: the "as this permanent is turned face up"
      -- abilities, applied HERE -- after the status write and before the
      -- event record -- which is the rule's "while that permanent is being
      -- turned face up, not afterward" written as a position in this
      -- function.
      --
      -- AFTER the status write, and that placement is what makes the rule's
      -- "would have ... AFTER it's turned face up" answerable without a
      -- counterfactual: the permanent has its abilities back by now (CR
      -- 708.2a took them away only while it was face down), so
      -- Projection.replacementsAffecting simply sees the row. Running the
      -- loop first would collect from a permanent holding none of the card's
      -- abilities and apply nothing.
      --
      -- BEFORE the event record, and that half is observable: a CR 614.1e
      -- ability and a turned-face-up trigger on one card would otherwise be
      -- ordered the wrong way round, and CR 708.11's "not afterward" is
      -- exactly the sentence that decides it. Parun.FaceDownSpec's "Asking again"
      -- group is what proves this body is reached only from
      -- turnFaceUp's PAID branch rather than on every ask: a permanent that
      -- is already face up has its megamorph row too, so a loop run on the
      -- refused call would put a second counter on.
      --
      -- Monad.void discards the Nothing that would mean the turning does
      -- not happen. No arm reachable from this event returns one -- CR
      -- 614.1e's abilities add to the turning over rather than replacing it
      -- -- and there is nothing left to cancel by this point anyway: the
      -- status is already written.
      Monad.void (applyReplacements (ProposedEvent.WouldTurnFaceUp oid road))
      -- CR 708.7 through CR 603.2: Skirk Marauder's "when this creature is
      -- turned face up" watches for this, and this is the only place in the
      -- engine that writes it.
      --
      -- AFTER the status write, matching CR 702.37e's own order. Not
      -- observable either way: CR 117.5's scan runs at
      -- Engine.settleForPriority and reads the log later, never between
      -- these two lines, so no reader can see the permanent mid-turnover.
      --
      -- Reached only from a caller that has already refused an
      -- already-face-up permanent -- turnFaceUp's canTurnFaceUp, and
      -- turnFaceUpByEffect's own face-down guard -- and THAT is observable:
      -- such a permanent has its text back, so an event recorded on a
      -- refused call would fire the ability again. Parun.FaceDownSpec's "Asking again"
      -- group asks twice to prove it.
      --
      -- The X chosen for the cost rides the event for CR 702.37f and CR
      -- 702.168e, and the player who turned it for Growing Dread's "whenever
      -- you turn" (Parun.Types.TurnedFaceUp).
      State.modify' (Record.recordEvent (GameEvent.TurnedFaceUp TurnedFaceUp.MkTurnedFaceUp {TurnedFaceUp.object = oid, TurnedFaceUp.player = pid, TurnedFaceUp.announcedX = announcedX}))

-- CR 708 by way of an Effect.TurnFaceUp: Showstopping Surprise's "turn it face
-- up if it's face down", with no cost, no procedure and no CR 116.2b special
-- action anywhere in it.
--
-- THREE guards and no more. It is a permanent, so a card the effect reached in
-- some other zone has no face to turn (CR 110.1); it is FACE DOWN, which is
-- the card's own "if it's face down" -- CR 708.2b's mirror, and the same
-- conjunct FaceDown.canTurnFaceUp opens with; and no effect says it can't be
-- turned face up (CR 101.2), FaceDown.canTurnFaceUp's last conjunct. Nothing about a card type, a mana cost or a
-- morph ability: those are CR 701.40b's and CR 702.37e's price lists and belong
-- to the procedures, not to the turning-over. CR 701.40g is the one restriction
-- that survives, and it lives in performTurnFaceUp because it is about the
-- turning-over rather than about the road.
--
-- `pid` is the player who turns it (Parun.Types.TurnedFaceUp); CR 701.40g's
-- reveal is the permanent's own controller's, which performTurnFaceUp reads.
turnFaceUpByEffect :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
turnFaceUpByEffect pid oid = do
  gs <- State.get
  Monad.when
    ( Set.member oid (GameState.battlefield gs)
        && maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs)
        && not (ObjectRestriction.prohibited RestrictedAction.TurnFaceUp oid gs)
    )
    (performTurnFaceUp pid Nothing Nothing oid)

-- CR 614.1a / Illusionary Mask's "instead it's turned face up": a status the
-- face-down permanent carries (FaceDownState.turnsUpBefore) names no player, so
-- its controller turns it, CR 708.7's player. Per
-- docs/decisions/who-turns-up-a-creature-illusionary-masks-effect-turns-face-up.md.
turnFaceUpByStatus :: ObjectId.ObjectId -> Game.Type.Game ()
turnFaceUpByStatus oid = do
  gs <- State.get
  Foldable.for_ (Projection.controllerOf oid gs) (\x -> turnFaceUpByEffect x oid)

-- CR 701.26a: turn one permanent sideways from an upright position, and record
-- that it did. The single funnel every route that taps goes through --
-- Parun.Engine.Cost.tapObject for a cost component, Parun.Engine.Resolve's
-- Effect.Tap opcode, CR 508.1f's attacker declaration in
-- Parun.Engine.Combat.declareAttackers, and CR 701.19a's regeneration in `apply`
-- below -- so that a card watching for a tap sees every one of them. Each
-- caller names who tapped: the payer, the attacking player, the resolving
-- object's controller (CR 608.2c) or the regenerating permanent's controller.
--
-- Rule 701.26a's SECOND sentence is the guard: "only untapped permanents can be
-- tapped", so an already-tapped permanent is left alone and nothing is recorded.
-- The write on its own is idempotent and the guard would be redundant for it; the
-- EVENT is not, and CR 603.2e's "they don't ... retrigger if it persists" is
-- exactly what a second record would break.
--
-- What does NOT come through here is a permanent entering the battlefield tapped
-- (`Status.enterTapState`, and Parun.Engine.Resolve.Common.putOntoBattlefield) -- CR 603.2e's other
-- sentence, and the reason neither comes through here.
--
-- CR 110.5 makes tapped a PERMANENT's status, which every caller above already
-- has: a cost's tap candidates, an attacker, a regenerating permanent and the
-- Effect.Tap opcode's victims are all on the battlefield.
--
-- CR 614.1a's Illusionary Mask is applied here, before the write: "would ...
-- become tapped, instead it's turned face up and ... becomes tapped". No
-- ProposedEvent carries rule 701.26a's tap, because no other replacement effect
-- reaches it (Scryfall `o:"become tapped" o:instead`, 2026-10-22, the Mask
-- alone), so CR 616.1 has one candidate and applying it here is that loop. A
-- printing that replaced tapping in some other way would want the event.
--
-- CR 101.2 is the other guard: a permanent an effect says can't become tapped
-- (Prohibition.TapExceptAttacking) is left alone unless `cause` is its
-- declaration as an attacker -- Ood Sphere's exception, and its ruling's "can't
-- be tapped by effects or tapped to pay any costs". A cost never reaches here
-- with one: Parun.Engine.Cost's candidates and TapThis gate drop it first (CR
-- 118.3).
tap :: TapCause.TapCause -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
tap cause tapper oid = do
  before <- State.get
  case Game.lookupObject oid before of
    Just obj
      | Object.tapped obj == TapState.Untapped && Status.tapPermitted cause oid before -> do
          Monad.when (Status.turnsUpBefore TurnUpEvent.BecomesTapped oid before) (turnFaceUpByStatus oid)
          gs <- State.get
          State.put
            . Record.recordEvent (GameEvent.BecameTapped (BecameTapped.MkBecameTapped oid tapper cause))
            $ gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) oid (GameState.objects gs)}
    _ -> pure ()

-- CR 614: settle a proposed zone change. Nothing means the move does not happen.
-- The typed door changeZoneAttaching below uses, so the funnel itself never cases
-- on a ProposedEvent.
--
-- `asOf` is applyReplacementsIn's: Nothing for a lone move, Just the pre-batch
-- board when this move is one member of a CR 608.2f / 704.3 batch.
--
-- CR 903.9b's rules-based offer is asked here too, once the loop has settled a
-- destination -- see `offerCommandZone` -- unless the loop already applied it
-- ahead of a card's row (`offerCommandZoneFirst`).
--
-- Also reports CR 607.2b's link: the object whose replacement effect is what made
-- the destination exile, or Nothing when the move was headed there on its own
-- instruction. The caller files it once the arriving incarnation has an id.
--
-- And CR 701.24's shuffle: whether any row that applied carries it, and as whose
-- effect (candidateCause; CR 609.1, docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md). Reported
-- rather than performed, because a card cannot be shuffled INTO a library it is
-- not in yet -- the move happens after this returns, so changeZoneAttaching is
-- the earliest moment the action is well defined. The reveal is not reported
-- alongside it because it acts on the card in the zone it is leaving, and
-- `apply` already holds that id -- see the arm there for why that is a
-- convenience rather than a constraint.
--
-- And CR 122.1's arrival counters (`arrivingAfter`), reported for the shuffle's
-- reason: the object they go on is minted by the move.
resolveZoneChange :: Maybe GameState.GameState -> Maybe DiscardCause.DiscardCause -> LibraryPosition.LibraryPosition -> Bool -> ZoneChange.ZoneChange -> Game.Type.Game (Maybe ZoneChange.ZoneChange, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, LibraryPosition.LibraryPosition)
resolveZoneChange asOf discarded requestedPosition resolving zc = do
  (outcome, _, _, exiledBy, shuffling, arriving, splitEarly, _) <- applyReplacementsFully Settle.none asOf Set.empty Map.empty Set.empty (ProposedEvent.WouldChangeZone zc discarded requestedPosition resolving)
  -- CR 401.2's end as the loop left it: a redirect into a library may state one.
  let position = case outcome of
        Just (ProposedEvent.WouldChangeZone _ _ settledPosition _) -> settledPosition
        _ -> requestedPosition
  case outcome >>= Replacement.asZoneChange of
    Nothing -> pure (Nothing, exiledBy, shuffling, arriving, Map.empty, position)
    Just settled -> do
      gs <- State.get
      if not (Map.null splitEarly)
        -- A split already taken inside the loop: CR 903.9c's has spoken for the
        -- commander card, and CR 731.3e's for every card, so neither leaves a
        -- commander in the rest to offer.
        then pure (Just (CommandZone.toJunkyard gs settled), exiledBy, shuffling, arriving, splitEarly, position)
        else do
          (redirected, splitOff) <- CommandZone.offerCommandZone (CommandZone.toJunkyard gs settled)
          pure (Just redirected, exiledBy, shuffling, arriving, CommandZone.commandSplit splitOff, position)

-- CR 616.1's loop. `Nothing` means the event DOES NOT HAPPEN (CR 615.6, CR
-- 701.19a). A rewrite that cancels an event has already performed its own
-- consequences by the time it returns Nothing.
applyReplacements :: ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
applyReplacements = applyReplacementsIn Settle.none Nothing Set.empty Set.empty

-- CR 608.2f / 704.3: `asOf` is the board a BATCH's candidates are read from --
-- `Just` the state the batch began in, or `Nothing` for the live board. Only the
-- destroy funnel passes `Just` (`destroy`, `Destruction.destroyInBatch`), along with
-- the graveyard moves it and Parun.Engine.Sba's put-into-graveyard batch make
-- through `changeZoneInBatch`, and Parun.Engine.Damage's CR 120.4c life-loss
-- pass, whose floor alone reads the running total (Replacement.changesLoss).
-- Everything else is a lone event and wants the live board. CR 608.2f and CR
-- 704.3 make a batch ONE event, so CR 614.4 asks which effects existed before
-- the BATCH, not before the member being processed
-- -- otherwise Rest in Peace animated by Opalescence and swept by Day of
-- Judgment answers according to an order CR 608.2f gives nobody the right to
-- decide.
--
-- `asOf` and `batch` both name a batch, and they are OPPOSITES: `asOf` widens
-- the candidate set to include effects of permanents the batch is itself
-- removing, while `batch` NARROWS the copy-target set to exclude permanents
-- entering beside the loop's subject. Deliberately not one parameter: different
-- batches and different readers. Effect.MoveToZone's CR 608.2f batch
-- (Parun.Engine.Resolve) supplies both, and even there they hold different values
-- -- the pre-batch board against the ids that have already arrived out of it.
--
-- What `asOf` does NOT freeze: the FLOATING store stays live (see
-- Replacement.collect), because CR 614.3 has Replacement.consume spend a one-shot
-- as it applies and a frozen
-- store would hand a spent regeneration shield to the next member of the batch
-- (a one-use ENTRY row stays for every member, the batch's entries being one
-- event: Replacement.consume);
-- the loop still RE-COLLECTS every iteration, so CR 616.1f and CR 616.2 are
-- untouched; and `apply`'s writes and Replacement.choose's chooser lookup read the LIVE
-- state. A permanent that ENTERED after the batch began therefore contributes
-- nothing, which is CR 614.4 read the other way. No producer today, so that half
-- is unexercised.
--
-- `batch` is the set of ids entering the battlefield AT THE SAME TIME as this
-- loop's subject, NOT counting the subject itself -- every door subtracts it
-- before passing the set. THREE readers narrow by it, on three different rules.
-- The loop's own candidate filter is the first (CR 614.12; see `loop`), and two
-- of `apply`'s entry arms are the other two:
--
--   * COPY TARGETS. CR 614.12a puts the choice BEFORE the permanent enters, and
--     an as-enters copy may only copy a permanent already ON the battlefield
--     (Clone's "any creature", Copy Enchantment's "any enchantment"), so a sibling
--     entering in the same batch is not there yet at the moment the choice is
--     made. No rule states that exclusion outright: it follows from 614.12a's
--     timing plus the copy effect's own wording. CR 614.13a is the wrong cite for
--     it -- that rule is about an entry effect moving OTHER objects to a
--     different zone, and a copy target never changes zones.
--     A card in a graveyard is on that timing still there, so a copy of one
--     ("any land card in a graveyard", Echoing Deeps) is not narrowed.
--   * THE AS-ENTERS SACRIFICE (EntryRewrite.ActOnPermanents). Here CR 614.13a
--     is exactly the rule, because a sacrificed permanent does change zones:
--     "You can't choose the object that will become that permanent or any other
--     object entering or leaving any zone at the same time that object is
--     entering."
--
-- Both arms exclude the loop's own subject themselves -- legalCopyTargets'
-- `self`, and the sacrifice arm's `entering` -- rather than leaning on this set
-- being subject-free.
--
-- Every `changeZone` door but changeZoneEnteringIn handles one entering object at
-- a time and passes `Set.empty`. There are two non-empty cases, and they reach
-- the same invariant from opposite directions. `Create.createTokens` materializes
-- every token of a Create BEFORE running any of their entry loops (CR 614.16's
-- doubled count is settled once, up front), so it knows the whole set and passes
-- each token the rest of it. Effect.MoveToZone's CR 608.2f batch
-- (Parun.Engine.Resolve) moves its
-- members through the funnel one after another, so it ACCUMULATES the set as
-- each arrives: a member still in its old zone is not on the battlefield for a
-- sweep to find, and one that has arrived is. Either way a later member's entry
-- loop would otherwise find its siblings already sitting on the battlefield.
-- Across CALLS, inside one CR 608.2f action (`together`), runEntry adds every
-- arrival the action has already settled, so a loop's later iterations see its
-- earlier ones as siblings too.
--
-- Where the CR says the cards are NOT simultaneous the set is empty again and a
-- sibling is a plain battlefield permanent, which is the whole of what CR
-- 701.40e's one-at-a-time manifest buys: Parun.Engine.Resolve hands each such card
-- its own event rather than one accumulating fold.
--
-- A simultaneously-entering sibling can reach a later member's entry loop through
-- four channels; only the first needs this explicit exclusion:
--   1. Copy targets -- excluded by `batch`. Two boards observe it, one per
--      producer: kicked Rite of Replication on a Clone, where five token Clones
--      enter at once (Parun.CopySpec's "none may copy a sibling"), and Rise of the
--      Dark Realms over a graveyard holding a Clone, where the batch is a zone
--      change (Parun.CopySpec's "a reanimated Clone may not copy a creature
--      reanimated beside it"). Both fail without this exclusion.
--   2. Candidate collection -- excluded by `batch` in `loop`, which drops every
--      candidate a sibling SOURCES. Most entry replacements a PERMANENT carries
--      in this pool are CR 614.1c's self-only `IsSource` (Clone, Primal Plasma,
--      CR 306.5b's loyalty), which no sibling can satisfy, so the exclusion bites
--      on the other-objects forms: Kismet's CR 614.1d "enter tapped" and
--      Corpsejack Menace's CR 614.1 counter doubling. Parun.ReplacementSpec's
--      "a Corpsejack Menace reanimated beside a modular creature doubles nothing"
--      is the proof, over a Rise of the Dark Realms batch; without it an Arcbound
--      Worker returned beside the Menace enters 2/2 instead of 1/1, and which
--      answer it got depended on the order CR 608.2f gives nobody the right to
--      decide.
--   3. Projection -- a sibling's STATIC ABILITIES would otherwise be visible to
--      every projection read a later member's entry loop makes: Kismet's filter
--      through `applies`, the copy arm's Projection.copiableCharacteristics and
--      isCreatureOf, Projection.controllerOf, and the SACRIFICE arm's offer, which
--      narrows the whole battlefield by a Filter and is the read this pool
--      observes. CR 614.12 does not sanction any of them: a simultaneously-
--      entering sibling's continuous effects do not already exist relative to it.
--      Excluded by Scratch.enteringBeside, which runEntry writes for the span of
--      one member's loop and Parun.Engine.Projection.View.abilitySources subtracts, so
--      the exclusion covers every read at once rather than one call site at a
--      time. Parun.ReplacementSpec's "a Wood Elemental reanimated beside Ashaya
--      sacrifices nothing" is the proof: without it Ashaya, Soul of the Wild makes
--      a bystanding Goblin Piker a Forest land, and the Wood Elemental arriving
--      beside it eats the Piker. The loop's own subject is not in it, its
--      abilities applying to itself; an offer of bystanders is read off channel
--      4's board (Replacement.sacrificeCandidatesOnEntry).
--   4. Board membership -- a CARD-AUTHORED count, either in the clause that gates
--      a row (Parun.Types.PrintedReplacement's, on a permanent's static ability,
--      and Parun.Types.ActiveReplacement's, on the floating row a resolution
--      installed), in a static ability's "as long as" clause
--      (Projection.conditionHolds), or in the amount a rewrite places (the
--      EntryRewrite.WithCounters arm below). All of them fold over the
--      battlefield, which holds the sibling whether or not its abilities function,
--      so channel 3 does not reach them; and this is the one channel the loop's
--      own SUBJECT is on the wrong side of as well. Excluded by
--      Parun.Engine.Projection.boardAsEntering, which subtracts
--      Scratch.enteringSubjects too -- the same board for every segment, since
--      CR 614.12a's "before the permanent enters the battlefield" is about zone
--      membership rather than about which segment asks. The CLAUSE half is proven
--      in both segments, one pair per direction each: Parun.ReplacementSpec's
--      Frontier Mastodon for the printed one and its Synthetic Magnetic Lockdown
--      for the floating one, and the AMOUNT half by its Squad Captain.
--
-- `spent` is for an event made in place of another (CR 614.5): its rows are
-- never offered it. Empty everywhere else.
--
-- `settle` is drawSeries', run between the draws a row makes in the event's
-- place (CR 614.11a): Resolve.Effect.settleWith from a proposer that holds
-- it, and Settle.none from one whose event no row turns into a draw or a gain.
applyReplacementsIn :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Set.Set CandidateId.CandidateId -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
applyReplacementsIn settle asOf batch spent event = do
  (outcome, _, _, _, _, _, _, _) <- applyReplacementsFully settle asOf batch Map.empty spent event
  pure outcome

-- The loop itself, with the side answers its two classes of caller want: CR
-- 615.13's preventions, CR 607.2b's "which object's replacement effect is what
-- exiled this", CR 701.24's "did a row that applied say to shuffle" and CR
-- 122.1's arrival counters. Each is
-- empty, Nothing or False for every event class but one -- damage for the first,
-- zone changes for the others -- which is why the three entries above and
-- around it exist rather than one wide return everywhere.
--
-- The second component is the RESIDUE: the events a partial cover split off
-- this one (Replacement.partialCoverage), each settled through its own
-- continuation of the loop, and on the Left the threads handed back to the batch
-- (`DamageThread`). Each carries what applied to it, less the row whose cover
-- it was split from: that row took the other part, so it may still meet this
-- one (Deal.reopened). Empty for every class but damage.
--
-- The last component is CR 614.5's applied set where the event ended, `spent`
-- included, which drawInstruction hands to the instruction's draws.
--
-- `allowances` is CR 615.7's division of each contested countdown, settled in
-- its chooser's turn before that seat's events are asked (Replacement.orderBatch)
-- and carried in per event: it caps what a countdown covers here, and a share of 0
-- keeps its row out of CR 616.1's offer entirely. Empty for every caller but
-- the batch, which is every caller but resolveDamage.
applyReplacementsFully :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, [Either Replacement.DamageThread Replacement.DamageThread], Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, Set.Set CandidateId.CandidateId)
applyReplacementsFully settle asOf batch allowances spent = loop settle asOf batch Nothing allowances spent mempty Nothing Nothing [] Map.empty

-- The last accumulator is the component split: CR 903.9c's, taken when the
-- owner accepted CR 903.9b's offer for a melded or merged commander inside the
-- loop (`offerCommandZoneFirst`), and CR 731.3e's (`chooseAndApply`).
loop :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Maybe Zone.Zone -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> Maybe ObjectId.ObjectId -> Maybe (Maybe Cause.Cause) -> Counters.Arriving -> CommandZone.ComponentSplit -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, [Either Replacement.DamageThread Replacement.DamageThread], Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, Set.Set CandidateId.CandidateId)
loop settle asOf batch diverting allowances applied0 prevented exiledBy shuffling arriving split event = do
  gs <- State.get
  let -- CR 614.4 / 614.12: an entry's rows are read off the live board, which
      -- holds the entering permanent, with what left in the same event, by an
      -- entry of it included (Projection.replacementsEntering). So is
      -- damage dealt in an event that took something first
      -- (Resolve.Common.joinsPayments), and so are the counters it gives (CR
      -- 120.3b, 120.3d): the scenarios
      -- osseous-sticktwister-s-damage-is-doubled-by-a-furnace-of-rath-sacrificed-beside-it,
      -- osseous-sticktwister-s-infect-damage-gives-half-its-poison-beside-a-sacrificed-vorinclex
      -- and osseous-sticktwister-s-infect-halves-its-counters-on-pariah-s-host-beside-vorinclex
      -- prove it.
      gathered = case event of
        ProposedEvent.WouldEnter _ -> Foldable.asum [Game.withEntryDeparted gs, Game.withDeparted gs]
        ProposedEvent.WouldDealDamage _ | Maybe.isNothing asOf -> Game.withDeparted gs
        ProposedEvent.WouldPutCounters {} | Maybe.isNothing asOf -> Game.withDeparted gs
        ProposedEvent.WouldPutPlayerCounters {} | Maybe.isNothing asOf -> Game.withDeparted gs
        -- No wildcard, so a new event has to say which board its rows are read
        -- off.
        ProposedEvent.WouldChangeZone {} -> asOf
        ProposedEvent.WouldDealDamage {} -> asOf
        ProposedEvent.WouldBeDestroyed {} -> asOf
        ProposedEvent.WouldPutCounters {} -> asOf
        ProposedEvent.WouldLoseCountersToDamage {} -> asOf
        ProposedEvent.WouldPutPlayerCounters {} -> asOf
        ProposedEvent.WouldCreateTokens {} -> asOf
        ProposedEvent.WouldBeginPhase {} -> asOf
        ProposedEvent.WouldTurnFaceUp {} -> asOf
        ProposedEvent.WouldBecomeAttached {} -> asOf
        ProposedEvent.WouldTransform {} -> asOf
        ProposedEvent.WouldSetInMotion {} -> asOf
        ProposedEvent.WouldUntap {} -> asOf
        ProposedEvent.WouldLoseLife {} -> asOf
        ProposedEvent.WouldGainLife {} -> asOf
        ProposedEvent.WouldDraw {} -> asOf
        ProposedEvent.WouldPerform {} -> asOf
        ProposedEvent.WouldThrow {} -> asOf
        ProposedEvent.WouldLoseGame {} -> asOf
        ProposedEvent.WouldCounter {} -> asOf
        ProposedEvent.WouldPlaneswalk {} -> asOf
      -- One walk of the board's rows for both collections below when they
      -- read the same board; see #11568.
      here = case event of
        ProposedEvent.WouldEnter _ -> Projection.replacementsEntering gs
        _ -> Projection.replacementsAffecting (Maybe.fromMaybe gs gathered)
      -- What a damage row counts is read off the board its rows are: the
      -- scenario
      -- osseous-sticktwister-s-damage-is-prevented-by-a-battletide-alchemist-sacrificed-beside-it
      -- proves it.
      judged = case event of
        ProposedEvent.WouldDealDamage _ -> Game.eventBoard gs
        _ -> gs
      -- CR 614.5 / 616.1: a row an earlier answer in the batch spent on this
      -- source and recipient is not offered, and has had its one opportunity
      -- on this event, so a part moved off later carries it as applied
      -- (Step.freshCandidates).
      (answered, fresh) = Step.freshCandidates here gathered judged batch allowances applied0 prevented split event
      applied = applied0 <> Set.fromList (fmap ReplacementCandidate.identity answered)
  case Replacement.highestBucket fresh of
    -- CR 616.1c / 614.12: an entering object (`diverting`, the zone it leaves)
    -- is offered to the battlefield-bound zone-change redirects once CR
    -- 616.1a-d's entry rewrites have applied, so the redirect reads it as it
    -- will enter, a copy and its controller included. Asked once, so a declined
    -- "may" is not asked again. Proved by the scenarios
    -- hallowed-moonlight-exiles-a-token-that-enters-as-a-copy-of-a-creature and
    -- hallowed-moonlight-exiles-a-card-that-enters-as-a-copy-of-a-creature.
    --
    -- CR 616.1e: a redirect and the CR 616.1e entry rewrites still applicable
    -- are one choice for the entering object's controller, and CR 616.1f
    -- re-collects after each. Proved by the scenarios
    -- hallowed-moonlight-exiles-a-wood-elemental-token-before-it-sacrifices,
    -- hallowed-moonlight-exiles-a-wood-elemental-token-after-it-sacrifices and
    -- their two -card- twins; a card's diverted entry keeps what applied first
    -- (unenter).
    bucket
      | Just from <- diverting,
        ProposedEvent.WouldEnter oid <- event,
        Foldable.all ((== ReplacementBucket.Other) . Replacement.bucketOf) bucket -> do
          let redirects = snd (Step.freshCandidates here gathered gs batch Map.empty Set.empty mempty Map.empty (Mint.enteringFrom from oid))
              isRedirect candidate = Foldable.any ((== ReplacementCandidate.identity candidate) . ReplacementCandidate.identity) redirects
              continue (redirected, shuffles) = case redirected of
                Just (ProposedEvent.WouldChangeZone zc _ _ _)
                  | ZoneChange.to zc == Zone.Battlefield -> loop settle asOf batch Nothing allowances applied prevented exiledBy shuffling arriving split event
                _ -> pure (redirected, [], prevented, exiledBy, Foldable.asum [shuffling, shuffles], arriving, split, applied)
          if Foldable.null bucket || Foldable.null redirects || not (Foldable.all ((== ReplacementBucket.Other) . Replacement.bucketOf) redirects)
            then continue =<< divertEntry gathered batch from oid
            else do
              picked <- Replacement.choose gs event (bucket <> redirects)
              case picked of
                Just candidate
                  | isRedirect candidate -> do
                      (redirected, _, _, _, shuffles, _, _, _) <- applyChosen Settle.none gathered batch Nothing Map.empty Set.empty mempty Nothing Nothing [] Map.empty candidate (Mint.enteringFrom from oid)
                      continue (redirected, shuffles)
                  | otherwise -> applyPicked settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split gs event candidate
                -- Unreachable: the offer is non-empty, so `choose` picks.
                Nothing -> pure (Just event, [], prevented, exiledBy, shuffling, arriving, split, applied)
    -- CR 616.1f / 614.6: no candidate remains, so the surviving event happens.
    [] -> pure (Just event, [], prevented, exiledBy, shuffling, arriving, split, applied)
    bucket -> do
      first <- CommandZone.offerCommandZoneFirst gs event bucket split
      case first of
        Just (rewritten, split1) -> loop settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split1 rewritten
        Nothing -> chooseAndApply settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split judged event bucket

-- The CR 616.1 choice among the card-borne candidates of one bucket, and its
-- application. Split out of `loop` so `offerCommandZoneFirst` can stand in front
-- of it.
chooseAndApply :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Maybe Zone.Zone -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> Maybe ObjectId.ObjectId -> Maybe (Maybe Cause.Cause) -> Counters.Arriving -> CommandZone.ComponentSplit -> GameState.GameState -> ProposedEvent.ProposedEvent -> [ReplacementCandidate.ReplacementCandidate] -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, [Either Replacement.DamageThread Replacement.DamageThread], Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, Set.Set CandidateId.CandidateId)
chooseAndApply settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split gs event bucket = do
  picked <- Replacement.choose gs event (Step.inCreationOrder gs event bucket)
  case picked of
    -- Unreachable: highestBucket returns [] for an empty input, so `bucket`
    -- is non-empty and `choose` always picks. Total rather than partial.
    Nothing -> pure (Just event, [], prevented, exiledBy, shuffling, arriving, split, applied)
    Just candidate -> do
      Step.noteCreationOrder event candidate
      applyPicked settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split gs event candidate

-- The application of the candidate CR 616.1 picked, once its share of a
-- spanning ceiling's surplus is settled (Replacement.claimSurplus).
applyPicked :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Maybe Zone.Zone -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> Maybe ObjectId.ObjectId -> Maybe (Maybe Cause.Cause) -> Counters.Arriving -> CommandZone.ComponentSplit -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, [Either Replacement.DamageThread Replacement.DamageThread], Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, Set.Set CandidateId.CandidateId)
applyPicked settle asOf batch diverting allowances0 applied prevented exiledBy shuffling arriving split gs event candidate = do
  allowances <- Replacement.claimSurplus prevented allowances0 candidate event
  applyClaimed settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split gs event candidate

-- `applyPicked`'s application, by the shape of what the candidate covers.
applyClaimed :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Maybe Zone.Zone -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> Maybe ObjectId.ObjectId -> Maybe (Maybe Cause.Cause) -> Counters.Arriving -> CommandZone.ComponentSplit -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, [Either Replacement.DamageThread Replacement.DamageThread], Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, Set.Set CandidateId.CandidateId)
applyClaimed settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split gs event candidate
  -- CR 614.9 over a countdown (CR 615.7's shape, which that rule states
  -- only for preventions; Harm's Way's rulings supply the redirect's):
  -- the chosen effect covers only PART of this event (Harm's Way's
  -- remaining 2 against a 5), so the event is split here and the
  -- candidate applied to the covered half, while the residue -- "any
  -- remaining damage is dealt normally" -- continues through the loop as
  -- an event of its own. It carries the applied set INCLUDING this
  -- candidate, which is CR 614.5: one effect applies to one event once,
  -- and the residue is the rest of that same event rather than a new one
  -- -- so a Furnace of Rath that already doubled it does not double the
  -- residue again. The covered half's own thread runs first, the
  -- residue's after it, both against whatever prompts they raise in that
  -- order.
  --
  -- An effect the covered half's continuation applies is not recorded for the
  -- residue, so it applies to each half. Right when the halves have different
  -- recipients, each its own event (Pyromancer's Gauntlet's and Torbran's
  -- rulings).
  --
  -- A cover that moved its half nowhere (Harm's Way aimed at the recipient
  -- already being hit) is no split: the halves rejoin at once and continue as
  -- the one event
  -- docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md
  -- makes them, so a flat bonus applies once (CR 614.5). Proved by the
  -- scenarios
  -- harms-way-back-onto-its-recipient-takes-pyromancers-gauntlet-once-*.
  --
  -- Halves that land together LATER, each moved there by its own row, are
  -- joined by settleThreads before their next loop
  -- (Replacement.oneThreadPerRecipient), rather than here, because a later
  -- iteration can still move either half.
  | Just covered <- Replacement.partialCoverage gs allowances candidate event,
    Just (front, rest) <- Replacement.splitDamage covered event = do
      let applied1 = Set.insert (ReplacementCandidate.identity candidate) applied
      stepped <- stepChosen settle batch applied prevented exiledBy shuffling arriving split candidate front
      case stepped of
        Right (appliedFront, prevented1, exiledBy1, shuffling1, arriving1, rewritten)
          | Just whole <- Step.rejoinUnmoved rewritten rest ->
              loop settle asOf batch diverting allowances appliedFront prevented1 exiledBy1 shuffling1 arriving1 split whole
        _ -> do
          (survivor, residue1, prevented1, exiledBy1, shuffling1, arriving1, split1, appliedFront1) <- case stepped of
            Left done -> pure done
            Right (appliedFront, prevented1, exiledBy1, shuffling1, arriving1, rewritten) -> loop settle asOf batch diverting allowances appliedFront prevented1 exiledBy1 shuffling1 arriving1 split rewritten
          (leftover, residue2, prevented2, exiledBy2, shuffling2, arriving2, split2, applied2) <- loop settle asOf batch diverting allowances applied1 prevented1 exiledBy1 shuffling1 arriving1 split1 rest
          let dealt = fmap (\de -> Right (de, Set.delete (ReplacementCandidate.identity candidate) applied2)) (Maybe.maybeToList (leftover >>= Replacement.asDamageEvent))
          pure (survivor, residue1 <> dealt <> residue2, prevented2, exiledBy2, shuffling2, arriving2, split2, if Maybe.isJust survivor then appliedFront1 else applied2)
  -- CR 614.5: Eye for an Eye's two damages are one modified event, so each
  -- thread carries what has applied so far, and what applies later may reach
  -- both. CR 615.7: the batch gets both back, since a shield may be asked to
  -- divide itself over them.
  | ProposedEvent.WouldDealDamage de <- event,
    Just also <- Damage.alsoDealt gs candidate de = do
      Replacement.consume (ReplacementCandidate.identity candidate)
      let applied1 = Set.insert (ReplacementCandidate.identity candidate) applied
      pure (Nothing, [Left (de, applied1), Left (also, applied1)], prevented, exiledBy, shuffling, arriving, split, applied1)
  -- CR 731.3e: a row reaching a merged permanent that is a token only through
  -- its card components moves those, and the rest of the event -- the
  -- permanent and its token components, which is how it still dies (CR 700.4)
  -- -- keeps its destination and goes on through the loop. The row's own
  -- rewrite says where the cards go.
  -- data/scenarios/mutate/cr-731-3e-a-token-topped-merged-permanent-dies-while-leyline-of-the-void-exiles-.json
  -- proves it.
  | Replacement.cardComponentsOnly asOf gs event candidate = do
      stepped <- stepChosen settle batch applied prevented exiledBy shuffling arriving split candidate event
      case stepped of
        Left done -> pure done
        -- A declined "may" leaves the event as it was, and the cards with it.
        Right (applied1, prevented1, exiledBy1, shuffling1, arriving1, rewritten@(ProposedEvent.WouldChangeZone moved _ position _))
          | rewritten /= event ->
              let cards = Map.fromList (fmap (\printing -> (printing, (ZoneChange.to moved, position))) (Step.cardPrintings gs event))
               in loop settle asOf batch diverting allowances applied1 prevented1 exiledBy1 shuffling1 arriving1 (Map.union split cards) event
        Right (applied1, prevented1, exiledBy1, shuffling1, arriving1, rewritten) -> loop settle asOf batch diverting allowances applied1 prevented1 exiledBy1 shuffling1 arriving1 split rewritten
  | otherwise = applyChosen settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split candidate event

-- One iteration of `loop`: apply the chosen candidate to the event and continue
-- with what comes back. Split out so the partial-cover branch above and the
-- ordinary one apply a candidate the same way.
applyChosen :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Maybe Zone.Zone -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> Maybe ObjectId.ObjectId -> Maybe (Maybe Cause.Cause) -> Counters.Arriving -> CommandZone.ComponentSplit -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, [Either Replacement.DamageThread Replacement.DamageThread], Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, Set.Set CandidateId.CandidateId)
applyChosen settle asOf batch diverting allowances applied prevented exiledBy shuffling arriving split candidate event = do
  stepped <- stepChosen settle batch applied prevented exiledBy shuffling arriving split candidate event
  case stepped of
    Left done -> pure done
    Right (applied1, prevented1, exiledBy1, shuffling1, arriving1, rewritten) -> loop settle asOf batch diverting allowances applied1 prevented1 exiledBy1 shuffling1 arriving1 split rewritten

-- The application itself, short of continuing the loop: Left for an outcome that
-- ends this thread, Right for the rewritten event and the accumulators the loop
-- continues it with.
stepChosen :: Settle.Settle -> Set.Set ObjectId.ObjectId -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> Maybe ObjectId.ObjectId -> Maybe (Maybe Cause.Cause) -> Counters.Arriving -> CommandZone.ComponentSplit -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Game.Type.Game (Either (Maybe ProposedEvent.ProposedEvent, [Either Replacement.DamageThread Replacement.DamageThread], Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, CommandZone.ComponentSplit, Set.Set CandidateId.CandidateId) (Set.Set CandidateId.CandidateId, Replacement.Tally, Maybe ObjectId.ObjectId, Maybe (Maybe Cause.Cause), Counters.Arriving, ProposedEvent.ProposedEvent))
stepChosen settle batch applied prevented exiledBy shuffling arriving split candidate event = do
  gs <- State.get
  -- CR 615.12: the chosen effect is a prevention effect and this damage
  -- can't be prevented (Spider-Punk), so it is APPLIED and prevents none
  -- of it. The event comes back undiminished and no shield is written down
  -- -- "existing damage prevention shields won't be reduced by damage
  -- that can't be prevented" -- while the recursive call below still
  -- records it as applied, which is CR 615.12a's "just once" and the
  -- reason this does not spin. What the application still owes is the
  -- rule's middle clause, "any additional effects they have will take
  -- place", which is `applyInertly`'s whole job.
  --
  -- A shield's use count is skipped too, so CR 615.8's "next time" waits for
  -- damage it can prevent. A self-replacement's is spent, in `applyInertly`.
  --
  -- A SEPARATE fold rather than a flag inside `apply`, because CR 615.12 is
  -- a fact about the (effect, event) PAIR and not about any one rewrite:
  -- `apply`'s arms answer "what does this rewrite do", and the rule stops
  -- the rewrite happening at all while leaving its additional effect
  -- standing. CR 614.1a's replacements never come here, so a Furnace of
  -- Rath still doubles unpreventable damage.
  --
  -- CR 615.5's AUTHORED rider is the other half of that middle clause,
  -- and `applyInertly` cannot reach it: the rider rides on the candidate
  -- rather than on the rewrite, and this module cannot run a card's
  -- effects. So the classification is bound here and handed to
  -- `preventionBy` below, which reports a prevention of 0 off the
  -- undiminished event -- enough for Parun.Engine.Damage to queue the
  -- rider, and not enough for CR 615.13's record. Phantom Tiger loses a
  -- +1/+1 counter to damage it could not prevent (Parun.ReplacementSpec).
  --
  -- Asked with what left in the same event (CR 101.4): the scenario
  -- osseous-sticktwister-s-damage-is-not-prevented-beside-a-sacrificed-leyline-of-punishment
  -- proves it.
  let inert = Replacement.inertPrevention (Game.eventBoard gs) candidate event
  -- CR 104.4f: a replacement applied in every cycle of a loop is in it.
  -- The scenario
  -- helm-of-obedience-against-another-players-wheel-of-sun-and-moon-draws-everyone-near-either
  -- proves it.
  State.modify' (Record.involveInRange (Maybe.maybeToList (ReplacementCandidate.controller candidate)))
  outcome <- case inert of
    Just rewrite -> Step.applyInertly candidate rewrite event
    Nothing -> apply settle batch applied prevented candidate event
  -- CR 615.13: read OUTSIDE `apply`, from the event before and after, so
  -- no arm of that fold has to report anything and none can forget to.
  -- What makes it exact rather than a guess is Replacement.prevents: only a
  -- PREVENTION rewrite's shrinkage is prevention, where CR 614.1a's
  -- Scale shrinks an event without preventing a point of it.
  --
  -- CR 615.10's floor is read off the same pair: what the row let through
  -- counts against it for the rest of the batch (Replacement.floorLeft).
  after <- State.get
  let applied1 = Step.spentUnlessCopied gs after candidate event applied
      prevented1 =
        prevented
          <> ( Maybe.maybeToList (Replacement.preventionBy inert candidate event outcome),
               Maybe.maybeToList (Replacement.passageBy candidate event outcome),
               Maybe.maybeToList (Replacement.insteadBy applied1 (Scratch.causing (GameState.scratch gs)) candidate event outcome)
             )
  pure $ case outcome of
    Nothing -> Left (Nothing, [], prevented1, exiledBy, shuffling, arriving, split, applied1)
    -- CR 614.9 / 615.7: damage moved onto another recipient goes back to the
    -- batch, whose division of a shield there must span it (settlesFirst).
    Just rewritten
      | Just moved <- Damage.movedDamage event rewritten ->
          Left (Nothing, [Left (moved, applied1)], prevented1, exiledBy, shuffling, arriving, split, applied1)
    Just rewritten -> Right (applied1, prevented1, Step.exiledByAfter candidate event rewritten exiledBy, Foldable.asum [shuffling, Caused.candidateCause candidate <$ Monad.guard (Step.shufflesAfter candidate)], Step.arrivingAfter gs candidate event rewritten arriving, rewritten)

-- CR 614.6: apply one chosen effect. Nothing means the event does not happen.
--
-- One arm per ReplacementEffect constructor, same shape as `applies`, so a new
-- constructor breaks the build HERE too. A wildcard fallback would defeat that:
-- an author who teaches `applies` a new arm but forgets this one gets a silent
-- no-op replacement. Every arm below either rewrites its paired event or, for a
-- pair `applies` already excludes, falls through to `pure (Just event)` --
-- unreachable in practice, but present so the match stays total per constructor
-- rather than total by wildcard.
--
-- The same discipline applies one level down, to each arm's inner SUM type
-- (DamageRewrite, DestructionRewrite, EntryRewrite, Scaling), never to the
-- pattern RECORDS, which are read for their fields rather than cased. An arm
-- must CASE on the inner sum, not bind it with `_`: `_` is exhaustive
-- UNCONDITIONALLY, so it raises no build failure and no warning when a new
-- constructor is added, silently treating a real rewrite as a no-op.
--
-- CounterR's and TokenR's arms delegate Scaling whole to `scale`, which is where
-- the exhaustive case lives -- a new Scaling constructor breaks `scale`'s build
-- and both arms' transitively, so casing it again inline would not strengthen
-- anything.
--
-- `applied` is CR 614.5's set of rows already applied to this event, which a
-- rewrite performing NEW events of the same class in its place hands on to
-- them, together with the candidate itself. `batchPrevented` is the damage
-- batch's tally so far, which CR 702.64b's ceiling and CR 615.10's floor read.
apply :: Settle.Settle -> Set.Set ObjectId.ObjectId -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
apply settle batch applied batchPrevented candidate event =
  case (ReplacementCandidate.effect candidate, event) of
    (ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR _ toDest revealing _ toPosition optional _ riders), ProposedEvent.WouldChangeZone zc discarded position resolving) -> do
      -- CR 614.1a's "you may ... instead" (Library of Leng): the row's
      -- controller is asked as it applies, DrawRewrite.Dredge's posture below.
      -- Declining leaves the event standing, and `applyChosen` still records the
      -- candidate under CR 614.5. With no controller nobody is asked, and the
      -- row is applied on nobody's behalf.
      exercised <-
        if not optional
          then pure True
          else case ReplacementCandidate.controller candidate of
            Nothing -> pure False
            Just pid -> do
              gs <- State.get
              answer <- Game.choose (Prompt.ChooseRedirect (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate) (ZoneChange.departed zc))
              pure (answer == OptionalDecision.Exercises)
      -- CR 401.2: a row redirecting INTO a library states its end; any other
      -- destination keeps the end the move proposed.
      let settledPosition = if toDest == Zone.Library then toPosition else position
      if not exercised
        then pure (Just event)
        else do
          Replacement.consume (ReplacementCandidate.identity candidate)
          -- CR 701.20a: the card is shown in the zone it is LEAVING, so the id the
          -- reveal names is the departing one rather than the incarnation CR 400.7
          -- mints on arrival. Here because that is where the loop already has it in
          -- hand, and because Nexus of Fate's "reveal Nexus of Fate and shuffle it
          -- into its owner's library instead" reads in that order -- not because
          -- nowhere else could: changeZoneAttaching still holds `oid` before
          -- placeObject, and with no reveal trigger and no row that cancels a zone
          -- change in the pool, the two placements are observationally identical
          -- today. The shuffle half genuinely cannot be here; see resolveZoneChange.
          --
          -- The OWNER shows it, which is who CR 400.3's destination library belongs
          -- to and who holds the card: a redirect naming Filter.IsSource acts on a
          -- card that is nobody's permanent in the hidden zones this fires from, so
          -- Projection.controllerOf would answer the owner anyway, and Wheel of Sun
          -- and Moon's "revealed and put on the bottom of that player's library"
          -- names the enchanted player, whose graveyard the card was headed for --
          -- its owner (CR 400.3) even when it dies under another player's control.
          -- Parun.ZoneChangeSpec's "Wheel of Sun and Moon reroutes only the enchanted
          -- player's cards" reads the reveal off the log; no test drives the stolen
          -- permanent.
          Monad.when revealing $ do
            gs <- State.get
            Foldable.for_ (Game.lookupObject (ZoneChange.departed zc) gs) $ \obj ->
              Reveal.reveal RevealCause.Ordinary (Object.owner obj) (ZoneChange.departed zc)
          -- CR 614.1a / 614.6: "instead exile it and ...", the riders part of
          -- the modified event. QUEUED for DamageRewrite.RunEffects' reason
          -- below, with the moving object bound under
          -- Binding.departedPermanent so "that creature's controller" and
          -- "that creature's power" read it as it last existed (CR 608.2h).
          -- No controller, nobody to perform them; the move stands.
          Foldable.for_ (if Seq.null riders then Nothing else ReplacementCandidate.controller candidate) $ \controller ->
            State.modify' $ \g ->
              g
                { GameState.stored =
                    (GameState.stored g)
                      { StoredEffects.pendingReplacementEffects =
                          StoredEffects.pendingReplacementEffects (GameState.stored g)
                            |> PendingReplacementEffect.MkPendingReplacementEffect
                              { PendingReplacementEffect.effects = riders,
                                PendingReplacementEffect.ifCant = Seq.empty,
                                PendingReplacementEffect.targets =
                                  Map.insert Binding.departedPermanent (Set.singleton (Recipient.ToObject (ZoneChange.departed zc))) (ReplacementCandidate.slots candidate),
                                PendingReplacementEffect.controller = controller,
                                PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                                PendingReplacementEffect.origin = PendingOrigin.ZoneChangeRider,
                                PendingReplacementEffect.replaced = Game.instructionCause g,
                                PendingReplacementEffect.amount = Nothing,
                                PendingReplacementEffect.spent = Step.spentWith candidate applied
                              }
                      }
                }
          pure (Just (ProposedEvent.WouldChangeZone zc {ZoneChange.to = toDest} discarded settledPosition resolving))
    -- Unreachable: `applies` admits ZoneChangeR only against WouldChangeZone.
    (ReplacementEffect.ZoneChangeR {}, _) -> pure (Just event)
    -- CR 707.5 / 614.1c / 614.12a: the entering object's controller chooses a
    -- permanent to copy (becomeCopyAs), and its copiable characteristics are
    -- written to the COPIABLE layer (CR 613.1a), which is what makes CR 707.2
    -- fall out for free: a later Clone of this object copies the written
    -- values with no further machinery.
    --
    -- The class match is on the OUTER tuple, so the INNER `case rewrite of` is
    -- what carries the exhaustiveness obligation -- a wildcard-bound `_` on the
    -- outer pattern would let a new EntryRewrite constructor fall through
    -- silently whenever it happened to pair with WouldEnter.
    (ReplacementEffect.EntryR (EntryR.MkEntryR entryMatching rewrite), ProposedEvent.WouldEnter oid) -> case rewrite of
      EntryRewrite.AsCopy asCopy -> do
        -- Read HERE, at CR 614.12a's moment, so an entry replacement applied
        -- earlier in the same batch is already visible.
        made <- Copy.becomeCopyAs batch candidate asCopy oid
        case made of
          Nothing -> pure (Just event)
          Just (copied, heldCounters) -> do
            State.modify' (Entry.unlinkLostPayments oid)
            -- CR 614.1d, inside the same sentence: Vesuva enters TAPPED as a
            -- copy. On this branch alone -- a declined copy is a Vesuva that
            -- entered untapped, since the printed "may" governs both halves
            -- at once.
            Monad.when (AsCopy.tapped asCopy) (Status.enterTapState TapState.Tapped oid)
            -- CR 707.9e, on this branch alone for the same reason: the
            -- exception is an ADDITIONAL EFFECT rather than a modification of
            -- a characteristic (Altered Ego's "except it enters with X
            -- additional +1/+1 counters on it"), so it is not folded into the
            -- snapshot above but placed on the object -- and it happens only
            -- where a copy was actually made.
            --
            -- Through addEnteringCounters (inside addCopyExceptionCounters),
            -- the WithCounters arm's funnel and for its reasons: CR 122.6's
            -- counters must be on the permanent before it exists on the
            -- battlefield, and CR 614.16 applies inside this entry's own CR
            -- 616.1 loop (Doubling Season). The
            -- amount is read the same way too -- CR 107.3m's announced X
            -- substituted in (Altered Ego announces X on the spell, and CR
            -- 400.7 leaves the permanent none), and evaluated against
            -- boardAsEntering rather than the live battlefield.
            --
            -- CR 707.9e's second sentence first: an earlier copy effect's
            -- exception on this entry no longer happens, this one being
            -- applied after it (Altered Ego copying an uncopied Quicksilver
            -- Gargantuan), so takeBackCopyException lifts its counters off
            -- the pending map before this row's own go on.
            --
            -- Only the clauses that applied: becomeCopyAs judged CR 707.9f's
            -- conditions (Spark Double).
            --
            -- The amount may name the object copied (Binding.copiedObject), as
            -- a clause's condition may: The Mimeoplasm's "the power of the
            -- other card" is its exiled pile less that one.
            Counters.takeBackCopyException oid
            let framing = candidate {ReplacementCandidate.slots = Map.insert Binding.copiedObject (Set.singleton (Recipient.ToObject copied)) (ReplacementCandidate.slots candidate)}
            Foldable.for_ heldCounters $ \withCounters -> do
              gs2 <- State.get
              let viewOf = Projection.viewAsEntering Projection.viewWithLastKnownAnywhere gs2
                  context = Replacement.candidateContext gs2 framing
                  announcedX = Game.announcedXOf oid gs2
              Foldable.for_ (Map.toList (WithCounters.counters withCounters)) $ \(kind, quantity) ->
                case Quantity.evaluate viewOf context (Projection.boardAsEntering gs2) oid (Quantity.substituteAnnouncedX announcedX quantity) of
                  Nothing -> pure () -- unevaluable quantity: no counters, the WithCounters arm's posture
                  Just n -> Counters.addCopyExceptionCounters oid kind (Integer.toNaturalSaturating n)
            -- CR 607.5, once this ability has read its own pile above.
            Monad.when (AsCopy.recipient asCopy == CopyRecipient.ThisObject) $
              State.modify' (Entry.unlinkEntryExiles oid)
            -- CR 107.3j over CR 107.3m: every ability the copy supplied defines
            -- no X, so the announced X stops here, once the exception above has
            -- read it (Altered Ego's ruling). A later copy effect's exception
            -- reads 0 too, its ability copied. Only on THIS object: a copy onto
            -- the host leaves the entering Aura's own abilities. data/scenarios/copy's
            -- cr-107-3j pair proves it.
            Monad.when (AsCopy.recipient asCopy == CopyRecipient.ThisObject) $
              State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.announcedX = Nothing}) oid (GameState.objects g)})
            pure (Just event)
      -- CR 614.1c / 208.2b: Primal Plasma's choice of which printed
      -- power/toughness-and-keywords option to become. Written into the COPIABLE
      -- snapshot (applyEntryOption), which is what makes CR 616.2 fall out for
      -- free: a Clone that copies Primal Plasma also copies this ability (CR
      -- 707.5), and the loop's next iteration finds it newly applicable.
      EntryRewrite.ChoiceOf options -> do
        Choice.chooseEntryOptionAs candidate options oid
        pure (Just event)
      -- CR 614.1c decided by CR 705.2's first sentence: Molten Sentry's "as this
      -- creature enters, flip a coin", whose face picks between the same two
      -- shapes ChoiceOf offers a player. Written into the COPIABLE snapshot
      -- (applyEntryOption), ChoiceOf's road and for its reason.
      --
      -- `flipOneCoin` below, never Game.ask directly, and NO Prompt.CallCoin: "no
      -- player wins or loses a coin flip for this kind of effect", so there is no
      -- call to make and nothing for a CR 724 controller to usurp. Proved by
      -- Parun.ReplacementSpec's "CR 705.2 nobody wins Molten Sentry's flip, so its
      -- heads face mints no Treasure", on a board holding a Tavern Scoundrel that
      -- would mint two Treasures off a won one.
      --
      -- ALWAYS ASKED, where ChoiceOf elides a one-option prompt: a flip is not a
      -- choice, so nothing about it is indistinguishable, and a card whose two
      -- faces named the same shape would still have flipped a coin (which
      -- Parun.Types.EntryFlip's two required faces keep separate anyway).
      --
      -- `flipOneCoin` records the flip as a CR 705.1 event with no outcome, which
      -- is what keeps CR 705.2's first sentence honest against
      -- TriggerCondition.FlipsCoin, which matches it under neither outcome -- see Parun.Types.CoinFlipped. CR
      -- 705.3's second clause is the exception the rule itself names: an effect
      -- may state that a player WINS this flip, and Edgar, King of Figaro's
      -- ruling says such an ability reaches even a flip that would ordinarily
      -- have no winner. That is the only road to a winner here.
      --
      -- The FLIPPER is read before the flip rather than after the option is
      -- applied, which is what lets rule 705.3 be asked about the right seat.
      -- The seatless case is unreachable and defensive, ChoiceOf's position: the
      -- object is materialized on the battlefield before this loop runs, so
      -- controllerOf falls back to its owner.
      EntryRewrite.ChoiceByCoinFlip entryFlip -> do
        before <- State.get
        let flipper = Projection.controllerOf oid before
        statements <- Coin.statementsFor flipper
        -- Pokey, the Scallywagg's roll instead (CR 614.6) and Goblin Bookie's
        -- reflip window (CR 705.1) through the road's Settle.Settle. The scenarios
        -- coin/cr-614-6-pokey-rolls-a-d20-for-molten-sentry-s-entry-flip and
        -- coin/cr-705-1-goblin-bookie-reflips-molten-sentry-s-entry-flip are the
        -- proof. A roll a modifier carries past 20 picks neither shape: Pokey's
        -- ruling (2024-11-08), the instruction "doesn't see heads nor tails".
        face <- flipOneCoin settle flipper statements
        let picked = flip fmap face $ \landed -> case landed of
              CoinFace.Heads -> EntryFlip.heads entryFlip
              CoinFace.Tails -> EntryFlip.tails entryFlip
        -- CR 614.3, ChoiceOf's call verbatim. UNPROVEN by any board: `consume`
        -- is a no-op for a permanent's own static ability (CandidateId
        -- OfPermanent), and Molten Sentry's row is one, so only a FLOATING row of
        -- this shape could observe the call. It is here because rule 614.3 is
        -- what governs such a row, not because a test holds it in place.
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ picked (State.modify' . Replacement.applyEntryOption (ReplacementCandidate.source candidate) oid)
        pure (Just event)
      -- CR 614.1c: Painter's Servant's, Convincing Mirage's and Pillar of
      -- Origins' as-enters choices, and Callous Oppressor's opponent's,
      -- through chooseQuality.
      EntryRewrite.ChooseQuality chooser quality -> do
        Choice.chooseQualityAs candidate chooser quality oid
        pure (Just event)
      -- CR 614.1c: Stuffy Doll's and Booby Trap's as-enters player choice. The
      -- arm above asks unconditionally because rules 105.1, 305.6 and 205.3m fix
      -- its offers; this one asks the BOARD who in the relation is available, so
      -- it can be elided in the one case those never reach -- an offer of one
      -- member, where nothing is left to decide (CR 102.2's lone opponent).
      --
      -- Written to ObjectChoices.players, NOT to the copiable snapshot -- see
      -- EntryRewrite.ChoosePlayer.
      EntryRewrite.ChoosePlayer ordinal relation secret -> do
        Choice.choosePlayerAs candidate ordinal relation secret oid
        pure (Just event)
      -- CR 614.1c with CR 201.4: Null Chamber's as-enters name choices. Unlike
      -- the two arms above, this one has to settle WHO is asked before it can
      -- ask anything: the card names its controller and one opponent, and CR
      -- 101.4 puts their two simultaneous choices in APNAP order.
      --
      -- Written to ObjectChoices.names, NOT to the copiable snapshot -- see
      -- EntryRewrite.ChooseCardNames.
      EntryRewrite.ChooseCardNames restriction -> do
        gs <- State.get
        picked <- case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for ChoiceOf's reason: the object is
          -- materialized on the battlefield before this loop runs, so
          -- controllerOf falls back to its owner. Names NOTHING rather than
          -- conjuring a name, which the two arms above cannot do -- their
          -- fallbacks pick from a fixed five, and CR 201.4's offer is every card
          -- in the Oracle card reference.
          Nothing -> pure Map.empty
          Just controller -> do
            -- CR 801.5a / 801.5c's offer of opponents, asked through
            -- Players.chooseOne. No opponent left (CR 104.2a) asks nobody and
            -- adds no second name.
            opponent <- Players.chooseOne controller oid Nothing (Players.chooserOffer controller gs PlayerRelation.Opponent)
            -- CR 101.4: the active player chooses first, then the rest in turn
            -- order. Both names are chosen as one event, so the order is the
            -- rule's and not the card's reading order.
            -- The later chooser is told the earlier one's name (CR 101.4b).
            let choosers = filter (\pid -> pid == controller || Just pid == opponent) (Game.apnapOrder gs)
                ask made pid = do
                  name <- Game.choose (Prompt.ChooseCardName (Decide.deciderFor pid gs) pid oid restriction made) >>= Game.lookUpChosenName
                  pure (made |> (pid, name))
            fmap (Map.fromList . fmap (fmap Set.singleton) . Foldable.toList) (Foldable.foldlM ask Seq.empty choosers)
        Replacement.consume (ReplacementCandidate.identity candidate)
        State.modify' $ \g -> Game.recordChoice Chosen.Names (Game.acquisitionOf oid g) (const (Just picked)) oid g
        pure (Just event)
      -- CR 306.5b via CR 614.1c: this permanent enters with N counters. Every
      -- kind in ONE application, consuming the candidate once, because the row
      -- carries a map of kinds -- Agent's Toolkit's "+1/+1 counter, a flying
      -- counter, a deathtouch counter, and a shield counter" (#2314). CR 614.5
      -- gives a scaling replacement one opportunity over the whole entry, so a
      -- kind per row would put an ordering in CR 616.1's pool that the card's own
      -- sentence does not have; Parun.ReplacementSpec's Agent's Toolkit case reads
      -- that off a board where the two orders disagree.
      --
      -- Consumed unconditionally: CR 614.5 is about the row having applied, and a
      -- row whose amount would not evaluate has still applied. Consuming only on
      -- the evaluable branch loops.
      --
      -- placeEntryCounters is the funnel, shared with the EntersWith arm below,
      -- whose sentence prints a counter half beside its grants.
      EntryRewrite.WithCounters (WithCounters.MkWithCounters counters) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Counters.placeEntryCounters candidate oid counters
        pure (Just event)
      -- CR 614.1c: "enters with your choice of ..." (Boot Nipper, Grimdancer).
      -- The controller picks the kinds one at a time, each pick leaving the
      -- pool before the next, as the permanent enters, so a copy entering makes
      -- its own choice. The arm above's funnel places the chosen kinds. A kind
      -- the permanent can't have put on it is not offered (CR 614.17d), proved by
      -- the scenario
      -- counter-restriction/cr-614-17d-tizerus-charger-escaping-under-blightbeetle-takes-flying-unasked.
      EntryRewrite.ChoiceOfCounters (ChoiceOfCounters.MkChoiceOfCounters (WithCounters.MkWithCounters pool) count) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Foldable.for_ (Projection.controllerOf oid gs) $ \controller -> do
          let pick n offered = case n of
                0 -> pure []
                _ ->
                  Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.EnteringWith oid)) controller offered
                    >>= maybe (pure []) (\kind -> (kind :) <$> pick (n - 1 :: Natural.Type.Natural) (filter (/= kind) offered))
          chosen <- pick count (filter (Counters.takes gs oid) (Map.keys pool))
          Counters.placeEntryCounters candidate oid (Map.restrictKeys pool (Set.fromList chosen))
        pure (Just event)
      -- CR 614.1c: "for each kind of counter on [this], [that] enters with a
      -- counter of that kind" (Blue, Loyal Raptor). One application, for the
      -- WithCounters arm's reason; the kinds are read as the row applies.
      EntryRewrite.WithCounterOfEachKind among -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Foldable.for_ (Replacement.kindsAmong (Replacement.enteringViewOf gs) gs candidate among) $ \kind ->
          Counters.addEnteringCounters Nothing oid kind 1
        pure (Just event)
      -- CR 614.1c: "[This permanent] enters with [counters] ... and with
      -- [keywords]" -- Voidpouncer's whole sentence, counters and keyword
      -- together.
      --
      -- ONE row and one candidate, because CR 616.1 counts replacement EFFECTS
      -- and the sentence is one: written as two rows the entry asked its
      -- controller for an order the rules never ask for, and put a second
      -- question in front of a genuine one where a scaling row shared the pool
      -- (see #3288). The counters take the WithCounters arm's funnel, called from
      -- here, so CR 614.5 gives a scaler one opportunity across both halves.
      --
      -- The keywords are granted as a STORED continuous effect (CR 611.2), riot's
      -- landing and every word of its argument: the clause says the permanent has
      -- the keyword and names no end, which is CR 611.2a's rest-of-the-game
      -- duration, and a stored effect is what puts the grant in CR 613.1f's layer
      -- 6 with a timestamp for Humility to be ordered against. Its source is the
      -- entering permanent itself (CR 113.7).
      --
      -- NOT a write into the copiable snapshot, which is what tells this arm from
      -- ChoiceOf's: CR 707.2 copies an "as . . . enters" ability's values only
      -- where it SETS POWER AND TOUGHNESS, and this clause sets neither, so a
      -- token copy of the entered Squadron has no flying. Parun.ReplacementSpec's
      -- "CR 707.2 a token copy of the kicked Squadron has neither the flying nor
      -- the counters" is the half that proves it.
      --
      -- A quoted ability (Degavolver's "Pay 3 life: Regenerate this creature.")
      -- lands the same way, as a GainAbility beside the GainKeywords, and a
      -- creature type (Master Biomancer's "as a Mutant in addition to its other
      -- types") as a layer-4 CreatureSubtype InAddition (CR 613.1d, 205.1b).
      -- Stored before the entry finishes, so the permanent is a Mutant as it
      -- enters (CR 614.1c) and an enters trigger's filter sees it.
      --
      -- ONE timestamp for the whole set, taken once: CR 613.7a gives a static
      -- ability's continuous effect the timestamp of the object it is on, and
      -- Cetavolver's "with first strike and trample" is one clause, so its two
      -- keywords cannot be ordered against each other.
      --
      -- No prompt, and none is owed: the clause offers nothing to choose.
      EntryRewrite.EntersWith entersWith -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ (EntersWith.counters entersWith) $ \withCounters ->
          Counters.placeEntryCounters candidate oid (WithCounters.counters withCounters)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the reason riot's arm gives below: the
          -- object is materialized on the battlefield before this loop runs, so
          -- controllerOf falls back to its owner.
          Nothing -> pure (Just event)
          Just controller -> do
            State.modify' $ \gs2 ->
              -- Armed through Parun.Engine.Expiry rather than naming Expiry.Never,
              -- riot's posture: Indefinite always arms, so the Nothing branch is
              -- unreachable and is written out only because arm is total over
              -- Duration. No bindings -- CR 614.1c's rewrite is a replacement's,
              -- not a resolution's, so its duration can name no slot.
              case Expiry.arm Nothing Map.empty controller oid Duration.Indefinite gs2 of
                Nothing -> gs2
                Just expiry ->
                  let (ts, gs3) = Game.freshTimestamp gs2
                      effectFor modification =
                        ContinuousEffect.MkContinuousEffect
                          { ContinuousEffect.source = oid,
                            ContinuousEffect.timestamp = ts,
                            ContinuousEffect.expiry = expiry,
                            ContinuousEffect.modification = modification,
                            -- CR 611.2c: a fixed set of one, settled here -- the
                            -- permanent that entered.
                            ContinuousEffect.textBoxes = Nothing,
                            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
                          }
                      grants =
                        fmap Modification.GainKeyword (Set.toList (EntersWith.keywords entersWith))
                          <> fmap Modification.GainAbility (Foldable.toList (EntersWith.abilities entersWith))
                          <> fmap (Modification.CreatureSubtype ChangeMode.InAddition) (Set.toList (EntersWith.creatureTypes entersWith))
                   in gs3 {GameState.stored = (GameState.stored gs3) {StoredEffects.continuousEffects = fmap effectFor grants <> StoredEffects.continuousEffects (GameState.stored gs3)}}
            pure (Just event)
      -- CR 616.1b / 110.2: Gather Specimens. The entering object's CR 110.2
      -- DEFAULT controller becomes CR 109.5's "you" -- the candidate's
      -- controller, baked when the row was installed -- and that is a permanent
      -- change: the card's "this turn" bounds how long the REPLACEMENT is around
      -- to catch entries, never how long the creature stays yours.
      --
      -- Written to the object rather than to the surviving ProposedEvent, which
      -- is why WouldEnter still carries only an ObjectId. This engine
      -- materializes the entering permanent BEFORE running the entry loop (see
      -- runEntry, and CR 614.12), so the would-be controller is exactly
      -- Projection.controllerOf on the live board. That is also what makes CR
      -- 616.2 fall out: the loop's next iteration re-matches against a board
      -- where the control has already changed, which a value parked on the event
      -- would not show it. All five arms above land on the object for the same
      -- reason.
      --
      -- CR 616.1b's own choice -- which of several control-modifying effects
      -- to apply -- is `choose`'s, one level up.
      --
      -- No roster check on `you`, and none is owed: CR 800.4a's second clause
      -- ends a floating control-on-entry row the moment its controller leaves
      -- (Departure.givesControlOnEntryTo), so no row that reaches here can name a
      -- departed player. Parun.ReplacementSpec's "CR 800.4a a control-on-entry row
      -- ends when its controller leaves the game" is what proves it.
      --
      -- Captive Audience's "an opponent of your choice" is the same write with
      -- the recipient chosen from the relation, through Players.chooseOne as
      -- ChoosePlayer's arm asks: `you` choose, and an offer of one member asks
      -- nothing, which is what keeps Gather Specimens' You unprompted.
      -- data/scenarios' captive-audience-enters-under-the-control-of-the-chosen-opponent
      -- proves it.
      EntryRewrite.UnderControlOf relation -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        case ReplacementCandidate.controller candidate of
          -- CR 109.5 has no answer: a permanent-sourced instance whose source
          -- has left the board. Defensive, with no producer today, and it leaves
          -- the entry alone rather than guessing at a player.
          Nothing -> pure (Just event)
          Just you -> do
            gs <- State.get
            recipient <- Players.chooseOne you oid Nothing (Players.offer you gs relation)
            -- Nobody in the relation is a board CR 104.2a has already ended,
            -- and leaves the entry alone, as the arm above does.
            Foldable.for_ recipient $ \player ->
              State.modify' $ \g ->
                let claim obj = obj {Object.enteredUnder = Just player}
                 in g {GameState.objects = Map.adjust claim oid (GameState.objects g)}
            pure (Just event)
      -- CR 614.1c: Shimatsu the Bloodcloaked. "As this creature enters, sacrifice
      -- any number of permanents. This creature enters with that many +1/+1
      -- counters on it." -- one rewrite, because the count the second sentence
      -- uses is the answer to the first.
      --
      -- Wood Elemental is the same rewrite reading its count somewhere else: "As
      -- this creature enters, sacrifice any number of untapped Forests. Wood
      -- Elemental's power and toughness are each equal to the number of Forests
      -- sacrificed as it entered." No counters, so `kind` is Nothing and the
      -- sacrificed permanents are left for the card's characteristic-defining
      -- ability (CR 208.2a) to count out of Binding.sacrificedAsEntered.
      --
      -- An entry arm that PERFORMS a game action rather than stamping a value --
      -- the amplify and exile arms below are the others -- which is why this
      -- module and not Parun.Engine.Replacement holds
      -- `apply`: the sacrifice is `Action.sacrifice`, CR 701.21a's one funnel, and
      -- the counters go through addEnteringCounters into the pending map, so CR
      -- 614.16 applies to them in this same loop. Both are the ordinary doors, so
      -- Rest in Peace redirects a sacrificed permanent and Doubling Season sees
      -- these counters as it sees riot's, with nothing written here to make
      -- either happen.
      --
      -- THE ENTERING OBJECT IS NOT A CANDIDATE, nor is a permanent entering
      -- beside it. CR 614.13a states it outright -- "you can't choose the object
      -- that will become that permanent or any other object entering the
      -- battlefield at the same time as that object" -- and that rule reaches
      -- this arm and not the copy arm beside it, because a sacrificed permanent
      -- CHANGES ZONES and a copy target does not (see applyReplacementsIn). This
      -- engine materializes the entering object before running the entry loop
      -- (see runEntry), so `sacrifice` would otherwise happily take it: the
      -- exclusion has to be written, not inherited.
      --
      -- CR 614.12b's COMBINED BUDGET across permanents entering simultaneously
      -- needs no check of its own, and this is where that falls out. The choice
      -- is paid for here, inside the entry loop, before the next member of the
      -- batch runs its own (createTokens' traverse_ over runEntry); the offer above
      -- is re-derived from the live board; so what an earlier choice spent is
      -- not there for a later one to choose again, which is CR 614.13a's object
      -- "leaving any zone at the same time". No joint
      -- answer the rule allows is lost either -- the player answers each prompt
      -- as it comes, so any partition of the supply among the batch is reachable
      -- in this fixed order, and the rule only ever FORBIDS choices. An earlier
      -- "each" member (EntryExtent.EveryMatching) takes its share unasked,
      -- so there the order is the choice, and Event.orderEntries asks it
      -- (Replacement.entryAccess).
      --
      -- Kicked Rite of Replication on a Wood Elemental proves it
      -- (Parun.ReplacementSpec, "One budget for simultaneous entry costs"): five
      -- token copies, one supply of three Forests. `many` counts what was
      -- CHOSEN, so paying any later than this leaves five 3/3s instead of one.
      --
      -- That argument covers the costs no earlier choice can leave unpayable:
      -- this one is "any number" or "each", OrTapped's life may be declined, and the exile
      -- (EntryRewrite.ExileFromGraveyard) does as much as it can (CR 101.3) except
      -- where it carries `orGraveyard`, whose count is an X that CR 107.3m makes 0
      -- for every member of a batch (that arm says why).
      -- EntryRewrite.PayToEnter's fixed sacrifice can be starved, so THIS
      -- answer is judged against the fixed costs of the members still to come
      -- (Entry.pendingPayable, the PayToEnter arm's check). Judged,
      -- not narrowed: the legal answers are a family of subsets no one candidate
      -- list describes, so an illegal answer is asked again, and a repeated one
      -- degrades to the empty set -- always legal, since taking less never
      -- starves a later member. Combat.attemptBlockDeclaration's rejected-set
      -- loop is the same shape. Parun.ReplacementSpec's Storm the Festival case
      -- proves it.
      EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents criterion kind each act extent size) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the arms above's reason: the object is
          -- materialized on the battlefield before this loop runs, so
          -- controllerOf falls back to its owner. Sacrifices nothing rather than
          -- guessing at a player, and so places no counters and records no count.
          Nothing -> pure (Just event)
          Just controller -> do
            -- The offer narrows the WHOLE battlefield by a Filter, so it is also
            -- where CR 614.12's other half bites: a bystander is judged without
            -- the static abilities of the batch or of the entering permanent
            -- itself (Replacement.sacrificeCandidatesOnEntry): channels 3 and 4
            -- of applyReplacementsIn's note.
            let entering oid2 = oid2 == oid || Set.member oid2 batch
                -- CR 614.12a: read before the choice, so what a removal takes is
                -- what was there when it was offered. countersOnEntry's board
                -- already leaves out the entering permanents.
                carried = Replacement.countersOnEntry controller oid criterion gs
                (purpose, offered) = case act of
                  EntryAct.Sacrifice _ -> (AnyNumberOf.ToSacrifice, Replacement.sacrificeCandidatesOnEntry controller oid criterion gs)
                  EntryAct.RemoveCounters -> (AnyNumberOf.Permanents, Map.keys carried)
                -- CR 614.12b: the members still to come, the PayToEnter
                -- arm's reading. An answer is legal when their costs stay
                -- jointly payable on the board it leaves, or were not payable to
                -- begin with -- then the answer causes nothing. A removal spends
                -- no permanent, but can end what made one able to pay (CR
                -- 611.2b).
                stillEntering oid2 = entering oid2 || Map.member oid2 (Scratch.enteringSubjects (GameState.scratch gs))
                payable = Entry.pendingPayable stillEntering controller
                left chosen = case act of
                  EntryAct.Sacrifice _ -> Entry.withoutPermanents chosen gs
                  EntryAct.RemoveCounters -> Entry.withoutCounters (Map.restrictKeys carried chosen) gs
                legal chosen = payable (left chosen) || not (payable gs)
                decider = Decide.deciderFor controller gs
                ask rejected = do
                  answer <- Game.choose (Prompt.ChooseAnyNumber decider controller oid purpose offered Nothing Seq.empty)
                  -- FILTERED, NOT TRUSTED (#222): an answer naming a permanent
                  -- that was never offered would otherwise sacrifice it and pay
                  -- for a counter with it.
                  let filtered = Set.intersection answer (Set.fromList offered)
                  if legal filtered
                    then pure filtered
                    else
                      if Set.member filtered rejected
                        then pure Set.empty
                        else ask (Set.insert filtered rejected)
            chosen <- case extent of
              -- Where the rules leave nothing to ask, don't prompt: with no
              -- candidate the empty set is the only answer. ONE candidate is
              -- still asked, unlike Prompt.ChooseSacrifices' elision -- "any
              -- number" leaves two distinguishable answers there.
              EntryExtent.AnyNumber ->
                if Foldable.null offered
                  then pure Set.empty
                  else ask Set.empty
              -- CR 614.1a: "each other permanent named ..." chooses nothing, so
              -- every offered permanent goes and no later member's fixed cost
              -- is consulted, the player having ordered the batch instead
              -- (Event.orderEntries); the batch stays out of `offered`, not yet
              -- being on the battlefield (CR 614.12).
              -- data/scenarios/replacement/sheltered-valley-sacrifices-each-other-sheltered-valley-you-control.json
              -- proves the sacrifice.
              EntryExtent.EveryMatching -> pure (Set.fromList offered)
            many <- case act of
              EntryAct.Sacrifice cause -> do
                -- ONE batch (CR 608.2f): "sacrifice any number of permanents" is one
                -- action on several objects, so every member's CR 616.1 loop reads the
                -- board the batch began on. Parun.EventSpec's Shimatsu case is the
                -- proof -- Rest in Peace among the chosen still exiles what follows it.
                -- The row's cause rides on each sacrifice's event, CR 702.82b's
                -- "devoured" being a fact about the sacrifice and not the permanent.
                --
                -- CR 614.1c / 609.1: the sacrifice is the effect of the entering
                -- permanent's own ability, its controller's (candidateCause), never
                -- the spell that put it there -- so Tamiyo, Collector of Tales
                -- stops none of it. See
                -- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
                Caused.causedBy (Caused.candidateCause candidate) (Monad.void (sacrificeIn settle cause Nothing (fmap ((,) controller) (Set.toAscList chosen))))
                -- Recorded on the entering permanent BEFORE the counters, and
                -- unconditionally, so a card that reads the sacrifice rather than
                -- spending it on counters has it (Wood Elemental).
                --
                -- Every row ADDS its sacrificed permanents to
                -- Binding.sacrificedAsEntered, devour's included: "Forests
                -- sacrificed as it entered" names no ability (CR 614.1c, 702.82a).
                -- data/scenarios/planechase/wood-elemental-under-jund-counts-a-devoured-forest.json
                -- proves it. A devour row also ADDS them to Binding.devoured: CR
                -- 702.82b's "it devoured" is every creature sacrificed to any of its
                -- devour abilities (Jund's ruling), so a second instance must not
                -- overwrite the first.
                -- data/scenarios/planechase/marrow-chomper-under-jund-gains-life-for-both-devours.json
                -- proves the union.
                let adding slot bindings = Map.insert slot (Binding.toObjects (Foldable.fold (Binding.objectsOf slot bindings) <> Seq.fromList (Set.toAscList chosen))) bindings
                    sacrificed = adding Binding.sacrificedAsEntered
                    devoured = case cause of
                      SacrificeCause.Devour -> adding Binding.devoured
                      SacrificeCause.Ordinary -> id
                    note obj = obj {Object.bindings = devoured (sacrificed (Object.bindings obj))}
                State.modify' $ \gs2 -> gs2 {GameState.objects = Map.adjust note oid (GameState.objects gs2)}
                -- "That many": the permanents CHOSEN, which is also the permanents
                -- sacrificed -- every member was on the battlefield under this
                -- player's control when it was offered, and nothing between there and
                -- here moves one.
                pure (Natural.length chosen)
              -- "The number of counters removed this way" (Sin, Unending
              -- Cataclysm): every kind counts (CR 122.1), and nothing is
              -- sacrificed to record.
              EntryAct.RemoveCounters -> do
                let taken = Map.restrictKeys carried chosen
                Foldable.for_ (Map.toList taken) $ \(permanent, kinds) ->
                  Foldable.for_ (Map.toList kinds) (uncurry (Counters.removeCounters (Just controller) permanent))
                pure (Foldable.sum (fmap Foldable.sum taken))
            State.modify' Entry.endLapsed
            -- CR 702.82a's "N +1/+1 counters ... for each creature sacrificed this
            -- way": the multiplier scales the COUNTERS, never the recorded count,
            -- which rule 702.82b keeps as the number of permanents. Shimatsu the
            -- Bloodcloaked's "that many" is this with `each` at 1.
            --
            -- Evaluated HERE rather than where the row was read: rule 702.82b's
            -- restated N is this instance's own count (Thromok the Insatiable),
            -- bound as Binding.devouredThisWay in the context alone, so another
            -- instance's sacrifices never reach it.
            -- The board is Projection.boardAsEntering and the view
            -- Projection.viewAsEntering's, placeEntryCounters' pair. An
            -- unevaluable multiplier places nothing, the WithCounters arm's
            -- posture.
            gs3 <- State.get
            let viewOf = Projection.viewAsEntering Projection.viewWithLastKnownAnywhere gs3
                framed = Replacement.candidateContext gs3 candidate
                sacrificed = case act of
                  EntryAct.Sacrifice _ -> chosen
                  EntryAct.RemoveCounters -> Set.empty
                context =
                  framed
                    { Filter.boundAmounts = Map.insert Binding.devouredThisWay (toInteger many) (Filter.boundAmounts framed),
                      Filter.slotObjects = Map.insert Binding.sacrificedPermanent sacrificed (Filter.slotObjects framed)
                    }
                number = Quantity.determine viewOf context (Projection.boardAsEntering gs3) oid
                scale = maybe 0 Integer.toNaturalSaturating (Quantity.evaluate viewOf context (Projection.boardAsEntering gs3) oid each)
            Foldable.traverse_ (\k -> Counters.addEnteringCounters Nothing oid k (scale * many)) kind
            -- CR 613.2a / 707.2: Dracoplasm's totals, taken once and written into
            -- the copiable values, ChoiceOf's road (applyEntryOption). Of this
            -- row's sacrifices alone, each read by CR 608.2h's last known
            -- information.
            -- data/scenarios/dracoplasm-keeps-its-size-when-merfolk-trickster-takes-its-abilities.json,
            -- a-creature-cytoshaped-into-dracoplasm-has-the-size-it-entered-with.json
            -- and planechase/dracoplasm-under-jund-totals-only-what-its-own-ability-sacrificed.json
            -- prove it.
            Foldable.for_ size $ \pt ->
              State.modify' (Replacement.applyEntryOption (ReplacementCandidate.source candidate) oid (EntryOption.MkEntryOption {EntryOption.power = number (CharacteristicPT.power pt), EntryOption.toughness = number (CharacteristicPT.toughness pt), EntryOption.keywords = Set.empty, EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty}))
            pure (Just event)
      -- CR 614.1a / 614.12: "if this land would enter, sacrifice a Forest
      -- instead. If you do, put this land onto the battlefield. If you don't, put
      -- it into its owner's graveyard" (Heart of Yavimaya), or "you may discard a
      -- land card instead" (Mox Diamond). Answering Nothing is the "if you
      -- don't": runEntry's callers unmake the entry.
      --
      -- The sacrifice is MANDATORY and FIXED, which is what makes it the one
      -- entry cost CR 614.12b's check has work to do for. Every other spending
      -- arm is optional or "any number", so paying each inside the loop in turn
      -- loses no answer the rule allows (the ActOnPermanents arm's argument);
      -- this one can be starved by an earlier member's choice. So the offer is
      -- narrowed to the sets that leave every member still to come able to pay
      -- its own (Entry.pendingPayable) -- the members already moved have
      -- paid, and the ones not yet moved are read off Scratch.enteringPending.
      -- Where no set does, the rule forbids every answer; it says nothing more,
      -- and the whole offer stands. A token batch's siblings are materialized
      -- together and not read: copies of one card carrying this row (Astral
      -- Dragon's of Heart of Yavimaya) make one demand, so no choice for one
      -- starves another that a different choice would have left able to pay.
      --
      -- CR 118.3: too few candidates is no payment at all, not a partial one.
      -- CR 614.13a: the object entering and its siblings are not candidates, the
      -- ActOnPermanents arm's exclusion.
      --
      -- Parun.ReplacementSpec's "Fixed entry costs across a batch (CR 614.12b)"
      -- proves the narrowing, over Heart of Yavimaya with Lake of the Dead and
      -- with Lotus Vale.
      EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter n criterion by) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the arms above's reason. Enters rather
          -- than guessing whose permanents "a Forest" means.
          Nothing -> pure (Just event)
          Just controller -> case by of
            PayToEnterBy.Sacrificing -> do
              let entering oid2 = oid2 == oid || Set.member oid2 batch || Map.member oid2 (Scratch.enteringSubjects (GameState.scratch gs))
                  own = Replacement.sacrificeCandidatesOnEntry controller oid criterion gs
                  sets = Replacement.subsetsOf n own
                  joint = filter (\chosen -> Entry.pendingPayable entering controller (Entry.withoutPermanents (Set.fromList chosen) gs)) sets
                  allowed = if Foldable.null joint then sets else joint
              case allowed of
                [] -> pure Nothing
                forced : _ -> do
                  let offered = Set.toAscList (Set.fromList (Foldable.concat allowed))
                  chosen <-
                    -- Where the rules leave nothing to ask, don't prompt: one
                    -- allowed set is the whole offer.
                    if Foldable.length allowed == 1
                      then pure forced
                      else do
                        answer <- Game.choose (Prompt.ChooseSacrifices (Decide.deciderFor controller gs) controller oid offered n Seq.empty)
                        -- FILTERED, NOT TRUSTED (#222): an answer outside the
                        -- allowed sets would starve a later member or overpay.
                        pure (Maybe.fromMaybe forced (Foldable.find (\set -> Set.fromList set == answer) allowed))
                  -- CR 614.1a / 609.1: the row's own effect (candidateCause), the
                  -- ActOnPermanents arm's reading.
                  Caused.causedBy (Caused.candidateCause candidate) (sacrificeAll settle (fmap ((,) controller) chosen))
                  State.modify' Entry.endLapsed
                  pure (Just event)
            -- "You may": declining is legal with a land card in hand, so a
            -- candidate is always asked, and with none nothing is. The hand is
            -- Replacement.revealableFromHand's, read at CR 614.12a's moment, and
            -- CoEntering.Unrevealable is CR 614.13a's exclusion of a card entering
            -- at the same time. Optional, so CR 614.12b's forward check has
            -- nothing to guard (Replacement.entryCostOf).
            --
            -- CR 614.1 / 609.1: a replacement effect is an effect, so the discard
            -- is DiscardCause.ByEffect, the row's own (candidateCause) -- not
            -- Library of Leng's excluded cost (CR 118). CR 701.9c: a card
            -- discarded but moved elsewhere was still discarded, so any arrival
            -- pays. An answer short of the count is no "if you do".
            --
            -- The mox-diamond-* scenarios prove the discard, the decline and the
            -- empty hand.
            PayToEnterBy.MayDiscarding -> do
              let offered = Replacement.revealableFromHand CoEntering.Unrevealable controller oid criterion gs
              chosen <-
                if Natural.length offered < n
                  then pure []
                  else Game.chooseUpTo (flip Set.member) (Just n) offered (Prompt.ChooseAnyNumber (Decide.deciderFor controller gs) controller oid AnyNumberOf.ToDiscard offered (Just n) Seq.empty)
              if Natural.length chosen /= n
                then pure Nothing
                else do
                  moved <- Caused.causedBy (Caused.candidateCause candidate) (traverse (discardReturning settle DiscardCause.ByEffect Nothing controller) chosen)
                  pure (if Foldable.any Seq.null moved then Nothing else Just event)
      -- CR 614.1c / 702.38a: amplify N (Feral Throwback), and Arsenal Thresher's
      -- "you may reveal any number of other artifact cards from your hand. This
      -- creature enters with a +1/+1 counter on it for each card revealed this
      -- way."
      --
      -- The ActOnPermanents arm above one zone over, and the difference is
      -- that revealing SPENDS nothing (CR 701.20b): no card moves, so CR 614.12b's
      -- combined budget across a batch has nothing to divide and the same card may
      -- be revealed again by the next member of the batch, which is the rules
      -- answer rather than an omission.
      --
      -- WHICH CARDS is Replacement.revealableFromHand, read HERE at CR 614.12a's
      -- moment for OrTapped's reveal reason: an entry replacement applied before
      -- this one can have moved a card (CR 614.13). Whether a card entering
      -- beside this one may be shown is the row's `coEntering`: amplify's may
      -- not (CR 702.38a), Arsenal Thresher's may; the helper says how.
      --
      -- AMPLIFY'S CREATURE TYPES are the ENTERING object's own, off its CR 613
      -- projection (Projection.withCharacteristicsOf) rather than off the
      -- printed face, which is what rule 702.38a's "with it" asks for. Not
      -- proven on a board: no test here enters a copy of an amplify creature or
      -- one a continuous effect retyped, so this is the right door rather than
      -- a demonstrated behaviour.
      --
      -- Through `reveal`, CR 701.20a's own funnel, so every shown card reaches the
      -- public log -- OrTapped's reveal road, and a reveal is not a cost
      -- here either.
      --
      -- The counters go through addEnteringCounters, so CR 614.16 reaches them in
      -- the entry's own CR 616.1 pool exactly as it reaches devour's.
      EntryRewrite.RevealAnyNumber (RevealAnyNumber.MkRevealAnyNumber criterion n coEntering) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the arms above's reason: the object is
          -- materialized on the battlefield before this loop runs, so
          -- controllerOf falls back to its owner. Reveals nothing rather than
          -- guessing whose hand "your hand" means, and so places no counters.
          Nothing -> pure (Just event)
          Just controller -> do
            let offered = Replacement.revealableFromHand coEntering controller oid criterion gs
            chosen <-
              -- Where the rules leave nothing to ask, don't prompt: with no
              -- candidate the empty set is the only answer. ONE candidate is
              -- still asked, the sacrifice's posture -- "any number"
              -- leaves two distinguishable answers there.
              if Foldable.null offered
                then pure Set.empty
                else do
                  answer <- Game.choose (Prompt.ChooseAnyNumber (Decide.deciderFor controller gs) controller oid AnyNumberOf.ToReveal offered Nothing Seq.empty)
                  -- FILTERED, NOT TRUSTED (#222): an answer naming a card that
                  -- was never offered would otherwise buy counters with a card
                  -- the criterion refuses, or with a card in another hand.
                  pure (Set.intersection answer (Set.fromList offered))
            Foldable.traverse_ (Reveal.reveal RevealCause.Ordinary controller) (Set.toAscList chosen)
            -- "N +1/+1 counters for each card revealed this way": the multiplier
            -- scales the counters, devour's arithmetic above.
            Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne (n * Natural.length chosen)
            pure (Just event)
      -- CR 614.1c: "as this creature enters, exile an instant or sorcery card from
      -- your graveyard" (Living Lore), "exile any number of creature cards from
      -- your graveyard" (Sutured Ghoul), "exile a creature card from a graveyard"
      -- (Dermotaxi). The ActOnPermanents arm one zone over -- what it spends is
      -- a card in a graveyard rather than a permanent on the battlefield -- and
      -- CR 614.12b's combined budget across a batch falls out here for the same
      -- reason, the choice being made and paid inside the entry loop before the
      -- next member of the batch runs its own (CR 614.13a's object "leaving any
      -- zone at the same time"). Its exclusion of a card entering beside this one,
      -- or put there by an earlier member's entry, does not fall out with it;
      -- Replacement.graveyardCandidates writes it.
      --
      -- MANDATORY at a fixed count, and so unlike the two "or tapped" arms there
      -- is no declining half: Living Lore prints no "may". An empty offer exiles
      -- nothing (CR 101.3), which is not a failure -- rule 607.3's pile is then
      -- empty and a Living Lore that found no card is 0/0. The count is asked
      -- through Game.pickCounted, the resolution-time funnel for a HowMany, and
      -- read the way placeEntryCounters reads its amounts, for its reasons.
      --
      -- CR 614.14 is the link, filed here rather than by
      -- Resolve.recordExiledWith's diff, which watches a resolving effect's window
      -- and no effect is resolving: this is a replacement effect applying, which
      -- is the rule's own "a direct result of the replacement event caused by the
      -- first [ability]". The ARRIVALS are filed, never the graveyard id, since CR
      -- 400.7 mints a new object as the card changes zones.
      --
      -- `orGraveyard` is Frankenstein's Monster's "If you can't, put this creature
      -- into its owner's graveyard instead of onto the battlefield": too few
      -- candidates for the Exactly count exiles nothing, and answering Nothing
      -- unmakes the entry, the PayToEnter arm's "if you don't" (CR 614.1a).
      -- That arm's CR 614.12b forward check has nothing to guard here: X is the
      -- only count the one such card prints, and CR 107.3m makes it 0 for every
      -- permanent but the one a resolving spell became, which enters alone.
      --
      -- `kinds` and `each` are what each card exiled buys -- one counter kind per
      -- card, the controller's choice where there are several (CR 614.1c),
      -- placed through addEnteringCounters for CR 614.16's reason.
      EntryRewrite.ExileFromGraveyard exile@(ExileFromGraveyard.MkExileFromGraveyard filter_ scope count orGraveyard kinds each) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the arms above's reason: the object is
          -- materialized on the battlefield before this loop runs, so controllerOf
          -- falls back to its owner. Exiles nothing rather than guessing whose
          -- graveyard "your graveyard" means.
          Nothing -> pure (Just event)
          Just controller -> do
            -- The graveyard is read HERE, at CR 614.12a's moment, for
            -- OrTapped's reveal reason: an entry replacement applied before this
            -- one can have moved a card (CR 614.13).
            let offered = Replacement.graveyardCandidates controller scope filter_ gs
                amount = Replacement.entryExileAmount gs candidate oid
            -- CR 614.1a: "If you can't" is too few candidates for the count, so
            -- nothing is exiled and the entry is unmade.
            if orGraveyard && Replacement.tooFewToExile gs candidate oid controller exile
              then pure Nothing
              else do
                -- One card is asked through Game.chooseAmong: with no candidate
                -- nothing is exiled (CR 101.3), and with ONE the instruction names that
                -- card -- a forced selection rather than options a player could tell
                -- apart, which is ObjectRef.ChosenCardInGraveyard's own elision.
                -- "Any number" is asked at one candidate, declining being a second
                -- answer. FILTERED, NOT TRUSTED (#222), inside pickCounted: an answer
                -- naming a card that was never offered would otherwise exile a card
                -- the printed criterion excludes.
                (_, chosen) <-
                  Game.pickCounted
                    True
                    (pure (Just controller))
                    (Game.chooseAmong (\decider asked candidates -> Prompt.ChooseCardInGraveyard decider asked oid candidates Seq.empty))
                    (\decider asked candidates ceiling_ -> Prompt.ChooseAnyNumber decider asked oid AnyNumberOf.ToExile candidates ceiling_ Seq.empty)
                    amount
                    count
                    Nothing
                    offered
                -- ONE event (CR 608.2f): "exile any number of creature cards" is one
                -- action on several objects. The Sutured Ghoul scenario in
                -- data/scenarios/entry-replacement proves it: Spirit Mascot fires once.
                arrivals <- changeZonesTogether settle (fmap (\card -> (card, Zone.Exile)) chosen)
                State.modify' $ \gs2 ->
                  gs2 {GameState.exiledWith = Foldable.foldr (\arrival -> Map.insert arrival ExileLink.MkExileLink {ExileLink.source = oid, ExileLink.ability = Just Binding.entryExileLink, ExileLink.acquisition = Game.acquisitionOf oid gs2, ExileLink.chosen = False, ExileLink.controller = Just controller, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}) (GameState.exiledWith gs2) (foldMap Foldable.toList arrivals)}
                -- "For each creature card exiled this way": the cards that reached
                -- exile, one choice of kind each.
                exiled <- State.gets (\gs2 -> filter (\x -> Set.member x (GameState.exile gs2)) (foldMap Foldable.toList arrivals))
                -- A kind the permanent can't have is not offered (CR 614.17d),
                -- proved by the scenario
                -- counter-restriction/cr-614-17d-frankenstein-s-monster-under-blightbeetle-is-not-offered-plus-one-plus-one.
                Foldable.for_ exiled $ \_ -> do
                  gs2 <- State.get
                  picked <- Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.EnteringWith oid)) controller (filter (Counters.takes gs2 oid) (Foldable.toList kinds))
                  Foldable.for_ picked $ \kind -> Counters.addEnteringCounters Nothing oid kind (amount each)
                pure (Just event)
      -- CR 614.1c with CR 301.5e: "as this Equipment enters, choose a creature
      -- you control it could be attached to. If you do, it enters attached to
      -- that creature" (Grifter's Blade).
      --
      -- NOT changeZoneAttaching's CR 303.4f branch widened. That branch is a RULE
      -- about every Aura arriving with no host named, runs before CR 616.1's loop
      -- and leaves the card where it is when it finds none (CR 303.4g). This is the
      -- card's own static ability (CR 603.6d, CR 614.1c): it is ordered against the
      -- entry's other replacements, a copy of the Blade gets it (CR 707.5), it goes when
      -- the ability goes, and CR 301.5e has the Equipment enter unattached where
      -- no candidate exists.
      --
      -- WRITTEN ONTO THE MATERIALIZED OBJECT rather than handed back as a seed:
      -- this loop runs after `mkObj` has minted the incarnation, so there is no
      -- seed left to fill. The BecameAttached record further down reads
      -- Object.attachedTo back off the entered object for that reason.
      --
      -- THE CONTROLLER is read LIVE (Projection.controllerOf) rather than off the
      -- move's `under`, so an EntryRewrite.UnderControlOf applied earlier in
      -- this same CR 616.1 loop decides whose "you control" this is.
      --
      -- MINUS `batch` and minus Scratch.enteringSubjects, which is CR 614.12a:
      -- the choice is made before the permanent enters, so a creature entering
      -- beside it is no candidate. hostsFor sweeps GameState.battlefield, which
      -- already holds the materialized siblings, so the exclusion has to be
      -- written -- the ActOnPermanents arm's point above. Unproven on a
      -- board: reaching it needs one effect putting an Equipment and a creature
      -- onto the battlefield together, and no test here drives that. Written
      -- because rule 614.12a requires it, not because a board shows it.
      --
      -- A bare Filter.contextFor: an entry replacement has no resolution behind
      -- it, so the filter can name no slot (Resolve.Slots.entryRewriteReads
      -- reports it all the same, for the lint that asks).
      --
      -- Filter.CanHostSubject comes off the CARD here, whereas CR 303.4k's
      -- Attach.turnUpHosts adds it by rule: Grifter's Blade prints "it could be
      -- attached to", so the card writes the atom.
      --
      -- THE TAG the enchant slot produced, through Attach.attachmentFor and never
      -- a hand-built ToObject, for the CR 303.4f branch's reason:
      -- Sba.stillLegalEnchant compares the (pool, tag) pair.
      EntryRewrite.EntersAttachedTo filter_ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the arms above's reason: the object is
          -- materialized on the battlefield before this loop runs, so
          -- controllerOf falls back to its owner. Enters unattached rather than
          -- guessing whose "you control" this is, which is where CR 301.5e lands
          -- anyway.
          Nothing -> pure (Just event)
          Just controller -> do
            let entering oid2 = Set.member oid2 batch || Map.member oid2 (Scratch.enteringSubjects (GameState.scratch gs))
                hosts = filter (not . entering) (Attach.hostsFor (Projection.sourceContext gs (Just controller) oid) oid filter_ gs)
            chosen <- Attach.chooseHost controller oid hosts
            -- CR 301.5e: no candidate leaves the Equipment on the battlefield
            -- unattached, and attachmentFor answering Nothing lands in the same
            -- place. The latter is unreachable rather than a second reading --
            -- the card's own Filter.CanHostSubject conjunct is that same
            -- function -- but a card omitting the atom would reach it, and this
            -- is the direction rule 301.5e names.
            Foldable.for_ (chosen >>= \h -> Attach.attachmentFor oid (Recipient.ToObject h) gs) $ \recipient ->
              State.modify' $ \gs2 ->
                let seat obj = obj {Object.attachedTo = Just recipient}
                 in gs2 {GameState.objects = Map.adjust seat oid (GameState.objects gs2)}
            pure (Just event)
      -- CR 702.155b / 715.3b: read ahead's two intrinsic abilities, applied as
      -- one rewrite -- choose a number between one and this Saga's final chapter
      -- number, then enter with that many lore counters.
      --
      -- THE BOUND is CR 715.2d's final chapter number, read off the entering
      -- permanent's own projection rather than off the row: the row is minted
      -- from the projection by Parun.Engine.Saga.entryReplacementsOf, but a layer
      -- effect could have changed which chapter abilities the Saga has since, and
      -- rule 715.2d asks about the abilities it HAS.
      --
      -- The counters go through addEnteringCounters, so CR 614.16 reaches them in
      -- the entry's own CR 616.1 pool, exactly as it does riot's counter.
      EntryRewrite.ReadAhead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let bound = Saga.finalChapterOf (Projection.project oid gs)
        picked <- case (Projection.controllerOf oid gs, bound) of
          -- CR 715.2d's abilityless Saga: "between one and 0" names an EMPTY
          -- range, so there is nothing to ask and no counter to place. No
          -- printing reaches it -- it needs a read-ahead Saga an effect has
          -- stripped of its chapter abilities -- and this is rule 715.2d read
          -- honestly rather than a question withheld.
          (_, 0) -> pure 0
          -- Unreachable, and defensive for the arms above's reason: the object is
          -- materialized on the battlefield before this loop runs, so
          -- controllerOf falls back to its owner. Chooses the FLOOR of rule
          -- 702.155b's range rather than conjuring a chapter, which is also
          -- Replay.defaultAnswer's answer.
          (Nothing, _) -> pure 1
          (Just controller, _)
            -- CR 702.155b's range holds one number, so nothing is left to decide
            -- -- EntryRewrite.ChoiceOf's elision, and no player's choice is being
            -- made. At two or more the chapters are distinguishable (entering on
            -- II skips I), so the prompt is owed.
            | bound == 1 -> pure 1
            | otherwise -> do
                let decider = Decide.deciderFor controller gs
                answer <- Game.choose (Prompt.ChooseReadAheadChapter decider controller oid bound)
                -- CLAMPED rather than trusted, Prompt.ChoosePaidEnergy's posture:
                -- rule 702.155b names a closed range and an answerer naming a
                -- chapter outside it would put the Saga past its final chapter
                -- (CR 704.5s) or leave it on none.
                pure (max 1 (min bound answer))
        Counters.addEnteringCounters Nothing oid CounterKind.Lore picked
        pure (Just event)
      -- CR 702.136a: riot. "You may have this permanent enter with an additional
      -- +1/+1 counter on it. If you don't, it gains haste."
      --
      -- NEVER ELIDED where the counter can be put. A +1/+1 counter and haste are
      -- two outcomes a player can tell apart on any board -- the whole reason the
      -- keyword exists -- so this prompt is raised every time the entering object
      -- has a controller to ask, the posture chooseQuality takes and not
      -- ChoiceOf's one-option elision. A permanent that can't have the counter
      -- gains haste unasked (Zhur-Taa Goblin's 2019-01-25 ruling), proved by the
      -- scenario
      -- counter-restriction/cr-702-136a-zhur-taa-goblin-under-blightbeetle-gains-haste-unasked.
      --
      -- The counter goes into the pending map, exactly as the WithCounters arm
      -- above does, so CR 614.16 applies to it in this same loop and Doubling
      -- Season sees riot's counter.
      --
      -- The haste is a STORED continuous effect (CR 611.2) rather than a stamp on
      -- the object: rule 702.136a says the permanent "gains haste" and names no
      -- end, which is CR 611.2a's rest-of-the-game duration, and a stored effect
      -- is what puts the grant in CR 613.1f's layer 6 with a timestamp for
      -- Humility and every other ability-remover to be ordered against. Its
      -- source is the entering permanent itself, the object whose riot ability
      -- generated it (CR 113.7).
      --
      -- The timestamp is a FRESH one, taken here. CR 613.7a would give a static
      -- ability's continuous effect the timestamp of the object the ability is
      -- on, which for this one is the permanent that entered a moment ago and has
      -- the newest object timestamp on the board -- so the two coincide at every
      -- ordering question a card in this pool can ask.
      EntryRewrite.Riot -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the arms above's reason: the object is
          -- materialized on the battlefield before this loop runs, so
          -- controllerOf falls back to its owner. Neither half is applied rather
          -- than one being chosen unasked -- the engine makes no player's choice,
          -- and both halves here are choices.
          Nothing -> pure (Just event)
          Just controller -> do
            let decider = Decide.deciderFor controller gs
            answer <- if Counters.takes gs oid CounterKind.PlusOnePlusOne then Game.choose (Prompt.ChooseRiot decider controller oid) else pure OptionalDecision.Declines
            case answer of
              OptionalDecision.Exercises -> Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne 1
              OptionalDecision.Declines ->
                State.modify' $ \gs2 ->
                  -- CR 611.2a: "gains haste" with no stated end lasts until the
                  -- game does. Armed through Parun.Engine.Expiry rather than naming
                  -- Expiry.Never here, the posture Resolve's storing arms take;
                  -- Indefinite always arms, so the Nothing branch is unreachable
                  -- and is written out only because arm is total over Duration.
                  -- No bindings: rule 702.136a's riot is a replacement's choice,
                  -- not a resolution, so its duration can name no slot.
                  case Expiry.arm Nothing Map.empty controller oid Duration.Indefinite gs2 of
                    Nothing -> gs2
                    Just expiry ->
                      let (ts, gs3) = Game.freshTimestamp gs2
                          eff =
                            ContinuousEffect.MkContinuousEffect
                              { ContinuousEffect.source = oid,
                                ContinuousEffect.timestamp = ts,
                                ContinuousEffect.expiry = expiry,
                                ContinuousEffect.modification = Modification.GainKeyword Keyword.Type.Haste,
                                -- CR 611.2c: a fixed set of one, settled here --
                                -- the permanent that entered, not whatever
                                -- matches a filter later.
                                ContinuousEffect.textBoxes = Nothing,
                                ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
                              }
                       in gs3 {GameState.stored = (GameState.stored gs3) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs3)}}
            pure (Just event)
      -- CR 702.98a / 614.1c: unleash. "You may have this permanent enter with an
      -- additional +1/+1 counter on it." Riot's arm with the declining half
      -- deleted: rule 702.98a states no consequence for declining, so Declines
      -- writes nothing.
      --
      -- NEVER ELIDED, for riot's reason: the counter is what turns rule 702.98a's
      -- second static ability on, so the two answers are a bigger creature that
      -- cannot block against a smaller one that can. Not asked where the counter
      -- can't be put, both answers then being one, proved by the scenario
      -- counter-restriction/cr-702-98a-gore-house-chainwalker-under-solemnity-is-not-offered-its-counter.
      --
      -- Into the pending map, exactly as riot's is, so CR 614.16 applies in this
      -- same loop and Doubling Season sees unleash's counter.
      EntryRewrite.Unleash -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the reason riot's arm gives above.
          Nothing -> pure (Just event)
          Just controller -> do
            let decider = Decide.deciderFor controller gs
            answer <- if Counters.takes gs oid CounterKind.PlusOnePlusOne then Game.choose (Prompt.ChooseUnleash decider controller oid) else pure OptionalDecision.Declines
            case answer of
              OptionalDecision.Exercises -> Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne 1
              OptionalDecision.Declines -> pure ()
            pure (Just event)
      -- CR 702.104a / 614.1c: tribute N on Snake of the Golden Grove. The arm
      -- above's offer made to somebody else, in TWO steps: rule 702.104a has the
      -- controller choose an opponent, and that opponent alone decides whether the
      -- counters go on.
      --
      -- Both steps are prompts, and neither is the engine's to settle: the
      -- decisions are a 4/4 with the card's trigger against a 7/7 without it.
      -- The opponent choice is elided at ONE opponent, ChooseCardNames' posture in
      -- this same loop -- one option is one outcome -- and the second question is
      -- asked wherever the counters can be put, Exercises and Declines then
      -- differing. Where they can't be, the opponent can't have the creature enter
      -- with them, so tribute wasn't paid (CR 702.104b), proved by the scenario
      -- counter-restriction/cr-702-104b-pharagax-giant-under-solemnity-has-its-tribute-unpaid-unasked.
      --
      -- The ANSWER is stamped on Object.tributePaid, not the counters read back:
      -- CR 702.104b defines "tribute wasn't paid" by the opponent's DECISION, so a
      -- later counter-placing effect must not change it.
      --
      -- Through addEnteringCounters for riot's reason: the pending map is what puts
      -- these counters in the entry's own CR 616.1 pool, so CR 614.16's multipliers
      -- reach them. Under the opponent's name, the player CR 702.104a has put
      -- them (CR 122.6a); the scenario
      -- cr-702-104a-bob-pays-tribute-so-his-vorinclex-doubles-the-counters-he-puts
      -- proves it.
      EntryRewrite.Tribute n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the reason riot's arm gives above.
          Nothing -> pure (Just event)
          Just controller -> do
            -- CR 801.5a / 801.5c's offer of opponents, asked through
            -- Players.chooseOne. No opponent left to ask (CR 104.2a) means
            -- nobody decides, so tribute is not paid -- rule 702.104b's
            -- condition reads as true.
            chosen <- Players.chooseOne controller oid Nothing (Players.chooserOffer controller gs PlayerRelation.Opponent)
            case chosen of
              Nothing -> pure ()
              Just opponent -> do
                gs2 <- State.get
                answer <- if Counters.takes gs2 oid CounterKind.PlusOnePlusOne then Game.choose (Prompt.ChooseTribute (Decide.deciderFor opponent gs2) opponent oid n) else pure OptionalDecision.Declines
                case answer of
                  OptionalDecision.Declines -> pure ()
                  OptionalDecision.Exercises -> do
                    Counters.addEnteringCounters (Just opponent) oid CounterKind.PlusOnePlusOne n
                    State.modify' $ \g ->
                      let stamp o = o {Object.tributePaid = True}
                       in g {GameState.objects = Map.adjust stamp oid (GameState.objects g)}
            pure (Just event)
      -- CR 702.54a via CR 614.1c: bloodthirst N on Bloodrage Vampire. The
      -- WithCounters arm above with the kind fixed at +1/+1 by rule 702.54a, and
      -- through addEnteringCounters for that arm's reason -- the pending map is
      -- what makes CR 614.16 reach these in the entry's own CR 616.1 pool, so
      -- Doubling Season sees bloodthirst's counters as it sees riot's.
      --
      -- NO CONDITION HERE. Rule 702.54a's "if an opponent was dealt damage this
      -- turn" is asked by Parun.Engine.Replacement.admitsEntry, which is why the
      -- row reaching this point already means the condition held; see that
      -- function for why the question is asked there rather than here.
      --
      -- Nothing is rule 702.54b's bloodthirst X, whose count is NOT the row's:
      -- "X is the total damage your opponents have been dealt this turn", read
      -- here rather than at mint time because the mint is handed a keyword and a
      -- count, never a board. That sum is Quantity.DamageDealtToPlayersThisTurn,
      -- the same log rule 702.54a's condition is read off one function over.
      --
      -- CR 109.5's "you" is the ENTERING object's controller, read live off the
      -- board -- `admitsEntry`'s posture for its arm and for its reason, and what
      -- keeps `readsApplier` answering False for this rewrite.
      --
      -- The LIVE board and not Projection.boardAsEntering, unlike the
      -- WithCounters arm above: this quantity folds the event log, which CR
      -- 614.12's "how they apply" does not reach and which no permanent entering
      -- in the same batch can change.
      --
      -- No prompt, and none is owed: neither rule 702.54a nor rule 702.54b states
      -- a choice.
      EntryRewrite.Bloodthirst n -> do
        gs <- State.get
        let count = case n of
              Just printed -> printed
              Nothing ->
                let context = Projection.sourceContext gs (Projection.controllerOf oid gs) oid
                    quantity = Quantity.Type.DamageDealtToPlayersThisTurn DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.Relative PlayerRelation.Opponent, DealtDamage.kind = Nothing, DealtDamage.by = Nothing}
                 in maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) context gs oid quantity)
        Replacement.consume (ReplacementCandidate.identity candidate)
        Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne count
        pure (Just event)
      -- CR 702.44a via CR 614.1c: sunburst on Suntouched Myr and Clearwater
      -- Goblet. Riot's arm with no prompt in it -- rule 702.44a states a choice
      -- nowhere -- and through addEnteringCounters for bloodthirst's reason: the
      -- pending map is what puts these in the entry's own CR 616.1 pool, so CR
      -- 614.16's multipliers reach them.
      --
      -- The COUNT is CR 702.44a's "each color of mana spent to cast it", read
      -- off the entering object's CR 400.7d record
      -- (Parun.Engine.Projection.colorsSpentOf). A SET, so two mana of one colour
      -- are one colour, and CR 106.1b's colorless is not one of them.
      --
      -- NO CONDITION HERE. Rule 702.44b's two are one question and it is asked in
      -- Parun.Engine.Replacement.admitsEntry, so a row reaching this point already
      -- means colours were spent.
      --
      -- The KIND is rule 702.44a's own fork, "if this object is entering as a
      -- creature, IGNORING ANY TYPE-CHANGING EFFECTS that would affect it" --
      -- which is what the COPIABLE characteristics answer, CR 613.1a's layer 1
      -- coming before CR 613.1d's layer 4. Projection.project would
      -- read the live card types instead and let an opponent's March of the
      -- Machines turn the Goblet's charge counters into +1/+1 counters.
      EntryRewrite.Sunburst -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let kind =
              if Set.member CardType.Creature (PC.cardTypes (Projection.copiableCharacteristics oid gs))
                then CounterKind.PlusOnePlusOne
                else CounterKind.Named Keyword.chargeCounter
        Counters.addEnteringCounters Nothing oid kind (Natural.length (Projection.colorsSpentOf oid gs))
        pure (Just event)
      -- CR 702.43a / 702.44c: Arcbound Wanderer's Modular--Sunburst. The arm
      -- above's count, but modular's counter kind: rule 702.44c makes the
      -- entering object's types irrelevant.
      --
      -- The KIND is a regression fence rather than proved behaviour: no board
      -- enters a Modular--Sunburst object as a noncreature, so minting the
      -- Sunburst row instead leaves the suite green (2026-09-30).
      EntryRewrite.ModularSunburst -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne (Natural.length (Projection.colorsSpentOf oid gs))
        pure (Just event)
      -- CR 702.150a via CR 614.1c: compleated on Tamiyo, Compleated Sage. "It
      -- instead enters the battlefield with that many loyalty counters MINUS TWO
      -- FOR EACH OF THOSE MANA SYMBOLS" -- the payload is the symbol count, so the
      -- two is rule 702.150a's and appears only here.
      --
      -- A SUBTRACTION FROM THE PENDING MAP, not a removal from Object.counters:
      -- rule 702.150a removes nothing, it changes how many arrive, so nothing
      -- keyed on counter removal may see this. Sitting in the pending map is also
      -- what puts the row in the entry's own CR 616.1 pool beside CR 614.16's
      -- multipliers, which is the whole of #1996 -- the orders reach 6 and 8 on
      -- Tamiyo under a Doubling Season.
      --
      -- Map.adjust rather than insert, for the CounterR arm's reason: an absent
      -- id means nothing is entering, which `admitsEntry` has already ruled out.
      -- The default putter's share alone: no effect naming a putter places
      -- loyalty.
      --
      -- Saturating, because a counter count is a Natural and CR 122.1 knows no
      -- negative number of them. Rule 702.150a's own "would enter with one or more
      -- loyalty counters" -- asked in `admitsEntry` -- is what keeps the floor out
      -- of reach on a printed card anyway.
      --
      -- NO CONDITION HERE. Rule 702.150a's two are asked before this point: "one
      -- or more loyalty counters" in Parun.Engine.Replacement.admitsEntry, and
      -- "chose to pay life" where the row is minted.
      --
      -- No prompt, and none is owed: rule 702.150a states no choice.
      EntryRewrite.Compleated symbols -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        State.modify' $ \gs ->
          gs
            { GameState.scratch =
                (GameState.scratch gs)
                  { Scratch.enteringCounters =
                      Map.adjust (Map.adjust (Map.adjust (\n -> Natural.minusSaturating n (2 * symbols)) CounterKind.Loyalty) Nothing) oid (Scratch.enteringCounters (GameState.scratch gs))
                  }
            }
        pure (Just event)
      -- CR 614.1d / 110.5b: "This permanent enters tapped" (Zof Bloodbog's land,
      -- Headless Skaab's creature -- the arm gates on no card type), or
      -- Spelunking's "Lands you control enter untapped". CR 110.5b
      -- has a permanent enter untapped "unless a spell or ability says otherwise",
      -- and this is the permanent's own ability saying otherwise -- which is why
      -- it is here and not in EntryRiders, the rider a SPELL or ability writes
      -- when it puts something onto the battlefield tapped. A land played as CR
      -- 305.1's special action passes through no effect at all, so only this route
      -- reaches it.
      --
      -- ENTERS TAPPED, not "enters, then is tapped", and the difference is the
      -- whole point of the arm: the status is stamped straight onto the object
      -- rather than routed through the tap funnel, so the permanent never
      -- transitions from untapped to tapped and nothing watching for that can
      -- fire -- which is CR 603.2e's own sentence about a permanent that enters in
      -- that state. Stamping the ALREADY-MATERIALIZED incarnation is observationally the same
      -- as minting it tapped, on UnderControlOf's footing above: runEntry
      -- finishes before the Moved event is recorded, so no trigger scan and no
      -- state-based action can see the interim object.
      --
      -- No prompt, and none is owed: rule 614.1d's rewrite has no choice in it.
      -- Which of a tapped and an untapped row applies LAST is CR 616.1's
      -- question, asked by the loop running this arm: Spelunking's ruling
      -- (2023-11-10) lets the controller order the two. The untapped stamp
      -- overrides a tap state the move seeded as well, which is that ruling's
      -- "simply put onto the battlefield tapped".
      EntryRewrite.EntersTapState status -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Status.enterTapState status oid
        pure (Just event)
      -- CR 723.3a: "This creature enters prepared" (Pompous Battlemage), the
      -- arm above's posture for a designation: stamped on the entering
      -- incarnation, so no CR 603.2e "becomes" event is recorded. The first gate
      -- (a prepare spell) is Replacement.admitsEntry's; the second (not already
      -- prepared) is asked here, so a second row mints no second copy. CR
      -- 723.3c's copy is minted as the designation is gained, through the one
      -- road Parun.Engine.Prepare offers.
      EntryRewrite.Prepared -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Monad.unless (maybe True (Set.member Designation.Prepared . Object.designations) (Game.lookupObject oid gs)) $ do
          State.modify' $ \g ->
            g {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.insert Designation.Prepared (Object.designations o)}) oid (GameState.objects g)}
          Prepare.mintOnDesignated Designation.Prepared oid
        pure (Just event)
      -- CR 614.1a / 508.4: "instead it enters tapped and attacking" (Kira
      -- Nerys, Firebrand), the attacking half; the tapped half is a sibling
      -- EntersTapState under InOrder. QUEUED for RunEffects' reason below:
      -- Parun.Engine.Combat, which asks CR 508.4's choice and owns its guards,
      -- sits above this module. Resolve.runEntryEffects drains it where
      -- Create's attacking rider is applied, after the entry and before the
      -- next instruction or the trigger scan. Its controller is read now,
      -- because a later rewrite in the same CR 616.1 loop may hand the permanent
      -- to someone else (UnderControlOf); the attacking player is Combat's
      -- question.
      EntryRewrite.EntersAttacking -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Foldable.for_ (Projection.controllerOf oid gs) $ \controller ->
          State.modify' (Entry.queueEntryEffect PendingEntryEffect.MkPendingEntryEffect {PendingEntryEffect.object = oid, PendingEntryEffect.controller = controller, PendingEntryEffect.effects = Seq.empty, PendingEntryEffect.run = EntryRun.AsEnters, PendingEntryEffect.attacking = True})
        pure (Just event)
      -- CR 614.1c: "As this land enters, you may [price]. If you don't, it enters
      -- tapped" (Razorgrass Field, Rustic Clachan). The arm above's write, with a
      -- price on avoiding it -- so declining here leaves exactly the board Zof
      -- Bloodbog's unconditional sentence leaves, down to the same stamp.
      --
      -- NEVER ELIDED where the price can be paid. Paying against an untapped land
      -- is a real fork on any board -- it is why the cycles are printed.
      --
      -- The waiver -- Fortified Beachhead's "or you control a Soldier" -- is
      -- asked only once the price is declined, and NEVER IN PLACE OF the offer:
      -- revealing is still the player's choice where the waiver already holds,
      -- and a shown card is not indistinguishable from a hidden one. Asked of
      -- Projection.boardAsEntering, CR 614.12's board, as
      -- Projection.printedRowLives asks a row's own condition.
      -- data/scenarios/fortified-beachhead-enters-untapped-declining-the-reveal-while-controlling-a-soldier.json
      -- proves both halves; fortified-beachhead-made-a-soldier-as-it-enters-does-not-count-itself
      -- and fortified-beachhead-returned-beside-a-soldier-does-not-count-it
      -- prove the board.
      --
      -- Where the price buys counters instead (Dragon's Disciple), paying or the
      -- waiver places them through placeEntryCounters, the WithCounters arm's
      -- funnel, and declining without the waiver changes nothing. The offer is
      -- still made beside a Dragon, per the card's ruling that revealing while
      -- controlling one still gives a single counter:
      -- data/scenarios/dragons-disciple-declining-the-reveal-beside-a-dragon-still-enters-with-a-counter.json
      -- proves the offer, and
      -- data/scenarios/dragons-disciple-revealing-a-dragon-card-beside-a-dragon-enters-with-one-counter.json
      -- the single counter.
      EntryRewrite.OrTapped (OrTapped.MkOrTapped price unless_ counters) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let bought = Foldable.for_ counters (Counters.placeEntryCounters candidate oid . WithCounters.counters)
            declined = do
              now <- State.get
              let waived = Foldable.any (Condition.holds (Projection.viewAsEntering Projection.fullView now) (Replacement.candidateContext now candidate) (Projection.boardJudgingEntry now) oid) unless_
              case counters of
                Nothing -> Monad.unless waived (Status.enterTapState TapState.Tapped oid)
                Just _ -> Monad.when waived bought
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the arms above's reason: the object is
          -- materialized on the battlefield before this loop runs, so controllerOf
          -- falls back to its owner. Declined, because with nobody to ask nobody
          -- paid -- which is the card's own stated default, "if you don't, it
          -- enters tapped".
          Nothing -> declined
          Just controller -> case price of
            -- CR 119.4: a player may pay N life only if their life total is at
            -- least N. Below that, declining is the only legal answer -- a forced
            -- selection, not an elision of options a player could tell apart --
            -- so the prompt is skipped rather than asked and overruled. CR 119.4b
            -- keeps 0 payable at any total, so a zero amount is still asked.
            --
            -- Through payLife, CR 119.4's own door, and NOT a subtraction from the
            -- life total: rule 119.4's last clause makes the payment a life loss
            -- like any other, so a card watching for life loss sees this one.
            --
            -- With the entry's `settle`, so Lich's draws in place of a gain made
            -- in this payment's place settle between them (CR 614.11a):
            -- cr-614-11a-forbidden-crypt-s-loss-meets-lich-s-mirror-between-the-draws-of-a-life-payment-on
            -- proves it.
            EntryPrice.PayLife n -> do
              answer <-
                if Life.canPayLife controller n gs
                  then Game.choose (Prompt.ChoosePayLifeOnEntry (Decide.deciderFor controller gs) controller oid n)
                  else pure OptionalDecision.Declines
              case answer of
                OptionalDecision.Exercises -> payLife settle controller n >> bought
                OptionalDecision.Declines -> declined
            -- CR 701.20a: through `reveal`, its own funnel, so the shown card
            -- reaches the public log with the projection a player at the table
            -- would see. Nothing moves and nothing changes (CR 701.20b), so this
            -- is not a cost: no CR 118 payment and no rollback is involved.
            EntryPrice.Reveal filter_ -> do
              -- The hand is read HERE, at CR 614.12a's moment, and not off any
              -- earlier snapshot: an entry replacement applied before this one
              -- can have moved a card (CR 614.13), and the offer must be what the
              -- player actually holds as the choice is made, a card entering beside
              -- this one included (Port Town's ruling).
              let candidates = Replacement.revealableFromHand CoEntering.Revealable controller oid filter_ gs
              answer <- case NonEmpty.nonEmpty candidates of
                -- Holding nothing that matches, declining is the only legal
                -- answer -- a forced selection rather than an elision of options
                -- a player could tell apart -- so the prompt is skipped rather
                -- than asked and overruled.
                Nothing -> pure Nothing
                Just offered -> Game.choose (Prompt.ChooseRevealOnEntry (Decide.deciderFor controller gs) controller oid offered)
              -- FILTERED, NOT TRUSTED, AsCopy's posture above: this list is the
              -- only thing enforcing the printed criterion, so honouring an
              -- unoffered answer would let any card in hand keep the land
              -- untapped. A REGRESSION FENCE rather than proven behaviour -- the
              -- offer is the only thing an ordinary game answers from, so it
              -- takes a transcript naming a card that was never offered to reach
              -- the refusal.
              case answer of
                Just shown | Foldable.elem shown candidates -> Reveal.reveal RevealCause.Ordinary controller shown >> bought
                _ -> declined
            -- CR 701.4a: the reveal above, with the permanents the controller
            -- controls offered beside the hand, on the same prompt and posture.
            -- A beheld permanent is only chosen, so nothing is logged for it; a
            -- card chosen from the hand half is revealed, its move made or not.
            EntryPrice.Behold filter_ -> do
              let fromHand = Replacement.revealableFromHand CoEntering.Revealable controller oid filter_ gs
                  candidates = Replacement.beholdableOnEntry controller oid filter_ gs
              answer <- case NonEmpty.nonEmpty candidates of
                Nothing -> pure Nothing
                Just offered -> Game.choose (Prompt.ChooseRevealOnEntry (Decide.deciderFor controller gs) controller oid offered)
              case answer of
                Just shown
                  | Foldable.elem shown candidates ->
                      Monad.when (Foldable.elem shown fromHand) (Reveal.reveal RevealCause.Ordinary controller shown) >> bought
                _ -> declined
            -- CR 614.13a: the behold's board and posture, the chosen permanent
            -- returned HERE, inside the entry, so the counter it buys is on the
            -- permanent as it enters and nobody acts between (Rescuer Sphinx's
            -- rulings). Through changeZone, so the move meets its own CR 616.1
            -- loop. data/scenarios/rescuer-sphinx-* prove the return, the
            -- decline and the board with nothing to return; the filter on the
            -- answer is the Reveal arm's regression fence.
            EntryPrice.ReturnToHand filter_ -> do
              let candidates = Replacement.controlledOnEntry controller filter_ gs
              answer <- case NonEmpty.nonEmpty candidates of
                Nothing -> pure Nothing
                Just offered -> Game.choose (Prompt.ChooseRevealOnEntry (Decide.deciderFor controller gs) controller oid offered)
              case answer of
                Just returned | Foldable.elem returned candidates -> changeZone settle returned Zone.Hand >> bought
                _ -> declined
            -- CR 406.4 with CR 614.1c: offered only where enough cards are in
            -- exile -- CR 614.12b makes the price a cost, which CR 118.3 forbids
            -- paying in part, so below the count declining is the only legal
            -- answer and nothing is asked -- and then picked through
            -- Game.pickCounted with Target.onePiled, the resolution-time
            -- choice's, so a face-down card is chosen by pile and drawn at
            -- random, and exactly the count is taken unasked. Every card is
            -- picked before any moves, so one card can't pay twice where a
            -- replacement exiles it again; the counters are bought by the picks,
            -- not the arrivals (Ulamog's Despoiler's 2015-08-25 rulings). The
            -- Rest in Peace scenario in data/scenarios/*ulamogs-despoiler-*
            -- proves both, the Anafenza one a price half re-exiled.
            EntryPrice.PutExiledIntoGraveyard (ExiledToGraveyard.MkExiledToGraveyard count filter_) -> do
              let candidates = Replacement.exiledOnEntry controller filter_ gs
              answer <-
                if Natural.length candidates < count
                  then pure OptionalDecision.Declines
                  else Game.choose (Prompt.ChoosePutExiledOnEntry (Decide.deciderFor controller gs) controller oid count)
              case answer of
                OptionalDecision.Declines -> declined
                OptionalDecision.Exercises -> do
                  (_, chosen) <-
                    Game.pickCounted
                      True
                      (pure (Just controller))
                      (Target.onePiled oid Seq.empty (\decider who pool -> Prompt.ChoosePermanent decider who oid pool Seq.empty Nothing))
                      (\decider who pool ceiling_ -> Prompt.ChooseAnyNumber decider who oid AnyNumberOf.Permanents pool ceiling_ Seq.empty)
                      (const count)
                      (HowMany.Exactly (Quantity.Type.Literal (toInteger count)))
                      Nothing
                      candidates
                  _ <- changeZonesTogether settle (fmap (\card -> (card, Zone.Graveyard)) chosen)
                  if Natural.length chosen == count then bought else declined
        pure (Just event)
      -- CR 614.1c / 119.4: "As this enters, pay any amount of life" (Phyrexian
      -- Processor), at most the cap where one is printed (Nameless Race), the
      -- cap read as ActOnPermanents's multiplier is. Where CR 119.4 or 119.8
      -- leaves only 0 payable, nothing is asked.
      --
      -- CR 607.2g: the amount CHOSEN is recorded under the entering acquisition
      -- (CR 607.5) as the life paid as it entered, even where Ashiok, Wicked
      -- Manipulator replaces the loss (CR 118.11). Through payLife, for
      -- OrTapped's reasons.
      EntryRewrite.PayAnyLife cap -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        -- Unreachable, and defensive for the arms above's reason: nobody to
        -- ask pays nothing and records nothing.
        Foldable.for_ (Projection.controllerOf oid gs) $ \controller -> do
          let viewOf = Projection.viewAsEntering Projection.viewWithLastKnownAnywhere gs
              context = Replacement.candidateContext gs candidate
              capped = fmap (maybe 0 Integer.toNaturalSaturating . Quantity.evaluate viewOf context (Projection.boardAsEntering gs) oid) cap
              most = maybe id min capped (Life.mostLifePayable controller gs)
          answer <-
            if most == 0
              then pure 0
              else Game.choose (Prompt.ChooseNumber (Decide.deciderFor controller gs) controller oid 0 NumberFloor.Least (Just most) Set.empty)
          let paid = min most answer
          State.modify' (Game.recordChoice Chosen.Number (Game.acquisitionOf oid gs) (const (Just (pure paid))) oid)
          payLife settle controller paid
        pure (Just event)
      -- CR 702.145b's first static ability: "if it is night and this permanent
      -- is represented by a double-faced card, it enters transformed." The one
      -- producer CR 616.1d's bucket has, and CR 616.1d names no origin zone, so
      -- this arm runs on an entry from any zone -- not CR 701.27j's, which is the
      -- resolving-spell road alone.
      --
      -- WHICH face is Card.backFace, the same answer CR 712.11a's rider gets in
      -- changeZoneEntering: the card is read, never cased on.
      --
      -- Object.face and NOT Game.turnFaceOver, which is the write for CR 701.27a's
      -- transform: nothing turned over here. So Object.turnedOverAt stays Nothing,
      -- and CR 701.27g's "has already transformed since" (Parun.Engine.Resolve's
      -- alreadyTurnedFor) still reads the permanent as one that has not.
      --
      -- Stamped on the ALREADY-MATERIALIZED incarnation, Tapped's footing above:
      -- runEntry finishes before the Moved event is recorded, so no trigger scan
      -- and no state-based action can see the interim front face.
      --
      -- Unguarded against an instant or sorcery back face: changeZoneAttaching
      -- reads the face this writes and unmakes the entry (CR 701.27j, 304.4,
      -- 307.4; showsInstantBackFace).
      EntryRewrite.EntersTransformed -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case fmap Face.name (Game.cardOf oid gs >>= Card.backFace) of
          -- Unreachable: Replacement.admitsEntry admits this rewrite only where
          -- Card.backFace answers. Defensive: leave the front face up.
          Nothing -> pure (Just event)
          Just name -> do
            State.modify' $ \g ->
              g {GameState.objects = Map.adjust (\obj -> obj {Object.face = Just name}) oid (GameState.objects g)}
            pure (Just event)
      -- CR 614.1c: "As [this permanent] enters, [do something]" -- Monstrous
      -- War-Leech's "mill four cards". The one entry rewrite that runs an EFFECT
      -- rather than changing what the permanent is; see #1416.
      --
      -- Run through `settle`, this module sitting below Parun.Engine.Resolve and
      -- unable to run a card's effects itself: the effects go onto
      -- StoredEffects.pendingEntryEffects with the environment they need, and
      -- Resolve.runEntryEffects performs an EntryRun.AsEnters row's at once
      -- (Entry.runEntryEffectNow), so that CR 616.1f's next search reads what
      -- they left. The scenario
      -- deadpool-trading-card-enters-with-the-counters-of-spike-feeder-s-text-box
      -- proves it. EntryRun.ThenByPutter's follow the entry, so they wait there.
      --
      -- CR 109.5's "you" is the ENTERING object's controller, read live off the
      -- board rather than off the candidate -- Bloodthirst's and
      -- ActOnPermanents's posture, and what makes `readsApplier` answer False
      -- for this arm.
      --
      -- NO CONDITION asked here. Rule 702.54a's is Bloodthirst's and lives in
      -- Replacement.admitsEntry; this arm's producer states its own on an "as
      -- long as" clause (CR 611.3a), which Projection.replacementsOf asked
      -- before the row was collected.
      --
      -- EntryRun.ThenByPutter's performer is CR 110.2a's putter instead
      -- (Holder.Putter), Land Equilibrium's "that player ... then sacrifices",
      -- whoever the land enters under (its ruling, 2009-10-01).
      EntryRewrite.RunEffects run effects -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let performer = case run of
              EntryRun.AsEnters -> Projection.controllerOf oid gs
              EntryRun.ThenByPutter -> Map.lookup oid (Scratch.enteringPutters (GameState.scratch gs))
        case performer of
          -- Unreachable, and defensive for the reason riot's arm gives above: the
          -- object is materialized on the battlefield before runEntry, so
          -- controllerOf falls back to its owner. Runs nothing rather than
          -- picking a performer.
          Nothing -> pure (Just event)
          Just controller -> do
            let pending = PendingEntryEffect.MkPendingEntryEffect {PendingEntryEffect.object = oid, PendingEntryEffect.controller = controller, PendingEntryEffect.effects = effects, PendingEntryEffect.run = run, PendingEntryEffect.attacking = False}
            case run of
              EntryRun.AsEnters -> Entry.runEntryEffectNow settle pending
              EntryRun.ThenByPutter -> State.modify' (Entry.queueEntryEffect pending)
            pure (Just event)
      -- CR 614.1c / 614.12: one ability's rewrites, each applied to what the
      -- one before left, inside this one application. CR 614.12's re-check
      -- runs only between applications, so a member that changes the
      -- permanent's characteristics (a land type, CR 305.7) cannot remove the
      -- members after it. A member ending the entry ends the sequence.
      -- multiversal-passage-is-the-chosen-basic-land-type-and-enters-untapped-only-for-2-life
      -- proves it.
      --
      -- An optional sequence ("You may have this land enter tapped. If you do,
      -- ...", Mariposa Military Base) asks the entering permanent's controller
      -- first, and declining applies none of it. NEVER ELIDED, not even for a
      -- permanent already entering tapped:
      -- docs/decisions/if-you-do-after-entering-tapped-asks-what-was-chosen.md.
      -- But an exile of more cards than there are is no option (CR 608.2d; The
      -- Mimeoplasm, 2011-09-22 ruling: "You can't choose to exile just one
      -- creature card"), so it is declined unasked.
      EntryRewrite.InOrder optional rewrites -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let impossible controller member = case member of
              EntryRewrite.ExileFromGraveyard exile -> Replacement.tooFewToExile gs candidate oid controller exile
              _ -> False
        answer <- case (optional, Projection.controllerOf oid gs) of
          (False, _) -> pure OptionalDecision.Exercises
          -- Unreachable, and defensive for the reason riot's arm gives above.
          (True, Nothing) -> pure OptionalDecision.Declines
          (True, Just controller)
            | Foldable.any (impossible controller) rewrites -> pure OptionalDecision.Declines
            | otherwise -> Game.choose (Prompt.ChooseSubstitute (Decide.deciderFor controller gs) controller (ReplacementCandidate.source candidate))
        case answer of
          OptionalDecision.Declines -> pure (Just event)
          OptionalDecision.Exercises ->
            Foldable.foldlM
              ( \proposed member -> case proposed of
                  Nothing -> pure Nothing
                  Just current -> apply settle batch applied batchPrevented candidate {ReplacementCandidate.effect = ReplacementEffect.EntryR (EntryR.MkEntryR entryMatching member)} current
              )
              (Just event)
              rewrites
    -- Unreachable: `applies` admits EntryR only against WouldEnter.
    (ReplacementEffect.EntryR {}, _) -> pure (Just event)
    (ReplacementEffect.DamageR damageR@(DamageR.MkDamageR _ rewrite _ optional _), ProposedEvent.WouldDealDamage de) -> do
      -- CR 615.1a's "you may prevent" (Battletide Alchemist) or CR 614.9's
      -- optional redirection (Blood of the Martyr): the row's controller is
      -- asked as it applies, ZoneChangeR's posture above, unless
      -- they already answered for this source and recipient in the batch
      -- (Replacement.earlierAnswer; an earlier "no" keeps the row out of CR
      -- 616.1's offer, Replacement.declinedEarlier). Declining leaves the event
      -- standing, and `stepChosen` still records the candidate under CR 614.5.
      -- With no controller nobody is asked, nor about a redirection CR 614.9
      -- has made do nothing (Replacement.inertRedirect).
      exercised <-
        if not optional
          then pure True
          else case (ReplacementCandidate.controller candidate, Replacement.earlierAnswer batchPrevented candidate event) of
            (_, Just answered) -> pure answered
            (Nothing, Nothing) -> pure False
            (Just pid, Nothing) -> do
              gs <- State.get
              if Replacement.inertRedirect gs candidate de rewrite
                then pure False
                else do
                  answer <- Game.choose (Prompt.ChoosePrevention (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate) (DamageEvent.source de) (DamageEvent.target de) (DamageEvent.amount de))
                  pure (answer == OptionalDecision.Exercises)
      if not exercised
        then pure (Just event)
        else case rewrite of
          -- CR 615.6: a prevented event never happens -- it is not marked, not
          -- drained, and never recorded, so no deathtouch bit exists for the CR
          -- 704.5h SBA to read.
          --
          -- NOT `consume`: a one-use row is spent at the batch's end, by
          -- resolveDamageBatch, so it meets the rest of its source's instance.
          DamageRewrite.PreventAll -> pure Nothing
          -- CR 122.1c: "prevent that damage and remove a shield counter from it".
          -- The whole event goes, whatever its amount, and the counter comes off
          -- once for the batch (Replacement.shieldsApplied), so the row stands for
          -- the batch's other events.
          DamageRewrite.PreventRemovingShieldCounter -> pure Nothing
          -- Rock Hydra: one counter and 1 damage at a time, as far as the counters go.
          -- Taken here rather than by a CR 615.5 rider, whose removal waits for the
          -- batch's end and whose "that much" is 0 for unpreventable damage
          -- (`applyInertly`). `Replacement.ceilingLeft` refuses a row with no counter.
          DamageRewrite.PreventRemovingCounters kind -> do
            gs <- State.get
            let source = ReplacementCandidate.source candidate
                amount = DamageEvent.amount de
                prevented = min (Projection.counterCount kind source gs) amount
            Counters.removeCounters (ReplacementCandidate.controller candidate) source kind prevented
            if prevented >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - prevented}))
          -- CR 615.7's shield covers as much of THIS event as it has left, and
          -- whatever it could not cover survives as a smaller event of the same
          -- source, recipient and riders. Nothing when it covered all of it, which
          -- is CR 615.6: a prevented event never happens.
          --
          -- No choice is made here, and none is owed: within one event CR 615.7
          -- leaves nothing to decide, since the prevention is neither optional nor
          -- divisible by anyone's say-so. The choice the rule DOES describe -- how
          -- much of the shield each of several simultaneous events gets -- is asked
          -- one level up, in resolveDamageBatch, and arrives here as an event
          -- already cut to that share (Replacement.partialCoverage).
          --
          -- NOT `consume`. That spends a row per APPLICATION, while CR 615.7's unit
          -- is the amount of damage rather than the number of events or sources
          -- dealing it. `setShield` writes the remainder back and drops the row at 0.
          DamageRewrite.PreventNext remaining -> do
            let amount = DamageEvent.amount de
                -- Both subtractions below are total on Natural: `prevented` is a min
                -- of the two operands, so it is no greater than either.
                prevented = min remaining amount
            Replacement.setShield (ReplacementCandidate.identity candidate) damageR (DamageRewrite.PreventNext (remaining - prevented))
            if prevented >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - prevented}))
          -- CR 615.10's static shield with an amount that SURVIVES rather than one
          -- that is stopped -- Temple Altisaur's "prevent all but 1 of that damage".
          -- The event shrinks to the smaller of the two, so an event already at or
          -- under the floor is handed back untouched and `preventionBy` reports no
          -- prevention of it, which is CR 615.13's own condition.
          --
          -- No `setShield` and no arithmetic written back: CR 615.10's shields are
          -- deliberately not reduced, applying separately to each event. What the
          -- row already let through of this source's damage to this recipient in
          -- the batch comes off the floor instead (Replacement.floorLeft), proved by
          -- the scenario
          -- temple-altisaur-lets-1-of-earthquake-through-once-though-pariah-adds-to-it.
          --
          -- A one-use row (Forcefield's next instance) is spent only when it
          -- shrank the event: CR 609.7b, "if for any reason the shield prevents no
          -- damage ... the shield isn't used up". That spend waits for the batch's
          -- end, PreventAll's, and reads the shrinkage `preventionBy` records. A
          -- static row has no use to spend.
          DamageRewrite.PreventAllBut surviving -> do
            let left = min (Maybe.fromMaybe surviving (Replacement.floorLeft batchPrevented candidate event)) (DamageEvent.amount de)
            if left == 0
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = left}))
          -- CR 702.64a: absorb's ceiling on what is STOPPED, the arm above read from
          -- the other end -- "prevent N of that damage", so what survives is the
          -- remainder rather than a floor. An event at or under the ceiling is
          -- prevented whole, which is CR 615.6.
          --
          -- No `setShield` and no arithmetic written back, for CR 615.10's reason one
          -- rule over: CR 702.64b renews the ceiling per source and per time, so a
          -- countdown's remainder would be the wrong state to keep. What the row
          -- already stopped of this source's damage to this recipient (to any, for
          -- a CeilingSpan.AcrossRecipients row) in the batch comes off the ceiling
          -- instead (Replacement.ceilingLeft), proved by the
          -- scenario lymph-sliver-absorbs-1-of-earthquake-once-though-pariah-adds-to-it.
          --
          -- The ceiling is read HERE, as this event would happen (CR 615.1), against
          -- the row's own context: Shield of the Avatar's "creatures you control" is
          -- the candidate controller's, counted afresh for each event.
          DamageRewrite.PreventUpTo _ _ -> do
            gs <- State.gets Game.eventBoard
            Replacement.consume (ReplacementCandidate.identity candidate)
            let amount = DamageEvent.amount de
                -- Total on Natural: `stopped` is a min of the two operands.
                stopped = min (Maybe.fromMaybe 0 (Replacement.ceilingLeft gs batchPrevented candidate event)) amount
            if stopped >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - stopped}))
          -- CR 615.1a / 107.1a: Gisela, Blade of Goldnight's "prevent half that
          -- damage, rounded up". Static like the floor above, so nothing is spent or
          -- written back; what the row already stopped and let through of this
          -- source's damage to this recipient in the batch counts toward the whole
          -- it halves (Replacement.halfLeft), proved by the scenario
          -- gisela-blade-of-goldnight-halves-the-whole-when-pariah-lands-after-her-wurm-settled.
          DamageRewrite.PreventHalf rounding -> do
            let amount = DamageEvent.amount de
                -- Total on Natural: `halfLeft` is at most the event's amount.
                stopped = Replacement.halfLeft rounding batchPrevented candidate de
            if stopped >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - stopped}))
          -- CR 614.1a: Furnace of Rath's "it deals double that damage ... instead",
          -- and Galvanic Blast's "4 damage instead" (Scaling.Exactly). Through the
          -- same `scale` the counter and token rewrites use, so a doubling means
          -- one thing across every event class. Only the AMOUNT is rewritten, and
          -- that is the rule rather than economy: a replaced damage event keeps
          -- its source, its recipient and every deal-time rider it was proposed
          -- with.
          --
          -- A one-use row (Impulsive Maneuvers' "the next time") is spent as the
          -- batch ends, not here, so it meets the rest of its source's instance,
          -- PreventAll's reading:
          -- docs/decisions/whether-a-one-use-doubling-covers-every-event-of-its-instance.md.
          DamageRewrite.Scale scaling -> do
            Replacement.holdUse (ReplacementCandidate.identity candidate)
            gs <- State.gets Game.eventBoard
            pure (Damage.dealing de {DamageEvent.amount = Replacement.scale gs candidate scaling (DamageEvent.amount de)})
          -- CR 614.9: a redirection effect replaces the damage's RECIPIENT with
          -- another and nothing else -- "the same damage dealt to another battle,
          -- creature, planeswalker, or player". Every other field rides along for
          -- Scale's reason: a replaced damage event keeps its source, its amount
          -- and every deal-time rider it was proposed with.
          --
          -- The rule's guard says the effect DOES NOTHING, not that it is
          -- inapplicable -- the CR 615.12 distinction `inertPrevention` already
          -- draws -- so a dead destination consumes the candidate, is marked applied
          -- by the loop, and hands the event straight back. Returning Nothing here
          -- would DROP the damage, which is weaker than printed: the rule leaves it
          -- on its original recipient.
          --
          -- A live destination outside the damage source's controller's range is
          -- the other answer: CR 801.13a's "that portion of the event does
          -- nothing", so the redirected damage is dealt to no one
          -- (Replacement.sourceReaches).
          --
          -- A one-use row (Glarecaster's "the next time") is spent as the batch
          -- ends, Scale's posture, so it moves every simultaneous hit it reaches
          -- (Glarecaster's and Mirrorwood Treefolk's rulings;
          -- docs/decisions/whether-a-one-use-replacement-covers-every-simultaneous-hit.md).
          DamageRewrite.Redirect dest -> do
            Replacement.holdUse (ReplacementCandidate.identity candidate)
            gs <- State.get
            pure $ case Replacement.redirectDestination gs candidate de dest of
              Nothing -> Just event
              Just live -> Damage.redirected gs de live
          -- The arm above with a countdown: Harm's Way moves as much of THIS event
          -- as it has left and writes the rest back, PreventNext's CR 615.7
          -- arithmetic borrowed onto a rule-614 rewrite (that rule governs only
          -- preventions; the redirect's rests on Harm's Way's rulings). The event
          -- arriving here never exceeds
          -- the remainder -- `loop` split anything larger on
          -- Replacement.partialCoverage and sent the residue on as an event of its
          -- own -- so the whole of it moves, and `min` is the guard for the one
          -- route that bypasses the split, a destination CR 614.9's guard has
          -- retired: that one hands the event back unchanged and spends nothing,
          -- CR 609.7b's "if for any reason the shield ... replaces no damage, the
          -- shield isn't used up".
          --
          -- NOT `consume`, for PreventNext's reason: the row is spent in damage
          -- rather than per application, and `setShield` drops it at 0.
          DamageRewrite.RedirectNext remaining dest -> do
            gs <- State.get
            case Replacement.redirectDestination gs candidate de dest of
              Nothing -> pure (Just event)
              Just live -> do
                let moved = min remaining (DamageEvent.amount de)
                Replacement.setShield (ReplacementCandidate.identity candidate) damageR (DamageRewrite.RedirectNext (remaining - moved) dest)
                pure $ Damage.redirected gs de {DamageEvent.amount = moved} live
          -- CR 614.9 with the destination PRINTED rather than baked -- Pariah's
          -- "all damage that would be dealt to you is dealt to enchanted creature
          -- instead". The arm above with `dest` found by description instead of read
          -- off the row, so the rule's guard, the CR 613.1d re-tag and the
          -- unchanged-event answer are all the same three lines
          -- (Replacement.printedDestination).
          --
          -- The Filter is read in the CANDIDATE's Context, which is what makes CR
          -- 303.4b's "enchanted" answerable: the row's source is the Aura, and
          -- Replacement.candidateContext supplies what it is attached to.
          DamageRewrite.RedirectMatching filter_ -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            gs <- State.get
            pure $ case Replacement.printedDestination gs candidate filter_ of
              Nothing -> Just event
              Just live -> Damage.redirected gs de live
          -- CR 614.1a's "instead" with an ACTION rather than an amount or a
          -- destination -- Kill-Suit Cultist's "destroy that creature instead". The
          -- damage event does not happen, which is PreventAll's Nothing above, and
          -- the effects run in its place.
          --
          -- NOT a prevention: the clause never says "prevent" (CR 615.1a), so
          -- `Replacement.prevents` refuses this rewrite, `preventionBy` records no
          -- Parun.Types.Prevention and CR 615.13's trigger never fires.
          --
          -- QUEUED, not run here, for the reason EntryRewrite.RunEffects' arm above
          -- gives: this module is below Parun.Engine.Resolve and cannot run a card's
          -- effects. The environment goes onto the queue with them, since the ability
          -- that installed the row is long gone (CR 400.7); see
          -- Parun.Types.PendingReplacementEffect.
          --
          -- Replacement.insteadBy builds what the row owes for this event, and
          -- Event.Deal.resolveDamageBatch queues it joined with the rest of the
          -- batch's, a static row's as a one-use row's
          -- (docs/decisions/how-many-times-a-preventions-additional-effect-runs.md,
          -- docs/decisions/whether-a-one-use-replacement-covers-every-simultaneous-hit.md;
          -- the scenarios
          -- lichenthrope-beside-vizier-of-remedies-dies-to-two-blockers-in-one-placement-of-counters
          -- and kill-suit-cultist-destroys-once-for-two-simultaneous-hits).
          DamageRewrite.RunEffects _ _ -> do
            Replacement.holdUse (ReplacementCandidate.identity candidate)
            pure Nothing
          -- CR 614.1a / Illusionary Mask: "instead it's turned face up and ... deals
          -- damage, is dealt damage". The row's own permanent turns face up, and the
          -- event goes on unchanged: the loop's next pass re-collects against a
          -- board where it has its abilities back, so a prevention the face-up
          -- creature prints can still meet the same damage. Unchanged includes its
          -- amount, fixed off the face-down 2/2 as the effect was applied (CR
          -- 608.2h), which the modified event keeps (CR 614.6).
          --
          -- `consume` is skipped for the stun arm's reason: the status is the
          -- resource, and turning face up ends it.
          --
          -- The event's riders wait for resolveDamageBatch's asDealt, which reads them
          -- off the face-up source for every event of the batch. A recipient that
          -- turned up needs nothing here: its protection and prevention are rows the
          -- loop's next pass collects (CR 616.2).
          DamageRewrite.TurnFaceUp -> do
            turnFaceUpByStatus (ReplacementCandidate.source candidate)
            pure (Just event)
          -- CR 614.1a: the damage goes on as it was. Reached only out of range
          -- of the second damage's payer: chooseAndApply takes the rest.
          DamageRewrite.AlsoToSourceController -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            pure (Just event)
          -- CR 614.1a / 701.69a: Wolverine, Fierce Fighter's "instead that damage is
          -- dealt, but all other damage already dealt to him is healed". The heal is
          -- a direct write, as Resolve's healArm makes it, and lands here, before
          -- CR 120.3e marks the event, so it spares the damage it rides on. A CR
          -- 510.2 batch settles every event before marking any, so its simultaneous
          -- hits all survive (the scenario
          -- wolverine-fierce-fighter-keeps-both-simultaneous-blockers-damage).
          DamageRewrite.HealSourceFirst -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage (ReplacementCandidate.source candidate) (GameState.objects gs)})
            pure (Just event)
    -- Unreachable: `applies` admits DamageR only against WouldDealDamage.
    (ReplacementEffect.DamageR {}, _) -> pure (Just event)
    -- CR 701.19a / 122.1c / 702.89a / 614.1a: under every arm the DESTRUCTION does not
    -- happen, so nothing downstream of it (a put-into-graveyard, and therefore Rest
    -- in Peace's redirect) ever runs. What each does INSTEAD is all that separates
    -- them: regeneration removes marked damage, taps the permanent and removes it
    -- from combat; a shield counter's removal does none of those; umbra armor
    -- removes the damage and destroys the Aura; a heal removes the damage; and
    -- an instead-effect runs what the card prints.
    (ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ rewrite), ProposedEvent.WouldBeDestroyed oid _ _) -> case rewrite of
      DestructionRewrite.Regenerate rider -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        -- Rule 701.19a's three instructions in the order it prints them: remove
        -- all marked damage, tap it, then remove it from combat. Rule 701.19b's
        -- static form spells out the same three, which is why one arm serves
        -- both. The ORDER is observable now that the middle one records an event
        -- -- a trigger gathered off the tap reads the board as it stands, and
        -- doing the combat removal first would show it a creature already out of
        -- combat.
        --
        -- Three statements rather than one write because `tap` is a Game action;
        -- the funnel is what makes a regeneration a becomes-tapped event like any
        -- other route.
        --
        -- Rule 701.19a's "its controller taps it" names the tapper.
        State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage oid (GameState.objects gs)})
        tapper <- State.gets (Projection.controllerOf oid)
        Foldable.for_ tapper (\who -> tap TapCause.OtherTap who oid)
        State.modify' (Game.removeFromCombat oid)
        -- CR 603.7: what "when it regenerates this way" watches, naming the
        -- resolution that created the shield.
        State.modify'
          ( Record.recordEvent
              ( GameEvent.Regenerated
                  Regenerated.MkRegenerated
                    { Regenerated.permanent = oid,
                      Regenerated.resolution = ReplacementCandidate.choices candidate >>= SourceChoices.resolution
                    }
              )
          )
        -- CR 614.6 / 603.1: the rider is part of the modified event, not a
        -- trigger (it has no "when"), so it runs only when this shield is the
        -- one applied (Debt of Loyalty's rulings of 2008-04-01), queued as
        -- RunEffects' below and after the tap, so the new controller gets the
        -- creature tapped. Proved by
        -- debt-of-loyalty-regenerates-an-opponents-creature-and-takes-it-tapped-for-good
        -- and debt-of-loyalty-waits-while-another-shield-is-used-then-takes-the-creature.
        Monad.unless (Seq.null rider) (Entry.queueInstead PendingOrigin.Ordinary applied candidate oid rider)
        pure Nothing
      -- CR 122.1c: "instead remove a shield counter from it". The destruction does
      -- not happen, and NONE of regeneration's own work above does either --
      -- "removing a shield counter in this way isn't the same as regenerating a
      -- creature", so the permanent keeps its marked damage, its tap state and its
      -- place in combat.
      --
      -- The counter comes off `oid`, which Replacement.applies has already made
      -- this candidate's own source. `consume` is skipped for the damage arm's
      -- reason.
      DestructionRewrite.RemoveShieldCounter -> do
        Counters.removeCounters (ReplacementCandidate.controller candidate) oid CounterKind.Shield 1
        pure Nothing
      -- CR 702.89a: "instead remove all damage marked on it and destroy this
      -- Aura", in that order and with nothing else -- rule 702.89a gives umbra
      -- armor none of regeneration's tap or combat removal, so the enchanted
      -- permanent keeps both.
      --
      -- `oid` is the enchanted permanent and the candidate's SOURCE is the Aura,
      -- which is the whole difference from the two arms above; Replacement.scopes
      -- is what paired them.
      --
      -- The Aura's destruction is QUEUED as RunEffects' below is, so it runs in
      -- the destruction's own event (destroyIn, Sba.checkOnce) and Lich's
      -- Mirror's reset in the same check contests it as it does Crackling
      -- Emergence's sacrifice, on that event's board and by its cause
      -- (asPartOf). Through the `destroy` funnel, so rule
      -- 702.89a's own destruction is itself replaceable (a regeneration shield
      -- on the Aura) and CR 400.7's graveyard incarnation is minted as on any
      -- other road. Parun.ScenarioSpec's cr-616-1-lich-s-mirror-*-hyena-umbra-*
      -- pair proves the contest. PendingOrigin.UmbraArmor has the drain perform
      -- it as the replaced destruction's cause, not as the row's (Hyena Umbra's
      -- ruling of 2024-06-07); data/scenarios/cobra-trap's hyena-umbra
      -- scenarios prove it.
      --
      -- `consume` is skipped for the shield arm's reason: the row is the Aura's
      -- own static ability, which CandidateId.OfPermanent makes a no-op, and the
      -- Aura leaving the battlefield is what takes the row away.
      DestructionRewrite.UmbraArmor -> do
        State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage oid (GameState.objects gs)})
        Entry.queueInstead PendingOrigin.UmbraArmor applied candidate oid Seq.empty
        pure Nothing
      -- CR 614.1a / 701.69a: Pyramids' "remove all damage marked on it
      -- instead", and nothing else -- no tap and no removal from combat, which
      -- are regeneration's (CR 701.19a). `oid` is the printed subject the row's
      -- pattern matched. A resolution's Uses.Once row, spent as regeneration's is;
      -- a permanent's static row (Dr. McCoy) is not spent at all.
      --
      -- Dr. McCoy's "remove all +1/+1 counters from it" comes first, in printed
      -- order; with none of the kind on it, nothing is removed.
      DestructionRewrite.Heal kind -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ kind $ \k -> do
          held <- State.gets (maybe 0 (Map.findWithDefault 0 k . Object.counters) . Game.lookupObject oid)
          Counters.removeCounters (ReplacementCandidate.controller candidate) oid k held
        State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage oid (GameState.objects gs)})
        pure Nothing
      -- CR 614.1a / 614.6: Crackling Emergence's "instead sacrifice this Aura
      -- and that land gains indestructible until end of turn". QUEUED for
      -- DamageRewrite.RunEffects' reason, with `oid` bound under
      -- Binding.sparedPermanent ("that land") and the row's source under
      -- Binding.triggerSource ("this Aura", CR 113.7), and drained inside the
      -- destruction's own event (destroyIn, Sba.checkOnce). No controller,
      -- nobody to perform them; the destruction is replaced all the same.
      DestructionRewrite.RunEffects effects -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Entry.queueInstead PendingOrigin.Ordinary applied candidate oid effects
        pure Nothing
    -- Unreachable: `applies` admits DestructionR only against WouldBeDestroyed.
    (ReplacementEffect.DestructionR _, _) -> pure (Just event)
    -- CR 122.1d: "instead remove a stun counter from it". The untap does not
    -- happen and nothing else does either -- the permanent keeps its tap state,
    -- and rule 122.1d gives it none of regeneration's own work.
    --
    -- The counter comes off `oid`, which Replacement.applies has already made
    -- this candidate's own source. `consume` is skipped for the shield arm's
    -- reason: the counter IS the resource, so spending the row twice off one
    -- counter is what removing the counter already prevents.
    (ReplacementEffect.UntapR (UntapR.MkUntapR _ _ rewrite), ProposedEvent.WouldUntap oid) -> case rewrite of
      UntapRewrite.RemoveStunCounter -> do
        Counters.removeCounters (ReplacementCandidate.controller candidate) oid CounterKind.Stun 1
        pure Nothing
      -- Bewitching Leechcraft's "remove a +1/+1 counter from it instead. If you
      -- do, untap it": the untap that survives is this same event, so CR 614.5
      -- keeps the row off it, and the loop goes on to any other row. With none
      -- of the kind on it, nothing is removed and it stays tapped.
      UntapRewrite.RemoveCounterToUntap kind -> do
        held <- State.gets (fmap (Map.findWithDefault 0 kind . Object.counters) . Game.lookupObject oid)
        case held of
          Just n | n > 0 -> do
            Counters.removeCounters (ReplacementCandidate.controller candidate) oid kind 1
            pure (Just event)
          _ -> pure Nothing
      -- CR 614.1a / 614.6: Edge of Malacol's "put two +1/+1 counters on it
      -- instead": the untap does not happen, and the effects are queued with
      -- `oid` under Binding.sparedPermanent ("it"), DestructionRewrite.RunEffects'
      -- reason. `consume` spends only a resolution's row; a static one is kept.
      UntapRewrite.RunEffects effects -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Entry.queueInstead PendingOrigin.Ordinary applied candidate oid effects
        pure Nothing
    -- Unreachable: `applies` admits UntapR only against WouldUntap.
    (ReplacementEffect.UntapR _, _) -> pure (Just event)
    -- CR 614.1a: the RESIZING arms leave the event standing at a rewritten loss,
    -- which is what makes them composable: CR 616.2's next iteration re-collects
    -- against the rewritten loss, and a second row can act on it again. The two
    -- arms after them cancel instead, and are the exception the resizing pair is
    -- read against.
    --
    -- No arm here touches the DAMAGE, on the CR 120.4c road. By CR 120.4b it has
    -- already been dealt, and Parun.Engine.Damage.applyDamage still gains a
    -- lifelink source's controller every point of it -- "any damage rendered
    -- useless by Worship was still dealt".
    (ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ rewrite), ProposedEvent.WouldLoseLife cause pid n) -> case rewrite of
      -- CR 120.4c: Worship's "reduces it to 1 instead". The rewrite names the
      -- resulting TOTAL and this arm converts it into the event's currency,
      -- reading the player's life LIVE. That is the whole reason the field is a
      -- floor rather than an amount -- Worship's own ruling insists on it: "It
      -- reduces your life total to 1, not the damage to 1."
      --
      -- Saturating at zero covers a player at the floor, or taken below it by
      -- another loss in the same event: this loss takes nothing more. One below it
      -- before the event is not this row's (Replacement.breaches).
      --
      -- The proposed amount is not read, and cannot be needed: Replacement.breaches
      -- has already refused every event this arm would not shrink.
      LifeLossRewrite.LeaveAtLeast floor_ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let life = maybe 0 Player.life (Map.lookup pid (GameState.players gs))
        pure (Just (ProposedEvent.WouldLoseLife cause pid (Integer.toNaturalSaturating (life - toInteger floor_))))
      -- CR 614.1a: Bloodletter of Aclazotz' "they lose twice that much life
      -- instead". The proposed amount IS the whole input here, where the arm above
      -- reads the board: a scaling is stated on the loss and not on the total.
      --
      -- Parun.Engine.Replacement.scale is the shared arithmetic, the one CounterR
      -- uses -- a resized life loss and a resized counter placement differ in what
      -- they resize, not in how.
      LifeLossRewrite.Scaled scaling -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        pure (Just (ProposedEvent.WouldLoseLife cause pid (Replacement.scale gs candidate scaling n)))
      -- CR 614.6 with CR 119.4: Ashiok, Wicked Manipulator's "exile that many
      -- cards from the top of your library instead". A CANCELLING ARM, as
      -- GainInstead below is:
      -- rule 614.6's "if an event is replaced, it never happens", so no life is
      -- lost, no CR 119.4 subtraction is made and no GameEvent.LifeLost is
      -- recorded -- Nothing, not a loss rewritten to nothing. What the payment
      -- COST is unchanged: `canPayLife` still refuses an amount the payer's life
      -- total cannot cover, which is the card's own ruling ("Ashiok's first
      -- ability doesn't allow you to attempt to pay an amount of life greater
      -- than your current life total").
      --
      -- The cards come off CR 109.5's "your" library -- the CANDIDATE's
      -- controller, not the player losing the life, which is why
      -- Replacement.readsApplier answers True for this rewrite alone.
      --
      -- Game.cardsIn is top-first, so `take` off the front is the top `n`, moved
      -- as the ONE modified event CR 614.6 puts in the payment's place: the
      -- scenario
      -- life-replacement/cr-614-6-ashiok-exiles-the-cards-of-one-payment-in-one-event
      -- proves it. Replacement.breaches has already refused a library too short.
      LifeLossRewrite.ExileFromTopOfYourLibrary -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case ReplacementCandidate.controller candidate of
          -- Unreachable: Replacement.breaches refuses a row whose "you" names
          -- nobody, there being no library its clause could measure.
          Nothing -> pure (Just event)
          Just you -> do
            Monad.void (changeZonesTogether settle (fmap (\oid -> (oid, Zone.Exile)) (take (Natural.toIntSaturating n) (Game.cardsIn Zone.Library you gs))))
            pure Nothing
      -- CR 614.6 with CR 729.1a: Strong, the Brutish Thespian's "you gain life
      -- rather than lose life from radiation". THE SECOND ARM THAT CANCELS, the
      -- one above for its reason: the loss never happens, so no life total goes
      -- down and no GameEvent.LifeLost is recorded.
      --
      -- The gain goes through resolveLifeGain, CR 614.1's funnel for the gain
      -- class -- the DrawR arm's GainLife road below and for its reason: the life
      -- this rewrite substitutes is a life gain event like any other, so a
      -- LifeGainR row resizes it.
      --
      -- The seat is the one the EVENT named, which for the producer is CR 109.5's
      -- "you" as well: its pattern is LifeLossPattern's Related You.
      --
      -- CR 609.1 / 614.1: caused as substitutedCause says, of the loss's
      -- cause read live (Game.gainOrDrawCause), WouldLoseLife carrying none.
      LifeLossRewrite.GainInstead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gainCause <- State.gets (Caused.substitutedCause candidate . Game.gainOrDrawCause)
        settled <- resolveLifeGainSpent settle (Step.spentWith candidate applied) gainCause pid n
        Caused.causedBy gainCause (Life.gainLifeTotal pid settled)
        pure Nothing
      -- CR 614.6 with CR 701.27a / 119.5: Enduring Angel's "instead transform
      -- this creature and your life total becomes 3. Then if this creature
      -- didn't transform this way, you lose the game." The loss never happens.
      -- The turn is made here, where its outcome can be read; the life set and
      -- the loss queue behind it (FromGraveyardOrLose's road), so the set is
      -- CR 119.5's gain or loss with every replacement of its own. Both are
      -- CR 109.5's "you", the row's controller, not the teammate whose loss it
      -- replaced: the scenario
      -- cr-810-9a-enduring-angel-replaces-its-controller-s-teammate-s-loss proves
      -- it. A permanent that is neither a double-faced card nor a double-faced
      -- token does not turn (CR 701.27a) and its player loses; a token copy of the Angel is
      -- double-faced (CR 707.8a) and turns to show its back face: data/scenarios'
      -- reflection-of-kiki-jiki-copy-of-enduring-angel-transforms-into-angelic-enforcer
      -- proves it.
      LifeLossRewrite.TransformSourceOrLose total -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        turned <- transformSource (ReplacementCandidate.source candidate)
        replacedLoss <- State.gets Game.gainOrDrawCause
        let you = PlayerRef.Relative PlayerRelation.You
            effects =
              Seq.singleton (Effect.Type.SetLifeTotal (PlayerQuantity.MkPlayerQuantity you (Quantity.Type.Literal (toInteger total))))
                <> (if turned then Seq.empty else Seq.singleton (Effect.Type.LoseGame you))
            queued =
              PendingReplacementEffect.MkPendingReplacementEffect
                { PendingReplacementEffect.effects = effects,
                  PendingReplacementEffect.ifCant = Seq.empty,
                  PendingReplacementEffect.targets = Map.empty,
                  PendingReplacementEffect.controller = Maybe.fromMaybe pid (ReplacementCandidate.controller candidate),
                  PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                  PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                  PendingReplacementEffect.replaced = replacedLoss,
                  PendingReplacementEffect.amount = Nothing,
                  PendingReplacementEffect.spent = Step.spentWith candidate applied
                }
        State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.pendingReplacementEffects = StoredEffects.pendingReplacementEffects (GameState.stored g) |> queued}})
        pure Nothing
    -- Unreachable: `applies` admits LifeLossR only against WouldLoseLife.
    (ReplacementEffect.LifeLossR {}, _) -> pure (Just event)
    -- CR 614.1a / 120.4c: Deification's "instead all but one of those counters
    -- are removed", the floor converted into the event's currency off the live
    -- count, LifeLossRewrite.LeaveAtLeast's arm one event class over. The
    -- damage itself is untouched, as Deification's ruling has it.
    (ReplacementEffect.CounterLossR row, ProposedEvent.WouldLoseCountersToDamage oid kind n) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      let kept = Natural.minusSaturating (Replacement.countersOn kind oid gs) (CounterLossR.leaveAtLeast row)
      pure (Just (ProposedEvent.WouldLoseCountersToDamage oid kind (min n kept)))
    -- Unreachable: `applies` admits CounterLossR only against
    -- WouldLoseCountersToDamage.
    (ReplacementEffect.CounterLossR {}, _) -> pure (Just event)
    -- CR 614.1a: Boon Reflection's "you gain twice that much life instead". The
    -- event is left STANDING at a rewritten gain rather than cancelled, the
    -- resizing loss arms above for their reason: CR 616.2's next iteration
    -- re-collects against it, so a second Boon Reflection quadruples.
    (ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR _ _ rewrite), ProposedEvent.WouldGainLife cause pid n) -> case rewrite of
      -- The proposed amount IS the whole input: a scaling is stated on the gain
      -- and not on the resulting total, so nothing is read off the board.
      -- Parun.Engine.Replacement.scale is the shared arithmetic, LifeLossRewrite's
      -- Scaled arm's.
      LifeGainRewrite.Scaled scaling -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        pure (Just (ProposedEvent.WouldGainLife cause pid (Replacement.scale gs candidate scaling n)))
      -- CR 614.6: Lich's "draw that many cards instead". The gain never
      -- happens, so no life total moves and no GameEvent.LifeGained is
      -- recorded; the player the event named draws through CR 121.2a's
      -- instruction, which Quantum Riddler and Alms Collector reach (CR 616.2),
      -- one card at a time (CR 121.2), each draw replaceable in its own right but
      -- never by this row again (CR 614.5): a Words of Worship gain stands.
      -- Caused as substitutedCause says, of the gain's cause. Held for the rest
      -- of an event the gain is part of (CR 121.7, holdingDraws).
      LifeGainRewrite.DrawInstead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        oweDraw settle (OwedDraw.MkOwedDraw pid n (Caused.substitutedCause candidate cause) (Step.spentWith candidate applied))
        pure Nothing
      -- CR 614.6 with CR 119.3: Tainted Remedy's "loses that much life
      -- instead", LifeLossRewrite.GainInstead's arm the other direction. The
      -- gain never happens; the loss is an effect's (ByEffect), through
      -- resolveLifeLoss, so a LifeLossR row resizes it and the settled amount
      -- is what loseLifeTotal records as GameEvent.LifeLost. Rows already applied
      -- are spent (CR 614.5), kept because the CR states it: no pool card
      -- turns that loss back into a gain. Caused as substitutedCause says, of
      -- the gain's cause.
      LifeGainRewrite.LoseInstead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Caused.causedBy (Caused.substitutedCause candidate cause) $ do
          (settled, _) <- resolveLifeLossSpent settle Nothing (Step.spentWith candidate applied) LifeLossCause.ByEffect pid n
          Life.loseLifeTotal LifeLossCause.ByEffect pid settled
        pure Nothing
    -- Unreachable: `applies` admits LifeGainR only against WouldGainLife.
    (ReplacementEffect.LifeGainR {}, _) -> pure (Just event)
    -- CR 614.6 with CR 614.11: Words of Worship's "the next time you would draw a
    -- card this turn, you gain 5 life instead". The draw NEVER HAPPENS -- no card
    -- leaves the library, no GameEvent.Drew is recorded and CR 121.2's tally does
    -- not move -- so this arm cancels rather than rewriting.
    --
    -- Rule 614.11's first sentence is why the funnel proposes the event before it
    -- looks at the library: the row applies "even if no cards could be drawn
    -- because there are no cards in the affected player's library", so a player
    -- drawing off an empty library gains the life and never attempts the draw CR
    -- 121.4 and CR 704.5b would kill them for.
    --
    -- The life goes to the player the EVENT named, which for the producer in the
    -- pool is the same seat as CR 109.5's "you"; see Parun.Types.DrawRewrite.
    --
    -- CR 609.1 / 614.1: what a rewrite does in the draw's place is the effect of
    -- the row's ability (candidateCause), but a gain or a draw it substitutes
    -- is substitutedCause's, of the replaced draw's cause.
    (ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ rewrite), ProposedEvent.WouldDraw pid drawKind) -> Caused.asRowEffect candidate $ \replaced -> case rewrite of
      -- Through resolveLifeGain, CR 614.1's funnel for the gain class: the life
      -- this rewrite substitutes for the draw is a life gain event like any
      -- other, so a LifeGainR row resizes it. CR 609.1 / 614.1: caused as
      -- substitutedCause says, of the replaced draw's cause.
      DrawRewrite.GainLife n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        let gainCause = Caused.substitutedCause candidate replaced
        settled <- resolveLifeGainSpent settle (Step.spentWith candidate applied) gainCause pid n
        Caused.causedBy gainCause (Life.gainLifeTotal pid settled)
        pure Nothing
      -- CR 400.11c through the same CR 614.6 cancellation: Ring of Ma'rûf's
      -- "instead put a card you own from outside the game into your hand". The
      -- card is minted rather than drawn, so the library is untouched here too.
      --
      -- `Outside.bringInto` is the whole of the road in, the same function
      -- Parun.Engine.Resolve's Effect.FromOutsideTheGame arm calls, so the two
      -- roads cannot drift about what a wish may reach.
      --
      -- The SOURCE handed to it is the candidate's, CR 113.7's source of the
      -- ability that installed the row; for the producer that is the artifact its
      -- own activation cost exiled, and nothing about a card in exile stops a
      -- Filter.Context naming it.
      DrawRewrite.FromOutsideTheGame payload -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Outside.bringInto payload (ReplacementCandidate.source candidate) pid
        pure Nothing
      -- CR 702.52a: "you may instead mill N cards and return this card from
      -- your graveyard to your hand". The "may" is a real choice whenever the
      -- row is offered, so it is a PROMPT and never elided -- rule 702.52b's
      -- short library is `Replacement.stocked`'s refusal instead, which keeps
      -- the row out of CR 616.1's offer rather than asking a question with one
      -- answer.
      --
      -- Declining leaves the event STANDING: the draw happens as proposed, and
      -- `applyChosen` has already recorded the candidate under CR 614.5, so the
      -- row is not offered against this draw again and a second dredger in the
      -- same graveyard still is.
      --
      -- Exercising cancels, the GainLife arm's CR 614.6: no card is drawn and CR
      -- 121.2's tally does not move.
      --
      -- The mill is CR 701.17a's, through `millFrom`, the one mill funnel, so
      -- a watcher cannot tell dredge's mill from any other.
      --
      -- The card returned is the CANDIDATE's source, rule 702.52a's "this card";
      -- Parun.Engine.Replacement.readsSource is what keeps two dredgers in one
      -- graveyard from being elided into one.
      --
      -- Milled FIRST, then returned, which is the rule's own order. The two
      -- cannot collide: the dredger is already in the graveyard, and the mill
      -- takes cards off the front of the library.
      DrawRewrite.Dredge n -> do
        gs <- State.get
        let decider = Decide.deciderFor pid gs
        answer <- Game.choose (Prompt.ChooseDredge decider pid (ReplacementCandidate.source candidate) n)
        case answer of
          OptionalDecision.Declines -> pure (Just event)
          OptionalDecision.Exercises -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            Monad.void (millFrom settle pid n)
            Monad.void (changeZoneReturning settle (ReplacementCandidate.source candidate) Zone.Hand)
            pure Nothing
      -- CR 614.10 / 614.6: Plagiarize's "that player skips that draw and you
      -- draw a card". The draw is cancelled and the row's controller draws in
      -- its place, offered to every row but those already applied (CR 614.5)
      -- -- which is the card's own ruling that targeting yourself does nothing
      -- and loops nowhere. A row with no controller leaves the draw skipped, CR
      -- 614.6's impossible instruction. An instruction (CR 121.2a), so a row on
      -- instructions reaches it (CR 616.1f): the scenario
      -- quantum-riddler-adds-one-to-the-draw-notion-thief-takes proves it.
      --
      -- The draw's kind carries across, so a turn-based draw handed back to its
      -- own player is still the normal draw Chains of Mephistopheles exempts:
      -- Plagiarize's rulings, targeting yourself "will not modify the draw" and
      -- two Plagiarizes "cancel each other out".
      DrawRewrite.YouDraw -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ (ReplacementCandidate.controller candidate) (\you -> Caused.causedBy (Caused.substitutedCause candidate replaced) (drawInstruction settle drawKind (Step.spentWith candidate applied) you 1))
        pure Nothing
      -- CR 614.6: Zur's Weirding's "they reveal it instead. Then any other
      -- player may pay 2 life. If a player does, put that card into its owner's
      -- graveyard. Otherwise, that player draws a card."
      --
      -- That card is revealed (CR 701.20a), then every player but the drawer
      -- is asked in APNAP order, each told the answers before theirs (CR 101.4,
      -- 101.4b), and every player who agreed pays (Dash Hopes' ruling: the
      -- remaining players still get the option). A player who cannot pay is not
      -- asked (CR 118.3), nor one who has left the game (CR 800.4f). An empty
      -- library reveals nothing and still asks (CR 614.11).
      --
      -- Paid, the card goes from the library to the graveyard: not drawn, and not
      -- milled (CR 701.17a's instruction is not printed). Unpaid, the event is
      -- left STANDING, Dredge's declining arm: CR 614.5 keeps this row off it, so
      -- a dredger may still replace the draw (the card's own ruling).
      -- Standing, it keeps its kind: it is still the first card its drawer draws
      -- in the step, which the exception on Chains of Mephistopheles names.
      DrawRewrite.OthersMayPayLife n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let source = ReplacementCandidate.source candidate
            revealed = nextDraw pid gs
            cost = Cost.MkCost Nothing [CostComponent.PayLife (CostAmount.Fixed n)]
            ask earlier payer = do
              now <- State.get
              decision <-
                if Life.canPayLife payer n now
                  then Game.choose (Prompt.ChooseToPay (Decide.deciderFor payer now) payer source PayOffer.InsteadOfDraw cost earlier)
                  else pure PaymentDecision.Declines
              pure (earlier |> (payer, if decision == PaymentDecision.Pays then PayerAnswer.Paid cost Set.empty else PayerAnswer.Declined Set.empty))
        Foldable.traverse_ (Reveal.reveal RevealCause.Ordinary pid) revealed
        answers <- Foldable.foldlM ask Seq.empty (filter (\x -> x /= pid && Foldable.elem x (Game.stillPlaying gs)) (Game.apnapOrder gs))
        let payers = do
              (payer, PayerAnswer.Paid {}) <- Foldable.toList answers
              pure payer
        Foldable.traverse_ (\payer -> payLife settle payer n) payers
        if Foldable.null payers
          then pure (Just event)
          else do
            -- CR 400.7: "that card" is the revealed object, so a card a
            -- replacement on the payment moved away is not chased.
            after <- State.get
            Foldable.for_ revealed $ \oid ->
              Monad.when (Foldable.elem oid (Game.zoneMembers Zone.Library pid after)) (changeZone settle oid Zone.Graveyard)
            pure Nothing
      -- CR 614.6 / 104.3e: Forbidden Crypt's "return a card from your graveyard
      -- to your hand instead. If you can't, you lose the game", and Out of the
      -- Tombs' creature card to the battlefield. The draw never happens, so an
      -- empty library loses nothing by CR 704.5b (CR 614.11).
      --
      -- The drawer picks among the admitted cards (not tokens) in their own
      -- graveyard; with one there is nothing to ask. CR 608.2d: a card that
      -- can't enter the battlefield is not offered.
      --
      -- Forbidden Crypt's ruling makes "can't" cover a return that does not
      -- arrive as well as an empty offer. A card that arrived and has already
      -- left again (Land Equilibrium's sacrifice) was returned, and its id names
      -- nothing (CR 400.7). data/scenarios/out-of-the-tombs proves each.
      --
      -- Moved through changeZonesTogether, so what the entry runs is done
      -- before the next draw (CR 614.11a).
      --
      -- The loss is QUEUED, GameLossR's reason: this module is below the one
      -- that takes a player out of the game. It runs before the next draw of
      -- a sequence (drawSeries, CR 614.11a), an instruction's or one a
      -- replacement makes in a draw's place, and otherwise before the next
      -- instruction or state-based action check. data/scenarios/replacement's
      -- cr-614-11a-forbidden-crypt-s-loss-meets-lich-s-mirror-* prove it.
      DrawRewrite.FromGraveyardOrLose filter_ destination -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let context = Replacement.candidateContext gs candidate
            viewOf = Projection.viewsOf gs
            enterable oid = destination /= Zone.Battlefield || not (EntryRestriction.prohibited oid Zone.Graveyard gs || EntryRestriction.prohibitedArrival (Just pid) oid gs)
            cards = filter (\oid -> Filter.matches context (viewOf oid) filter_ && enterable oid) (Game.cardsIn Zone.Graveyard pid gs)
        picked <- Game.chooseAmong (\decider who pool -> Prompt.ChooseCardInGraveyard decider who (ReplacementCandidate.source candidate) pool Seq.empty) pid cards
        arrived <- fmap Foldable.fold (changeZonesTogether settle (fmap (\oid -> (oid, destination)) (Foldable.toList picked)))
        after <- State.get
        let loss =
              PendingReplacementEffect.MkPendingReplacementEffect
                { PendingReplacementEffect.effects = Seq.singleton (Effect.Type.LoseGame (PlayerRef.Relative PlayerRelation.You)),
                  PendingReplacementEffect.ifCant = Seq.empty,
                  PendingReplacementEffect.targets = Map.empty,
                  PendingReplacementEffect.controller = pid,
                  PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                  PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                  PendingReplacementEffect.replaced = replaced,
                  PendingReplacementEffect.amount = Nothing,
                  PendingReplacementEffect.spent = Step.spentWith candidate applied
                }
            queue g = g {GameState.stored = (GameState.stored g) {StoredEffects.pendingReplacementEffects = StoredEffects.pendingReplacementEffects (GameState.stored g) |> loss}}
        Monad.unless (Foldable.any (\x -> maybe True (== destination) (Game.zoneOf x after)) arrived) (State.modify' queue)
        pure Nothing
      -- CR 614.1a / 701.20a: Abundance's "you may instead choose land or
      -- nonland and reveal cards from the top of your library until you reveal
      -- a card of the chosen kind. Put that card into your hand and put all
      -- other cards revealed this way on the bottom of your library in any
      -- order." Pavel Chekov, First Posting's is "in a random order".
      --
      -- The "may" and the choice are one question, never elided: declining
      -- leaves the event STANDING, Dredge's declining arm and for its reason.
      -- Asked over an empty library too, where declining loses the game by CR
      -- 704.5b and choosing does not (CR 614.11).
      --
      -- Each card is matched on its own CR 613 projection, exploreOne's read in
      -- Parun.Engine.Resolve.Effect. A library with no card of the kind is
      -- revealed whole and nothing reaches the hand (the card's ruling).
      --
      -- The rest go to the bottom in an order the drawer states, asked at two
      -- or more (CR 401.4's count) and answered from the bottom inward, then
      -- moved in reverse, Resolve.Effect.settleArrivals' order. AtRandom
      -- leaves the drawer unasked and shuffles the two or more instead,
      -- KeepOneOfTopThenDraw's random order below. The whole
      -- rewrite runs before this call returns, which is CR 614.11a for a
      -- sequence of draws.
      DrawRewrite.RevealUntilChosenKind selection -> do
        gs <- State.get
        answer <- Game.choose (Prompt.ChooseLandOrNonland (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate))
        case answer of
          Nothing -> pure (Just event)
          Just kind -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            let isLand oid = Set.member CardType.Land (Filter.cardTypes (Projection.viewOfObject oid gs))
                wanted oid = case kind of
                  LandOrNonland.Land -> isLand oid
                  LandOrNonland.Nonland -> not (isLand oid)
                (passed, rest) = List.break wanted (Game.cardsIn Zone.Library pid gs)
                found = Maybe.listToMaybe rest
            Foldable.traverse_ (Reveal.reveal RevealCause.Ordinary pid) (passed <> Maybe.maybeToList found)
            Foldable.for_ found (\oid -> changeZone settle oid Zone.Hand)
            ordered <- case (passed, selection) of
              (_ : _ : _, CardSelection.ByChoice) -> do
                asked <- State.get
                order <- Game.choose (Prompt.ArrangeLibraryArrivals (Decide.deciderFor pid asked) pid LibraryPosition.Bottom passed)
                pure (Game.permute passed order)
              (_ : _ : _, CardSelection.AtRandom) -> Game.honourShuffle passed <$> Game.ask (Prompt.Shuffle passed)
              _ -> pure passed
            Foldable.for_ (reverse ordered) $ \oid ->
              changeZoneAttaching settle Nothing Set.empty oid Zone.Library LibraryPosition.Bottom Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty
            pure Nothing
      -- CR 614.1a: Alhammarret's Archive's "draw two cards instead". The draw is
      -- cancelled (CR 614.6) and an instruction to draw N made by the player the
      -- EVENT named (CR 121.2a), offered to every row but those already applied
      -- here (CR 614.5): a second Archive doubles each, so two draw four (its
      -- ruling), and Alms Collector, never offered the one-card instruction this
      -- draw belongs to, takes the two (CR 616.2).
      DrawRewrite.DrawInstead n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Caused.causedBy (Caused.substitutedCause candidate replaced) (drawInstruction settle DrawKind.Other (Step.spentWith candidate applied) pid n)
        pure Nothing
      -- CR 614.1a / 701.9a: Chains of Mephistopheles' "that player discards a
      -- card instead. If the player discards a card this way, they draw a card.
      -- If the player doesn't discard a card this way, they mill a card." The
      -- discarder chooses among two or more cards (CR 701.9b). The inner draw is
      -- a new instruction, `DrawInstead`'s CR 614.5 posture: a second Chains
      -- applies to it, this one does not (its ruling), and a Quantum Riddler whose
      -- condition the discard met does (CR 616.2). The mill is Dredge's above.
      --
      -- CR 609.1: the discard and the mill are an effect, never a cost, so
      -- Spiritual Focus sees who caused the discard.
      DrawRewrite.DiscardThenDrawOrMill -> do
        let asEffect = Caused.payingOnResolution False
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        -- Where the rules leave nothing to ask, don't prompt: a discard CR
        -- 101.2 refuses (Tamiyo, Collector of Tales) has no card to choose.
        let held = filter (not . Caused.causedActProhibited CausedAct.Discard pid gs gs) (Game.cardsIn Zone.Hand pid gs)
        picked <- case held of
          [] -> pure Nothing
          [only] -> pure (Just only)
          _ -> do
            answer <- Game.choose (Prompt.ChooseDiscard (Decide.deciderFor pid gs) pid held 1 Seq.empty)
            pure (Maybe.listToMaybe (filter (\x -> Foldable.elem x held) answer <> held))
        discarded <- asEffect (maybe (pure Seq.empty) (discardReturning settle DiscardCause.ByEffect Nothing pid) picked)
        if Foldable.null discarded
          then asEffect (Monad.void (millFrom settle pid 1))
          else Caused.causedBy (Caused.substitutedCause candidate replaced) (drawInstruction settle DrawKind.Other (Step.spentWith candidate applied) pid 1)
        pure Nothing
      -- CR 614.1a / 701.20e: Aladdin's Lamp and Scion of Halaster. Run here rather
      -- than queued, so the inner draw is offered only to the rows CR 614.5 leaves
      -- it (a second Lamp, the card's ruling; never an Archive that made this
      -- draw), and done before this call returns (CR 614.11a). The looker and the
      -- drawer are the seat the EVENT named, GainLife's reason. CR 614.11 draws
      -- off an empty library too. The look reads cards (CR 108.2), past a token
      -- waiting on CR 704.5d. The inner draw is a new instruction (CR 121.2a),
      -- `DrawInstead`'s posture, kept because the CR states it: no board observes
      -- it, since the look changes no hand size Quantum Riddler reads, and one
      -- card is under Alms Collector's threshold.
      -- See docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md.
      DrawRewrite.KeepOneOfTopThenDraw keep -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let source = ReplacementCandidate.source candidate
            count = case keep of
              KeepOneOfTop.BottomOthers quantity -> maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) (Replacement.candidateContext gs candidate) gs source quantity)
              KeepOneOfTop.GraveyardOther -> 2
            looked = List.genericTake count (Game.cardsIn Zone.Library pid gs)
            bottom oid =
              changeZoneAttaching settle Nothing Set.empty oid Zone.Library LibraryPosition.Bottom Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty
        Foldable.traverse_ (Reveal.look pid) looked
        chosen <- Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who source) pid looked
        let rest = filter ((/= chosen) . Just) looked
        case keep of
          -- The chosen card is the one kept: it stays where it is, on top once
          -- the rest have gone.
          KeepOneOfTop.BottomOthers _ -> do
            ordered <- case rest of
              _ : _ : _ -> Game.honourShuffle rest <$> Game.ask (Prompt.Shuffle rest)
              _ -> pure rest
            Foldable.for_ (reverse ordered) bottom
          -- The chosen card is the one binned, the instruction's first half, so a
          -- lone card goes to the graveyard (CR 608.2c, 609.3; Akal Pakal's
          -- ruling reads the same sentence so). The other stays on top, noted as
          -- put there so that a binning that shuffles the library instead
          -- (Darksteel Colossus) leaves it out (CR 701.24g).
          KeepOneOfTop.GraveyardOther -> Record.arrivingTogether $ do
            State.modify' (Record.noteArrival pid (ArrivalEnd.IntoLibrary LibraryPosition.Top) (Seq.fromList rest))
            Foldable.for_ chosen (\oid -> changeZone settle oid Zone.Graveyard)
        Caused.causedBy (Caused.substitutedCause candidate replaced) (drawInstruction settle DrawKind.Other (Step.spentWith candidate applied) pid 1)
        pure Nothing
      -- CR 614.10: Island Sanctuary's "instead you may skip that draw. If you do,
      -- [these effects]". The decider is the drawer, Dredge's posture; declining
      -- leaves the event STANDING for the same reason, and a draw off an empty
      -- library is still offered (CR 614.11). Skipped, the effects are queued, the
      -- PlaneswalkRewrite.RunEffects arm's reason.
      --
      -- CR 614.1a / 614.6: Words of Waste's "each opponent discards a card
      -- instead" has no "may", so nobody is asked and the draw never happens;
      -- data/scenarios/replacement's cr-614-1a-words-of-waste-* proves it.
      --
      -- CR 113.7: the source of the spell or ability causing the draw is bound
      -- under Binding.causingSource, Unpredictable Cyclone's "the cycled card".
      -- CR 614.6: the would-be drawer under Binding.triggerPlayer and the card
      -- the draw would have taken, if any, under Binding.undrawnCard, Uba Mask's
      -- "that player exiles that card".
      --
      -- CR 614.5: the queued effects carry the rows spent on the draw
      -- (Step.spentWith), so Blood Scrivener's own two draws are not offered
      -- to it; data/scenarios/blood-scrivener-* prove it.
      --
      -- CR 113.7: the replacing source under Binding.triggerSource, Pursuit of
      -- Knowledge's "this enchantment"; data/scenarios/pursuit-of-knowledge-* prove it.
      DrawRewrite.RunEffects optional effects -> do
        gs <- State.get
        let causedFrom =
              maybe id (Map.insert Binding.causingSource . Set.singleton . Recipient.ToObject . Cause.source) replaced
                . maybe id (Map.insert Binding.undrawnCard . Set.singleton . Recipient.ToObject) (nextDraw pid gs)
                . Map.insert Binding.triggerPlayer (Set.singleton (Recipient.ToPlayer pid))
                . Map.insert Binding.triggerSource (Set.singleton (Recipient.ToObject (ReplacementCandidate.source candidate)))
        answer <-
          if optional
            then Game.choose (Prompt.ChooseSubstitute (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate))
            else pure OptionalDecision.Exercises
        case answer of
          OptionalDecision.Declines -> pure (Just event)
          OptionalDecision.Exercises -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            Foldable.for_ (ReplacementCandidate.controller candidate) $ \controller ->
              State.modify' $ \g ->
                g
                  { GameState.stored =
                      (GameState.stored g)
                        { StoredEffects.pendingReplacementEffects =
                            StoredEffects.pendingReplacementEffects (GameState.stored g)
                              |> PendingReplacementEffect.MkPendingReplacementEffect
                                { PendingReplacementEffect.effects = effects,
                                  PendingReplacementEffect.ifCant = Seq.empty,
                                  PendingReplacementEffect.targets = causedFrom (ReplacementCandidate.slots candidate),
                                  PendingReplacementEffect.controller = controller,
                                  PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                                  PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                                  PendingReplacementEffect.replaced = replaced,
                                  PendingReplacementEffect.amount = Nothing,
                                  PendingReplacementEffect.spent = Step.spentWith candidate applied
                                }
                        }
                  }
            pure Nothing
    -- Unreachable: `applies` admits DrawR only against WouldDraw.
    (ReplacementEffect.DrawR {}, _) -> pure (Just event)
    -- CR 121.2a with CR 614.6: Alms Collector's "if an opponent would draw two or
    -- more cards, instead you and that player each draw a card". The INSTRUCTION is
    -- replaced outright rather than resized, so this arm cancels and performs the
    -- two draws itself.
    --
    -- Cancelling is what CR 121.6c asks for as well as CR 614.6: a draw effect's
    -- additional action ("draw three cards, then reveal them") is not performed on
    -- cards drawn as a result of the replacement, and Parun.Engine.Resolve binds its
    -- slot from what the instruction returns -- nothing, once the event is gone.
    --
    -- CR 121.2c orders the two draws: the active player performs all of theirs
    -- first, then each other player in turn order. `apnapOrder` supplies the order
    -- and the filter the membership, Resolve's Effect.Draw arm's shape. A row whose
    -- controller has left the game draws nobody the extra card and the instructed
    -- player still draws one, which is CR 614.6's "instructions that can't be
    -- carried out are simply ignored"; the same filter collapses the two to one
    -- draw where the row's controller IS the instructed player, which the pool's
    -- one producer never is -- its pattern is ControllerRelation.Related Opponent.
    --
    -- Each of these is an instruction to draw a card (CR 121.2a), so Quantum
    -- Riddler's "if you would draw one or more cards" reaches it unless it already
    -- applied to the event this replaces (CR 614.5), and CR 616.1g's inner events
    -- still raise their own WouldDraw, so a per-draw row (Words of Worship) still
    -- applies to them.
    (ReplacementEffect.DrawCountR (DrawCountR.MkDrawCountR _ _ rewrite), ProposedEvent.WouldPerform PlayerInstruction.DrawCards _ pid _) -> case rewrite of
      DrawCountRewrite.EachDrawOne -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let drawers = filter (\p -> p == pid || Just p == ReplacementCandidate.controller candidate) (Game.apnapOrder gs)
            drawCause = Caused.substitutedCause candidate (Scratch.causing (GameState.scratch gs))
        Foldable.for_ drawers $ \drawer -> Caused.causedBy drawCause (drawInstruction settle DrawKind.Other (Step.spentWith candidate applied) drawer 1)
        pure Nothing
    -- Unreachable: `applies` admits DrawCountR only against a draw instruction.
    (ReplacementEffect.DrawCountR {}, _) -> pure (Just event)
    -- CR 614.1a: a resized instruction is left STANDING at its new count rather
    -- than cancelled, the LifeGainR arm above for its reason: CR 616.2's next
    -- iteration re-collects against it, so a second Bruvac the Grandiloquent
    -- quadruples a mill and a second Tekuthal, Inquiry Dominus a proliferate, and
    -- CR 614.5 keeps THIS row off the modified event it just made. The seat is
    -- the one the EVENT named -- rule 701.17a's "that player" is the milling player,
    -- never the row's controller.
    --
    -- The proposed count IS the whole input: the scaling is stated on the
    -- instruction and not on a library, so nothing is read off the board. CR
    -- 701.17b's "as many as possible" is applied where the cards are taken, not
    -- here, so a doubled mill exceeding the library is not clamped yet.
    --
    -- Eligeth, Crossroads Augur's "draw that many cards instead" cancels the
    -- instruction (CR 614.6) -- for a scry, no CR 701.22d event -- and draws
    -- through CR 121.2a's instruction, so a draw replacement still gets its say
    -- (CR 616.2).
    (ReplacementEffect.InstructionR row, ProposedEvent.WouldPerform {}) -> performRewritten settle candidate event (InstructionR.rewrite row)
    -- CR 705.1 / 614.1a: Krark's Thumb's "instead flip two coins and ignore
    -- one", applied to EACH coin of the flip -- its ruling's "this replaces each
    -- individual coin flip" -- so a second Thumb leaves four coins of which one
    -- is kept. Left STANDING, the WouldPerform arm above and for its reason.
    -- Which coin is ignored is not decided here: `Flip.flipSettled` flips
    -- them all and asks the flipper which face to keep, the order the Thumb's
    -- own ruling requires -- "you will know the results of all simultaneous
    -- flips before choosing which to ignore".
    --
    -- Pokey, the Scallywagg's "you may instead roll a d20" (CR 614.6): each
    -- coin becomes a d20 IN THIS LOOP rather than in an event proposed apart,
    -- so CR 616.2 offers the roll to Pixie Guide, CR 614.5 keeps every row
    -- already applied off it -- Pokey's ruling, "the nonsense stops there" --
    -- and a flip row such as Krark's Thumb no longer applies to it. The Thumb's
    -- extra coins become extra dice, of which one is still kept. One "you may"
    -- for the whole event:
    -- docs/decisions/whether-pokeys-swap-is-one-choice-for-the-units-a-replacement-added.md.
    -- `proposeFlips` throws the roll it settles to and reads the face back.
    (ReplacementEffect.InstructionR row, ProposedEvent.WouldThrow throw) -> case InstructionR.rewrite row of
      InstructionRewrite.Scaled scaling -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        pure (Just (ProposedEvent.WouldThrow throw {Throw.units = fmap (Replacement.scale gs candidate scaling) (Throw.units throw)}))
      -- Unreachable: the same lint admits DrawInstead on a scry alone,
      -- ReturnSourceInstead on a learn alone, and PerformFirst and SetTo on an
      -- instruction a WouldPerform carries.
      InstructionRewrite.DrawInstead -> pure (Just event)
      InstructionRewrite.PerformFirst _ -> pure (Just event)
      InstructionRewrite.SetTo _ -> pure (Just event)
      InstructionRewrite.ReturnSourceInstead -> pure (Just event)
      InstructionRewrite.RollD20Instead -> do
        exercised <- Flip.substitutes candidate
        pure . Just $
          if not exercised
            then event
            else ProposedEvent.WouldThrow throw {Throw.kind = ThrowKind.Dice 20, Throw.instead = True}
    -- Unreachable: `applies` admits InstructionR only against an instruction.
    (ReplacementEffect.InstructionR {}, _) -> pure (Just event)
    -- CR 706.1 / 614.1a: Pixie Guide's "instead roll that many dice plus one and
    -- ignore the lowest roll", and Ichor Elixir's "ignore one" of planar dice.
    -- The event is left STANDING with one more die and
    -- one more ignore rather than cancelled, the InstructionR arm above for its
    -- reason: CR 616.2's next iteration re-collects against it, so a second such
    -- row adds a second die and a second ignore -- and CR 614.5 is what keeps
    -- THIS row off the modified event it just made.
    --
    -- WHICH roll is ignored is not decided here. The rewrite says how many dice
    -- the instruction throws and how many go, and
    -- Resolve.Effect.throwSettled throws them all before Parun.Engine.Dice.ignoreLowest
    -- takes any -- the order CR 706.6 requires, since neither the lowest roll
    -- nor the one its roller would drop is known until every die has come up.
    (ReplacementEffect.DieRollR (DieRollR.MkDieRollR _ rewrite), ProposedEvent.WouldThrow throw) -> case rewrite of
      DieRollRewrite.ExtraIgnoring _ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        pure
          ( Just
              ( ProposedEvent.WouldThrow
                  throw
                    { Throw.units = Throw.units throw |> 1,
                      Throw.ignored = Throw.ignored throw + 1
                    }
              )
          )
      -- The mirror of InstructionRewrite.RollD20Instead above, and for its
      -- reason: Pokey's "you may instead flip a coin" leaves a flip standing in
      -- this loop, a coin for each d20 and Pixie Guide's ignored die an ignored
      -- coin, which Krark's Thumb may then resize; `proposeDiceRoll` flips it
      -- and reads the results back. One "you may" for every d20 of the event,
      -- the same decision.
      DieRollRewrite.FlipCoinInstead -> do
        exercised <- Flip.substitutes candidate
        pure . Just $
          if not exercised
            then event
            else ProposedEvent.WouldThrow throw {Throw.kind = ThrowKind.Coins, Throw.instead = True}
    -- Unreachable: `applies` admits DieRollR only against WouldThrow.
    (ReplacementEffect.DieRollR {}, _) -> pure (Just event)
    -- The InstructionR arm's rewrites, for a row judging the permanent:
    -- Steamflogger Boss's "it assembles two Contraptions instead" leaves the
    -- event STANDING at a doubled count, Leader, Super-Genius's draw comes first.
    (ReplacementEffect.PerformerR row, ProposedEvent.WouldPerform {}) -> performRewritten settle candidate event (PerformerR.rewrite row)
    -- Unreachable: `applies` admits PerformerR only against a WouldPerform.
    (ReplacementEffect.PerformerR {}, _) -> pure (Just event)
    -- Unreachable: `applies` admits ManaR against no event (Replacement.manaRewrites).
    (ReplacementEffect.ManaR {}, _) -> pure (Just event)
    -- CR 104.3 / 614.1a: Lich's Mirror's "if you would lose the game, instead
    -- ...". The loss does not happen, and the effects run in its place --
    -- QUEUED, the DamageRewrite.RunEffects arm's reason, and drained before the
    -- next state-based action check (Parun.Types.PendingReplacementEffect).
    (ReplacementEffect.GameLossR (GameLossR.MkGameLossR _ effects), ProposedEvent.WouldLoseGame _) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      -- A row whose source has left names no "you" to perform the effects; the
      -- loss is replaced all the same, RunEffects' answer.
      Foldable.for_ (ReplacementCandidate.controller candidate) $ \controller ->
        State.modify' $ \g ->
          g
            { GameState.stored =
                (GameState.stored g)
                  { StoredEffects.pendingReplacementEffects =
                      StoredEffects.pendingReplacementEffects (GameState.stored g)
                        |> PendingReplacementEffect.MkPendingReplacementEffect
                          { PendingReplacementEffect.effects = effects,
                            PendingReplacementEffect.ifCant = Seq.empty,
                            PendingReplacementEffect.targets = ReplacementCandidate.slots candidate,
                            PendingReplacementEffect.controller = controller,
                            PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                            PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                            PendingReplacementEffect.replaced = Scratch.causing (GameState.scratch g),
                            PendingReplacementEffect.amount = Nothing,
                            PendingReplacementEffect.spent = Step.spentWith candidate applied
                          }
                  }
            }
      pure Nothing
    -- Unreachable: `applies` admits GameLossR only against WouldLoseGame.
    (ReplacementEffect.GameLossR {}, _) -> pure (Just event)
    -- CR 701.6a / 614.1a: Guile's "instead exile that spell and you may play
    -- that card without paying its mana cost". The spell is not countered (its
    -- ruling of 2007-10-01), and the effects are queued with it under
    -- Binding.sparedPermanent ("that spell"), DestructionRewrite.RunEffects'
    -- reason, to run as the countering instruction ends
    -- (Resolve.Effect.applyEffectWith's drain) -- before the rest of the
    -- countering spell resolves, as the same ruling has it.
    (ReplacementEffect.CounteringR (CounteringR.MkCounteringR _ effects), ProposedEvent.WouldCounter countering) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      Entry.queueInstead PendingOrigin.Ordinary applied candidate (Countering.countered countering) effects
      pure Nothing
    -- Unreachable: `applies` admits CounteringR only against WouldCounter.
    (ReplacementEffect.CounteringR {}, _) -> pure (Just event)
    (ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR _ _ rewrite), ProposedEvent.WouldPlaneswalk pid _) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      case rewrite of
        -- Susan Foreman's "look at the top two cards of your planar deck, put
        -- one on the bottom of your planar deck and the other on top, then
        -- planeswalk": the arrangement happens here, and the planeswalk stands
        -- for the rows CR 614.5 has not yet spent.
        PlaneswalkRewrite.ArrangeTopTwo -> do
          Reveal.arrangeTopTwo (ReplacementCandidate.source candidate) pid
          pure (Just event)
        -- Fixed Point in Time's "chaos ensues instead": the planeswalk does not
        -- happen, and the effects are queued, the GameLossR arm's reason.
        PlaneswalkRewrite.RunEffects effects -> do
          Foldable.for_ (ReplacementCandidate.controller candidate) $ \controller ->
            State.modify' $ \g ->
              g
                { GameState.stored =
                    (GameState.stored g)
                      { StoredEffects.pendingReplacementEffects =
                          StoredEffects.pendingReplacementEffects (GameState.stored g)
                            |> PendingReplacementEffect.MkPendingReplacementEffect
                              { PendingReplacementEffect.effects = effects,
                                PendingReplacementEffect.ifCant = Seq.empty,
                                PendingReplacementEffect.targets = ReplacementCandidate.slots candidate,
                                PendingReplacementEffect.controller = controller,
                                PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                                PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                                PendingReplacementEffect.replaced = Scratch.causing (GameState.scratch g),
                                PendingReplacementEffect.amount = Nothing,
                                PendingReplacementEffect.spent = Step.spentWith candidate applied
                              }
                      }
                }
          pure Nothing
    -- Unreachable: `applies` admits PlaneswalkR only against WouldPlaneswalk.
    (ReplacementEffect.PlaneswalkR {}, _) -> pure (Just event)
    -- CR 122.6/614.1: Hardened Scales/Doubling Season scale a counter placement,
    -- every kind of it the pattern matches in this one application (CR 614.5).
    (ReplacementEffect.CounterR counterR, ProposedEvent.WouldPutCounters oid shares) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      let pat = CounterR.matching counterR
          matched = Replacement.matchingShares gs candidate pat (Replacement.matchingCounters pat) shares
      pure (Just (ProposedEvent.WouldPutCounters oid (Replacement.replaceShares gs candidate counterR matched shares)))
    -- CR 122.1: the same rewrite against a player -- Vorinclex, Monstrous Raider's
    -- "on a permanent or player". Through the same `scale`, so the two recipients
    -- cannot disagree about what doubling or halving means.
    --
    -- The event SURVIVES at a scaled count of zero rather than being cancelled
    -- here, so CR 616.2's next iteration still sees it and CR 614.5 still spends
    -- this row; putPlayerCounters is what declines to write a zero.
    --
    -- CR 614.1a / 101.2: Melira, the Living Cure's "and you can't get
    -- additional poison counters this turn" is part of the modified event, so
    -- the bar is installed HERE, as the row applies: every other placement in
    -- the same batch meets it whatever its order (its ruling; putPlayerCounters'
    -- second pass), while this event, already past
    -- putPlayerCounters' prohibition check, is not stopped by it -- so a
    -- Vorinclex applied after it still doubles the one counter. Proved by
    -- data/scenarios/melira-the-living-cure-*.
    (ReplacementEffect.CounterR counterR, ProposedEvent.WouldPutPlayerCounters pid shares) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      before <- State.get
      let pat = CounterR.matching counterR
          matched = Replacement.matchingShares before candidate pat (Replacement.matchingPlayerCounters pat) shares
      Monad.when (CounterR.barsAdditional counterR) . Foldable.for_ (foldMap Map.keysSet matched) $ \kind -> State.modify' (Counters.barPlayerCounters candidate pid kind)
      gs <- State.get
      pure (Just (ProposedEvent.WouldPutPlayerCounters pid (Replacement.replaceShares gs candidate counterR matched shares)))
    -- CR 614.16 at the ENTRY level: the counters this permanent is entering with,
    -- scaled where they sit -- in the pending map, before flushEnteringCounters
    -- places them. The same rewrite as the arm above, one level up, which is what
    -- puts this row in the entry's own CR 616.1 pool.
    --
    -- Map.union is left-biased, so the scaled kinds win and a kind or a putter's
    -- share the pattern did not match is left as it was. Map.adjust rather than insert: an absent id
    -- means nothing is entering, which `applies` has already ruled out.
    --
    -- One entry is ONE event -- CR 122.6 covers a permanent given counters as it
    -- enters, and CR 614.12 lets that rider come from a source other than the
    -- permanent itself -- so CR 614.5's "only one opportunity" spends this row
    -- across EVERY pending kind its pattern matches, here, in this one
    -- application. Parun.ReplacementSpec's Perennation
    -- group is the proof -- a permanent returning with a hexproof counter and an
    -- indestructible counter is asked for exactly ONE order between Doubling
    -- Season and an opponent's Vorinclex, and both kinds land on the side that
    -- one order chose.
    --
    -- Two DIFFERENT entry rows feeding one entry are still one event and still
    -- one opportunity apiece. What a row scales is whatever is PENDING when it
    -- is applied, so a row applied before a later entry row has added its kind
    -- never sees that kind, and CR 616.1f offers it no second turn -- which is
    -- the rule's answer, not a shortcut.
    (ReplacementEffect.CounterR counterR, ProposedEvent.WouldEnter oid) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      let scaled = Replacement.scaleShares gs candidate counterR (Replacement.enteringPutter gs oid) (Replacement.matchingEnteringCounters gs candidate (CounterR.matching counterR) oid)
      State.modify' $ \gs2 ->
        gs2 {GameState.scratch = (GameState.scratch gs2) {Scratch.enteringCounters = Map.adjust (Map.unionWith Map.union scaled) oid (Scratch.enteringCounters (GameState.scratch gs2))}}
      pure (Just event)
    -- Unreachable: `applies` admits CounterR only against the three counter events
    -- above.
    (ReplacementEffect.CounterR {}, _) -> pure (Just event)
    -- CR 614.16: Doubling Season scales token creation. CR 614.1a: Queen Allenal
    -- of Ruadach's "those tokens plus a 1/1 white Soldier creature token are
    -- created instead" appends a lot to the SAME event -- scaled first, then
    -- appended, so a row applied after this one (CR 616.1) scales the Soldier
    -- too, and the creating effect's riders reach it (Queen Allenal's ruling).
    -- data/scenarios/shield-counter's Queen Allenal and Chatterfang racing
    -- Doubling Season scenarios are the proof, both orders.
    --
    -- CR 614.16: an effects-only row scales only the lots an effect makes
    -- (Replacement.reachesLot). A lot this row appends is one, and so is one it
    -- scales, swaps or takes, a cost's before. Proved by the scenarios
    -- turntimber-ranger-wolf-is-doubled-by-anointed-procession-once-mondrak-has-doubled-it,
    -- turntimber-ranger-wolf-divine-visitation-makes-an-angel-is-doubled-by-anointed-procession
    -- and anointed-procession-doubles-the-cost-wolf-its-controller-s-crafty-cutpurse-takes.
    --
    -- CR 614.1a: Ojer Taq, Deepest Foundation's "three times that many of those
    -- tokens" scales only the lots its whatToken matches; another lot of the
    -- same event stays. data/scenarios/ojer-taq-* is the proof.
    --
    -- CR 614.1a: Draconic Visitor's "that many ... are created instead" swaps
    -- each matched lot for the row's card at the same count, in the same event,
    -- so the riders still reach it (its ruling) and a later row scales it. An
    -- unmatched lot stays. The data/scenarios/draconic-visitor-* files are the
    -- proof, the Chatterfang race for the unmatched lot. Jinnie Fay, Jetmir's
    -- Second's "or" is one row offering two cards, its controller choosing one
    -- as it applies; two rows would let CR 614.5 swap the second's card over a
    -- later row's. The data/scenarios/jinnie-fay-* files are the proof, the
    -- Holo-Engineer one for the single row. Academy Manufactor's "one of each"
    -- is one row too, for the same reason: a row per kind would swap the kinds
    -- the others made. The data/scenarios/academy-manufactor-* files are the
    -- proof.
    --
    -- CR 614.1a / 707.2: Mirrormind Crown's "you may instead create that many
    -- tokens that are copies of equipped creature" swaps every matched lot for
    -- a copy of the permanent its Filter names, read in the row's own context
    -- as it applies, CreateCopy's snapshot. Its controller is asked as it
    -- applies, ZoneChangeR's posture, and declining leaves the event standing
    -- with the row recorded under CR 614.5. Nothing to copy leaves it standing
    -- unasked. The data/scenarios/mirrormind-crown-* files are the proof.
    --
    -- One CR 608.2f action creating through several createTokens calls is one
    -- event to the row (Event.together), so its first answer stands for the
    -- rest: EnteringTogether.substitutions, Jinnie Fay's kind included
    -- (data/scenarios/jinnie-fay-s-kind-picked-once-holds-for-every-creation-of-multiversal-incursion.json).
    -- Its place among the rows stands too (inCreationOrder), and so does the
    -- one token a TokenPlus.One added
    -- (queen-allenal-adds-one-soldier-to-clone-legion-s-three-copies).
    --
    -- CR 616.1b / 111.2: Crafty Cutpurse's row changes whose control the event
    -- creates under and leaves its creator, who owns what it makes, every
    -- token a later row adds included:
    -- docs/decisions/who-owns-and-controls-a-token-added-to-a-creation-crafty-cutpurse-took.md.
    (ReplacementEffect.TokenR (TokenR.MkTokenR pat scaling plus underYourControl optional), ProposedEvent.WouldCreateTokens creator controller lots) -> do
      asked <- State.get
      let identity_ = ReplacementCandidate.identity candidate
          who = Maybe.fromMaybe controller (ReplacementCandidate.controller candidate)
          context = Replacement.candidateContext asked candidate
          viewOf = Projection.viewsOf asked
          copyable = case plus of
            -- CR 801.5a: only within the chooser's range, legalCopyTargets'
            -- cut; no scenario limits a range here.
            Just (TokenPlus.InsteadCopies copied) -> Just (filter (\oid -> Filter.matches context (viewOf oid) copied && Projection.objectInRangeGiven (Projection.controlGrants asked) who oid asked) (Set.toAscList (GameState.battlefield asked)))
            Just (TokenPlus.One _) -> Nothing
            Just (TokenPlus.ThatMany _) -> Nothing
            Just (TokenPlus.Instead _) -> Nothing
            Nothing -> Nothing
          answered = Scratch.enteringTogether (GameState.scratch asked) >>= Map.lookup identity_ . EnteringTogether.substitutions
          ask = do
            decision <-
              if copyable == Just []
                then pure OptionalDecision.Declines
                else
                  if optional
                    then Game.choose (Prompt.ChooseSubstitute (Decide.deciderFor who asked) who (ReplacementCandidate.source candidate))
                    else pure OptionalDecision.Exercises
            -- Choose, not target: elided at one candidate (Game.chooseAmong).
            picked <- case (decision, copyable) of
              (OptionalDecision.Exercises, Just offered) -> Game.chooseAmong (\chooser chooses pool -> Prompt.ChoosePermanent chooser chooses (ReplacementCandidate.source candidate) pool Seq.empty Nothing) who offered
              _ -> pure Nothing
            -- CR 614.1a: Jinnie Fay's "or", asked only where it offers two
            -- kinds or more.
            kind <- case (decision, plus) of
              (OptionalDecision.Exercises, Just (TokenPlus.Instead (TokenKinds.OneOf kinds)))
                | Foldable.length kinds > 1 -> Game.choose (Prompt.ChooseTokenKind (Decide.deciderFor who asked) who (ReplacementCandidate.source candidate) (fmap (Face.name . NonEmpty.head . Card.Type.faces) kinds))
              _ -> pure 0
            let remember open = open {EnteringTogether.substitutions = Map.insert identity_ (decision, picked, kind) (EnteringTogether.substitutions open)}
            State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringTogether = fmap remember (Scratch.enteringTogether (GameState.scratch g))}})
            pure (decision, picked, kind)
      (decision, picked, kind) <- maybe ask pure answered
      case decision of
        OptionalDecision.Declines -> pure (Just event)
        OptionalDecision.Exercises -> do
          Replacement.consume identity_
          gs <- State.get
          let matched lot = Replacement.reachesLot pat lot && Replacement.matchesTokenLot gs (Replacement.candidateContext gs candidate) (TokenPattern.whatToken pat) controller lot
              -- Each token of a scaled lot is its own die:
              -- docs/decisions/whether-die-creatures-a-doubled-creation-makes-share-a-die.md.
              scaleLot factor lot
                | matched lot = lot {TokenLot.count = Replacement.scale gs candidate factor (TokenLot.count lot), TokenLot.byEffect = True}
                | otherwise = lot
              scaled = maybe lots (\factor -> fmap (scaleLot factor) lots) scaling
              lotOf card n = TokenLot.MkTokenLot {TokenLot.card = card, TokenLot.copy = Nothing, TokenLot.count = n, TokenLot.byEffect = True, TokenLot.die = Nothing}
              -- A substitute is a different token (CR 614.6): the replaced
              -- token, and the die it would have been, never exist.
              swapFor card copy lot
                | matched lot = lot {TokenLot.card = card, TokenLot.copy = copy, TokenLot.byEffect = True, TokenLot.die = Nothing}
                | otherwise = lot
              appended = case plus of
                Nothing -> scaled
                -- CR 614.5: one for the event, so a later call of the same
                -- CR 608.2f action, already answered, adds none.
                Just (TokenPlus.One card)
                  | Maybe.isNothing answered -> scaled |> lotOf card 1
                  | otherwise -> scaled
                -- Chatterfang's "that many": every matched token the event
                -- would create as this row applies, its own scaling included.
                -- Bilbo's matches only Foods, which two-bilbos-make-twice-as-many-treasures-as-foods proves.
                Just (TokenPlus.ThatMany card) -> scaled |> lotOf card (Foldable.sum (TokenLot.count <$> Seq.filter matched scaled))
                -- An index past the end reads as the first, the prompt's own
                -- reading.
                Just (TokenPlus.Instead (TokenKinds.OneOf kinds)) -> fmap (swapFor (Maybe.fromMaybe (NonEmpty.head kinds) (Maybe.listToMaybe (List.genericDrop kind (NonEmpty.toList kinds)))) Nothing) scaled
                -- A matched lot becomes one lot of each kind at its own count.
                Just (TokenPlus.Instead (TokenKinds.EachOf kinds)) -> scaled >>= \lot -> if matched lot then Seq.fromList (fmap (\card -> swapFor card Nothing lot) (NonEmpty.toList kinds)) else Seq.singleton lot
                -- The token's own card is the copied permanent's, CreateCopy's
                -- pairing. No pick, or a pick with no card behind it, swaps
                -- nothing. The swap drops a replaced copy effect's exceptions:
                -- docs/decisions/whether-a-replaced-copy-effects-exceptions-reach-mirrormind-crowns-copies.md.
                Just (TokenPlus.InsteadCopies _) -> case picked >>= \src -> (,) src <$> Copy.copiedTokenCard src gs of
                  Just (src, card) -> fmap (swapFor card (Just (Copy.copiedToken src gs))) scaled
                  Nothing -> scaled
              took lot = lot {TokenLot.byEffect = True}
              event' =
                if underYourControl
                  then ProposedEvent.WouldCreateTokens creator who (fmap took appended)
                  else ProposedEvent.WouldCreateTokens creator controller appended
          pure (Just event')
    -- Unreachable: `applies` admits TokenR only against WouldCreateTokens.
    (ReplacementEffect.TokenR {}, _) -> pure (Just event)
    -- CR 614.1b / 614.10: a skip is "instead of doing X, do nothing", so the
    -- step, phase or turn simply does not begin. Nothing is done first, unlike
    -- DamageRewrite.PreventAll's sibling arm: a skip has no consequence of its
    -- own to perform before it cancels.
    --
    -- CR 614.10a's arithmetic -- two skip effects mean two occurrences skipped,
    -- one per instance -- falls out of the floating store's SHAPE rather than
    -- out of care taken here. Two Fatigues prepend two ActiveReplacements, and a
    -- list of instances with distinct timestamps cannot coalesce the way a Set of
    -- patterns or a Boolean flag would; Replacement.consume deletes by (source,
    -- timestamp), so it spends exactly the one that applied; and returning
    -- Nothing ENDS the CR 616.1 loop, so no second skip can be spent on the same
    -- step.
    --
    -- The occurrence skipped is the one the PATTERN named, which for Stonehorn
    -- Dignitary is a whole combat phase rather than a step of one. Nothing here
    -- has to know that: Engine.runStep raises the phase question exactly once per
    -- phase, so a whole-phase skip gets exactly one chance to apply.
    --
    -- Eon Hub's PhaseR reaches the same arm and consumes nothing: it is a
    -- permanent's static ability, so its CandidateId is OfPermanent and `consume`
    -- is a no-op for it. It is the store, not this arm, that tells the two apart.
    (ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ PhaseRewrite.Skip), ProposedEvent.WouldBeginPhase _ _) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      pure Nothing
    -- CR 614.10b: Time Vault's "you may skip that turn instead. If you do, untap
    -- this artifact". The row's controller decides (CR 109.5), who is the player
    -- beginning it but for a teammate's row under CR 805.8; declining leaves the
    -- event standing, DrawRewrite.RunEffects' posture. Skipped, the effects wait
    -- for the next step to actually begin (StoredEffects.pendingSkipEffects), where
    -- pendingReplacementEffects' drains would run them at once.
    --
    -- CR 733.3: a skip whose source has one queued already, at the same turns
    -- to come and floating replacement rows, is a repeated state, every seat
    -- between having skipped too; a lap that spent a row (Meditate) is not. The
    -- active player, or the first involved player in turn order from them, must
    -- break the loop, so that player declines unasked; another is still asked.
    -- The active player is the one whose turn last ended
    -- (docs/decisions/who-is-the-active-player-while-a-turn-is-skipped.md).
    (ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ (PhaseRewrite.MaySkipFor effects)), ProposedEvent.WouldBeginPhase _ pid) -> do
      gs <- State.get
      let decider = Maybe.fromMaybe pid (ReplacementCandidate.controller candidate)
          queued = StoredEffects.pendingSkipEffects (GameState.stored gs)
          involved = foldMap (Set.singleton . PendingReplacementEffect.controller . PendingSkipEffect.pending) queued
          fromActive = let (before, after) = List.break (== TurnRegisters.activePlayer (GameState.turn gs)) (Turn.turnOrder gs) in after <> before
          breaker = Foldable.find (\x -> Set.member x involved) fromActive
          floating = Set.fromList (fmap ActiveReplacement.timestamp (StoredEffects.replacements (GameState.stored gs)))
          position = (GameState.extraTurns gs, GameState.turnMarkers gs, floating)
          repeats = Foldable.any (\q -> PendingReplacementEffect.source (PendingSkipEffect.pending q) == ReplacementCandidate.source candidate && (PendingSkipEffect.extraTurns q, PendingSkipEffect.turnMarkers q, PendingSkipEffect.replacements q) == position) queued
      answer <-
        if repeats && breaker == Just decider
          then pure OptionalDecision.Declines
          else Game.choose (Prompt.ChooseSubstitute (Decide.deciderFor decider gs) decider (ReplacementCandidate.source candidate))
      case answer of
        OptionalDecision.Declines -> pure (Just event)
        OptionalDecision.Exercises -> do
          Replacement.consume (ReplacementCandidate.identity candidate)
          State.modify' $ \g ->
            g
              { GameState.stored =
                  (GameState.stored g)
                    { StoredEffects.pendingSkipEffects =
                        StoredEffects.pendingSkipEffects (GameState.stored g)
                          |> PendingSkipEffect.MkPendingSkipEffect
                            { PendingSkipEffect.pending =
                                PendingReplacementEffect.MkPendingReplacementEffect
                                  { PendingReplacementEffect.effects = effects,
                                    PendingReplacementEffect.ifCant = Seq.empty,
                                    -- "this artifact" (Time Vault), Replacement.printedRider's binding.
                                    PendingReplacementEffect.targets = Map.insert Binding.triggerSource (Set.singleton (Recipient.ToObject (ReplacementCandidate.source candidate))) (ReplacementCandidate.slots candidate),
                                    PendingReplacementEffect.controller = decider,
                                    PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                                    PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                                    PendingReplacementEffect.replaced = Scratch.causing (GameState.scratch g),
                                    PendingReplacementEffect.amount = Nothing,
                                    PendingReplacementEffect.spent = Step.spentWith candidate applied
                                  },
                              PendingSkipEffect.extraTurns = GameState.extraTurns gs,
                              PendingSkipEffect.turnMarkers = GameState.turnMarkers gs,
                              PendingSkipEffect.replacements = floating
                            }
                    }
              }
          pure Nothing
    -- Unreachable: `applies` admits PhaseR only against WouldBeginPhase.
    (ReplacementEffect.PhaseR _, _) -> pure (Just event)
    -- CR 614.1e: "as [this permanent] is turned face up, put N counters on it" --
    -- rule 702.37b's megamorph counter and Bubble Smuggler's four +1/+1 counters
    -- alike -- applied WHILE the permanent turns over (CR 708.11) because
    -- performTurnFaceUp raises this event there and nowhere else.
    --
    -- The counters go through putCounters, the CR 122.6 funnel -- so a CR 614.1
    -- counter replacement applies and Hardened Scales sees a megamorph counter
    -- the way it sees a riot one. NOT the pending map the EntryR arms write:
    -- CR 614.1e's turning face up is not an entry, so there is no entry loop
    -- for a row to be ordered in.
    --
    -- The amount is evaluated the same way too, though every row that reaches here
    -- today states its own number: megamorph's Literal 1 and the Smuggler's
    -- Literal 4.
    --
    -- Every kind on the row is placed in this ONE application, the entry arm's
    -- posture (#2314), though both producers write exactly one kind.
    --
    -- The event survives: turning face up is not replaced by the counter, only
    -- accompanied by it, so Just is returned and performTurnFaceUp goes on to
    -- record CR 708.7's event.
    (ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ rewrite), ProposedEvent.WouldTurnFaceUp oid _) -> case rewrite of
      TurnUpRewrite.WithCounters (WithCounters.MkWithCounters counters) -> do
        gs <- State.get
        let viewOf = Projection.viewWithLastKnown oid gs
            context = Replacement.candidateContext gs candidate
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ (Map.toList counters) $ \(kind, quantity) ->
          case Quantity.evaluate viewOf context gs oid quantity of
            Nothing -> pure ()
            Just n -> Monad.when (n > 0) (Monad.void (putOwnCounters oid kind (Integer.toNaturalSaturating n)))
        pure (Just event)
      -- CR 303.4k with CR 614.1e: Gift of Doom's "as this Aura is turned face
      -- up, you may attach it to a creature", applied WHILE the permanent turns
      -- over (CR 708.11) because performTurnFaceUp raises this event there and
      -- nowhere else -- and, decisively for this rule, AFTER it has written the
      -- face-up status. Every characteristic Attach.turnUpHosts reads is
      -- therefore the Aura's "as it would exist if it were face up"; see there.
      --
      -- CR 303.4k's "an object OR PLAYER" is narrowed to objects here, and by the
      -- rule's own conjunction rather than by this engine: the destinations are
      -- what the card's Filter admits, a Filter matches a battlefield permanent,
      -- and the only printing says "a creature".
      --
      -- The "may" is asked FIRST and separately, since declining and finding no
      -- legal host are different states a transcript must tell apart. Declining
      -- leaves the Aura unattached and CR 704.5m buries it on the next
      -- state-based pass, which is a real and quite bad outcome -- so this is
      -- never elided, the ChooseRiot posture.
      --
      -- The event survives either way: turning face up is not replaced by the
      -- attachment, only accompanied by it, so Just is returned and
      -- performTurnFaceUp goes on to record CR 708.7's event.
      TurnUpRewrite.MayAttachTo filter_ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable, and defensive for the ActOnPermanents arm's reason:
          -- the permanent is on the battlefield, so controllerOf falls back to
          -- its owner. Attaches nothing rather than guessing at a player.
          Nothing -> pure (Just event)
          Just controller -> do
            let hosts = Attach.turnUpHosts controller oid filter_ gs
            -- Where the rules leave nothing to ask, don't prompt: with no legal
            -- host the "may" has no exercisable side.
            Monad.unless (Foldable.null hosts) $ do
              decision <- Game.choose (Prompt.ChooseTurnUpAttachment (Decide.deciderFor controller gs) controller oid)
              Monad.when (decision == OptionalDecision.Exercises) $ do
                chosen <- Attach.chooseHost controller oid hosts
                Foldable.traverse_ (attach oid . Recipient.ToObject) chosen
            pure (Just event)
      -- CR 707.4 / 708.11: Vesuvan Shapeshifter's "as this creature is turned
      -- face up, you may choose another creature ... it becomes a copy of that
      -- creature", through the entry arm's own copying process. Nothing enters,
      -- so no batch narrows the offer, and the entry riders (`tapped`,
      -- a clause's `counters`) are not placed:
      -- Parun.EffectLintSpec holds that no turn-up row states them. Applied
      -- after the status write, so a copied creature's own "as this is turned
      -- face up" row is collected on the loop's next pass (CR 616.1f).
      --
      -- CR 607.5: a copy with no duration made as it turns face up brings
      -- abilities of their own acquisition, Effect.BecomeCopy's no-duration
      -- road; one with a duration is named by its row. A REGRESSION FENCE: no
      -- card in data/cards/ turns face up as a copy with no duration.
      TurnUpRewrite.AsCopy asCopy -> do
        made <- Copy.becomeCopyAs Set.empty candidate asCopy oid
        let acquired g =
              let (ts, g1) = Game.freshTimestamp g
               in g1 {GameState.objects = Map.adjust (\o -> o {Object.acquisition = Acquisition.Copied ts}) oid (GameState.objects g1)}
        Monad.when (Maybe.isJust made && Maybe.isNothing (AsCopy.duration asCopy)) (State.modify' acquired)
        pure (Just event)
      -- CR 208.2b / 708.11: Aquamorph Entity's "as this creature is turned face
      -- up, it becomes your choice of", the entry arm's process. Applied after
      -- the status write, so the shape is stamped over the face-up copiable
      -- values CR 708.8 has already restored.
      TurnUpRewrite.ChoiceOf options -> do
        Choice.chooseEntryOptionAs candidate options oid
        pure (Just event)
    -- Unreachable: `applies` admits TurnUpR only against WouldTurnFaceUp.
    (ReplacementEffect.TurnUpR {}, _) -> pure (Just event)
    -- CR 607.2d: an "as this Equipment becomes attached to a creature, choose
    -- ..." ability, through the entry arms' processes. Dinosaur Headdress's
    -- copy (CR 707.2c) lands on the new host; nothing enters, so no batch
    -- narrows the offer. The event survives: the attachment is already written.
    (ReplacementEffect.AttachR (AttachR.MkAttachR _ rewrite), ProposedEvent.WouldBecomeAttached oid) -> case rewrite of
      AttachRewrite.AsCopy asCopy -> do
        Monad.void (Copy.becomeCopyAs Set.empty candidate asCopy oid)
        pure (Just event)
      -- Sanctuary Blade's "choose a color", the entry arm's process.
      AttachRewrite.ChooseQuality quality -> do
        Choice.chooseQualityAs candidate PlayerRelation.You quality oid
        pure (Just event)
    -- Unreachable: `applies` admits AttachR only against WouldBecomeAttached.
    (ReplacementEffect.AttachR {}, _) -> pure (Just event)
    -- CR 701.27i: "as this creature transforms, [do something]", applied while
    -- the permanent transforms because `transformed` raises this event there and
    -- nowhere else. QUEUED for EntryRewrite.RunEffects' reason -- this module
    -- cannot run a card's effects -- and drained before the next instruction
    -- reads the board (Parun.Engine.Resolve.Effect.applyEffectWith) or, off a
    -- resolution, right after the CR 702.145 sweep that turned it, before CR
    -- 704.5m looks (Parun.Engine.Engine). Both the performer and CR 113.7's source are
    -- the transforming permanent, the entry arm's posture, and so is
    -- Binding.triggerSource, "it" (Olag, Ludevic's Hubris's counters). The
    -- event survives: the face is already turned. The drain samples CR 701.27f's
    -- event again once the row has run (resampleTransformed).
    (ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.RunEffects effects)), ProposedEvent.WouldTransform oid) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      -- Nothing is unreachable: the permanent is on the battlefield, so
      -- controllerOf falls back to its owner. Runs nothing rather than guessing.
      Foldable.for_ (Projection.controllerOf oid gs) $ \controller ->
        State.modify' $ \g ->
          g
            { GameState.stored =
                (GameState.stored g)
                  { StoredEffects.pendingReplacementEffects =
                      StoredEffects.pendingReplacementEffects (GameState.stored g)
                        |> PendingReplacementEffect.MkPendingReplacementEffect
                          { PendingReplacementEffect.effects = effects,
                            PendingReplacementEffect.ifCant = Seq.empty,
                            PendingReplacementEffect.targets = Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject oid)),
                            PendingReplacementEffect.controller = controller,
                            PendingReplacementEffect.source = oid,
                            PendingReplacementEffect.origin = PendingOrigin.AsTransforms,
                            PendingReplacementEffect.replaced = Scratch.causing (GameState.scratch g),
                            PendingReplacementEffect.amount = Nothing,
                            PendingReplacementEffect.spent = Step.spentWith candidate applied
                          }
                  }
            }
      pure (Just event)
    -- Shinryu, Transcendent Rival's "choose an opponent", the entry arm's
    -- process.
    (ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.ChoosePlayer relation)), ProposedEvent.WouldTransform oid) -> do
      Choice.choosePlayerAs candidate ChoiceOrdinal.First relation False oid
      pure (Just event)
    -- Unreachable: `applies` admits TransformR only against WouldTransform.
    (ReplacementEffect.TransformR {}, _) -> pure (Just event)
    -- Bow to My Command's "choose an opponent", the transform arm's process.
    (ReplacementEffect.SetInMotionR relation, ProposedEvent.WouldSetInMotion oid) -> do
      Choice.choosePlayerAs candidate ChoiceOrdinal.First relation False oid
      pure (Just event)
    -- Unreachable: `applies` admits SetInMotionR only against WouldSetInMotion.
    (ReplacementEffect.SetInMotionR {}, _) -> pure (Just event)

-- CR 614.1c / 614.12: run the entry loop for an object that has just been
-- materialized on the battlefield, from `origin` (Game.entryOriginOf), the zone
-- it left; Nothing for a token, a conjured card, a meld or a move off the
-- stack.
--
-- The object is in GameState.objects and its zone index BEFORE this runs,
-- because CR 614.12 asks for the permanent's characteristics AS IT WOULD EXIST
-- ON THE BATTLEFIELD -- a projection of the object in the state where it has
-- entered, so the cheapest correct implementation is to put it there and project
-- it normally. Nothing observes the interim object: this finishes before the
-- Moved event is recorded, so no trigger scan and no state-based action can see
-- it.
--
-- Answers Nothing when the object entered, and otherwise why it did not: CR
-- 614.1a's "instead" from an EntryRewrite.PayToEnter arm that could not be
-- paid, or the same "instead" after the "if you can't" of an
-- EntryRewrite.ExileFromGraveyard arm carrying `orGraveyard` -- the two EntryR
-- arms that answer `Nothing` -- or
-- CR 303.4g from seatEnteringAura, or CR 614.6's redirect (EntryRefusal.Diverted).
-- Each caller unmakes the entry, but for a minted object's redirect, which
-- this places.
--
-- `diverting` is the zone the battlefield-bound zone-change redirects read the
-- object leaving: the battlefield for a minted object, which leaves none, and
-- the zone its cards were in for a meld.
--
-- `settle` is drawSeries', for the draws a life payment on entry can become
-- (CR 614.11a), and carries the as-enters effects, what the road notes of the
-- entrant (Settle.entering) and the roll and reflip window of an as-enters flip
-- (Molten Sentry), handed down by every door that moves an object. A door passes
-- Settle.none only where its move cannot become an entry: a state-based action's,
-- a departure's, a mulligan's, ante's and CR 725.1b's exile. The one redirect
-- onto the battlefield in data/cards/ watches a discard (Obstinate Baloth).
--
-- The LIVE board (`Nothing`), even when the zone change containing this entry
-- belongs to a CR 608.2f batch, but for what an earlier instruction of the same
-- event took off it (Game.withDeparted), or an entry of it did (Game.withEntryDeparted): the entering object is not on the
-- pre-batch board at all, and CR 614.12 asks about now rather than about when
-- the containing event began. CR 616.1g recognizes an entry like this as an
-- event CONTAINED within another rather than a second member of the batch, but
-- speaks only to the ORDER the two events' effects are chosen in, not to which
-- board each collects from. CR 614.12 has the entering permanent's own
-- replacement effects apply to it, and the pre-batch board does not hold it;
-- proved by copy/cr-614-12-a-clone-reanimated-by-a-sweep-collects-its-own-copy-effect-from-the-live-board.
runEntry :: Settle.Settle -> Maybe (ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)) -> Maybe Zone.Zone -> Maybe EntryOrigin.EntryOrigin -> Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game (Maybe EntryRefusal.EntryRefusal)
runEntry door seat diverting origin given oid = do
  Settle.entering door oid
  let settle = door {Settle.entering = \_ -> pure ()}
  batch <- State.gets (Game.entryBatch given oid)
  -- CR 113.6 / 614.12: for the span of this loop, the batch's OTHER members are
  -- materialized but not entered, so Parun.Engine.Projection gathers no continuous
  -- effect from their static abilities (see Scratch.enteringBeside). The
  -- subject's own are untouched, because `batch` never holds it. Saved and
  -- restored rather than cleared, since an entry rewrite can reach another entry
  -- -- the ActOnPermanents arm below runs a sacrifice, and RunEffects runs a
  -- card's effects -- and the outer batch has to survive that.
  before <- State.gets (Scratch.enteringBeside . GameState.scratch)
  -- CR 614.12's OTHER half, one field over: the subject is materialized but not
  -- on the battlefield either, so a determination about it counts neither its
  -- siblings nor itself (Projection.boardAsEntering), though it still counts
  -- in `origin`, the zone it left. Restored wholesale below for the reason
  -- `before` is.
  beforeSubjects <- State.gets (Scratch.enteringSubjects . GameState.scratch)
  -- CR 110.2a: who puts the subject there, for the same span (entryPutter),
  -- read before any rewrite (UnderControlOf) hands it to somebody else.
  -- Consumed here, so an entry nested inside this loop is put by its own
  -- door's player.
  beforePutters <- State.gets (Scratch.enteringPutters . GameState.scratch)
  putter <- State.gets (\gs -> fmap (\obj -> entryPutter (Scratch.putting (GameState.scratch gs)) (Object.enteredUnder obj) (Object.owner obj)) (Game.lookupObject oid gs))
  State.modify' (Game.beginEntryEvent batch oid)
  State.modify' (Game.amidEntry origin batch oid)
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringPutters = maybe id (Map.insert oid) putter beforePutters, Scratch.putting = Nothing}})
  since <- State.gets (Bookkeeping.nextTimestamp . GameState.bookkeeping)
  -- The entry undone before it happened: its pending counters dropped, the
  -- continuous effects its rows stored on it forgotten (Carry.forgetSince), and
  -- the "when you do" a copy entry rewrite armed (becomeCopyAs) disarmed (CR
  -- 614.6 / 707.9g; the scenario hallowed-moonlight-stops-a-diverted-copy-s-when-you-do
  -- proves it), so a minted object's caller has nothing left to unwind.
  let abandon :: Game.Type.Game ()
      abandon = do
        Monad.void (Counters.takeEnteringCounters oid)
        State.modify' (Carry.forgetSince since oid)
        State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.delayedTriggers = Seq.filter (\entry -> not (DelayedTrigger.source entry == oid && Trigger.isReflexive entry)) (StoredEffects.delayedTriggers (GameState.stored gs))}})
        State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringBeside = before, Scratch.enteringSubjects = beforeSubjects, Scratch.enteringPutters = beforePutters}})
        State.modify' Game.endEntryEvent
      -- CR 614.17d: which entry prohibitions apply is read off the permanent as
      -- it would exist on the battlefield, which is where it is materialized;
      -- changeZoneAttaching's gate reads the card in its previous zone instead.
      -- Asked BEFORE the loop too, since CR 614.17c lets no other replacement
      -- modify an entry that can't happen, and again AFTER it, since what the
      -- loop applied (Clone's copy, CR 707.5) counts. Each road's `diverting` is
      -- the zone the move is from.
      -- data/scenarios/entry-restriction's Worms of the Earth scenarios prove
      -- it: the Ashaya one the first ask, the Dryad Arbor ones the second.
      barred :: Game.Type.Game Bool
      barred = maybe (pure False) (\from -> State.gets (EntryRestriction.prohibited oid from . Game.entryBoard)) diverting
  barredBefore <- barred
  outcome <-
    if barredBefore
      then pure Nothing
      else (\(settled, _, _, _, shuffles, _, _, _) -> fmap (\event -> (event, shuffles)) settled) <$> loop settle Nothing batch diverting Map.empty Set.empty mempty Nothing Nothing [] Map.empty (ProposedEvent.WouldEnter oid)
  barredAfter <- case outcome of
    Just (ProposedEvent.WouldChangeZone {}, _) -> pure False
    Just _ -> barred
    Nothing -> pure barredBefore
  case outcome of
    _ | barredAfter -> do
      abandon
      pure (Just EntryRefusal.Prohibited)
    Just (ProposedEvent.WouldChangeZone zc _ position _, shuffles) -> do
      abandon
      -- Unprinted: a redirect that shuffles a minted object into a library.
      -- Don't Blink is the pool's only shuffling redirect of an entry
      -- (2026-12-23), and what it takes comes from exile.
      Monad.when (diverting == Just Zone.Battlefield) (Mint.placeDiverted oid (ZoneChange.to zc) position)
      pure (Just (EntryRefusal.Diverted (ZoneChange.to zc) position shuffles))
    _ -> do
      -- Inside the span, so the host sweep sees the subject and its siblings as
      -- materialized but not entered, exactly as the loop's own arms do.
      hosted <- if Maybe.isJust outcome then Entry.seatEnteringAura seat batch oid else pure True
      Counters.flushEnteringCounters oid
      Entry.designateProtector oid
      State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringBeside = before, Scratch.enteringSubjects = beforeSubjects, Scratch.enteringPutters = beforePutters}})
      State.modify' Game.endEntryEvent
      Monad.when (Maybe.isJust outcome && hosted) (Foldable.for_ origin (noteOrigin oid))
      pure $ case outcome of
        Nothing -> Just EntryRefusal.Unpaid
        Just _ -> if hosted then Nothing else Just EntryRefusal.Unhosted

-- CR 614.12 / 608.2f: a member of a simultaneous batch that has moved is still
-- in the zone it left for a later member's entry (Scratch.enteredFrom), kept
-- only while an arrivingTogether scope is open, which a member of a batch is
-- always inside.
noteOrigin :: ObjectId.ObjectId -> EntryOrigin.EntryOrigin -> Game.Type.Game ()
noteOrigin oid from = do
  scoped <- State.gets (Maybe.isJust . Scratch.arrivals . GameState.scratch)
  Monad.when scoped (State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteredFrom = Map.insert oid from (Scratch.enteredFrom (GameState.scratch gs))}}))

-- The single counter-PLACEMENT funnel for an OBJECT recipient (CR 122.6: counters
-- as markers on a permanent -- not to be confused with `Counterspell.counter`, CR 701.6's
-- countering of a spell; Propose.putPlayerCounters is the player's). CR 122.6 makes
-- this the right single seam, since it covers both counters put on a permanent
-- already on the battlefield and counters an object is given as it enters. A zero
-- count after the loop puts nothing on.
--
-- Beside the other change-and-emit funnels of this module. A copy of the body
-- anywhere else would be a second funnel, which is the one thing a funnel must not
-- have; Counters.addEnteringCounters is not one, since it settles nothing and writes
-- nothing -- flushEnteringCounters shares this door's tail instead.
--
-- The CounterCause is the placement's PROVENANCE and nothing else -- who is putting
-- the counters, and whether an effect is what put them. Only a row reads it; see
-- Replacement.matchesPutter.
--
-- ANSWERS how many counters actually landed, which is not what was asked for: CR
-- 614.16 may have grown or erased the placement, and an object that is no longer
-- there takes none. CR 702.100b's and CR 702.149c's "one or more +1/+1 counters"
-- read it at Parun.Engine.Resolve.Arms.Objects's Effect.CounterAndMark arm, and a move of
-- counters reads it to count what crossed.
putCounters :: CounterCause.CounterCause -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
putCounters cause oid kind n = fmap (Foldable.sum . Foldable.concatMap Map.elems) (putCountersTogether Nothing cause [(oid, Map.singleton kind n)])

-- The funnel itself, over every placement one action makes: each permanent named
-- once, with all the kinds it is given (CR 608.2f). One event per permanent, so
-- CR 616.1 orders its rows once and each gets one opportunity over every kind
-- (CR 614.5). Every loop runs before any counter lands, so none reads a board a
-- simultaneous counter has changed. Answers what landed, per placement. Proved by the
-- scenarios unexpected-fangs-orders-doubling-season-and-vorinclex-once-for-both-kinds
-- and m-benga-does-not-double-a-counter-arriving-with-the-ones-that-animate-atmospheric-greenhouse.
--
-- `totalAtMost` is a limit on the total of the settled kind the settled
-- object may reach: PutCounters.totalAtMost's reading, asked after CR 616.1's loop
-- because the loop settles the count it limits, and landing what fits (CR 609.3).
-- A permanent already past the limit takes none and loses none.
--
-- CR 101.2 with CR 122.6: a permanent an effect in force says can't have counters
-- of the kind put on it takes none (Solemnity, Melira, Sylvok Outcast), asked
-- AHEAD of the loop: a placement that can't happen admits only a
-- self-replacement (CR 614.17c), and no CounterR is one, so the loop is skipped
-- whole and Hardened Scales and Doubling Season are never ordered. What left in
-- the same event still says so (Game.eventBoard), proved by the scenario
-- osseous-sticktwister-s-infect-puts-no-counters-on-pariah-s-host-beside-a-sacrificed-solemnity.
--
-- Loyalty on a permanent whose loyalty is its toughness moves that instead,
-- past the loop (Modification.LoyaltyIsToughness).
putCountersTogether :: Maybe Natural.Type.Natural -> CounterCause.CounterCause -> [(ObjectId.ObjectId, Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)] -> Game.Type.Game [Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural]
putCountersTogether totalAtMost cause placements =
  -- Every share, one a replacement made its own included (Replacement.replaceShares).
  -- That inclusion is a fence: no card in the pool reads how many counters a
  -- cost put.
  fmap (fmap (Map.unionsWith (+))) (putSharesTogether totalAtMost (fmap (fmap (Map.singleton cause)) placements))

-- `putCountersTogether` where several players put counters at once, each share
-- under its own cause: teammates' infect damage (CR 510.2). One event per
-- permanent still, so a replacement applies to it once (CR 614.5,
-- Replacement.scaleShares), and one CountersPut per putter.
putSharesTogether :: Maybe Natural.Type.Natural -> [(ObjectId.ObjectId, Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural))] -> Game.Type.Game [Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)]
putSharesTogether totalAtMost placements = do
  resolved <- Traversable.for placements $ \(oid, asked) -> do
    gs <- State.gets Game.eventBoard
    let split = fmap (Map.partitionWithKey (\kind _ -> Counters.loyaltyAsToughness oid kind gs)) asked
        allowed = Map.filter (not . Map.null) (fmap (Map.filterWithKey (\kind _ -> not (CounterRestriction.prohibited CounterAct.Put oid kind gs)) . snd) split)
    settled <- if Map.null allowed then pure Nothing else resolveCounters oid allowed
    pure (oid, fmap fst split, settled)
  board <- State.get
  let capped target = maybe id (\total -> Replacement.reshare board (Just . CounterCause.putter) (\kind n -> min n (Natural.minusSaturating total (already target kind)))) totalAtMost
      already target kind = maybe 0 (Map.findWithDefault 0 kind . Object.counters) (Game.lookupObject target board)
      settling (_, _, settled) = case settled of
        Nothing -> []
        Just (target, shares) -> fmap (\(cause, kinds) -> (cause, target, kinds)) (Map.toAscList (capped target shares))
      pending = fmap settling resolved
  landed <- Counters.settleCounters (fmap (\(cause, target, kinds) -> (CounterCause.putter cause, target, kinds)) (Foldable.concat pending))
  let sharesOf remaining mine =
        let (here, later) = List.splitAt (Foldable.length mine) remaining
         in (later, Map.fromList (zipWith (\(cause, _, _) kinds -> (cause, kinds)) mine here))
      (_, landedShares) = Traversable.mapAccumL sharesOf landed pending
  Traversable.for (zip resolved landedShares) $ \((oid, toughness, _), shares) -> do
    Foldable.for_ toughness . Foldable.traverse_ $ \n -> State.modify' (Counters.moveToughness oid (toInteger n))
    pure (Map.unionWith Map.union toughness shares)

-- CR 122.6a: putCounters with the rule's DEFAULT putter -- "if the effect doesn't
-- specify a player, the object's controller puts those counters on it". Every
-- placement onto the RECEIVING object's own account goes through here. One caller
-- is left: CR 702.37b's megamorph counter, at `apply`'s TurnUpR arm. The entry
-- roads -- CR 614.1c-d's rewrites and a spell's entry riders -- accumulate through
-- Counters.addEnteringCounters and reach this module's tail by the other route,
-- where the flush places each share under this default unless the effect named
-- a player (CR 702.104a's opponent).
--
-- An object with no controller is one that is not on the battlefield, and
-- putCounters places nothing on such an object anyway -- so answering 0 without
-- raising the event is the same answer, reached one step earlier.
putOwnCounters :: ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
putOwnCounters oid kind n = do
  gs <- State.get
  case Projection.controllerOf oid gs of
    Nothing -> pure 0
    Just putter -> putCounters (CounterCause.ByEffect putter) oid kind n

-- CR 122.6: settle a proposed counter placement. Nothing means none are put on.
--
-- EVERY placement runs the CR 616.1 loop, whatever its cause, and the cause rides
-- the event into Replacement.matchesPutter -- which is where CR 614.16's "if an
-- effect would put" and Vorinclex's "if you would put" part company. A ByRule
-- placement used to skip the loop at this door, an equivalence that held only while
-- every representable counter replacement was one of rule 614.16's; Vorinclex is
-- not one, so the gate moved into the row filter (#847).
--
-- NO ENTERING BATCH is passed, and CR 614.12's sibling exclusion is not asked
-- here: a counter a permanent enters with is part of how it enters (CR 614.1c),
-- so it is settled in the entry loop instead, where `notSibling` answers rule
-- 614.12 for it. What reaches THIS door is a placement onto a permanent that has
-- already entered, which rule 614.12 says nothing about, so the exclusion has no
-- subject here.
resolveCounters :: ObjectId.ObjectId -> Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural) -> Game.Type.Game (Maybe (ObjectId.ObjectId, Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)))
resolveCounters oid shares = do
  outcome <- applyReplacements (ProposedEvent.WouldPutCounters oid shares)
  pure (outcome >>= Replacement.asCounters)

-- CR 119.3 / 119.4 / 119.5 / 120.4c: settle how much life a player actually
-- loses, and answer with the settled amount. The one funnel every cause goes
-- through -- Parun.Engine.Damage.applyDamage at CR 120.4c's result-processing
-- step, Parun.Engine.Resolve's Effect.LoseLife arm and its changeLifeByDelta (the
-- downward side of a set, an exchange and a redistribution alike), and payLife
-- above -- so a row cannot reach one road and miss another.
--
-- The SETTLED amount may be larger than what came in, not only smaller: a
-- Parun.Types.LifeLossRewrite may be a scaling. It is 0 for a CANCELLED event too
-- -- CR 614.6's "it never happens" -- which a caller cannot tell from a loss
-- rewritten to nothing, and need not: either way no life moves.
--
-- It does not WRITE the life total, unlike proposeUntap and the counter funnels
-- above: every caller already owns that write, and the damage one has to fold its
-- answer back into a batch of simultaneous events (CR 510.2) that this module
-- knows nothing about.
--
-- Zero proposes nothing, which is CR 119.9's posture on the gain side taken for
-- the loss: no life loss event, so no row is spent on one.
--
-- CR 119.8's restriction is asked ahead of the proposal, resolveLifeGain's
-- position and for CR 119.7's reason one direction over. It reaches DAMAGE
-- through CR 120.3a: the damage is still dealt and its other results still
-- happen, and only the life loss does not -- the scenario
-- cr-119-8-alice-s-platinum-emperion-takes-the-3-damage-without-the-3-life is the
-- proof.
--
-- `settle` is drawSeries', for the draws Lich makes in place of the gain
-- Strong, the Brutish Thespian makes in the loss's place.
resolveLifeLoss :: Settle.Settle -> LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
resolveLifeLoss settle cause pid n = fst <$> resolveLifeLossSpent settle Nothing Set.empty cause pid n

-- A loss made in place of another event by a replacement (CR 614.5): `spent`
-- holds the rows that already had their opportunity, drawSeries' reason.
--
-- `asOf` is applyReplacementsIn's: Just the board a damage batch began in, so a
-- row's condition is judged before the event, never on a result of it already
-- written (Parun.Engine.Damage.processDamage). Elsewhere it is the board of the
-- event the loss is part of, where one is open (Caused.asPartOf): what a payment
-- took at the same time still says whether life can be lost. The scenario
-- rottenmouth-viper-s-life-loss-is-one-event-with-the-sacrifices proves it.
--
-- Answers the settled loss with the rows applied to it, `spent` included.
resolveLifeLossSpent :: Settle.Settle -> Maybe GameState.GameState -> Set.Set CandidateId.CandidateId -> LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Natural.Type.Natural, Set.Set CandidateId.CandidateId)
resolveLifeLossSpent settle asOf spent cause pid n =
  if n == 0
    then pure (0, spent)
    else do
      live <- State.get
      let board = Foldable.asum [asOf, EnclosingEvent.board <$> Snapshots.enclosingEvent (GameState.snapshots live)]
      if PlayerEffect.prohibitsLosingLife cause pid (Maybe.fromMaybe live board)
        then pure (0, spent)
        else do
          (outcome, _, _, _, _, _, _, applied) <- applyReplacementsFully settle board Set.empty Map.empty spent (ProposedEvent.WouldLoseLife cause pid n)
          pure (maybe 0 snd (outcome >>= Replacement.asLifeLoss), applied)

-- resolveLifeLossSpent's gain side, for a gain a replacement substitutes: its
-- cause is substitutedCause's. A gain part of a wider event is judged on the
-- board that event began on, as a loss is: the scenarios
-- osseous-sticktwister-s-lifelink-gains-nothing-beside-a-sacrificed-leyline-of-punishment
-- and osseous-sticktwister-s-lifelink-meets-a-tainted-remedy-sacrificed-beside-it
-- prove it.
resolveLifeGainSpent :: Settle.Settle -> Set.Set CandidateId.CandidateId -> Maybe Cause.Cause -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
resolveLifeGainSpent settle spent cause pid n =
  if n == 0
    then pure 0
    else do
      live <- State.get
      let board = fmap EnclosingEvent.board (Snapshots.enclosingEvent (GameState.snapshots live))
      if PlayerEffect.prohibitsGainingLife pid (Maybe.fromMaybe live board)
        then pure 0
        else do
          outcome <- applyReplacementsIn settle board Set.empty spent (ProposedEvent.WouldGainLife cause pid n)
          pure (maybe 0 snd (outcome >>= Replacement.asLifeGain))

-- CR 705.1's flips, one for each of `calls`, made at once by one player, each
-- beside the object or player it is for, which every question over it names. The
-- ONE road every flip in the engine takes: Parun.Engine.Event.Propose's
-- `flipTogether`, for the coins an instruction or a cost flips
-- (Karplusan Minotaur), and `flipOneCoin`, for the
-- EntryRewrite.ChoiceByCoinFlip arm above's flip a permanent makes as it enters
-- (Molten Sentry).
--
-- HERE rather than in Parun.Engine.Coin, which holds the rest of rule 705, because
-- the flip is a replaceable event: CR 614's loop lives in this module and this
-- module imports Parun.Engine.Coin, so the funnel has to sit on this side of that
-- edge -- proposeUntap, resolveLifeGain and drawCardSpentReturning's position exactly.
--
-- Each flip is its own event for CR 614's loop, so Pokey, the Scallywagg is
-- offered once per coin of an instruction, and the loop is run for every flip
-- before any coin lands (CR 608.2f). Answers the throws they settled to, which
-- the caller lands together (Parun.Engine.Throwing): the coins as one, and a roll
-- made instead as its own. Each answers, by the flip's place in `calls`, the
-- face the instruction reads and whether an effect STATES the
-- flipper wins it (CR 705.3). The caller decides what a win means for its own
-- kind of flip; a flip that CR 705.2's first sentence leaves winnerless still
-- takes the stated win, since Edgar, King of Figaro's ruling says its ability
-- "can cause you to win coin flips that would ordinarily have no winner".
--
-- `calls` holds the face the flipper called, where the instruction is CR 705.2's
-- win/lose kind; `flipSettled` makes the CR 705.1 event with the outcome it
-- gives, recorded here as each throw's last step.
--
-- Where CR 614.6 replaced a flip with a die roll (Pokey, the Scallywagg), the
-- face is the one that roll is read as, Nothing for a result outside Pokey's
-- 1-20 -- its ruling's "doesn't see heads nor tails". No coin was flipped, so no
-- CR 705.3 statement applies and no CoinFlipped is recorded; the roll records
-- its own events, through `throw`. Where Pokey's other ability then flipped a
-- coin for that d20 -- its ruling's "the nonsense stops there" -- the coin
-- stands for the d20 and is called, `flipSettled`'s posture.
--
-- `settle` carries the caller's CR 706 road for that roll (Settle.throwRecorded)
-- and its CR 705.1 window over the coins flipped (Settle.reflipWindow; see
-- `flipSettled`), which this module cannot reach. A road with no thrower
-- carries Nothing, and the substitution is then kept out of CR 616.1's offer
-- through Replacement.allocatedOut, a share of 0 in the loop's allowances.
proposeFlips :: Settle.Settle -> PlayerId.PlayerId -> [(Maybe Recipient.Recipient, Maybe CoinFace.CoinFace)] -> [StatedFlip.StatedFlip] -> Game.Type.Game [Game.Type.Game (LandedThrow.LandedThrow [(Natural.Type.Natural, (Maybe CoinFace.CoinFace, Bool))])]
proposeFlips settle pid calls stated = do
  proposals <- Traversable.for (zip [0 ..] calls) $ \(place, (member, called)) -> do
    gs <- State.get
    let proposed = Throw.MkThrow {Throw.thrower = pid, Throw.kind = ThrowKind.Coins, Throw.units = Seq.singleton 1, Throw.ignored = 0, Throw.instead = False}
        kept :: Replacement.Allowances
        kept = case Settle.throwRecorded settle of
          Just _ -> Map.empty
          Nothing ->
            Map.fromList
              (fmap (\c -> (ReplacementCandidate.identity c, (0, 0, 0))) (filter (Replacement.substitutesAction . ReplacementCandidate.effect) (Replacement.applicable (Projection.replacementsAffecting gs) Nothing gs (ProposedEvent.WouldThrow proposed))))
    (outcome, _, _, _, _, _, _, _) <- Throwing.throwingFor member (applyReplacementsFully Settle.none Nothing Set.empty kept Set.empty (ProposedEvent.WouldThrow proposed))
    -- A cancelled flip is unreachable: Parun.EffectLintSpec's "no card pairs an
    -- instruction with a rewrite the engine cannot carry out" admits
    -- InstructionRewrite.DrawInstead on a scry alone. A row that cancelled a
    -- flip would be WRONG here, not merely defended against -- CR 614.6's flip
    -- would not happen, and this still flips one coin.
    pure (place, (member, Maybe.fromMaybe proposed (outcome >>= Replacement.asThrow), called))
  let rolls = do
        (place, (member, settled, _)) <- proposals
        ThrowKind.Dice _ <- [Throw.kind settled]
        Just thrower <- [Settle.throwRecorded settle]
        pure (place, Throwing.throwingFor member (fmap (Throwing.belonging member) (thrower settled)))
      rolled = Set.fromList (fmap fst rolls)
      -- A roll with no thrower is unreachable, `kept` above being what keeps it
      -- out; were it reached, its units would be flipped as coins.
      flips = filter (\(place, _) -> Set.notMember place rolled) proposals
      -- Exactly one face: a flip names one coin, and every unit a row adds
      -- comes with an ignore (Parun.Types.Throw).
      read_ faces = case faces of
        [(face, wins, _)] -> (Just face, wins)
        _ -> (Nothing, False)
  coins <-
    if Foldable.null flips
      then pure []
      else do
        land <- Flip.flipSettled (Settle.reflipWindow settle) pid stated (fmap snd flips)
        pure . pure . flip fmap land . LandedThrow.finishing $ \faces -> do
          let flipped = fmap (\(_, _, event) -> event) (Foldable.concat faces)
          flipping <- State.gets (\gs -> Flip.flipAct gs flipped)
          Foldable.for_ (flipped <> Foldable.toList flipping) (State.modify' . Record.recordEvent)
          pure (zip (fmap fst flips) (fmap read_ faces))
  pure (coins <> fmap (\(place, land) -> fmap (LandedThrow.finishing (\results -> pure [(place, (Flip.faceOfRoll results, False))])) land) rolls)

-- | One coin nobody calls, on its own (`proposeFlips`).
--
-- Takes a Maybe seat because the entry road's flipper comes from
-- Projection.controllerOf, which is a Maybe. No seat means no replacement can
-- apply -- CR 614.1a's rows for this class are all about a particular player --
-- so the flip is settled with the one coin rule 705.1 gives it, and no event is
-- recorded rather than a seat being conjured.
flipOneCoin :: Settle.Settle -> Maybe PlayerId.PlayerId -> [StatedFlip.StatedFlip] -> Game.Type.Game (Maybe CoinFace.CoinFace)
flipOneCoin settle mFlipper stated = case mFlipper of
  Nothing -> do
    face <- Game.ask Prompt.FlipCoin
    pure (Just (Maybe.fromMaybe face (Coin.statedFace stated)))
  Just pid -> do
    settled <- proposeFlips settle pid [(Nothing, Nothing)] stated >>= Throwing.together
    pure (Maybe.listToMaybe (Foldable.concat settled) >>= fst . snd)

-- CR 614.1a: an InstructionR's or a PerformerR's rewrite of a WouldPerform,
-- spending the row (CR 614.5); `apply`'s two arms say what each rewrite does.
performRewritten :: Settle.Settle -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> InstructionRewrite.InstructionRewrite -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
performRewritten settle candidate event rewrite = case event of
  ProposedEvent.WouldPerform instruction performer pid n -> case rewrite of
    InstructionRewrite.Scaled scaling -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      pure (Just (ProposedEvent.WouldPerform instruction performer pid (Replacement.scale gs candidate scaling n)))
    InstructionRewrite.SetTo count -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      pure (Just (ProposedEvent.WouldPerform instruction performer pid count))
    -- Eligeth, Crossroads Augur's "draw that many cards instead", caused as
    -- substitutedCause says.
    InstructionRewrite.DrawInstead -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      drawCause <- State.gets (Caused.substitutedCause candidate . Scratch.causing . GameState.scratch)
      Caused.causedBy drawCause (drawInstruction settle DrawKind.Other Set.empty pid n)
      pure Nothing
    -- Leader, Super-Genius's "instead you draw a card, then that creature
    -- connives" and Twists and Turns' "instead you scry 1, then that creature
    -- explores": the row's controller (CR 109.5) performs the first
    -- instruction once, as an instruction of its own that rows may replace,
    -- then the instruction stands as it was. With no controller the row's
    -- "you" names nobody, so nothing is performed first. The first
    -- instruction is caused as substitutedCause says.
    InstructionRewrite.PerformFirst first -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      firstCause <- State.gets (Caused.substitutedCause candidate . Scratch.causing . GameState.scratch)
      Foldable.for_ (ReplacementCandidate.controller candidate) (Caused.causedBy firstCause . performOnce settle first)
      pure (Just event)
    -- Unreachable: Parun.EffectLintSpec's "no card pairs an instruction with
    -- a rewrite the engine cannot carry out" confines RollD20Instead to a
    -- flip, which is a WouldThrow.
    InstructionRewrite.RollD20Instead -> pure (Just event)
    -- Retriever Phoenix's "you may instead return this card to the
    -- battlefield" (CR 614.1a / 614.6): the "may" is `substitutes`', and taken,
    -- the instruction does not happen and the row's source, the card in the
    -- graveyard it functions from (CR 113.6b), enters.
    InstructionRewrite.ReturnSourceInstead -> do
      exercised <- Flip.substitutes candidate
      if exercised
        then do
          Monad.void (changeZoneReturning settle (ReplacementCandidate.source candidate) Zone.Battlefield)
          pure Nothing
        else pure (Just event)
  _ -> pure (Just event)

-- One performance of an instruction by a player, PerformFirst's: CR 121.2a's
-- draw of one card, or CR 701.22a's scry 1. Every other instruction performs
-- nothing: Parun.EffectLintSpec's "no card pairs an instruction with a rewrite
-- the engine cannot carry out" keeps it out of card data.
performOnce :: Settle.Settle -> PlayerInstruction.PlayerInstruction -> PlayerId.PlayerId -> Game.Type.Game ()
performOnce settle instruction pid = case instruction of
  PlayerInstruction.DrawCards -> drawInstruction settle DrawKind.Other Set.empty pid 1
  PlayerInstruction.Scry -> scryInstruction settle pid 1
  PlayerInstruction.MillCards -> pure ()
  PlayerInstruction.FlipCoin -> pure ()
  PlayerInstruction.Proliferate -> pure ()
  PlayerInstruction.FaceVillainousChoice -> pure ()
  PlayerInstruction.Assemble -> pure ()
  PlayerInstruction.Connive -> pure ()
  PlayerInstruction.Explore -> pure ()
  PlayerInstruction.SetInMotion -> pure ()
  PlayerInstruction.Learn -> pure ()
  PlayerInstruction.CopySpell -> pure ()

-- The single zone-change primitive (CR 400.7): the source object ceases; a NEW
-- object with a fresh id is created in the destination, carrying owner and
-- source forward and resetting per-incarnation state. No-op if the id is unknown.
-- The Game () wrapper the ~30 existing callers use; changeZoneReturning below
-- carries the same body but hands back the freshly-minted incarnation ids.
--
-- IDS and not one id: CR 713.8 puts a melded permanent's two cards into the
-- destination as one departure and two arrivals, so every returning door below
-- answers with a SEQUENCE -- empty for a move that did not happen, one element
-- for every object but a melded permanent leaving the battlefield, one per
-- component for that. Widening rather than special-casing is what makes CR
-- 713.8c reachable: an effect that finds what the permanent became finds both
-- cards, where a single-id answer would silently drop the second.
-- CR 110.2a: run a door whose object a player other than the one it enters
-- under puts onto the battlefield (Scratch.putting); runEntry consumes it.
puttingBy :: Maybe PlayerId.PlayerId -> Game.Type.Game a -> Game.Type.Game a
puttingBy putter act = case putter of
  Nothing -> act
  Just _ -> do
    outer <- State.gets (Scratch.putting . GameState.scratch)
    let set value gs = gs {GameState.scratch = (GameState.scratch gs) {Scratch.putting = value}}
    State.modify' (set putter)
    result <- act
    State.modify' (set outer)
    pure result

-- CR 110.2a / 608.2c: who puts an object onto the battlefield -- the door's
-- putter (Scratch.putting) where it enters under somebody else, else the player
-- it enters under, else its owner. The one answer runEntry's putter and
-- Moved.putBy both read.
entryPutter :: Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId
entryPutter putting under owner = Maybe.fromMaybe owner (Foldable.asum [putting, under])

changeZone :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game ()
changeZone settle oid requestedDest = Monad.void (changeZoneReturning settle oid requestedDest)

-- changeZone for one member of a batch of moves CR 608.2f or CR 704.3 processes
-- SIMULTANEOUSLY. `asOf` is the board the batch began in -- or, for a batch inside
-- a larger simultaneous event, that event's -- and is what its members' CR 616.1
-- loops collect replacement candidates from; see applyReplacementsIn above.
--
-- Not the only batch door: an Effect.MoveToZone batch goes through
-- changeZoneEnteringIn, which carries the entry riders, the library position and
-- the entry controller this one has no parameters for. This door carries the
-- batches whose members reach a graveyard, a hand, a library, the command zone
-- or exile -- Parun.Engine.Sba's sweeps, the destroy funnel, CR 800.4a's fourth
-- clause and CR 701.12d's zone exchange -- so nothing enters the battlefield and
-- there is no `batch` set for CR 614.12a to narrow.
--
-- A separate door rather than a fourth parameter on changeZone: a batch is the
-- rare case, and for a single move the board it begins on IS the live one.
changeZoneInBatch :: Settle.Settle -> GameState.GameState -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game ()
changeZoneInBatch settle asOf oid requestedDest = Monad.void (changeZoneInBatchReturning settle asOf oid requestedDest)

-- changeZoneInBatch, answering with the destination incarnations' ids -- what
-- changeZoneReturning is to changeZone, and the same answer: the CR 400.7 ids,
-- empty when the move was cancelled or the id named no object. The destroy
-- funnel reads them for CR 701.8b's "put into a graveyard this way", and a
-- search's and a surveil's batches (Resolve.Effect.putFound, applySurveil) for
-- the cards they moved.
changeZoneInBatchReturning :: Settle.Settle -> GameState.GameState -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneInBatchReturning settle asOf oid requestedDest = changeZoneAttaching settle (Just asOf) Set.empty oid requestedDest LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty

-- CR 608.2f / 610.3d: move every member of `moves` under the rules' defaults as
-- ONE event, answering each member's CR 400.7 ids in order. The batch door for a
-- caller with nothing to say about how its members enter: one
-- `simultaneously` group (CR 603.2c, 603.6a), one board every member's CR 616.1
-- loop reads (applyReplacementsIn), the other members visible to CR 614.12's
-- entry choices as changeZoneEnteringIn's batch sees them (amongPending), CR
-- 401.4 / 404.3's arrangement, and CR 613.7m's order (Restamp.settle, run as
-- `together` ends).
--
-- Parun.LeavesTriggerSpec's Rest in Peace case and data/scenarios/
-- simultaneous-moves' Banisher Priest and Palace Jailer boards prove it;
-- data/scenarios/restamp's "orders permanents returning together" pair
-- (Glorious Protector) proves the order.
changeZonesTogether :: Settle.Settle -> [(ObjectId.ObjectId, Zone.Zone)] -> Game.Type.Game [Seq.Seq ObjectId.ObjectId]
changeZonesTogether settle = changeZonesPutTogether settle Map.empty

-- changeZonesTogether, naming who puts a member onto the battlefield where
-- that is not the player it enters under (CR 110.2a, puttingBy): CR 610.3's
-- returns (MoveDuration.returnDue).
changeZonesPutTogether :: Settle.Settle -> Map.Map ObjectId.ObjectId PlayerId.PlayerId -> [(ObjectId.ObjectId, Zone.Zone)] -> Game.Type.Game [Seq.Seq ObjectId.ObjectId]
changeZonesPutTogether settle putters batch = (<* Settle.entryEffects settle (const True)) . Record.simultaneously . Record.together $ do
  -- Lich's Mirror's ruling, asked of the whole batch before any of it moves.
  kept <- Entry.contestedKept (fmap fst batch)
  before <- State.get
  let moves = Record.inAskingOrder before (filter ((\x -> Set.notMember x kept) . fst) batch)
      entering = do
        (oid, Zone.Battlefield) <- moves
        pure oid
      -- CR 614.1c with CR 616.1g's Voice of All example: each member's as-enters
      -- effects run before the next member's entry applies, in the order
      -- orderEntries settled. What follows an entry waits for the batch (CR
      -- 614.12, 616.1), run once the bracket has closed, each its own event
      -- (docs/decisions/what-follows-a-replaced-entry-is-its-own-event.md).
      step (sofar, acc) (oid, dest) = do
        State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringPending = Map.delete oid (Scratch.enteringPending (GameState.scratch g))}})
        new <- puttingBy (Map.lookup oid putters) (changeZoneAttaching settle (Just before) sofar oid dest LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty)
        Settle.entryEffects settle (== EntryRun.AsEnters)
        pure (Foldable.foldr Set.insert sofar new, (oid, new) : acc)
  ordered <- Record.orderEntries (const Nothing) (Set.fromList entering) entering
  -- The battlefield-bound members take the order orderEntries answered, in
  -- the slots they held; every other member keeps its place among `moves`.
  let reorder rest move@(_, dest) = case (dest, rest) of
        (Zone.Battlefield, oid : later) -> (later, (oid, dest))
        _ -> (rest, move)
      fold = snd (Traversable.mapAccumL reorder ordered moves)
  arrived <- fmap (reverse . snd) (Record.amongPending (const Nothing) entering (Foldable.foldlM step (Set.empty, []) fold))
  -- CR 613.7m: noted here, ordered as `together` ends.
  Restamp.settle (Bookkeeping.nextTimestamp (GameState.bookkeeping before)) (Foldable.concatMap (Foldable.toList . snd) arrived)
  -- One answer per member of `batch`, a kept one's empty, so a caller can
  -- line them up with what it asked for (MoveDuration.returnDue).
  let byMember = Map.fromList arrived
  pure (fmap (\(oid, _) -> Map.findWithDefault Seq.empty oid byMember) batch)

-- changeZoneReturning's body, returning the destination incarnations' ids: one
-- fresh id per arrival on a completed move (CR 400.7), which is one for every
-- object but a melded permanent leaving the battlefield and one per component for
-- that (CR 713.8); empty when the id is unknown or the CR 616.1 replacement loop
-- cancelled the move (`resolved == Nothing`). changeZoneReturning itself is the
-- `seed = Nothing` case below.
-- CR 701.17a: move the top `n` cards of a player's own library (CR 400.3) to
-- their graveyard, answering the ids that ARRIVED, and record the mill.
--
-- ONE funnel for every mill in the engine, which is what lets an InstructionR row
-- (Bruvac the Grandiloquent) see a cost's mill and dredge's alike: rule 701.17a
-- makes all three a mill and the printed clause names none of them.
--
-- `millFromReturningTaken` answers each LIBRARY id taken beside its arrivals, for
-- the tally CR 729.1 asks about: the pre-move id is the handle on what the card
-- was, and no arrival at all says its move was cancelled.
millFrom :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game [ObjectId.ObjectId]
millFrom settle pid n = fmap (Foldable.concatMap (Foldable.toList . snd)) (millFromReturningTaken settle pid n)

millFromReturningTaken :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
millFromReturningTaken settle pid n
  -- No instruction, so no event: CR 701.17a's action is to put cards into a
  -- graveyard, and a count of zero puts none. Bruvac the Grandiloquent's clause
  -- says "one or more" for the same reason, and `applies` leans on this rather
  -- than carrying a threshold field of its own.
  | n == 0 = pure []
  | otherwise = do
      -- CR 614.1a with CR 616.1g: the INSTRUCTION is its own replaceable event and
      -- is settled before any card moves, so the take below runs on the count this
      -- loop leaves standing and a row that replaced it outright leaves none.
      outcome <- applyReplacements (ProposedEvent.WouldPerform PlayerInstruction.MillCards Nothing pid n)
      case outcome >>= Replacement.asPerformed PlayerInstruction.MillCards of
        Nothing -> pure []
        Just (miller, settled) -> do
          gs <- State.get
          -- CR 701.17b's "they mill as many as possible": `genericTake` clamps,
          -- which matters because a resized count can exceed a library every
          -- caller's own gate (Cost.canPayComponent,
          -- Parun.Engine.Replacement.stocked) had already measured against the
          -- printed one.
          let cards = List.genericTake settled (Game.cardsIn Zone.Library miller gs)
          -- ONE event (CR 608.2f), whose cards the owner may arrange (CR 404.3).
          moved <- changeZonesTogether settle (fmap (\card -> (card, Zone.Graveyard)) cards)
          -- CR 701.17a: ONE Milled for the batch, holding every arrival even
          -- one a replacement diverted, and none where every move was
          -- cancelled.
          let arrived = Foldable.fold moved
          Monad.unless (Seq.null arrived) (State.modify' (Record.recordEvent (GameEvent.Milled (Milled.MkMilled miller arrived))))
          pure (zip cards moved)

-- What this turn's log has gained since `before`.
eventsSince :: GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
eventsSince before =
  let events = TurnRegisters.events . GameState.turn
   in Seq.drop (Seq.length (events before)) . events

-- CR 701.9c / 701.20a: is this object revealed as it leaves -- by a reveal
-- window live on `gs`, by a reveal its own move logged, or by a player effect on
-- `lki`, the board before the event, over a card in a hidden zone?
revealedLeaving :: [PlayerEffect.PrintedRow] -> GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> Bool
revealedLeaving lkiPrinted gs lki logged oid =
  let revealedHere entry = case LoggedEvent.event entry of
        GameEvent.Revealed r -> Revealed.card r == oid
        _ -> False
   in Foldable.any revealedHere logged || Visibility.revealedNow oid gs == Visibility.Type.Visible || Foldable.any Game.isHiddenZone (Game.zoneOf oid gs) && Shown.revealedByGrant lkiPrinted oid lki

changeZoneReturning :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneReturning settle oid requestedDest = changeZoneAttaching settle Nothing Set.empty oid requestedDest LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty

-- changeZoneReturning with an attachment seed. Per CR 303.4 attachment is a
-- property of entering, not a step after it: the CR 614.1c entry replacement loop
-- and the Moved event both run before this returns, so an Aura attached afterward
-- would be unattached during both.
--
-- The seed is also what the CR 701.3a attachment event further down is read off,
-- so Bramble Elemental's "whenever an Aura becomes attached to this creature"
-- turns on it -- Parun.TriggerSpec's "CR 608.3c whole card" case is the proof.
-- The ORDERING against the entry loop and the Moved event is the rule's rather
-- than anything a card in data/cards reads.
--
-- Stack's Aura branch, Resolve's attachFound and its CR 701.12e exchange are the
-- callers supplying a seed. An Aura entering by any other route is CR 303.4f's,
-- and the body below asks its controller what it will enchant rather than
-- letting it enter unattached -- see there.
--
-- `asOf` and `batch` are applyReplacementsIn's, supplied by changeZoneInBatch and
-- by changeZoneEnteringIn; every other door names a lone move and passes Nothing
-- and the empty set. `batch` is read twice below: CR 303.4f's host sweep
-- subtracts it, and the CR 614.1c entry loop is handed it. `tapped` is CR
-- 110.5b's status, Untapped for every door but changeZoneEntering. `entering` is
-- CR 122.6a's counters the object enters the battlefield with, empty for every
-- door but that one and inert for every destination but the battlefield.
-- `under` is the arriving incarnation's default controller -- CR 110.2a's entry
-- controller on the battlefield, CR 405.4's caster on the stack -- Nothing for
-- every door but changeZoneEntering and changeZoneCasting, and Nothing on the
-- first of those too for a move whose effect names no player, where
-- Projection.defaultControllerOf answers the owner. `shown` is CR 709.3's chosen
-- half or CR 712.10's carried face, Nothing for every door but
-- changeZoneShowing. `facing` is CR 110.5's face-up/face-down status, FaceUp for
-- every door but changeZoneFaceDown (CR 708.4) and a changeZoneEntering whose
-- riders say otherwise (CR 708.3), which is CR 110.5b's default standing
-- everywhere else. `flipped` is CR 110.5b's flipped status, False for every
-- door but a changeZoneEntering whose riders say otherwise, and written only on
-- a battlefield arrival (CR 110.5d). `position` is CR 401.2's end of
-- a library, the default for every door but changeZoneEntering. `concealed` is
-- CR 406.3's "exiled face down", False for every door but changeZoneEntering and
-- inert for every destination but exile.
-- `carrying` is CR 400.7a's exception, Carried for Parun.Engine.Stack's two
-- permanent-spell branches and NotCarried for every other door -- see carryOver
-- below, which the body calls before the entry loop, under a `dest ==
-- Battlefield` gate rather than a `dest == requestedDest` one: the rule is about
-- the permanent the spell becomes, and only a battlefield destination makes one.
-- `resolving` is CR 608.2n's own move, True for changeZoneResolvingReturning
-- alone, rides the proposed event so a redirect watching "as it resolves"
-- (ZoneChangePattern.duringResolution) sees it, and is stamped straight onto
-- the Moved event; it is NOT gated on the destination, a CR 616.1 redirect away from the graveyard leaving the condition
-- that reads it unmatched on its own `to` test.
--
-- `position` needs no `dest == requestedDest` gate, unlike `face` and `facing`
-- below: it is inert everywhere but a library, so a CR 616.1 redirect AWAY from
-- one drops it for free, and a redirect INTO one from a move that named no
-- position carries the default -- which is the right answer, since nothing said
-- top. A redirect that DOES state an end (Library of Leng's "on top of your
-- library") restates it on the proposed event, and the settled end is placed.
--
-- `discarded` is CR 701.9a's cause, Nothing for every door but
-- discardReturning; it rides the proposed event so a redirect watching a
-- discard (ZoneChangePattern.whenDiscarded) sees it.
--
-- `defining` is CR 611.2e's effects, each with its source: empty for every
-- door but changeZoneEntering, and stored only on a battlefield arrival.
--
-- `settle` is runEntry's, which every door carries.
changeZoneAttaching :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> Maybe Recipient.Recipient -> TapState.TapState -> Map.Map EntryCounter.EntryCounter Natural.Type.Natural -> Maybe PlayerId.PlayerId -> Maybe CardName.CardName -> Facing.Facing -> Bool -> Bool -> CarryOver.CarryOver -> Bool -> Seq.Seq (ObjectId.ObjectId, Modification.Modification (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneAttaching settle = changeZoneWithCause settle Nothing Nothing Nothing

-- CR 704.8 / 608.2f: the board `oid`'s move in a batch is judged on: the one
-- the batch began on where it holds the object, else the live one.
batchBoard :: ObjectId.ObjectId -> Maybe GameState.GameState -> GameState.GameState -> GameState.GameState
batchBoard oid asOf gs = case asOf of
  Just before | Maybe.isJust (Game.lookupObject oid before) -> before
  _ -> gs

-- changeZoneAttaching with what only one door each states: `discarded`, and
-- changeZoneEnteringIn's `tappedIf`, EntryRiders.tappedIf's condition, and
-- `seat`, Entry.seatEnteringAura's.
changeZoneWithCause :: Settle.Settle -> Maybe DiscardCause.DiscardCause -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> Maybe (ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)) -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> Zone.Zone -> LibraryPosition.LibraryPosition -> Maybe Recipient.Recipient -> TapState.TapState -> Map.Map EntryCounter.EntryCounter Natural.Type.Natural -> Maybe PlayerId.PlayerId -> Maybe CardName.CardName -> Facing.Facing -> Bool -> Bool -> CarryOver.CarryOver -> Bool -> Seq.Seq (ObjectId.ObjectId, Modification.Modification (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneWithCause settle discarded tappedIf seat asOf batch oid requestedDest requestedPosition seed tapped entering under shown facing flipped concealed carrying resolving defining = do
  yielded <- Set.member oid <$> Entry.contestedKept [oid]
  -- CR 110.2a: the door's putter, read before runEntry consumes it.
  putting <- State.gets (Scratch.putting . GameState.scratch)
  gs <- State.get
  case Game.lookupObject oid gs of
    Nothing -> pure Seq.empty
    -- Lich's Mirror's ruling: the check keeps it, so this move does not happen
    -- and the check's own move does, after (contestedKept).
    Just _ | yielded -> pure Seq.empty
    -- CR 111.8: "A token that has left the battlefield can't move to another
    -- zone or come back onto the battlefield. If such a token would change
    -- zones, it remains in its current zone instead." The empty answer is this
    -- funnel's word for a move that did not happen -- the object is never touched, so it
    -- is still in the zone it was in, which is what the rule asks for.
    --
    -- Only a WITHIN-ONE-RESOLUTION window reaches this: CR 704.5d removes such a
    -- token the next time state-based actions are checked, and until then a slot
    -- an earlier clause bound to the token's exile or graveyard incarnation
    -- still names it. Flicker of Fate is the pool's producer -- "exile target
    -- creature or enchantment, THEN RETURN IT to the battlefield" -- and
    -- Parun.ZoneChangeSpec is where the token and the card twin are separated.
    --
    -- Asked BEFORE the CR 616.1 replacement loop rather than after it, which is
    -- CR 101.2: a "can't" beats whatever would allow the move, so there is no
    -- event left for a replacement to choose among. Ordering it after the loop
    -- would answer the same, and not on a claim about Magic: the predicate reads
    -- the object and its CURRENT zone, neither of which any ZoneChangeR rewrites
    -- -- they rewrite the destination -- and none of the three things that loop
    -- does write on this path touches them: CR 701.20's reveal appends to the
    -- event log, Replacement.consume marks a candidate spent, and CR 616.1's
    -- Replacement.choose writes Bookkeeping.sinceQuestion when two rows differ enough
    -- to be worth a prompt (Rest in Peace beside Leyline of the Void, or either
    -- beside Nexus of Fate).
    -- CR 400.11b: a card a search left outside the game is brought in, not
    -- moved (bringFound).
    Just obj | Just card <- Map.lookup oid (GameState.outsideFinds gs) -> Outside.bringFound oid card (Object.owner obj) requestedDest requestedPosition
    Just obj | Game.tokenHasLeftTheBattlefield obj -> pure Seq.empty
    -- CR 400.7: put into the zone it is already in, the object does not
    -- change zones (alreadyIn). The empty answer is the arm above's: nothing
    -- leaves, nothing arrives, no Moved event is logged and no new object is
    -- minted, so Kishla Skimmer's "a card leaves your graveyard" sees nothing.
    -- Before the CR 616.1 loop because CR 400.6 applies replacements to an
    -- object that "would move from one zone to another", which this one would
    -- not. Tempest Efreet's "put Tempest Efreet from anywhere into that
    -- player's graveyard", with nothing exchanged, is the producer, and
    -- data/scenarios/ante's "already in the graveyard" scenario the proof, and
    -- data/scenarios/leaves-trigger's "a card moved from a library into a
    -- library" the library's.
    Just obj | Entry.alreadyIn oid obj requestedDest gs -> Entry.stayPut oid obj requestedDest requestedPosition Nothing
    -- CR 101.2 / 701.13a: an effect says the spell or ability exiling this
    -- can't cause it (The Master, Multiplied). Asked of the destination the
    -- instruction names, so a move a replacement redirects into exile still
    -- happens: that exile is the replacement's. Judged on the batch's board
    -- (CR 608.2f), so an effect leaving in the batch still speaks. The
    -- scenarios named for The Master prove it.
    Just _ | requestedDest == Zone.Exile, Caused.exileProhibited gs (batchBoard oid asOf gs) oid -> pure Seq.empty
    Just obj -> do
      let pid = Object.owner obj
          fromZone = Object.zone obj
          -- CR 704.8: inside a batch, last known information is read from the
          -- board the batch began on, not from the live one -- so a permanent
          -- leaving alongside others is not projected against a board its
          -- siblings have already left. Departure.depart reads its own record
          -- the same way for CR 800.4a's first clause.
          --
          -- Live for an id the batch board does not hold: destroyIn follows the
          -- object its replacement loop settled on, which CR 614.6 lets a
          -- rewrite redirect to one that board never held.
          lki = batchBoard oid asOf gs
          -- CR 608.2h: last known information -- the object as it exists in the
          -- zone it is LEAVING, read off `lki` by the one builder every road out
          -- of the game shares (lastKnownFrom). The fallback to `obj` is
          -- unreachable: `lki` is either `gs`, which this branch matched `Just
          -- obj` against, or a batch board the guard above found it in.
          known = Leave.lastKnownFrom lki oid (Maybe.fromMaybe obj (Game.lookupObject oid lki))
          -- The projected half of the record. Forced eagerly (Moved's snapshot
          -- field is strict) rather than left as a thunk retaining the whole
          -- pre-move GameState for a turn. The price of an honest history: a
          -- token has no printed card to re-derive from (CR 111.1).
          snapshot = LastKnown.characteristics known
          -- CR 613.1b: the OTHER half of last known information, read from the
          -- same pre-move state. Control is not a characteristic (CR 109.3's
          -- list does not include it), so it cannot ride `snapshot`; it is kept
          -- because CR 603.3a asks "who controlled its source at the time it
          -- triggered" about sources that are already gone -- see
          -- eventTriggers below.
          --
          -- A second board walk on the same hot path as `snapshot` above
          -- (controllerOf rebuilds controlGrants, a walk of the battlefield).
          -- Measured on the tasty-bench suite, this commit's parent vs. this
          -- change (goldfish / casting / fighting / fighting-aura, 2p):
          -- 15.2/133/24.6/569 ms -> 15.5/134/25.2/575 ms -- every move inside
          -- one run-to-run stddev, so no gate was moved to buy it back.
          lastController = LastKnown.controller known
      -- CR 614.4: replacements exist before the event, so the loop reads them from
      -- the PRE-MOVE state. CR 614.6: the modified event is what actually happens.
      --
      -- `obj` and `snapshot` are read before this runs and still used after it
      -- returns, which is sound despite the loop writing state -- Replacement's
      -- AsCopy arm calls State.modify', and the ZoneChangeR arm records CR
      -- 701.20's reveal: `gs` and `lki` are immutable values, so no downstream
      -- modify' can change what `snapshot` captured. Extending either loop to
      -- mutate state these bindings read would mean re-deriving them after that
      -- loop.
      --
      -- Both ids are `oid` in the PROPOSED event: nothing has moved yet.
      loggedBefore <- State.gets (Seq.length . (TurnRegisters.events . GameState.turn))
      (resolved, exiledBy, shuffling, arrivingWith, splitOff, position) <- resolveZoneChange asOf discarded requestedPosition resolving (ZoneChange.MkZoneChange oid oid fromZone requestedDest)
      case resolved of
        -- CR 614.6: nothing survived the loop, so no zone change happens. No
        -- producer today -- no ReplacementEffect in data/cards cancels a zone
        -- change outright, where the entry PROHIBITION one case down is a CR
        -- 101.2 "can't" rather than a rule 614 replacement -- but Maybe is what
        -- "the event does not happen" means on this path.
        Nothing -> pure Seq.empty
        -- CR 614.6 with CR 400.7: the modified event is what happens, and a
        -- redirect that settles on the zone the object is already in moves it
        -- nowhere -- alreadyIn asked of the SETTLED destination, as the arm
        -- before the loop asks it of the requested one. Progenitus milled
        -- ("reveal Progenitus and shuffle it into its owner's library instead")
        -- is shuffled, never put into a library. data/scenarios/zone-change's
        -- "Progenitus milled" scenario proves the library, and its "redirected
        -- back into its graveyard" pair a graveyard.
        Just settled | Entry.alreadyIn oid obj (ZoneChange.to settled) gs -> Entry.stayPut oid obj requestedDest position shuffling
        -- CR 101.2 with CR 400.4a: an effect in force states this object can't
        -- enter the battlefield, and CR 101.2 makes that "can't" beat whatever
        -- allowed or directed the entry. CR 400.4a is the rulebook's own answer
        -- to what happens next -- "it remains in its previous zone" -- stated
        -- there for a card type, and again in CR 701.40f for a prohibited
        -- manifest. Grafdigger's Cage is the pool's printing, and CR 613.11 is
        -- why the prohibition is asked here rather than in Parun.Engine.Projection.
        --
        -- THE CARD IN ITS PREVIOUS ZONE, the Cage's ruling (2019-07-12): "look at
        -- the card as it exists in your graveyard". A prohibition naming
        -- permanents (Worms of the Earth) reads the permanent as it would exist
        -- instead (CR 614.17d), which runEntry asks; each Affected arm's own zone
        -- gate is what keeps either from answering the other's question.
        --
        -- Nothing for every origin but the stack, this funnel's CR 614.6 cancel
        -- arm one case up and CR 303.4g's answer one case down: for those the
        -- object is never deleted and never re-minted
        -- (CR 400.7), so the card in the graveyard or the library is the SAME
        -- object it always was. That is what separates a refusal from a redirect,
        -- and data/scenarios/entry-restriction's "CR 101.2 no creature card in a
        -- graveyard can enter the battlefield" is the proof.
        --
        -- BEFORE placeObject and before the CR 614.1c entry loop, changeZoneEntering's
        -- `refused` reason: running the loop first would fire as-enters abilities
        -- for a card that never enters. Before mkObj too, which is CR 701.40f's
        -- "if it was face up, it remains face up" -- the face-down status
        -- changeZoneEntering computed for a manifest is written in mkObj and
        -- nowhere earlier, so a refused manifest leaves the library card face up
        -- with nothing to undo (Parun.EntryRestrictionSpec's Soul Summons case).
        --
        -- AFTER the CR 616.1 replacement loop and asked of the SETTLED
        -- destination, `unlocking`'s reading and CR 614.6's: a redirect that sends
        -- the object anywhere but the battlefield is the event that happens, and
        -- an entry prohibition has nothing to say about it. A redirect naming the
        -- battlefield is asked only by the entry loop, so the prohibition beats it
        -- (CR 614.17c); the scenario
        -- hallowed-moonlight-leaves-a-caged-creature-card-in-the-graveyard proves it.
        --
        -- On the board the batch began on (CR 608.2f, 614.17a): a card entering
        -- beside this one forbids nothing yet, and one changed or gone since the
        -- event began still does. The scenarios
        -- entry-restriction/cr-614-17a-kunoros-returned-with-a-creature-does-not-stop-it
        -- and cr-614-17a-a-cage-song-of-the-dryads-is-returning-onto-still-stops-a-creature
        -- prove it.
        --
        -- `fromZone` is the "previous zone" both rules name, read off the object
        -- rather than off `settled`: no ZoneChangeR rewrites an event's origin.
        --
        -- CR 608.3e is the one origin CR 400.4a does not answer for: "if a
        -- permanent spell resolves but its controller can't put it onto the
        -- battlefield, that player puts it into its owner's graveyard." So a
        -- refusal FROM THE STACK moves the object on rather than leaving it where
        -- it was, and the two rules are told apart by `fromZone` alone -- a zone
        -- read, never the resolving card's identity. Two roads reach this arm
        -- from the stack: a resolving permanent spell (Parun.Engine.Stack), and
        -- the one below. No printing reaches either here, since the Cage names no
        -- stack origin; runEntry's EntryRefusal.Prohibited reaches both.
        --
        -- The other road here from the stack is a countered card some effect
        -- puts onto the battlefield instead of into its owner's graveyard
        -- (Desertion, Parun.Types.CounterDestination). CR 608.3e speaks only of a
        -- RESOLVING spell, so for that road the graveyard is CR 701.6a's: the
        -- spell is countered and removed from the stack whatever, CR 614.6
        -- ignores the replaced move's impossible instruction, and what remains
        -- is the countering's own "put into its owner's graveyard".
        -- The counterspell scenario "Desertion under Worms still counters a Clone
        -- copying Dryad Arbor into bob's graveyard" proves it, through
        -- EntryRefusal.Prohibited's arm, which answers alike.
        --
        -- Through the funnel again rather than by hand, because CR 608.3e's "puts
        -- it into its owner's graveyard" is an ordinary zone change: a
        -- ReplacementEffect that exiles what would go to a graveyard applies to
        -- it. The recursion is one deep -- the second move's destination is the
        -- graveyard, and this guard asks only about the battlefield.
        --
        -- The answer is the graveyard incarnation, the contract a CR 616.1
        -- redirect already has: the ids name where the move LANDED, not where it
        -- was asked to go. Parun.Engine.Stack voids it; counterOne reads it as
        -- "countered", which the spell was, and the Counter opcode binds only
        -- what landed in its destination.
        Just settled
          | ZoneChange.to settled == Zone.Battlefield && EntryRestriction.prohibited oid fromZone (batchBoard oid asOf gs) ->
              if fromZone == Zone.Stack
                then changeZoneReturning settle oid Zone.Graveyard
                else pure Seq.empty
        Just settled -> do
          let dest = ZoneChange.to settled
              -- CR 110.2a: "If an effect instructs a player to put an object onto
              -- the battlefield, that object enters the battlefield under that
              -- player's control unless the effect states otherwise." That
              -- control is BASE STATE -- CR 110.2 makes the entry controller a
              -- permanent's default controller thereafter, which is what
              -- Projection.defaultControllerOf reads -- and not a CR 613.1b
              -- layer-2 effect, which is the distinction CR 800.4c draws and
              -- which decides whether CR 800.4a's second clause can end it
              -- (Parun.DepartureSpec's Meandering Towershell case is the proof).
              --
              -- BATTLEFIELD ONLY, the rule's own scope (CR 110.2, CR 109.4):
              -- Projection.controllerOf answers for an object in any zone, so an
              -- ungated write would give a graveyard card a controller.
              --
              -- Gated on the SETTLED destination rather than the requested one,
              -- so a CR 616.1 rewrite that redirects the move decides this too
              -- (CR 614.6: the modified event is what happens). Unproven: a
              -- redirect watching the battlefield (synthetic-entry-interdiction's)
              -- is asked in the entry loop instead, which unmakes the entry and
              -- moves the card afresh (EntryRefusal.Diverted), and one onto it
              -- (Loxodon Smiter's) replaces a discard, which names no controller,
              -- so its owner is the default either way.
              --
              -- CR 400.7: Object.newIncarnation is the whole forgetting -- the
              -- entry controller (CR 110.2), the as-enters choices (CR 614.1c),
              -- damage, counters, bindings and the rest all go back to their
              -- no-memory values there (Carry.keepingCounters writes back the
              -- counters an ability says remain), and Setup's two hand-written moves into
              -- a library call the same function. What is set back here is only
              -- what this MOVE decides: the destination, CR 613.7d's moment of
              -- entry, CR 110.5b's "enters tapped" (meaningful only for a
              -- battlefield destination, CR 110.5d), CR 110.2a's entry
              -- controller, CR 303.4 / 301.5e's attach-on-entry seed, and CR 709.3a's
              -- chosen half.
              --
              -- `face` is among what newIncarnation clears, which is right by
              -- default: whichever half CR 709.3b singled out belonged only to
              -- the incarnation that left, and CR 709.4 gives a split card its
              -- two halves combined everywhere but the stack. `shown` is the
              -- exception the rules name -- CR 709.3, where the choice of half
              -- is made BEFORE the card is put onto the stack, and CR 709.3a,
              -- where "only that half is considered to be put onto the stack".
              -- Set HERE rather than written onto the returned incarnation, so
              -- that no reader inside the move can see the CR 400.7 object
              -- without its half.
              --
              -- Gated on the move ARRIVING where it was headed, which is the
              -- reading only a writer inside the move can have: CR 709.3a's half
              -- is "considered to be put onto the stack", so a CR 616.1 redirect
              -- that settles on another destination (CR 614.6: the modified event
              -- is what happens) means the card was never put onto the stack at
              -- all, and CR 709.4 gives it its two halves combined wherever it
              -- did land. Parun.CastSpec's "a cast redirected off the stack keeps
              -- both halves" is the proof, and fails under the pre-#781 ordering
              -- -- a stamp applied to whatever the move handed back cannot ask
              -- this question, because the caller named a destination the move
              -- was free to overrule.
              --
              -- The SETTLED destination against the REQUESTED one rather than
              -- against Zone.Stack: the rule is that the face describes the move
              -- the caller asked for, not that a face is only ever a stack half.
              -- CR 712.10's face carried OUT of the stack is that same shape with
              -- Battlefield in both slots -- "a resolving double-faced spell that
              -- becomes a permanent is put onto the battlefield with the same face
              -- up that was face up on the stack" -- and Parun.Engine.Stack's
              -- permanent branch is what passes it, through
              -- Parun.Engine.Card.enteringFace. data/scenarios/modal-double-faced's
              -- "casting the back face puts the artifact onto the battlefield"
              -- proves it for a modal card, and Parun.BattleSpec's "she may then
              -- cast it TRANSFORMED and FREE" for a transforming one.
              -- CR 709.5d: "A permanent with a shared type line is given the
              -- 'left half unlocked' designation as it enters the battlefield if
              -- its left half was cast as a spell. It is given the 'right half
              -- unlocked' designation as it enters the battlefield if its right
              -- half was a cast as a spell." `shown` is that half --
              -- Parun.Engine.Card.enteringFace carried it off the stack, exactly
              -- as CR 712.10's face is carried -- so a Room spends it on a
              -- DESIGNATION where a double-faced card spends it on `face`, and
              -- the two are mutually exclusive below.
              --
              -- Written INSIDE the move rather than stamped onto what it hands
              -- back, which is CR 709.5d's own "as it enters the battlefield":
              -- the CR 400.7 incarnation must never exist without the
              -- designation, so nothing in the CR 616.1 entry loop and nothing
              -- in the CR 709.5h trigger scan can see a Room whose doors are all
              -- shut when one of them was cast. CR 614.12 is what makes the
              -- first of those observable rather than merely tidy -- an entry
              -- replacement reads the object's characteristics "as it would
              -- exist on the battlefield", and a Room with every door shut has
              -- no text for such a replacement to be printed in. `face` above
              -- takes the same position for CR 709.3a's chosen half.
              --
              -- Gated on the BATTLEFIELD rather than on the move arriving where
              -- it was headed, which the two clauses of the rule name in as many
              -- words. A Room spell countered onto its owner's graveyard, or a
              -- CR 616.1 redirect that lands it anywhere but the battlefield, is
              -- not a permanent and has no designations (CR 709.5c).
              --
              -- Nothing to unlock when neither half was cast, which is CR
              -- 709.5d's own last sentence: "If it's entering the battlefield and
              -- neither half was cast as a spell, it enters with neither unlocked
              -- designation." A Room put onto the battlefield by an effect
              -- reaches this with `shown` Nothing and enters with both doors shut.
              unlocking = dest == Zone.Battlefield && Maybe.isJust halves
              -- CR 709.5b: the halves the object HAS, its copiable values', read
              -- once for both mkObj's designation and the CR 709.5i flag below.
              halves = Game.halvesOf oid gs
              -- CR 709.5d's designation is a POSITION (CR 709.5c), so the cast
              -- half's name is placed against the halves the permanent has.
              entryUnlocked = if unlocking then foldMap Set.singleton (shown >>= \n -> Card.halfPositionOf n =<< halves) else Set.empty
              -- CR 110.5's status the ARRIVING incarnation will carry. Named
              -- because two readers want it: mkObj's `facing` field below, whose
              -- comment has the reasoning, and the CR 303.4f gate further down,
              -- which must not ask about an Aura card entering FACE DOWN -- CR
              -- 708.2a leaves such a permanent with no subtypes and no enchant
              -- ability, so it is not an Aura the rule speaks about. That read
              -- cannot come off the projection here, which sees the object face up
              -- in the zone it is leaving.
              entryFacing = if dest == requestedDest then facing else Facing.FaceUp
              -- The face the arriving incarnation shows, for mkObj's `face`
              -- field and the CR 303.4f gate below, which asks about the
              -- permanent it will be: Journey to Eternity returned transformed is
              -- a land, no Aura (CR 712.11a).
              entryFace = if dest == requestedDest && not unlocking then shown else Nothing
              -- CR 608.3f / 707.10f: a copy of a permanent spell "will become a
              -- token permanent as it is put onto the battlefield" -- so the
              -- arriving incarnation's Source is a token's, decided INSIDE the
              -- move for the reason CR 709.5d's designation is: the CR 400.7
              -- incarnation must never exist as a copy of a spell on the
              -- battlefield, where CR 704.5e would remove it, and the CR 614.1c
              -- entry loop and every CR 603.6a trigger must already see a token
              -- entering. NOT "created" (CR 111.13): this is a zone change and
              -- not Event.createTokens, so no CR 111.2 minted-entry event and no
              -- CR 614.16 count replacement reaches it. Every other Source, and
              -- every other destination, is carried across unchanged.
              --
              -- The token keeps the copy's snapshot (CR 111.13: "the
              -- characteristics of the spell that became that token"), the way
              -- createTokens stamps a token copy's. A copy of a card-backed
              -- spell has as its snapshot the printing the token's Source already
              -- names, so a copy carrying a CR 707.9b exception is what tells them
              -- apart: Parun.CopySpec's "CR 707.9b Double Major's copy isn't
              -- legendary, so CR 704.5j leaves both" reads one through the stamp.
              -- A double-faced spell's copy keeps both faces (CR 707.10g), so
              -- the token transforms:
              -- data/scenarios/double-major-copies-a-delver-of-secrets-spell-as-a-token-that-transforms
              -- proves it.
              --
              -- A cast copy of a CARD resolves the same way (CR 608.3f's "copy of
              -- a permanent spell"; Garth One-Eye's rulings, 2021-06-18), so its
              -- arm is gated on leaving the stack. data/scenarios/copy's "CR
              -- 707.13 Garth One-Eye's cast copy of Black Lotus ... resolves as
              -- a token" proves it.
              becomesToken printingId =
                -- CR 111.6: a token is no card.
                (Game.setSource (Source.OfToken printingId) (Object.newIncarnation obj))
                  { Object.bindings = Binding.keptCopy (Game.copyStampOf obj) (Object.bindings obj)
                  }
              -- CR 400.7d and CR 107.3m: "the spell that became that permanent
              -- AS IT RESOLVED". Only a permanent spell's own resolution
              -- (Parun.Engine.Stack, the one door passing CarryOver.Carried) makes
              -- that move; a countered card some effect puts onto the
              -- battlefield instead (Desertion) also leaves the stack for the
              -- battlefield, but no spell became it as it resolved, and its
              -- ruling (2004-10-04) has it put there "by the effect of Desertion
              -- instead". Every look-back at the cast below is gated on this
              -- rather than on the destination alone. The counterspell scenario
              -- "Desertion takes an evoked Mulldrifter and keeps it" proves it.
              resolvedOnto = carrying == CarryOver.Carried && dest == Zone.Battlefield
              -- CR 707.10: a copy of a spell was not cast, so its `castFrom` is
              -- Nothing and no caster is stamped either (Holder.PlayedBy).
              (carriedFrom, carriedPile, carriedBy) = if resolvedOnto then (Object.castFrom obj, Object.castFromPileOf obj, under <* Object.castFrom obj) else (Nothing, Nothing, Nothing)
              arriving = case (Object.source obj, dest) of
                (Source.OfSpellCopy printingId, Zone.Battlefield) -> becomesToken printingId
                (Source.OfCardCopy printingId, Zone.Battlefield) | fromZone == Zone.Stack -> becomesToken printingId
                -- CR 400.7a: a copy effect that changed the permanent SPELL
                -- keeps applying to the permanent it becomes, so a card put onto
                -- the stack as a copy (Ertai's Meddling) keeps its stamp, both
                -- faces of it (CR 707.10g). data/scenarios/ertais-meddling's
                -- face-down and Delver of Secrets cases prove it.
                _ | resolvedOnto -> (Object.newIncarnation obj) {Object.bindings = Binding.keptCopy (Binding.copyOf (Object.bindings obj)) (Object.bindings obj)}
                _ -> Object.newIncarnation obj
              mkObj entrySeed ts =
                arriving
                  { Object.zone = dest,
                    Object.timestamp = ts,
                    Object.tapped = tapped,
                    Object.attachedTo = entrySeed,
                    -- CR 109.4: only the stack and the battlefield give an object
                    -- a controller, so those are the two destinations that keep
                    -- the caller's player and every other clears it. The stack
                    -- arm is CR 405.4's, written by changeZoneCasting alone; the
                    -- battlefield arm is CR 110.2a's.
                    Object.enteredUnder = if dest == Zone.Battlefield || dest == Zone.Stack then under else Nothing,
                    -- `unlocking` is what excludes a Room here: CR 709.5c gives
                    -- a permanent with a shared type line designations rather
                    -- than a face that is up, and both halves go on being halves
                    -- of the one permanent (CR 709.5b), so there is no half for
                    -- this field to single out. Leaving `shown` here as well
                    -- would give Game.resolveFaceFor two answers to choose
                    -- between, one of which stops being right the moment the
                    -- second door opens.
                    Object.face = entryFace,
                    Object.unlockedHalves = entryUnlocked,
                    -- CR 708.4 / 708.3: the object is turned face down BEFORE it
                    -- is put onto the stack or enters the battlefield, so this is
                    -- part of the move rather than a stamp on what the move
                    -- returned -- CR 709.3a's `face` above, one status over.
                    --
                    -- Gated on the move ARRIVING where it was headed, for
                    -- `face`'s reason and one of its own: CR 708.9 reveals a
                    -- face-down permanent to all players as it leaves the
                    -- battlefield, so a CR 616.1 redirect that lands the object
                    -- anywhere else must leave it face up.
                    Object.facing = entryFacing,
                    -- CR 406.3: an exiled card is kept face up unless the effect
                    -- exiled it face down, so this is part of the move for
                    -- `facing`'s reason -- the card is never face up in exile
                    -- for an instant, not even for the Moved event.
                    --
                    -- Gated on the destination as well as on the move arriving
                    -- there, which the two statuses above need only the second
                    -- half of: CR 406.3 is a rule about the EXILE ZONE, so a CR
                    -- 616.1 redirect into any other zone leaves an ordinary face
                    -- up card, and an effect that names the rider on a move
                    -- somewhere else says something no rule reads.
                    --
                    -- Both gates are regression fences rather than proven
                    -- behaviour: Yawgmoth's Testament sending Parallel Thoughts'
                    -- pile to a library reaches them, but dropping them leaves
                    -- the suite green.
                    Object.exiledFaceDown = concealed && dest == requestedDest && dest == Zone.Exile,
                    -- CR 406.3 / 607.2a: the player the instruction told to
                    -- exile it (Holder.Exiler), gated as `exiledFaceDown` is.
                    Object.exiledBy = if dest == requestedDest && dest == Zone.Exile then under else Nothing,
                    -- CR 110.5b: entering flipped, for `facing`'s reasons --
                    -- part of the move, and dropped by a CR 616.1 redirect --
                    -- plus CR 110.5d's, since only a permanent has status.
                    Object.flipped = flipped && dest == requestedDest && dest == Zone.Battlefield,
                    -- CR 107.3m: carried across CR 400.7's forgetting under CR
                    -- 400.7d, as an exception to CR 107.3i. The value
                    -- of X for a permanent's enters-the-battlefield replacement
                    -- effect is the value chosen for the spell that became it,
                    -- so the announcement is read off the DEPARTING object's
                    -- CR 601.2b binding -- which `newIncarnation` has just
                    -- cleared -- and written onto the arriving one.
                    --
                    -- Read here rather than passed in by Parun.Engine.Stack,
                    -- because the funnel already holds the object that has the
                    -- binding; `resolvedOnto` is what says the move was that
                    -- spell's resolution.
                    --
                    -- BATTLEFIELD ONLY, the rule's own scope: a countered spell
                    -- on its way to a graveyard becomes a card, and CR 107.3g
                    -- puts the X of a card outside the stack at 0. Nothing for
                    -- every move whose object bound no X, which is every move
                    -- but a resolving {X} permanent spell's.
                    --
                    -- That gate is a regression fence rather than proven
                    -- behaviour: both readers are entry replacements, which ask
                    -- it of a permanent, so dropping the gate leaves the suite
                    -- green.
                    Object.announcedX = if resolvedOnto then Binding.amountOf Binding.variableX (Object.bindings obj) else Nothing,
                    -- CR 400.7d: "an ability of a permanent can reference
                    -- information about the spell that became that permanent as
                    -- it resolved, including WHAT COSTS WERE PAID to cast that
                    -- spell." Rule 702.33d's designation is exactly such a cost
                    -- record, and Monstrous War-Leech's CR 614.1c rewrite is the
                    -- ability that references it -- asked of the PERMANENT, since
                    -- the permanent is what enters.
                    --
                    -- So this is `announcedX` above's second instance rather than
                    -- a new idea: `newIncarnation` has just cleared the record with
                    -- everything else CR 400.7 forgets, and the exception the rule
                    -- names is written back here, off the departing object.
                    --
                    -- BATTLEFIELD ONLY, and here the gate carries weight where
                    -- announcedX's does not: a kicked spell countered on its way
                    -- to a graveyard becomes a card, and rule 400.7d speaks only
                    -- about a permanent. Nothing else reads the record off an
                    -- object outside the stack.
                    Object.paidCosts = if resolvedOnto then Object.paidCosts obj else Map.empty,
                    -- CR 400.7d again, for a cost record a payment BOUND rather
                    -- than a keyword declared: CR 701.59c's "if evidence was
                    -- collected" on Vitu-Ghazi Inspector's enters ability.
                    -- `paidCosts`' gate, for its reason.
                    Object.bindings =
                      if resolvedOnto
                        then Map.union (Binding.paidCostRecord (Object.bindings obj)) (Object.bindings arriving)
                        else Object.bindings arriving,
                    -- CR 702.103b: "these effects last until the SPELL OR THE
                    -- PERMANENT IT BECOMES ceases to be bestowed", so the
                    -- designation crosses this one move with the object the rule
                    -- is still about. `paidCosts`' route above, but for a stronger
                    -- reason than rule 400.7d's look-back: this is not a memory
                    -- of the cast, it is the effect still running.
                    --
                    -- BATTLEFIELD ONLY, `paidCosts`' gate and for a reason the rule
                    -- states rather than implies: what a bestowed spell becomes
                    -- anywhere else is a card, and a card is no bestowed Aura.
                    Object.bestowed = Object.bestowed obj && resolvedOnto,
                    -- CR 719.4: "in every zone except the stack or the
                    -- battlefield ... a prototype card has only its normal
                    -- characteristics". This move is the stack-to-battlefield
                    -- half of that sentence, so the record crosses it and
                    -- nothing else; every other departure ends the incarnation
                    -- (CR 400.7) and CR 719.4 wants the normal characteristics
                    -- back.
                    --
                    -- BATTLEFIELD ONLY, `bestowed`'s gate above and for the same
                    -- kind of reason the rule states outright: a prototyped spell
                    -- countered on its way to a graveyard becomes a card, and a
                    -- card is in neither zone rule 719.4 excepts.
                    Object.prototyped = Object.prototyped obj && resolvedOnto,
                    -- CR 702.27a's record crosses NO move: the ability is spent
                    -- on the one destination it replaces, and only an instant or a
                    -- sorcery can carry buyback, so no permanent can reference it.
                    Object.boughtBack = False,
                    Object.unannounced = False,
                    Object.spliced = Seq.empty,
                    -- CR 400.7d a third time, and rule 702.150a is the ability
                    -- that references it: how many of the spell's Phyrexian mana
                    -- symbols were announced to be paid with life (CR 601.2b).
                    --
                    -- BATTLEFIELD ONLY, `paidCosts`' gate and for its reason: rule
                    -- 702.150a is about a permanent entering, and a countered
                    -- spell on its way to a graveyard becomes a card no compleated
                    -- ability can be on.
                    Object.phyrexianLifePaid = if resolvedOnto then Object.phyrexianLifePaid obj else 0,
                    -- CR 400.7d a fourth time, and this is the clause the rule
                    -- names last: "what mana was spent to pay those costs". CR
                    -- 107.4h's third sentence is what references it, so Berg
                    -- Strider's "if {S} was spent to cast this spell" is asked of
                    -- the permanent that spell became.
                    --
                    -- BATTLEFIELD ONLY, `paidCosts`' gate and for its reason: rule
                    -- 400.7d speaks about a permanent, and a countered spell
                    -- becomes a card no such ability can be on.
                    Object.manaSpent = if resolvedOnto then Object.manaSpent obj else Mana.MkMana [],
                    -- CR 400.7d a fifth time: which keyword's cost was paid, what
                    -- CR 702.74a's "if its evoke cost was paid" and CR 702.138b's
                    -- "escaped" ask of the permanent. BATTLEFIELD ONLY, `paidCosts`'
                    -- gate and for its reason.
                    Object.castUsing = if resolvedOnto then Object.castUsing obj else Nothing,
                    Object.castInstance = if resolvedOnto then Object.castInstance obj else Nothing,
                    -- CR 400.7d again: the zone the spell was cast from and who
                    -- cast it (`under`, CR 110.2b), what Myojin of Night's Reach's
                    -- and Nine-Lives Familiar's CR 614.1c rewrites ask of the
                    -- permanent. `paidCosts`' gate; a controller who isn't the
                    -- caster is the filter's to answer (Holder.Caster).
                    Object.castFrom = carriedFrom,
                    Object.castFromPileOf = carriedPile,
                    Object.castBy = carriedBy,
                    -- CR 305.1: who played it as a land, `under` (CR 110.2), the
                    -- one door passing CarryOver.Played being the land play's.
                    Object.landPlayedBy = if carrying == CarryOver.Played && dest == Zone.Battlefield then under else Nothing,
                    Object.chosen =
                      (Object.chosen arriving)
                        { -- CR 400.7d a sixth time, and CR 702.174b is the ability that
                          -- references it: the opponent the caster chose to pay each
                          -- instance of rule 702.174a's gift cost, which "the chosen
                          -- player" then names on the permanent the spell became.
                          --
                          -- The field's OTHER writer stamps the permanent itself as it
                          -- enters (CR 614.1c, Stuffy Doll), and this carry cannot reach
                          -- that one: a spell that chose nobody carries Nothing, which
                          -- leaves whatever the entry rewrite wrote.
                          --
                          -- BATTLEFIELD ONLY, `paidCosts`' gate and for its reason: rule
                          -- 400.7d speaks about a permanent, and a countered gift spell
                          -- becomes a card whose enters trigger never fires.
                          ObjectChoices.players = if resolvedOnto then ObjectChoices.players (Object.chosen obj) else Map.empty,
                          -- CR 400.7d a seventh time: the type a cost chose
                          -- (CostComponent.ChooseQuality), which Caller of the Hunt's
                          -- characteristic-defining ability reads on the permanent.
                          -- `players`' gate, and an entry rewrite's choice is
                          -- written after it, as there.
                          --
                          -- Unprinted: another quality a permanent spell's cost
                          -- chose. Parun.CardSpec's "no permanent card chooses a
                          -- quality other than a subtype as a cost" keeps it out.
                          ObjectChoices.subtype = if resolvedOnto then ObjectChoices.subtype (Object.chosen obj) else Map.empty
                        },
                    -- CR 123.5 / 400.7m: stickers stay on an object moving to
                    -- a public zone and apply to the new object; a hidden zone
                    -- drops them. Restamped after placeObject (CR 613.7k).
                    Object.stickers = if Game.isHiddenZone dest then Seq.empty else Object.stickers obj
                  }
              -- CR 604.2's override, handed over as the permanent leaves the
              -- battlefield. Leave.lingeringHandover is the whole of it; this
              -- road gates on the zone the object is LEAVING, which is what
              -- makes an ordinary zone change pay nothing for the read.
              handover = if fromZone == Zone.Battlefield then Leave.lingeringHandover oid lastController gs else []
          -- CR 303.4f: an Aura entering the battlefield "by any means other than
          -- by resolving as an Aura spell", where "the effect putting it onto the
          -- battlefield doesn't specify the object or player the Aura will
          -- enchant". That second clause IS `seed` being Nothing: a door supplies
          -- one exactly when the effect it carries named a destination -- CR
          -- 303.4a's target for Parun.Engine.Stack's Aura branch, which is also the
          -- only door a resolving Aura spell takes, the fixed host for
          -- Parun.Engine.Resolve.Effect.putFound's search destination (Auratouched
          -- Mage), and the host the MoveToZone arm chose among those its effect
          -- describes (EntryHost.Chosen, Nomad Mythmaker).
          -- So the rule's own exclusion is carried without this funnel asking what
          -- kind of move it is.
          --
          -- Gated on the SETTLED destination, `unlocking`'s reading one binding up:
          -- a CR 616.1 redirect that sends the Aura anywhere but the battlefield
          -- (CR 614.6: the modified event is what happens) must not raise the
          -- prompt.
          --
          -- Asked of the PRE-MOVE board, which is where the Aura still is and
          -- where the hosts already are, and of a batch's before any member moved
          -- (CR 608.2f; Daybreak Coronet's ruling of 2018-12-07), so an Aura that
          -- arrived beside this one neither admits a host nor refuses one. The
          -- scenario aura/cr-303-4f-daybreak-coronet-returned-with-rancor-has-nothing-to-enchant
          -- proves it. Attach.entryHostsFor sweeps the battlefield,
          -- the graveyards and the players still in the game, and
          -- both it and Attach.attachmentFor judge the Aura as the permanent it
          -- will be, on the battlefield as `chooser`'s (Attach.enteringUnder) --
          -- CR 109.5's "you" on its enchant ability and CR 702.16k's "Auras that
          -- player controls".
          -- Parun.AuraSpec's Crime // Punishment cases prove it. Its FACE is
          -- the other: the gate, the offer and the tag read `showing`, the card
          -- showing `entryFace` (CR 712.11a), so Journey to Eternity returned
          -- transformed is judged as Atzal, a land. Its two scenarios prove the
          -- gate; the offer and the tag are a fence, since every pool card whose
          -- arriving face alone is an Aura (disturb's, Vengeful Strangler's)
          -- enters seeded.
          --
          -- MINUS `batch`, which is CR 608.2f: the members of a batch enter
          -- simultaneously, so a would-be host arriving beside this Aura is not on
          -- the battlefield at the moment CR 303.4f's choice is made, however the
          -- funnel happens to order the two moves. Replenish over a graveyard
          -- holding an Aura and an enchantment creature is the board
          -- (Parun.AuraSpec). Nor a card the batch moves, which the board it
          -- began on still holds (Attach.hostStands).
          --
          -- Filter.CanHostSubject ALONE, because CR 303.4f's "a legal object or
          -- player according to the Aura's enchant ability and any other applicable
          -- effects" is the whole restriction -- the effect here describes no host,
          -- since one that does (EntryHost.Chosen) arrives seeded, which is the
          -- difference from CR 303.4k's Attach.turnUpHosts.
          -- A player is offered too (CR 702.5d); Parun.AuraSpec's returned Curse
          -- proves it.
          --
          -- The Aura test is the PROJECTION's subtypes (CR 205.3 -- CR 303.4 speaks
          -- about characteristics) rather than the printed type line
          -- Parun.Engine.Card.isAura reads, and the two now differ: Cloudform GRANTS
          -- itself the Aura subtype (Modification.Subtype) and the enchant
          -- ability that goes with it (Modification.GainEnchant). Unobserved here
          -- all the same: Cloudform grants both while already on the battlefield,
          -- and an Aura made by CR 611.2e's entry rider (Bronzehide Lion) is not
          -- one on this pre-move board, so seatEnteringAura seats it instead.
          --
          -- `entryFacing` and not the projection is what answers CR 708.2a, and the
          -- distinction matters: the projection sees the object in the zone it is
          -- LEAVING, where an Aura card manifested off a library (CR 701.40a) is
          -- still face up and would trip this gate. A permanent entering face down
          -- has no subtypes and no enchant ability, so it is not an Aura CR 303.4f
          -- speaks about -- it enters unattached, and Sba.fallsOff leaves it alone,
          -- reading a projection the substituted face seeds. Parun.AuraSpec's "a manifested
          -- Aura card is not an Aura" is the proof: Soul Summons manifests an Unholy
          -- Strength over two legal hosts, and dropping the conjunct raises a prompt.
          --
          -- Answering Nothing is CR 303.4g's "the Aura remains in its current
          -- zone": this funnel's CR 614.6 cancel arm above, one case over, so the
          -- object is never deleted and never re-minted (CR 400.7) and the graveyard
          -- card is the same object it always was.
          --
          -- CR 303.4g's last sentence and CR 303.4i are createTokens', where the
          -- effect names the host itself (EntryRiders.attachedTo) and a token with
          -- none is refused rather than minted.
          --
          -- CR 611.2e's `defining` effects apply as it enters, so whether it
          -- enters an Aura at all is theirs to say: an Aura card returned "as a
          -- non-Aura enchantment" (Takklemaggot) is none, and seatEnteringAura
          -- asks after placement instead, of whatever the effects made it.
          --
          -- CR 303.4g's STACK branch never reaches this gate: CR 303.4a makes a
          -- cast Aura spell target, so Parun.Engine.Stack's Aura branch always
          -- hands this funnel a seed. A permanent spell that becomes an Aura only
          -- as it enters (Copy Enchantment, CR 707.5) is not an Aura on `gs` at
          -- all; seatEnteringAura asks it after the entry loop has made the copy
          -- choice, which CR 614.12a puts first.
          let showing = Attach.showingFace entryFace oid (batchBoard oid asOf gs)
          settledSeed <-
            if dest == Zone.Battlefield && entryFacing == Facing.FaceUp && Maybe.isNothing seed && Seq.null defining && Set.member Subtype.Aura (Projection.subtypesOf oid showing)
              then do
                -- CR 303.4f's "that player" is CR 110.2a's entry controller, which
                -- is `under` -- falling back to the owner when the effect named
                -- nobody, exactly as the field's own
                -- note above says.
                let chooser = Maybe.fromMaybe pid under
                    -- entryHostsFor builds a bare source context: rule 303.4f's
                    -- restriction is the Aura's own enchant ability, so there is
                    -- no resolution whose slots the filter could name -- and
                    -- CanHostSubject, the whole filter here, names none.
                    hosts = filter (Attach.hostStands batch gs) (Attach.entryHostsFor chooser oid showing)
                chosen <- Attach.chooseEntryHost chooser oid hosts
                -- THE TAG the Aura's own enchant slot produced, never a hand-built
                -- ToObject: Sba.stillLegalEnchant compares the (pool, tag) pair, so
                -- a ToObject stored where the slot offers a ToCreature falls through
                -- and CR 704.5m buries the Aura on the next pass.
                --
                -- attachmentFor answering Nothing collapses into CR 303.4g's
                -- "remains in its current zone" too, and is unreachable rather than
                -- a second reading: entryHostsFor admits every candidate through that
                -- same function.
                pure (fmap Just (chosen >>= \h -> Attach.entryAttachmentFor chooser oid h showing))
              else pure (Just seed)
          case settledSeed of
            Nothing -> pure Seq.empty
            Just entrySeed -> do
              -- CR 708.9: the owner reveals a face-down permanent "as they move
              -- it", so here -- after CR 616.1 has settled a move that will
              -- happen, and before CR 400.7 retires the id `reveal` needs.
              -- Parun.FaceDownSpec's Synthetic Unmasking Witness group proves it.
              -- The rule's second sentence is a face-down SPELL leaving the stack
              -- for anywhere but the battlefield; Parun.FaceDownSpec's "CR 708.9
              -- a countered face-down spell is revealed" proves that half. The
              -- rule's "face-down component of a merged permanent" is
              -- componentReveals'.
              Monad.when (fromZone == Zone.Battlefield && dest /= Zone.Battlefield && Facing.isFaceDown (Object.facing obj)) $
                Reveal.reveal RevealCause.LeavingFaceDown pid oid
              Monad.when (fromZone == Zone.Battlefield && dest /= Zone.Battlefield) $
                State.modify' (\g -> Foldable.foldl' (flip Record.recordEvent) g (Reveal.componentReveals g oid))
              Monad.when (fromZone == Zone.Stack && dest /= Zone.Battlefield && Facing.isFaceDown (Object.facing obj)) $
                Reveal.reveal RevealCause.FaceDownSpell pid oid
              -- CR 601.2i: a spell that becomes no permanent as it resolves keeps
              -- the board it was cast on only for its own text.
              Monad.when (fromZone == Zone.Stack && not resolvedOnto) $
                State.modify' (Carry.forgetCastBoard fst oid)
              -- CR 603.10a's "an object that all players can see", and CR 701.9c's
              -- "without being revealed": seen by every player on `lki`, or
              -- revealed as it leaves -- by a reveal window live on the pre-move
              -- board, by the CR 616.1 loop (CR 701.20a, Nexus of Fate's "reveal
              -- Nexus of Fate"), by CR 708.9 just above, or by a player effect
              -- (Telepathy).
              -- Asked of every origin, since CR 400.2 lets a public zone hold a
              -- face-down card (a foretold one in exile).
              --
              -- Sight off `lki`, CR 603.10's board "immediately prior to the
              -- event": the live board carries the batch's earlier moves, so a
              -- card that became the top of its library partway through would
              -- read as shown by Future Sight (CR 401.5).
              -- Parun.LeavesTriggerSpec's "became the top card partway through the
              -- batch" is the proof. The windows off the live board: a batch board
              -- predates the reveal a search makes just before its move, though no
              -- board observes that half yet. Forced, so the log entry holds no
              -- thunk over the pre-move board.
              loggedByLeaving <- State.gets (Seq.drop loggedBefore . (TurnRegisters.events . GameState.turn))
              let lkiPrinted = PlayerEffect.printedRows lki
                  wasRevealed = revealedLeaving lkiPrinted gs lki loggedByLeaving oid
                  seenByAll = Foldable.all (\viewer -> Visibility.seesGiven lkiPrinted (Viewpoint.Seat viewer) oid lki == Visibility.Type.Visible) (Game.stillPlaying gs)
              sightLeaving <- pure $! if wasRevealed then Sight.Revealed else if seenByAll then Sight.Seen else Sight.Unseen
              -- CR 701.27j's rollback point; see the branch after the entry loop.
              unentered <- State.get
              State.modify' $ \g ->
                let g1 = Game.removeFromZones oid g
                 in g1
                      { GameState.objects = Map.delete oid (GameState.objects g1),
                        GameState.turn =
                          (GameState.turn g1) -- CR 506.4, first clause: "a permanent is removed from
                          -- combat if it leaves the battlefield". In the same write
                          -- that deletes the object, so nothing can observe a board
                          -- where the permanent has gone and the combat record still
                          -- calls it an attacker -- which is what CR 704.5x's
                          -- "currently attacking" asks (Battle.isBeingAttacked) --
                          -- or a blocker, which CR 509.3e's count asks.
                          --
                          -- Game.ceaseCombat and not Game.removeFromCombat, for
                          -- CR 509.1g's sake; that function's haddock has the
                          -- difference. CR 508.8's declaration history is untouched
                          -- either way.
                            { TurnRegisters.combat = if fromZone == Zone.Battlefield then TurnRegisters.combat (GameState.turn (Game.ceaseCombat oid g1)) else TurnRegisters.combat (GameState.turn g1)
                            },
                        -- Stored as the permanent goes, in the same write that
                        -- removes it: nothing can observe a board where the
                        -- permanent has left and its effect has not yet been handed
                        -- over.
                        GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = handover <> StoredEffects.continuousEffects (GameState.stored g1)},
                        GameState.snapshots =
                          (GameState.snapshots g1)
                            { -- CR 608.2h: the object ceases here, so this is the last
                              -- moment its information is known. Filed under the id it had
                              -- while it existed -- the id an ability on the stack still
                              -- carries as its source (CR 113.7) -- and as the same
                              -- record `snapshot` the Moved event below records is read
                              -- from, so the two readings of "what was it" cannot drift
                              -- apart.
                              --
                              -- Read off `lki`, the pre-batch board, and not the live
                              -- `gs`: in a simultaneous batch an Equipment with a lower id
                              -- moves before its host, and the live board has already
                              -- forgotten it. Parun.LeavesTriggerSpec's "the Equipment dying
                              -- in the same batch, ahead of its host" is the proof.
                              Snapshots.lastKnown = Map.insert oid known (Snapshots.lastKnown (GameState.snapshots g1)),
                              -- CR 608.2h's record for a STACK object, filed in the same
                              -- write and from the same board as `lastKnown` above, which
                              -- cannot keep it: rule 707.10 copies the DECISIONS, and CR
                              -- 109.3 makes none of them a characteristic, so what an
                              -- Effect.CopyStackObject needs afterwards is the whole
                              -- object. CR 702.40a's storm over a Grapeshot countered
                              -- while its trigger waited is the board.
                              --
                              -- The copiable snapshot is stamped on the way in for the
                              -- reason `lastKnown` takes one: CR 613.1a's layer is read
                              -- off `obj`, which is about to cease, and CR 707.2 asks the
                              -- copy for those values rather than for a fresh reading of a
                              -- card, and a double-faced spell's other face's beside them
                              -- (CR 707.10g; Copy.liveCopiedToken).
                              --
                              -- insertWith keeping the OLDER entry, because an arming
                              -- effect files its own reading first and rule 702.50a's
                              -- epic ("copy this spell except for its epic ability") is
                              -- not this unmodified object.
                              Snapshots.stackArchive =
                                if fromZone == Zone.Stack
                                  then let copied = Copy.liveCopiedToken oid gs in Map.insertWith (\_ old -> old) oid (obj {Object.bindings = Binding.setTurnedCopy (TokenCopy.turned copied) (Binding.setCopy (TokenCopy.values copied) (Object.bindings obj))}) (Snapshots.stackArchive (GameState.snapshots g1))
                                  else Snapshots.stackArchive (GameState.snapshots g1)
                            }
                      }
              -- CR 702.158b: a space sculptor leaving can end every sector at
              -- this moment, before anything the same resolution does next --
              -- returning the sculptor included. See SpaceSculptor.lapse.
              Monad.when (fromZone == Zone.Battlefield) (State.modify' SpaceSculptor.lapse)
              -- CR 713.8: "If a melded permanent leaves the battlefield, one
              -- permanent leaves the battlefield and two cards are put into the
              -- appropriate zone." So the leave is one event and the arrival is
              -- one CR 400.7 incarnation PER COMPONENT, each an ordinary card
              -- object naming its own printing.
              --
              -- Read through Game.componentsOf, a classifier over Source and
              -- never a case on Source.OfMeld: CR 731.3 restates this rule for a
              -- merged permanent, so mutate extends that one function
              -- rather than this branch.
              --
              -- The rule's own scope, both halves of it: FROM the battlefield
              -- ("if a melded permanent leaves the battlefield") and NOT back
              -- onto it ("two cards are put into the appropriate zone"). The
              -- origin conjunct is the rule's condition and the destination
              -- conjunct is what keeps the CR 616.1 entry loop, the CR 122.6a
              -- entering counters and CR 709.5d's designations below reading one
              -- arrival, since none of them can be reached on the split path.
              --
              -- The origin conjunct is not redundant with the destination one
              -- today only because nothing can hold Source.OfMeld outside the
              -- battlefield -- Event.meld places the melded permanent there and
              -- this split is the one road off it. That is an invariant no type
              -- enforces, so the rule's own condition is written out rather than
              -- rested on.
              --
              -- Each component goes through the same `mkObj`, so CR 400.7's
              -- forgetting (Object.newIncarnation) is what the two cards arrive
              -- with; only Object.source and what each card kept as a component
              -- (its identity, a conjured duplicate's values) differ
              -- (Game.representComponent), since each component
              -- represents itself again and not the permanent it was. CR 731.3's
              -- merged permanent can have a TOKEN component, which arrives as a
              -- token (Game.sourceOfComponent) and is then removed by CR 111.7's
              -- state-based action, rather than as a card that would sit in the
              -- graveyard for ever.
              --
              -- CR 713.8d needs nothing here: the CR 616.1 replacement loop
              -- ran ONCE above, against the melded permanent, so a replacement
              -- one player chose settles the destination for both cards --
              -- "applying one of those replacement effects to one of the two
              -- cards affects both cards". Leyline of the Void, the rule's own
              -- Example, is the pool's producer, and its ZoneChangeR names a
              -- destination and an owner rather than card-ness, so it applies to
              -- the melded permanent and both cards follow it to exile.
              let components = if fromZone /= Zone.Battlefield || dest == Zone.Battlefield then Seq.empty else Game.componentsOf (Object.source obj)
                  -- CR 903.9c, the split CommandZone.offerCommandZone settled: "that
                  -- permanent and each component representing it that isn't a
                  -- commander are put into the appropriate zone, and the card
                  -- that represents it and is a commander is put into the command
                  -- zone". CR 731.3e's is the same shape: the cards under a token
                  -- go where the row reaching only them sent them. `splitOff` is
                  -- empty on every other move, and the partition then leaves
                  -- every component headed for `dest` exactly as CR 713.8 alone
                  -- does.
                  --
                  -- The event's own `to` still names the zone the move was
                  -- headed for; each card split off announces its OWN arrival
                  -- below, as a GameEvent.CardArrived naming its zone, which is
                  -- how two arrivals in two different zones are both said.
                  --
                  -- Only a CARD component goes to the command zone, whatever
                  -- printing the others were interned under: CR 903.9c splits off
                  -- "the card that represents it and is a commander", and a token
                  -- (CR 111.6) is none. Game.componentIsToken is that read, and
                  -- Commander.commanderCardsOf takes it on the way in, so the two
                  -- agree about which component the designation can sit on. CR
                  -- 731.3e's split moves cards only, by the same read.
                  (splitComponents, destComponents) = Seq.partition (\component -> not (Game.componentIsToken component) && Map.member (Game.printingOfComponent component) splitOff) components
                  splitGroups =
                    Map.fromListWith
                      (flip (<>))
                      ( do
                          component <- Foldable.toList splitComponents
                          Just target <- [Map.lookup (Game.printingOfComponent component) splitOff]
                          pure (target, Seq.singleton component)
                      )
                  -- CR 123.5c: only the component `keeps` names takes the
                  -- departing permanent's stickers.
                  --
                  -- keepingCounters last, over the zone THIS arrival goes to.
                  asComponent keeps zone mComponent ts =
                    Carry.keepingCounters lki oid obj $
                      ( case mComponent of
                          Nothing -> mkObj entrySeed ts
                          Just component -> (Game.representComponent component (mkObj entrySeed ts)) {Object.stickers = if keeps then Object.stickers obj else Seq.empty}
                      )
                        { Object.zone = zone
                        }
              -- CR 713.8a, asked BEFORE the first placeObject: the arrangement is
              -- the order the cards are put down in, so nothing can be placed
              -- until it is settled.
              --
              -- Over the components that actually reach `dest`, which is the
              -- rule's own "the two cards": a melded commander whose owner took
              -- CR 903.9b's offer puts ONE card into the library, and one card
              -- has one arrangement.
              arranged <- Carry.arrangeComponents pid dest destComponents
              -- CR 731.3a again, for each zone the split sends cards to.
              splitArranged <-
                fmap (Seq.fromList . Foldable.concat) . Traversable.for (Map.toList splitGroups) $ \((zone, at), group) ->
                  fmap (fmap (\component -> (zone, at, component)) . Foldable.toList) (Carry.arrangeComponents pid zone group)
              let (leading, trailing) = case Seq.viewl arranged of
                    Seq.EmptyL -> (Nothing, Seq.empty)
                    c :< cs -> (Just c, cs)
              -- CR 123.5c: the owner chooses, among the components reaching a
              -- public zone, the one that keeps the stickers; asked before
              -- placement so CR 613.7k's restamp follows that object's own
              -- stamp. One candidate keeps them unasked, there being nothing to
              -- choose.
              let keepers =
                    (if Game.isHiddenZone dest then [] else fmap Left [0 .. Seq.length arranged - 1]) <> do
                      (index, (zone, _, _)) <- zip [0 :: Int ..] (Foldable.toList splitArranged)
                      Monad.guard (not (Game.isHiddenZone zone))
                      pure (Right index)
                  printingOfKeeper keeper = Game.printingOfComponent (either (Seq.index arranged) (\index -> let (_, _, component) = Seq.index splitArranged index in component) keeper)
              keeper <-
                if Seq.null components || Seq.null (Object.stickers obj)
                  then pure Nothing
                  else do
                    asked <- State.get
                    -- Game.among over the keepers' positions, the prompt naming
                    -- each by its printing.
                    let ask offered = Prompt.ChooseStickerKeeper (Decide.deciderFor (Object.owner obj) asked) (Object.owner obj) (fmap (printingOfKeeper . List.genericIndex keepers) offered)
                    picked <- Game.among Game.choose ask (zipWith const [0 ..] keepers)
                    pure (fmap (List.genericIndex keepers) picked)
              start <- State.gets (Bookkeeping.nextTimestamp . GameState.bookkeeping)
              newId <- Mint.placeObject pid (asComponent (keeper == Just (Left 0)) dest leading) dest position
              -- CR 613.7k.
              State.modify' (Game.restampStickers newId)
              trailingIds0 <-
                Traversable.for
                  (Seq.zip (Seq.fromList [1 .. Seq.length trailing]) trailing)
                  ( \(index, component) -> do
                      trailingId <- Mint.placeObject pid (asComponent (keeper == Just (Left index)) dest (Just component)) dest position
                      -- CR 613.7k.
                      State.modify' (Game.restampStickers trailingId)
                      pure trailingId
                  )
              -- CR 713.8b / 731.3b: "if a player exiles a melded permanent, that
              -- player determines the relative timestamp order of the two cards",
              -- an exception to CR 613.7m. Asked AFTER the placements, which minted
              -- the stamps Restamp.reassign permutes, and before anything reads them.
              --
              -- THE EXILER: the controller of the replacement that sent the
              -- permanent here (CR 614.1, `exiledBy`), else `under`, the resolving
              -- controller Parun.Engine.Resolve's MoveToZone passes, else the
              -- departing permanent's controller, who pays every cost that exiles a
              -- permanent. Parun.MeldSpec's Duplicant boards prove the second; the
              -- first and third are regression fences.
              --
              -- CARDS only, which is the rule's word: a token component (CR 731.2d)
              -- ceases by CR 111.7 and holds no timestamp anyone reads.
              Monad.when (dest == Zone.Exile) $ do
                placed <- State.get
                let exiler = Maybe.fromMaybe lastController (Foldable.asum [exiledBy >>= \replacer -> Projection.controllerOf replacer placed, under])
                    cards = do
                      (arrival, Just component) <- zip (newId : Foldable.toList trailingIds0) (leading : fmap Just (Foldable.toList trailing))
                      Monad.guard (not (Game.componentIsToken component))
                      pure arrival
                Restamp.orderFor exiler start cards
              -- CR 400.1's command zone is one shared area rather than one per
              -- player, so placeObject's `pid` decides nothing about where the
              -- card lands here; it is Object.owner all the same, which is rule
              -- 903.9b's "its owner" for a stolen commander.
              splitIds <-
                Traversable.for
                  (Seq.zip (Seq.fromList [0 .. Seq.length splitArranged - 1]) splitArranged)
                  ( \(index, (zone, at, component)) -> do
                      splitId <- Mint.placeObject pid (asComponent (keeper == Just (Right index)) zone (Just component)) zone at
                      -- CR 613.7k.
                      State.modify' (Game.restampStickers splitId)
                      pure (zone, at, splitId)
                  )
              -- CR 731.3b for the cards a CR 731.3e row exiled: the exiler is that
              -- row's controller.
              Monad.when (Foldable.any (\(zone, _, _) -> zone == Zone.Exile) splitIds) $ do
                placed <- State.get
                let exiler = Maybe.fromMaybe lastController (exiledBy >>= \replacer -> Projection.controllerOf replacer placed)
                Restamp.orderFor
                  exiler
                  start
                  ( do
                      (Zone.Exile, _, splitId) <- Foldable.toList splitIds
                      pure splitId
                  )
              -- CR 401.4 / 404.3, as for `dest` below.
              Foldable.for_ (Map.keys splitGroups) $ \(zone, at) -> do
                let into = fmap (\(_, _, splitId) -> splitId) (filter (\(zone', at', _) -> (zone' == zone) && (at' == at)) (Foldable.toList splitIds))
                Monad.when (zone == Zone.Library && Maybe.isNothing shuffling) (State.modify' (Record.noteArrival pid (ArrivalEnd.IntoLibrary at) (Seq.fromList into)))
                Monad.when (zone == Zone.Graveyard) (State.modify' (Record.noteArrival pid ArrivalEnd.OntoGraveyard (Seq.fromList into)))
              let trailingIds = trailingIds0 <> fmap (\(_, _, splitId) -> splitId) splitIds
              -- `newId` heads the answer, so a caller that can only act on one
              -- object acts on the first card the arrangement named -- the first
              -- the meld recorded, where nobody was asked for one.
              let arrivals = newId <| trailingIds
              -- CR 400.7a, and BEFORE the entry loop below rather than after this
              -- funnel returns: CR 614.12 decides an entry row against "continuous
              -- effects that already exist and would apply to the permanent", so a
              -- text change made to the permanent SPELL has to name the new
              -- incarnation before its own row is read. Parun.ReplacementSpec's
              -- Tidewalker case is the proof: hacked Island -> Swamp on the
              -- stack, its own "enters with a time counter for each Island"
              -- counts Swamps.
              --
              -- Gated on the SETTLED destination, because both exceptions
              -- carryOver makes are for "the permanent that spell becomes" (CR
              -- 400.7a, CR 400.7c) and a permanent spell a CR 614.6 redirect
              -- sent anywhere else becomes no permanent. CR 608.3e is the
              -- rulebook's own case of the same shape. Parun.ReplacementSpec's
              -- "a redirected permanent spell carries nothing over" is the
              -- proof.
              Monad.when (dest == Zone.Battlefield) (Carry.carryOver carrying oid newId)
              -- Alchemy's "perpetually", an exception to CR 400.7 that no
              -- rule of the CR states. UNGATED, unlike Carry.carryOver: the printed
              -- sentence follows the object through every zone change and in
              -- both directions, so the destination decides nothing here and
              -- Parun.Types.CarryOver is not consulted either -- a perpetual
              -- effect follows an object the caller did not mean to carry
              -- anything else over for.
              --
              -- `arrivals` and not `newId`, which is the other half of the same
              -- contrast: CR 713.8c gives an effect that finds what a melded
              -- permanent became BOTH cards, so a perpetual effect follows the
              -- arrangement's trailing card too.
              Carry.perpetuate oid arrivals
              -- CR 122.1 / 614.1a: the redirect said the card arrives with
              -- counters (Goliath Daydreamer). After placeObject, which mints
              -- the object they go on, and before the Moved event, so nothing
              -- sees the card there without them.
              Foldable.for_ arrivingWith $ \(cause, kind, n) ->
                Foldable.for_ (newId <| trailingIds0) $ \arrival ->
                  putCounters cause arrival kind n
              -- CR 701.24a: the redirect said to shuffle the card into a library,
              -- and it is in one now -- the earliest point at which "shuffle it
              -- into its owner's library" is a whole action rather than half of
              -- one. AFTER placeObject for that reason, and before the Moved
              -- event so nothing outside the move sees an unshuffled library.
              --
              -- Ungated on the settled destination, which is CR 701.24c and CR
              -- 701.24d rather than a shortcut: the library is shuffled even when
              -- the object is not in it. data/scenarios/commander's
              -- cr-701-24c-darksteel-colossus-put-into-the-command-zone-still-has-its-library-shuffled
              -- proves it, CR 903.9b moving the card on.
              --
              -- The OWNER's library, CR 400.3: every zone this funnel places into
              -- is keyed by owner, and `pid` is the id placeObject was handed.
              --
              -- CR 701.24g: around the cards this scope already put at an end of
              -- that library (shuffleAroundArrivals).
              Foldable.for_ shuffling (\cause -> Caused.causedBy cause (Library.shuffleAroundArrivals pid))
              -- CR 401.4: a redirect INTO a library at a stated end, for the
              -- scope's owner to arrange (arrangeArrivals). A move headed for
              -- a library already had its order settled by its instruction
              -- (Parun.Engine.Resolve.Common.settleArrivals), and a shuffle
              -- leaves no position to arrange. CR 404.3: every move into a
              -- graveyard, whatever sent it there.
              Monad.when (dest == Zone.Library && requestedDest /= Zone.Library && Maybe.isNothing shuffling) $
                State.modify' (Record.noteArrival pid (ArrivalEnd.IntoLibrary position) (newId <| trailingIds0))
              Monad.when (dest == Zone.Graveyard) $
                State.modify' (Record.noteArrival pid ArrivalEnd.OntoGraveyard (newId <| trailingIds0))
              -- CR 614.1c-d: entry replacements apply to BATTLEFIELD entries and
              -- nowhere else. CR 616.1g's nesting of one event inside another is
              -- expressed as call nesting rather than a field. `batch` is the
              -- same-batch siblings, empty for every door but changeZoneEnteringIn
              -- (CR 614.12a; see applyReplacementsIn for why 614.12a and not
              -- 614.13a).
              -- The refusal, beside the graveyard incarnation a refusal FROM THE
              -- STACK leaves (CR 608.3e's and CR 303.4g's road, which the
              -- entry-restriction arm above answers the same way): a countered
              -- card Desertion would have put onto the battlefield is still
              -- countered when its entry is refused here.
              refusal <-
                if dest /= Zone.Battlefield
                  then pure Nothing
                  else do
                    -- CR 122.6a: the counters the EFFECT says the object enters with --
                    -- undying's and persist's "with a +1/+1 counter on it". Into the
                    -- pending map before the entry loop, so the loop's own CR 616.1 pool
                    -- can scale them and flushEnteringCounters places what it settles on
                    -- -- exactly as the EntryRewrite.WithCounters arm inside the loop
                    -- does. Still inside the move and before the Moved event below, so
                    -- nothing outside the entry can see the permanent without them (the
                    -- tap state's reason, one field over).
                    --
                    -- Before the loop rather than during it, which no card observes: no
                    -- entry replacement in the pool reads a counter the entering object
                    -- already has, and the two are simultaneous in the rules anyway.
                    --
                    -- That claim is WIDER than it was. These counters used to be on the
                    -- object by the time the loop began; now they sit pending for the
                    -- loop's whole duration, so a row reading them would answer
                    -- differently at every iteration rather than only before the first.
                    -- Checked when the pending map landed: Filter.HasCounters and
                    -- Replacement.admitsEntry are two readers a row could reach a
                    -- counter through, and a filter naming power or toughness is a
                    -- third, via Projection.counterGathered (CR 614.12); none of the
                    -- three is fed by an entering permanent's own pending counters
                    -- today.
                    -- CR 611.2e: the instruction's "is" effects apply simultaneously
                    -- with entering, so they are stored before the CR 614.1c entry
                    -- loop, the counters and the Moved event, each later than the
                    -- permanent's own timestamp (CR 613.7n). An Aura they make is
                    -- seated by seatEnteringAura (CR 303.4f, 303.4g), and a refusal
                    -- rolls them back with the move. The Bronzehide Lion scenarios
                    -- under data/scenarios/aura prove it.
                    State.modify' (\g -> Foldable.foldl' (Entry.storeEntryEffect newId) g defining)
                    withheld <- Counters.placeRiderCounters newId entering
                    -- CR 400.7d: for the span of the loop, the permanent names the
                    -- spell it is becoming, which the Moved event below does only
                    -- once it has entered (Ancient Imperiosaur's "each creature that
                    -- convoked it"). Restored rather than cleared, as runEntry's own
                    -- spans are.
                    spellsBefore <- State.gets (Scratch.enteringSpells . GameState.scratch)
                    let withSpells spells g = g {GameState.scratch = (GameState.scratch g) {Scratch.enteringSpells = spells}}
                    Monad.when resolvedOnto (State.modify' (withSpells (Map.insert newId oid spellsBefore)))
                    -- CR 614.15: the riders conditioned on the entrant, rows for
                    -- this entry alone: EntryRiders.tappedIf, and each counter
                    -- whose gate does not admit it yet.
                    let conditions =
                          fmap (\gate -> (gate, EntryRewrite.EntersTapState TapState.Tapped)) (Maybe.maybeToList tappedIf)
                            <> fmap (\(gate, kind, n) -> (gate, EntryRewrite.WithCounters (WithCounters.MkWithCounters (Map.singleton kind (Quantity.Type.Literal (toInteger n)))))) withheld
                    conditional <- Traversable.for conditions $ \(gate, rewrite) -> State.state (Replacement.installEntrantRow newId (Maybe.fromMaybe pid under) gate rewrite)
                    refusal <- runEntry settle seat (Just fromZone) (Game.entryOriginOf oid unentered) batch newId
                    Foldable.for_ conditional (State.modify' . Replacement.forgetRow)
                    State.modify' (withSpells spellsBefore)
                    fallen <- case refusal of
                      Nothing -> pure Seq.empty
                      -- CR 614.1a: EntryRewrite.PayToEnter's "if you don't, put
                      -- it into its owner's graveyard", and
                      -- EntryRewrite.ExileFromGraveyard's "if you can't", the
                      -- entry unmade as CR 701.27j's is below. A card that was already in the graveyard
                      -- stays there.
                      Just EntryRefusal.Unpaid -> do
                        Game.rollBackTo unentered
                        State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.refusedEntries = fmap (Set.insert oid) (Scratch.refusedEntries (GameState.scratch g))}})
                        if fromZone == Zone.Graveyard then pure Seq.empty else changeZoneReturning settle oid Zone.Graveyard
                      -- CR 303.4g: an Aura with nothing to enchant "remains in its
                      -- current zone, unless that zone is the stack", which puts it
                      -- into its owner's graveyard instead. Copy Enchantment that
                      -- copied Betrayal with no creature to steal from;
                      -- Parun.CopySpec's Betrayal pair proves the stack branch, and
                      -- no test drives another origin.
                      Just EntryRefusal.Unhosted -> do
                        Game.rollBackTo unentered
                        if fromZone == Zone.Stack then changeZoneReturning settle oid Zone.Graveyard else pure Seq.empty
                      -- CR 614.17d with CR 608.3e and CR 400.4a: the
                      -- EntryRestriction branch above's answer, for a permanent
                      -- that can't enter as it would exist.
                      Just EntryRefusal.Prohibited -> do
                        Game.rollBackTo unentered
                        if fromZone == Zone.Stack then changeZoneReturning settle oid Zone.Graveyard else pure Seq.empty
                      -- CR 614.6 / 614.12: a battlefield-bound redirect, asked inside
                      -- the entry loop (Replacement.matchesPrinted), takes the card,
                      -- so the entry is unmade for the card alone (unenter) and the
                      -- modified event is the move,
                      -- from where it was, that happens instead; the answer is where
                      -- it landed, as for a redirect the loop above settled. Proved
                      -- by the scenario
                      -- hallowed-moonlight-exiles-a-card-that-enters-as-a-copy-of-a-creature.
                      -- CR 701.24a: the redirect's shuffle follows that move
                      -- (dont-blink-shuffles-the-library-a-blinked-creature-goes-into).
                      Just (EntryRefusal.Diverted zone end shuffles) -> do
                        State.modify' (Carry.unenter unentered oid newId)
                        landed <- changeZoneWithCause settle discarded Nothing Nothing asOf batch oid zone end Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried resolving Seq.empty
                        Foldable.for_ shuffles (\cause -> Caused.causedBy cause (Library.shuffleForEntry pid))
                        pure landed
                    -- CR 614.6 / 608.2f: a card an entry sent elsewhere was where
                    -- it was until then. One that stayed put is no new object.
                    Foldable.for_ (Game.entryOriginOf oid unentered) $ \from ->
                      Foldable.for_ (Seq.filter (/= oid) fallen) (\landed -> noteOrigin landed from)
                    pure (fmap (\r -> (r, if fromZone == Zone.Stack || Mint.isDiverted r then fallen else Seq.empty)) refusal)
              -- Read off the refusal and not off whether `newId` still names an
              -- object: the graveyard move above re-mints from the rolled-back
              -- counter, so the card arriving there can carry that same id.
              let refused = Maybe.isJust refusal
              -- CR 701.27j: a resolving double-faced spell that entered
              -- transformed onto an instant or sorcery back face "doesn't enter
              -- the battlefield, and is instead put into its owner's graveyard";
              -- from any other zone, CR 304.4 / 307.4 leave it where it was.
              -- Asked AFTER the entry loop, because CR 616.1d's EntersTransformed
              -- rewrite is what decides the face; nothing has observed the
              -- permanent yet (no Moved event), so the entry is unmade back to
              -- `unentered`, CR 111.5's rollback shape in createTokens. A spell
              -- then takes the ordinary stack-to-graveyard move, as the
              -- EntryRestriction branch above does; that move runs CR 616.1 again,
              -- so a graveyard replacement would apply to it, which no case
              -- proves. Parun.DaytimeSpec's Dusklit Conjurer cases prove the rest,
              -- Double Major for the rule's copy clause and Exhume for CR 304.4.
              instantFace <- State.gets (Entry.showsInstantBackFace newId)
              if refused || (dest == Zone.Battlefield && instantFace)
                then
                  if refused
                    then pure (foldMap snd refusal)
                    else do
                      Game.rollBackTo unentered
                      if fromZone == Zone.Stack then changeZoneReturning settle oid Zone.Graveyard else pure Seq.empty
                else do
                  -- CR 709.5h: an ability that triggers on a door opening fires "regardless
                  -- of whether it was given that designation while entering the
                  -- battlefield or after entering the battlefield", so the entry
                  -- designation `unlocking` wrote into mkObj above needs its event too.
                  -- Recorded rather than routed through unlockHalves, which would find the
                  -- door already open and record nothing: writing the designation inside
                  -- the move is what CR 709.5d's "as it enters" asks for, and the event is
                  -- what CR 709.5h asks for -- two rules, and the entry is the one place
                  -- they are not the same write.
                  --
                  -- BEFORE the Moved event, so a Room's own "when you unlock this door"
                  -- and its "when this enters" are gathered in one scan with the door's
                  -- event first. The two are simultaneous and CR 603.3b lets their
                  -- controller order them on the stack, so nothing observable rides on
                  -- which is logged first.
                  --
                  -- CR 709.5i's flag is computed here too, through the same
                  -- `fullyUnlockedAfter` unlockHalves uses, against the designations
                  -- `mkObj` wrote (`entryUnlocked`) and the copiable halves
                  -- (Game.halvesOf) unlockHalves reads too. Always False on THIS
                  -- route, and that is CR 709.5d rather than a shortcut: an entry
                  -- gives at most ONE designation, so a two-door Room can never
                  -- arrive fully unlocked. CR 709.5i's second branch is reached from
                  -- unlockHalves instead, which can give both at once.
                  --
                  -- The ACTOR is CR 110.2a's entry controller, the `chooser` above:
                  -- rule 709.5d gives the designation with no player taking an action,
                  -- and the permanent's own controller is the only player the rule
                  -- connects to it -- which is also the player a Room's own "when you
                  -- unlock this door" reads as "you" (CR 109.5).
                  Foldable.for_ (if unlocking then Maybe.maybeToList shown else []) $ \half ->
                    State.modify' (Record.recordEvent (GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked newId (Maybe.fromMaybe pid under) half (Status.fullyUnlockedAfter entryUnlocked halves))))
                  -- CR 603.2g: record the RESOLVED event, carrying the NEW object's id --
                  -- what an enters trigger scans -- alongside the id it had in `fromZone`,
                  -- which is the key `lastKnown` is filed under and so the only route back
                  -- once CR 400.7 has minted a new incarnation (CR 603.10a's look-back
                  -- reads it). Recorded LAST, so the entry loop's choices are locked in
                  -- before any trigger or SBA can observe the object.
                  -- CR 608.3c and CR 303.4f: a permanent that ARRIVES attached became
                  -- attached, which is the half Event.attach cannot record -- there is
                  -- no CR 701.3 move here, the seed goes on the incarnation `mkObj`
                  -- mints and the id it names did not exist a moment ago. Bramble
                  -- Elemental's "whenever an Aura becomes attached to this creature"
                  -- fires for a cast Pacifism through this line and for Crown of the
                  -- Ages through the other one.
                  --
                  -- Gated on the SETTLED destination, `unlocking`'s reading: a seed
                  -- rides along on every move (mkObj writes the field whatever the
                  -- zone), and only the battlefield has attachments. CR 614.6's
                  -- redirect elsewhere leaves it unread and unrecorded.
                  --
                  -- Carries `newId`, the CR 400.7 incarnation, rather than the id the
                  -- Aura spell had on the stack: that is the object a trigger scan
                  -- will find attached.
                  --
                  -- Read back off the ENTERED object rather than off `entrySeed`,
                  -- which is what widened this line: the seed decides how the
                  -- incarnation is minted, and the EntryRewrite.EntersAttachedTo arm
                  -- writes Object.attachedTo during the CR 616.1 loop afterwards, so
                  -- the seed alone would miss a permanent that arrived attached by
                  -- its own static ability. Every seeded road still reaches it --
                  -- `mkObj` writes the seed into this same field.
                  Monad.when (dest == Zone.Battlefield) (arrivedAttached newId)
                  -- CR 607.2b: this move ended in exile because somebody's replacement
                  -- effect sent it there, so the arriving card is linked to THAT
                  -- object. Filed here, at the one place the CR 400.7 incarnation
                  -- first has an id, and before the Moved event so nothing can read
                  -- the arrival with the link missing.
                  --
                  -- Resolve.recordExiledWith's diff runs afterwards and would
                  -- otherwise file this same card against whatever effect was
                  -- running; its insertWith keeps the entry already present, which is
                  -- what makes this write the one that stands.
                  --
                  -- Every arrival is linked, not just the first: CR 713.8c gives an
                  -- effect that finds what a melded permanent becomes both cards, and
                  -- CR 607.2b's link is exactly such a finding.
                  Foldable.for_ (if dest == Zone.Exile then exiledBy else Nothing) $ \linked ->
                    Foldable.for_ arrivals $ \arrival ->
                      State.modify' (\g -> g {GameState.exiledWith = Map.insert arrival ExileLink.MkExileLink {ExileLink.source = linked, ExileLink.ability = Nothing, ExileLink.acquisition = Game.acquisitionOf linked g, ExileLink.chosen = False, ExileLink.controller = Projection.controllerWithLastKnown linked g, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty} (GameState.exiledWith g)})
                  -- ONE Moved event for the whole move, which is CR 713.8's first
                  -- clause: one permanent leaves the battlefield. `newId` is the
                  -- first arrival, so a trigger reading the destination end of this
                  -- event finds one of the two cards, and the rest are announced by
                  -- the CardArrived events below.
                  --
                  -- CR 713.8e's two halves come out of that split: an effect that
                  -- needs the number of OBJECTS that changed zones folds the Moved
                  -- events one at a time and sees one, and one that needs the number
                  -- of CARDS folds this event and every CardArrived below and sees
                  -- two (Parun.Engine.Count.snapshotView, data/scenarios/meld/'s CR 713.8e cases).
                  --
                  -- The OTHER arrivals ride along in Moved.otherArrivals as well as in the
                  -- CardArrived events below, which is CR 713.8c: "if an effect can
                  -- find the new object that a melded permanent becomes as it leaves
                  -- the battlefield, it finds both cards." eventBindings reads them
                  -- through Moved.arrivals and binds CR 400.7e's `became` slot as a
                  -- group, so a trigger's payload acts on each card. Empty for every
                  -- move but this one.
                  --
                  -- CR 701.3d's "this includes if that Aura, Equipment, or
                  -- Fortification leaves the battlefield": an attached permanent that
                  -- is leaving becomes unattached from whatever it was on. Read off
                  -- `obj`, the PRE-MOVE object, since CR 400.7 has already taken the
                  -- live one away. Ahead of the Moved event, which is the order the
                  -- rule's own sentence takes -- the unattachment is part of the
                  -- leaving rather than a consequence of it.
                  --
                  -- The BATTLEFIELD conjunct is the rule's own scope; an object in any
                  -- other zone carries no attachment for CR 701.3a to have made.
                  Monad.when (fromZone == Zone.Battlefield) $
                    Foldable.for_ (Object.attachedTo obj) (Caused.unattach lki oid)
                  -- CR 701.3d's "the object leaves the zone it was in", the host's end.
                  Monad.when (fromZone == Zone.Battlefield) (Caused.unbestowFrom lki oid)
                  seenArriving <- State.gets (Visibility.seenByEveryone newId)
                  causer <- State.gets (Scratch.causing . GameState.scratch)
                  removing_ <- State.gets (Scratch.removing . GameState.scratch)
                  underWay <- State.gets (Scratch.activating . GameState.scratch)
                  -- CR 608.2i: the arrival as it stands, after runEntry above.
                  arrivedAs <- State.gets (Projection.objectSnapshot newId)
                  -- CR 712.9 / 712.10: a land play and a resolving spell carry
                  -- the face their player chose; any other door's `shown` is
                  -- CR 712.11a's rider.
                  turnedOver <- State.gets (Game.entersTransformed (if carrying == CarryOver.NotCarried then Nothing else shown) newId)
                  Monad.when (fromZone == Zone.Battlefield) (State.modify' (Record.fileBoardBefore lki))
                  -- CR 731.3 / 713.8: one permanent leaves, so the Moved and
                  -- every CardArrived below are ONE event (CR 603.2c). The
                  -- scenarios under data/scenarios/mutate named for a mutated
                  -- Nyx Weaver prove it.
                  State.modify' Record.openEventGroup
                  State.modify'
                    . Record.recordEvent
                    . GameEvent.Moved
                    $ Moved.MkMoved
                      { Moved.change = ZoneChange.MkZoneChange oid newId fromZone dest,
                        Moved.characteristics = snapshot,
                        Moved.otherArrivals = trailingIds,
                        -- One object left, `oid`: only a meld's entry departs more.
                        Moved.otherDepartures = Seq.empty,
                        -- A spell's own resolution move: CR 608.2n's, where `resolving`
                        -- is True only at changeZoneResolvingReturning's door, and CR
                        -- 608.3's onto the battlefield, Parun.Engine.Stack's Carried.
                        Moved.duringResolution = resolving || (carrying == CarryOver.Carried && dest == Zone.Battlefield),
                        Moved.sightLeaving = sightLeaving,
                        Moved.seenArriving = seenArriving,
                        Moved.causedBy = causer,
                        -- CR 701.8a / 701.21a / 701.25a / 614.6: wherever a replacement
                        -- sends it (Rest in Peace's ruling of 2018-03-16).
                        Moved.removal = fmap snd (Foldable.find ((== oid) . fst) removing_),
                        Moved.arrived = arrivedAs,
                        Moved.whileActivating = underWay,
                        -- CR 110.2a / 608.3a / 116.2a: runEntry's putter
                        -- (entryPutter): `under` is the player instructed, the
                        -- resolving spell's controller or the land's player,
                        -- and Nothing for each owner (Myr Servitor's "each
                        -- player returns"). Proved by
                        -- data/scenarios/arboria/cr-110-2a-arboria-credits-each-owner-a-myr-servitor-returns.json.
                        Moved.putBy = if dest == Zone.Battlefield then Just (entryPutter putting under pid) else Nothing,
                        Moved.enteredTransformed = turnedOver,
                        Moved.fromNothing = False
                      }
                  -- CR 713.8's second clause: "two cards are put into the
                  -- appropriate zone". One event per card AFTER the leading one,
                  -- which the Moved event above already announces -- so CR 713.8's
                  -- Example comes out as written, a "whenever a creature dies"
                  -- ability seeing one event and a "whenever a card is put into a
                  -- graveyard from anywhere" ability seeing two.
                  --
                  -- The departing id is the melded permanent's, as the Moved event's
                  -- is: one permanent left, and CR 608.2h's record is filed under
                  -- that id for both.
                  --
                  -- Each card's OWN destination rather than the move's, CR 903.9c
                  -- splitting a melded commander's two cards across two zones.
                  --
                  -- No characteristics snapshot: the departing permanent's is on the
                  -- Moved event beside this, and the arriving CARD is a live object
                  -- in a public zone for a trigger to read.
                  Foldable.for_ (fmap ((,) dest) trailingIds0 <> fmap (\(zone, _, splitId) -> (zone, splitId)) splitIds) $ \(zone, arrival) ->
                    State.modify'
                      . Record.recordEvent
                      . GameEvent.CardArrived
                      $ ZoneChange.MkZoneChange oid arrival fromZone zone
                  State.modify' Record.closeEventGroup
                  -- CR 701.24a: the redirect's shuffle came before the Moved
                  -- event named the arrivals, so the ones it showed are
                  -- re-minted now, where the shuffle left them.
                  Monad.when (Maybe.isJust shuffling) (State.modify' (Reveal.forgetAllShown arrivals))
                  pure arrivals

-- CR 701.3b and CR 701.3c: store the attachment, restamp, and record it -- and
-- rule 701.3d's unattachment from the old host, when there was one.
--
-- CR 303.4j for an Aura -- "the Aura doesn't move" -- and CR 701.3b's first
-- sentence for the rest. A FAILURE MODE, not a fizzle: the only thing that does
-- not happen is the move, and in particular the subject stays attached to its old
-- host rather than becoming unattached, so CR 704.5m has nothing to bury. Neither
-- event is recorded on that branch, which is CR 701.3b in as many words -- the
-- permanent did not become attached, and so it did not become unattached either.
--
-- CR 701.3b's SECOND sentence is checked here rather than left to the caller:
-- attaching a permanent to the object or player it is already attached to "does
-- nothing", so there is no restamp and no event. Two of the three callers cannot
-- reach it -- Attach.hostsFor never offers the current host -- and CR 702.6a's
-- equip, whose target is any creature its controller controls, can.
--
-- CR 701.3c: attaching to a DIFFERENT object gives it a new timestamp, which CR
-- 613.7 orders layer effects by.
--
-- LIVES HERE rather than in Parun.Engine.Attach, which is where the legality
-- reading it asks (Attach.attachmentFor) still lives: Event imports Attach, so a
-- recordEvent call from there would invert the edge. All three call sites -- this
-- module's CR 303.4k rewrite and Parun.Engine.Resolve's Attach and AttachTarget
-- opcodes -- already see this module.
--
-- The event carries the tag attachmentFor produced rather than the caller's
-- `destination`, so a reader sees the same Recipient Object.attachedTo holds.
attach :: ObjectId.ObjectId -> Recipient.Recipient -> Game.Type.Game ()
attach = attachVia Attach.attachmentFor

-- The body of both, parameterised by the legality reading.
attachVia :: (ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient) -> ObjectId.ObjectId -> Recipient.Recipient -> Game.Type.Game ()
attachVia legality subject destination = do
  gs <- State.get
  case Attach.moveFor legality subject destination gs of
    Nothing -> pure ()
    Just attachment -> do
      -- CR 613.7k: the stickers on it take new timestamps right after this CR
      -- 613.7e one. A regression fence: no test attaches a stickered permanent.
      let (ts, gs1) = Game.freshTimestamp gs
          move o = o {Object.attachedTo = Just attachment, Object.timestamp = ts}
      State.put (Game.restampStickers subject gs1 {GameState.objects = Map.adjust move subject (GameState.objects gs1)})
      -- CR 701.3d's first route, and the one this funnel is the sole producer of:
      -- moving an already-attached permanent onto a DIFFERENT host makes it cease
      -- to be attached to the old one. Ahead of the attachment event, which is the
      -- order rule 701.3a's own words take -- "take it from where it currently is
      -- and put it onto that object" -- and read off `gs`, the board before the
      -- move, since the write above has already overwritten the field.
      --
      -- After the State.put and not before it: that put is built from `gs`, so an
      -- event recorded ahead of it would be thrown away with the rest of the
      -- pre-move state.
      --
      -- Attach.moveFor is what keeps a re-attach to the SAME host from reaching
      -- here: CR 701.3b makes that "do nothing", so neither event fires.
      Foldable.for_ (Game.lookupObject subject gs >>= Object.attachedTo) (Caused.unattach gs subject)
      becameAttached subject attachment

-- CR 303.4 / 301.5e: a permanent that ARRIVES attached became attached, with
-- no CR 701.3 move; read off the entered object, whose host the seed, the
-- EntryRewrite.EntersAttachedTo arm or seatEnteringAura wrote. Called before
-- the arrival's Moved event, so the choice is made as it enters.
arrivedAttached :: ObjectId.ObjectId -> Game.Type.Game ()
arrivedAttached oid = do
  settled <- State.gets (Game.lookupObject oid >=> Object.attachedTo)
  Foldable.for_ settled (becameAttached oid)

-- The tail both roads share. CR 607.2d: an "as this becomes attached" choice
-- (Dinosaur Headdress, Sanctuary Blade), made once the permanent is on its
-- host so a copy lands there. The copy and attach scenarios named for CR
-- 607.2d prove the move; the Danitha, Benalia's Hope scenarios prove arrival.
becameAttached :: ObjectId.ObjectId -> Recipient.Recipient -> Game.Type.Game ()
becameAttached subject host = do
  Monad.void (applyReplacements (ProposedEvent.WouldBecomeAttached subject))
  State.modify'
    . Record.recordEvent
    $ GameEvent.BecameAttached
      BecameAttached.MkBecameAttached
        { BecameAttached.attachment = subject,
          BecameAttached.host = host
        }

-- CR 608.2f: the sacrifice funnel for a whole batch one instruction named -- All
-- Is Dust's "each player sacrifices all permanents they control that are one or
-- more colors", Golgothian Sylex's sweep, an edict naming several seats. "In
-- most cases, each such action is processed simultaneously", so the members are
-- ONE event against ONE board rather than a sequence.
--
-- PAIRED rather than a player and a list, because CR 701.21a makes the
-- sacrificing player a fact about each member: an edict's batch spans seats, and
-- the rule's "a permanent they don't control" is asked of each pair.
sacrificeAll :: Settle.Settle -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game ()
sacrificeAll settle = Monad.void . sacrificeAllReturning settle

-- sacrificeAll, answering destroyReturning's pairs: each permanent it actually
-- sacrificed, under its battlefield id, with the incarnations its move minted
-- (CR 400.7), for a caller that names what was put into a graveyard this way.
sacrificeAllReturning :: Settle.Settle -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
sacrificeAllReturning settle = sacrificeIn settle SacrificeCause.Ordinary Nothing

-- The shared body. Two readers of a board, split the way destroyIn splits its
-- three:
--
--   1. Both refusals below and the CR 616.1 replacement loop the graveyard move
--      runs read `gs`, the containing event's board. That is CR 608.2f / 704.3's
--      "single event" reading: who controlled a permanent and whether it could be
--      sacrificed are facts about the moment the event's conditions were judged,
--      and an effect belonging to a permanent the same event is removing still
--      applies.
--   2. The existence and zone filter reads `live`, per CR 614.7's shape: a
--      permanent an earlier part of the event already moved is not on the
--      battlefield, so nothing is sacrificed for it.
--
-- TWO refusals live here, and the arms below cite each: CR 701.21a's "a permanent
-- they don't control", and CR 101.2's "can't" beating a rule or effect's "can" --
-- a permanent under a Parun.Types.ObjectRestriction. Both are asked at the
-- funnel, so a caller that named a victim without consulting
-- Parun.Engine.Replacement.sacrificeCandidates cannot get past either.
--
-- CR 701.21a also forbids sacrificing a permanent you do not control, which is why
-- each member carries the sacrificing player. Enforced here at the one funnel
-- rather than trusted from each caller: a cost payment, a triggered ability's own
-- source and `apply`'s CR 614.1c as-enters sacrifice are controlled by the paying
-- player by construction, but an edict's victim is a permanent a PLAYER named.
--
-- Records GameEvent.PermanentSacrificed, which is what makes CR 603.10a's
-- "abilities that trigger when a player sacrifices a permanent" expressible: CR
-- 700.4 makes a sacrifice a death, so the Moved event changeZone writes below is
-- the one a destruction writes too and cannot say what the move WAS. Written HERE
-- rather than at each caller for the reason the controller check is: this is the
-- one funnel.
--
-- BEFORE the zone change, and naming the PRE-MOVE id, which is CR 603.10a's
-- look-back. CR 701.21a's sacrifice is the game action, so a replacement that
-- redirects the move -- Rest in Peace exiling it instead -- does not un-sacrifice
-- the permanent, and an event recorded afterwards would either name an
-- incarnation the redirection never produced or not be recorded at all.
--
-- The whole body is ONE event, destroyIn's bracket for destroyIn's reason: CR
-- 608.2f makes an action taken on multiple objects simultaneous, and every caller
-- hands a batch one instruction or one CR 704.3 pass named.
sacrificeIn :: Settle.Settle -> SacrificeCause.SacrificeCause -> Maybe GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
sacrificeIn settle cause asOf victims = Record.simultaneously $ do
  began <- State.get
  -- A sacrifice among what replaced a destruction, or one member's of a loop's
  -- action, is part of that event (asPartOf): Crackling Emergence's, Oath of
  -- Lim-Dûl's.
  replaced <- State.gets (Snapshots.enclosingEvent . GameState.snapshots)
  let gs = Maybe.fromMaybe began (Foldable.asum [asOf, fmap EnclosingEvent.board replaced])
  fmap Foldable.concat . Traversable.for victims $ \(pid, oid) -> do
    live <- State.get
    case Game.lookupObject oid live of
      Nothing -> pure []
      Just obj -> case Object.zone obj of
        -- CR 701.21a: "A player can't sacrifice something that isn't a permanent, or
        -- something that's a permanent they don't control." The zone case below is
        -- the first clause; this is the second. Enforced HERE, at the one funnel,
        -- rather than trusted from each caller -- the callers are a cost payment, a
        -- trigger's own source, `apply`'s CR 614.1c as-enters sacrifice, and an
        -- edict whose victim a player NAMED, and only the last of those could ever
        -- be wrong. Resolve's Effect.Sacrifice road asks the same question of the
        -- permanent before it gets here (Resolve.sacrificerFor), since a
        -- printed "its controller sacrifices it" names a player this arm could only
        -- refuse.
        Zone.Battlefield
          | Projection.controllerOf oid gs /= Just pid -> pure []
          -- CR 101.2: "if a rule or effect allows or directs something to happen,
          -- and another effect states that it can't happen, the 'can't' effect
          -- takes precedence" -- Garland, Royal Kidnapper's "can't be sacrificed".
          -- CR 101.3 says what happens instead: "any part of an instruction that's
          -- impossible to perform is ignored", so nothing moves, no event is
          -- recorded, and no destruction is substituted.
          --
          -- The SECOND of the two gates, and it earns its place at the funnel:
          -- Effect.Sacrifice names its victims through an ObjectRef and consults
          -- no candidate list at all, which is how Lightning Skelemental's "at the
          -- beginning of the end step, sacrifice this creature" reaches here.
          -- data/scenarios/object-restriction/cr-101-2-whole-cards-a-stolen-lightning-skelemental-is-not-sacrificed-at-end-of-turn.json
          -- proves that path goes through this arm and no other -- gating only the candidate list leaves it green.
          --
          -- The other two callers that name a victim outright answer CR 101.2
          -- before they get here as well, and for their own reasons:
          -- Parun.Engine.Cost refuses the SacrificeThis cost so CR 118.3 is not
          -- broken, and Parun.Engine.Sba drops a CR 704.5s Saga so CR 704.3's
          -- repeat terminates. This arm is the backstop under both.
          | ObjectRestriction.cantBeSacrificed oid gs -> pure []
          -- CR 101.2 again, over the player: an effect says the spell or
          -- ability causing this sacrifice can't cause it (Tamiyo, Collector
          -- of Tales). The cause is the live one (Scratch.causing).
          | Caused.causedActProhibited CausedAct.Sacrifice pid live gs oid -> pure []
          | otherwise -> do
              -- CR 601.2: the casts under way, each spell's keywords read
              -- now, the moment the sacrifice happens.
              let underWay = fmap (\(caster, spell) -> CastUnderWay.MkCastUnderWay caster (Map.keysSet (Projection.keywordsOf spell live))) (Scratch.casting (GameState.scratch live))
              State.modify' (Record.recordEvent (GameEvent.PermanentSacrificed (PermanentWasSacrificed.MkPermanentWasSacrificed pid oid cause underWay)))
              moved <- removing Removal.Sacrifice oid (changeZoneInBatchReturning settle gs oid Zone.Graveyard)
              pure [(oid, moved)]
        Zone.Library -> pure []
        Zone.Hand -> pure []
        Zone.Graveyard -> pure []
        Zone.Stack -> pure []
        Zone.Exile -> pure []
        -- CR 408.1: a command-zone object is not a permanent, so it is never
        -- sacrificed.
        Zone.Command -> pure []
        -- CR 407 / 110.1: a card in the ante is not a permanent, so it is never
        -- sacrificed.
        Zone.Ante -> pure []

-- CR 701.8a / 701.21a / 701.25a: run `move`, the graveyard move of `oid`'s
-- destruction, sacrifice or surveil, under Scratch.removing, which
-- Moved.removal records. Parun.Engine.Event.Destruction.destroyIn,
-- Parun.Engine.Sba's CR 704.5g/h move, sacrificeIn and
-- Parun.Engine.Resolve.Common.applySurveil are the callers.
removing :: Removal.Removal -> ObjectId.ObjectId -> Game.Type.Game a -> Game.Type.Game a
removing removal oid move = do
  let setRemoving x g = g {GameState.scratch = (GameState.scratch g) {Scratch.removing = x}}
  saved <- State.gets (Scratch.removing . GameState.scratch)
  State.modify' (setRemoving (Just (oid, removal)))
  result <- move
  State.modify' (setRemoving saved)
  pure result

-- CR 614.1a / 614.12: offer an object's arrival on the battlefield from `from`
-- to the zone-change redirects bound there (Hallowed Moonlight's "exile it
-- instead", whose ruling of 2015-06-22 reaches a creature token). Asked by
-- `loop` from inside runEntry's span, once CR 616.1a-d's entry rewrites have
-- applied, so the redirect's filter reads the object as it will exist on the
-- battlefield (CR 614.12), a copy and its entry controller included. `batch` is
-- runEntry's and `sources` the board `loop` gathers the entry's rows from, the
-- subject's own among them (Replacement.matchesPrinted). The second is
-- CR 701.24's shuffle, as resolveZoneChange reports it.
divertEntry :: Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Zone.Zone -> ObjectId.ObjectId -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, Maybe (Maybe Cause.Cause))
divertEntry sources batch from oid = do
  (redirected, _, _, _, shuffles, _, _, _) <- applyReplacementsFully Settle.none sources batch Map.empty Set.empty (Mint.enteringFrom from oid)
  pure (redirected, shuffles)

-- CR 121.2 / 614.11a: `n` individual draws by `pid`, with `settle` run after
-- each, so what a replacement queued in a draw's place (Forbidden Crypt's loss,
-- and Lich's Mirror's reset in that loss's place) is done before the sequence
-- resumes. `settle` is Parun.Types.Settle's queued effects, which this module
-- is below, and is handed down to the replacement loop, so a sequence a
-- replacement makes in one draw's place (Alhammarret's Archive's two) settles
-- the same way. A drawer who has left the game draws no more (CR 800.4a).
-- `spent` is drawCardSpentReturning's, and so are the ids it answers. `first`
-- is the first draw's kind, every later one's being DrawKind.Other: a draw step
-- whose one draw a replacement made several still draws its turn-based card
-- first (CR 504.1).
--
-- CR 614.6: a draw is noted (Record.noteWouldDraw) once it and all made in its
-- place are done, so the first of those is still the turn's first; see
-- docs/decisions/whether-a-draw-made-in-the-first-draws-place-is-reed-richards-first-time.md.
--
-- CR 603.4: and the board each draw left is filed before the next one, or a
-- connive's discard, changes it. data/scenarios/trigger's two Starving Revenant
-- scenarios prove it.
drawSeries :: DrawKind.DrawKind -> Settle.Settle -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game [ObjectId.ObjectId]
drawSeries first settle spent pid n =
  let one kind = do
        playing <- State.gets (Foldable.elem pid . Game.stillPlaying)
        if playing
          then drawCardSpentReturning kind settle spent pid <* Settle.queued settle <* State.modify' (Trigger.fileBoards . Record.noteWouldDraw pid kind)
          else pure Nothing
   in Maybe.catMaybes <$> traverse one (List.genericTake n (first : List.repeat DrawKind.Other))

-- CR 121.2a: an instruction to draw `n` cards is one replaceable event, settled
-- before any of CR 121.2's individual draws (CR 616.1g), and the count it leaves
-- standing is then drawn one at a time. `first` is drawSeries', and `spent` is
-- applyReplacementsIn's, for an instruction a replacement makes in an event's
-- place (CR 614.5).
--
-- CR 614.5: each draw is offered to none of the rows that applied to the
-- instruction, so a draw a replacement makes in that draw's place is not either
-- (Quantum Riddler's ruling). The scenario
-- quantum-riddler-applied-to-an-instruction-does-not-apply-again-to-teferi-s-ageless-insight-s
-- proves it.
drawInstruction :: Settle.Settle -> DrawKind.DrawKind -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
drawInstruction settle first spent pid n = Monad.void (drawInstructionReturning settle first spent pid n)

-- drawInstruction, answering whether the instruction ran at the count it was
-- given, and the ids drawSeries answers: none where a row replaced it outright.
drawInstructionReturning :: Settle.Settle -> DrawKind.DrawKind -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Bool, [ObjectId.ObjectId])
drawInstructionReturning settle first spent pid n = do
  (outcome, _, _, _, _, _, _, applied) <- applyReplacementsFully settle Nothing Set.empty Map.empty spent (ProposedEvent.WouldPerform PlayerInstruction.DrawCards Nothing pid n)
  case outcome >>= Replacement.asPerformed PlayerInstruction.DrawCards of
    Nothing -> pure (False, [])
    Just (drawer, count) -> (,) (count == n) <$> drawSeries first settle applied drawer count

-- CR 121.7: run `body`, one event, holding the draws a replacement puts in
-- place of a part of it (oweDraw) until every other part has happened, then make
-- them in turn order (CR 121.2c), the active team's in the order it names (CR
-- 121.2d, inDrawOrder). The OUTERMOST scope wins, `arrivingTogether`'s posture.
--
-- What the event queued in place of another part, damage's destruction say, goes
-- ahead of the draws (CR 120.4b before 120.4c): the scenario
-- cr-120-4b-kill-suit-cultist-destroys-psychosis-crawler-before-lich-s-lifelink-draws
-- proves it. The board is filed first (Trigger.fileBoards), so an ability the
-- event triggered is judged before either changes it: a regression fence, kept
-- because CR 603.4 states it.
--
-- To go OUTSIDE the event's `simultaneously`, or the draws join its group. The
-- scenario cr-121-7-lich-s-lifelink-draws-wait-for-the-same-damage-s-life-loss
-- proves both, and
-- cr-121-7-lich-s-draws-wait-for-a-teammate-s-life-gain-from-the-same-instruction
-- the hold for a gain. cr-121-2d-the-active-team-names-whose-lich-draws-for-lifelink-come-first
-- proves the team's order.
holdingDraws :: Settle.Settle -> Game.Type.Game a -> Game.Type.Game a
holdingDraws settle body = do
  let hold owed g = g {GameState.scratch = (GameState.scratch g) {Scratch.owedDraws = owed}}
  open <- State.gets (Maybe.isJust . Scratch.owedDraws . GameState.scratch)
  if open
    then body
    else do
      State.modify' (hold (Just Seq.empty))
      result <- body
      owed <- State.gets (foldMap Foldable.toList . Scratch.owedDraws . GameState.scratch)
      State.modify' (hold Nothing)
      Monad.unless (Foldable.null owed) $ do
        State.modify' Trigger.fileBoards
        Settle.queued settle
        gs <- State.get
        let drawers = ListUtils.nubOrd (fmap OwedDraw.player (Replacement.bySeat gs (Just . OwedDraw.player) owed))
        Monad.void (Record.inDrawOrder drawers (\pid -> Foldable.for_ (filter ((== pid) . OwedDraw.player) owed) (oweDraw settle)))
      pure result

-- CR 121.7: make this draw, or hold it for the event under way (holdingDraws).
oweDraw :: Settle.Settle -> OwedDraw.OwedDraw -> Game.Type.Game ()
oweDraw settle draw = do
  held <- State.gets (Scratch.owedDraws . GameState.scratch)
  case held of
    Just owed -> State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.owedDraws = Just (owed |> draw)}})
    Nothing -> Caused.causedBy (OwedDraw.cause draw) (drawInstruction settle DrawKind.Other (OwedDraw.spent draw) (OwedDraw.player draw) (OwedDraw.count draw))

-- `spent` is for a draw of an instruction (CR 614.5): the rows that already had
-- their opportunity at the instruction, or at the event it replaces.
-- `settle` is drawSeries'.
--
-- For CR 121.6c's additional action, "and reveal IT" (#1899): Just the id the
-- card ARRIVED in the hand under (CR 400.7), which is where a later clause of the
-- same resolution names it.
--
-- Nothing where there is no such card -- a draw a replacement took (CR 614.6), an
-- empty library (CR 104.3c is then the whole of what happened), or a move a
-- replacement effect cancelled -- so a caller binding the answer binds nothing
-- rather than binding a card that is not there.
--
-- A draw a replacement hands to another player (Plagiarize) is the first case:
-- the card is drawn, but as a result of the replacement (CR 121.6c), so the
-- instruction's "reveal it" does not reach it.
--
-- Nothing as well for a player an effect says can't draw (CR 101.2, 121.2b),
-- asked AHEAD of the proposal: CR 614.17c lets no replacement effect modify an
-- event that can't happen, and no draw is attempted, so an empty library is not
-- CR 121.4's (Maralen of the Mornsong's 2008-04-01 rulings say both). The ONE
-- gate every draw passes -- the draw step's, an effect's, one made in another's
-- place -- since each is CR 121.2's individual draws. data/scenarios/cant-draw
-- proves each. An opening hand's draw passes it unasked
-- (docs/decisions/whether-a-vanguards-draw-prohibition-reaches-the-opening-hand.md),
-- proved by data/scenarios/vanguard's Maralen of the Mornsong Avatar scenarios.
drawCardSpentReturning :: DrawKind.DrawKind -> Settle.Settle -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Game.Type.Game (Maybe ObjectId.ObjectId)
drawCardSpentReturning kind settle spent pid = do
  let prohibited who = if kind == DrawKind.OpeningHand then pure False else State.gets (PlayerEffect.prohibitsDrawing who)
  forbidden <- prohibited pid
  if forbidden
    then pure Nothing
    else do
      outcome <- applyReplacementsIn settle Nothing Set.empty spent (ProposedEvent.WouldDraw pid kind)
      case outcome >>= Replacement.asDraw of
        -- CR 614.6: a replacement took the draw, so it never happens. The row has
        -- already done its own work; nothing is left to do here and nothing is
        -- recorded.
        Nothing -> pure Nothing
        Just (drawer, drawn) -> performDraw settle drawn drawer

-- The CARD a draw by this player would take: their library's top one (CR 121.1),
-- or its bottom one where an effect says so (River Song). A token shuffled in
-- waits there for CR 704.5d (CR 111.7) and is no card. Proved by
-- data/scenarios/game-outcome/cr-111-7-lich-s-mirror-draws-seven-cards-past-a-token-it-shuffled-in.json.
-- Read too by the rewrites that name that card, Zur's Weirding's and Uba
-- Mask's; one that prints "the top card" reads the library itself.
nextDraw :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
nextDraw pid gs =
  let cards = Game.cardsIn Zone.Library pid gs
   in Maybe.listToMaybe (if PlayerEffect.drawsFromBottom pid gs then reverse cards else cards)

-- The draw itself, once CR 616.1's loop has left it standing. Split out so that
-- rule 614.11's ordering is visible: the proposal above runs BEFORE the library
-- is looked at, which is what makes a row apply "even if no cards could be drawn
-- because there are no cards in the affected player's library".
performDraw :: Settle.Settle -> DrawKind.DrawKind -> PlayerId.PlayerId -> Game.Type.Game (Maybe ObjectId.ObjectId)
performDraw settle kind pid = do
  gs <- State.get
  case nextDraw pid gs of
    Nothing -> do
      State.put gs {GameState.drewFromEmpty = Set.insert pid (GameState.drewFromEmpty gs)}
      pure Nothing
    Just next -> do
      moved <- changeZoneReturning settle next Zone.Hand
      -- ONE card, which is what a draw is (CR 121.1) -- the funnel answers with
      -- more than one arrival only for a melded permanent leaving the
      -- battlefield (CR 713.8), and this move starts in a library. CR 713.8a
      -- puts a melded permanent into a library as TWO CARDS, each of which is
      -- drawn on its own.
      case Seq.viewl moved of
        Seq.EmptyL -> pure Nothing
        drawn :< _ -> do
          nth <- State.state $ \g ->
            let tally = Map.insertWith (flip (<>)) pid (Seq.singleton drawn) (TurnRegisters.drawsThisTurn (GameState.turn g))
                tallied = g {GameState.turn = (GameState.turn g) {TurnRegisters.drawsThisTurn = tally}}
             in -- The ordinal counts every running turn's draws (Turn.drawsThisTurn).
                (Natural.length (Map.findWithDefault Seq.empty pid (Turn.drawsThisTurn tallied)), tallied)
          -- The drawer is asked of the kind: a draw step's draw Plagiarize hands
          -- to another player is no draw of that player's draw step (CR 504.1),
          -- proved by
          -- data/scenarios/cr-504-1-orcish-bowmasters-shoots-on-bob-s-draw-step-draw-carol-s-plagiarize-takes.json.
          State.modify' (Record.recordEvent (GameEvent.Drew (Drew.MkDrew pid nth (kind == DrawKind.TurnBased pid))))
          -- CR 121.8: drawn while a spell is being cast or an ability
          -- activated, the card is kept face down and any reveal waits for
          -- `turnUpKeptDraws`, which is handed the ordinal for the gate below.
          kept <- State.gets (Scratch.keptFaceDown . GameState.scratch)
          case kept of
            Just held -> State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.keptFaceDown = Just (Map.insert drawn nth held)}})
            -- CR 702.94a's "if it's the FIRST card you've drawn this turn",
            -- and Rowen's "the first card you draw each turn", asked off the
            -- ordinal this draw was just stamped with rather than off a second
            -- reading of the tally. An opening hand is drawn before any turn
            -- (CR 103.5, 103.8), so its first card is no turn's:
            -- data/scenarios/mulligan/cr-702-94a-a-miracle-card-in-an-opening-hand-is-not-offered-for-reveal.json
            -- proves it.
            Nothing -> Monad.unless (kind == DrawKind.OpeningHand) (Reveal.offerDrawReveals pid drawn nth RevealTiming.AsDrawn)
          pure (Just drawn)

-- A second door rather than a return type on `discard`, the changeZoneReturning
-- and destroyReturning shape: the ~dozen callers that only perform the discard
-- keep their `Game ()`, and the one caller that binds "discarded this way" gets
-- the id without a `Monad.void` at every other site.
--
-- The answer is the id the CR 400.7 funnel MINTED, which is the same id the
-- Discarded event carries and for the same reason: the hand incarnation is gone
-- by the time anything reads the slot, so binding it would name an object no
-- reader of the destination zone can find. Nothing for a move that did not
-- complete -- an unknown id, or a CR 616.1 loop the player cancelled.
discardReturning :: Settle.Settle -> DiscardCause.DiscardCause -> Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
discardReturning settle cause announcedX pid oid = do
  before <- State.get
  -- CR 101.2: an effect says the spell or ability causing this discard can't
  -- cause it (Tamiyo, Collector of Tales), so nothing moves.
  if Caused.causedActProhibited CausedAct.Discard pid before before oid then pure Seq.empty else discardPermitted settle cause announcedX pid oid before

-- discardReturning past its CR 101.2 refusal, `before` the board it began on.
discardPermitted :: Settle.Settle -> DiscardCause.DiscardCause -> Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
discardPermitted settle cause announcedX pid oid before = do
  -- READ BEFORE THE MOVE: CR 400.7 deletes this incarnation, so the hand card's
  -- own keywords are unreadable by the time the funnel returns.
  let madness = Keyword.madnessCosts (Projection.handMintingKeywordsOf oid before)
  moved <- changeZoneWithCause settle (Just cause) Nothing Nothing Nothing Set.empty oid Zone.Graveyard LibraryPosition.defaultValue Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty
  after <- State.get
  -- CR 702.35a's "exiled THIS WAY": which redirect the CR 616.1 loop applied,
  -- not where the card wound up. GameState.exiledWith is the funnel's own record
  -- of CR 607.2b's link -- the object whose replacement effect made the
  -- destination exile -- so the row was rule 702.35a's exactly when that object
  -- is the discarded card itself. Rest in Peace's row chosen instead files Rest
  -- in Peace, and an unredirected discard files nothing.
  --
  -- The madness abilities, none for a card without madness, are what make "the row
  -- was the card's own" and "the row was rule 702.35a's" coincide rather than
  -- merely agree. Rule 702.35a's is the
  -- only row any rule MINTS onto a card in a hand (Keyword.handReplacementsOf),
  -- so the other way a card in a hand is the source of one is a PRINTED row whose
  -- PrintedReplacement.functionsFrom names the hand -- Progenitus and Nexus of
  -- Fate print such a row, and each names a library rather than exile. The card
  -- that would tell the two readings apart prints madness AND a row of its own
  -- that redirects it into exile; none does.
  --
  -- The keywords Projection.replacementsAffecting mints the row from
  -- (Projection.handMintingKeywordsOf), so the two questions agree on a
  -- madness an effect granted. Recorded HERE, and read by the trigger off this
  -- event rather than off the exiled card (Discarded.madness).
  let madnessOf newId =
        if fmap ExileLink.source (Map.lookup newId (GameState.exiledWith after)) == Just oid
          then madness
          else []
  -- One record per arrival: a card discarded is a card, so this loop runs once
  -- for every move the funnel makes. A melded permanent is never in a hand, so
  -- the sequence never holds two here.
  Foldable.for_ moved $ \newId -> do
    applied <- Caused.madnessChoice pid newId (madnessOf newId)
    causer <- State.gets (Scratch.causing . GameState.scratch)
    State.modify' (Record.recordEvent (GameEvent.Discarded (Discarded.MkDiscarded pid newId cause applied causer announcedX)))
  pure moved

-- CR 701.22a: one player's scry of a positive `n` (CR 701.22b), proposed as CR
-- 614.1a's replaceable instruction and then decided. Nothing where a row
-- replaced it outright (Eligeth, Crossroads Augur): it has done its own work,
-- and by CR 614.6 there is no scry.
proposeScry :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Maybe (PlayerId.PlayerId, Maybe Library.Scried))
proposeScry settle pid n = do
  outcome <- applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPerform PlayerInstruction.Scry Nothing pid n)
  Traversable.for (outcome >>= Replacement.asPerformed PlayerInstruction.Scry) $ \(scryer, settled) ->
    Library.decideScry (toInteger settled) scryer

-- CR 701.22a: one player's whole scry of a positive `n`, where nobody scries
-- beside them: proposeScry, the move, and CR 701.22d's event, recorded once the
-- process is complete and for a scry whose move was impossible too. Twists and
-- Turns' "instead you scry 1" (InstructionRewrite.PerformFirst).
scryInstruction :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
scryInstruction settle pid n = do
  decided <- proposeScry settle pid n
  Foldable.for_ decided (\(scryer, order) -> State.modify' (Library.completeScry scryer order))
