{-# LANGUAGE Safe #-}

-- The core of the event pipeline (CR 603/614/616): the zone-change funnel, CR
-- 616.1's loop, `apply`, and what is mutually recursive with them. Nothing else
-- belongs here. Parun.Engine.Replacement must never import this module.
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
import qualified Parun.Engine.Commander as Commander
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
import qualified Parun.Engine.Event.Delayed as Delayed
import qualified Parun.Engine.Event.Entry as Entry
import qualified Parun.Engine.Event.Flip as Flip
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Library as Library
import qualified Parun.Engine.Event.Life as Life
import qualified Parun.Engine.Event.LoopOutcome as LoopOutcome
import qualified Parun.Engine.Event.LoopProgress as LoopProgress
import qualified Parun.Engine.Event.LoopScope as LoopScope
import qualified Parun.Engine.Event.Merge as Merge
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
import qualified Parun.Engine.Side as Side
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
import qualified Parun.Types.Becoming as Becoming
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateId as CandidateId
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
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.ColorScope as ColorScope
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
import qualified Parun.Types.CountersInstead as CountersInstead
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
import qualified Parun.Types.DrawPlace as DrawPlace
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAct as EntryAct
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
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IgnoredRoll as IgnoredRoll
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
import qualified Parun.Types.Links as Links
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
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
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.ReplacementBucket as ReplacementBucket
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealTiming as RevealTiming
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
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

-- | CR 701.27a / 701.27i: the tail of every road that turns a permanent over.
-- Call it once the faces are written, with the ids that ACTUALLY turned: the
-- "as this transforms" abilities are read off the face now shown.
transformed :: [ObjectId.ObjectId] -> Game.Type.Game ()
transformed oids = do
  Foldable.traverse_ (applyReplacements . ProposedEvent.WouldTransform) oids
  State.modify' (Status.recordTransformed oids)

-- CR 701.27a: turn one permanent over as a replacement's instruction, answering
-- whether it turned. No CR 701.27g gate, which is for abilities.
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

-- CR 119.4: pay `n` life through resolveLifeLoss, so a replacement watching
-- life loss reaches a payment. Only the settled loss is subtracted, recorded
-- and returned (CR 614.6,
-- docs/decisions/how-much-life-a-replaced-payment-pays.md); whether the amount
-- can be paid is `canPayLife`'s question (CR 119.4b).
--
-- `settle` is drawSeries', for draws a replacement makes in the payment's
-- place.
payLife :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
payLife settle pid n = do
  settled <- resolveLifeLoss settle LifeLossCause.ByPayment pid n
  Life.loseLifeTotal LifeLossCause.ByPayment pid settled
  pure settled

-- CR 708.7 / 708.11: turn a permanent face up once something has allowed it.
-- The one funnel for the special action and for effects, since CR 701.40g
-- restricts both. `road` is the procedure and the cost paid, Nothing for an
-- effect.
--
-- CR 708.8: no CR 400.7 incarnation is minted; Game.turnFacing gives the new
-- timestamp (CR 613.7f).
performTurnFaceUp :: PlayerId.PlayerId -> Maybe (TurnUpProcedure.TurnUpProcedure, Cost.Cost Keyword.Type.Keyword) -> Maybe Natural.Type.Natural -> ObjectId.ObjectId -> Game.Type.Game ()
performTurnFaceUp pid road announcedX oid = do
  gs <- State.get
  if Status.revealsInsteadOfTurningUp oid gs
    then
      -- CR 701.40g / 731.2g: revealed, stays face down, no TurnedFaceUp
      -- (data/scenarios/visibility's CR 701.40g case).
      Foldable.for_ (Projection.controllerOf oid gs) $ \controller ->
        Reveal.reveal RevealCause.Ordinary controller oid
    else do
      State.modify' (Game.turnFacing Facing.FaceUp oid)
      -- CR 708.11 / 614.1e. AFTER the status write, so the permanent has its
      -- abilities back (CR 708.2a), and BEFORE the event record, so they
      -- precede a turned-face-up trigger. No arm reachable here cancels it.
      Monad.void (applyReplacements (ProposedEvent.WouldTurnFaceUp oid road))
      -- CR 708.7 / 603.2: the only writer of this event. Callers must have
      -- refused an already-face-up permanent, or its ability fires again
      -- (Parun.FaceDownSpec's "Asking again" group). The X rides the event
      -- (CR 702.37f, 702.168e).
      State.modify' (Record.recordEvent (GameEvent.TurnedFaceUp TurnedFaceUp.MkTurnedFaceUp {TurnedFaceUp.object = oid, TurnedFaceUp.player = pid, TurnedFaceUp.announcedX = announcedX}))

-- CR 708: an effect turns a permanent face up, with no cost, procedure or CR
-- 116.2b special action. `pid` is the player who turns it.
turnFaceUpByEffect :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
turnFaceUpByEffect pid oid = do
  gs <- State.get
  Monad.when
    ( Set.member oid (GameState.battlefield gs)
        && maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs)
        && not (ObjectRestriction.cantBeTurnedFaceUp oid gs)
    )
    (performTurnFaceUp pid Nothing Nothing oid)

-- CR 614.1a: Illusionary Mask's status names no player, so the controller turns
-- it:
-- docs/decisions/who-turns-up-a-creature-illusionary-masks-effect-turns-face-up.md.
turnFaceUpByStatus :: ObjectId.ObjectId -> Game.Type.Game ()
turnFaceUpByStatus oid = do
  gs <- State.get
  Foldable.for_ (Projection.controllerOf oid gs) (\x -> turnFaceUpByEffect x oid)

-- CR 701.26a: tap one untapped permanent for `tapper` and record it. The single
-- funnel for every tap except entering tapped. An already-tapped permanent is
-- left alone, or its trigger would fire again (CR 603.2e).
--
-- CR 614.1a: Illusionary Mask is applied here with no ProposedEvent, since no
-- other replacement effect reaches a tap (Scryfall `o:"become tapped"
-- o:instead`, 2026-10-22) and CR 616.1 has one candidate.
--
-- CR 101.2: a permanent that can't become tapped is left alone unless `cause`
-- is its attack declaration. A cost drops it before reaching here (CR 118.3).
tap :: TapCause.TapCause -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
tap cause tapper oid = do
  before <- State.get
  case Game.lookupObject oid before of
    Just obj
      | Object.tapped obj == TapState.Untapped && Status.tapPermitted cause oid before -> do
          Monad.when (Status.turnsUpBefore TurnUpEvent.BecomesTapped oid before) (turnFaceUpByStatus oid)
          gs <- State.get
          let after = gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) oid (GameState.objects gs)}
          -- The types stay a thunk, so a tap nothing looks back at pays for no
          -- projection.
          State.put (Record.recordEvent (GameEvent.BecameTapped (BecameTapped.MkBecameTapped oid tapper cause (Projection.cardTypesOf oid after))) after)
    _ -> pure ()

-- CR 614: settle a proposed zone change. Nothing means it does not happen.
-- `asOf` is applyReplacementsIn's.
--
-- CR 903.9b's offer is asked here once the loop has settled a destination,
-- unless the loop already applied it (`offerCommandZoneFirst`).
--
-- Also answers CR 401.2's end as the loop left it, and the loop's side answers,
-- for the caller to perform once the arriving incarnation has an id.
resolveZoneChange :: Maybe GameState.GameState -> Maybe DiscardCause.DiscardCause -> LibraryPosition.LibraryPosition -> Bool -> ZoneChange.ZoneChange -> Game.Type.Game (Maybe ZoneChange.ZoneChange, LibraryPosition.LibraryPosition, LoopProgress.LoopProgress)
resolveZoneChange asOf discarded requestedPosition resolving zc = do
  outcome <- applyReplacementsFully Settle.none asOf Set.empty Map.empty Set.empty (ProposedEvent.WouldChangeZone zc discarded requestedPosition resolving)
  let progress = LoopOutcome.progress outcome
      position = case LoopOutcome.event outcome of
        Just (ProposedEvent.WouldChangeZone _ _ settledPosition _) -> settledPosition
        _ -> requestedPosition
  case LoopOutcome.event outcome >>= Replacement.asZoneChange of
    Nothing -> pure (Nothing, position, progress {LoopProgress.split = Map.empty})
    Just settled -> do
      gs <- State.get
      if not (Map.null (LoopProgress.split progress))
        -- Already split inside the loop (CR 903.9c, 731.3e): no commander is
        -- left in the rest to offer.
        then pure (Just (CommandZone.toJunkyard gs settled), position, progress)
        else do
          (redirected, splitOff) <- CommandZone.offerCommandZone (CommandZone.toJunkyard gs settled)
          pure (Just redirected, position, progress {LoopProgress.split = CommandZone.commandSplit splitOff})

-- CR 616.1's loop. `Nothing` means the event DOES NOT HAPPEN (CR 615.6,
-- 701.19a), and the cancelling rewrite has already performed its own
-- consequences.
applyReplacements :: ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
applyReplacements = applyReplacementsIn Settle.none Nothing Set.empty Set.empty

-- CR 608.2f / 704.3: `asOf` is the board a BATCH's candidates are read from:
-- `Just` the state the batch began in, `Nothing` for a lone event's live board.
-- A batch is one event, so CR 614.4 asks which effects existed before the whole
-- batch.
--
-- `asOf` widens the candidates to effects of permanents the batch removes;
-- `batch` narrows them, excluding what enters beside the subject.
--
-- `asOf` does NOT freeze the floating store (Replacement.collect), since CR
-- 614.3 spends a one-shot as it applies. The loop re-collects every iteration
-- (CR 616.1f, 616.2), and `apply`'s writes and Replacement.choose read the live
-- state.
--
-- `batch` is the ids entering the battlefield beside this loop's subject, never
-- the subject itself, which both `apply` arms exclude themselves. It narrows the
-- candidates (CR 614.12), copy targets (CR 614.12a) and the as-enters sacrifice
-- (CR 614.13a). Cards entering one at a time (CR 701.40e) get an empty set.
--
-- A simultaneously entering sibling could reach a later member's loop four
-- ways:
--   1. Copy targets: excluded by `batch` (data/scenarios/copy's "none may copy
--      a sibling").
--   2. Candidates it sources: excluded by `batch` in `loop`
--     (data/scenarios/replacement's "a Corpsejack Menace reanimated beside").
--   3. Its static abilities, in any projection read: excluded by
--     Scratch.enteringBeside, which runEntry writes and
--     Projection.View.abilitySources subtracts (CR 614.12,
--     data/scenarios/replacement's "a Wood Elemental reanimated beside
--     Ashaya").
--   4. A count over the battlefield, in a row's clause, an "as long as" or a
--     rewrite's amount: excluded by Projection.boardAsEntering, which subtracts
--     the loop's own subject too (CR 614.12a,
--     data/scenarios/entry-replacement's Frontier Mastodon case).
--
-- `spent` is for an event made in place of another (CR 614.5): its rows are
-- never offered it. Empty everywhere else.
--
-- `settle` is drawSeries', run between the draws a row makes in the event's
-- place (CR 614.11a); Settle.none when no row turns the event into a draw or a
-- gain.
applyReplacementsIn :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Set.Set CandidateId.CandidateId -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
applyReplacementsIn settle asOf batch spent event = do
  outcome <- applyReplacementsFully settle asOf batch Map.empty spent event
  pure (LoopOutcome.event outcome)

-- The loop itself, with its side answers. The applied set it ends on includes
-- `spent`.
applyReplacementsFully :: Settle.Settle -> Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> ProposedEvent.ProposedEvent -> Game.Type.Game LoopOutcome.LoopOutcome
applyReplacementsFully settle asOf batch allowances spent = loop (LoopScope.MkLoopScope {LoopScope.settle = settle, LoopScope.asOf = asOf, LoopScope.batch = batch, LoopScope.diverting = Nothing, LoopScope.allowances = allowances}) (LoopProgress.starting spent)

loop :: LoopScope.LoopScope -> LoopProgress.LoopProgress -> ProposedEvent.ProposedEvent -> Game.Type.Game LoopOutcome.LoopOutcome
loop scope progress0 event = do
  gs <- State.get
  let asOf = LoopScope.asOf scope
      batch = LoopScope.batch scope
      -- CR 614.4 / 614.12: an entry's rows are read off the live board, which
      -- holds the entering permanent, with what left in the same event. So are
      -- those of damage dealt in an event that took something first, and of the
      -- counters it gives (CR 120.3b, 120.3d;
      -- osseous-sticktwister-s-damage-is-doubled-by-a-furnace-of-rath-sacrificed-beside-it)
      gathered = case event of
        ProposedEvent.WouldEnter _ -> Foldable.asum [Game.withEntryDeparted gs, Game.withDeparted gs]
        ProposedEvent.WouldDealDamage _ | Maybe.isNothing asOf -> Game.withDeparted gs
        ProposedEvent.WouldPutCounters {} | Maybe.isNothing asOf -> Game.withDeparted gs
        ProposedEvent.WouldPutPlayerCounters {} | Maybe.isNothing asOf -> Game.withDeparted gs
        -- No wildcard: a new event must say which board its rows are read off.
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
      -- One walk of the board's rows for both collections below when they read
      -- the same board.
      here = case event of
        ProposedEvent.WouldEnter _ -> Projection.replacementsEntering gs
        _ -> Projection.replacementsAffecting (Maybe.fromMaybe gs gathered)
      -- What a damage row counts is read off the board its rows are
      -- (osseous-sticktwister-s-damage-is-prevented-by-a-battletide-alchemist-sacrificed-beside-it)
      judged = case event of
        ProposedEvent.WouldDealDamage _ -> Game.eventBoard gs
        _ -> gs
      -- CR 614.5 / 616.1: a row an earlier answer in the batch spent on this
      -- source and recipient is not offered, and counts as applied, so a part
      -- moved off later carries it so.
      (answered, fresh) = Step.freshCandidates here gathered judged batch (LoopScope.allowances scope) (LoopProgress.applied progress0) (LoopProgress.prevented progress0) (LoopProgress.split progress0) event
      progress = progress0 {LoopProgress.applied = LoopProgress.applied progress0 <> Set.fromList (fmap ReplacementCandidate.identity answered)}
  case Replacement.highestBucket fresh of
    -- CR 616.1c / 614.12: an entering object (`diverting`, the zone it leaves)
    -- is offered to the battlefield-bound redirects once CR 616.1a-d's entry
    -- rewrites have applied, so they read it as it will enter. Asked once, so
    -- a declined "may" is not asked again
    -- (hallowed-moonlight-exiles-a-token-that-enters-as-a-copy-of-a-creature).
    --
    -- CR 616.1e: a redirect and the entry rewrites still applicable are one
    -- choice, re-collected after each (CR 616.1f;
    -- hallowed-moonlight-exiles-a-wood-elemental-*). A card's diverted entry
    -- keeps what applied first (unenter).
    bucket
      | Just from <- LoopScope.diverting scope,
        ProposedEvent.WouldEnter oid <- event,
        Foldable.all ((== ReplacementBucket.Other) . Replacement.bucketOf) bucket -> do
          let redirects = snd (Step.freshCandidates here gathered gs batch Map.empty Set.empty mempty Map.empty (Mint.enteringFrom from oid))
              isRedirect candidate = Foldable.any ((== ReplacementCandidate.identity candidate) . ReplacementCandidate.identity) redirects
              continue (redirected, shuffles) = case redirected of
                Just (ProposedEvent.WouldChangeZone zc _ _ _)
                  | ZoneChange.to zc == Zone.Battlefield -> loop scope {LoopScope.diverting = Nothing} progress event
                _ -> pure (LoopOutcome.whole redirected progress {LoopProgress.shuffling = Foldable.asum [LoopProgress.shuffling progress, shuffles]})
          if Foldable.null bucket || Foldable.null redirects || not (Foldable.all ((== ReplacementBucket.Other) . Replacement.bucketOf) redirects)
            then continue =<< divertEntry gathered batch from oid
            else do
              picked <- Replacement.choose gs event (bucket <> redirects)
              case picked of
                Just candidate
                  | isRedirect candidate -> do
                      -- The redirect is an event of its own, so it starts fresh.
                      let redirecting = LoopScope.MkLoopScope {LoopScope.settle = Settle.none, LoopScope.asOf = gathered, LoopScope.batch = batch, LoopScope.diverting = Nothing, LoopScope.allowances = Map.empty}
                      outcome <- applyChosen redirecting (LoopProgress.starting Set.empty) candidate (Mint.enteringFrom from oid)
                      continue (LoopOutcome.event outcome, LoopProgress.shuffling (LoopOutcome.progress outcome))
                  | otherwise -> applyPicked scope progress gs event candidate
                -- Unreachable: the offer is non-empty, so `choose` picks.
                Nothing -> pure (LoopOutcome.whole (Just event) progress)
    -- CR 616.1f / 614.6: no candidate remains, so the event happens.
    [] -> pure (LoopOutcome.whole (Just event) progress)
    bucket -> do
      first <- CommandZone.offerCommandZoneFirst gs event bucket (LoopProgress.split progress)
      case first of
        Just (rewritten, split1) -> loop scope progress {LoopProgress.split = split1} rewritten
        Nothing -> chooseAndApply scope progress judged event bucket

-- The CR 616.1 choice among the card-borne candidates of one bucket, and its
-- application.
chooseAndApply :: LoopScope.LoopScope -> LoopProgress.LoopProgress -> GameState.GameState -> ProposedEvent.ProposedEvent -> [ReplacementCandidate.ReplacementCandidate] -> Game.Type.Game LoopOutcome.LoopOutcome
chooseAndApply scope progress gs event bucket = case Replacement.dredging event bucket of
  Just (pid, offers) -> do
    dredged <- Replacement.chooseDredge gs pid offers
    case dredged of
      Just candidate -> applyPicked scope progress gs event candidate
      -- CR 614.5: each had its one opportunity to affect this draw.
      Nothing -> loop scope progress {LoopProgress.applied = LoopProgress.applied progress <> Set.fromList (fmap ReplacementCandidate.identity bucket)} event
  Nothing -> do
    picked <- Replacement.choose gs event (Step.inCreationOrder gs event bucket)
    case picked of
      -- Unreachable: highestBucket never answers an empty bucket here.
      Nothing -> pure (LoopOutcome.whole (Just event) progress)
      Just candidate -> do
        Step.noteCreationOrder event candidate
        applyPicked scope progress gs event candidate

-- Settles the candidate's share of a spanning ceiling's surplus, then applies
-- it.
applyPicked :: LoopScope.LoopScope -> LoopProgress.LoopProgress -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Game.Type.Game LoopOutcome.LoopOutcome
applyPicked scope progress gs event candidate = do
  allowances <- Replacement.claimSurplus (LoopProgress.prevented progress) (LoopScope.allowances scope) candidate event
  applyClaimed scope {LoopScope.allowances = allowances} progress gs event candidate

-- `applyPicked`'s application, by the shape of what the candidate covers.
applyClaimed :: LoopScope.LoopScope -> LoopProgress.LoopProgress -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Game.Type.Game LoopOutcome.LoopOutcome
applyClaimed scope progress gs event candidate
  -- CR 614.9 over a countdown (CR 615.7): the chosen effect covers only part of
  -- this event, so the event is split, the candidate applied to the covered
  -- half, and the residue continues through the loop with an applied set that
  -- includes this candidate (CR 614.5). The covered half's thread runs first.
  --
  -- An effect the covered half's continuation applies is not recorded for the
  -- residue, so it applies to each half. Right when the halves have different
  -- recipients, each its own event (Torbran, Thane of Red Fell's ruling,
  -- 2019-10-04).
  --
  -- A cover that moved its half nowhere is no split: the halves rejoin at once
  -- (docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md),
  -- so a flat bonus applies once (CR 614.5;
  -- harms-way-back-onto-its-recipient-takes-pyromancers-gauntlet-once-*).
  --
  -- Halves that land together later are joined by settleThreads, because a
  -- later iteration can still move either half.
  | Just covered <- Replacement.partialCoverage gs (LoopScope.allowances scope) candidate event,
    Just (front, rest) <- Replacement.splitDamage covered event = do
      let applied1 = Set.insert (ReplacementCandidate.identity candidate) (LoopProgress.applied progress)
      stepped <- stepChosen scope progress candidate front
      case stepped of
        Right (progress1, rewritten)
          | Just whole <- Step.rejoinUnmoved rewritten rest -> loop scope progress1 whole
        _ -> do
          covering <- case stepped of
            Left done -> pure done
            Right (progress1, rewritten) -> loop scope progress1 rewritten
          -- What the covered half applied is its own (CR 614.5); every other
          -- accumulator runs on. A fence: a half not rejoined above was moved or
          -- prevented by the candidate, so `covering` applied nothing else.
          remaining <- loop scope (LoopOutcome.progress covering) {LoopProgress.applied = applied1} rest
          let applied2 = LoopProgress.applied (LoopOutcome.progress remaining)
              dealt = fmap (\de -> Right (de, Set.delete (ReplacementCandidate.identity candidate) applied2)) (Maybe.maybeToList (LoopOutcome.event remaining >>= Replacement.asDamageEvent))
          pure
            LoopOutcome.MkLoopOutcome
              { LoopOutcome.event = LoopOutcome.event covering,
                LoopOutcome.residue = LoopOutcome.residue covering <> dealt <> LoopOutcome.residue remaining,
                LoopOutcome.progress = (LoopOutcome.progress remaining) {LoopProgress.applied = if Maybe.isJust (LoopOutcome.event covering) then LoopProgress.applied (LoopOutcome.progress covering) else applied2}
              }
  -- CR 614.5: Eye for an Eye's two damages are one modified event, so each
  -- thread carries what has applied so far. The batch gets both back, since a
  -- shield may have to divide itself over them (CR 615.7).
  | ProposedEvent.WouldDealDamage de <- event,
    Just also <- Damage.alsoDealt gs candidate de = do
      Replacement.consume (ReplacementCandidate.identity candidate)
      let applied1 = Set.insert (ReplacementCandidate.identity candidate) (LoopProgress.applied progress)
      pure LoopOutcome.MkLoopOutcome {LoopOutcome.event = Nothing, LoopOutcome.residue = [Left (de, applied1), Left (also, applied1)], LoopOutcome.progress = progress {LoopProgress.applied = applied1}}
  -- CR 731.3e: a row reaching a token merged permanent only through its card
  -- components moves those; the rest of the event keeps its destination, so the
  -- permanent still dies (CR 700.4), and goes on through the loop
  -- (data/scenarios/mutate/cr-731-3e-a-token-topped-merged-permanent-dies-while-leyline-of-the-void-exiles-.json)
  | Replacement.cardComponentsOnly (LoopScope.asOf scope) gs event candidate = do
      stepped <- stepChosen scope progress candidate event
      case stepped of
        Left done -> pure done
        -- A declined "may" leaves the event as it was, and the cards with it.
        Right (progress1, rewritten@(ProposedEvent.WouldChangeZone moved _ position _))
          | rewritten /= event ->
              let cards = Map.fromList (fmap (\printing -> (printing, (ZoneChange.to moved, position))) (Step.cardPrintings gs event))
               in loop scope progress1 {LoopProgress.split = Map.union (LoopProgress.split progress1) cards} event
        Right (progress1, rewritten) -> loop scope progress1 rewritten
  | otherwise = applyChosen scope progress candidate event

-- One iteration of `loop`: apply the chosen candidate and continue with what
-- comes back.
applyChosen :: LoopScope.LoopScope -> LoopProgress.LoopProgress -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Game.Type.Game LoopOutcome.LoopOutcome
applyChosen scope progress candidate event = do
  stepped <- stepChosen scope progress candidate event
  case stepped of
    Left done -> pure done
    Right (progress1, rewritten) -> loop scope progress1 rewritten

-- The application itself: Left for an outcome that ends this thread, Right for
-- what the loop continues with, its split as given.
stepChosen :: LoopScope.LoopScope -> LoopProgress.LoopProgress -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Game.Type.Game (Either LoopOutcome.LoopOutcome (LoopProgress.LoopProgress, ProposedEvent.ProposedEvent))
stepChosen scope progress candidate event = do
  gs <- State.get
  -- CR 615.12: a prevention effect chosen for damage that can't be prevented is
  -- applied and prevents none of it. It is still recorded as applied (CR
  -- 615.12a), or the loop would spin. A shield's use is not spent (CR 615.8); a
  -- self-replacement's is, in `applyInertly`.
  --
  -- CR 615.5: this module cannot run the candidate's rider, so `preventionBy`
  -- below reports a prevention of 0: enough for Parun.Engine.Damage to queue
  -- the rider, not enough for CR 615.13's record
  -- (data/scenarios/damage-replacement's cr-615-12-phantom-tiger-s-rider-*).
  --
  -- Asked with what left in the same event (CR 101.4;
  -- osseous-sticktwister-s-damage-is-not-prevented-beside-a-sacrificed-leyline-of-punishment)
  let inert = Replacement.inertPrevention (Game.eventBoard gs) candidate event
  -- CR 104.4f: a replacement applied in every cycle of a loop is in it
  -- (helm-of-obedience-against-another-players-wheel-of-sun-and-moon-draws-everyone-near-either)
  State.modify' (Record.involveInRange (Maybe.maybeToList (ReplacementCandidate.controller candidate)))
  outcome <- case inert of
    Just rewrite -> Step.applyInertly candidate rewrite event
    Nothing -> apply (LoopScope.settle scope) (LoopScope.batch scope) (LoopProgress.applied progress) (LoopProgress.prevented progress) candidate event
  -- CR 615.13: read outside `apply`, from the event before and after, so no arm
  -- can forget to report. Only a prevention rewrite's shrinkage counts, not
  -- Scale's (CR 614.1a). CR 615.10's floor is read off the same pair.
  after <- State.get
  let applied1 = Step.spentUnlessCopied gs after candidate event (LoopProgress.applied progress)
      prevented1 =
        LoopProgress.prevented progress
          <> ( Maybe.maybeToList (Replacement.preventionBy inert candidate event outcome),
               Maybe.maybeToList (Replacement.passageBy candidate event outcome),
               Maybe.maybeToList (Replacement.insteadBy applied1 (Scratch.causing (GameState.scratch gs)) candidate event outcome),
               []
             )
      progress1 = progress {LoopProgress.applied = applied1, LoopProgress.prevented = prevented1}
  pure $ case outcome of
    Nothing -> Left (LoopOutcome.whole Nothing progress1)
    -- CR 614.9 / 615.7: damage moved onto another recipient goes back to the
    -- batch, whose division of a shield there must span it.
    Just rewritten
      | Just moved <- Damage.movedDamage event rewritten ->
          Left LoopOutcome.MkLoopOutcome {LoopOutcome.event = Nothing, LoopOutcome.residue = [Left (moved, applied1)], LoopOutcome.progress = progress1}
    Just rewritten ->
      Right
        ( progress1
            { LoopProgress.exiledBy = Step.exiledByAfter candidate event rewritten (LoopProgress.exiledBy progress),
              LoopProgress.shuffling = Foldable.asum [LoopProgress.shuffling progress, Caused.candidateCause candidate <$ Monad.guard (Step.shufflesAfter candidate)],
              LoopProgress.arriving = Step.arrivingAfter gs candidate event rewritten (LoopProgress.arriving progress)
            },
          rewritten
        )

-- CR 614.6: apply one chosen effect. Nothing means the event does not happen. A
-- pair `applies` excludes falls through to `pure (Just event)`.
--
-- No wildcard, on ReplacementEffect or on an arm's inner sum type: `_` there
-- would silently treat a new rewrite as a no-op.
--
-- `applied` is CR 614.5's set, which a rewrite performing new events of the
-- same class hands on to them with the candidate itself. `batchPrevented` is
-- the damage batch's tally so far, for CR 702.64b's ceiling and CR 615.10's
-- floor.
apply :: Settle.Settle -> Set.Set ObjectId.ObjectId -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
apply settle batch applied batchPrevented candidate event =
  case (ReplacementCandidate.effect candidate, event) of
    (ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR _ toDest revealing _ toPosition optional _ riders), ProposedEvent.WouldChangeZone zc discarded position resolving) -> do
      -- CR 614.1a's "you may ... instead": the row's controller is asked as it
      -- applies. Declining leaves the event standing, still recorded as applied
      -- (CR 614.5). With no controller nobody is asked and the row does
      -- nothing.
      exercised <-
        if not optional
          then pure True
          else case ReplacementCandidate.controller candidate of
            Nothing -> pure False
            Just pid -> do
              gs <- State.get
              answer <- Game.choose (Prompt.ChooseRedirect (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate) (ZoneChange.departed zc))
              pure (answer == OptionalDecision.Exercises)
      -- CR 401.2: only a row redirecting INTO a library states its end.
      let settledPosition = if toDest == Zone.Library then toPosition else position
      if not exercised
        then pure (Just event)
        else do
          Replacement.consume (ReplacementCandidate.identity candidate)
          -- CR 701.20a: shown in the zone it is LEAVING, before CR 400.7 mints
          -- a new id, by its OWNER, whose graveyard or library it is bound for
          -- (CR 400.3; data/scenarios/zone-change's "reroutes only the
          -- enchanted player's cards").
          Monad.when revealing $ do
            gs <- State.get
            Foldable.for_ (Game.lookupObject (ZoneChange.departed zc) gs) $ \obj ->
              Reveal.reveal RevealCause.Ordinary (Object.owner obj) (ZoneChange.departed zc)
          -- CR 614.1a / 614.6: the "and ..." riders are part of the modified
          -- event. QUEUED for DamageRewrite.RunEffects' reason below, with the
          -- moving object bound under Binding.departedPermanent, read as it
          -- last existed (CR 608.2h). No controller, nobody to perform them;
          -- the move stands.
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
    -- permanent to copy. Written to the copiable layer (CR 613.1a), so a later
    -- copy of this object copies it (CR 707.2).
    --
    -- The class match is on the outer tuple, so the inner case must stay
    -- exhaustive: a `_` would let a new EntryRewrite fall through silently.
    (ReplacementEffect.EntryR (EntryR.MkEntryR entryMatching rewrite), ProposedEvent.WouldEnter oid) -> case rewrite of
      EntryRewrite.AsCopy asCopy -> do
        -- Read at CR 614.12a's moment, so an entry replacement applied earlier
        -- in the same batch is visible.
        made <- Copy.becomeCopyAs batch candidate asCopy oid
        case made of
          Nothing -> pure (Just event)
          Just (copied, heldCounters) -> do
            State.modify' (Entry.unlinkLostPayments oid)
            -- CR 614.1d: Vesuva enters TAPPED as a copy. On this branch alone:
            -- the "may" governs both halves.
            Monad.when (AsCopy.tapped asCopy) (Status.enterTapState TapState.Tapped oid)
            -- CR 707.9e, on this branch alone: the exception is an additional
            -- effect, not a copiable value.
            --
            -- Through addEnteringCounters: the counters must be on the
            -- permanent before it exists on the battlefield (CR 122.6), and CR
            -- 614.16 applies inside this entry's loop. The amount is read with
            -- the announced X (CR 107.3m) and against boardAsEntering, not the
            -- live battlefield.
            --
            -- takeBackCopyException goes first: an earlier copy effect's
            -- exception on this entry no longer happens (CR 707.9e).
            --
            -- becomeCopyAs has judged CR 707.9f's conditions. The amount may
            -- name the object copied (Binding.copiedObject).
            Counters.takeBackCopyException oid
            let framing = candidate {ReplacementCandidate.slots = foldMap (Map.singleton Binding.copiedObject . Set.singleton . Recipient.ToObject) copied <> ReplacementCandidate.slots candidate}
            Foldable.for_ heldCounters $ \withCounters -> do
              gs2 <- State.get
              let viewOf = Projection.viewAsEntering Projection.viewWithLastKnownAnywhere gs2
                  context = Replacement.candidateContext gs2 framing
                  announcedX = Game.announcedXOf oid gs2
              Foldable.for_ (Map.toList (WithCounters.counters withCounters)) $ \(kind, quantity) ->
                case Quantity.evaluate viewOf context (Projection.boardAsEntering gs2) oid (Quantity.substituteAnnouncedX announcedX quantity) of
                  Nothing -> pure () -- unevaluable quantity: no counters, the WithCounters arm's posture
                  Just n -> Counters.addCopyExceptionCounters oid kind (Integer.toNaturalSaturating n)
            -- CR 607.5, AFTER this ability has read its own pile above.
            Monad.when (AsCopy.recipient asCopy == CopyRecipient.ThisObject) $
              State.modify' (Entry.unlinkEntryExiles oid)
            -- CR 107.3j over CR 107.3m: a copied ability defines no X, so the
            -- announced X stops here, AFTER the exception above has read it
            -- (Altered Ego's ruling, 2025-01-24).
            -- Only on THIS object: a copy onto the host leaves the entering
            -- Aura's own abilities (data/scenarios/copy's cr-107-3j pair).
            Monad.when (AsCopy.recipient asCopy == CopyRecipient.ThisObject) $
              State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.announcedX = Nothing}) oid (GameState.objects g)})
            pure (Just event)
      -- CR 614.1c / 208.2b: Primal Plasma's choice. Written into the COPIABLE
      -- snapshot, so a Clone that copies it finds this ability newly applicable
      -- on the loop's next iteration (CR 616.2, 707.5).
      EntryRewrite.ChoiceOf options -> do
        Choice.chooseEntryOptionAs candidate options oid
        pure (Just event)
      -- CR 614.1c: Molten Sentry's "as this creature enters, flip a coin".
      -- Written into the copiable snapshot, as ChoiceOf's shapes are.
      --
      -- No Prompt.CallCoin: nobody wins or loses this flip (CR 705.2), unless
      -- an effect states that a player wins it (CR 705.3). Recorded as a CR
      -- 705.1 event with no outcome (data/scenarios/replacement's "nobody wins
      -- Molten Sentry's flip"). Always asked: a flip is not a choice.
      --
      -- The flipper is read BEFORE the flip, so CR 705.3 is asked about the
      -- right seat. Never seatless: the object is already on the battlefield.
      EntryRewrite.ChoiceByCoinFlip entryFlip -> do
        before <- State.get
        let flipper = Projection.controllerOf oid before
        statements <- Coin.statementsFor flipper
        -- `settle` is the road for a roll instead (CR 614.6;
        -- coin/cr-614-6-pokey-rolls-a-d20-for-molten-sentry-s-entry-flip) and
        -- for a reflip (CR 705.1;
        -- coin/cr-705-1-goblin-bookie-reflips-molten-sentry-s-entry-flip). A
        -- roll past 20 picks neither shape (Pokey's ruling, 2024-11-08).
        face <- flipOneCoin settle flipper statements
        let picked = flip fmap face $ \landed -> case landed of
              CoinFace.Heads -> EntryFlip.heads entryFlip
              CoinFace.Tails -> EntryFlip.tails entryFlip
        -- CR 614.3: spends a floating row; a no-op for a permanent's own static
        -- ability.
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ picked (State.modify' . Replacement.applyEntryOption (ReplacementCandidate.source candidate) oid)
        pure (Just event)
      -- CR 614.1c: an as-enters choice of a quality.
      EntryRewrite.ChooseQuality chooser quality -> do
        Choice.chooseQualityAs candidate chooser quality oid
        pure (Just event)
      -- CR 614.1c: an as-enters player choice, elided for one available member.
      -- Written to ObjectChoices.players, NOT to the copiable snapshot.
      EntryRewrite.ChoosePlayer ordinal relation secret -> do
        Choice.choosePlayerAs candidate ordinal relation secret oid
        pure (Just event)
      -- CR 614.1c with CR 201.4: Null Chamber's as-enters name choices, by its
      -- controller and one opponent, in APNAP order (CR 101.4). Written to
      -- ObjectChoices.names, NOT to the copiable snapshot.
      EntryRewrite.ChooseCardNames restriction -> do
        gs <- State.get
        picked <- case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield, so
          -- controllerOf falls back to its owner.
          Nothing -> pure Map.empty
          Just controller -> do
            -- CR 801.5a / 801.5c's offer of opponents. No opponent left (CR
            -- 104.2a) adds no second name.
            opponent <- Players.chooseOne controller oid Nothing (Players.chooserOffer controller gs PlayerRelation.Opponent)
            -- CR 101.4: the active player chooses first, and the later chooser
            -- is told the earlier one's name (CR 101.4b).
            let choosers = filter (\pid -> pid == controller || Just pid == opponent) (Game.apnapOrder gs)
                ask made pid = do
                  name <- Game.choose (Prompt.ChooseCardName (Decide.deciderFor pid gs) pid oid restriction made) >>= Game.lookUpChosenName
                  pure (made |> (pid, name))
            fmap (Map.fromList . fmap (fmap Set.singleton) . Foldable.toList) (Foldable.foldlM ask Seq.empty choosers)
        Replacement.consume (ReplacementCandidate.identity candidate)
        State.modify' $ \g -> Game.recordChoice Chosen.Names (Game.acquisitionOf oid g) (const (Just picked)) oid g
        pure (Just event)
      -- CR 614.1c: an as-enters name, written to the copiable snapshot.
      EntryRewrite.NameIt letters -> do
        Choice.nameEntrantAs candidate letters oid
        pure (Just event)
      -- CR 306.5b via CR 614.1c: this permanent enters with N counters. Every
      -- kind in one application, since CR 614.5 gives a scaling replacement one
      -- opportunity over the whole entry (data/scenarios/entry-replacement's "a
      -- multiplier scales all four kinds").
      --
      -- Consumed unconditionally: consuming only when the amount evaluates
      -- loops.
      EntryRewrite.WithCounters (WithCounters.MkWithCounters counters) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Counters.placeEntryCounters candidate oid counters
        pure (Just event)
      -- CR 614.1c: "enters with your choice of ..." (Boot Nipper). Each pick
      -- leaves the pool before the next. A kind the permanent can't have put on
      -- it is not offered (CR 614.17d;
      -- counter-restriction/cr-614-17d-tizerus-charger-escaping-under-blightbeetle-takes-flying-unasked)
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
      -- CR 614.1c: a counter of each kind found on another object (Blue, Loyal
      -- Raptor). One application, for the WithCounters arm's reason.
      EntryRewrite.WithCounterOfEachKind among -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Foldable.for_ (Replacement.kindsAmong (Replacement.enteringViewOf gs) gs candidate among) $ \kind ->
          Counters.addEnteringCounters Nothing oid kind 1
        pure (Just event)
      -- CR 614.1c: "[This permanent] enters with [counters] ... and with
      -- [keywords]" (Voidpouncer). One row: two would ask an order the rules
      -- never do (CR 616.1).
      --
      -- The grants are a stored continuous effect (CR 611.2a), so layer 6
      -- orders them against Humility by timestamp (CR 613.1f), and NOT a write
      -- into the copiable snapshot: CR 707.2 copies such values only where they
      -- set power and toughness (data/scenarios/replacement's "a token copy of
      -- the kicked Squadron").
      --
      -- A quoted ability is a GainAbility, and a creature type a layer-4
      -- CreatureSubtype InAddition (CR 613.1d, 205.1b). Stored before the entry
      -- finishes, so an enters trigger's filter sees it. One timestamp for the
      -- whole set, so one clause's grants cannot be ordered against each other
      -- (CR 613.7a).
      EntryRewrite.EntersWith entersWith -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ (EntersWith.counters entersWith) $ \withCounters ->
          Counters.placeEntryCounters candidate oid (WithCounters.counters withCounters)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            State.modify' $ \gs2 ->
              -- Indefinite always arms, so Nothing is unreachable. No bindings:
              -- a replacement's duration can name no slot (CR 614.1c).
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
                            -- CR 611.2c: a fixed set of one.
                            ContinuousEffect.textBoxes = Nothing,
                            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
                          }
                      grants =
                        fmap Modification.GainKeyword (Set.toList (EntersWith.keywords entersWith))
                          <> fmap Modification.GainAbility (Foldable.toList (EntersWith.abilities entersWith))
                          <> fmap (Modification.CreatureSubtype ChangeMode.InAddition) (Set.toList (EntersWith.creatureTypes entersWith))
                   in gs3 {GameState.stored = (GameState.stored gs3) {StoredEffects.continuousEffects = fmap effectFor grants <> StoredEffects.continuousEffects (GameState.stored gs3)}}
            pure (Just event)
      -- CR 616.1b / 110.2: Gather Specimens. The entering object's default
      -- controller becomes the candidate's (CR 109.5), for good: "this turn"
      -- bounds the replacement, not the control.
      --
      -- Written to the object, so the loop's next iteration re-matches against
      -- the changed control (CR 616.2, 614.12).
      --
      -- No roster check on `you` is owed: CR 800.4a ends a floating
      -- control-on-entry row when its controller leaves
      -- (data/scenarios/replacement's "a control-on-entry row ends").
      --
      -- "An opponent of your choice" asks nothing for one member
      -- (captive-audience-enters-under-the-control-of-the-chosen-opponent).
      EntryRewrite.UnderControlOf relation -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        case ReplacementCandidate.controller candidate of
          -- CR 109.5 has no answer: the source has left the board. Defensive;
          -- the entry is left alone.
          Nothing -> pure (Just event)
          Just you -> do
            gs <- State.get
            recipient <- Players.chooseOne you oid Nothing (Players.offer you gs relation)
            -- Nobody in the relation: CR 104.2a has already ended the game.
            Foldable.for_ recipient $ \player ->
              State.modify' $ \g ->
                let claim obj = obj {Object.enteredUnder = Just player}
                 in g {GameState.objects = Map.adjust claim oid (GameState.objects g)}
            pure (Just event)
      -- CR 614.1c: "sacrifice any number of permanents ... enters with that
      -- many +1/+1 counters" is one rewrite, the count being the answer. With
      -- `kind` Nothing the count is left for a characteristic-defining ability
      -- to read out of Binding.sacrificedAsEntered (Wood Elemental).
      --
      -- CR 614.13a: neither the entering object nor one entering beside it is a
      -- candidate, and both are already on the board (runEntry).
      --
      -- CR 614.12b's combined budget needs no check: each member pays here
      -- before the next chooses, from an offer re-derived from the live board.
      -- An "each" member (EntryExtent.EveryMatching) takes its share unasked,
      -- so there the order is the choice, and Event.orderEntries asks it
      -- (data/scenarios/replacement's "a greedy first choice").
      --
      -- PayToEnter's fixed sacrifice can be starved, so THIS answer is judged
      -- against the fixed costs of the members still to come
      -- (Entry.pendingPayable). Judged, not narrowed: no candidate list
      -- describes the legal subsets. An illegal answer is asked again, and a
      -- repeated one degrades to the empty set, which is always legal
      -- (Parun.ReplacementSpec's Storm the Festival case).
      EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents criterion kind each act extent size) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            -- CR 614.12: a bystander is judged without the static abilities of
            -- the batch or of the entering permanent itself: channels 3 and 4
            -- of applyReplacementsIn's note.
            let entering oid2 = oid2 == oid || Set.member oid2 batch
                -- CR 614.12a: read before the choice, so a removal takes what
                -- was there when it was offered.
                carried = Replacement.countersOnEntry controller oid criterion gs
                (purpose, offered) = case act of
                  EntryAct.Sacrifice _ -> (AnyNumberOf.ToSacrifice, Replacement.sacrificeCandidatesOnEntry controller oid criterion gs)
                  EntryAct.RemoveCounters -> (AnyNumberOf.Permanents, Map.keys carried)
                -- CR 614.12b: an answer is legal when the costs of the members
                -- still to come stay jointly payable on the board it leaves, or
                -- were not payable to begin with. A removal can end what made
                -- one able to pay (CR 611.2b).
                stillEntering oid2 = entering oid2 || Map.member oid2 (Scratch.enteringSubjects (GameState.scratch gs))
                payable = Entry.pendingPayable stillEntering controller
                left chosen = case act of
                  EntryAct.Sacrifice _ -> Entry.withoutPermanents chosen gs
                  EntryAct.RemoveCounters -> Entry.withoutCounters (Map.restrictKeys carried chosen) gs
                legal chosen = payable (left chosen) || not (payable gs)
                decider = Decide.deciderFor controller gs
                ask rejected = do
                  answer <- Game.choose (Prompt.ChooseAnyNumber decider controller oid purpose offered Nothing Seq.empty)
                  -- FILTERED, NOT TRUSTED: a permanent never offered would
                  -- otherwise be sacrificed and pay for a counter.
                  let filtered = Set.intersection answer (Set.fromList offered)
                  if legal filtered
                    then pure filtered
                    else
                      if Set.member filtered rejected
                        then pure Set.empty
                        else ask (Set.insert filtered rejected)
            chosen <- case extent of
              -- Only the empty offer is unasked: ONE candidate still leaves two
              -- answers to "any number".
              EntryExtent.AnyNumber ->
                if Foldable.null offered
                  then pure Set.empty
                  else ask Set.empty
              -- CR 614.1a: "each other permanent named ..." chooses nothing, so
              -- no later member's fixed cost is consulted; the player ordered
              -- the batch instead (Event.orderEntries). The batch stays out of
              -- `offered` (CR 614.12;
              -- data/scenarios/replacement/sheltered-valley-sacrifices-each-other-sheltered-valley-you-control.json)
              EntryExtent.EveryMatching -> pure (Set.fromList offered)
            many <- case act of
              EntryAct.Sacrifice cause -> do
                -- ONE batch (CR 608.2f), so every member's CR 616.1 loop reads
                -- the board the batch began on (data/scenarios/event's
                -- "Shimatsu's as-enters sacrifice is one event"). The row's
                -- cause rides on each event: "devoured" is a fact about the
                -- sacrifice (CR 702.82b).
                --
                -- CR 614.1c / 609.1: the effect of the entering permanent's own
                -- ability, never of the spell that put it there. See
                -- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
                Caused.causedBy (Caused.candidateCause candidate) (Monad.void (sacrificeIn settle cause Nothing (fmap ((,) controller) (Set.toAscList chosen))))
                -- Recorded before the counters, and unconditionally.
                --
                -- Every row adds to Binding.sacrificedAsEntered, devour's
                -- included (CR 614.1c, 702.82a;
                -- data/scenarios/planechase/wood-elemental-under-jund-counts-a-devoured-forest.json).
                -- A devour row also adds to Binding.devoured, never
                -- overwriting: CR 702.82b counts what any of its devour
                -- abilities took
                -- (data/scenarios/planechase/marrow-chomper-under-jund-gains-life-for-both-devours.json)
                let adding slot bindings = Map.insert slot (Binding.toObjects (Foldable.fold (Binding.objectsOf slot bindings) <> Seq.fromList (Set.toAscList chosen))) bindings
                    sacrificed = adding Binding.sacrificedAsEntered
                    devoured = case cause of
                      SacrificeCause.Devour -> adding Binding.devoured
                      SacrificeCause.Ordinary -> id
                    note obj = obj {Object.bindings = devoured (sacrificed (Object.bindings obj))}
                State.modify' $ \gs2 -> gs2 {GameState.objects = Map.adjust note oid (GameState.objects gs2)}
                -- The permanents CHOSEN are the permanents sacrificed: nothing
                -- since the offer moves one.
                pure (Natural.length chosen)
              -- Every kind counts (CR 122.1), and nothing is sacrificed to
              -- record.
              EntryAct.RemoveCounters -> do
                let taken = Map.restrictKeys carried chosen
                Foldable.for_ (Map.toList taken) $ \(permanent, kinds) ->
                  Foldable.for_ (Map.toList kinds) (uncurry (Counters.removeCounters (Just controller) permanent))
                pure (Foldable.sum (fmap Foldable.sum taken))
            State.modify' Entry.endLapsed
            -- CR 702.82a: the multiplier scales the counters, never the
            -- recorded count.
            --
            -- Evaluated here, since CR 702.82b's restated N is this instance's
            -- own count (Thromok the Insatiable), bound as
            -- Binding.devouredThisWay in the context alone so another
            -- instance's sacrifices never reach it. An unevaluable multiplier
            -- places nothing.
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
            -- CR 613.2a / 707.2: Dracoplasm's totals, taken once and written
            -- into the copiable values. Of this row's sacrifices alone, each as
            -- it last existed (CR 608.2h;
            -- data/scenarios/dracoplasm-keeps-its-size-when-merfolk-trickster-takes-its-abilities.json,
            -- planechase/dracoplasm-under-jund-totals-only-what-its-own-ability-sacrificed.json)
            Foldable.for_ size $ \pt ->
              State.modify' (Replacement.applyEntryOption (ReplacementCandidate.source candidate) oid (EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness (number (CharacteristicPT.power pt)) (number (CharacteristicPT.toughness pt))), EntryOption.keywords = Set.empty, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty}))
            pure (Just event)
      -- CR 614.1a / 614.12: "if this land would enter, sacrifice a Forest
      -- instead. If you do, put this land onto the battlefield" (Heart of
      -- Yavimaya), or a discard (Mox Diamond). Answering Nothing is the "if you
      -- don't": runEntry's callers unmake the entry.
      --
      -- The sacrifice is mandatory and fixed, so an earlier member's choice can
      -- starve it (CR 614.12b). The offer is narrowed to the sets that leave
      -- every member still to come able to pay (Entry.pendingPayable); where no
      -- set does, the whole offer stands. A token batch's siblings are not
      -- read: copies of one card make one demand, so no choice for one starves
      -- another that a different choice would have left able to pay
      -- (Parun.ReplacementSpec's "Fixed entry costs across a batch").
      --
      -- CR 118.3: too few candidates is no payment at all, not a partial one.
      -- CR 614.13a: the object entering and its siblings are not candidates.
      EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter n criterion by) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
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
                    -- One allowed set leaves nothing to ask.
                    if Foldable.length allowed == 1
                      then pure forced
                      else do
                        answer <- Game.choose (Prompt.ChooseSacrifices (Decide.deciderFor controller gs) controller oid offered n Seq.empty)
                        -- FILTERED, NOT TRUSTED: an answer outside the allowed
                        -- sets would starve a later member or overpay.
                        pure (Maybe.fromMaybe forced (Foldable.find (\set -> Set.fromList set == answer) allowed))
                  -- CR 614.1a / 609.1: the row's own effect.
                  Caused.causedBy (Caused.candidateCause candidate) (sacrificeAll settle (fmap ((,) controller) chosen))
                  State.modify' Entry.endLapsed
                  pure (Just event)
            -- "You may": asked wherever there is a candidate. The hand is read
            -- at CR 614.12a's moment; CoEntering.Unrevealable excludes a card
            -- entering at the same time (CR 614.13a). Optional, so CR 614.12b's
            -- forward check has nothing to guard.
            --
            -- CR 614.1 / 609.1: a replacement effect is an effect, so the
            -- discard is DiscardCause.ByEffect, not a cost (CR 118). A card
            -- discarded but moved elsewhere was still discarded, so any arrival
            -- pays (CR 701.9c). An answer short of the count is no "if you do"
            -- (mox-diamond-*).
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
      -- CR 614.1c / 702.38a: amplify N, and Arsenal Thresher's "you may reveal
      -- any number of other artifact cards from your hand".
      --
      -- Revealing spends nothing (CR 701.20b), so CR 614.12b's combined budget
      -- has nothing to divide.
      --
      -- The offer is read at CR 614.12a's moment: an earlier entry replacement
      -- can have moved a card (CR 614.13). `coEntering` says whether a card
      -- entering beside this one may be shown.
      --
      -- Amplify's creature types are read off the entering object's projection,
      -- not the printed face. Unproven.
      --
      -- Through addEnteringCounters, so CR 614.16 reaches the counters.
      EntryRewrite.RevealAnyNumber (RevealAnyNumber.MkRevealAnyNumber criterion n coEntering) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            let offered = Replacement.revealableFromHand coEntering controller oid criterion gs
            chosen <-
              -- Only the empty offer is unasked: ONE candidate still leaves two
              -- answers to "any number".
              if Foldable.null offered
                then pure Set.empty
                else do
                  answer <- Game.choose (Prompt.ChooseAnyNumber (Decide.deciderFor controller gs) controller oid AnyNumberOf.ToReveal offered Nothing Seq.empty)
                  -- FILTERED, NOT TRUSTED: a card never offered would otherwise
                  -- buy counters.
                  pure (Set.intersection answer (Set.fromList offered))
            Foldable.traverse_ (Reveal.reveal RevealCause.Ordinary controller) (Set.toAscList chosen)
            Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne (n * Natural.length chosen)
            pure (Just event)
      -- CR 614.1c: "as this creature enters, exile an instant or sorcery card
      -- from your graveyard" (Living Lore). Paid inside the entry loop before
      -- the next member of the batch runs its own, which is CR 614.12b's
      -- combined budget. Replacement.graveyardCandidates excludes a card
      -- entering beside this one, or put there by an earlier member's entry (CR
      -- 614.13a).
      --
      -- Mandatory; an empty offer exiles nothing (CR 101.3).
      --
      -- CR 614.14's link is filed here because Resolve.recordExiledWith only
      -- watches a resolving effect's window. The arrivals are filed, never the
      -- graveyard id (CR 400.7).
      --
      -- `orGraveyard` is Frankenstein's Monster's "If you can't, put this
      -- creature into its owner's graveyard instead": answering Nothing unmakes
      -- the entry (CR 614.1a). CR 614.12b's forward check has nothing to guard
      -- here: the one such card's count is X, which CR 107.3m makes 0 for every
      -- permanent but the one a resolving spell became, and that enters alone.
      --
      -- `kinds` and `each` are what each card exiled buys: one counter kind per
      -- card, the controller's choice where there are several.
      EntryRewrite.ExileFromGraveyard exile@(ExileFromGraveyard.MkExileFromGraveyard filter_ scope count orGraveyard kinds each) -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            -- Read at CR 614.12a's moment: an earlier entry replacement can
            -- have moved a card (CR 614.13).
            let offered = Replacement.graveyardCandidates controller scope filter_ gs
                amount = Replacement.entryExileAmount gs candidate oid
            -- CR 614.1a: "If you can't" exiles nothing and unmakes the entry.
            if orGraveyard && Replacement.tooFewToExile gs candidate oid controller exile
              then pure Nothing
              else do
                -- "Any number" is asked even at one candidate, declining being
                -- a second answer. pickCounted filters the answer against the
                -- offer.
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
                -- ONE event (CR 608.2f; data/scenarios/entry-replacement's
                -- Sutured Ghoul scenario).
                arrivals <- changeZonesTogether settle (fmap (\card -> (card, Zone.Exile)) chosen)
                State.modify' $ \gs2 ->
                  gs2 {GameState.links = (GameState.links gs2) {Links.exiledWith = Foldable.foldr (\arrival -> Map.insert arrival ExileLink.MkExileLink {ExileLink.source = oid, ExileLink.ability = Just Binding.entryExileLink, ExileLink.acquisition = Game.acquisitionOf oid gs2, ExileLink.chosen = False, ExileLink.controller = Just controller, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}) (Links.exiledWith (GameState.links gs2)) (foldMap Foldable.toList arrivals)}}
                -- The cards that reached exile, one choice of kind each.
                exiled <- State.gets (\gs2 -> filter (\x -> Set.member x (GameState.exile gs2)) (foldMap Foldable.toList arrivals))
                -- A kind the permanent can't have is not offered (CR 614.17d;
                -- counter-restriction/cr-614-17d-frankenstein-s-monster-under-blightbeetle-is-not-offered-plus-one-plus-one)
                Foldable.for_ exiled $ \_ -> do
                  gs2 <- State.get
                  picked <- Game.chooseAmong (\decider who -> Prompt.ChooseCounterKind decider who (CounterKindFor.EnteringWith oid)) controller (filter (Counters.takes gs2 oid) (Foldable.toList kinds))
                  Foldable.for_ picked $ \kind -> Counters.addEnteringCounters Nothing oid kind (amount each)
                pure (Just event)
      -- CR 614.1c with CR 301.5e: "as this Equipment enters, choose a creature
      -- you control it could be attached to" (Grifter's Blade). With no
      -- candidate it enters unattached.
      --
      -- Not CR 303.4f's branch in changeZoneWithCause: this is the card's own
      -- ability, ordered against the entry's other replacements and copied with
      -- the card (CR 707.5).
      --
      -- Written onto the materialized object; the BecameAttached record further
      -- down reads Object.attachedTo back off it.
      --
      -- The controller is read live rather than off the move's `under`, so an
      -- EntryRewrite.UnderControlOf applied earlier in this loop decides whose
      -- "you control" this is.
      --
      -- Minus `batch` and Scratch.enteringSubjects (CR 614.12a): hostsFor
      -- sweeps GameState.battlefield, which already holds the materialized
      -- siblings. Unproven.
      --
      -- Filter.CanHostSubject comes off the card here, whereas
      -- Attach.turnUpHosts adds it by rule (CR 303.4k).
      --
      -- The tag comes from Attach.attachmentFor, never a hand-built ToObject:
      -- Sba.stillLegalEnchant compares the (pool, tag) pair.
      EntryRewrite.EntersAttachedTo filter_ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            let entering oid2 = Set.member oid2 batch || Map.member oid2 (Scratch.enteringSubjects (GameState.scratch gs))
                hosts = filter (not . entering) (Attach.hostsFor (Projection.sourceContext gs (Just controller) oid) oid filter_ gs)
            chosen <- Attach.chooseHost controller oid hosts
            -- CR 301.5e: no candidate, or a host it can't be attached to,
            -- leaves the Equipment unattached.
            Foldable.for_ (chosen >>= \h -> Attach.attachmentFor oid (Recipient.ToObject h) gs) $ \recipient ->
              State.modify' $ \gs2 ->
                let seat obj = obj {Object.attachedTo = Just recipient}
                 in gs2 {GameState.objects = Map.adjust seat oid (GameState.objects gs2)}
            pure (Just event)
      -- CR 731.2b: nothing enters, so the event does not happen, and runEntry
      -- answers EntryRefusal.Merged with the permanent chosen.
      EntryRewrite.MergeInto filter_ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        chosen <- case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure Nothing
          Just controller -> Attach.chooseHost controller oid (Replacement.hostsOnEntry controller oid filter_ gs)
        case chosen of
          Nothing -> pure (Just event)
          Just host -> do
            State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.merging = Map.insert oid host (Scratch.merging (GameState.scratch g))}})
            pure Nothing
      -- CR 702.155b / 715.3b: read ahead: choose a number between one and this
      -- Saga's final chapter number, then enter with that many lore counters.
      --
      -- The bound (CR 715.2d) is read off the entering permanent's projection,
      -- not the row: a layer effect could have changed its chapter abilities
      -- since the row was minted.
      --
      -- Through addEnteringCounters, so CR 614.16 reaches the counters.
      EntryRewrite.ReadAhead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let bound = Saga.finalChapterOf (Projection.project oid gs)
        picked <- case (Projection.controllerOf oid gs, bound) of
          -- CR 715.2d's abilityless Saga: an EMPTY range, nothing to ask.
          (_, 0) -> pure 0
          -- Unreachable: the object is already on the battlefield.
          (Nothing, _) -> pure 1
          (Just controller, _)
            -- One number in the range leaves nothing to decide.
            | bound == 1 -> pure 1
            | otherwise -> do
                let decider = Decide.deciderFor controller gs
                answer <- Game.choose (Prompt.ChooseReadAheadChapter decider controller oid bound)
                -- CLAMPED, NOT TRUSTED: a chapter outside the range would put
                -- the Saga past its final chapter (CR 704.5s) or leave it on
                -- none.
                pure (max 1 (min bound answer))
        Counters.addEnteringCounters Nothing oid CounterKind.Lore picked
        pure (Just event)
      -- CR 702.136a: riot. A permanent that can't have the counter gains haste
      -- unasked (Zhur-Taa Goblin's 2019-01-25 ruling;
      -- counter-restriction/cr-702-136a-zhur-taa-goblin-under-blightbeetle-gains-haste-unasked)
      --
      -- The counter goes into the pending map, so CR 614.16 applies to it in
      -- this same loop.
      --
      -- The haste is a stored continuous effect, not a stamp on the object: it
      -- needs a timestamp in layer 6 (CR 613.1f) to be ordered against
      -- Humility. The timestamp is a fresh one. CR 613.7a would use the
      -- entering object's own, which is the newest on the board, so the two
      -- order alike.
      EntryRewrite.Riot -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            let decider = Decide.deciderFor controller gs
            answer <- if Counters.takes gs oid CounterKind.PlusOnePlusOne then Game.choose (Prompt.ChooseRiot decider controller oid) else pure OptionalDecision.Declines
            case answer of
              OptionalDecision.Exercises -> Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne 1
              OptionalDecision.Declines ->
                State.modify' $ \gs2 ->
                  -- CR 611.2a. Indefinite always arms, so Nothing is
                  -- unreachable. No bindings: a replacement's duration can name
                  -- no slot.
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
                                -- CR 611.2c: a fixed set of one.
                                ContinuousEffect.textBoxes = Nothing,
                                ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
                              }
                       in gs3 {GameState.stored = (GameState.stored gs3) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs3)}}
            pure (Just event)
      -- CR 702.98a / 614.1c: unleash. Not asked where the counter can't be put
      -- (counter-restriction/cr-702-98a-gore-house-chainwalker-under-solemnity-is-not-offered-its-counter)
      -- Into the pending map, so CR 614.16 applies in this same loop.
      EntryRewrite.Unleash -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            let decider = Decide.deciderFor controller gs
            answer <- if Counters.takes gs oid CounterKind.PlusOnePlusOne then Game.choose (Prompt.ChooseUnleash decider controller oid) else pure OptionalDecision.Declines
            case answer of
              OptionalDecision.Exercises -> Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne 1
              OptionalDecision.Declines -> pure ()
            pure (Just event)
      -- CR 614.1c: to one side of the row's source, as the permanent's own
      -- controller chooses (Problematic Volcano).
      EntryRewrite.ChooseSide -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Foldable.for_ (Projection.controllerOf oid gs) $ \controller -> Side.choose (ReplacementCandidate.source candidate) controller oid
        pure (Just event)
      -- CR 702.104a / 614.1c: tribute N. The controller chooses an opponent,
      -- who decides whether the counters go on. Where they can't be put,
      -- tribute wasn't paid and nobody is asked (CR 702.104b;
      -- counter-restriction/cr-702-104b-pharagax-giant-under-solemnity-has-its-tribute-unpaid-unasked)
      --
      -- The answer is stamped on Object.tributePaid, not read back off the
      -- counters: a later counter-placing effect must not change it (CR
      -- 702.104b).
      --
      -- Through addEnteringCounters, so CR 614.16 reaches these, and under the
      -- opponent's name (CR 122.6a;
      -- cr-702-104a-bob-pays-tribute-so-his-vorinclex-doubles-the-counters-he-puts)
      EntryRewrite.Tribute n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the object is already on the battlefield.
          Nothing -> pure (Just event)
          Just controller -> do
            -- CR 801.5a / 801.5c's offer of opponents. No opponent left (CR
            -- 104.2a) means tribute is not paid (CR 702.104b).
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
      -- CR 702.54a via CR 614.1c: bloodthirst N, through addEnteringCounters so
      -- CR 614.16 reaches the counters. Its condition is
      -- Replacement.admitsEntry's.
      --
      -- Nothing is CR 702.54b's bloodthirst X.
      --
      -- CR 109.5's "you" is read live off the board, which keeps `readsApplier`
      -- answering False for this rewrite.
      --
      -- The live board and not Projection.boardAsEntering: this quantity folds
      -- the event log, which CR 614.12 does not reach.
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
      -- CR 702.44a via CR 614.1c: sunburst, through addEnteringCounters so CR
      -- 614.16 reaches the counters. Its condition (CR 702.44b) is
      -- Replacement.admitsEntry's. The count is of colors of mana spent (CR
      -- 400.7d), without colorless (CR 106.1b).
      --
      -- The kind ignores type-changing effects (CR 702.44a), so it is read off
      -- the copiable characteristics (CR 613.1a). Projection.project would let
      -- an opponent's March of the Machines turn charge counters into +1/+1
      -- counters.
      EntryRewrite.Sunburst -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let kind =
              if Set.member CardType.Creature (PC.cardTypes (Projection.copiableCharacteristics oid gs))
                then CounterKind.PlusOnePlusOne
                else CounterKind.Named Keyword.chargeCounter
        Counters.addEnteringCounters Nothing oid kind (Natural.length (Projection.colorsSpentOf oid gs))
        pure (Just event)
      -- CR 702.43a / 702.44c: Modular--Sunburst. The arm above's count, but
      -- +1/+1 counters whatever the entering object's types. The KIND is
      -- unproven: no board enters one as a noncreature.
      EntryRewrite.ModularSunburst -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Counters.addEnteringCounters Nothing oid CounterKind.PlusOnePlusOne (Natural.length (Projection.colorsSpentOf oid gs))
        pure (Just event)
      -- CR 702.150a via CR 614.1c: compleated, two for each mana symbol. Its
      -- conditions are asked by `admitsEntry` and where the row is minted.
      --
      -- A subtraction from the pending map, not a removal from Object.counters:
      -- nothing keyed on counter removal may see this. It also puts the row
      -- beside CR 614.16's multipliers in the entry's CR 616.1 pool.
      --
      -- The default putter's share alone: no effect naming a putter places
      -- loyalty.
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
      -- CR 614.1d / 110.5b: "This permanent enters tapped", or Spelunking's
      -- "Lands you control enter untapped". The permanent's own ability, so not
      -- in EntryRiders; a land played (CR 305.1) passes through no effect at
      -- all.
      --
      -- Stamped onto the object, NOT routed through the tap funnel, so nothing
      -- watching for a tap fires (CR 603.2e). Safe because runEntry finishes
      -- before the Moved event is recorded.
      --
      -- Which of a tapped and an untapped row applies last is CR 616.1's
      -- question. The untapped stamp overrides a tap state the move seeded as
      -- well (Spelunking's 2023-11-10 ruling).
      EntryRewrite.EntersTapState status -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Status.enterTapState status oid
        pure (Just event)
      -- CR 723.3a: "This creature enters prepared", stamped on the entering
      -- incarnation, so no CR 603.2e "becomes" event is recorded. The
      -- prepare-spell gate is Replacement.admitsEntry's; "not already prepared"
      -- is asked here, so a second row mints no second copy (CR 723.3c).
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
      -- EntersTapState. Queued because Parun.Engine.Combat sits above this
      -- module; Resolve.runEntryEffects drains it after the entry and before
      -- the next instruction or the trigger scan. Its controller is read now,
      -- because a later rewrite in the same loop may hand the permanent to
      -- someone else.
      EntryRewrite.EntersAttacking -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        Foldable.for_ (Projection.controllerOf oid gs) $ \controller ->
          State.modify' (Entry.queueEntryEffect PendingEntryEffect.MkPendingEntryEffect {PendingEntryEffect.object = oid, PendingEntryEffect.controller = controller, PendingEntryEffect.effects = Seq.empty, PendingEntryEffect.run = EntryRun.AsEnters, PendingEntryEffect.attacking = True})
        pure (Just event)
      -- CR 614.1c: "As this land enters, you may [price]. If you don't, it
      -- enters tapped" (Razorgrass Field). Never elided where the price can be
      -- paid.
      --
      -- The waiver ("or you control a Soldier") is asked only once the price is
      -- declined, never in place of the offer: a shown card is not
      -- indistinguishable from a hidden one
      -- (data/scenarios/fortified-beachhead-enters-untapped-declining-the-reveal-while-controlling-a-soldier.json)
      --
      -- Asked of Projection.boardAsEntering (CR 614.12;
      -- fortified-beachhead-made-a-soldier-as-it-enters-does-not-count-itself,
      -- fortified-beachhead-returned-beside-a-soldier-does-not-count-it).
      --
      -- Where the price buys counters instead (Dragon's Disciple), paying or
      -- the waiver places them once (its ruling, 2021-07-23), and declining
      -- without the waiver changes nothing
      -- (data/scenarios/dragons-disciple-declining-the-reveal-beside-a-dragon-still-enters-with-a-counter.json,
      -- data/scenarios/dragons-disciple-revealing-a-dragon-card-beside-a-dragon-enters-with-one-counter.json)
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
          -- Unreachable: the object is already on the battlefield.
          Nothing -> declined
          Just controller -> case price of
            -- CR 119.4: below N life, declining is the only legal answer, so
            -- the prompt is skipped. 0 is payable at any total and still asked
            -- (CR 119.4b).
            --
            -- Through payLife, so a card watching for life loss sees it, and
            -- with the entry's `settle`, for draws made in place of a gain (CR
            -- 614.11a;
            -- cr-614-11a-forbidden-crypt-s-loss-meets-lich-s-mirror-between-the-draws-of-a-life-payment-on)
            EntryPrice.PayLife n -> do
              answer <-
                if Life.canPayLife controller n gs
                  then Game.choose (Prompt.ChoosePayLifeOnEntry (Decide.deciderFor controller gs) controller oid n)
                  else pure OptionalDecision.Declines
              case answer of
                OptionalDecision.Exercises -> payLife settle controller n >> bought
                OptionalDecision.Declines -> declined
            -- CR 701.20a: through `reveal`, so the shown card reaches the
            -- public log.
            EntryPrice.Reveal filter_ -> do
              -- Read at CR 614.12a's moment: an earlier entry replacement can
              -- have moved a card (CR 614.13). A card entering beside this one
              -- is included (Port Town's ruling).
              let candidates = Replacement.revealableFromHand CoEntering.Revealable controller oid filter_ gs
              answer <- case NonEmpty.nonEmpty candidates of
                -- Nothing matches: declining is the only legal answer.
                Nothing -> pure Nothing
                Just offered -> Game.choose (Prompt.ChooseRevealOnEntry (Decide.deciderFor controller gs) controller oid offered)
              -- FILTERED, NOT TRUSTED: this list is the only thing enforcing
              -- the printed criterion. Unproven.
              case answer of
                Just shown | Foldable.elem shown candidates -> Reveal.reveal RevealCause.Ordinary controller shown >> bought
                _ -> declined
            -- CR 701.4a: permanents the controller controls are offered beside
            -- the hand. A beheld permanent is only chosen, so nothing is logged
            -- for it; a card from the hand is revealed.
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
            -- CR 614.13a: the chosen permanent is returned HERE, inside the
            -- entry, so the counter it buys is on the permanent as it enters
            -- and nobody acts between (Rescuer Sphinx's ruling, 2019-05-03).
            -- Through changeZone, so the move meets its own CR 616.1 loop
            -- (data/scenarios/rescuer-sphinx-*).
            EntryPrice.ReturnToHand filter_ -> do
              let candidates = Replacement.controlledOnEntry controller filter_ gs
              answer <- case NonEmpty.nonEmpty candidates of
                Nothing -> pure Nothing
                Just offered -> Game.choose (Prompt.ChooseRevealOnEntry (Decide.deciderFor controller gs) controller oid offered)
              case answer of
                Just returned | Foldable.elem returned candidates -> changeZone settle returned Zone.Hand >> bought
                _ -> declined
            -- CR 406.4 with CR 614.1c: offered only where enough cards are in
            -- exile, since a cost can't be paid in part (CR 614.12b, 118.3). A
            -- face-down card is chosen by pile and drawn at random. Every card
            -- is picked BEFORE any moves, so one card can't pay twice where a
            -- replacement exiles it again; the counters are bought by the
            -- picks, not the arrivals (Ulamog's Despoiler's 2015-08-25 rulings;
            -- data/scenarios/*ulamogs-despoiler-*).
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
      -- Processor), at most the cap where one is printed. Where CR 119.4 or
      -- 119.8 leaves only 0 payable, nothing is asked.
      --
      -- CR 607.2g: the amount chosen is recorded under the entering acquisition
      -- (CR 607.5), even where the loss is replaced (CR 118.11). Through
      -- payLife, for OrTapped's reasons.
      EntryRewrite.PayAnyLife cap -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        -- Never empty: the object is already on the battlefield.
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
      -- CR 702.145b: "if it is night ... it enters transformed", CR 616.1d's
      -- bucket, from any origin zone (unlike CR 701.27j).
      --
      -- Object.face and NOT Game.turnFaceOver: nothing turned over, so
      -- Object.turnedOverAt stays Nothing for CR 701.27g's "has already
      -- transformed since".
      --
      -- Stamping the materialized incarnation is safe: runEntry finishes before
      -- the Moved event is recorded, so nothing sees the interim front face.
      --
      -- Unguarded against an instant or sorcery back face: changeZoneWithCause
      -- reads the face this writes and unmakes the entry (CR 701.27j, 304.4,
      -- 307.4).
      EntryRewrite.EntersTransformed -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case fmap Face.name (Game.cardOf oid gs >>= Card.backFace) of
          -- Unreachable: Replacement.admitsEntry requires a back face.
          Nothing -> pure (Just event)
          Just name -> do
            State.modify' $ \g ->
              g {GameState.objects = Map.adjust (\obj -> obj {Object.face = Just name}) oid (GameState.objects g)}
            pure (Just event)
      -- CR 614.1c: "As [this permanent] enters, [do something]".
      --
      -- An EntryRun.AsEnters row's effects are performed at once, through
      -- `settle` since this module sits below Parun.Engine.Resolve, so that CR
      -- 616.1f's next search reads what they left
      -- (deadpool-trading-card-enters-with-the-counters-of-spike-feeder-s-text-box)
      --
      -- The others' follow the entry, so they wait on
      -- StoredEffects.pendingEntryEffects: EntryRun.Alongside's for the entry
      -- event to be recorded (Entry.runAlongside), EntryRun.ThenByPutter's for
      -- it to be over.
      --
      -- CR 109.5's "you" is read live off the board, not off the candidate,
      -- which makes `readsApplier` answer False for this arm.
      -- EntryRun.ThenByPutter's performer is CR 110.2a's putter instead,
      -- whoever the land enters under (Land Equilibrium's 2009-10-01 ruling).
      --
      -- An "as long as" clause (CR 611.3a) is asked by
      -- Projection.replacementsOf before the row is collected.
      EntryRewrite.RunEffects run effects -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let performer = case run of
              EntryRun.AsEnters -> Projection.controllerOf oid gs
              EntryRun.Alongside -> Projection.controllerOf oid gs
              EntryRun.ThenByPutter -> Map.lookup oid (Scratch.enteringPutters (GameState.scratch gs))
        case performer of
          -- Nobody to perform them.
          Nothing -> pure (Just event)
          Just controller -> do
            let pending = PendingEntryEffect.MkPendingEntryEffect {PendingEntryEffect.object = oid, PendingEntryEffect.controller = controller, PendingEntryEffect.effects = effects, PendingEntryEffect.run = run, PendingEntryEffect.attacking = False}
            case run of
              EntryRun.AsEnters -> Entry.runEntryEffectNow settle pending
              EntryRun.Alongside -> State.modify' (Entry.queueEntryEffect pending)
              EntryRun.ThenByPutter -> State.modify' (Entry.queueEntryEffect pending)
            pure (Just event)
      -- CR 614.1c / 614.12: one ability's rewrites, each applied to what the
      -- one before left. CR 614.12's re-check runs only between applications,
      -- so a member that changes the permanent's characteristics (a land type,
      -- CR 305.7) cannot remove the members after it. A member ending the entry
      -- ends the sequence
      -- (multiversal-passage-is-the-chosen-basic-land-type-and-enters-untapped-only-for-2-life)
      --
      -- An optional sequence asks the entering permanent's controller first,
      -- and declining applies none of it. Never elided, not even for a
      -- permanent already entering tapped:
      -- docs/decisions/if-you-do-after-entering-tapped-asks-what-was-chosen.md.
      -- But an exile of more cards than there are is no option (CR 608.2d; The
      -- Mimeoplasm's 2011-09-22 ruling), so it is declined unasked, and so is
      -- joining a permanent that isn't there.
      EntryRewrite.InOrder optional rewrites -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let impossible controller member = case member of
              EntryRewrite.ExileFromGraveyard exile -> Replacement.tooFewToExile gs candidate oid controller exile
              EntryRewrite.MergeInto filter_ -> Foldable.null (Replacement.hostsOnEntry controller oid filter_ gs)
              _ -> False
        answer <- case (optional, Projection.controllerOf oid gs) of
          (False, _) -> pure OptionalDecision.Exercises
          -- Unreachable: the object is already on the battlefield.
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
      -- CR 615.1a's "you may prevent" or CR 614.9's optional redirection: the
      -- row's controller is asked as it applies, unless they already answered
      -- for this source and recipient in the batch (Replacement.earlierAnswer).
      -- Declining leaves the event standing, still recorded as applied (CR
      -- 614.5). With no controller nobody is asked, nor about a redirection CR
      -- 614.9 has made do nothing (Replacement.inertRedirect).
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
          -- CR 615.6: a prevented event never happens.
          --
          -- NOT `consume`: a one-use row is spent at the batch's end, by
          -- resolveDamageBatch, so it meets the rest of its source's instance.
          DamageRewrite.PreventAll -> pure Nothing
          -- CR 122.1c: the whole event goes, whatever its amount, and the
          -- counter comes off once for the batch (Replacement.shieldsApplied),
          -- so the row stands for the batch's other events.
          DamageRewrite.PreventRemovingShieldCounter -> pure Nothing
          -- One counter and 1 damage at a time (Rock Hydra). Taken here, not by
          -- a CR 615.5 rider, whose removal waits for the batch's end and whose
          -- "that much" is 0 for unpreventable damage (`applyInertly`).
          DamageRewrite.PreventRemovingCounters kind -> do
            gs <- State.get
            let source = ReplacementCandidate.source candidate
                amount = DamageEvent.amount de
                prevented = min (Projection.counterCount kind source gs) amount
            Counters.removeCounters (ReplacementCandidate.controller candidate) source kind prevented
            if prevented >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - prevented}))
          -- CR 615.7. The event arrives already cut to its share of the shield
          -- (Replacement.partialCoverage).
          --
          -- Not `consume`, which would spend the whole row: `setShield` writes
          -- the remainder back and drops the row at 0.
          DamageRewrite.PreventNext remaining -> do
            let amount = DamageEvent.amount de
                -- Total on Natural, both subtractions: `prevented` is a min.
                prevented = min remaining amount
            Replacement.setShield (ReplacementCandidate.identity candidate) damageR (DamageRewrite.PreventNext (remaining - prevented))
            if prevented >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - prevented}))
          -- CR 615.10's static shield with an amount that survives (Temple
          -- Altisaur). Not reduced, so no `setShield`; what the row already let
          -- through of this source's damage to this recipient in the batch
          -- comes off the floor (Replacement.floorLeft;
          -- temple-altisaur-lets-1-of-earthquake-through-once-though-pariah-adds-to-it).
          --
          -- A one-use row (Forcefield) is spent only when it shrank the event
          -- (CR 609.7b), at the batch's end, off what `preventionBy` records.
          DamageRewrite.PreventAllBut surviving -> do
            let left = min (Maybe.fromMaybe surviving (Replacement.floorLeft batchPrevented candidate event)) (DamageEvent.amount de)
            if left == 0
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = left}))
          -- CR 702.64a, renewed per source and per time (CR 702.64b), so no
          -- `setShield`. What the row already stopped of this source's damage
          -- to this recipient (or to what its CeilingSpan spans) in the batch
          -- comes off the ceiling (Replacement.ceilingLeft;
          -- lymph-sliver-absorbs-1-of-earthquake-once-though-pariah-adds-to-it).
          --
          -- The ceiling is read afresh for each event (CR 615.1), in the row's
          -- own context (Shield of the Avatar); a random one was drawn as the
          -- batch began to settle (Replacement.drawCeilings).
          DamageRewrite.PreventUpTo {} -> do
            gs <- State.gets Game.eventBoard
            Replacement.consume (ReplacementCandidate.identity candidate)
            let amount = DamageEvent.amount de
                -- Total on Natural: `stopped` is a min of the two operands.
                stopped = min (Maybe.fromMaybe 0 (Replacement.ceilingLeft gs batchPrevented candidate event)) amount
            if stopped >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - stopped}))
          -- CR 615.1a / 107.1a: Gisela, Blade of Goldnight. What the row
          -- already stopped and let through of this source's damage to this
          -- recipient in the batch counts toward the whole it halves
          -- (Replacement.halfLeft;
          -- gisela-blade-of-goldnight-halves-the-whole-when-pariah-lands-after-her-wurm-settled).
          DamageRewrite.PreventHalf rounding -> do
            let amount = DamageEvent.amount de
                -- Total on Natural: `halfLeft` is at most the event's amount.
                stopped = Replacement.halfLeft rounding batchPrevented candidate de
            if stopped >= amount
              then pure Nothing
              else pure (Just (ProposedEvent.WouldDealDamage de {DamageEvent.amount = amount - stopped}))
          -- CR 614.1a. A one-use row (Impulsive Maneuvers) is spent as the
          -- batch ends, so it meets the rest of its source's instance:
          -- docs/decisions/whether-a-one-use-doubling-covers-every-event-of-its-instance.md.
          DamageRewrite.Scale scaling -> do
            Replacement.holdUse (ReplacementCandidate.identity candidate)
            gs <- State.gets Game.eventBoard
            pure (Damage.dealing de {DamageEvent.amount = Replacement.scale gs candidate scaling (DamageEvent.amount de)})
          -- CR 614.1a / 706.1: Goblin Bowling Team. Its controller rolls
          -- (CR 109.5), through the resolver's own road, so every modifier
          -- reaches the die. No spell or ability on the stack rolled it
          -- (Goblin Blastronauts' ruling), even where one dealt the damage.
          DamageRewrite.AddDieRoll sides -> do
            Replacement.holdUse (ReplacementCandidate.identity candidate)
            rolled <- fmap Monad.join . Traversable.for (ReplacementCandidate.controller candidate) $ \pid ->
              Caused.causedBy (Caused.candidateCause candidate) (Settle.rollDie settle pid sides)
            pure (Damage.dealing de {DamageEvent.amount = DamageEvent.amount de + Maybe.fromMaybe 0 rolled})
          -- CR 614.9. A dead destination hands the event straight back: Nothing
          -- here would drop the damage, which stays on its original recipient.
          -- A live one outside the damage source's controller's range is dealt
          -- no damage (CR 801.13a, Replacement.sourceReaches).
          --
          -- A one-use row (Glarecaster) is spent as the batch ends
          -- (docs/decisions/whether-a-one-use-replacement-covers-every-simultaneous-hit.md).
          DamageRewrite.Redirect dest -> do
            Replacement.holdUse (ReplacementCandidate.identity candidate)
            gs <- State.get
            pure $ case Replacement.redirectDestination gs candidate de dest of
              Nothing -> Just event
              Just live -> Damage.redirected gs de live
          -- CR 615.7's arithmetic on a redirection (Harm's Way's rulings).
          -- `loop` already split anything larger (Replacement.partialCoverage);
          -- `min` guards the one route that bypasses the split, a destination
          -- CR 614.9 has retired, which hands the event back and spends nothing
          -- (CR 609.7b).
          --
          -- Not `consume`: `setShield` drops the row at 0.
          DamageRewrite.RedirectNext remaining dest -> do
            gs <- State.get
            case Replacement.redirectDestination gs candidate de dest of
              Nothing -> pure (Just event)
              Just live -> do
                let moved = min remaining (DamageEvent.amount de)
                Replacement.setShield (ReplacementCandidate.identity candidate) damageR (DamageRewrite.RedirectNext (remaining - moved) dest)
                pure $ Damage.redirected gs de {DamageEvent.amount = moved} live
          -- CR 614.9 with the destination printed (Pariah). The Filter is read
          -- in the candidate's Context, whose source is the Aura (CR 303.4b).
          DamageRewrite.RedirectMatching filter_ -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            gs <- State.get
            pure $ case Replacement.printedDestination gs candidate filter_ of
              Nothing -> Just event
              Just live -> Damage.redirected gs de live
          -- CR 614.1a's "instead" with an action (Kill-Suit Cultist). Not a
          -- prevention (CR 615.1a), so `Replacement.prevents` refuses this
          -- rewrite and CR 615.13's trigger never fires.
          --
          -- Queued, not run here: this module is below Parun.Engine.Resolve.
          -- Replacement.insteadBy builds what the row owes for this event, and
          -- Event.Deal.resolveDamageBatch queues it joined with the rest of the
          -- batch's
          -- (docs/decisions/how-many-times-a-preventions-additional-effect-runs.md,
          -- docs/decisions/whether-a-one-use-replacement-covers-every-simultaneous-hit.md;
          -- kill-suit-cultist-destroys-once-for-two-simultaneous-hits).
          DamageRewrite.RunEffects _ _ -> do
            Replacement.holdUse (ReplacementCandidate.identity candidate)
            pure Nothing
          -- CR 614.1a: Illusionary Mask. The loop's next pass re-collects
          -- against a board where the row's permanent has its abilities back
          -- (CR 616.2). The amount stays the face-down 2/2's (CR 608.2h,
          -- 614.6).
          --
          -- The event's riders wait for resolveDamageBatch's asDealt, which
          -- reads them off the face-up source for every event of the batch.
          DamageRewrite.TurnFaceUp -> do
            turnFaceUpByStatus (ReplacementCandidate.source candidate)
            pure (Just event)
          -- CR 614.1a. Reached only out of range of the second damage's payer:
          -- chooseAndApply takes the rest.
          DamageRewrite.AlsoToSourceController -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            pure (Just event)
          -- CR 614.1a / 701.69a: Wolverine, Fierce Fighter. The heal lands
          -- before CR 120.3e marks the event, so it spares the damage it rides
          -- on, and a CR 510.2 batch settles every event before marking any
          -- (wolverine-fierce-fighter-keeps-both-simultaneous-blockers-damage).
          DamageRewrite.HealSourceFirst -> do
            Replacement.consume (ReplacementCandidate.identity candidate)
            State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage (ReplacementCandidate.source candidate) (GameState.objects gs)})
            pure (Just event)
    -- Unreachable: `applies` admits DamageR only against WouldDealDamage.
    (ReplacementEffect.DamageR {}, _) -> pure (Just event)
    -- CR 701.19a / 122.1c / 702.89a / 614.1a: under every arm the destruction
    -- does not happen; what each does instead is all that separates them.
    (ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ rewrite), ProposedEvent.WouldBeDestroyed oid _ _) -> case rewrite of
      DestructionRewrite.Regenerate rider -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        -- CR 701.19a's three instructions in printed order, which is
        -- observable: a trigger gathered off the tap would otherwise see a
        -- creature already out of combat. Through `tap`, so this is a
        -- becomes-tapped event.
        State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage oid (GameState.objects gs)})
        tapper <- State.gets (Projection.controllerOf oid)
        Foldable.for_ tapper (\who -> tap TapCause.OtherTap who oid)
        State.modify' (Game.removeFromCombat oid)
        -- CR 603.7: what "when it regenerates this way" watches.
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
        -- trigger, so it runs only when this shield is the one applied (Debt of
        -- Loyalty's rulings). Queued after the tap, so the new controller gets
        -- the creature tapped
        -- (debt-of-loyalty-regenerates-an-opponents-creature-and-takes-it-tapped-for-good,
        -- debt-of-loyalty-waits-while-another-shield-is-used-then-takes-the-creature).
        Monad.unless (Seq.null rider) (Entry.queueInstead PendingOrigin.Ordinary applied candidate oid rider)
        pure Nothing
      -- CR 122.1c: none of regeneration's work above happens.
      DestructionRewrite.RemoveShieldCounter -> do
        Counters.removeCounters (ReplacementCandidate.controller candidate) oid CounterKind.Shield 1
        pure Nothing
      -- CR 702.89a. The candidate's source is the Aura; its destruction is
      -- queued as RunEffects' below is, so it runs in the destruction's own
      -- event (destroyIn, Sba.checkOnce) and Lich's Mirror's reset contests it
      -- (Parun.ScenarioSpec's cr-616-1-lich-s-mirror-*-hyena-umbra-* pair). It
      -- goes through the `destroy` funnel, so it is itself replaceable.
      -- PendingOrigin.UmbraArmor gives it the replaced destruction's cause, not
      -- the row's (Hyena Umbra's ruling; data/scenarios/cobra-trap's
      -- hyena-umbra scenarios).
      DestructionRewrite.UmbraArmor -> do
        State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage oid (GameState.objects gs)})
        Entry.queueInstead PendingOrigin.UmbraArmor applied candidate oid Seq.empty
        pure Nothing
      -- CR 614.1a / 701.69a: Pyramids. No tap and no removal from combat,
      -- unlike CR 701.19a. The counters (Dr. McCoy) come off first, in printed
      -- order.
      DestructionRewrite.Heal kind -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ kind $ \k -> do
          held <- State.gets (maybe 0 (Map.findWithDefault 0 k . Object.counters) . Game.lookupObject oid)
          Counters.removeCounters (ReplacementCandidate.controller candidate) oid k held
        State.modify' (\gs -> gs {GameState.objects = Map.adjust Object.removeDamage oid (GameState.objects gs)})
        pure Nothing
      -- CR 614.1a / 614.6: Crackling Emergence. Queued for
      -- DamageRewrite.RunEffects' reason, with `oid` bound under
      -- Binding.sparedPermanent and the row's source under
      -- Binding.triggerSource (CR 113.7), and drained inside the destruction's
      -- own event (destroyIn, Sba.checkOnce). With no controller nobody
      -- performs them; the destruction is replaced all the same.
      DestructionRewrite.RunEffects effects -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Entry.queueInstead PendingOrigin.Ordinary applied candidate oid effects
        pure Nothing
    -- Unreachable: `applies` admits DestructionR only against WouldBeDestroyed.
    (ReplacementEffect.DestructionR _, _) -> pure (Just event)
    -- CR 122.1d.
    (ReplacementEffect.UntapR (UntapR.MkUntapR _ _ rewrite), ProposedEvent.WouldUntap oid) -> case rewrite of
      UntapRewrite.RemoveStunCounter -> do
        Counters.removeCounters (ReplacementCandidate.controller candidate) oid CounterKind.Stun 1
        pure Nothing
      -- Bewitching Leechcraft: the untap that survives is this same event, so
      -- CR 614.5 keeps the row off it.
      UntapRewrite.RemoveCounterToUntap kind -> do
        held <- State.gets (fmap (Map.findWithDefault 0 kind . Object.counters) . Game.lookupObject oid)
        case held of
          Just n | n > 0 -> do
            Counters.removeCounters (ReplacementCandidate.controller candidate) oid kind 1
            pure (Just event)
          _ -> pure Nothing
      -- CR 614.1a / 614.6: Edge of Malacol. Queued with `oid` under
      -- Binding.sparedPermanent, for DestructionRewrite.RunEffects' reason.
      UntapRewrite.RunEffects effects -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Entry.queueInstead PendingOrigin.Ordinary applied candidate oid effects
        pure Nothing
    -- Unreachable: `applies` admits UntapR only against WouldUntap.
    (ReplacementEffect.UntapR _, _) -> pure (Just event)
    -- No arm here touches the damage: by CR 120.4b it has already been dealt,
    -- and Parun.Engine.Damage.applyDamage still gains a lifelink source's
    -- controller every point of it.
    (ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ rewrite), ProposedEvent.WouldLoseLife cause pid n) -> case rewrite of
      -- CR 120.4c: the rewrite names the resulting total, read off the live
      -- life (Worship's ruling). Saturating at zero covers a player at the
      -- floor, or taken below it by another loss in the same event;
      -- Replacement.breaches has refused one below it before the event.
      LifeLossRewrite.LeaveAtLeast floor_ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let life = maybe 0 Player.life (Map.lookup pid (GameState.players gs))
        pure (Just (ProposedEvent.WouldLoseLife cause pid (Integer.toNaturalSaturating (life - toInteger floor_))))
      -- CR 614.1a: Bloodletter of Aclazotz.
      LifeLossRewrite.Scaled scaling -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        pure (Just (ProposedEvent.WouldLoseLife cause pid (Replacement.scale gs candidate scaling n)))
      -- CR 614.6 with CR 119.4: Ashiok, Wicked Manipulator. No
      -- GameEvent.LifeLost is recorded; `canPayLife` still refuses an amount
      -- the payer's life total cannot cover (the card's ruling).
      --
      -- The library is the row's controller's (CR 109.5), not that of the
      -- player losing the life, which is why Replacement.readsApplier answers
      -- True.
      --
      -- The top `n` move as one modified event
      -- (life-replacement/cr-614-6-ashiok-exiles-the-cards-of-one-payment-in-one-event).
      -- Replacement.breaches has already refused a library too short.
      LifeLossRewrite.ExileFromTopOfYourLibrary -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case ReplacementCandidate.controller candidate of
          -- Unreachable: Replacement.breaches refuses a row with no controller.
          Nothing -> pure (Just event)
          Just you -> do
            Monad.void (changeZonesTogether settle (fmap (\oid -> (oid, Zone.Exile)) (take (Natural.toIntSaturating n) (Game.cardsIn Zone.Library you gs))))
            pure Nothing
      -- CR 614.6 with CR 729.1a: Strong, the Brutish Thespian. The gain goes
      -- through resolveLifeGainSpent, so a LifeGainR row resizes it.
      --
      -- The loss's cause is read live (Game.gainOrDrawCause), WouldLoseLife
      -- carrying none.
      LifeLossRewrite.GainInstead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gainCause <- State.gets (Caused.substitutedCause candidate . Game.gainOrDrawCause)
        settled <- resolveLifeGainSpent settle (Step.spentWith candidate applied) gainCause pid n
        Caused.causedBy gainCause (Life.gainLifeTotal pid settled)
        pure Nothing
      -- CR 614.6 with CR 701.27a / 119.5: Enduring Angel. The turn is made
      -- here, where its outcome can be read; the life set and the loss queue
      -- behind it, so the set is CR 119.5's gain or loss with every replacement
      -- of its own. Both are the row's controller's (CR 109.5), not the
      -- teammate's whose loss it replaced
      -- (cr-810-9a-enduring-angel-replaces-its-controller-s-teammate-s-loss).
      --
      -- A permanent that is not double-faced does not turn (CR 701.27a) and its
      -- player loses; a token copy of the Angel is double-faced (CR 707.8a;
      -- reflection-of-kiki-jiki-copy-of-enduring-angel-transforms-into-angelic-enforcer).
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
      -- CR 614.1a / 614.6: Lich's Duel Mastery. Queued, for
      -- DamageRewrite.RunEffects' reason.
      LifeLossRewrite.RunEffects effects ifCant -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        replacedLoss <- State.gets Game.gainOrDrawCause
        Foldable.for_ (ReplacementCandidate.controller candidate) $ \controller -> do
          let queued =
                PendingReplacementEffect.MkPendingReplacementEffect
                  { PendingReplacementEffect.effects = effects,
                    PendingReplacementEffect.ifCant = ifCant,
                    PendingReplacementEffect.targets = Map.insert Binding.triggerSource (Set.singleton (Recipient.ToObject (ReplacementCandidate.source candidate))) (ReplacementCandidate.slots candidate),
                    PendingReplacementEffect.controller = controller,
                    PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                    PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                    PendingReplacementEffect.replaced = replacedLoss,
                    PendingReplacementEffect.amount = Just n,
                    PendingReplacementEffect.spent = Step.spentWith candidate applied
                  }
          State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.pendingReplacementEffects = StoredEffects.pendingReplacementEffects (GameState.stored g) |> queued}})
        pure Nothing
    -- Unreachable: `applies` admits LifeLossR only against WouldLoseLife.
    (ReplacementEffect.LifeLossR {}, _) -> pure (Just event)
    -- CR 614.1a / 120.4c: Deification's floor, converted into the event's
    -- currency off the live count. The damage itself is untouched (its ruling).
    (ReplacementEffect.CounterLossR row, ProposedEvent.WouldLoseCountersToDamage oid kind n) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      let kept = Natural.minusSaturating (Replacement.countersOn kind oid gs) (CounterLossR.leaveAtLeast row)
      pure (Just (ProposedEvent.WouldLoseCountersToDamage oid kind (min n kept)))
    -- Unreachable: `applies` admits CounterLossR only against
    -- WouldLoseCountersToDamage.
    (ReplacementEffect.CounterLossR {}, _) -> pure (Just event)
    -- CR 614.1a.
    (ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR _ _ rewrite), ProposedEvent.WouldGainLife cause pid n) -> case rewrite of
      -- Boon Reflection.
      LifeGainRewrite.Scaled scaling -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        pure (Just (ProposedEvent.WouldGainLife cause pid (Replacement.scale gs candidate scaling n)))
      -- CR 614.6: Lich. The draw is CR 121.2a's instruction, each draw
      -- replaceable but never by this row again (CR 614.5), and is held for the
      -- rest of an event the gain is part of (CR 121.7, holdingDraws).
      LifeGainRewrite.DrawInstead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        oweDraw settle (OwedDraw.MkOwedDraw pid n (Caused.substitutedCause candidate cause) (Step.spentWith candidate applied))
        pure Nothing
      -- CR 614.6 with CR 119.3: Tainted Remedy. Through resolveLifeLossSpent,
      -- so a LifeLossR row resizes it. Rows already applied are spent (CR
      -- 614.5), though no pool card turns that loss back into a gain.
      LifeGainRewrite.LoseInstead -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Caused.causedBy (Caused.substitutedCause candidate cause) $ do
          (settled, _) <- resolveLifeLossSpent settle Nothing (Step.spentWith candidate applied) LifeLossCause.ByEffect pid n
          Life.loseLifeTotal LifeLossCause.ByEffect pid settled
        pure Nothing
    -- Unreachable: `applies` admits LifeGainR only against WouldGainLife.
    (ReplacementEffect.LifeGainR {}, _) -> pure (Just event)
    -- CR 614.6 with CR 614.11: the funnel proposes the event before it looks at
    -- the library, so a player drawing off an empty one never attempts the draw
    -- CR 704.5b would kill them for.
    --
    -- CR 609.1 / 614.1: what a rewrite does in the draw's place is the effect
    -- of the row's ability (candidateCause), but a gain or a draw it
    -- substitutes is substitutedCause's, of the replaced draw's cause.
    (ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ _ rewrite), ProposedEvent.WouldDraw pid drawKind settledOn) -> Caused.asRowEffect candidate $ \replaced -> case rewrite of
      -- Words of Worship. Through resolveLifeGainSpent, so a LifeGainR row
      -- resizes it.
      DrawRewrite.GainLife n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        let gainCause = Caused.substitutedCause candidate replaced
        settled <- resolveLifeGainSpent settle (Step.spentWith candidate applied) gainCause pid n
        Caused.causedBy gainCause (Life.gainLifeTotal pid settled)
        pure Nothing
      -- CR 400.11c / 614.6. `Outside.bringInto` is shared with
      -- Effect.FromOutsideTheGame's arm, so the two roads agree about what a
      -- wish may reach.
      DrawRewrite.FromOutsideTheGame payload -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        _ <- Outside.bringInto payload (ReplacementCandidate.source candidate) pid
        pure Nothing
      -- CR 702.52a, chosen before it applies (chooseAndApply). CR 702.52b's
      -- short library is `Replacement.stocked`'s refusal, which keeps the row
      -- out of the offer. The mill goes through `millFrom`, so a watcher cannot
      -- tell it from any other (CR 701.17a).
      --
      -- Parun.Engine.Replacement.readsSource keeps two dredgers in one
      -- graveyard from being elided into one.
      DrawRewrite.Dredge n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Monad.void (millFrom settle pid n)
        Monad.void (changeZoneReturning settle (ReplacementCandidate.source candidate) Zone.Hand)
        pure Nothing
      -- CR 614.10 / 614.6: Plagiarize. Offered to every row but those already
      -- applied (CR 614.5), so targeting yourself does nothing. A row with no
      -- controller leaves the draw skipped. An instruction (CR 121.2a), so a
      -- row on instructions reaches it (CR 616.1f;
      -- quantum-riddler-adds-one-to-the-draw-notion-thief-takes).
      --
      -- The draw's kind carries across, so a turn-based draw handed back to its
      -- own player is still the normal draw Chains of Mephistopheles exempts
      -- (Plagiarize's rulings).
      DrawRewrite.YouDraw -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Foldable.for_ (ReplacementCandidate.controller candidate) (\you -> Caused.causedBy (Caused.substitutedCause candidate replaced) (drawInstruction settle drawKind (Step.spentWith candidate applied) you 1))
        pure Nothing
      -- CR 614.6: Zur's Weirding. Every player but the drawer is asked in APNAP
      -- order, each told the answers before theirs (CR 101.4, 101.4b), and
      -- every player who agreed pays (Dash Hopes' ruling). A player who cannot
      -- pay is not asked (CR 118.3), nor one who has left the game (CR 800.4f).
      -- An empty library reveals nothing and still asks (CR 614.11).
      --
      -- Paid, the card is not drawn and not milled (CR 701.17a). Unpaid, the
      -- event is left standing with its kind, and a dredger may still replace
      -- it (the card's ruling).
      DrawRewrite.OthersMayPayLife n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        -- The drawer names the card where they may, and it is the one drawn.
        revealed <- drawnCard pid settledOn
        gs <- State.get
        let source = ReplacementCandidate.source candidate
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
          then pure (Just (ProposedEvent.WouldDraw pid drawKind revealed))
          else do
            -- CR 400.7: "that card" is the revealed object, so a card a
            -- replacement on the payment moved away is not chased.
            after <- State.get
            Foldable.for_ revealed $ \oid ->
              Monad.when (Foldable.elem oid (Game.zoneMembers Zone.Library pid after)) (changeZone settle oid Zone.Graveyard)
            pure Nothing
      -- CR 614.10: The Pleasant Taxer. Paid, the event is left standing with its
      -- kind, for whatever else would replace it (CR 616.1f).
      -- docs/decisions/what-an-action-with-no-cost-costing-more-asks.md.
      DrawRewrite.UnlessPays price -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        paid <- Settle.payMana settle PayOffer.InsteadOfDraw pid [(ReplacementCandidate.source candidate, price)]
        pure (if paid then Just event else Nothing)
      -- CR 614.6 / 104.3e: Forbidden Crypt, and Out of the Tombs to the
      -- battlefield. CR 608.2d: a card that can't enter the battlefield is not
      -- offered.
      --
      -- "Can't" covers a return that does not arrive as well as an empty offer
      -- (Forbidden Crypt's ruling). A card that arrived and has already left
      -- again was returned, and its id names nothing (CR 400.7)
      -- (data/scenarios/out-of-the-tombs).
      --
      -- Moved through changeZonesTogether, so what the entry runs is done
      -- before the next draw (CR 614.11a).
      --
      -- The loss is queued, this module being below the one that takes a player
      -- out of the game. It runs before the next draw of a sequence
      -- (drawSeries, CR 614.11a), and otherwise before the next instruction or
      -- state-based action check (data/scenarios/replacement's
      -- cr-614-11a-forbidden-crypt-s-loss-meets-lich-s-mirror-*).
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
      -- CR 614.1a / 701.20a: Abundance. The "may" and the choice are one
      -- question, never elided. Asked over an empty library too, where
      -- declining loses the game by CR 704.5b and choosing does not (CR
      -- 614.11).
      --
      -- A library with no card of the kind is revealed whole and nothing
      -- reaches the hand (the card's ruling).
      --
      -- The order of the rest (CR 401.4) is answered from the bottom inward,
      -- then moved in reverse. The whole rewrite runs before this call returns
      -- (CR 614.11a).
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
              changeZoneWithCause settle Nothing (Relocation.plain oid Zone.Library) {Relocation.position = LibraryPosition.Bottom}
            pure Nothing
      -- CR 614.1a: Alhammarret's Archive. An instruction to draw N by the
      -- player the event named (CR 121.2a), offered to every row but those
      -- already applied here (CR 614.5): two Archives draw four (its ruling),
      -- and Alms Collector, never offered the one-card instruction this draw
      -- belongs to, takes the two (CR 616.2).
      DrawRewrite.DrawInstead n -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        Caused.causedBy (Caused.substitutedCause candidate replaced) (drawInstruction settle DrawKind.Other (Step.spentWith candidate applied) pid n)
        pure Nothing
      -- CR 614.1a / 701.9a: Chains of Mephistopheles. The inner draw is a new
      -- instruction: a second Chains applies to it, this one does not (CR
      -- 614.5, its ruling), and a Quantum Riddler whose condition the discard
      -- met does (CR 616.2).
      --
      -- CR 609.1: the discard and the mill are an effect, never a cost, so
      -- Spiritual Focus sees who caused the discard.
      DrawRewrite.DiscardThenDrawOrMill -> do
        let asEffect = Caused.payingOnResolution False
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        -- A discard CR 101.2 refuses (Tamiyo, Collector of Tales) is not
        -- offered.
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
      -- CR 614.1a / 701.20e: Aladdin's Lamp and Scion of Halaster. Run here,
      -- not queued, so the inner draw is offered only to the rows CR 614.5
      -- leaves it (a second Lamp, the card's ruling), and done before this call
      -- returns (CR 614.11a). The look reads cards (CR 108.2), past a token
      -- waiting on CR 704.5d. The inner draw is a new instruction (CR 121.2a),
      -- which no board observes. See
      -- docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md.
      DrawRewrite.KeepOneOfTopThenDraw keep -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        let source = ReplacementCandidate.source candidate
            count = case keep of
              KeepOneOfTop.BottomOthers quantity -> maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) (Replacement.candidateContext gs candidate) gs source quantity)
              KeepOneOfTop.GraveyardOther -> 2
            looked = List.genericTake count (Game.cardsIn Zone.Library pid gs)
            bottom oid =
              changeZoneWithCause settle Nothing (Relocation.plain oid Zone.Library) {Relocation.position = LibraryPosition.Bottom}
        Foldable.traverse_ (Reveal.look pid) looked
        chosen <- Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who source) pid looked
        let rest = filter ((/= chosen) . Just) looked
        case keep of
          -- The chosen card stays where it is, on top once the rest have gone.
          KeepOneOfTop.BottomOthers _ -> do
            ordered <- case rest of
              _ : _ : _ -> Game.honourShuffle rest <$> Game.ask (Prompt.Shuffle rest)
              _ -> pure rest
            Foldable.for_ (reverse ordered) bottom
          -- The chosen card is the one binned, so a lone card goes to the
          -- graveyard (CR 608.2c, 609.3; Akal Pakal's ruling). The other is
          -- noted as put on top so that a binning that shuffles the library
          -- instead (Darksteel Colossus) leaves it out (CR 701.24g).
          KeepOneOfTop.GraveyardOther -> Record.arrivingTogether $ do
            State.modify' (Record.noteArrival pid (ArrivalEnd.IntoLibrary LibraryPosition.Top) (Seq.fromList rest))
            Foldable.for_ chosen (\oid -> changeZone settle oid Zone.Graveyard)
        Caused.causedBy (Caused.substitutedCause candidate replaced) (drawInstruction settle DrawKind.Other (Step.spentWith candidate applied) pid 1)
        pure Nothing
      -- CR 614.10: Island Sanctuary. The drawer decides, off an empty library
      -- too (CR 614.11). The effects are queued, this module being unable to
      -- run them.
      --
      -- With no "may" (Words of Waste) nobody is asked (CR 614.1a / 614.6;
      -- data/scenarios/replacement's cr-614-1a-words-of-waste-*).
      --
      -- Bound for the effects:
      --
      -- - Binding.causingSource: the source of the spell or ability causing the
      --   draw (CR 113.7), Unpredictable Cyclone's "the cycled card".
      -- - Binding.triggerPlayer and Binding.undrawnCard: the would-be drawer
      --   and the card the draw would have taken, if any (Uba Mask).
      -- - Binding.triggerSource: the replacing source
      --   (data/scenarios/pursuit-of-knowledge-*).
      --
      -- CR 614.5: the queued effects carry the rows spent on the draw, so Blood
      -- Scrivener's own two draws are not offered to it
      -- (data/scenarios/blood-scrivener-*).
      DrawRewrite.RunEffects optional effects -> do
        gs <- State.get
        let causedFrom undrawn =
              maybe id (Map.insert Binding.causingSource . Set.singleton . Recipient.ToObject . Cause.source) replaced
                . maybe id (Map.insert Binding.undrawnCard . Set.singleton . Recipient.ToObject) undrawn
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
            -- Only effects naming the card have its drawer settle on one.
            undrawn <- if Set.member Binding.undrawnCard (Replacement.slotsNamed effects) then drawnCard pid settledOn else pure Nothing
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
                                  PendingReplacementEffect.targets = causedFrom undrawn (ReplacementCandidate.slots candidate),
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
    -- CR 121.2a with CR 614.6: Alms Collector. CR 121.6c: a draw effect's
    -- additional action is not performed on these cards, since
    -- Parun.Engine.Resolve binds its slot from what the instruction returns.
    --
    -- CR 121.2c orders the two draws. A row whose controller has left the game
    -- draws nobody the extra card and the instructed player still draws one.
    --
    -- Each is an instruction to draw a card (CR 121.2a), so Quantum Riddler
    -- reaches it unless it already applied (CR 614.5), and a per-draw row
    -- applies to the inner WouldDraw (CR 616.1g).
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
    -- CR 614.1a: a resized instruction is left standing at its new count (CR
    -- 616.2). The seat is the one the event named (CR 701.17a), never the row's
    -- controller. CR 701.17b's "as many as possible" is applied where the cards
    -- are taken, so a doubled mill exceeding the library is not clamped yet.
    --
    -- Eligeth, Crossroads Augur's draw cancels the instruction, leaving no CR
    -- 701.22d event for a scry, and is itself CR 121.2a's instruction, so a
    -- draw replacement still gets its say.
    (ReplacementEffect.InstructionR row, ProposedEvent.WouldPerform {}) -> performRewritten settle candidate event (InstructionR.rewrite row)
    -- CR 705.1 / 614.1a: Krark's Thumb, applied to each coin of the flip (its
    -- ruling), so a second leaves four coins of which one is kept.
    -- `Flip.flipSettled` flips them all before asking which face to keep, the
    -- order the ruling requires.
    --
    -- Pokey, the Scallywagg's swap makes each coin a d20 in this loop rather
    -- than in an event proposed apart, so CR 616.2 offers the roll to Pixie
    -- Guide, CR 614.5 keeps every row already applied off it, and a flip row no
    -- longer applies to it. The Thumb's extra coins become extra dice, of which
    -- one is still kept. One "you may" for the whole event:
    -- docs/decisions/whether-pokeys-swap-is-one-choice-for-the-units-a-replacement-added.md.
    -- `proposeFlips` throws the roll it settles to and reads the face back.
    (ReplacementEffect.InstructionR row, ProposedEvent.WouldThrow throw) -> case InstructionR.rewrite row of
      InstructionRewrite.Scaled scaling -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        pure (Just (ProposedEvent.WouldThrow throw {Throw.units = fmap (Replacement.scale gs candidate scaling) (Throw.units throw)}))
      -- Unreachable: Parun.EffectLintSpec's instructionRowOffends admits
      -- DrawInstead on a scry alone, ReturnSourceInstead on a learn alone,
      -- PutCountersInstead on empowering Jace alone, and PerformFirst and
      -- SetTo on an instruction a WouldPerform carries.
      InstructionRewrite.DrawInstead -> pure (Just event)
      InstructionRewrite.PerformFirst _ -> pure (Just event)
      InstructionRewrite.SetTo _ -> pure (Just event)
      InstructionRewrite.ReturnSourceInstead -> pure (Just event)
      InstructionRewrite.PutCountersInstead _ -> pure (Just event)
      InstructionRewrite.RollD20Instead -> do
        exercised <- Flip.substitutes candidate
        pure . Just $
          if not exercised
            then event
            else ProposedEvent.WouldThrow throw {Throw.kind = ThrowKind.Dice 20, Throw.instead = True}
    -- Unreachable: `applies` admits InstructionR only against an instruction.
    (ReplacementEffect.InstructionR {}, _) -> pure (Just event)
    -- CR 706.1 / 614.1a: Pixie Guide, and Ichor Elixir's "ignore one" of planar
    -- dice. One more die and one more ignore, so a second such row adds a
    -- second of each (CR 616.2, 614.5). Resolve.Effect.throwSettled throws
    -- every die before any is ignored (CR 706.6).
    (ReplacementEffect.DieRollR (DieRollR.MkDieRollR _ rewrite), ProposedEvent.WouldThrow throw) -> case rewrite of
      DieRollRewrite.ExtraIgnoring which -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        let picks = case which of
              IgnoredRoll.Lowest -> []
              IgnoredRoll.OnePlanar -> []
              IgnoredRoll.One -> [Throw.thrower throw]
              IgnoredRoll.OneByController -> [Maybe.fromMaybe (Throw.thrower throw) (ReplacementCandidate.controller candidate)]
        pure
          ( Just
              ( ProposedEvent.WouldThrow
                  throw
                    { Throw.units = Throw.units throw |> 1,
                      Throw.ignored = Throw.ignored throw + (if Foldable.null picks then 1 else 0),
                      Throw.ignoredAtWill = Throw.ignoredAtWill throw <> picks
                    }
              )
          )
      -- Krark's Other Thumb, as Krark's Thumb scales coins above: each die is
      -- its own pair, so the roller picks one of each (throwSettled's units).
      DieRollRewrite.EachTwice -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        pure (Just (ProposedEvent.WouldThrow throw {Throw.units = fmap (2 *) (Throw.units throw)}))
      -- The mirror of InstructionRewrite.RollD20Instead above, for its reason
      -- and under the same decision: a coin for each d20, and Pixie Guide's
      -- ignored die an ignored coin, which Krark's Thumb may then resize.
      -- `proposeDiceRoll` flips it and reads the results back.
      DieRollRewrite.FlipCoinInstead -> do
        exercised <- Flip.substitutes candidate
        pure . Just $
          if not exercised
            then event
            else ProposedEvent.WouldThrow throw {Throw.kind = ThrowKind.Coins, Throw.instead = True}
    -- Unreachable: `applies` admits DieRollR only against WouldThrow.
    (ReplacementEffect.DieRollR {}, _) -> pure (Just event)
    -- The InstructionR arm's rewrites, for a row judging the permanent
    -- (Steamflogger Boss).
    (ReplacementEffect.PerformerR row, ProposedEvent.WouldPerform {}) -> performRewritten settle candidate event (PerformerR.rewrite row)
    -- Unreachable: `applies` admits PerformerR only against a WouldPerform.
    (ReplacementEffect.PerformerR {}, _) -> pure (Just event)
    -- Unreachable: `applies` admits ManaR against no event (Replacement.manaRewrites).
    (ReplacementEffect.ManaR {}, _) -> pure (Just event)
    -- Unreachable likewise (Replacement.replacingBonuses).
    (ReplacementEffect.BonusR _, _) -> pure (Just event)
    -- CR 104.3 / 614.1a: Lich's Mirror. The effects are queued, for
    -- DamageRewrite.RunEffects' reason, and drained before the next state-based
    -- action check (Parun.Types.PendingReplacementEffect).
    (ReplacementEffect.GameLossR (GameLossR.MkGameLossR _ effects), ProposedEvent.WouldLoseGame _) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      -- With no controller nobody performs the effects; the loss is replaced
      -- all the same.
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
                            PendingReplacementEffect.targets = Map.insert Binding.triggerSource (Set.singleton (Recipient.ToObject (ReplacementCandidate.source candidate))) (ReplacementCandidate.slots candidate),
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
    -- CR 701.6a / 614.1a: Guile. The effects are queued with the spell under
    -- Binding.sparedPermanent, for DestructionRewrite.RunEffects' reason, and
    -- run as the countering instruction ends (Resolve.Effect.applyEffectWith's
    -- drain), before the rest of the countering spell resolves (its ruling).
    (ReplacementEffect.CounteringR (CounteringR.MkCounteringR _ effects), ProposedEvent.WouldCounter countering) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      Entry.queueInstead PendingOrigin.Ordinary applied candidate (Countering.countered countering) effects
      pure Nothing
    -- Unreachable: `applies` admits CounteringR only against WouldCounter.
    (ReplacementEffect.CounteringR {}, _) -> pure (Just event)
    (ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR _ _ rewrite), ProposedEvent.WouldPlaneswalk pid _) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      case rewrite of
        -- Susan Foreman: the planeswalk stands for the rows CR 614.5 has not
        -- yet spent.
        PlaneswalkRewrite.ArrangeTopTwo -> do
          Reveal.arrangeTopTwo (ReplacementCandidate.source candidate) pid
          pure (Just event)
        -- Fixed Point in Time: queued, for the GameLossR arm's reason.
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
    -- CR 122.6 / 614.1: Hardened Scales. Every kind the pattern matches, in
    -- this one application (CR 614.5).
    (ReplacementEffect.CounterR counterR, ProposedEvent.WouldPutCounters oid shares) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      let pat = CounterR.matching counterR
          matched = Replacement.matchingShares gs candidate pat (Replacement.matchingCounters pat) shares
      kept <- flippedFor settle candidate oid counterR matched
      pure (Just (ProposedEvent.WouldPutCounters oid (Replacement.replaceShares gs candidate counterR kept shares)))
    -- CR 122.1: the same rewrite against a player. The event survives at a
    -- scaled count of zero, so CR 614.5 still spends this row;
    -- putPlayerCounters declines to write a zero.
    --
    -- CR 614.1a / 101.2: Melira, the Living Cure's "can't get additional poison
    -- counters" is part of the modified event, so the bar is installed as the
    -- row applies: every other placement in the same batch meets it whatever
    -- its order (its ruling; putPlayerCounters' second pass), while this event,
    -- already past the prohibition check, is not stopped by it, so a Vorinclex
    -- applied after it still doubles the one counter
    -- (data/scenarios/melira-the-living-cure-*).
    (ReplacementEffect.CounterR counterR, ProposedEvent.WouldPutPlayerCounters pid shares) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      before <- State.get
      let pat = CounterR.matching counterR
          matched = Replacement.matchingShares before candidate pat (Replacement.matchingPlayerCounters pat) shares
      Monad.when (CounterR.barsAdditional counterR) . Foldable.for_ (foldMap Map.keysSet matched) $ \kind -> State.modify' (Counters.barPlayerCounters candidate pid kind)
      gs <- State.get
      pure (Just (ProposedEvent.WouldPutPlayerCounters pid (Replacement.replaceShares gs candidate counterR matched shares)))
    -- CR 614.16 at the entry level: scaled in the pending map before
    -- flushEnteringCounters places them, which puts this row in the entry's own
    -- CR 616.1 pool.
    --
    -- Map.union is left-biased, so the scaled kinds win and a share the pattern
    -- did not match is left as it was.
    --
    -- One entry is one event (CR 122.6, 614.12), so CR 614.5 spends this row
    -- across every pending kind its pattern matches
    -- (data/scenarios/entry-replacement's "CR 614.5 one entry is one event, so
    -- a multiplier scales both kinds in its one application"). A row applied
    -- before a later entry row has added its kind never sees that kind, and CR
    -- 616.1f offers it no second turn.
    (ReplacementEffect.CounterR counterR, ProposedEvent.WouldEnter oid) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      kept <- flippedFor settle candidate oid counterR (Replacement.matchingEnteringCounters gs candidate (CounterR.matching counterR) oid)
      let scaled = Replacement.scaleShares gs candidate counterR (Replacement.enteringPutter gs oid) kept
      State.modify' $ \gs2 ->
        gs2 {GameState.scratch = (GameState.scratch gs2) {Scratch.enteringCounters = Map.adjust (Map.unionWith Map.union scaled) oid (Scratch.enteringCounters (GameState.scratch gs2))}}
      pure (Just event)
    -- Unreachable: `applies` admits CounterR only against the three counter events
    -- above.
    (ReplacementEffect.CounterR {}, _) -> pure (Just event)
    -- CR 614.16, and CR 614.1a: Queen Allenal of Ruadach appends a lot to the
    -- same event: scaled first, then appended, so a row applied after this one
    -- (CR 616.1) scales the Soldier too, and the creating effect's riders reach
    -- it (her ruling; data/scenarios/shield-counter's Queen Allenal and
    -- Chatterfang scenarios).
    --
    -- An effects-only row scales only the lots an effect makes
    -- (Replacement.reachesLot). A lot this row appends is one, and so is one it
    -- scales, swaps or takes
    -- (turntimber-ranger-wolf-is-doubled-by-anointed-procession-once-mondrak-has-doubled-it,
    -- anointed-procession-doubles-the-cost-wolf-its-controller-s-crafty-cutpurse-takes).
    -- A row scales only the lots its whatToken matches
    -- (data/scenarios/ojer-taq-*).
    --
    -- A substitute swaps each matched lot in the same event, so the riders
    -- still reach it and a later row scales it (Draconic Visitor's ruling;
    -- data/scenarios/draconic-visitor-*). An "or" or a "one of each" is one row
    -- offering several cards: two rows would let CR 614.5 swap the second's
    -- card over a later row's (data/scenarios/jinnie-fay-*,
    -- academy-manufactor-*).
    --
    -- CR 707.2: Mirrormind Crown swaps every matched lot for a copy of the
    -- permanent its Filter names, read in the row's own context as it applies.
    -- Nothing to copy leaves the event standing unasked
    -- (data/scenarios/mirrormind-crown-*).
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
    -- creates under and leaves its creator, who owns what it makes, every token
    -- a later row adds included:
    -- docs/decisions/who-owns-and-controls-a-token-added-to-a-creation-crafty-cutpurse-took.md.
    --
    -- Dockbreacher and The No Mana Bard run their effects once for each token
    -- replaced, QUEUED for DamageRewrite.RunEffects' reason, and the rest of the
    -- creation stands:
    -- docs/decisions/a-token-replaced-by-something-else-is-replaced-one-at-a-time.md.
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
            Just (TokenPlus.RunEffects _ _) -> Nothing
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
            -- Asked only where the row offers two kinds or more.
            kind <- case (decision, plus) of
              (OptionalDecision.Exercises, Just (TokenPlus.Instead (TokenKinds.OneOf kinds)))
                | Foldable.length kinds > 1 -> Game.choose (Prompt.ChooseTokenKind (Decide.deciderFor who asked) who (ReplacementCandidate.source candidate) kinds)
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
          let matched = Replacement.tokenLotReached gs candidate pat controller
              -- Each token of a scaled lot is its own die:
              -- docs/decisions/whether-die-creatures-a-doubled-creation-makes-share-a-die.md.
              scaleLot factor lot
                | matched lot = lot {TokenLot.count = Replacement.scale gs candidate factor (TokenLot.count lot), TokenLot.byEffect = True}
                | otherwise = lot
              scaled = maybe lots (\factor -> fmap (scaleLot factor) lots) scaling
              lotOf card n = TokenLot.MkTokenLot {TokenLot.card = card, TokenLot.copy = Nothing, TokenLot.count = n, TokenLot.byEffect = True, TokenLot.die = Nothing, TokenLot.commander = False}
              -- A substitute is a different token (CR 614.6): the replaced
              -- token, and the die it would have been, never exist.
              swapFor card copy lot
                | matched lot = lot {TokenLot.card = card, TokenLot.copy = copy, TokenLot.byEffect = True, TokenLot.die = Nothing, TokenLot.commander = False}
                | otherwise = lot
              appended = case plus of
                Nothing -> scaled
                -- CR 614.5: one for the event, so a later call of the same
                -- CR 608.2f action, already answered, adds none.
                Just (TokenPlus.One card)
                  | Maybe.isNothing answered -> scaled |> lotOf card 1
                  | otherwise -> scaled
                -- Every matched token the event would create as this row
                -- applies, its own scaling included (Chatterfang;
                -- two-bilbos-make-twice-as-many-treasures-as-foods).
                Just (TokenPlus.ThatMany card) -> scaled |> lotOf card (Foldable.sum (TokenLot.count <$> Seq.filter matched scaled))
                -- An index past the end reads as the first.
                Just (TokenPlus.Instead (TokenKinds.OneOf kinds)) -> fmap (swapFor (Maybe.fromMaybe (NonEmpty.head kinds) (Maybe.listToMaybe (List.genericDrop kind (NonEmpty.toList kinds)))) Nothing) scaled
                Just (TokenPlus.Instead (TokenKinds.EachOf kinds)) -> scaled >>= \lot -> if matched lot then Seq.fromList (fmap (\card -> swapFor card Nothing lot) (NonEmpty.toList kinds)) else Seq.singleton lot
                -- The token's own card is the copied permanent's. No pick, or a
                -- pick with no card behind it, swaps nothing. The swap drops a
                -- replaced copy effect's exceptions:
                -- docs/decisions/whether-a-replaced-copy-effects-exceptions-reach-mirrormind-crowns-copies.md.
                Just (TokenPlus.InsteadCopies _) -> case picked >>= \src -> (,) src <$> Copy.copiedTokenCard src gs of
                  Just (src, card) -> fmap (swapFor card (Just (Copy.copiedToken src gs))) scaled
                  Nothing -> scaled
                Just (TokenPlus.RunEffects _ _) -> Seq.filter ((> 0) . TokenLot.count) kept
              -- How many matched tokens a TokenPlus.RunEffects row replaces, and
              -- the lots it leaves.
              --
              -- Implementation-defined: of matched tokens of several kinds, the
              -- earliest lot's are the first created.
              (replaced, kept) = case plus of
                Just running@(TokenPlus.RunEffects _ _) ->
                  let spend (spared, n) lot
                        | matched lot =
                            let left = min spared (TokenLot.count lot)
                             in ((Natural.minusSaturating spared left, n + Natural.minusSaturating (TokenLot.count lot) left), lot {TokenLot.count = left})
                        | otherwise = ((spared, n), lot)
                      ((_, total), lots') = Traversable.mapAccumL spend (Replacement.sparedTokens gs candidate pat running creator, 0) scaled
                   in (total, lots')
                _ -> (0, scaled)
              took lot = lot {TokenLot.byEffect = True}
              event' =
                if underYourControl
                  then ProposedEvent.WouldCreateTokens creator who (fmap took appended)
                  else ProposedEvent.WouldCreateTokens creator controller appended
          case plus of
            Just (TokenPlus.RunEffects _ effects) -> do
              Foldable.for_ (ReplacementCandidate.controller candidate) $ \performer ->
                let pending =
                      PendingReplacementEffect.MkPendingReplacementEffect
                        { PendingReplacementEffect.effects = effects,
                          PendingReplacementEffect.ifCant = Seq.empty,
                          PendingReplacementEffect.targets =
                            Map.insert Binding.triggerPlayer (Set.singleton (Recipient.ToPlayer creator))
                              . Map.insert Binding.triggerSource (Set.singleton (Recipient.ToObject (ReplacementCandidate.source candidate)))
                              $ ReplacementCandidate.slots candidate,
                          PendingReplacementEffect.controller = performer,
                          PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                          PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                          PendingReplacementEffect.replaced = Scratch.causing (GameState.scratch gs),
                          PendingReplacementEffect.amount = Nothing,
                          PendingReplacementEffect.spent = Step.spentWith candidate applied
                        }
                 in State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.pendingReplacementEffects = StoredEffects.pendingReplacementEffects (GameState.stored g) <> Seq.replicate (Natural.toIntSaturating replaced) pending}})
              pure (if Seq.null appended then Nothing else Just event')
            _ -> pure (Just event')
    -- Unreachable: `applies` admits TokenR only against WouldCreateTokens.
    (ReplacementEffect.TokenR {}, _) -> pure (Just event)
    -- CR 614.1b / 614.10. CR 614.10a: `consume` spends one floating row and
    -- Nothing ends the CR 616.1 loop, so no second skip is spent on the same
    -- step. Engine.runStep raises the phase question exactly once per phase, so
    -- a whole-phase skip gets one chance to apply.
    (ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ PhaseRewrite.Skip), ProposedEvent.WouldBeginPhase _ _) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      pure Nothing
    -- CR 614.10b: Time Vault. The row's controller decides (CR 109.5), not
    -- always the player beginning it (CR 805.8). The effects wait for the next
    -- step to actually begin (StoredEffects.pendingSkipEffects);
    -- pendingReplacementEffects' drains would run them at once.
    --
    -- CR 733.3: a skip whose source has one queued already, at the same turns
    -- to come and floating replacement rows, is a repeated state, every seat
    -- between having skipped too; a lap that spent a row (Meditate) is not. The
    -- player who must break the loop declines unasked; another is still asked.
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
    -- CR 614.1e (CR 702.37b's megamorph), applied while the permanent turns
    -- over (CR 708.11): performTurnFaceUp raises this event there and nowhere
    -- else.
    --
    -- Through putCounters, so a CR 614.1 counter replacement applies. Not the
    -- pending map the EntryR arms write: turning face up is not an entry.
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
      -- CR 303.4k with CR 614.1e: Gift of Doom. performTurnFaceUp raises this
      -- event after it has written the face-up status, so every characteristic
      -- Attach.turnUpHosts reads is the face-up Aura's.
      --
      -- CR 303.4k's "or player" is not offered: a Filter matches a permanent.
      --
      -- The "may" is asked first and separately, since declining and finding no
      -- legal host are different states a transcript must tell apart. Never
      -- elided: declining leaves the Aura unattached for CR 704.5m to bury.
      TurnUpRewrite.MayAttachTo filter_ -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        gs <- State.get
        case Projection.controllerOf oid gs of
          -- Unreachable: the permanent is on the battlefield, so controllerOf
          -- falls back to its owner.
          Nothing -> pure (Just event)
          Just controller -> do
            let hosts = Attach.turnUpHosts controller oid filter_ gs
            -- With no legal host the "may" has no exercisable side.
            Monad.unless (Foldable.null hosts) $ do
              decision <- Game.choose (Prompt.ChooseTurnUpAttachment (Decide.deciderFor controller gs) controller oid)
              Monad.when (decision == OptionalDecision.Exercises) $ do
                chosen <- Attach.chooseHost controller oid hosts
                Foldable.traverse_ (attach oid . Recipient.ToObject) chosen
            pure (Just event)
      -- CR 707.4 / 708.11: Vesuvan Shapeshifter. Nothing enters, so no batch
      -- narrows the offer, and the entry riders (`tapped`, a clause's
      -- `counters`) are not placed: Parun.EffectLintSpec holds that no turn-up
      -- row states them. Applied after the status write, so a copied creature's
      -- own "as this is turned face up" row is collected on the loop's next
      -- pass (CR 616.1f).
      --
      -- CR 607.5: a copy with no duration brings abilities of their own
      -- acquisition; one with a duration is named by its row. A regression
      -- fence: no card in data/cards/ turns face up as a copy with no duration.
      TurnUpRewrite.AsCopy asCopy -> do
        made <- Copy.becomeCopyAs Set.empty candidate asCopy oid
        let acquired g =
              let (ts, g1) = Game.freshTimestamp g
               in g1 {GameState.objects = Map.adjust (\o -> o {Object.acquisition = Acquisition.Copied ts}) oid (GameState.objects g1)}
        Monad.when (Maybe.isJust made && Maybe.isNothing (AsCopy.duration asCopy)) (State.modify' acquired)
        pure (Just event)
      -- CR 208.2b / 708.11: Aquamorph Entity. Applied after the status write,
      -- so the shape is stamped over the face-up copiable values CR 708.8
      -- restored.
      TurnUpRewrite.ChoiceOf options -> do
        Choice.chooseEntryOptionAs candidate options oid
        pure (Just event)
      -- The Good Time Sleuth: stored continuous effects (CR 611.2a), under one
      -- timestamp, before its turned-face-up event is recorded.
      TurnUpRewrite.Becomes becoming -> do
        Replacement.consume (ReplacementCandidate.identity candidate)
        State.modify' (becomeForGood (ReplacementCandidate.source candidate) becoming oid)
        pure (Just event)
    -- Unreachable: `applies` admits TurnUpR only against WouldTurnFaceUp.
    (ReplacementEffect.TurnUpR {}, _) -> pure (Just event)
    -- CR 607.2d, through the entry arms' processes. The copy (CR 707.2c) lands
    -- on the new host; nothing enters, so no batch narrows the offer. The
    -- attachment is already written.
    (ReplacementEffect.AttachR (AttachR.MkAttachR _ rewrite), ProposedEvent.WouldBecomeAttached oid) -> case rewrite of
      AttachRewrite.AsCopy asCopy -> do
        Monad.void (Copy.becomeCopyAs Set.empty candidate asCopy oid)
        pure (Just event)
      AttachRewrite.ChooseQuality quality -> do
        Choice.chooseQualityAs candidate PlayerRelation.You quality oid
        pure (Just event)
    -- Unreachable: `applies` admits AttachR only against WouldBecomeAttached.
    (ReplacementEffect.AttachR {}, _) -> pure (Just event)
    -- CR 701.27i: `transformed` raises this event as the permanent transforms
    -- and nowhere else. Queued, since this module cannot run a card's effects,
    -- and drained before the next instruction reads the board
    -- (Parun.Engine.Resolve.Effect.applyEffectWith) or, off a resolution, right
    -- after the CR 702.145 sweep that turned it, before CR 704.5m looks
    -- (Parun.Engine.Engine). The drain samples CR 701.27f's event again once
    -- the row has run (resampleTransformed).
    (ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.RunEffects effects)), ProposedEvent.WouldTransform oid) -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      gs <- State.get
      -- Nothing is unreachable: the permanent is on the battlefield, so
      -- controllerOf falls back to its owner.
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
    -- Shinryu, Transcendent Rival.
    (ReplacementEffect.TransformR (TransformR.MkTransformR _ (TransformRewrite.ChoosePlayer relation)), ProposedEvent.WouldTransform oid) -> do
      Choice.choosePlayerAs candidate ChoiceOrdinal.First relation False oid
      pure (Just event)
    -- Unreachable: `applies` admits TransformR only against WouldTransform.
    (ReplacementEffect.TransformR {}, _) -> pure (Just event)
    -- Bow to My Command.
    (ReplacementEffect.SetInMotionR relation, ProposedEvent.WouldSetInMotion oid) -> do
      Choice.choosePlayerAs candidate ChoiceOrdinal.First relation False oid
      pure (Just event)
    -- Unreachable: `applies` admits SetInMotionR only against WouldSetInMotion.
    (ReplacementEffect.SetInMotionR {}, _) -> pure (Just event)

-- CR 611.2a: the object becomes this for the rest of the game.
becomeForGood :: ObjectId.ObjectId -> Becoming.Becoming -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
becomeForGood source (Becoming.MkBecoming (SetPowerToughness.MkSetPowerToughness power toughness) colors creatureType) oid gs =
  let (ts, gs1) = Game.freshTimestamp gs
      effectFor modification =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = source,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = Expiry.Type.Never,
            ContinuousEffect.modification = modification,
            ContinuousEffect.textBoxes = Nothing,
            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
          }
      changes =
        [ Modification.CreatureSubtype ChangeMode.Replace creatureType,
          Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace colors,
          Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just (Quantity.Type.Literal power)) (Just (Quantity.Type.Literal toughness)))
        ]
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = fmap effectFor changes <> StoredEffects.continuousEffects (GameState.stored gs1)}}

-- CR 614.1c / 614.12: run the entry loop for an object that has just been
-- materialized on the battlefield, from `origin` (Game.entryOriginOf), the zone
-- it left; Nothing for a token, a conjured card, a meld or a move off the
-- stack.
--
-- The object is in GameState.objects and its zone index before this runs, so CR
-- 614.12's "as it would exist on the battlefield" is an ordinary projection.
-- Nothing observes the interim object: this finishes before the Moved event is
-- recorded.
--
-- Answers Nothing when the object entered, and otherwise why it did not. Each
-- caller unmakes the entry, but for a minted object's redirect or merge, which
-- this performs.
--
-- `diverting` is the zone the battlefield-bound zone-change redirects read the
-- object leaving: the battlefield for a minted object, which leaves none, and
-- the zone its cards were in for a meld.
--
-- `settle` is drawSeries', for the draws a life payment on entry can become (CR
-- 614.11a). It also carries the as-enters effects, what the road notes of the
-- entrant (Settle.entering) and the roll and reflip window of an as-enters flip
-- (Molten Sentry). A door passes Settle.none only where its move cannot become
-- an entry: a state-based action's, a departure's, a mulligan's, ante's and CR
-- 725.1b's exile.
--
-- The live board (`Nothing`), even inside a CR 608.2f batch, but for what an
-- earlier instruction of the same event took off it (Game.withDeparted) or an
-- entry of it did (Game.withEntryDeparted): the pre-batch board does not hold
-- the entering object, whose own replacement effects apply to it (CR 614.12;
-- copy/cr-614-12-a-clone-reanimated-by-a-sweep-collects-its-own-copy-effect-from-the-live-board).
runEntry :: Settle.Settle -> Maybe (ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)) -> Maybe Zone.Zone -> Maybe EntryOrigin.EntryOrigin -> Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game (Maybe EntryRefusal.EntryRefusal)
runEntry door seat diverting origin given oid = do
  Settle.entering door oid
  let settle = door {Settle.entering = \_ -> pure ()}
  batch <- State.gets (Game.entryBatch given oid)
  -- CR 113.6 / 614.12: for the span of this loop, the batch's OTHER members are
  -- materialized but not entered, so Parun.Engine.Projection gathers no
  -- continuous effect from their static abilities. Saved and restored, not
  -- cleared: an entry rewrite can reach another entry (ActOnPermanents'
  -- sacrifice, RunEffects), and the outer batch has to survive that.
  before <- State.gets (Scratch.enteringBeside . GameState.scratch)
  -- CR 614.12: a determination about the subject counts neither its siblings
  -- nor itself (Projection.boardAsEntering), though it still counts in
  -- `origin`, the zone it left.
  beforeSubjects <- State.gets (Scratch.enteringSubjects . GameState.scratch)
  -- CR 110.2a: who puts the subject there (entryPutter), read before any
  -- rewrite (UnderControlOf) hands it to somebody else. Consumed here, so an
  -- entry nested inside this loop is put by its own door's player.
  beforePutters <- State.gets (Scratch.enteringPutters . GameState.scratch)
  putter <- State.gets (\gs -> fmap (\obj -> entryPutter (Scratch.putting (GameState.scratch gs)) (Object.enteredUnder obj) (Object.owner obj)) (Game.lookupObject oid gs))
  State.modify' (Game.beginEntryEvent batch oid)
  State.modify' (Game.amidEntry origin batch oid)
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringPutters = maybe id (Map.insert oid) putter beforePutters, Scratch.putting = Nothing}})
  since <- State.gets (Bookkeeping.nextTimestamp . GameState.bookkeeping)
  -- The entry undone before it happened: pending counters, continuous effects
  -- its rows stored on it, and the "when you do" a copy entry rewrite armed (CR
  -- 614.6 / 707.9g; hallowed-moonlight-stops-a-diverted-copy-s-when-you-do), so
  -- a minted object's caller has nothing left to unwind.
  let abandon :: Game.Type.Game ()
      abandon = do
        Monad.void (Counters.takeEnteringCounters oid)
        State.modify' (Carry.forgetSince since oid)
        State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.delayedTriggers = Seq.filter (\entry -> not (DelayedTrigger.source entry == oid && Trigger.isReflexive entry)) (StoredEffects.delayedTriggers (GameState.stored gs))}})
        State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringBeside = before, Scratch.enteringSubjects = beforeSubjects, Scratch.enteringPutters = beforePutters}})
        State.modify' Game.endEntryEvent
      -- CR 614.17d: read off the permanent as it would exist on the
      -- battlefield, not off the card in its previous zone as
      -- changeZoneWithCause's gate does. Asked before the loop too, since CR
      -- 614.17c lets no other replacement modify an entry that can't happen,
      -- and again after it, since what the loop applied (Clone's copy, CR
      -- 707.5) counts (data/scenarios/entry-restriction's Worms of the Earth
      -- scenarios: the Ashaya one the first ask, the Dryad Arbor ones the
      -- second).
      barred :: Game.Type.Game Bool
      barred = maybe (pure False) (\from -> State.gets (EntryRestriction.prohibited oid from . Game.entryBoard)) diverting
  barredBefore <- barred
  outcome <-
    if barredBefore
      then pure Nothing
      else do
        let scope = LoopScope.MkLoopScope {LoopScope.settle = settle, LoopScope.asOf = Nothing, LoopScope.batch = batch, LoopScope.diverting = diverting, LoopScope.allowances = Map.empty}
        settled <- loop scope (LoopProgress.starting Set.empty) (ProposedEvent.WouldEnter oid)
        pure (fmap (\event -> (event, LoopProgress.shuffling (LoopOutcome.progress settled))) (LoopOutcome.event settled))
  barredAfter <- case outcome of
    Just (ProposedEvent.WouldChangeZone {}, _) -> pure False
    Just _ -> barred
    Nothing -> pure barredBefore
  merging <- State.gets (Map.lookup oid . Scratch.merging . GameState.scratch)
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.merging = Map.delete oid (Scratch.merging (GameState.scratch gs))}})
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
    Nothing | Just host <- merging -> do
      abandon
      Monad.when (diverting == Just Zone.Battlefield) (Merge.stick oid host)
      pure (Just (EntryRefusal.Merged host))
    _ -> do
      -- Inside the span, so the host sweep sees the subject and its siblings as
      -- materialized but not entered.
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
-- only while an arrivingTogether scope is open.
noteOrigin :: ObjectId.ObjectId -> EntryOrigin.EntryOrigin -> Game.Type.Game ()
noteOrigin oid from = do
  scoped <- State.gets (Maybe.isJust . Scratch.arrivals . GameState.scratch)
  Monad.when scoped (State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteredFrom = Map.insert oid from (Scratch.enteredFrom (GameState.scratch gs))}}))

-- The single counter-placement funnel for an object recipient (CR 122.6);
-- Propose.putPlayerCounters is the player's. Answers how many counters actually
-- landed, which "one or more +1/+1 counters" clauses (CR 702.100b, 702.149c)
-- read. It reaches no resolver, so a lore counter goes through
-- putCountersTogether, for the coins flip ahead may flip.
putCounters :: CounterCause.CounterCause -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
putCounters cause oid kind n = fmap (Foldable.sum . Foldable.concatMap Map.elems) (putCountersTogether Settle.none Nothing cause [(oid, Map.singleton kind n)])

-- The funnel itself, over every placement one action makes: each permanent
-- named once, with all the kinds it is given (CR 608.2f). One event per
-- permanent, so each CR 616.1 row gets one opportunity over every kind (CR
-- 614.5). Every loop runs before any counter lands, so none reads a board a
-- simultaneous counter has changed. Answers what landed, per placement
-- (unexpected-fangs-orders-doubling-season-and-vorinclex-once-for-both-kinds,
-- m-benga-does-not-double-a-counter-arriving-with-the-ones-that-animate-atmospheric-greenhouse).
--
-- `totalAtMost` is PutCounters.totalAtMost's limit on the total the settled
-- object may reach, asked after CR 616.1's loop because the loop settles the
-- count it limits, and landing what fits (CR 609.3). A permanent already past
-- the limit takes none and loses none.
--
-- CR 101.2 with CR 122.6: a prohibition (Solemnity) is asked ahead of the loop,
-- since a placement that can't happen admits only a self-replacement (CR
-- 614.17c), and no CounterR is one. What left in the same event still says so
-- (Game.eventBoard;
-- osseous-sticktwister-s-infect-puts-no-counters-on-pariah-s-host-beside-a-sacrificed-solemnity).
--
-- Loyalty on a permanent whose loyalty is its toughness moves that instead,
-- past the loop (LoyaltyMeasure.Toughness).
putCountersTogether :: Settle.Settle -> Maybe Natural.Type.Natural -> CounterCause.CounterCause -> [(ObjectId.ObjectId, Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)] -> Game.Type.Game [Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural]
putCountersTogether settle totalAtMost cause placements =
  -- Every share, one a replacement made its own included (Replacement.replaceShares).
  -- That inclusion is a fence: no card in the pool reads how many counters a
  -- cost put.
  fmap (fmap (Map.unionsWith (+))) (putSharesTogether settle totalAtMost (fmap (fmap (Map.singleton cause)) placements))

-- `putCountersTogether` where several players put counters at once, each share
-- under its own cause: teammates' infect damage (CR 510.2). One event per
-- permanent still, so a replacement applies to it once (CR 614.5,
-- Replacement.scaleShares), and one CountersPut per putter.
putSharesTogether :: Settle.Settle -> Maybe Natural.Type.Natural -> [(ObjectId.ObjectId, Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural))] -> Game.Type.Game [Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)]
putSharesTogether settle totalAtMost placements = do
  resolved <- Traversable.for placements $ \(oid, asked) -> do
    gs <- State.gets Game.eventBoard
    let split = fmap (Map.partitionWithKey (\kind _ -> Counters.loyaltyAsToughness oid kind gs)) asked
        allowed = Map.filter (not . Map.null) (fmap (Map.filterWithKey (\kind _ -> not (CounterRestriction.prohibited CounterAct.Put oid kind gs)) . snd) split)
    settled <- if Map.null allowed then pure Nothing else resolveCounters settle oid allowed
    pure (oid, fmap fst split, settled)
  board <- State.get
  let capped target = maybe id (\total -> Replacement.reshare board (Just . CounterCause.putter) (\kind n -> min n (Natural.minusSaturating total (already target kind)))) totalAtMost
      already target kind = Projection.counterCount kind target board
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

-- CR 122.6a: putCounters with the rule's default putter, the object's
-- controller. The entry roads accumulate through Counters.addEnteringCounters
-- instead, whose flush applies the same default.
putOwnCounters :: ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
putOwnCounters oid kind n = do
  gs <- State.get
  case Projection.controllerOf oid gs of
    Nothing -> pure 0
    Just putter -> putCounters (CounterCause.ByEffect putter) oid kind n

-- CR 122.6: settle a proposed counter placement. Nothing means none are put on.
--
-- A ByRule placement runs the CR 616.1 loop too: Replacement.matchesPutter
-- reads the cause off the event, telling CR 614.16's "if an effect would put"
-- from Vorinclex's "if you would put".
--
-- No entering batch is passed: a counter a permanent enters with (CR 614.1c) is
-- settled in the entry loop, where `notSibling` answers CR 614.12.
resolveCounters :: Settle.Settle -> ObjectId.ObjectId -> Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural) -> Game.Type.Game (Maybe (ObjectId.ObjectId, Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)))
resolveCounters settle oid shares = do
  outcome <- applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPutCounters oid shares)
  pure (outcome >>= Replacement.asCounters)

-- CR 119.3 / 119.4 / 119.5 / 120.4c: settle how much life a player actually
-- loses. The one funnel for every cause, so a row cannot reach one road and
-- miss another. The settled amount may be larger than what came in, and is 0
-- for a cancelled event too (CR 614.6).
--
-- It does not write the life total: every caller owns that write, and the
-- damage one has to fold its answer back into a batch of simultaneous events
-- (CR 510.2).
--
-- Zero proposes nothing, so no row is spent on it.
--
-- CR 119.8's restriction is asked ahead of the proposal. The damage is still
-- dealt and only the life loss does not happen (CR 120.3a;
-- cr-119-8-alice-s-platinum-emperion-takes-the-3-damage-without-the-3-life).
--
-- `settle` is drawSeries', for the draws Lich makes in place of the gain
-- Strong, the Brutish Thespian makes in the loss's place.
resolveLifeLoss :: Settle.Settle -> LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
resolveLifeLoss settle cause pid n = fst <$> resolveLifeLossSpent settle Nothing Set.empty cause pid n

-- A loss made in place of another event by a replacement (CR 614.5): `spent`
-- holds the rows that already had their opportunity. Answers the settled loss
-- with the rows applied to it, `spent` included.
--
-- `asOf` is applyReplacementsIn's: Just the board a damage batch began in, so a
-- row's condition is judged before the event, never on a result of it already
-- written (Parun.Engine.Damage.processDamage). Elsewhere it is the board of the
-- event the loss is part of, where one is open (Caused.asPartOf;
-- rottenmouth-viper-s-life-loss-is-one-event-with-the-sacrifices).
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
          outcome <- applyReplacementsFully settle board Set.empty Map.empty spent (ProposedEvent.WouldLoseLife cause pid n)
          pure (maybe 0 snd (LoopOutcome.event outcome >>= Replacement.asLifeLoss), LoopProgress.applied (LoopOutcome.progress outcome))

-- resolveLifeLossSpent's gain side, for a gain a replacement substitutes: its
-- cause is substitutedCause's. A gain part of a wider event is judged on the
-- board that event began on
-- (osseous-sticktwister-s-lifelink-gains-nothing-beside-a-sacrificed-leyline-of-punishment,
-- osseous-sticktwister-s-lifelink-meets-a-tainted-remedy-sacrificed-beside-it).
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
          settled <- State.get
          -- You Compleat Me's ruling: no life above the maximum is gained. Last,
          -- so no replacement raises a gain past it.
          let total = maybe 0 Player.life (Map.lookup pid (GameState.players settled))
              room = fmap (\most -> Integer.toNaturalSaturating (toInteger most - total)) (PlayerEffect.maximumLifeTotal pid settled)
          pure (maybe id min room (maybe 0 snd (outcome >>= Replacement.asLifeGain)))

-- CR 705.1's flips, one for each of `calls`, made at once by one player, each
-- beside the object or player it is for. The one road every flip in the engine
-- takes, here rather than in Parun.Engine.Coin because CR 614's loop lives
-- here.
--
-- Each flip is its own event for CR 614's loop, and the loop is run for every
-- flip before any coin lands (CR 608.2f). Answers the throws they settled to,
-- which the caller lands together (Parun.Engine.Throwing): the coins as one,
-- and a roll made instead as its own. Each answers, by the flip's place in
-- `calls`, the face the instruction reads and whether an effect states the
-- flipper wins it (CR 705.3), which a flip CR 705.2 leaves winnerless still
-- takes (Edgar, King of Figaro's ruling).
--
-- `calls` holds the face the flipper called, where the instruction is CR
-- 705.2's win/lose kind.
--
-- Where CR 614.6 replaced a flip with a die roll (Pokey), the face is the one
-- that roll is read as, Nothing for a result outside Pokey's 1-20 (its ruling).
-- No coin was flipped, so no CR 705.3 statement applies and no CoinFlipped is
-- recorded. Where Pokey's other ability then flipped a coin for that d20, the
-- coin stands for the d20 and is called.
--
-- `settle` carries the caller's CR 706 road for that roll
-- (Settle.throwRecorded) and its CR 705.1 window over the coins flipped
-- (Settle.reflipWindow), which this module cannot reach. A road with no thrower
-- carries Nothing, and the substitution is then kept out of CR 616.1's offer
-- through Replacement.allocatedOut, a share of 0 in the loop's allowances.
proposeFlips :: Settle.Settle -> PlayerId.PlayerId -> [(Maybe Recipient.Recipient, Maybe CoinFace.CoinFace)] -> [StatedFlip.StatedFlip] -> Game.Type.Game [Game.Type.Game (LandedThrow.LandedThrow [(Natural.Type.Natural, (Maybe CoinFace.CoinFace, Bool))])]
proposeFlips settle pid calls stated = do
  proposals <- Traversable.for (zip [0 ..] calls) $ \(place, (member, called)) -> do
    gs <- State.get
    let proposed = Throw.MkThrow {Throw.thrower = pid, Throw.kind = ThrowKind.Coins, Throw.units = Seq.singleton 1, Throw.ignored = 0, Throw.ignoredAtWill = [], Throw.instead = False}
        kept :: Replacement.Allowances
        kept = case Settle.throwRecorded settle of
          Just _ -> Map.empty
          Nothing ->
            Map.fromList
              (fmap (\c -> (ReplacementCandidate.identity c, (0, 0, 0))) (filter (Replacement.substitutesAction . ReplacementCandidate.effect) (Replacement.applicable (Projection.replacementsAffecting gs) Nothing gs (ProposedEvent.WouldThrow proposed))))
    outcome <- Throwing.throwingFor member (applyReplacementsFully Settle.none Nothing Set.empty kept Set.empty (ProposedEvent.WouldThrow proposed))
    -- A cancelled flip is unreachable (Parun.EffectLintSpec's "no card pairs an
    -- instruction with a rewrite the engine cannot carry out"). A row that
    -- cancelled one would still flip a coin here, against CR 614.6.
    pure (place, (member, Maybe.fromMaybe proposed (LoopOutcome.event outcome >>= Replacement.asThrow), called))
  let rolls = do
        (place, (member, settled, _)) <- proposals
        ThrowKind.Dice _ <- [Throw.kind settled]
        Just thrower <- [Settle.throwRecorded settle]
        pure (place, Throwing.throwingFor member (fmap (Throwing.belonging member) (thrower settled)))
      rolled = Set.fromList (fmap fst rolls)
      -- A roll with no thrower is unreachable, `kept` above being what keeps it
      -- out; were it reached, its units would be flipped as coins.
      flips = filter (\(place, _) -> Set.notMember place rolled) proposals
      -- Exactly one face: every unit a row adds comes with an ignore.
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

-- CR 705's flips of one instruction, whole: each player's number of coins, all
-- flipped at once (CR 608.2f), answering coin by coin whether each hit -- was
-- won, or came up heads, per the reading. The ONE road for the flips an effect
-- or a cost makes, so TriggerCondition.FlipsCoin watches both alike.
--
-- In CR 705.2's order: every CALL comes first and through Game.choose, because
-- it is a choice CR 724 lets a controller usurp; the FACES come after and
-- through Game.ask, because nobody decides how a coin lands.
--
-- CR 705.3's statements are read once per player, before any coin is recorded.
-- A stated WIN ignores the call and the face; a stated FACE is applied inside
-- `Flip.flipSettled`, before the comparison here, so a statement of heads alone
-- still loses this flip against a call of tails.
--
-- Where Pokey, the Scallywagg rolled instead, the instruction sees the face the
-- roll is read as against the call, and no CR 705.1 event is recorded.
--
-- Each player flips a coin for each entry of their list: the object or player
-- the coin is for, or Nothing.
flipTogether :: Settle.Settle -> CoinReading.CoinReading -> [(PlayerId.PlayerId, [Maybe Recipient.Recipient])] -> Game.Type.Game [[Bool]]
flipTogether settle reading flippers = do
  proposals <- Traversable.for (zip [0 :: Int ..] flippers) $ \(seat, (pid, coins)) -> do
    statements <- Coin.statementsFor (Just pid)
    calls <- Traversable.for coins $ \member -> case reading of
      CoinReading.Wins -> fmap ((,) member . Just) (Throwing.throwingFor member (Flip.callCoin pid))
      CoinReading.Heads -> pure (member, Nothing)
    let hit (place, (face, wins)) = case Maybe.listToMaybe (List.genericDrop place calls) >>= snd of
          Just called -> ((seat, place), wins || face == Just called)
          Nothing -> ((seat, place), face == Just CoinFace.Heads)
    throws <- proposeFlips settle pid calls statements
    pure (fmap (fmap (LandedThrow.finishing (pure . fmap hit))) throws)
  -- By flipper and then in the order called, a coin rolled for among them.
  settled <- fmap (Map.fromList . Foldable.concat) (Throwing.together (Foldable.concat proposals))
  pure (fmap (\(seat, _) -> Map.elems (Map.filterWithKey (\(at, _) _ -> at == seat) settled)) (zip [0 ..] flippers))

-- | One coin nobody calls, on its own. With no seat no replacement can apply
-- (CR 614.1a), so the one coin is flipped (CR 705.1) and no event is recorded.
flipOneCoin :: Settle.Settle -> Maybe PlayerId.PlayerId -> [StatedFlip.StatedFlip] -> Game.Type.Game (Maybe CoinFace.CoinFace)
flipOneCoin settle mFlipper stated = case mFlipper of
  Nothing -> do
    face <- Game.ask Prompt.FlipCoin
    pure (Just (Maybe.fromMaybe face (Coin.statedFace stated)))
  Just pid -> do
    settled <- proposeFlips settle pid [(Nothing, Nothing)] stated >>= Throwing.together
    pure (Maybe.listToMaybe (Foldable.concat settled) >>= fst . snd)

-- Flip ahead: the shares a CounterR reaches, less the counters whose coin its
-- controller lost (CR 705.2), where it flips a coin for each
-- (CounterR.perCoin). Each loss makes the chapter the Saga is on trigger again
-- (CR 603.2), none while no chapter has been reached, as when it enters
-- (docs/decisions/what-flip-ahead-does-with-each-lore-counter.md).
flippedFor :: Settle.Settle -> ReplacementCandidate.ReplacementCandidate -> ObjectId.ObjectId -> CounterR.CounterR -> Map.Map share (Map.Map kind Natural.Type.Natural) -> Game.Type.Game (Map.Map share (Map.Map kind Natural.Type.Natural))
flippedFor settle candidate oid counterR shares = case ReplacementCandidate.controller candidate of
  Just pid | CounterR.perCoin counterR -> do
    let flipEach n = do
          flips <- fmap Foldable.concat (flipTogether settle CoinReading.Wins [(pid, List.genericReplicate n Nothing)])
          let (won, lost) = List.partition id flips
          Foldable.for_ lost $ \_ -> State.modify' $ \gs ->
            Foldable.foldl' (flip (Delayed.force pid oid Map.empty)) gs (Saga.currentChapter (Projection.project oid gs) (Saga.loreOn oid gs))
          pure (List.genericLength won)
    traverse (traverse flipEach) shares
  _ -> pure shares

-- CR 614.1a: an InstructionR's or a PerformerR's rewrite of a WouldPerform,
-- spending the row (CR 614.5).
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
    InstructionRewrite.DrawInstead -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      drawCause <- State.gets (Caused.substitutedCause candidate . Scratch.causing . GameState.scratch)
      Caused.causedBy drawCause (drawInstruction settle DrawKind.Other Set.empty pid n)
      pure Nothing
    -- The row's controller (CR 109.5) performs the first instruction once, as
    -- one other rows may replace, then the instruction stands as it was. With
    -- no controller nothing is performed first.
    InstructionRewrite.PerformFirst first -> do
      Replacement.consume (ReplacementCandidate.identity candidate)
      firstCause <- State.gets (Caused.substitutedCause candidate . Scratch.causing . GameState.scratch)
      Foldable.for_ (ReplacementCandidate.controller candidate) (Caused.causedBy firstCause . performOnce settle first)
      pure (Just event)
    -- Unreachable: only a flip, a WouldThrow, takes RollD20Instead
    -- (Parun.EffectLintSpec's "no card pairs an instruction with a rewrite the
    -- engine cannot carry out").
    InstructionRewrite.RollD20Instead -> pure (Just event)
    -- CR 614.1a / 614.6: the "may" is `substitutes`'. The source returns from
    -- the graveyard it functions from (CR 113.6b).
    InstructionRewrite.ReturnSourceInstead -> do
      exercised <- Flip.substitutes candidate
      if exercised
        then do
          Monad.void (changeZoneReturning settle (ReplacementCandidate.source candidate) Zone.Battlefield)
          pure Nothing
        else pure (Just event)
    -- CR 614.1a / 614.6: the "may" is `substitutes`', and "that many" the count
    -- as earlier rows left it (CR 616.2).
    InstructionRewrite.PutCountersInstead row -> do
      exercised <- Flip.substitutes candidate
      if exercised
        then do
          gs <- State.get
          let source = ReplacementCandidate.source candidate
          picked <- Game.chooseAmong (\decider asked -> Prompt.ChooseAmass decider asked source) pid (Replacement.counterRecipients gs candidate row)
          cause <- State.gets (Caused.substitutedCause candidate . Scratch.causing . GameState.scratch)
          Foldable.for_ picked $ \oid ->
            Monad.when (n > 0) . Monad.void . Caused.causedBy cause $
              putCounters (CounterCause.ByEffect pid) oid (CountersInstead.kind row) n
          pure Nothing
        else pure (Just event)
  _ -> pure (Just event)

-- One performance of an instruction by a player (CR 121.2a, 701.22a). Every
-- other instruction performs nothing, and is kept out of card data
-- (Parun.EffectLintSpec's "no card pairs an instruction with a rewrite the
-- engine cannot carry out").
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
  PlayerInstruction.EmpowerJace -> pure ()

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

-- CR 110.2a / 608.2c: who puts an object onto the battlefield: the door's
-- putter whoever controls it (Scratch.putting; Arboria's ruling, 2022-12-08),
-- else the player it enters under, else its owner. runEntry's putter and
-- Moved.putBy must agree, so both read this.
entryPutter :: Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId
entryPutter putting under owner = Maybe.fromMaybe owner (Foldable.asum [putting, under])

-- The single zone-change primitive (CR 400.7). No-op if the id is unknown.
changeZone :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game ()
changeZone settle oid requestedDest = Monad.void (changeZoneReturning settle oid requestedDest)

-- changeZone for one member of a simultaneous batch (CR 608.2f, 704.3). `asOf`
-- is the board the batch began in, or that of the larger event holding it; CR
-- 616.1's candidates are read from it.
--
-- Never for a battlefield-bound batch, which needs the `batch` set CR 614.12a
-- narrows by: changeZoneEnteringIn takes one.
changeZoneInBatch :: Settle.Settle -> GameState.GameState -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game ()
changeZoneInBatch settle asOf oid requestedDest = Monad.void (changeZoneInBatchReturning settle asOf oid requestedDest)

-- changeZoneInBatch, answering the destination incarnations' ids (CR 400.7):
-- empty when the move was cancelled or the id named no object.
changeZoneInBatchReturning :: Settle.Settle -> GameState.GameState -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneInBatchReturning settle asOf oid requestedDest = changeZoneWithCause settle Nothing (Relocation.plain oid requestedDest) {Relocation.asOf = Just asOf}

-- CR 608.2f / 610.3d: move every member under the rules' defaults as one event,
-- answering each member's CR 400.7 ids in order: one `simultaneously` group (CR
-- 603.2c, 603.6a), one board every CR 616.1 loop reads, the other members
-- visible to CR 614.12's entry choices (amongPending), CR 401.4 / 404.3's
-- arrangement, and CR 613.7m's order (Restamp.settle).
--
-- (data/scenarios/simultaneous-moves' Banisher Priest and Palace Jailer boards;
-- data/scenarios/restamp's "orders permanents returning together" pair)
changeZonesTogether :: Settle.Settle -> [(ObjectId.ObjectId, Zone.Zone)] -> Game.Type.Game [Seq.Seq ObjectId.ObjectId]
changeZonesTogether settle = changeZonesPutTogether settle Map.empty

-- changeZonesTogether, `putters` naming who puts a member onto the battlefield
-- where that is not the player it enters under (CR 110.2a).
changeZonesPutTogether :: Settle.Settle -> Map.Map ObjectId.ObjectId PlayerId.PlayerId -> [(ObjectId.ObjectId, Zone.Zone)] -> Game.Type.Game [Seq.Seq ObjectId.ObjectId]
changeZonesPutTogether settle putters batch = (<* Settle.entryEffects settle (const True)) . Record.simultaneously . Record.together $ do
  -- Lich's Mirror's ruling, asked of the whole batch before any of it moves.
  kept <- Entry.contestedKept (fmap fst batch)
  before <- State.get
  let moves = Record.inAskingOrder before (filter ((\x -> Set.notMember x kept) . fst) batch)
      entering = do
        (oid, Zone.Battlefield) <- moves
        pure oid
      -- CR 614.1c / 616.1g: each member's as-enters effects run before the next
      -- member's entry applies. What follows an entry waits until the bracket
      -- has closed (CR 614.12, 616.1), each its own event
      -- (docs/decisions/what-follows-a-replaced-entry-is-its-own-event.md).
      step (sofar, acc) (oid, dest) = do
        State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringPending = Map.delete oid (Scratch.enteringPending (GameState.scratch g))}})
        new <- puttingBy (Map.lookup oid putters) (changeZoneWithCause settle Nothing (Relocation.plain oid dest) {Relocation.asOf = Just before, Relocation.batch = sofar})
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
  Entry.runAlongside settle
  -- CR 613.7m: noted here, ordered as `together` ends.
  Restamp.settle (Bookkeeping.nextTimestamp (GameState.bookkeeping before)) (Foldable.concatMap (Foldable.toList . snd) arrived)
  -- One answer per member of `batch`, a kept one's empty, so a caller can
  -- line them up with what it asked for (MoveDuration.returnDue).
  let byMember = Map.fromList arrived
  pure (fmap (\(oid, _) -> Map.findWithDefault Seq.empty oid byMember) batch)

-- CR 701.17a: mill the top `n` cards of a player's own library, answering the
-- ids that arrived. The one funnel for every mill, a cost's and dredge's
-- included, so an InstructionR row sees them all. `millFromReturningTaken`
-- answers each library id taken beside its arrivals (CR 729.1), none for a
-- cancelled move.
millFrom :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game [ObjectId.ObjectId]
millFrom settle pid n = fmap (Foldable.concatMap (Foldable.toList . snd)) (millFromReturningTaken settle pid n)

millFromReturningTaken :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
millFromReturningTaken settle pid n
  -- CR 701.17a: a count of zero is no instruction, so no event. `applies` leans
  -- on this, having no threshold of its own.
  | n == 0 = pure []
  | otherwise = do
      -- CR 614.1a / 616.1g: the instruction is settled before any card moves.
      outcome <- applyReplacements (ProposedEvent.WouldPerform PlayerInstruction.MillCards Nothing pid n)
      case outcome >>= Replacement.asPerformed PlayerInstruction.MillCards of
        Nothing -> pure []
        Just (miller, settled) -> do
          gs <- State.get
          -- CR 701.17b: `genericTake` clamps, since a resized count can exceed
          -- a library the caller measured against the printed one.
          let cards = List.genericTake settled (Game.cardsIn Zone.Library miller gs)
          -- ONE event (CR 608.2f), whose cards the owner may arrange (CR 404.3).
          moved <- changeZonesTogether settle (fmap (\card -> (card, Zone.Graveyard)) cards)
          -- CR 701.17a: one Milled for the batch, the cards going all at once
          -- (Contaminated Drink's ruling, 2024-03-08), holding even an arrival
          -- a replacement diverted, and none where every move was cancelled.
          -- The one writer: a card put there without the word "mill" was not
          -- milled (The Master, Transcendent's ruling, 2024-03-08).
          let arrived = Foldable.fold moved
          Monad.unless (Seq.null arrived) (State.modify' (Record.recordEvent (GameEvent.Milled (Milled.MkMilled miller arrived))))
          pure (zip cards moved)

-- CR 701.9c / 701.20a: is this object revealed as it leaves -- by a reveal
-- window live on `gs`, by a reveal its own move logged, or by a player effect on
-- `lki`, the board before the event, over a card in a hidden zone?
revealedLeaving :: [PlayerEffect.PrintedRow] -> GameState.GameState -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> Bool
revealedLeaving lkiPrinted gs lki logged oid =
  let revealedHere entry = case LoggedEvent.event entry of
        GameEvent.Revealed r -> Revealed.card r == oid
        _ -> False
   in Foldable.any revealedHere logged || Visibility.revealedNow oid gs == Visibility.Type.Visible || Foldable.any Game.isHiddenZone (Game.zoneOf oid gs) && Shown.revealedByGrant lkiPrinted oid lki

-- changeZone, answering the ids: one per arrival (CR 400.7), so one per
-- component of a melded permanent leaving the battlefield (CR 713.8); empty
-- when it did not move.
changeZoneReturning :: Settle.Settle -> ObjectId.ObjectId -> Zone.Zone -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneReturning settle oid requestedDest = changeZoneWithCause settle Nothing (Relocation.plain oid requestedDest)

-- CR 704.8 / 608.2f: the board `oid`'s move in a batch is judged on: the one
-- the batch began on where it holds the object, else the live one.
batchBoard :: ObjectId.ObjectId -> Maybe GameState.GameState -> GameState.GameState -> GameState.GameState
batchBoard oid asOf gs = case asOf of
  Just before | Maybe.isJust (Game.lookupObject oid before) -> before
  _ -> gs

-- The funnel under every changeZone door: the CR 614.1c entry loop and the
-- Moved event both run before this returns. The CR 701.3a attachment event is
-- read off Relocation.host (data/scenarios/card-trigger's "CR 608.3c whole
-- card: casting Pacifism on the Elemental creates two Saprolings"). `settle` is
-- runEntry's. `seat` is Entry.seatEnteringAura's, and no Relocation field: a
-- function has no Eq or Show.
changeZoneWithCause :: Settle.Settle -> Maybe (ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)) -> Relocation.Relocation -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
changeZoneWithCause settle seat relocation = do
  let Relocation.MkRelocation
        { Relocation.object = oid,
          Relocation.to = requestedDest,
          Relocation.position = requestedPosition,
          Relocation.asOf = asOf,
          Relocation.batch = batch,
          Relocation.host = seed,
          Relocation.tapped = tapped,
          Relocation.tappedIf = tappedIf,
          Relocation.counters = entering,
          Relocation.under = under,
          Relocation.shown = shown,
          Relocation.facing = facing,
          Relocation.flipped = flipped,
          Relocation.exiledFaceDown = concealed,
          Relocation.carrying = carrying,
          Relocation.resolving = resolving,
          Relocation.discarded = discarded,
          Relocation.characteristics = defining
        } = relocation
  yielded <- Set.member oid <$> Entry.contestedKept [oid]
  -- CR 110.2a: the door's putter, read before runEntry consumes it.
  putting <- State.gets (Scratch.putting . GameState.scratch)
  gs <- State.get
  case Game.lookupObject oid gs of
    Nothing -> pure Seq.empty
    -- Lich's Mirror's ruling: the check's own move happens instead.
    Just _ | yielded -> pure Seq.empty
    -- CR 400.11b: a card a search left outside the game is brought in, not
    -- moved.
    --
    -- CR 111.8: a token that has left the battlefield can't change zones.
    -- Reached only within one resolution (CR 704.5d; Flicker of Fate). Asked
    -- before the CR 616.1 loop: a "can't" leaves no event to replace (CR
    -- 101.2). (Parun.ZoneChangeSpec)
    Just obj | Just card <- Map.lookup oid (GameState.outsideFinds gs) -> Outside.bringFound oid card (Object.owner obj) requestedDest requestedPosition
    Just obj | Game.tokenHasLeftTheBattlefield obj -> pure Seq.empty
    -- CR 400.7: put into the zone it is already in, the object does not move:
    -- no Moved event and no new object. Before the CR 616.1 loop, since CR
    -- 400.6 applies replacements only to a move between zones
    -- (data/scenarios/ante's "already in the graveyard" scenario;
    -- data/scenarios/leaves-trigger's "a card moved from a library into a
    -- library").
    Just obj | Entry.alreadyIn oid obj requestedDest gs -> Entry.stayPut oid obj requestedDest requestedPosition Nothing
    -- CR 101.2 / 701.13a: an effect says the spell or ability exiling this
    -- can't cause it. Asked of the requested destination, since a redirect's
    -- exile is the replacement's, and on the batch's board (CR 608.2f), so an
    -- effect leaving in the batch still speaks (the scenarios named for The
    -- Master, Multiplied).
    Just _ | requestedDest == Zone.Exile, Caused.exileProhibited gs (batchBoard oid asOf gs) oid -> pure Seq.empty
    Just obj -> do
      let pid = Object.owner obj
          fromZone = Object.zone obj
          -- CR 704.8: the batch's board, so a permanent is not projected
          -- against one its siblings have left. Live for an id that board does
          -- not hold: destroyIn follows the object its replacement loop settled
          -- on (CR 614.6).
          lki = batchBoard oid asOf gs
          -- CR 608.2h: the object as it exists in the zone it is leaving. The
          -- fallback to `obj` is unreachable: batchBoard answers a board
          -- holding it.
          known = Leave.lastKnownFrom lki oid (Maybe.fromMaybe obj (Game.lookupObject oid lki))
          -- Forced eagerly (Moved's snapshot field is strict), so no thunk
          -- retains the whole pre-move GameState.
          snapshot = LastKnown.characteristics known
          -- CR 613.1b / 109.3: control is not a characteristic, so it cannot
          -- ride `snapshot`. CR 603.3a asks for it.
          lastController = LastKnown.controller known
      -- CR 614.4 / 614.6: the loop reads replacements from the pre-move state.
      -- `obj` and `snapshot` may still be used after it: `gs` and `lki` are
      -- immutable values, so the loop's writes cannot change them. Both ids are
      -- `oid` in the proposed event: nothing has moved yet.
      loggedBefore <- State.gets (Seq.length . (TurnRegisters.events . GameState.turn))
      (resolved, position, progress) <- resolveZoneChange asOf discarded requestedPosition resolving (ZoneChange.MkZoneChange oid oid fromZone requestedDest)
      let exiledBy = LoopProgress.exiledBy progress
          shuffling = LoopProgress.shuffling progress
          splitOff = LoopProgress.split progress
      case resolved of
        -- CR 614.6: no zone change happens. No ReplacementEffect in data/cards
        -- cancels one outright today.
        Nothing -> pure Seq.empty
        -- CR 614.6 / 400.7: a redirect that settles on the zone the object is
        -- already in moves it nowhere (data/scenarios/zone-change's "Progenitus
        -- milled" scenario and its "redirected back into its graveyard" pair).
        Just settled | Entry.alreadyIn oid obj (ZoneChange.to settled) gs -> Entry.stayPut oid obj requestedDest position shuffling
        -- CR 101.2 / 400.4a / 701.40f: an effect says this object can't enter
        -- the battlefield, so it stays where it is, the same object
        -- (data/scenarios/entry-restriction's "CR 101.2 no creature card in a
        -- graveyard can enter the battlefield"). Read off the card in its
        -- previous zone (Grafdigger's Cage's ruling, 2019-07-12). A prohibition
        -- naming permanents is runEntry's (CR 614.17d).
        --
        -- BEFORE mkObj and the CR 614.1c entry loop, so no as-enters ability
        -- fires and a refused manifest stays face up (CR 701.40f,
        -- data/scenarios/entry-restriction's cr-701-40f-the-cage-*). AFTER the
        -- CR 616.1 loop, asked of the SETTLED destination (CR 614.6). A
        -- redirect naming the battlefield is asked only by the entry loop, so
        -- the prohibition beats it (CR 614.17c,
        -- hallowed-moonlight-leaves-a-caged-creature-card-in-the-graveyard).
        --
        -- On the board the batch began on (CR 608.2f, 614.17a): a card entering
        -- beside this one forbids nothing yet, and one changed or gone since
        -- still does
        -- (entry-restriction/cr-614-17a-kunoros-returned-with-a-creature-does-not-stop-it,
        -- cr-614-17a-a-cage-song-of-the-dryads-is-returning-onto-still-stops-a-creature).
        --
        -- CR 608.3e: from the stack, a refused permanent spell goes to its
        -- owner's graveyard, and so does a countered card an effect sends to
        -- the battlefield (CR 701.6a; the counterspell scenario "Desertion
        -- under Worms still counters a Clone copying Dryad Arbor into bob's
        -- graveyard", through EntryRefusal.Prohibited's arm, which answers
        -- alike). Through the funnel again, so a replacement of that graveyard
        -- move applies; one deep, since this guard asks only about the
        -- battlefield.
        Just settled
          | ZoneChange.to settled == Zone.Battlefield && EntryRestriction.prohibited oid fromZone (batchBoard oid asOf gs) ->
              if fromZone == Zone.Stack
                then changeZoneReturning settle oid Zone.Graveyard
                else pure Seq.empty
        Just settled -> do
          let dest = ZoneChange.to settled
              -- CR 709.5d: a Room spends `shown` on an unlocked designation
              -- instead of `face`. Written inside the move, so neither the
              -- entry loop (CR 614.12) nor the CR 709.5h trigger scan sees a
              -- cast half's door shut. Only the battlefield has designations
              -- (CR 709.5c).
              unlocking = dest == Zone.Battlefield && Maybe.isJust halves
              -- CR 709.5b: the halves of its copiable values.
              halves = Game.halvesOf oid gs
              -- CR 709.5c: the designation is a position, so the cast half's
              -- name is placed against the halves the permanent has.
              entryUnlocked = if unlocking then foldMap Set.singleton (shown >>= \n -> Card.halfPositionOf n =<< halves) else Set.empty
              -- CR 110.5's status on arrival. The CR 303.4f gate below must
              -- read it here (CR 708.2a): the projection sees the object face
              -- up in the zone it is leaving.
              entryFacing = if dest == requestedDest then facing else Facing.FaceUp
              -- The face the arriving incarnation shows, which the CR 303.4f
              -- gate below asks about too (CR 712.11a).
              --
              -- Only where the move arrives where it was headed (CR 709.3a): a
              -- redirected cast was never put onto the stack, so CR 709.4
              -- combines its halves (Parun.CastRestrictionSpec's "a cast
              -- redirected off the stack keeps both halves"). Compared with the
              -- requested zone and not with Zone.Stack, since CR 712.10's face
              -- is carried out of the stack
              -- (data/scenarios/modal-double-faced's "casting the back face
              -- puts the artifact onto the battlefield" and battle's
              -- cr-310-12b-*-cast-it-transformed-and-free).
              entryFace = if dest == requestedDest && not unlocking then shown else Nothing
              -- CR 608.3f / 707.10f: a copy of a permanent spell becomes a
              -- token inside the move: CR 704.5e would remove a spell copy from
              -- the battlefield, and the CR 614.1c entry loop and every CR
              -- 603.6a trigger must already see a token entering. Not "created"
              -- (CR 111.13), so no CR 111.2 minted-entry event and no CR 614.16
              -- count replacement reaches it.
              --
              -- The token keeps the copy's snapshot (CR 111.13, 707.9b;
              -- data/scenarios/copy's
              -- cr-707-9b-a-double-major-copy-of-rograkh-*), both faces of a
              -- double-faced spell's (CR 707.10g;
              -- data/scenarios/double-major-copies-a-delver-of-secrets-spell-as-a-token-that-transforms).
              --
              -- A cast copy of a card resolves the same way (CR 608.3f;
              -- data/scenarios/copy's "CR 707.13 Garth One-Eye's cast copy of
              -- Black Lotus ... resolves as a token"), and a land's copy played
              -- from exile is one too, being no card (CR 111.1;
              -- split-into-three-parts-plays-a-copy-of-a-land).
              becomesToken printingId =
                -- CR 111.6: a token is no card.
                (Game.setSource (Source.OfToken printingId) (Object.newIncarnation obj))
                  { Object.bindings = Binding.keptCopy (Game.copyStampOf obj) (Object.bindings obj)
                  }
              -- CR 400.7d / 107.3m: a permanent spell's own resolution. Every
              -- look-back at the cast below is gated on this, not on the
              -- destination alone: an effect can put a countered card onto the
              -- battlefield from the stack (Desertion's ruling, 2004-10-04;
              -- "Desertion takes an evoked Mulldrifter and keeps it").
              resolvedOnto = carrying == CarryOver.Carried && dest == Zone.Battlefield
              -- CR 707.10: a copy of a spell was not cast, so no caster is
              -- stamped either.
              (carriedFrom, carriedPile, carriedBy) = if resolvedOnto then (Object.castFrom obj, Object.castFromPileOf obj, under <* Object.castFrom obj) else (Nothing, Nothing, Nothing)
              arriving = case (Object.source obj, dest) of
                (Source.OfSpellCopy printingId, Zone.Battlefield) -> becomesToken printingId
                (Source.OfCardCopy printingId, Zone.Battlefield) -> becomesToken printingId
                -- CR 400.7a: a copy effect that changed the permanent spell
                -- keeps applying to the permanent, both faces of it (CR
                -- 707.10g; data/scenarios/ertais-meddling's face-down and
                -- Delver of Secrets cases).
                _ | resolvedOnto -> (Object.newIncarnation obj) {Object.bindings = Binding.keptCopy (Binding.copyOf (Object.bindings obj)) (Object.bindings obj)}
                -- CR 707.2 / 603.6a: it enters as the land it was played as, so
                -- its own enters abilities trigger
                -- (richard-garfield-ph-d-plays-a-card-as-a-land-with-a-mana-cost).
                _ | carrying == CarryOver.PlayedAsCopy && dest == Zone.Battlefield -> (Object.newIncarnation obj) {Object.bindings = Binding.copyStamps (Object.bindings obj)}
                _ -> Object.newIncarnation obj
              -- CR 400.7: Object.newIncarnation forgets. Set here is what this
              -- move decides, so no reader sees the object without it.
              mkObj entrySeed ts =
                arriving
                  { Object.zone = dest,
                    Object.timestamp = ts,
                    Object.tapped = tapped,
                    Object.attachedTo = entrySeed,
                    -- CR 109.4: only the stack (CR 405.4) and the battlefield
                    -- (CR 110.2a) give an object a controller.
                    --
                    -- Base state (CR 110.2), not a CR 613.1b effect, which
                    -- decides whether CR 800.4a can end it
                    -- (data/scenarios/departure's cr-800-4a-110-2a-*).
                    --
                    -- Gated on the settled destination (CR 614.6). Unproven: a
                    -- redirect watching the battlefield is asked in the entry
                    -- loop, and one onto it names no controller.
                    Object.enteredUnder = if dest == Zone.Battlefield || dest == Zone.Stack then under else Nothing,
                    -- Nothing for a Room (CR 709.5c): a face beside its
                    -- designations would give Game.resolveFaceFor two answers.
                    Object.face = entryFace,
                    Object.unlockedHalves = entryUnlocked,
                    -- CR 708.3 / 708.4: turned face down as part of the move. A
                    -- redirect leaves it face up (CR 708.9).
                    Object.facing = entryFacing,
                    -- CR 406.3: part of the move, so the card is never face up
                    -- in exile, not even for the Moved event. Both gates are
                    -- regression fences.
                    Object.exiledFaceDown = concealed && dest == requestedDest && dest == Zone.Exile,
                    -- CR 406.3 / 607.2a: the player told to exile it.
                    Object.exiledBy = if dest == requestedDest && dest == Zone.Exile then under else Nothing,
                    -- CR 110.5b: part of the move, for a permanent alone (CR
                    -- 110.5d).
                    Object.flipped = flipped && dest == requestedDest && dest == Zone.Battlefield,
                    -- CR 107.3m: the X announced for the spell. The gate is a
                    -- regression fence.
                    Object.announcedX = if resolvedOnto then Binding.amountOf Binding.variableX (Object.bindings obj) else Nothing,
                    -- CR 400.7d / 702.33d: the costs paid for the spell.
                    Object.paidCosts = if resolvedOnto then Object.paidCosts obj else Map.empty,
                    -- CR 400.7d / 701.59c: a cost record a payment bound rather
                    -- than a keyword declared.
                    Object.bindings =
                      if resolvedOnto
                        then Map.union (Binding.paidCostRecord (Object.bindings obj)) (Object.bindings arriving)
                        else Object.bindings arriving,
                    -- CR 702.103b: a bestowed spell stays so as it resolves.
                    Object.bestowed = Object.bestowed obj && resolvedOnto,
                    -- CR 719.4: a prototyped spell stays one as it resolves.
                    Object.prototyped = Object.prototyped obj && resolvedOnto,
                    -- CR 702.27a: only an instant or a sorcery can carry
                    -- buyback, so no permanent can reference it.
                    Object.boughtBack = False,
                    Object.unannounced = False,
                    Object.spliced = Seq.empty,
                    -- CR 400.7d / 702.150a: Phyrexian symbols paid with life
                    -- (CR 601.2b).
                    Object.phyrexianLifePaid = if resolvedOnto then Object.phyrexianLifePaid obj else 0,
                    -- CR 400.7d / 107.4h: the mana spent to cast it.
                    Object.manaSpent = if resolvedOnto then Object.manaSpent obj else Mana.MkMana [],
                    -- CR 400.7d: which keyword's cost was paid (CR 702.74a,
                    -- 702.138b).
                    Object.castUsing = if resolvedOnto then Object.castUsing obj else Nothing,
                    Object.castInstance = if resolvedOnto then Object.castInstance obj else Nothing,
                    -- CR 400.7d: the zone the spell was cast from and who cast
                    -- it (`under`, CR 110.2b). A controller who isn't the
                    -- caster is the filter's to answer (Holder.Caster).
                    Object.castFrom = carriedFrom,
                    Object.castFromPileOf = carriedPile,
                    Object.castBy = carriedBy,
                    -- CR 305.1: who played it as a land (`under`, CR 110.2).
                    Object.landPlayedBy = if Foldable.elem carrying [CarryOver.Played, CarryOver.PlayedAsCopy] && dest == Zone.Battlefield then under else Nothing,
                    -- CR 400.7d: the choices a permanent spell's costs made (CR
                    -- 702.174b, CostComponent.ChooseQuality), and those its
                    -- cast was handed (OfferCast.handingChoices). An entry
                    -- rewrite's choice (CR 614.1c) is written after this.
                    Object.chosen = if resolvedOnto then Object.chosen obj else Object.chosen arriving,
                    -- CR 123.5 / 400.7m: stickers stay on an object moving to
                    -- a public zone and apply to the new object; a hidden zone
                    -- drops them. Restamped after placeObject (CR 613.7k).
                    Object.stickers = if Game.isHiddenZone dest then Seq.empty else Object.stickers obj
                  }
              -- CR 604.2's override, handed over as the permanent leaves. Gated
              -- so any other zone change pays nothing for the read.
              handover = if fromZone == Zone.Battlefield then Leave.lingeringHandover oid lastController gs else []
          -- CR 303.4f: an Aura entering other than by resolving as an Aura
          -- spell, its effect naming no host (`seed` is Nothing). Gated on the
          -- SETTLED destination, so a CR 616.1 redirect raises no prompt.
          --
          -- Asked of the pre-move board, a batch's before any member moved (CR
          -- 608.2f), so an Aura that arrived beside this one neither admits a
          -- host nor refuses one
          -- (aura/cr-303-4f-daybreak-coronet-returned-with-rancor-has-nothing-to-enchant).
          -- The Aura is judged as the permanent it will be: `chooser`'s (CR
          -- 109.5, 702.16k; Parun.AuraSpec's Crime // Punishment cases), and
          -- showing `entryFace` (CR 712.11a), so the gate, the offer and the
          -- tag all read `showing`. The two Journey to Eternity scenarios prove
          -- the gate; the offer and the tag are a regression fence.
          --
          -- MINUS `batch` (CR 608.2f): a would-be host arriving beside this
          -- Aura is not on the battlefield yet (Daybreak Coronet's ruling,
          -- 2018-12-07; Parun.AuraSpec's Replenish case). Nor a card the batch
          -- moves, which the board it began on still holds (Attach.hostStands).
          --
          -- Filter.CanHostSubject alone: the effect describes no host. A player
          -- is offered too (CR 702.5d; data/scenarios/aura's "CR 303.4f a
          -- returned Curse's controller chooses the player it enchants").
          --
          -- The projection's subtypes (CR 205.3), not the printed type line. An
          -- Aura made by CR 611.2e's entry rider is not one on this board, so
          -- seatEnteringAura seats it.
          --
          -- `entryFacing` and not the projection, which sees a manifested Aura
          -- card still face up in the zone it is leaving (CR 708.2a;
          -- data/scenarios/aura's "CR 701.40a a manifested Aura card is not an
          -- Aura, so nobody chooses a host").
          --
          -- Answering Nothing is CR 303.4g: the Aura stays where it is, the
          -- same object. An effect naming the host itself, and a token with
          -- none, are createTokens' (CR 303.4g, 303.4i).
          --
          -- `defining` effects apply as it enters (CR 611.2e) and can make it
          -- no Aura (Takklemaggot), so seatEnteringAura asks after placement
          -- instead.
          --
          -- CR 303.4g's stack branch never reaches this gate: a cast Aura spell
          -- has a seed (CR 303.4a), and a permanent spell that becomes an Aura
          -- as it enters (CR 707.5) is asked by seatEnteringAura, after the
          -- copy choice (CR 614.12a).
          let showing = Attach.showingFace entryFace oid (batchBoard oid asOf gs)
          settledSeed <-
            if dest == Zone.Battlefield && entryFacing == Facing.FaceUp && Maybe.isNothing seed && Seq.null defining && Set.member (Subtype.Listed ListedSubtype.Aura) (Projection.subtypesOf oid showing)
              then do
                -- CR 303.4f's "that player" is CR 110.2a's entry controller.
                let chooser = Maybe.fromMaybe pid under
                    -- A bare source context: CanHostSubject, the whole filter
                    -- here, names no resolution's slots.
                    hosts = filter (Attach.hostStands batch gs) (Attach.entryHostsFor chooser oid showing)
                chosen <- Attach.chooseEntryHost chooser oid hosts
                -- The tag the Aura's own enchant slot produced, never a
                -- hand-built ToObject: Sba.stillLegalEnchant compares the
                -- (pool, tag) pair, so CR 704.5m would bury the Aura.
                -- attachmentFor answering Nothing is unreachable: entryHostsFor
                -- admits every candidate through that same function.
                pure (fmap Just (chosen >>= \h -> Attach.entryAttachmentFor chooser oid h showing))
              else pure (Just seed)
          case settledSeed of
            Nothing -> pure Seq.empty
            Just entrySeed -> do
              -- CR 708.9: after CR 616.1 has settled a move that will happen,
              -- and before CR 400.7 retires the id `reveal` needs
              -- (Parun.FaceDownSpec's Synthetic Unmasking Witness group, and
              -- its "CR 708.9 a countered face-down spell is revealed"). A
              -- face-down component of a merged permanent is componentReveals'.
              Monad.when (fromZone == Zone.Battlefield && dest /= Zone.Battlefield && Facing.isFaceDown (Object.facing obj)) $
                Reveal.reveal RevealCause.LeavingFaceDown pid oid
              Monad.when (fromZone == Zone.Battlefield && dest /= Zone.Battlefield) $
                State.modify' (\g -> Foldable.foldl' (flip Record.recordEvent) g (Reveal.componentReveals g oid))
              Monad.when (fromZone == Zone.Stack && dest /= Zone.Battlefield && Facing.isFaceDown (Object.facing obj)) $
                Reveal.reveal RevealCause.FaceDownSpell pid oid
              -- One cast face up was turned up already (Cast.turnedUpForPlay).
              Monad.when (Commander.isSecret oid gs) $
                Reveal.reveal RevealCause.Ordinary pid oid
              -- CR 601.2i: a spell that becomes no permanent as it resolves keeps
              -- the board it was cast on only for its own text.
              Monad.when (fromZone == Zone.Stack && not resolvedOnto) $
                State.modify' (Carry.forgetCastBoard fst oid)
              -- CR 603.10a / 701.9c: seen by every player on `lki`, or revealed
              -- as it leaves. Asked of every origin, since a public zone can
              -- hold a face-down card (CR 400.2).
              --
              -- Sight off `lki`: on the live board a card that became the top
              -- of its library partway through the batch would read as shown
              -- (CR 603.10, 401.5; Parun.LeavesTriggerSpec's "became the top
              -- card partway through the batch"). The windows off the live
              -- board: a batch board predates the reveal a search makes just
              -- before its move, though no board observes that half yet.
              -- Forced, so the log entry holds no thunk over the pre-move
              -- board.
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
                          -- combat if it leaves the battlefield". In the same
                          -- write that deletes the object, so nothing can
                          -- observe the one without the other (CR 704.5x,
                          -- 509.3e). Game.ceaseCombat and not
                          -- Game.removeFromCombat, for CR 509.1g's sake.
                            { TurnRegisters.combat = if fromZone == Zone.Battlefield then TurnRegisters.combat (GameState.turn (Game.ceaseCombat oid g1)) else TurnRegisters.combat (GameState.turn g1)
                            },
                        -- In the write that removes the permanent, so nothing
                        -- can observe it gone and its effect not yet handed
                        -- over.
                        GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = handover <> StoredEffects.continuousEffects (GameState.stored g1)},
                        GameState.snapshots =
                          (GameState.snapshots g1)
                            { -- CR 608.2h: the object ceases here, so its
                              -- information is filed, under the id an ability
                              -- on the stack still carries as its source (CR
                              -- 113.7).
                              --
                              -- Read off `lki`: in a batch an Equipment with a
                              -- lower id moves before its host, and the live
                              -- board has already forgotten it
                              -- (Parun.LeavesTriggerSpec's "the Equipment dying
                              -- in the same batch, ahead of its host").
                              Snapshots.lastKnown = Map.insert oid known (Snapshots.lastKnown (GameState.snapshots g1)),
                              -- CR 608.2h's record for a stack object, whole:
                              -- CR 707.10 copies the decisions, which are not
                              -- characteristics (CR 109.3), so `lastKnown`
                              -- cannot keep them.
                              --
                              -- The copiable snapshot is stamped now, `obj`
                              -- being about to cease (CR 707.2), a double-faced
                              -- spell's other face's beside it (CR 707.10g).
                              --
                              -- insertWith keeps the older entry: an arming
                              -- effect files its own reading first (CR
                              -- 702.50a).
                              Snapshots.stackArchive =
                                if fromZone == Zone.Stack
                                  then let copied = Copy.liveCopiedToken oid gs in Map.insertWith (\_ old -> old) oid (obj {Object.bindings = Binding.setTurnedCopy (TokenCopy.turned copied) (Binding.setCopy (TokenCopy.values copied) (Object.bindings obj))}) (Snapshots.stackArchive (GameState.snapshots g1))
                                  else Snapshots.stackArchive (GameState.snapshots g1)
                            }
                      }
              -- CR 702.158b: before anything the same resolution does next,
              -- returning the sculptor included.
              Monad.when (fromZone == Zone.Battlefield) (State.modify' SpaceSculptor.lapse)
              -- CR 713.8 / 731.3: a melded or merged permanent leaving the
              -- battlefield is one departure and one CR 400.7 arrival per
              -- component. The destination conjunct keeps everything below that
              -- reads an entry to one arrival; the origin conjunct is there
              -- because no type confines Source.OfMeld to the battlefield.
              --
              -- Each component goes through the same `mkObj`; only its source
              -- and what it kept as a component differ
              -- (Game.representComponent). A token component arrives as a
              -- token, for CR 111.7 to remove. CR 713.8d: the CR 616.1 loop ran
              -- once, against the whole permanent.
              let components = if fromZone /= Zone.Battlefield || dest == Zone.Battlefield then Seq.empty else Game.componentsOf (Object.source obj)
                  -- CR 903.9c / 731.3e: the cards sent to a zone of their own,
                  -- each announcing its arrival below. `splitOff` is empty on
                  -- every other move, and the event's own `to` still names the
                  -- zone the move was headed for.
                  --
                  -- Never a token (CR 111.6). Commander.commanderCardsOf reads
                  -- the same Game.componentIsToken, so the two agree about
                  -- which component the designation can sit on.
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
                  -- stickers. keepingCounters last, over the zone THIS arrival
                  -- goes to.
                  asComponent keeps zone mComponent ts =
                    Carry.keepingCounters lki oid obj $
                      ( case mComponent of
                          Nothing -> mkObj entrySeed ts
                          Just component -> (Game.representComponent component (mkObj entrySeed ts)) {Object.stickers = if keeps then Object.stickers obj else Seq.empty}
                      )
                        { Object.zone = zone
                        }
              -- CR 713.8a: before the first placeObject, the arrangement being
              -- the order the cards are put down in. Over the components that
              -- actually reach `dest` (CR 903.9b).
              arranged <- Carry.arrangeComponents pid dest destComponents
              -- CR 731.3a again, for each zone the split sends cards to.
              splitArranged <-
                fmap (Seq.fromList . Foldable.concat) . Traversable.for (Map.toList splitGroups) $ \((zone, at), group) ->
                  fmap (fmap (\component -> (zone, at, component)) . Foldable.toList) (Carry.arrangeComponents pid zone group)
              let (leading, trailing) = case Seq.viewl arranged of
                    Seq.EmptyL -> (Nothing, Seq.empty)
                    c :< cs -> (Just c, cs)
              -- CR 123.5c: the owner chooses, among the components reaching a
              -- public zone, the one that keeps the stickers. Before placement,
              -- so CR 613.7k's restamp follows that object's own stamp.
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
              newId <- Mint.placeObject (maybe pid (Game.ownerOfComponent pid) leading) (asComponent (keeper == Just (Left 0)) dest leading) dest position
              -- CR 613.7k.
              State.modify' (Game.restampStickers newId)
              trailingIds0 <-
                Traversable.for
                  (Seq.zip (Seq.fromList [1 .. Seq.length trailing]) trailing)
                  ( \(index, component) -> do
                      trailingId <- Mint.placeObject (Game.ownerOfComponent pid component) (asComponent (keeper == Just (Left index)) dest (Just component)) dest position
                      -- CR 613.7k.
                      State.modify' (Game.restampStickers trailingId)
                      pure trailingId
                  )
              -- CR 713.8b / 731.3b: asked after the placements, which minted
              -- the stamps Restamp.reassign permutes, and before anything reads
              -- them.
              --
              -- The exiler: the controller of the replacement that sent the
              -- permanent here (CR 614.1), else `under`, the resolving
              -- controller, else the departing permanent's controller, who pays
              -- every cost that exiles a permanent. data/scenarios/meld's
              -- cr-713-8b-*-duplicant-copies pair proves the second; the first
              -- and third are regression fences. Cards only: a token component
              -- (CR 731.2d) ceases by CR 111.7.
              Monad.when (dest == Zone.Exile) $ do
                placed <- State.get
                let exiler = Maybe.fromMaybe lastController (Foldable.asum [exiledBy >>= \replacer -> Projection.controllerOf replacer placed, under])
                    cards = do
                      (arrival, Just component) <- zip (newId : Foldable.toList trailingIds0) (leading : fmap Just (Foldable.toList trailing))
                      Monad.guard (not (Game.componentIsToken component))
                      pure arrival
                Restamp.orderFor exiler start cards
              -- CR 400.1: the command zone is shared, so `pid` decides nothing
              -- about where the card lands.
              splitIds <-
                Traversable.for
                  (Seq.zip (Seq.fromList [0 .. Seq.length splitArranged - 1]) splitArranged)
                  ( \(index, (zone, at, component)) -> do
                      splitId <- Mint.placeObject (Game.ownerOfComponent pid component) (asComponent (keeper == Just (Right index)) zone (Just component)) zone at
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
                Monad.when (zone == Zone.Library && Maybe.isNothing shuffling) (State.modify' (Record.noteArrivals (ArrivalEnd.IntoLibrary at) (Seq.fromList into)))
                Monad.when (zone == Zone.Graveyard) (State.modify' (Record.noteArrivals ArrivalEnd.OntoGraveyard (Seq.fromList into)))
              let trailingIds = trailingIds0 <> fmap (\(_, _, splitId) -> splitId) splitIds
              -- `newId` heads the answer: the first card the arrangement named.
              let arrivals = newId <| trailingIds
              -- CR 400.7a: before the entry loop below, which decides a row
              -- against the effects that already exist (CR 614.12), so a text
              -- change made to the spell must name the new incarnation first
              -- (data/scenarios/shield-counter's "CR 614.12 the hacked spell's
              -- own entry row counts the swapped land type"). Gated on the
              -- settled destination: a permanent spell a CR 614.6 redirect sent
              -- elsewhere becomes no permanent (CR 400.7a, 400.7c).
              Monad.when (dest == Zone.Battlefield) (Carry.carryOver carrying oid newId)
              -- Alchemy's "perpetually", an exception to CR 400.7 that no rule
              -- of the CR states. Ungated: it follows the object through every
              -- zone change. `arrivals` and not `newId`: a melded permanent
              -- became both cards (CR 713.8c).
              Carry.perpetuate oid arrivals
              Carry.keepEnchanted oid arrivals
              -- CR 122.1 / 614.1a: the redirect's counters. After placeObject,
              -- which mints the object they go on, and before the Moved event,
              -- so nothing sees the card without them.
              Foldable.for_ (LoopProgress.arriving progress) $ \(cause, kind, n) ->
                Foldable.for_ (newId <| trailingIds0) $ \arrival ->
                  putCounters cause arrival kind n
              -- CR 701.24a: the redirect's shuffle, around the cards this scope
              -- already put at an end of that library (CR 701.24g). After
              -- placeObject and before the Moved event, so nothing outside the
              -- move sees an unshuffled library.
              --
              -- Ungated on the settled destination: the library is shuffled
              -- even when the object is not in it (CR 701.24c, 701.24d;
              -- data/scenarios/commander's
              -- cr-701-24c-darksteel-colossus-put-into-the-command-zone-still-has-its-library-shuffled).
              Foldable.for_ shuffling (\cause -> Caused.causedBy cause (Foldable.traverse_ Library.shuffleAroundArrivals (ListUtils.nubOrd (pid : fmap (Game.ownerOfComponent pid) (Foldable.toList destComponents)))))
              -- CR 401.4: a redirect into a library at a stated end, for the
              -- owner to arrange. A move headed for a library had its order
              -- settled by its instruction
              -- (Parun.Engine.Resolve.Common.settleArrivals), and a shuffle
              -- leaves no position to arrange. CR 404.3: every move into a
              -- graveyard.
              Monad.when (dest == Zone.Library && requestedDest /= Zone.Library && Maybe.isNothing shuffling) $
                State.modify' (Record.noteArrivals (ArrivalEnd.IntoLibrary position) (newId <| trailingIds0))
              Monad.when (dest == Zone.Graveyard) $
                State.modify' (Record.noteArrivals ArrivalEnd.OntoGraveyard (newId <| trailingIds0))
              -- CR 614.1c-d: nested as a call inside this event (CR 616.1g).
              -- `batch` is the same-batch siblings (CR 614.12a). The refusal
              -- comes beside the graveyard incarnation one from the stack
              -- leaves (CR 608.3e, 303.4g): a countered card is still countered
              -- when its entry is refused here.
              refusal <-
                if dest /= Zone.Battlefield
                  then pure Nothing
                  else do
                    -- CR 611.2e: stored before the CR 614.1c entry loop, the
                    -- counters and the Moved event, each later than the
                    -- permanent's own timestamp (CR 613.7n). An Aura they make
                    -- is seated by seatEnteringAura (CR 303.4f, 303.4g), and a
                    -- refusal rolls them back with the move (the Bronzehide
                    -- Lion scenarios under data/scenarios/aura).
                    State.modify' (\g -> Foldable.foldl' (Entry.storeEntryEffect newId) g defining)
                    -- CR 122.6a: into the pending map before the entry loop, so
                    -- the loop's own CR 616.1 pool can scale them, and before
                    -- the Moved event, so nothing outside the entry can see the
                    -- permanent without them.
                    withheld <- Counters.placeRiderCounters newId entering
                    -- CR 400.7d: for the span of the loop, the permanent names
                    -- the spell it is becoming, which the Moved event does only
                    -- once it has entered. Restored rather than cleared.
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
                      -- CR 614.1a: EntryRewrite.PayToEnter's and
                      -- EntryRewrite.ExileFromGraveyard's refusal unmakes the
                      -- entry. A card already in the graveyard stays there.
                      Just EntryRefusal.Unpaid -> do
                        Game.rollBackTo unentered
                        State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.refusedEntries = fmap (Set.insert oid) (Scratch.refusedEntries (GameState.scratch g))}})
                        if fromZone == Zone.Graveyard then pure Seq.empty else changeZoneReturning settle oid Zone.Graveyard
                      -- CR 303.4g: an Aura with nothing to enchant (the stack
                      -- branch: Parun.CopySpec's Betrayal pair). No test drives
                      -- another origin.
                      Just EntryRefusal.Unhosted -> do
                        Game.rollBackTo unentered
                        if fromZone == Zone.Stack then changeZoneReturning settle oid Zone.Graveyard else pure Seq.empty
                      -- CR 614.17d / 608.3e / 400.4a: the EntryRestriction
                      -- branch's answer, for a permanent that can't enter as it
                      -- would exist.
                      Just EntryRefusal.Prohibited -> do
                        Game.rollBackTo unentered
                        if fromZone == Zone.Stack then changeZoneReturning settle oid Zone.Graveyard else pure Seq.empty
                      -- CR 731.2b: it joins the permanent from where it was.
                      Just (EntryRefusal.Merged host) -> do
                        Game.rollBackTo unentered
                        Seq.empty <$ Merge.stick oid host
                      -- CR 614.6 / 614.12: a battlefield-bound redirect, asked
                      -- inside the entry loop, so the entry is unmade for the
                      -- card alone (unenter) and the modified move happens from
                      -- where it was
                      -- (hallowed-moonlight-exiles-a-card-that-enters-as-a-copy-of-a-creature).
                      -- The redirect's shuffle follows that move (CR 701.24a,
                      -- dont-blink-shuffles-the-library-a-blinked-creature-goes-into).
                      Just (EntryRefusal.Diverted zone end shuffles) -> do
                        State.modify' (Carry.unenter unentered oid newId)
                        landed <- changeZoneWithCause settle Nothing (Relocation.plain oid zone) {Relocation.position = end, Relocation.asOf = asOf, Relocation.batch = batch, Relocation.resolving = resolving, Relocation.discarded = discarded}
                        Foldable.for_ shuffles (\cause -> Caused.causedBy cause (Library.shuffleForEntry pid))
                        pure landed
                    -- CR 614.6 / 608.2f: a card an entry sent elsewhere was where
                    -- it was until then. One that stayed put is no new object.
                    Foldable.for_ (Game.entryOriginOf oid unentered) $ \from ->
                      Foldable.for_ (Seq.filter (/= oid) fallen) (\landed -> noteOrigin landed from)
                    pure (fmap (\r -> (r, if fromZone == Zone.Stack || Mint.isDiverted r then fallen else Seq.empty)) refusal)
              -- Not whether `newId` still names an object: the graveyard move
              -- above re-mints from the rolled-back counter, so its card can
              -- carry that same id.
              let refused = Maybe.isJust refusal
              -- CR 701.27j: from any zone but the stack, CR 304.4 / 307.4 leave
              -- the card where it was. Asked after the entry loop, whose
              -- EntersTransformed rewrite (CR 616.1d) decides the face; nothing
              -- has observed the permanent yet, so the entry is unmade back to
              -- `unentered`. The move runs CR 616.1 again, so a graveyard
              -- replacement would apply to it, which no case proves (the rest:
              -- Parun.DaytimeSpec's Dusklit Conjurer cases).
              instantFace <- State.gets (Entry.showsInstantBackFace newId)
              if refused || (dest == Zone.Battlefield && instantFace)
                then
                  if refused
                    then pure (foldMap snd refusal)
                    else do
                      Game.rollBackTo unentered
                      if fromZone == Zone.Stack then changeZoneReturning settle oid Zone.Graveyard else pure Seq.empty
                else do
                  -- CR 709.5h: a designation given while entering triggers too.
                  -- Recorded rather than routed through unlockHalves, which
                  -- would find the door already open and record nothing.
                  --
                  -- Before the Moved event, though nothing observable rides on
                  -- that order (CR 603.3b). CR 709.5i's flag is always False on
                  -- this route: an entry gives at most one designation (CR
                  -- 709.5d). The actor is the entry controller (CR 110.2a),
                  -- whom a Room's own "when you unlock this door" reads as
                  -- "you" (CR 109.5).
                  Foldable.for_ (if unlocking then Maybe.maybeToList shown else []) $ \half ->
                    State.modify' (Record.recordEvent (GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked newId (Maybe.fromMaybe pid under) half (Status.fullyUnlockedAfter entryUnlocked halves))))
                  -- CR 608.3c / 303.4f: a permanent that arrives attached
                  -- became attached, with no CR 701.3 move for `attach` to
                  -- record. Gated on the settled destination: a seed rides
                  -- along on every move. Read off the entered object and not
                  -- `entrySeed`: the EntryRewrite.EntersAttachedTo arm writes
                  -- Object.attachedTo during the CR 616.1 loop.
                  Monad.when (dest == Zone.Battlefield) (arrivedAttached newId)
                  -- CR 607.2b: linked to the object whose replacement effect
                  -- exiled it. Before the Moved event, so nothing can read the
                  -- arrival with the link missing. Resolve.recordExiledWith's
                  -- diff runs afterwards, and its insertWith keeps this entry.
                  -- Every arrival is linked, not just the first (CR 713.8c).
                  Foldable.for_ (if dest == Zone.Exile then exiledBy else Nothing) $ \linked ->
                    Foldable.for_ arrivals $ \arrival ->
                      State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.exiledWith = Map.insert arrival ExileLink.MkExileLink {ExileLink.source = linked, ExileLink.ability = Nothing, ExileLink.acquisition = Game.acquisitionOf linked g, ExileLink.chosen = False, ExileLink.controller = Projection.controllerWithLastKnown linked g, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty} (Links.exiledWith (GameState.links g))}})
                  -- CR 603.2g: the resolved event, recorded last, so the entry
                  -- loop's choices are locked in before any trigger or SBA can
                  -- observe the object. It carries the id in `fromZone` too,
                  -- the key `lastKnown` is filed under (CR 603.10a).
                  --
                  -- One Moved event for the whole move (CR 713.8): `newId` is
                  -- the first arrival and the CardArrived events below announce
                  -- the rest. So an effect counting objects folds the Moved
                  -- events, and one counting cards folds both (CR 713.8e;
                  -- data/scenarios/meld/'s CR 713.8e cases).
                  -- Moved.otherArrivals is for CR 400.7e's `became` slot (CR
                  -- 713.8c).
                  --
                  -- CR 701.3d: read off `obj`, the pre-move object, and ahead
                  -- of the Moved event, the unattachment being part of the
                  -- leaving.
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
                  -- CR 731.3 / 713.8: the Moved and every CardArrived below are
                  -- ONE event (CR 603.2c; the scenarios under
                  -- data/scenarios/mutate named for a mutated Nyx Weaver).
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
                        -- CR 608.2n's move, where `resolving`, and CR 608.3's
                        -- onto the battlefield, where Carried.
                        Moved.duringResolution = resolving || (carrying == CarryOver.Carried && dest == Zone.Battlefield),
                        Moved.sightLeaving = sightLeaving,
                        Moved.seenArriving = seenArriving,
                        Moved.causedBy = causer,
                        -- CR 701.8a / 701.21a / 701.25a / 614.6: wherever a replacement
                        -- sends it (Rest in Peace's ruling of 2018-03-16).
                        Moved.removal = fmap snd (Foldable.find ((== oid) . fst) removing_),
                        Moved.arrived = arrivedAs,
                        Moved.whileActivating = underWay,
                        -- CR 110.2a / 608.3a / 116.2a: runEntry's putter.
                        -- `under` is Nothing where each owner puts their own
                        -- (data/scenarios/arboria/cr-110-2a-arboria-credits-each-owner-a-myr-servitor-returns.json).
                        Moved.putBy = if dest == Zone.Battlefield then Just (entryPutter putting under pid) else Nothing,
                        Moved.enteredTransformed = turnedOver,
                        Moved.fromNothing = False
                      }
                  -- CR 713.8: one event per card after the leading one, which
                  -- the Moved event announces. The departing id is the
                  -- permanent's, which CR 608.2h's record is filed under; the
                  -- destination is each card's own (CR 903.9c).
                  Foldable.for_ (fmap ((,) dest) trailingIds0 <> fmap (\(zone, _, splitId) -> (zone, splitId)) splitIds) $ \(zone, arrival) ->
                    State.modify'
                      . Record.recordEvent
                      . GameEvent.CardArrived
                      $ ZoneChange.MkZoneChange oid arrival fromZone zone
                  -- CR 614.1c: what enters with it is in the same event
                  -- (cr-614-1c-a-cast-mammoth-and-its-pacifism-enter-as-one-event).
                  Entry.runAlongside settle
                  State.modify' Record.closeEventGroup
                  -- CR 701.24a: the redirect's shuffle came before the Moved
                  -- event named the arrivals, so the ones it showed are
                  -- re-minted now.
                  Monad.when (Maybe.isJust shuffling) (State.modify' (Reveal.forgetAllShown arrivals))
                  pure arrivals

-- CR 701.3b / 701.3c: store the attachment, restamp (CR 613.7), and record it,
-- with CR 701.3d's unattachment from the old host.
--
-- An illegal attachment (CR 303.4j, 701.3b) leaves the subject on its old host,
-- and one to the current host does nothing: no restamp and no event.
--
-- Not in Parun.Engine.Attach, which Event imports. The event carries the tag
-- attachmentFor produced and not the caller's `destination`, so a reader sees
-- the same Recipient Object.attachedTo holds.
attach :: ObjectId.ObjectId -> Recipient.Recipient -> Game.Type.Game ()
attach = attachVia Attach.attachmentFor

-- `attach`, parameterised by the legality reading.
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
      -- CR 701.3d: ahead of the attachment event (CR 701.3a) and read off `gs`,
      -- the board before the move. After the State.put, which is built from
      -- `gs` and would throw the event away. Attach.moveFor keeps a re-attach
      -- to the same host from reaching here (CR 701.3b).
      Foldable.for_ (Game.lookupObject subject gs >>= Object.attachedTo) (Caused.unattach gs subject)
      becameAttached subject attachment

-- CR 303.4 / 301.5e: a permanent that arrives attached became attached, with no
-- CR 701.3 move. Called before the arrival's Moved event, so the choice is made
-- as it enters.
arrivedAttached :: ObjectId.ObjectId -> Game.Type.Game ()
arrivedAttached oid = do
  settled <- State.gets (Game.lookupObject oid >=> Object.attachedTo)
  Foldable.for_ settled (becameAttached oid)

-- CR 607.2d: an "as this becomes attached" choice, made once the permanent is
-- on its host so a copy lands there (the copy and attach scenarios named for CR
-- 607.2d; for arrival, the Danitha, Benalia's Hope scenarios).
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

-- CR 608.2f: sacrifice a whole batch as one event against one board, each
-- permanent paired with the player told to sacrifice it (CR 701.21a).
sacrificeAll :: Settle.Settle -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game ()
sacrificeAll settle = Monad.void . sacrificeAllReturning settle

-- sacrificeAll, answering each permanent it actually sacrificed, under its
-- battlefield id, with the incarnations its move minted (CR 400.7).
sacrificeAllReturning :: Settle.Settle -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
sacrificeAllReturning settle = sacrificeIn settle SacrificeCause.Ordinary Nothing

-- Two readers of a board:
--
-- 1. The control and can't-be-sacrificed refusals and the graveyard move's CR
--    616.1 loop read `gs`, the containing event's board (CR 608.2f, 704.3): an
--    effect belonging to a permanent the same event is removing still applies.
-- 2. The existence and zone filter reads `live` (CR 614.7): a permanent an
--    earlier part of the event already moved is not sacrificed.
--
-- Records GameEvent.PermanentSacrificed, since the Moved event cannot tell a
-- sacrifice from a destruction (CR 603.10a, 700.4). Before the zone change and
-- by the pre-move id: a redirect does not un-sacrifice the permanent.
sacrificeIn :: Settle.Settle -> SacrificeCause.SacrificeCause -> Maybe GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
sacrificeIn = sacrificeWhere (\pid oid gs -> Projection.controllerOf oid gs == Just pid)

-- sacrificeIn where `controls` says who may sacrifice what: CR 701.21a's
-- controller, or a player paying to activate the permanent's own ability as
-- though they were (Parun.Engine.Event.Action.sacrificeToActivate).
sacrificeWhere :: (PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool) -> Settle.Settle -> SacrificeCause.SacrificeCause -> Maybe GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game [(ObjectId.ObjectId, Seq.Seq ObjectId.ObjectId)]
sacrificeWhere controls settle cause asOf victims = Record.simultaneously $ do
  began <- State.get
  -- A sacrifice among what replaced a destruction, or one member's of a loop's
  -- action, is part of that event (asPartOf).
  replaced <- State.gets (Snapshots.enclosingEvent . GameState.snapshots)
  let gs = Maybe.fromMaybe began (Foldable.asum [asOf, fmap EnclosingEvent.board replaced])
  fmap Foldable.concat . Traversable.for victims $ \(pid, oid) -> do
    live <- State.get
    case Game.lookupObject oid live of
      Nothing -> pure []
      Just obj -> case Object.zone obj of
        -- CR 701.21a. Enforced at the funnel, since an edict's victim is a
        -- permanent a player named.
        Zone.Battlefield
          | not (controls pid oid gs) -> pure []
          -- CR 101.2 / 101.3. Gated here as well as on the candidate lists:
          -- Effect.Sacrifice names its victims through an ObjectRef and
          -- consults none
          -- (data/scenarios/object-restriction/cr-101-2-whole-cards-a-stolen-lightning-skelemental-is-not-sacrificed-at-end-of-turn.json).
          | ObjectRestriction.cantBeSacrificed oid gs -> pure []
          -- CR 101.2: an effect says the spell or ability causing this
          -- sacrifice can't cause it. The cause is the live one
          -- (Scratch.causing).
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
        -- CR 408.1: not a permanent.
        Zone.Command -> pure []
        -- CR 407 / 110.1: not a permanent.
        Zone.Ante -> pure []

-- CR 701.8a / 701.21a / 701.25a: run `move`, the graveyard move of `oid`'s
-- destruction, sacrifice or surveil, under Scratch.removing, which
-- Moved.removal records.
removing :: Removal.Removal -> ObjectId.ObjectId -> Game.Type.Game a -> Game.Type.Game a
removing removal oid move = do
  let setRemoving x g = g {GameState.scratch = (GameState.scratch g) {Scratch.removing = x}}
  saved <- State.gets (Scratch.removing . GameState.scratch)
  State.modify' (setRemoving (Just (oid, removal)))
  result <- move
  State.modify' (setRemoving saved)
  pure result

-- CR 614.1a / 614.12: offer an object's arrival on the battlefield from `from`
-- to the zone-change redirects bound there, a creature token's included
-- (Hallowed Moonlight's ruling, 2015-06-22). Asked by `loop` once CR 616.1a-d's
-- entry rewrites have applied, so a redirect's filter reads the object as it
-- will exist. `batch` is runEntry's and `sources` the board `loop` gathers the
-- entry's rows from. The second answer is CR 701.24's shuffle.
divertEntry :: Maybe GameState.GameState -> Set.Set ObjectId.ObjectId -> Zone.Zone -> ObjectId.ObjectId -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent, Maybe (Maybe Cause.Cause))
divertEntry sources batch from oid = do
  outcome <- applyReplacementsFully Settle.none sources batch Map.empty Set.empty (Mint.enteringFrom from oid)
  pure (LoopOutcome.event outcome, LoopProgress.shuffling (LoopOutcome.progress outcome))

-- CR 121.2 / 614.11a: `n` individual draws by `pid`, with `settle` run after
-- each and handed to the replacement loop, so what a replacement queued in a
-- draw's place is done before the sequence resumes. A drawer who has left the
-- game draws no more (CR 800.4a). `spent` is drawCardSpentReturning's, and so
-- are the ids. `first` is the first draw's kind, every later one's being
-- DrawKind.Other (CR 504.1).
--
-- CR 614.6: a draw is noted (Record.noteWouldDraw) once it and all made in its
-- place are done, so the first of those is still the turn's first
-- (docs/decisions/whether-a-draw-made-in-the-first-draws-place-is-reed-richards-first-time.md).
--
-- CR 603.4: the board each draw left is filed before the next one, or a
-- connive's discard, changes it (data/scenarios/trigger's two Starving Revenant
-- scenarios).
drawSeries :: DrawKind.DrawKind -> Settle.Settle -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game [ObjectId.ObjectId]
drawSeries first settle spent pid n =
  let one kind = do
        playing <- State.gets (Foldable.elem pid . Game.stillPlaying)
        if playing
          then drawCardSpentReturning kind settle spent pid <* Settle.queued settle <* State.modify' (Trigger.fileBoards . Record.noteWouldDraw pid kind)
          else pure Nothing
   in Maybe.catMaybes <$> traverse one (List.genericTake n (first : List.repeat DrawKind.Other))

-- CR 121.2a: an instruction to draw `n` cards is one replaceable event, settled
-- before any individual draw (CR 616.1g). `first` is drawSeries', and `spent`
-- is applyReplacementsIn's, for an instruction made in an event's place.
--
-- CR 614.5: each draw, and one made in its place, is offered to none of the
-- rows that applied to the instruction (Quantum Riddler's ruling, 2025-07-25;
-- quantum-riddler-applied-to-an-instruction-does-not-apply-again-to-teferi-s-ageless-insight-s).
drawInstruction :: Settle.Settle -> DrawKind.DrawKind -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
drawInstruction settle first spent pid n = Monad.void (drawInstructionReturning settle first spent pid n)

-- drawInstruction, answering whether the instruction ran at the count it was
-- given, and the ids drawSeries answers: none where a row replaced it outright.
drawInstructionReturning :: Settle.Settle -> DrawKind.DrawKind -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Bool, [ObjectId.ObjectId])
drawInstructionReturning settle first spent pid n = do
  outcome <- applyReplacementsFully settle Nothing Set.empty Map.empty spent (ProposedEvent.WouldPerform PlayerInstruction.DrawCards Nothing pid n)
  case LoopOutcome.event outcome >>= Replacement.asPerformed PlayerInstruction.DrawCards of
    Nothing -> pure (False, [])
    Just (drawer, count) -> (,) (count == n) <$> drawSeries first settle (LoopProgress.applied (LoopOutcome.progress outcome)) drawer count

-- CR 121.7: run `body`, one event, holding the draws a replacement puts in
-- place of a part of it (oweDraw) until every other part has happened, then
-- make them in turn order (CR 121.2c), the active team's in the order it names
-- (CR 121.2d,
-- cr-121-2d-the-active-team-names-whose-lich-draws-for-lifelink-come-first).
-- The outermost scope wins.
--
-- What the event queued in place of another part goes ahead of the draws (CR
-- 120.4b before 120.4c,
-- cr-120-4b-kill-suit-cultist-destroys-psychosis-crawler-before-lich-s-lifelink-draws).
-- The board is filed before either changes it (CR 603.4): a regression fence.
--
-- To go outside the event's `simultaneously`, or the draws join its group
-- (cr-121-7-lich-s-lifelink-draws-wait-for-the-same-damage-s-life-loss, and for
-- a gain
-- cr-121-7-lich-s-draws-wait-for-a-teammate-s-life-gain-from-the-same-instruction).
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

-- `spent` is the rows that already had their opportunity at the instruction, or
-- at the event it replaces (CR 614.5). `settle` is drawSeries'.
--
-- Answers Just the id the card arrived in the hand under (CR 400.7, 121.6c).
-- Nothing for a draw a replacement took (CR 614.6), one it handed to another
-- player included, an empty library, or a cancelled move.
--
-- Nothing as well for a player who can't draw (CR 101.2, 121.2b), asked ahead
-- of the proposal (CR 614.17c); no draw is attempted, so an empty library is
-- not CR 121.4's (Maralen of the Mornsong's rulings, 2008-04-01). The one gate
-- every draw passes (data/scenarios/cant-draw), an opening hand's unasked
-- (docs/decisions/whether-a-vanguards-draw-prohibition-reaches-the-opening-hand.md;
-- data/scenarios/vanguard's Maralen of the Mornsong Avatar scenarios).
drawCardSpentReturning :: DrawKind.DrawKind -> Settle.Settle -> Set.Set CandidateId.CandidateId -> PlayerId.PlayerId -> Game.Type.Game (Maybe ObjectId.ObjectId)
drawCardSpentReturning kind settle spent pid = do
  let prohibited who = if kind == DrawKind.OpeningHand then pure False else State.gets (PlayerEffect.prohibitsDrawing who)
  forbidden <- prohibited pid
  if forbidden
    then pure Nothing
    else do
      outcome <- applyReplacementsIn settle Nothing Set.empty spent (ProposedEvent.WouldDraw pid kind Nothing)
      case outcome >>= Replacement.asDraw of
        -- CR 614.6: a replacement took the draw.
        Nothing -> pure Nothing
        Just (drawer, drawn, settledOn) -> performDraw settle drawn settledOn drawer

-- The card a draw by this player would take (CR 121.1), the bottom one where an
-- effect says so. A token waiting there for CR 704.5d (CR 111.7) is no card
-- (data/scenarios/game-outcome/cr-111-7-lich-s-mirror-draws-seven-cards-past-a-token-it-shuffled-in.json).
-- A rewrite that prints "the top card" reads the library itself, not this.
--
-- `settledOn` is the card WouldDraw carries, still taken if it is still there.
--
-- A player who may draw from anywhere names a place from the top and sees
-- nothing (Heart of a Duelist), asked for each draw (its ruling of 2024-11-08),
-- whatever other effect names an end
-- (docs/decisions/whether-heart-of-a-duelist-reaches-a-draw-from-the-bottom.md).
drawnCard :: PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Game.Type.Game (Maybe ObjectId.ObjectId)
drawnCard pid settledOn = do
  gs <- State.get
  let cards = Game.cardsIn Zone.Library pid gs
      fromBottom = not (Foldable.null (PlayerEffect.drawsFrom DrawPlace.Bottom pid gs)) || Bookkeeping.drawingFromBottom (GameState.bookkeeping gs)
      most = Natural.length cards
      permitting = Maybe.mapMaybe RowSource.object (PlayerEffect.drawsFrom DrawPlace.Anywhere pid gs)
  case (Monad.mfilter (\card -> Foldable.elem card cards) settledOn, permitting, cards) of
    (Just card, _, _) -> pure (Just card)
    (Nothing, source : _, _ : _ : _) -> do
      place <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor pid gs) pid source 1 NumberFloor.FromTop (Just most) Set.empty)
      pure (Maybe.listToMaybe (List.genericDrop (Natural.minusSaturating (min most place) 1) cards))
    _ -> pure (Maybe.listToMaybe (if fromBottom then reverse cards else cards))

-- The draw itself. The proposal runs before this looks at the library, so a row
-- applies even when it is empty (CR 614.11).
performDraw :: Settle.Settle -> DrawKind.DrawKind -> Maybe ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game (Maybe ObjectId.ObjectId)
performDraw settle kind settledOn pid = do
  card <- drawnCard pid settledOn
  case card of
    Nothing -> do
      State.modify' (\gs -> gs {GameState.drewFromEmpty = Set.insert pid (GameState.drewFromEmpty gs)})
      pure Nothing
    Just next -> do
      moved <- changeZoneReturning settle next Zone.Hand
      -- One card: only a permanent leaving the battlefield arrives as more (CR
      -- 713.8).
      case Seq.viewl moved of
        Seq.EmptyL -> pure Nothing
        drawn :< _ -> do
          nth <- State.state $ \g ->
            let tally = Map.insertWith (flip (<>)) pid (Seq.singleton drawn) (TurnRegisters.drawsThisTurn (GameState.turn g))
                tallied = g {GameState.turn = (GameState.turn g) {TurnRegisters.drawsThisTurn = tally}}
             in -- The ordinal counts every running turn's draws (Turn.drawsThisTurn).
                (Natural.length (Map.findWithDefault Seq.empty pid (Turn.drawsThisTurn tallied)), tallied)
          -- A draw step's draw handed to another player is no draw of that
          -- player's draw step (CR 504.1,
          -- data/scenarios/cr-504-1-orcish-bowmasters-shoots-on-bob-s-draw-step-draw-carol-s-plagiarize-takes.json).
          State.modify' (Record.recordEvent (GameEvent.Drew (Drew.MkDrew pid nth (kind == DrawKind.TurnBased pid) drawn)))
          -- CR 121.8: drawn while a spell is being cast or an ability
          -- activated, the card is kept face down and any reveal waits for
          -- `turnUpKeptDraws`.
          kept <- State.gets (Scratch.keptFaceDown . GameState.scratch)
          case kept of
            Just held -> State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.keptFaceDown = Just (Map.insert drawn nth held)}})
            -- CR 702.94a. An opening hand is drawn before any turn (CR 103.5,
            -- 103.8), so its first card is no turn's:
            -- data/scenarios/mulligan/cr-702-94a-a-miracle-card-in-an-opening-hand-is-not-offered-for-reveal.json
            Nothing -> Monad.unless (kind == DrawKind.OpeningHand) (Reveal.offerDrawReveals pid drawn nth RevealTiming.AsDrawn)
          pure (Just drawn)

-- `discard`, answering the id the move minted (CR 400.7), or none for a move
-- that did not complete.
discardReturning :: Settle.Settle -> DiscardCause.DiscardCause -> Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
discardReturning settle cause announcedX pid oid = do
  before <- State.get
  -- CR 101.2: the spell or ability causing this discard can't cause it.
  if Caused.causedActProhibited CausedAct.Discard pid before before oid then pure Seq.empty else discardPermitted settle cause announcedX pid oid before

-- discardReturning past its CR 101.2 refusal, `before` the board it began on.
discardPermitted :: Settle.Settle -> DiscardCause.DiscardCause -> Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
discardPermitted settle cause announcedX pid oid before = do
  -- Read before the move: CR 400.7 deletes this incarnation.
  let madness = Keyword.madnessCosts (Projection.handMintingKeywordsOf oid before)
  moved <- changeZoneWithCause settle Nothing (Relocation.plain oid Zone.Graveyard) {Relocation.discarded = Just cause}
  after <- State.get
  -- CR 702.35a's "exiled this way": which redirect the CR 616.1 loop applied,
  -- not where the card wound up. Links.exiledWith records the object whose
  -- replacement effect made the destination exile (CR 607.2b), so the row was
  -- CR 702.35a's exactly when that object is the discarded card itself.
  --
  -- This holds because CR 702.35a's is the only row a rule mints onto a card in
  -- a hand (Keyword.handReplacementsOf), and no card prints madness beside a
  -- row of its own that redirects it into exile. The row is minted from the
  -- same Projection.handMintingKeywordsOf, so the two agree on a madness an
  -- effect granted.
  let madnessOf newId =
        if fmap ExileLink.source (Map.lookup newId (Links.exiledWith (GameState.links after))) == Just oid
          then madness
          else []
  -- At most one arrival: a melded permanent is never in a hand.
  Foldable.for_ moved $ \newId -> do
    applied <- Caused.madnessChoice pid newId (madnessOf newId)
    causer <- State.gets (Scratch.causing . GameState.scratch)
    State.modify' (Record.recordEvent (GameEvent.Discarded (Discarded.MkDiscarded pid newId cause applied causer announcedX)))
  pure moved

-- CR 701.22a: one player's scry of a positive `n` (CR 701.22b), proposed as CR
-- 614.1a's replaceable instruction and then decided. Nothing where a row
-- replaced it outright (CR 614.6).
proposeScry :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Maybe (PlayerId.PlayerId, Maybe Library.Scried))
proposeScry settle pid n = do
  outcome <- applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPerform PlayerInstruction.Scry Nothing pid n)
  Traversable.for (outcome >>= Replacement.asPerformed PlayerInstruction.Scry) $ \(scryer, settled) ->
    Library.decideScry (Settle.scrycast settle) (toInteger settled) scryer

-- CR 701.22a: one player's whole scry of a positive `n`, where nobody scries
-- beside them. CR 701.22d's event is recorded for a scry whose move was
-- impossible too.
scryInstruction :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
scryInstruction settle pid n = do
  decided <- proposeScry settle pid n
  Foldable.for_ decided (\(scryer, order) -> State.modify' (Library.completeScry scryer order))
