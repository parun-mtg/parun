{-# LANGUAGE Safe #-}

-- Carrying out one effect (CR 608.2): applyOneEffect, the sole casing on Effect
-- at resolution, and what shares its recursion. Helpers that never recurse are
-- in Parun.Engine.Resolve.Common.
module Parun.Engine.Resolve.Effect where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewR ((:>)), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate.Announce as Activate
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.Attraction as Attraction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Dice as Dice
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Copy as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Flip as Event
import qualified Parun.Engine.Event.Loyalty as Event
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Arms.Counters as Counters
import qualified Parun.Engine.Resolve.Arms.Damage as Damage
import qualified Parun.Engine.Resolve.Arms.Objects as Objects
import qualified Parun.Engine.Resolve.Arms.Zones as Zones
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SuperHaste as SuperHaste
import qualified Parun.Engine.Throwing as Throwing
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction.Type
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastDoor as CastDoor
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChosenAhead as ChosenAhead
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.Consequence as Consequence
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.CostAnswered as CostAnswered
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Feasibility as Feasibility
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandActionPerformer as HandActionPerformer
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaPayment as ManaPayment
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaWindow as ManaWindow
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferOutcome as OfferOutcome
import qualified Parun.Types.OfferedCast as OfferedCast
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.OpenSearch as OpenSearch
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PayerAnswer as PayerAnswer
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.Payment as Payment
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PaymentMoment as PaymentMoment
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PendingOrigin as PendingOrigin
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prevention as Prevention
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RerollReach as RerollReach
import qualified Parun.Types.Resolution as Resolution
import qualified Parun.Types.Response as Response
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.RollAdjustment as RollAdjustment
import qualified Parun.Types.RollCause as RollCause
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollShift as RollShift
import qualified Parun.Types.Runner as Runner
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.SuspendCounters as SuspendCounters
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.ThrowKind as ThrowKind
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.ThrownBeside as ThrownBeside
import qualified Parun.Types.ThrownDie as ThrownDie
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- CR 608.2g: make the offer Effect.OfferCast carries, once or over again.
-- Answers the spells its casts put on the stack.
--
-- The card a round took is dropped from the next round's candidates, which
-- bounds the recursion should a round leave its card where it was. A cast taken
-- back twice the same way drops that half of its card (CR 709.3a) for the same
-- bound, and spends no part of the offer (CR 601.2;
-- sram-s-expertise-still-offers-*,
-- cr-608-2g-invoke-calamity-the-same-cast-abandoned-twice-drops-its-card-alone).
--
-- A DECLINE ENDS IT: the caster has already picked which card they are
-- declining at Prompt.ChooseOfferedCastSpell, so every card they wanted was
-- reachable.
--
-- CR 707.12's copy is minted BEFORE the first round, once for the whole offer
-- (CR 707.12a). A copy nobody casts is left for CR 704.5e.
--
-- Under a total each round offers only a half whose weight fits what is left
-- (CR 202.3d, read per face; unobserved for a split card). `reading Nothing`
-- reads the budget's or the count's Quantity once, before the first round
-- (CR 608.2h), and `reading (Just candidate)` a weight against that candidate's
-- view. `admits` is read off the board the offer began on, a cast card having
-- left its zone.
offerCast :: Runner.Runner -> Filter.Context -> (Maybe (ObjectId.ObjectId, Filter.View) -> Quantity.Type.Quantity -> Maybe Integer) -> (OnePer.OnePer -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastRepetition.CastRepetition -> Bool -> CastOffer.CastOffer -> Game.Type.Game [ObjectId.ObjectId]
offerCast runSubgame context reading admits named caster optionality verb retake repetition copied offer =
  let budgetOf (TotalCap.MkTotalCap weight most) = (weighs weight, Maybe.fromMaybe 0 (reading Nothing most))
      -- A negative weight is unobserved, mana value having none (CR 202.3).
      weighs weight oid view = Maybe.fromMaybe 0 (reading (Just (oid, view)) weight)
      again :: ([ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) -> Maybe (ObjectId.ObjectId -> Filter.View -> Integer, Integer) -> Maybe Integer -> [ObjectId.ObjectId] -> Set.Set (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
      again joins budget casts cast dropped remaining = case casts of
        Just left | left <= 0 -> pure []
        _ -> do
          let fits = maybe (\_ _ -> True) (\(weigh, room) oid view -> weigh oid view <= room) budget
          taken <- offerCastOnce runSubgame context fits dropped remaining caster optionality verb retake offer
          let next oid spells = do
                gs <- State.get
                let spent weigh = Foldable.sum (Maybe.mapMaybe (\sid -> fmap (weigh sid) (Projection.fullView gs sid)) spells)
                (spells <>) <$> again joins (fmap (\(weigh, room) -> (weigh, room - spent weigh)) budget) (fmap (subtract 1) casts) (oid : cast) dropped (filter (\x -> x /= oid && joins (oid : cast) x) remaining)
          case taken of
            OfferOutcome.Declined -> pure []
            -- CR 601.2: no cast was made, so the count, the total and OnePer's
            -- cards stand.
            OfferOutcome.Reversed oid name facing _ -> again joins budget casts cast (Set.insert (oid, name, facing) dropped) remaining
            OfferOutcome.Played oid -> next oid []
            OfferOutcome.Cast oid sid -> next oid [sid]
   in do
        subjects <- if copied then Maybe.catMaybes <$> traverse (Common.castableCopy caster) named else pure named
        case repetition of
          CastRepetition.Once -> again (\_ _ -> True) Nothing (Just 1) [] Set.empty subjects
          CastRepetition.AnyNumber -> again (\_ _ -> True) Nothing Nothing [] Set.empty subjects
          CastRepetition.OnePer per -> again (admits per) Nothing Nothing [] Set.empty subjects
          CastRepetition.WithinTotal total -> again (\_ _ -> True) (Just (budgetOf total)) Nothing [] Set.empty subjects
          CastRepetition.UpTo (UpToCasts.MkUpToCasts casts total) -> again (\_ _ -> True) (fmap budgetOf total) (Just (Maybe.fromMaybe 0 (reading Nothing casts))) [] Set.empty subjects

-- CR 707.13 / 707.14: offer the cast of one copy of these printings, each
-- created outside the game. Under CopyChoice.ChooseThenTokenOrCast the caster
-- first chooses one among them all (CR 608.2d), unasked for one: a permanent
-- card's copy offers a token copy of it (CR 111.1, 707.2), made unasked where
-- `optionality` says it must be, an instant or sorcery card's its cast, and any
-- other nothing.
--
-- An uncast copy is deleted as the offer returns, which nothing can observe
-- (CR 109.1, 400.11c); it bounds Object.zone's placeholder to one resolution.
offerOutsideCopy :: Runner.Runner -> ObjectId.ObjectId -> Filter.Context -> PlayerId.PlayerId -> [PrintingId.PrintingId] -> CastOffer.CastOffer -> CopyChoice.CopyChoice -> CastObligation.CastObligation -> Game.Type.Game ()
offerOutsideCopy runSubgame resolving context caster printingIds offer choice optionality = do
  copyIds <- traverse (State.state . Event.mintOutside caster) printingIds
  let castAmong copies = Monad.void (offerCast runSubgame context (\_ _ -> Nothing) (\_ _ _ -> True) copies caster optionality PermissionVerb.Cast Nothing CastRepetition.Once False offer)
  case choice of
    CopyChoice.CastOne -> castAmong copyIds
    CopyChoice.ChooseThenTokenOrCast -> do
      chosen <- Game.chooseAmong (\decider asked -> Prompt.ChooseCardFromAmong decider asked resolving) caster copyIds
      gs <- State.get
      Foldable.for_ ((,) <$> chosen <*> (chosen >>= Projection.fullView gs)) $ \(copy, view) ->
        let types = Filter.cardTypes view
            name = Maybe.fromMaybe (CardName.MkCardName Text.empty) (Set.lookupMin (Filter.names view))
            token = do
              decision <- case optionality of
                CastObligation.Mandatory -> pure OptionalDecision.Exercises
                CastObligation.Optional -> Game.choose (Prompt.OfferedTokenCopy (Decide.deciderFor caster gs) caster copy name)
              Monad.when (decision == OptionalDecision.Exercises) (Foldable.for_ (Event.copiedTokenCard copy gs) mint)
            mint card = Monad.void (Event.simultaneously (Event.together (Event.createTokens (settleWith runSubgame) caster (pure (card, Just (Event.copiedToken copy gs), 1)) Nothing TapState.Untapped Map.empty [] Nothing (Common.resolvingMarks resolving gs) False)))
         in if Foldable.any Card.isPermanentType types
              then token
              else Monad.when (Set.member CardType.Instant types || Set.member CardType.Sorcery types) (castAmong [copy])
  State.modify' $ \g ->
    let uncast = filter (\x -> Set.member x (GameState.outsideCopies g)) copyIds
     in g {GameState.objects = Foldable.foldr Map.delete (GameState.objects g) uncast, GameState.outsideCopies = Foldable.foldr Set.delete (GameState.outsideCopies g) uncast}

-- CR 118.12 on an instruction's own gate: payGatePaid's offer and payment, and
-- whether its branch selects anybody.
instructionGatePaid :: Runner.Runner -> Resolution.Resolution -> PayGate.PayGate -> Game.Type.Game Bool
instructionGatePaid runSubgame resolution gate = do
  asked <- payGatePaid runSubgame resolution PayOffer.OfInstruction Nothing Set.empty Nothing gate
  pure (not (Set.null (Common.branchSelects (PayGate.branch gate) asked)))

-- One round of offerCast: CR 608.2d's choice among the cards `named` still
-- holds, and the cast if it is taken.
--
-- The four questions, in the order the rules ask them:
--
--   1. IS THERE ANYTHING TO OFFER: a named id may no longer resolve to an
--      object (CR 603.7c).
--   2. WHICH FACE: CR 712.8a for the `transformed` rider, otherwise
--      Game.castableFacesOf plus CR 702.102a's fused face, less the converted
--      face under an alternative cost (CR 118.9a); and in WHICH FACING, face
--      down being an alternative cost too (CR 702.37c).
--   3. WHAT IT COSTS (CR 118.9), and how mana may be spent toward it (CR
--      118.14).
--   4. MAY IT BE CAST AT ALL: Cast.castableWhenOffered and
--      CastOffer.restriction, asked BEFORE the prompt so no cast is offered that
--      the announcement would reverse.
--
-- Questions 3 and 4 are asked of EACH half and facing of EACH named card
-- separately (CR 709.3a, 712.8c, 708.4); where more than one survives,
-- CR 608.2d's choice comes before the "may" below, since CR 118.8c's excuse is
-- a property of the spell being cast. At CastObligation.Mandatory
-- Prompt.OfferedCast is elided, but `excused` turns the mandatory branch back
-- into a may (CR 118.8c).
--
-- Under PermissionVerb.Play a named land is offered too (CR 305.2a), under the
-- per-player limits (CR 305.2b, 305.3) and CR 101.2's prohibitions, and not
-- CR 305.1's phase or empty stack (data/scenarios/game's "Word of Command makes
-- bob play a land").
--
-- `retake` is CR 724.2's second span: the player who controls the caster while
-- the spell this cast makes resolves, keyed to the spell's own id.
--
-- CR 601.2 / 734.1: a cast taken back is offered again; the same answers
-- failing twice stand (Common.payAgain), which leaves a mandatory cast unmade
-- too (cr-734-1-a-cast-wild-evocation-forces-is-asked-again-once-taken-back,
-- cr-118-3c-a-cast-wild-evocation-forces-stays-unmade-when-its-player-taps-nothing).
--
-- A forced cast its player could have announced without mana must be made (Wild
-- Evocation's ruling of 2010-08-15), so once it stands reversed it is offered a
-- last time with every announcement that adds mana withheld (OfferedCast.bare):
-- no sooner, since the player may yet mean to pay. That asking also leaves out
-- each answer the spell cannot be cast with, so a free gift its only target
-- needs is promised
-- (docs/decisions/whether-a-forced-cast-must-pay-an-optional-cost.md;
-- wild-evocation-casts-*-twice).
--
-- `dropped` is the halves, each in a facing, offerCast no longer offers.
offerCastOnce :: Runner.Runner -> Filter.Context -> (ObjectId.ObjectId -> Filter.View -> Bool) -> Set.Set (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastOffer.CastOffer -> Game.Type.Game OfferOutcome.OfferOutcome
offerCastOnce runSubgame context fits dropped named caster optionality verb retake offer =
  let attempt bare failed = do
        (outcome, answered) <- Replay.recording (offerCastAttempt runSubgame bare context fits dropped named caster optionality verb retake offer)
        let stood = case outcome of
              OfferOutcome.Reversed {} -> Nothing
              OfferOutcome.Declined -> Just outcome
              OfferOutcome.Played _ -> Just outcome
              OfferOutcome.Cast _ _ -> Just outcome
        Common.payAgain failed answered stood (Maybe.fromMaybe outcome) (attempt bare)
   in do
        outcome <- attempt False Set.empty
        case outcome of
          OfferOutcome.Reversed _ _ _ True -> attempt True Set.empty
          _ -> pure outcome

-- One making of offerCastOnce's offer.
offerCastAttempt :: Runner.Runner -> Bool -> Filter.Context -> (ObjectId.ObjectId -> Filter.View -> Bool) -> Set.Set (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastOffer.CastOffer -> Game.Type.Game OfferOutcome.OfferOutcome
offerCastAttempt runSubgame bare context fits dropped named caster optionality verb retake offer = do
  gs <- State.get
  let -- Whether this offer states CR 118.9's alternative cost, in any of the
      -- wordings `applied` reads. NOT `transformed`, which says nothing about
      -- payment.
      alternative = CastOffer.withoutPayingManaCost offer || Maybe.isJust (CastOffer.payingManaValue offer) || Maybe.isJust (CastOffer.payingInstead offer)
      -- CR 712.8a for the transformed rider, which offers nothing of a card
      -- with no back face; CR 709.3, 712.8b, 716.3 and 721.3 otherwise, via
      -- Game.castableFacesOf.
      --
      -- Less Card.convertedFace under an alternative (CR 118.9a): that face is
      -- on the list only because CR 702.162a's or CR 702.146a's alternative
      -- cost put it there. Rule 702.162a's limb is proved
      -- (data/scenarios/investigate/cr-118-9a-a-free-offer-does-not-also-offer-the-converted-face.json);
      -- rule 702.146a's is unobserved.
      --
      -- Game.castableFacesOf never carries Card.fusedFace, so rule 702.102a's
      -- third offer is added here, FACE UP alone and in the caster's own hand
      -- alone
      -- (reversal-of-fortune-offers-either-half-of-a-copied-wear-tear-but-not-both).
      -- Parun.Engine.Cast.castableSpells' fusedProposals is this same offer on
      -- the ordinary-action road.
      fusedFaces oid
        | Foldable.elem oid (Game.zoneMembers Zone.Hand caster gs) = Maybe.maybeToList (Cast.fusedFaceOf oid gs)
        | otherwise = []
      faces oid card
        -- CR 708.4: turned face down before it is put onto the stack. A
        -- face-down spell has no halves to choose among (CR 708.2), so the card
        -- is proposed once, under its front face's name.
        | Just events <- CastOffer.faceDown offer = Just [(Card.frontFace card, Facing.FaceDown FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.CastFaceDown, FaceDownState.listed = FaceDownCharacteristics.defaultValue, FaceDownState.turnsUpBefore = events})]
        | CastOffer.transformed offer = fmap (pure . faceUp) (Card.backFace card)
        | alternative = Just (fmap faceUp (filter (\face -> fmap Face.name (Card.convertedFace card) /= Just (Face.name face)) (Game.castableFacesOfId oid gs) <> fusedFaces oid))
        -- CR 702.37c / 702.168b: face down is an alternative cost, so only an
        -- offer stating none of its own reaches it (CR 118.9a;
        -- cr-118-9a-a-free-offer-of-skirk-marauder-is-face-up-alone).
        | otherwise = Just (Foldable.concatMap (\face -> fmap ((,) face) (facingsOf oid face)) (Cast.castableFacesFor oid gs) <> fmap faceUp (fusedFaces oid))
      faceUp face = (face, Facing.FaceUp)
      facingsOf oid face = Cast.castFacings (Projection.project oid (Cast.asProposed oid (Face.name face) Facing.FaceUp (Cast.underHeld oid Nothing gs)))
      -- One proposal per half and facing, each gated and excused on its own
      -- (CR 709.3a, 712.8c, 118.8c; Parun.InvestigateSpec's "the excuse is the
      -- half's").
      proposal oid (face, facing) =
        let name = Face.name face
            -- CR 118.9a: at most ONE alternative cost, so the applied one
            -- replaces the candidates rather than joining them. The face's
            -- additional costs ride along (CR 118.9d), as does the keyword
            -- behind the cost, which the cast records as Object.castUsing
            -- (CR 601.2b).
            --
            -- One offer can still be SEVERAL candidates, through a choice of
            -- payments (CR 118.8), an offering (CR 702.48a), an optional
            -- addition or a prototyped cast (Blitz Automaton's ruling,
            -- 2022-10-14) priced on its own board (CR 719.3a;
            -- anrakyr-the-traveller-casts-a-prototyped-blitz-automaton-for-3-life).
            --
            -- CR 702.62a's "its suspend cost" is read off the spell as
            -- proposed, so each half prices its own. Its "X can't be 0" binds
            -- that cost's X however it is paid (CR 101.1;
            -- docs/decisions/suspend-x-floor-outside-the-special-action.md). A
            -- card with no suspend cost has none to pay, and the offer is no
            -- cast (CR 118.6;
            -- the-face-of-boe-casts-ancestral-vision-for-its-suspend-cost).
            insteadOn board priced instead = case instead of
              InsteadCost.Stated c -> Just c
              InsteadCost.ManaCostReducedBy amount -> Keyword.keywordCostFor (Face.manaCost priced) (KeywordCost.ManaCostReducedBy amount)
              InsteadCost.SuspendCost -> fmap suspendPriced (Keyword.suspend (Map.keysSet (Cost.spellKeywords caster oid board)))
            suspendPriced ability =
              let c = Suspend.cost ability
                  least = SuspendCounters.leastX (Suspend.counters ability)
               in c {Cost.Type.components = Cost.Type.components c <> [CostComponent.VariableAtLeast least]}
            appliedOne board priced
              | CastOffer.withoutPayingManaCost offer = Just (CandidateCost.plain (CastOffer.offeredBy offer) (Cost.withoutPayingManaCost priced))
              | Just payment <- CastOffer.payingManaValue offer = Just (CandidateCost.plain (CastOffer.offeredBy offer) (Cost.permissionCost (PermissionCost.PayManaValue payment) priced))
              -- What a keyword offers is lent only where the card does not
              -- print it (Cost.lentBy).
              | otherwise = fmap (\c -> (CandidateCost.plain (CastOffer.offeredBy offer) (c {Cost.Type.components = Cost.Type.components c <> CastingCosts.additionalCosts (Face.castingCosts priced)})) {CandidateCost.stated = if Maybe.isNothing (CastOffer.offeredBy offer) then Cost.Type.components c else []}) (CastOffer.payingInstead offer >>= insteadOn board priced)
            appliedOn board priced = fmap (Cost.withSpendRules priced) . Foldable.concatMap (Cost.withOptionalAdditions caster oid board) . Foldable.concatMap (Cost.withOffering (Map.keysSet (Cost.spellKeywords caster oid board)) caster oid board) $ Foldable.concatMap (Cost.choiceVariants priced) (Maybe.maybeToList (appliedOne board priced))
            applied =
              appliedOn proposed (pricedOn proposed)
                <> do
                  (prototype, board) <- Cost.prototypedBoards here oid proposed
                  fmap (Cost.asPrototyped prototype) (appliedOn board (Projection.statedCost here (Cost.prototypedFace prototype (pricedOn board))))
            -- CR 708.4: a cast proposed face down is priced by the face-down
            -- state's face, which carries no additional costs (CR 708.2a).
            --
            -- CR 601.3 / 608.2g: and off any permission the card holds
            -- (toshiro-umezawa-offers-an-instant-mavinda-targeted-at-its-printed-cost).
            proposed = Cast.stampAdditionalModes (CastOffer.additionalModes offer) oid (Cast.asProposed oid name facing (Cast.underHeld oid Nothing gs))
            here = Projection.project oid proposed
            -- CR 113.6d / 612.1: its costs as the spell states them.
            --
            -- CR 107.3b: with what the offer says X is among them
            -- (twenty-lessons-casts-fractal-summoning-with-x-3).
            pricedOn board = Cost.withVariableIs (CastOffer.x offer) $ Projection.faceAsCast (Cost.asSpellProjected caster oid board) (if Facing.isFaceDown facing then Maybe.fromMaybe face (Cast.proposedFace oid name proposed) else face)
            -- CR 601.2f: the offer's own reduction rides every candidate, so it
            -- applies after any increase.
            lessened candidate = candidate {CandidateCost.reductions = CandidateCost.reductions candidate <> [AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic (CastOffer.reduction offer)]) 0 Nothing []]}
            -- CR 118.8 / 601.2f: the offer's additional mana is appended, so
            -- the printed mana cost stays its prefix (Cost.overPrinted,
            -- Cast.manaCostPaid).
            laden candidate = case CastOffer.additionalMana offer of
              Nothing -> candidate
              Just extra -> candidate {CandidateCost.cost = Cost.plus (CandidateCost.cost candidate) (Cost.Type.MkCost (Just extra) [])}
            priceable =
              fmap
                (if CastOffer.reduction offer == 0 then laden else lessened . laden)
                (if alternative then (if PlayerEffect.prohibitsAlternativeCosts caster proposed then [] else applied) else Cost.candidateCostsGiven True here (Cost.asSpellProjected caster oid proposed) caster name oid proposed)
            -- The cast is handed the candidates the offer's quality admits
            -- rather than finding its own, so a prototyped cast that has it
            -- brings no normal one that lacks it
            -- (barals-expertise-casts-blitz-automaton-prototyped-and-not-at-mana-value-7).
            candidates = filter atSomeValue priceable
            -- CR 601.3e: the spell this half would be as `candidate` announces
            -- it (CR 702.103d, 719.3a), under its caster and the continuous
            -- effects that would reach it there
            -- (anrakyr-the-traveller-casts-a-creature-spell-encroaching-mycosynth-makes-an-artifact).
            -- No scenario observes the move to the stack (Game.asSpell), kept
            -- because the rule states it.
            boardFor candidate = Cast.proposedFor caster oid (CandidateCost.castAs candidate) proposed
            faceView candidate = Projection.viewOfSpell caster oid (Game.asSpell caster oid (boardFor candidate))
            -- CR 702.85a's second condition: a quality the offer states of the
            -- resulting spell, asked of THIS HALF (CR 709.3a) against the
            -- resolution's context, so a source-comparing atom reads the same
            -- source the reference did.
            --
            -- Also CR 406.3b's quality half for a card exiled face down, whose
            -- characteristics the reference's walk could not see (CR 406.3a;
            -- the-dragon-kami-reborn-hatches-a-face-down-creature-card-and-not-an-instant-when-its-egg-dies).
            -- Its look half asks Exile.mayLookAt of the caster
            -- (cr-406-3b-an-offer-stating-a-quality-refuses-a-face-down-card-its-caster-may-not-look-at).
            --
            -- At the spell's mana value, which CR 107.3c's defined X moves off
            -- the card's (CR 202.3e): any value the candidate's X can take is
            -- enough to begin
            -- (electrodominance-does-not-offer-spoils-of-war-past-x-at-its-defined-x),
            -- and CR 601.2e re-asks the value cast (`admitsAtValue`;
            -- electrodominance-takes-back-spoils-of-war-cast-at-an-opponent-s-x-past-it).
            admitsAt view = maybe True (Filter.matches context view) (CastOffer.restriction offer) && fits oid view
            admitsAtValue candidate manaValue = admitsAt (faceView candidate) {Filter.manaValue = Just manaValue}
            atSomeValue candidate =
              let board = boardFor candidate
               in Foldable.any admitsAt (PlayerEffect.proposedViews (faceView candidate) (Maybe.fromMaybe (Filter.Type.And []) (CastOffer.restriction offer)) oid (Cast.candidateChoice caster oid board candidate) board)
         in if Set.notMember (oid, name, facing) dropped
              && (Maybe.isNothing (CastOffer.restriction offer) || Exile.mayLookAt caster oid gs)
              && Cast.castableWhenOffered (CastOffer.spending offer) caster oid name candidates proposed
              then
                -- CR 118.8c, read off the same candidates the cast will be
                -- announced with. A cost APPLIED from another effect (CR 118.8)
                -- is appended by Cost.plusComponents, the funnel
                -- Cast.payableCostAt measures through (Parun.InvestigateSpec's
                -- "an additional cost another effect applies").
                let excused = Foldable.any ((\cost -> Cost.statesHiddenQuality (Cost.plusComponents (Cost.spellAdjustments (Cost.asSpellProjected caster oid proposed) cost Map.empty caster oid proposed) cost)) . CandidateCost.cost) candidates
                 in Just (oid, name, facing, candidates, excused, admitsAtValue, Cast.announcementNarrows caster oid candidates proposed)
              else Nothing
      -- One entry per castable half of EVERY object the reference names
      -- (CR 709.3a).
      offers =
        Foldable.concatMap
          ( \oid -> Maybe.fromMaybe [] $ do
              card <- Game.cardOf oid gs
              fmap (Maybe.mapMaybe (proposal oid)) (faces oid card)
          )
          named
      byMadness = case CastOffer.offeredBy offer of
        Just (Keyword.Type.Madness _) -> True
        _ -> False
      -- CR 118.9: a land's mana cost is waived with a spell's.
      --
      -- Unprinted: an offer to PLAY a card for another cost, which a land with
      -- a mana cost would not take up.
      landCost = Monad.guard (CastOffer.withoutPayingManaCost offer) *> Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []))
      -- One entry per land face (CR 712.9). The spells hold no land face
      -- (CR 305.9, Cast.printedRestrictionsOk), so no pair is offered both
      -- ways.
      landOffers
        | verb == PermissionVerb.Play && PlayerEffect.landDropOpen (PlayerEffect.applying caster gs) caster gs =
            do
              oid <- named
              Just obj <- [Game.lookupLayerOne oid gs]
              Just card <- [Game.cardOf oid gs]
              -- CR 702.35a lets madness CAST the card, and Madlands' reminder text
              -- plays it, so only a card whose front face is a land is played with
              -- it: not a modal double-faced card's land back, a regression
              -- fence, no card in the pool being one with madness.
              --
              -- Unprinted: a land whose madness cost is not {0}, which would be
              -- played here without paying it (Parun.EffectLintSpec's "no land
              -- has a madness cost but {0}").
              Monad.guard (not byMadness || Set.member CardType.Land (TypeLine.types (Face.typeLine (Card.frontFace card))))
              (mName, face) <- Cast.playableFaces (PlayerEffect.applying caster gs) caster oid obj card gs
              -- CR 118.3: reject-not-repair, as a cast the caster can't pay.
              Monad.guard (Cast.landPlayPayable landCost caster oid mName gs)
              pure (oid, mName, Face.name face)
        | otherwise = []
      everything = fmap Left landOffers <> fmap Right offers
      keyOf entry = case entry of
        Left (oid, _, name) -> (oid, name, Facing.FaceUp)
        Right (oid, name, facing, _, _, _, _) -> (oid, name, facing)
  -- One survivor is one outcome, so CR 608.2d's choice is elided.
  chosen <- case everything of
    [] -> pure Nothing
    [sole] -> pure (Just sole)
    first : rest -> do
      let decider = Decide.deciderFor caster gs
      picked <- Game.choose (Prompt.ChooseOfferedCastSpell decider caster (fmap keyOf (first :| rest)))
      -- Reject-not-repair: a triple the offer did not include is no cast at
      -- all. The TRIPLE and not the name alone: one card's half must not answer
      -- another's.
      pure (Foldable.find ((== picked) . keyOf) everything)
  let -- The SAME prompt on both paths: CR 118.8c creates no new decision. A land
      -- play's "may" is this prompt too.
      mayDo oid name facing act = do
        let decider = Decide.deciderFor caster gs
        decision <- Game.choose (Prompt.OfferedCast decider caster oid name facing)
        case decision of
          OptionalDecision.Declines -> pure OfferOutcome.Declined
          OptionalDecision.Exercises -> act
  case chosen of
    Nothing -> pure OfferOutcome.Declined
    Just (Left (oid, mName, name)) -> do
      let play = do
            played <- Cast.playLand (performManaAbility runSubgame) (Just landCost) caster oid mName
            pure (if played then OfferOutcome.Played oid else OfferOutcome.Declined)
      case optionality of
        CastObligation.Mandatory -> play
        CastObligation.Optional -> mayDo oid name Facing.FaceUp play
    Just (Right (oid, name, facing, applied, excused, admitsAtValue, narrows)) -> do
      let obligation = if excused then CastObligation.Optional else optionality
          cast = do
            stackBefore <- State.gets (TurnRegisters.stack . GameState.turn)
            let terms =
                  OfferedCast.MkOfferedCast
                    { OfferedCast.bare = bare,
                      OfferedCast.obligation = obligation,
                      OfferedCast.admits = admitsAtValue,
                      OfferedCast.applied = applied,
                      OfferedCast.spending = CastOffer.spending offer,
                      OfferedCast.additionalModes = CastOffer.additionalModes offer
                    }
            Cast.castSpellWith (performManaAbility runSubgame) (CastDoor.Offered terms) caster oid name facing
            -- CR 608.2g: the spell is the new topmost object; a reversed cast
            -- put nothing new on top.
            stackAfter <- State.gets (TurnRegisters.stack . GameState.turn)
            let spell = case stackAfter of
                  sid : _ | Foldable.notElem sid stackBefore -> Just sid
                  _ -> Nothing
            -- CR 724.2's second span, dormant until the spell resolves
            -- (Parun.Engine.Stack.resolveTopWith).
            case (retake, spell) of
              (Just controller, Just sid) -> do
                stamp <- State.state Game.freshTimestamp
                State.modify' $
                  Common.pushControl
                    caster
                    PlayerControl.MkPlayerControl
                      { PlayerControl.decider = Decider.MkDecider controller,
                        PlayerControl.duration = ControlDuration.WhileResolving sid,
                        -- CR 724.7: the mana clause covers only the playing of
                        -- the card.
                        PlayerControl.manaFromLandsOnly = False,
                        PlayerControl.timestamp = stamp
                      }
              _ -> pure ()
            -- CR 109.5: the offer's "you" is the caster, whoever controls the
            -- spell as it resolves
            -- (niv-mizzets-diary-s-copy-taken-by-commandeer-gives-its-new-controller-an-extra-turn).
            Monad.when (CastOffer.withoutExtraTurns offer) $
              State.modify' (\g -> g {GameState.objects = Foldable.foldr (Map.adjust (\o -> o {Object.extraTurnsWithheldFrom = Just caster})) (GameState.objects g) spell})
            pure (maybe (OfferOutcome.Reversed oid name facing (narrows && obligation == CastObligation.Mandatory)) (OfferOutcome.Cast oid) spell)
      case obligation of
        CastObligation.Mandatory -> cast
        CastObligation.Optional -> mayDo oid name facing cast

-- CR 609.1: `body` as the effect of what is resolving. The cause is read BEFORE
-- the body runs, while the resolving ability is surely still an object to read.
caused :: Resolution.Resolution -> Game.Type.Game a -> Game.Type.Game a
caused resolution body = do
  cause <- State.gets (Common.causeOf resolution)
  rolls <- State.gets (Common.rollCauseOf resolution)
  -- Forced, as the log keeps it and a thunk of it would hold the state.
  seq cause (Event.causedBy (Just cause) (Event.rollingFor rolls body))

-- One effect, applied, wrapped in the window CR 607.2a's link is filed from.
--
-- CR 609.1: the one door every instruction of a spell, an ability, a mana
-- ability and a replacement's own effects goes through, so the moves it makes
-- record their cause (Sacred Ground's scenarios).
applyEffectWith :: Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyEffectWith = applyEffectAsOf Nothing

-- applyEffectWith for a change joined to the one before it, told the board the
-- first of them began on (Common.applyClauseStep).
applyEffectAsOf :: Maybe GameState.GameState -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyEffectAsOf began runSubgame resolution chosen effect = caused resolution $ do
  before <- State.gets GameState.exile
  logged <- State.gets (Seq.length . (TurnRegisters.events . GameState.turn))
  -- Read BEFORE the effect runs, as `caused` reads the cause.
  ability <- State.gets (Slots.resolvingAbilityName (Resolution.resolving resolution))
  acquisition <- State.gets (\g -> Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) g (Resolution.source resolution))
  applyOneEffect began runSubgame resolution chosen effect
  State.modify' (Common.recordExiledWith ExileLink.MkExileLink {ExileLink.source = Resolution.source resolution, ExileLink.ability = ability, ExileLink.acquisition = acquisition, ExileLink.chosen = False, ExileLink.controller = Just (Resolution.controller resolution), ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty} before)
  State.modify' (Common.recordCounteredWith (Resolution.source resolution) acquisition logged)
  State.modify' (Common.recordExilePile before)
  -- CR 614.1c: the as-enters effects of what this instruction put onto the
  -- battlefield, before the next instruction reads the board. After the window
  -- above, so what they exile is filed by their own windows.
  runEntryEffects runSubgame (const True)
  -- CR 608.2c: then the shuffles a ForEach pass's searches left for after it.
  Common.runPendingShuffles
  -- CR 614.1a: what a replacement put in a lost game's place, before the next
  -- instruction reads the board. A fence, not a proof: no test loses a player
  -- the game mid-resolution and reads the board after.
  runReplacementEffects runSubgame
  -- CR 608.2c: what this instruction ended or returned.
  Common.observeAction (settleWith runSubgame) (Just (Resolution.resolving resolution))
  -- CR 101.4 / 401.2 / 611.3a: a Topsy Turvy or a Welcome to Australia this
  -- instruction put onto or took off the battlefield, observed before the next
  -- one reads the turn order or a library.
  State.modify' PlayerEffect.sampleStatics
  -- CR 401.6: a revealed top card this instruction covered, re-minted before
  -- the next one can uncover it.
  State.modify' Event.settleShown
  -- CR 603.4: the board this instruction's events left, before the next one
  -- changes it (data/scenarios/trigger's Slaughterhouse Bouncer scenario).
  State.modify' Trigger.fileBoards

-- One effect, applied. `runSubgame` is the injected Runner.
--
-- Every arm evaluating a Quantity views through `effectViewOf resolution gs`
-- (CR 608.2h). Exhaustive: an interpreter, every arm a call into its own
-- Parun.Engine.Resolve.Arms function.
applyOneEffect :: Maybe GameState.GameState -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyOneEffect began runSubgame resolution chosen effect = case effect of
  Effect.DealDamage payload -> Damage.dealDamage runPreventionRiders settleWith runSubgame resolution payload
  Effect.Fight payload -> Damage.fight runPreventionRiders settleWith runSubgame resolution payload
  Effect.ModifyTarget payload -> Damage.modifyTarget began resolution chosen payload
  Effect.ChangeText payload -> Damage.changeText resolution payload
  Effect.AddMana payload -> Damage.addMana resolution payload
  Effect.ActivateManaAbilities payload -> Damage.activateManaAbilities performManaAbility runSubgame resolution payload
  Effect.ActivateWithoutPaying payload -> Damage.activateWithoutPaying performManaAbility runSubgame resolution payload
  Effect.MoveMana payload -> Damage.moveMana (settleWith runSubgame) resolution payload
  Effect.Search payload -> Damage.search (settleWith runSubgame) (whileSearching runSubgame) resolution payload
  Effect.ExileAllGraveyards -> Damage.exileAllGraveyards (settleWith runSubgame) (Resolution.source resolution) (Resolution.controller resolution)
  Effect.ExileHandThenDraw -> Damage.exileHandThenDraw (settleWith runSubgame) (Resolution.controller resolution)
  Effect.Note kind -> Damage.noteFor resolution kind
  Effect.MarkTracker mark -> Damage.markTracker resolution mark
  Effect.RestartGame payload -> Damage.restartGame performHandAction runSubgame resolution payload
  Effect.PlaySubgame payload -> Damage.playSubgame runSubgame (Resolution.resolving resolution) payload
  Effect.ChoosePlayer payload -> Damage.choosePlayer resolution payload
  Effect.ChoosePlayerAtRandom payload -> Damage.choosePlayerAtRandom resolution payload
  Effect.ChooseDamageSource payload -> Damage.chooseDamageSource resolution payload
  Effect.ChooseCastSpell payload -> Damage.chooseCastSpell resolution payload
  Effect.ChoosePermanents payload -> Damage.choosePermanents resolution payload
  Effect.ChooseGroup payload -> Damage.chooseGroup resolution payload
  Effect.RollDie payload -> Damage.rollDieArm proposeDice runSubgame resolution payload
  Effect.Rethrow -> Damage.rethrow throwDice runSubgame (Resolution.resolving resolution) (Resolution.controller resolution)
  Effect.RerollStoredResults payload -> Damage.rerollStoredResults throwDice runSubgame resolution payload
  Effect.FlipCoin payload -> Damage.flipCoinArm settleWith runSubgame resolution chosen payload
  Effect.Guess payload -> Zones.guess resolution chosen payload
  Effect.ControlPlayerNext payload -> Damage.controlPlayerNext resolution payload
  Effect.ControlPlayerThisResolution payload -> Damage.controlPlayerThisResolution (Resolution.controller resolution) (Resolution.legal resolution) payload
  Effect.Destroy payload -> Damage.destroy (settleWith runSubgame) resolution chosen payload
  Effect.Sacrifice payload -> Damage.sacrifice (settleWith runSubgame) resolution chosen payload
  Effect.TurnFaceDown payload -> Damage.turnFaceDown resolution payload
  Effect.TurnFaceUp payload -> Damage.turnFaceUp resolution payload
  Effect.RemoveFromCombat payload -> Damage.removeFromCombat resolution payload
  Effect.BecomesBlocked payload -> Damage.becomesBlocked resolution payload
  Effect.BlockAttacker payload -> Damage.blockAttacker resolution payload
  Effect.JoinAttack payload -> Damage.joinAttack resolution payload
  Effect.ReselectAttack payload -> Damage.reselectAttack resolution payload
  Effect.SwitchBlockers payload -> Damage.switchBlockers (Resolution.legal resolution) payload
  Effect.ExchangeBlocks payload -> Damage.exchangeBlocks (Resolution.legal resolution) payload
  Effect.MoveToZone payload -> Zones.moveToZone (settleWith runSubgame) resolution chosen payload
  Effect.ExchangeZones payload -> Zones.exchangeZones (settleWith runSubgame) resolution payload
  Effect.ExchangeCardZones payload -> Zones.exchangeCardZones (settleWith runSubgame) resolution chosen payload
  Effect.ShuffleIntoLibrary payload -> Zones.shuffleIntoLibrary (settleWith runSubgame) resolution payload
  Effect.SetOwner payload -> Zones.setOwner resolution payload
  Effect.ExchangeOwnership payload -> Zones.exchangeOwnership resolution payload
  Effect.Ante payload -> Zones.ante (settleWith runSubgame) resolution payload
  Effect.PutSticker payload -> Zones.putSticker resolution chosen payload
  Effect.Shuffle payload -> Zones.shuffle Set.empty resolution payload
  Effect.OfferCast payload -> Zones.offerCastArm offerCast runSubgame resolution chosen payload
  Effect.OfferNamedCopy payload -> Zones.offerNamedCopy (offerOutsideCopy runSubgame (Resolution.resolving resolution)) (instructionGatePaid runSubgame resolution) resolution payload
  Effect.OfferNotedCopy payload -> Zones.offerNotedCopy (offerOutsideCopy runSubgame (Resolution.resolving resolution)) resolution payload
  Effect.GrantPlayFromExile payload -> Zones.grantPlayFromExile resolution payload
  Effect.GrantCopyCast payload -> Zones.grantCopyCast resolution payload
  Effect.GrantLookAtExiled payload -> Zones.grantLookAtExiled resolution payload
  Effect.MakePlotted payload -> Zones.makePlotted resolution payload
  Effect.ChangeCommander payload -> Zones.changeCommander resolution payload
  Effect.MakeForetold payload -> Zones.makeForetold resolution payload
  Effect.MakeWarped payload -> Zones.makeWarped resolution payload
  Effect.Heal payload -> Zones.healArm resolution payload
  Effect.ForEach payload -> Zones.forEach (settleWith runSubgame) (Monad.void . Damage.dealBatch runPreventionRiders settleWith runSubgame) applyEffectAsOf memberOffers (announceWith runSubgame (Resolution.resolving resolution) (Resolution.source resolution) (Resolution.controller resolution)) runSubgame resolution chosen payload
  Effect.ForEachNumber payload -> Zones.forEachNumber (settleWith runSubgame) applyLoopBody numberOffers (announceWith runSubgame (Resolution.resolving resolution) (Resolution.source resolution) (Resolution.controller resolution)) runSubgame resolution chosen payload
  Effect.Repeat payload -> Zones.repeatArm applyLoopBody (instructionGatePaid runSubgame resolution) runSubgame resolution chosen payload
  Effect.RepeatIf payload -> Zones.repeatIf applyLoopBody runSubgame resolution chosen payload
  Effect.Discover payload -> Zones.discover applyLoopBody runSubgame resolution chosen payload
  Effect.Draw payload -> Zones.draw (settleWith runSubgame) resolution payload
  Effect.Mill payload -> Zones.mill (settleWith runSubgame) resolution payload
  Effect.Reveal payload -> Zones.reveal resolution chosen payload
  Effect.LookAt payload -> Zones.lookAt resolution chosen payload
  Effect.Arrange payload -> Zones.arrange resolution chosen payload
  Effect.Scry payload -> Zones.scry (settleWith runSubgame) resolution payload
  Effect.Surveil payload -> Zones.surveil (settleWith runSubgame) resolution payload
  Effect.Fateseal payload -> Zones.fateseal resolution payload
  Effect.Clash payload -> Zones.clash resolution payload
  Effect.AsYouCascade payload -> Zones.asYouCascade (applyOneEffect Nothing) runSubgame resolution chosen payload
  Effect.Explore payload -> Zones.explore (settleWith runSubgame) resolution payload
  Effect.Connive payload -> Zones.connive (settleWith runSubgame) resolution payload
  Effect.Discard payload -> Zones.discard (settleWith runSubgame) resolution chosen payload
  Effect.LoseLife payload -> Zones.loseLife (settleWith runSubgame) resolution payload
  Effect.GainLife payload -> Zones.gainLife (settleWith runSubgame) resolution payload
  Effect.ExchangeLifeTotals payload -> Zones.exchangeLifeTotals (settleWith runSubgame) resolution payload
  Effect.ExchangeValues payload -> Zones.exchangeValues (settleWith runSubgame) resolution payload
  Effect.SetLifeTotal payload -> Zones.setLifeTotal (settleWith runSubgame) resolution payload
  Effect.LoseGame payload -> Zones.loseGame resolution payload
  Effect.WinGame payload -> Zones.winGame resolution payload
  Effect.ResetCommanderTax payload -> Zones.resetCommanderTax resolution payload
  Effect.AddCompanions names -> Objects.addCompanions resolution names
  Effect.GiveFromOutsideTheGame given -> Objects.giveFromOutsideTheGame resolution given
  Effect.BecomeStartingPlayer payload -> Damage.becomeStartingPlayer resolution payload
  Effect.RemoveCommanderDamage payload -> Zones.removeCommanderDamage resolution payload
  Effect.RemoveFromGame payload -> Zones.removeFromGame resolution payload
  Effect.DrawGame -> Zones.drawGame (Resolution.source resolution) (Resolution.controller resolution)
  Effect.WinnerWinsMatch -> Zones.winnerWinsMatch
  Effect.RedistributeLifeTotals -> Zones.redistributeLifeTotals (settleWith runSubgame) (Resolution.source resolution) (Resolution.controller resolution)
  Effect.IncreaseSpeed payload -> Zones.increaseSpeed resolution payload
  Effect.SetCoolness payload -> Zones.setCoolness resolution payload
  Effect.DecreaseSpeed payload -> Zones.decreaseSpeed resolution payload
  Effect.PlayerSacrifices payload -> Zones.playerSacrifices (settleWith runSubgame) resolution payload
  Effect.Vote payload -> Zones.vote resolution payload
  Effect.Bid payload -> Zones.bid resolution payload
  Effect.Create payload -> Objects.create (settleWith runSubgame) resolution chosen payload
  Effect.Conjure payload -> Objects.conjure (settleWith runSubgame) resolution chosen payload
  Effect.CreateCopy payload -> Objects.createCopy (settleWith runSubgame) resolution chosen payload
  Effect.BecomeCopy payload -> Objects.becomeCopy resolution chosen payload
  Effect.CopyStackObject payload -> Objects.copyStackObjectArm resolution payload
  Effect.SetX payload -> Objects.setX resolution payload
  Effect.ChooseNewTargets payload -> Objects.chooseNewTargets resolution payload
  Effect.ChangeTargets payload -> Objects.changeTargets resolution payload
  Effect.ArmDelayedTrigger payload -> Objects.armDelayedTrigger resolution payload
  Effect.Replace payload -> Objects.replace resolution payload
  Effect.PreventNextDamage payload -> Objects.preventNextDamage resolution payload
  Effect.LaterPayment payload -> Objects.laterPayment resolution payload
  Effect.PreventAllDamage payload -> Objects.preventAllDamage resolution payload
  Effect.NextDamageInstance payload -> Objects.nextDamageInstance resolution payload
  Effect.RedirectDamage payload -> Objects.redirectDamage resolution payload
  Effect.SkipPhase payload -> Objects.skipPhase resolution payload
  Effect.AffectPlayers payload -> Objects.affectPlayers resolution payload
  Effect.RequireBlock payload -> Objects.requireBlock resolution payload
  Effect.Prohibit payload -> Objects.prohibit resolution payload
  Effect.ForbidAttack payload -> Objects.forbidAttack resolution payload
  Effect.ForbidBeingBlocked payload -> Objects.forbidBeingBlocked resolution payload
  Effect.WaiveRule payload -> Objects.waiveRule resolution payload
  Effect.RequireAttack payload -> Objects.requireAttack resolution payload
  Effect.CreateEmblem payload -> Objects.createEmblem resolution payload
  Effect.LoseEmblem ref -> Objects.loseEmblem resolution ref
  Effect.BecomeMonarch payload -> Objects.becomeMonarch resolution payload
  Effect.TakeTheInitiative payload -> Objects.takeTheInitiative resolution payload
  Effect.Designate payload -> Objects.designate resolution payload
  Effect.SetClassLevel payload -> Objects.setClassLevel (Resolution.legal resolution) payload
  Effect.Undesignate payload -> Objects.undesignate resolution payload
  Effect.SetHalfLocked payload -> Objects.setHalfLocked resolution payload
  Effect.BecomeProtector payload -> Objects.becomeProtector (Resolution.controller resolution) (Resolution.legal resolution) payload
  Effect.CounterAndMark payload -> Objects.counterAndMark (Resolution.controller resolution) (Resolution.legal resolution) payload
  Effect.Specialize payload -> Objects.specialize resolution payload
  Effect.Combine payload -> Objects.combine resolution payload
  Effect.Mentor payload -> Objects.mentor resolution payload
  Effect.Exploit -> Objects.exploit (settleWith runSubgame) resolution
  Effect.GiveGift -> Objects.giveGift (Resolution.controller resolution)
  Effect.ItBecomes payload -> Objects.itBecomes payload
  Effect.Attach payload -> Objects.attach resolution payload
  Effect.AttachAsThoughCreature payload -> Objects.attachAsThoughCreature (Resolution.source resolution) (Resolution.legal resolution) payload
  Effect.AttachTarget payload -> Objects.attachTarget resolution payload
  Effect.AttachTargetToEach payload -> Objects.attachTargetToEach resolution payload
  Effect.AttachBound payload -> Objects.attachBound resolution payload
  Effect.AttachAll payload -> Objects.attachAll resolution chosen payload
  Effect.Unattach payload -> Objects.unattach resolution chosen payload
  Effect.Host payload -> Objects.hostAtSource resolution chosen payload
  Effect.ExileHaunting payload -> Objects.exileHaunting (settleWith runSubgame) resolution payload
  Effect.Counter payload -> Counters.counter (settleWith runSubgame) resolution payload
  Effect.ResolveSpell payload -> Counters.resolveSpell runSubgame resolution payload
  Effect.PutCounters payload -> Counters.putCounters (settleWith runSubgame) resolution chosen payload
  Effect.Divide payload -> Counters.divide resolution payload
  Effect.PutCountersFrom payload -> Counters.putCountersFrom (settleWith runSubgame) resolution payload
  Effect.PutCounterOfEachKind payload -> Counters.putCounterOfEachKind (settleWith runSubgame) resolution chosen payload
  Effect.ChooseCardName payload -> Counters.chooseCardName resolution payload
  Effect.ChooseQuality payload -> Counters.chooseQuality resolution payload
  Effect.FromOutsideTheGame payload -> Counters.fromOutsideTheGame (Resolution.source resolution) (Resolution.controller resolution) payload
  Effect.ExileThisSpell -> Counters.exileThisSpell (settleWith runSubgame) (Resolution.resolving resolution)
  Effect.RemoveCounters payload -> Counters.removeCounters resolution payload
  Effect.RemoveCountersAmong payload -> Counters.removeCountersAmong resolution payload
  Effect.MoveCounters payload -> Counters.moveCounters (settleWith runSubgame) resolution payload
  Effect.Proliferate payload -> Counters.proliferate (settleWith runSubgame) resolution payload
  Effect.Bolster payload -> Counters.bolster resolution payload
  Effect.Adapt payload -> Counters.adapt resolution payload
  Effect.Earthbend payload -> Counters.earthbendArm applyEffectWith runSubgame resolution chosen payload
  Effect.Airbend payload -> Counters.airbend applyEffectWith runSubgame resolution chosen payload
  Effect.Assimilate payload -> Counters.assimilate applyEffectWith runSubgame resolution chosen payload
  Effect.Firebend payload -> Counters.firebend applyEffectWith runSubgame resolution chosen payload
  Effect.Amass payload -> Counters.amass (settleWith runSubgame) resolution payload
  Effect.Blight payload -> Counters.blight resolution payload
  Effect.TemptWithTheRing -> Counters.temptWithTheRing (Resolution.controller resolution)
  Effect.OpenAttraction -> Counters.openAttraction (settleWith runSubgame) (Resolution.controller resolution)
  Effect.RollToVisit -> rollToVisit runSubgame (Resolution.controller resolution)
  Effect.Assemble payload -> Counters.assemble (settleWith runSubgame) resolution payload
  Effect.Reassemble payload -> Counters.reassemble applyEffectWith runSubgame resolution chosen payload
  Effect.Crank -> Counters.crank (Resolution.controller resolution)
  Effect.Planeswalk p -> Counters.planeswalk resolution p
  Effect.ChaosEnsues ref -> Counters.chaosEnsues resolution ref
  Effect.RollPlanarDie -> Counters.rollPlanarDie (throwRecorded runSubgame) (Resolution.controller resolution)
  Effect.Abandon -> Counters.abandon (Resolution.source resolution)
  Effect.ResetModes -> Counters.resetModes (Resolution.resolving resolution)
  Effect.SetInMotion ref -> Counters.setInMotion resolution ref
  Effect.ClaimPrize -> Counters.claimPrize (Resolution.controller resolution)
  Effect.Forage -> Counters.forage (settleWith runSubgame) resolution
  Effect.Populate mSlot -> Counters.populate (settleWith runSubgame) (Resolution.resolving resolution) (Resolution.controller resolution) mSlot
  Effect.TimeTravel -> Counters.timeTravel (Resolution.resolving resolution) (Resolution.controller resolution)
  Effect.HoldTurnEffect -> Counters.holdTurnEffect resolution
  Effect.Recruit -> Counters.recruit (settleWith runSubgame) (Resolution.controller resolution)
  Effect.Learn -> Counters.learn (settleWith runSubgame) resolution
  Effect.Cloak payload -> Counters.cloak (settleWith runSubgame) resolution chosen payload
  Effect.ManifestDread payload -> Counters.manifestDread (settleWith runSubgame) resolution payload
  Effect.Venture payload -> Counters.venture (Resolution.controller resolution) payload
  Effect.GainPlayerCounters payload -> Counters.gainPlayerCounters resolution payload
  Effect.RemovePlayerCounters payload -> Counters.removePlayerCounters resolution payload
  Effect.PayAny payload -> Counters.payAny (settleWith runSubgame) (payManaUnits runSubgame (Resolution.legal resolution) (Resolution.source resolution)) resolution payload
  Effect.ChooseNumber payload -> Counters.chooseNumber resolution payload
  Effect.ChooseCounterKind payload -> Counters.chooseCounterKind resolution payload
  Effect.BindAmount payload -> Counters.bindAmount resolution payload
  Effect.BindPlayers payload -> Counters.bindPlayers resolution payload
  Effect.BindObjects payload -> Counters.bindObjects resolution chosen payload
  Effect.BindLeaders payload -> Counters.bindLeaders resolution payload
  Effect.Tap payload -> Counters.tap resolution chosen payload
  Effect.Untap payload -> Counters.untap resolution chosen payload
  Effect.Detain payload -> Counters.detain resolution payload
  Effect.Goad ref named -> Counters.goad resolution ref named
  Effect.TriggerAbilityOf payload -> Objects.triggerAbilityOf resolution payload
  Effect.ChooseSides payload -> Counters.chooseSides resolution payload
  Effect.Pair payload -> Counters.pair resolution chosen payload
  Effect.DoesNotUntapNext payload -> Counters.doesNotUntapNext resolution payload
  Effect.ReturnDuringNextUntap ref -> Counters.returnDuringNextUntap resolution ref
  Effect.Transform payload -> Counters.transform resolution chosen payload
  Effect.Convert payload -> Counters.convert resolution chosen payload
  Effect.Flip payload -> Counters.flipArm resolution payload
  Effect.Meld payload -> Counters.meld (settleWith runSubgame) resolution payload
  Effect.PhaseOut payload -> Counters.phaseOut resolution payload
  Effect.AddPhases payload -> Counters.addPhases (Resolution.controller resolution) payload
  Effect.AddStep payload -> Counters.addStep payload
  Effect.EndTurn -> Counters.endTurn runDamageRewriteEffect runReplacementEffects runSubgame
  Effect.EndCombatPhase -> Counters.endCombatPhase runDamageRewriteEffect runReplacementEffects runSubgame
  Effect.GainControl payload -> Counters.gainControl resolution payload
  Effect.ExchangeControl payload -> Counters.exchangeControl resolution payload
  Effect.TakeExtraTurn payload -> Counters.takeExtraTurnArm resolution payload
  Effect.ReverseTurnOrder -> Counters.reverseTurnOrder

-- The no-subgame executor, for a test that drives one effect directly: a
-- PlaySubgame resolves as a draw here (see noSubgame).
applyEffect :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyEffect resolving source controller legal = applyEffectWith Common.noSubgame Resolution.MkResolution {Resolution.resolving = resolving, Resolution.source = source, Resolution.controller = controller, Resolution.legal = legal}

-- CR 615.5: run the additional effect of every prevention that has just been
-- applied. Every caller runs it before the board can be observed and before the
-- next state-based action check, so a creature a rider saves does not die to
-- CR 704.5g first. Emptied BEFORE the riders run, so a rider whose own damage
-- is prevented appends to a fresh queue instead of being re-run here.
runPreventionRiders :: Runner.Runner -> Game.Type.Game ()
runPreventionRiders runSubgame = do
  queued <- State.gets (StoredEffects.pendingPreventionRiders . GameState.stored)
  State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingPreventionRiders = Seq.empty}})
  Foldable.traverse_ (runPreventionRider runSubgame) queued

-- One queued prevention's additional effect. Its amounts, Binding.eventAmount
-- (prevented) and Binding.offeredDamage (what CR 615.12 may have let through),
-- are published through Scratch.ambientAmounts rather than bound onto an
-- object, because the shielded recipient may be a PLAYER. Restored rather than
-- cleared, so this cannot clobber an outer amount.
--
-- `resolving` and `source` are both the rider's own source (CR 113.7). Every
-- slot the rider names is treated as a LEGAL target, Common.preventionRider
-- having stored only those CR 608.2b left.
--
-- An optional rider asks its controller before each run (CR 608.2d), unless its
-- instructions cannot be carried out at all
-- (channel-harm-prevents-damage-from-sources-you-do-not-control-and-redirects-it).
-- The elided run's value is unobservable.
runPreventionRider :: Runner.Runner -> Prevention.Prevention -> Game.Type.Game ()
runPreventionRider runSubgame prevention = Foldable.for_ (Prevention.rider prevention) $ \rider ->
  Foldable.for_ (preventionRuns rider prevention) $ \(damagers, recipients, (amount, offered)) -> do
    was <- State.gets (Scratch.ambientAmounts . GameState.scratch)
    State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.ambientAmounts = Map.insert Binding.eventAmount (toInteger amount) (Map.insert Binding.offeredDamage (toInteger offered) was)}})
    let targets = Map.insert Binding.became recipients (Map.insert Binding.preventedDamageSource (Set.map Recipient.ToObject damagers) (PreventionRider.targets rider))
        src = PreventionRider.source rider
        controller = PreventionRider.controller rider
    runs <- case PreventionRider.obligation rider of
      RiderObligation.Mandatory -> pure True
      RiderObligation.Optional -> do
        gs <- State.get
        if Common.clauseIsImpossible Feasibility.AsOption (Resolution.ofSource src controller targets) gs (Mint.mandatory (PreventionRider.effects rider))
          then pure False
          else (== OptionalDecision.Exercises) <$> Game.choose (Prompt.ChoosePreventionRider (Decide.deciderFor controller gs) controller src damagers amount)
    Monad.when runs (runRider runSubgame targets rider)
    State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.ambientAmounts = was}})

-- The runs runPreventionRider makes of one rider, each as the sources and the
-- recipients it covers, and what was prevented and offered between them. One
-- run for the whole application (Phantom Wurm's ruling, 2022-12-08), but one
-- per source where the text says "if a source would deal damage"
-- (PreventionRider.eachSource) or the rider names the source, and one per
-- recipient where the rider names the recipient (CR 615.5;
-- docs/decisions/how-many-times-a-preventions-additional-effect-runs.md).
-- Ascending by source and then by recipient.
--
-- The Binding.became binding shadows one a triggered installer snapshotted into
-- a floating rider's targets; no such rider in data/cards/ reads one
-- (2026-12-22).
--
-- (phantom-wurm-loses-one-counter-to-two-blockers,
-- nine-lives-prevents-damage-to-you-and-counts-each-source,
-- vigor-prevents-damage-to-each-other-creature-you-control-and-counts-each-one-s-own-share)
preventionRuns :: PreventionRider.PreventionRider -> Prevention.Prevention -> [(Set.Set ObjectId.ObjectId, Set.Set Recipient.Recipient, (Natural.Type.Natural, Natural.Type.Natural))]
preventionRuns rider prevention =
  let names slot = Foldable.any (Map.member slot . Slots.slotsOf) (PreventionRider.effects rider)
      splitsSources = PreventionRider.eachSource rider || names Binding.preventedDamageSource
      splitsRecipients = names Binding.became
      merge (d1, r1, (a1, o1)) (d2, r2, (a2, o2)) = (d1 <> d2, r1 <> r2, (a1 + a2, o1 + o2))
   in Map.elems . Map.fromListWith merge $ do
        (damager, share) <- Map.toList (Map.intersectionWith (Map.intersectionWith (,)) (Prevention.amounts prevention) (Prevention.offered prevention))
        (recipient, both) <- Map.toList share
        pure
          ( (Monad.guard splitsSources *> Just damager, Monad.guard splitsRecipients *> Just recipient),
            (Set.singleton damager, Set.singleton recipient, both)
          )

-- CR 116.2c: what a paid Parun.Engine.LaterPayment row runs. `source` is both
-- resolving and source (CR 113.7), and every slot is treated as a legal target,
-- CR 608.2b having been applied when the row was stored.
runLaterPayment :: Runner.Runner -> PreventionRider.PreventionRider -> Game.Type.Game ()
runLaterPayment runSubgame payoff = runRider runSubgame (PreventionRider.targets payoff) payoff

-- CR 615.5 / 609.1: a rider's effects, performed as the installing spell's or
-- ability's instruction (Common.causeOf keeps the PreventionRider.kind this
-- cause carries), though that object left the stack
-- (docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md).
runRider :: Runner.Runner -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PreventionRider.PreventionRider -> Game.Type.Game ()
runRider runSubgame targets rider =
  let src = PreventionRider.source rider
      controller = PreventionRider.controller rider
   in Event.causedBy (Just (Cause.MkCause controller src Nothing (PreventionRider.kind rider))) $
        Monad.void (runCarrying runSubgame src controller Map.empty targets (PreventionRider.effects rider))

-- CR 307.5: run the effects of the sorcery-timed special action `source`
-- grants, `pid` being CR 109.5's "you", without the stack (CR 116.1). The first
-- such grant: no printing prints two.
runSorcerySpeedAction :: Runner.Runner -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
runSorcerySpeedAction runSubgame pid source = do
  gs <- State.get
  case ( do
           SpecialAction.PerformAsASorcery effects <- Projection.specialActionsOf source gs
           pure effects
       ) of
    effects : _ -> Monad.void (runCarrying runSubgame source pid Map.empty Map.empty effects)
    [] -> pure ()

-- Keyword.SuperHaste's special action, without the stack (CR 116.1). The debt is
-- "if you do": a card that reached no battlefield, by a replacement or a
-- prohibition, owes nothing.
runSuperHaste :: Runner.Runner -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
runSuperHaste runSubgame pid card = do
  before <- State.get
  Monad.when (SuperHaste.canEnter Map.empty pid card before) $ do
    bound <- runCarrying runSubgame card pid Map.empty (Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject card))) [Keyword.superHasteEntry]
    after <- State.get
    let entered = filter (\oid -> Set.member oid (GameState.battlefield after)) (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Map.lookup Keyword.superHasteSlot bound)))
    Foldable.for_ entered $ \oid ->
      runCarrying runSubgame oid pid Map.empty Map.empty (Keyword.superHasteDebt (ProjectedCharacteristics.manaCost (Projection.project card before)))

-- CR 707.10: a StoredEffects.copyCasts row's "if you cast a spell this way,
-- copy this ability if ...", run as the spell it allowed becomes cast
-- (CR 601.2i), and no delayed triggered ability (CR 603.7). The ability is
-- copied off Snapshots.stackArchive; the condition is asked of the row's source
-- then (Discord, Lord of Disharmony's scenarios).
recopyAbility :: Runner.Runner -> ActiveCopyCast.ActiveCopyCast -> Game.Type.Game ()
recopyAbility runSubgame row = Foldable.for_ (ActiveCopyCast.recopy row) $ \condition -> do
  gs <- State.get
  let permission = ActiveCopyCast.permission row
      source = ExilePlayPermission.source permission
      holder = ExilePlayPermission.player permission
      copyIt =
        CopyStackObject.MkCopyStackObject
          { CopyStackObject.ref = ObjectRef.InSlot Binding.thisAbility,
            CopyStackObject.targets = CopyTargets.Copied,
            CopyStackObject.quantity = Quantity.Type.Literal 1,
            CopyStackObject.copier = PlayerRef.Relative PlayerRelation.You,
            CopyStackObject.exceptions = [],
            CopyStackObject.slot = Nothing,
            CopyStackObject.carrier = Nothing,
            CopyStackObject.chapter = Nothing
          }
  Monad.when (Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just holder) source) gs source condition) $
    Monad.void (runCarrying runSubgame source holder Map.empty (Map.singleton Binding.thisAbility (Set.singleton (Recipient.ToObject (ActiveCopyCast.ability row)))) [Effect.CopyStackObject copyIt])

-- CR 614.1c: run the effects of every as-enters rewrite that has applied and
-- not run yet. Emptied before the effects run. Only the effects `which` admits
-- run; the rest wait, held out of the queue while those run so that no drain
-- nested in them runs them inside the batch, and are queued again after, in
-- order
-- (cr-614-12-rise-of-the-dark-realms-judges-both-arbors-around-an-as-enters-bodyguard).
--
-- EntryRun.AsEnters' effects run as each rewrite applies, inside the entry
-- loop, so that CR 616.1f's next search reads the permanent as they left it
-- (deadpool-trading-card-enters-with-the-counters-of-spike-feeder-s-text-box),
-- and so do a batch's members in turn (CR 616.1g).
--
-- EntryRun.Alongside's run in the entry's event once it is recorded
-- (Event.runAlongside).
--
-- EntryRun.ThenByPutter's follow the whole event (CR 614.12, 616.1), so they
-- run once the batch has entered
-- (cr-614-12-splendid-reclamation-s-two-lands-are-both-replaced-before-either-sacrifice)
-- and only once no event is open: a drain inside an outer bracket leaves them
-- for the drain after the outermost bracket closes, each then its own event
-- (docs/decisions/what-follows-a-replaced-entry-is-its-own-event.md;
-- cr-603-2c-natural-balance-s-sacrifices-are-two-gitrog-events).
--
-- applyEffectWith runs it as each instruction finishes, so a later instruction
-- of the same resolution reads the board the effects left (CR 608.2h;
-- data/scenarios/face-down's "the reanimated Ixidron's power is read").
-- Parun.Engine.Engine.performSettle runs it for every other road onto the
-- battlefield, before the SBA pass and the trigger scan.
runEntryEffects :: Runner.Runner -> (EntryRun.EntryRun -> Bool) -> Game.Type.Game ()
runEntryEffects runSubgame which = do
  open <- State.gets Event.eventOpen
  let runs run = which run && (run /= EntryRun.ThenByPutter || not open)
  (drained, waiting) <- State.gets (Seq.partition (runs . PendingEntryEffect.run) . StoredEffects.pendingEntryEffects . GameState.stored)
  onBattlefield <- State.gets GameState.battlefield
  let setQueue q gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingEntryEffects = q}}
      -- CR 614.6: an entry a redirect took brings nothing with it.
      queued = Seq.filter (\pending -> PendingEntryEffect.run pending /= EntryRun.Alongside || Set.member (PendingEntryEffect.object pending) onBattlefield) drained
  State.modify' (setQueue Seq.empty)
  -- CR 603.4 / 614.12: the effects are part of the entry, so a board their own
  -- instructions file (Trigger.fileBoards) is dropped: the siblings are still
  -- held off the battlefield. The filing after the drain stands
  -- (data/scenarios/trigger's Battering Krasis scenario).
  filed <- State.gets (Snapshots.boardAfterEvent . GameState.snapshots)
  Foldable.traverse_ (runEntryEffect runSubgame) queued
  State.modify' (\gs -> setQueue (waiting <> StoredEffects.pendingEntryEffects (GameState.stored gs)) gs)
  State.modify' (\gs -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAfterEvent = filed}})

-- One entered permanent's as-enters effects, in printed order.
--
-- `resolving` and `source` are both the permanent (CR 113.7). The slot maps
-- hold Binding.triggerSource alone, a static ability targeting nothing
-- (CR 115.10a).
--
-- CR 107.3m: an X these effects read is the one announced for the spell that
-- became the permanent, bound on the permanent only while they run, since its
-- own X is 0.
runEntryEffect :: Runner.Runner -> PendingEntryEffect.PendingEntryEffect -> Game.Type.Game ()
runEntryEffect runSubgame pending = do
  let oid = PendingEntryEffect.object pending
      setX value gs = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.alter (const value) Binding.variableX (Object.bindings o)}) oid (GameState.objects gs)}
  entering <- State.gets (Game.lookupObject oid)
  let announced = entering >>= Object.announcedX
      before = entering >>= Map.lookup Binding.variableX . Object.bindings
  Foldable.for_ announced $ \n -> State.modify' (setX (Just (Binding.toAmount n)))
  -- CR 614.12: what entered in the same event is held off the battlefield while
  -- as-enters effects run. CR 614.12a: the permanent itself is a subject with
  -- no origin to restore, so a choice among permanents can't name it.
  outer <- State.gets (Scratch.enteringBeside . GameState.scratch)
  outerSubjects <- State.gets (Scratch.enteringSubjects . GameState.scratch)
  beside <- State.gets (Common.enteredBeside oid)
  -- CR 614.1a: the other runs' effects follow the entry, so the
  -- permanent and its batch are on the battlefield for them (Land
  -- Equilibrium's ruling, 2009-10-01;
  -- cr-614-12-rise-of-the-dark-realms-s-sacrifice-sees-ashaya-s-batch-mate).
  -- The permanent's own line is a fence: Effect.PlayerSacrifices' candidates
  -- ignore Scratch.enteringSubjects.
  let (held, subjects) = case PendingEntryEffect.run pending of
        EntryRun.AsEnters -> (Set.union outer beside, Map.insert oid Nothing outerSubjects)
        EntryRun.Alongside -> (outer, outerSubjects)
        EntryRun.ThenByPutter -> (outer, outerSubjects)
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringBeside = held, Scratch.enteringSubjects = subjects}})
  Monad.void (runCarrying runSubgame oid (PendingEntryEffect.controller pending) (Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject oid))) Map.empty (PendingEntryEffect.effects pending))
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringBeside = outer, Scratch.enteringSubjects = outerSubjects}})
  Foldable.for_ announced $ \_ -> State.modify' (setX before)
  -- CR 508.4: EntryRewrite.EntersAttacking. An effect's own rider (a mobilize
  -- token, a ninja) cleared the flag, met or failed (CR 508.4e); skipped for a
  -- creature a second row already put in combat, since it enters attacking
  -- once.
  attacking <- State.gets (Map.member oid . Combat.Type.attackers . TurnRegisters.combat . GameState.turn)
  Monad.when (PendingEntryEffect.attacking pending && not attacking) (Combat.putOntoBattlefieldAttacking AttackChoice.Any oid)
  State.modify' (Trigger.resampleEntry oid)

-- CR 614.1a: run the effects a replacement put in an event's place. Emptied
-- before the effects run, so an effect whose own damage is replaced appends to
-- a fresh queue instead of being re-run here.
--
-- For damage, every caller runs it BEFORE runPreventionRiders and before the
-- next state-based action check: the replaced event and the rest of its batch
-- were simultaneous (CR 608.2f, 614.6). A destruction's drains inside its own
-- event instead (Event.destroyIn, Sba.checkOnce). For a loss of the game or a
-- draw, it runs after each draw of a sequence (CR 614.11a), after each resolved
-- instruction and in every settle before priority; a loss a state-based action
-- check meets runs inside that check instead (Sba.performStateBasedActions'
-- `instead`). The queue is empty at every priority window.
runReplacementEffects :: Runner.Runner -> Game.Type.Game ()
runReplacementEffects runSubgame = do
  -- A loyalty that counts permanents pays them out first, for damage before any
  -- state-based action (B.O.B.'s ruling of 2020-02-29).
  Event.settleLoyalty (settleWith runSubgame)
  queued <- State.gets (StoredEffects.pendingReplacementEffects . GameState.stored)
  State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingReplacementEffects = Seq.empty}})
  Foldable.traverse_ (runDamageRewriteEffect runSubgame) queued

-- The Parun.Types.Settle every road below Resolve takes from a resolution.
settleWith :: Runner.Runner -> Settle.Settle
settleWith runSubgame =
  Settle.MkSettle
    { Settle.queued = runReplacementEffects runSubgame,
      Settle.entryEffects = runEntryEffects runSubgame,
      Settle.throwRecorded = Just (throwRecorded runSubgame),
      Settle.rollDie = rollOne runSubgame,
      Settle.reflipWindow = reflipWindow runSubgame,
      Settle.observed = Common.observeAction (settleWith runSubgame) Nothing,
      Settle.entering = \_ -> pure (),
      Settle.scrycast = \pid looked -> do
        offered <- keywordCasts (\keyword -> case keyword of Keyword.Type.Scrycast cost -> Just cost; _ -> Nothing) looked
        offerKeywordCasts runSubgame pid offered,
      Settle.proliferate = \source pid times -> Monad.void (Common.inTurn (List.genericReplicate times (Common.proliferate (settleWith runSubgame) source pid))),
      Settle.payMana = offerMana runSubgame
    }

-- CR 608.2g: offer `payer` as one cost the prices these objects' effects put on
-- what they are doing, and whether they paid; no price asks nothing. Not asked
-- of a player who can't pay (CR 118.3) or has left the game (CR 800.4f); a
-- payment that fails returns them to the choice (CR 734.1).
--
-- Each price paid is a tax of its object's controller's, and the whole unpaid is
-- a cost not paid, asked or not:
-- docs/decisions/what-a-tax-is-and-who-did-not-pay-the-1.md.
offerMana :: Runner.Runner -> PayOffer.PayOffer -> PlayerId.PlayerId -> [(ObjectId.ObjectId, ManaCost.ManaCost)] -> Game.Type.Game Bool
offerMana runSubgame offer payer prices = case prices of
  [] -> pure True
  (source, _) : _ -> do
    began <- State.get
    let price = ManaCost.MkManaCost (foldMap (ManaCost.unwrap . snd) prices)
        cost = Cost.Type.MkCost (Just price) []
        subject = PaymentSubject.ForNeither Nothing ManaNarrowing.none
        playing = Foldable.elem payer (Game.stillPlaying began)
        added = Cost.pricedBy began prices
        attempt failed = do
          gs <- State.get
          decision <-
            if playing && Cost.canPay subject payer source cost gs
              then Game.choose (Prompt.ChooseToPay (Decide.deciderFor payer gs) payer source offer cost Seq.empty)
              else pure PaymentDecision.Declines
          if decision == PaymentDecision.Declines
            then pure False
            else do
              (paid, answers) <- payGateCost runSubgame (PaymentMoment.DuringResolution Seq.empty False) Map.empty subject payer source cost
              Common.payAgain failed answers paid Maybe.isJust attempt
        declined who = GameEvent.CostAnswered (CostAnswered.MkCostAnswered payer who (CostAnswer.Declined (CostAdjustments.Engine.applyAdjustments CostAdjustments.Engine.noAdjustments price)))
    paid <- attempt Set.empty
    if paid
      then State.modify' (Event.recordTaxes payer (Foldable.sum added) added)
      else Monad.when playing (Foldable.for_ (Projection.controllerWithLastKnown source began) (State.modify' . Event.recordEvent . declined))
    pure paid

-- The alternative costs `costOf` reads off the keywords of these library cards
-- (CR 613.1f), each with the keyword offering it and the cards having it.
--
-- Unprinted: two such costs among the cards one offer covers, whose casts the
-- player could then order only cost by cost.
keywordCasts :: (Keyword.Type.Keyword -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)) -> [ObjectId.ObjectId] -> Game.Type.Game [(Keyword.Type.Keyword, Cost.Type.Cost Keyword.Type.Keyword, [ObjectId.ObjectId])]
keywordCasts costOf oids =
  State.gets $ \gs ->
    let having =
          Map.fromListWith (flip (<>)) $ do
            oid <- oids
            keyword <- Map.keys (Projection.keywordsOf oid gs)
            pure (keyword, [oid])
     in Maybe.mapMaybe (\(keyword, named) -> fmap (\cost -> (keyword, cost, named)) (costOf keyword)) (Map.toAscList having)

-- CR 608.2g / 118.9: offer `pid` the casts a keyword allows during what they
-- are doing, each for the keyword's cost. Timing is waived as the offer waives
-- it, and only `pid` is asked.
offerKeywordCasts :: Runner.Runner -> PlayerId.PlayerId -> [(Keyword.Type.Keyword, Cost.Type.Cost Keyword.Type.Keyword, [ObjectId.ObjectId])] -> Game.Type.Game ()
offerKeywordCasts runSubgame pid offered =
  Foldable.for_ offered $ \(keyword, cost, named) -> do
    gs <- State.get
    let offer =
          CastOffer.MkCastOffer
            { CastOffer.transformed = False,
              CastOffer.withoutPayingManaCost = False,
              CastOffer.payingInstead = Just (InsteadCost.Stated cost),
              CastOffer.payingManaValue = Nothing,
              CastOffer.spending = ManaSpending.AsProduced,
              CastOffer.restriction = Nothing,
              CastOffer.offeredBy = Just keyword,
              CastOffer.faceDown = Nothing,
              CastOffer.payableFromSpent = False,
              CastOffer.reduction = 0,
              CastOffer.additionalMana = Nothing,
              CastOffer.x = Nothing,
              CastOffer.additionalModes = 0,
              CastOffer.withoutExtraTurns = False
            }
    -- Read by CastOffer.restriction alone, which this offer leaves out.
    Foldable.for_ (Maybe.listToMaybe named) $ \source ->
      offerCast runSubgame (Projection.sourceContext gs (Just pid) source) (\_ _ -> Nothing) (\_ _ _ -> True) named pid CastObligation.Optional PermissionVerb.Cast Nothing CastRepetition.AnyNumber False offer

-- What `pid` may do as they search their own library, `portion` of it or the
-- whole, before finding any card: as the search begins, cast the bottom card
-- for its reverse miracle cost (Sunimret, whatever the portion: its rulings of
-- 2019-11-12), then cast cards (CR 601.3) and activate library ninjutsu, in any
-- order. `continuing` is CR 701.23h's search already begun, which once it has
-- found a card is too late for ninjutsu (Panglacial Shinobi's ruling of
-- 2024-11-08).
--
-- Answers how the cards searched read once an attacker has been shuffled in: a
-- shown card is a new object (CR 701.20d), and the attacker is among them
-- (docs/decisions/what-a-search-covers-once-library-ninjutsu-has-shuffled-the-library.md).
whileSearching :: Runner.Runner -> Maybe OpenSearch.OpenSearch -> Maybe (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> Game.Type.Game (Set.Set ObjectId.ObjectId -> Set.Set ObjectId.ObjectId)
whileSearching runSubgame continuing portion pid = do
  Monad.when (Maybe.isNothing continuing) $ do
    bottom <- State.gets (Maybe.maybeToList . Maybe.listToMaybe . reverse . Game.cardsIn Zone.Library pid)
    offered <- keywordCasts (\keyword -> case keyword of Keyword.Type.ReverseMiracle cost -> Just cost; _ -> Nothing) bottom
    offerKeywordCasts runSubgame pid offered
  let activating dropped failed followed = do
        Cast.castWhileSearching (fmap followed portion) (performManaAbility runSubgame) pid
        before <- State.get
        let offers = if Foldable.any (not . Set.null . OpenSearch.found) continuing then Map.empty else Map.withoutKeys (Activatable.whileSearching (fmap followed portion) pid before) dropped
        case NonEmpty.nonEmpty (Map.keys offers) of
          Nothing -> pure followed
          Just candidates -> do
            choice <- Game.choose (Prompt.ActivateWhileSearching (Decide.deciderFor pid before) pid candidates)
            case choice >>= \oid -> fmap ((,) oid) (Map.lookup oid offers) of
              Nothing -> pure followed
              Just (oid, ability) -> do
                (completed, answered) <- Replay.recording (Activate.activateAbility Nothing (const False) (performManaAbility runSubgame) pid oid ability)
                after <- State.get
                case completed of
                  Just _ -> activating dropped Set.empty (shuffledInto before after . followed)
                  -- CR 734.1: taken back, so it may be tried again; the same
                  -- answers failing twice drop the card.
                  Nothing
                    | Set.member (oid, answered) failed -> activating (Set.insert oid dropped) failed followed
                    | otherwise -> activating dropped (Set.insert (oid, answered) failed) followed
      -- The same cards under the ids a shuffle gave them, and the arrivals.
      shuffledInto before after searched =
        let cards gs = Set.fromList (Game.zoneMembers Zone.Library pid gs)
            reminted = Maybe.mapMaybe (\x -> fmap ((,) x) (Map.lookup x (Snapshots.lastKnown (GameState.snapshots after)) >>= LastKnown.remintedAs)) (Set.toAscList (cards before))
            arrived = Set.difference (Set.difference (cards after) (cards before)) (Set.fromList (fmap snd reminted))
         in Set.union arrived (Set.map (\x -> Maybe.fromMaybe x (lookup x reminted)) searched)
  activating Set.empty Set.empty id

-- One queued row's effects, in printed order: for damage, one run for all of a
-- batch it replaced, or a source's or a recipient's share
-- (Replacement.joinInsteads).
--
-- `resolving` and `source` are both the row's own source (CR 113.7). Every slot
-- the row carries is treated as a LEGAL target, CR 608.2b having been applied
-- when the installing ability resolved and never again (Harm's Way's ruling,
-- 2009-10-01;
-- still-damages-a-creature-that-gained-hexproof). An effect (CR 609.1) even
-- when drained inside CR 118.12's cost, so the paying flag is cleared.
--
-- A PendingOrigin.ZoneChangeRider's also gets what the departed permanent
-- became in a public zone under Binding.became (CR 400.7), found off the turn's
-- log now that the move has happened, none where it went to a hidden one
-- (CR 400.7e's posture). The card it became in a hand is bound under
-- Binding.handArrival instead, since the replacement itself names it (Firestorm
-- Phoenix). A PendingOrigin.AsTransforms row's is part of the transform, whose
-- event is sampled again after it.
--
-- CR 609.1 / 614.1a: a life gain, loss or draw the effects make is the replaced
-- event's cause's
-- (firesong-and-sunspeaker-triggers-on-the-darkness-crystal-s-gain-for-a-fateful-absence-kill).
--
-- The scratch rows published for the run are restored after, not cleared.
-- CR 614.5: the rows spent on the replaced event are published as
-- Scratch.spentReplacements, so Blood Scrivener's two draws are not offered to
-- Blood Scrivener.
--
-- CR 118.3 / 118.12: a row's "If you can't" runs in place of the effects where
-- they cannot be carried out in full, asked once the amount is published
-- (data/scenarios/nefarious-lich).
runDamageRewriteEffect :: Runner.Runner -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()
runDamageRewriteEffect runSubgame pending = do
  gs <- State.get
  let carried = PendingReplacementEffect.targets pending
      departed = do
        Recipient.ToObject oid <- Foldable.toList (Map.findWithDefault Set.empty Binding.departedPermanent carried)
        pure oid
      arrivals = Set.fromList (Recipient.ToObject <$> Foldable.concatMap (\x -> Game.publicArrivalsOf x gs) departed)
      handArrivals = Set.fromList (Recipient.ToObject <$> Foldable.concatMap (\x -> filter (\y -> Game.zoneOf y gs == Just Zone.Hand) (Game.arrivalsOf WhichTurn.ThisGame x gs)) departed)
      rider = PendingReplacementEffect.origin pending == PendingOrigin.ZoneChangeRider
      targets =
        (if rider && not (Set.null handArrivals) then Map.insert Binding.handArrival handArrivals else id)
          ((if rider && not (Set.null arrivals) then Map.insert Binding.became arrivals else id) carried)
      src = PendingReplacementEffect.source pending
      outer = Scratch.replacementAcquisitions (GameState.scratch gs)
      frozen acquisitions g = g {GameState.scratch = (GameState.scratch g) {Scratch.replacementAcquisitions = acquisitions}}
      wasSubstituting = Scratch.substituting (GameState.scratch gs)
      substituting s g = g {GameState.scratch = (GameState.scratch g) {Scratch.substituting = s}}
      wasAmbient = Scratch.ambientAmounts (GameState.scratch gs)
      ambient a g = g {GameState.scratch = (GameState.scratch g) {Scratch.ambientAmounts = a}}
      wasSpent = Scratch.spentReplacements (GameState.scratch gs)
      spentOn s g = g {GameState.scratch = (GameState.scratch g) {Scratch.spentReplacements = s}}
      controller = PendingReplacementEffect.controller pending
      attempted = PendingReplacementEffect.effects pending
      fallback = PendingReplacementEffect.ifCant pending
      run = do
        cant <- State.gets (\now -> not (Foldable.null fallback) && Common.clauseIsImpossible Feasibility.AsCost (Resolution.ofSource src controller targets) now (Mint.mandatory attempted))
        Monad.void (Event.payingOnResolution False (runCarrying runSubgame src controller Map.empty targets (if cant then fallback else attempted)))
  -- CR 607.5: the effects read the source's links as the abilities it had as
  -- they began, even after it becomes a copy
  -- (data/scenarios/ludevic-necrogenius-transforms-into-olag-a-copy-of-a-chosen-exiled-creature-card.json).
  State.modify' (frozen (Map.insert src (Game.acquisitionOf src gs) outer))
  State.modify' (substituting (Map.alter (const (PendingReplacementEffect.replaced pending)) src wasSubstituting))
  State.modify' (ambient (maybe id (Map.insert Binding.eventAmount . toInteger) (PendingReplacementEffect.amount pending) wasAmbient))
  State.modify' (spentOn (Set.union wasSpent (PendingReplacementEffect.spent pending)))
  case PendingReplacementEffect.origin pending of
    -- CR 702.89a: "destroy this Aura" changes the replaced destruction, so its
    -- cause destroys the Aura, and nothing does for lethal damage's (Hyena
    -- Umbra's ruling of 2024-06-07; data/scenarios/cobra-trap's Hyena Umbra
    -- scenarios).
    PendingOrigin.UmbraArmor -> Event.causedBy (PendingReplacementEffect.replaced pending) (Event.destroy (settleWith runSubgame) Regenerability.Regenerable [src])
    PendingOrigin.Ordinary -> run
    PendingOrigin.ZoneChangeRider -> run
    PendingOrigin.AsTransforms -> run
  State.modify' (spentOn wasSpent)
  State.modify' (ambient wasAmbient)
  State.modify' (substituting wasSubstituting)
  State.modify' (frozen outer)
  Monad.when (PendingReplacementEffect.origin pending == PendingOrigin.AsTransforms) (State.modify' (Event.resampleTransformed src))

-- CR 103.5b / CR 103.6: perform the effects of an action a card grants from a
-- player's hand, deck or command zone, without the stack.
performHandAction :: Runner.Runner -> HandActionPerformer.HandActionPerformer
performHandAction runSubgame source player =
  -- CR 115.1: the reserved self slot is NOT a target, so there is no CR 608.2b
  -- legality question.
  let self = Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject source))
   in Foldable.traverse_ (applyEffectWith runSubgame (Resolution.ofSource source player self) self)

-- | CR 701.52a: roll a six-sided die to visit this player's Attractions.
rollToVisit :: Runner.Runner -> PlayerId.PlayerId -> Game.Type.Game ()
rollToVisit runSubgame pid = do
  -- The visit and not what called for it:
  -- docs/decisions/what-caused-a-die-an-ability-rolls-to-visit.md.
  rolled <- Event.rollingFor (Just RollCause.Visiting) (rollOne runSubgame pid 6)
  Foldable.for_ rolled $ \result -> do
    visited <- State.gets (Attraction.visited pid result)
    let settled = DieResult.MkDieResult {DieResult.roller = pid, DieResult.sides = 6, DieResult.result = result, DieResult.reading = RollReading.FinalResult, DieResult.nth = Nothing, DieResult.cause = Just RollCause.Visiting}
    -- CR 610.4: "until you roll a 3 or less while rolling to visit".
    State.modify' (MoveDuration.markRolled settled)
    State.modify' (Event.recordEvent (GameEvent.RolledToVisit VisitRoll.MkVisitRoll {VisitRoll.rolled = settled, VisitRoll.visited = visited}))
    -- "Whenever you visit an Attraction", one act of each.
    Foldable.for_ visited $ \oid ->
      State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Visit oid Nothing Nothing [] Nothing)))

-- | CR 706.1: one die with `sides` sides, thrown for `pid` by no effect and
-- recorded; answers its result.
rollOne :: Runner.Runner -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Maybe Natural.Type.Natural)
rollOne runSubgame pid sides = do
  (results, throwers, rolled) <- throwDice runSubgame pid sides 1 0 (pure 0)
  Monad.unless (Foldable.null rolled) (Common.recordRoll pid sides throwers rolled)
  -- CR 706.6 can throw a second die and ignore the lower; one is left.
  pure (Maybe.listToMaybe results)

-- | CR 706.1-706.6: throw `named` dice with `sides` sides for `controller`,
-- through every modification rule 706 names. `ignore` is the instruction's own
-- CR 706.6 ignore and `perDie` its own modifier (CR 706.2). Records nothing but
-- the rerolls: each caller records its own events.
--
-- Answers what the INSTRUCTION reads; each kept die's own numbers; and what was
-- actually ROLLED, which is what a caller records. The
-- first and last part where Pokey, the Scallywagg replaced the roll (CR 614.6):
-- a coin flipped instead reads as 1 or 20 and rolls nothing, and a roll
-- standing for that flip is recorded as rolled and read back through the face
-- it is, or nothing where it was neither.
throwDice :: Runner.Runner -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game ([Natural.Type.Natural], [ThrownDie.ThrownDie], [Natural.Type.Natural])
throwDice runSubgame controller sides named ignore perDie = do
  throw <- proposeDice runSubgame controller sides named ignore perDie
  Foldable.fold . Maybe.listToMaybe <$> Throwing.together [throw]

-- | `throwDice` in steps, for the dice several players throw at once
-- (CR 608.2f): the outer settles CR 614's loop, the inner lands the dice.
proposeDice :: Runner.Runner -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game (Game.Type.Game (LandedThrow.LandedThrow ([Natural.Type.Natural], [ThrownDie.ThrownDie], [Natural.Type.Natural])))
proposeDice runSubgame controller sides named ignore perDie = do
  settled <- Event.proposeDiceRoll (reflipWindow runSubgame) controller sides named ignore
  pure $ case settled of
    Left land -> flip fmap land . LandedThrow.finishing $ \flipped -> do
      let events = fmap snd flipped
      flipping <- State.gets (\gs -> Event.flipAct gs events)
      Foldable.for_ (events <> Foldable.toList flipping) (State.modify' . Event.recordEvent)
      pure (fmap fst flipped, fmap (const (ThrownDie.MkThrownDie {ThrownDie.thrower = controller, ThrownDie.first = [], ThrownDie.natural = Nothing})) flipped, [])
    Right roll ->
      -- A roll standing for Pokey's flip throws with no modifier of the
      -- instruction's own: the flip named none.
      let readBack results = if Throw.instead roll then Maybe.mapMaybe (fmap Event.resultOfFace . Event.faceOfResult) results else results
       in fmap
            (LandedThrow.finishing (\(results, throwers) -> pure (readBack results, throwers, results)))
            (throwSettled runSubgame roll (if Throw.instead roll then pure 0 else perDie))

-- | CR 706.1: a roll settled below Resolve, thrown and recorded: a roll
-- standing for a coin flip, and the planar die (CR 901.9). No modifier of the
-- instruction's own: neither names one.
throwRecorded :: Runner.Runner -> Throw.Throw -> Game.Type.Game (LandedThrow.LandedThrow [Natural.Type.Natural])
throwRecorded runSubgame roll = flip fmap (throwSettled runSubgame roll (pure 0)) . LandedThrow.finishing $ \(results, throwers) -> do
  Monad.unless (Foldable.null results) $ case Throw.kind roll of
    -- CR 901.9d: a roll of dice, but no number came up.
    ThrowKind.PlanarDie -> State.modify' (Event.recordAct PlayerAction.RollDice (Throw.thrower roll))
    _ -> Common.recordRoll (Throw.thrower roll) (sidesOf (Throw.kind roll)) throwers results
  pure results

-- | How many sides what a roll throws has (CR 706.1a). Unreachable for coins:
-- both funnels settle a flip themselves (Event.flipSettled).
sidesOf :: ThrowKind.ThrowKind -> Natural.Type.Natural
sidesOf kind = case kind of
  ThrowKind.Dice n -> n
  ThrowKind.Coins -> 1
  -- CR 901.3a, Parun.Engine.Planechase.faceOf's numbering.
  ThrowKind.PlanarDie -> 6

-- | One place in a roll whose dice are being offered CR 706.2b's rerolls
-- (throwSettled's `offeringAll`).
data RollSlot open done
  = -- | A die still open to the offers.
    OpenDie open
  | -- | A die done with them.
    DoneDie done
  | -- | A reroll's dice, open beside the roll's others, kept from once no offer is left (CR 706.6).
    RerolledDice [RollSlot open done] ([done] -> Game.Type.Game [done])
  | -- | The first place a reroll of several of the roll's dice took, answering it the first of what that reroll keeps.
    SharedDice Natural.Type.Natural (RollSlot open done)
  | -- | Another place that reroll took: it holds no die and answers the next of what the reroll keeps.
    TakenDie Natural.Type.Natural

-- | The dice a roll's places hold, in roll order: Right where still open.
slotDice :: RollSlot open done -> [Either done open]
slotDice slot = case slot of
  OpenDie die -> [Right die]
  DoneDie die -> [Left die]
  RerolledDice dice _ -> Foldable.concatMap slotDice dice
  SharedDice _ inner -> slotDice inner
  TakenDie _ -> []

-- | The dice the roll's places hold, in `slotDice`'s order, each beside
-- whether it is one of the roll's own places rather than a reroll's.
ownDice :: [RollSlot open done] -> [(Bool, Either done open)]
ownDice =
  let own = fmap ((,) True) . slotDice
   in Foldable.concatMap (\slot -> case slot of OpenDie _ -> own slot; DoneDie _ -> own slot; _ -> fmap ((,) False) (slotDice slot))

-- | The roll's places with the `index`th of their dice (`slotDice`'s order)
-- replaced by `new`.
replacingDie :: Natural.Type.Natural -> RollSlot open done -> [RollSlot open done] -> [RollSlot open done]
replacingDie index new =
  let places at held = case held of
        [] -> (at, [])
        slot : rest ->
          let (at', slot') = place at slot
              (at'', rest') = places at' rest
           in (at'', slot' : rest')
      place at slot = case slot of
        RerolledDice dice settle -> fmap (\x -> RerolledDice x settle) (places at dice)
        SharedDice key inner -> fmap (SharedDice key) (place at inner)
        TakenDie _ -> (at, slot)
        _ -> (at - 1, if at == 0 then new else slot)
   in snd . places (toInteger index)

-- | `finish` over what a place answers once its offers are done.
finishingSlot :: (done -> done) -> RollSlot (a, b, c, d, done -> done) done -> RollSlot (a, b, c, d, done -> done) done
finishingSlot finish slot = case slot of
  OpenDie (byNumber, thrower, natural, declined, finish') -> OpenDie (byNumber, thrower, natural, declined, finish . finish')
  DoneDie die -> DoneDie (finish die)
  RerolledDice dice settle -> RerolledDice dice (fmap (fmap finish) . settle)
  SharedDice key inner -> SharedDice key (finishingSlot finish inner)
  TakenDie key -> TakenDie key

-- | Every place's answer once no offer is left, in roll order: a reroll's dice
-- are settled into what it keeps only then, inner rerolls first. `held` carries
-- what a reroll of several places still owes a later one.
settledSlots :: (open -> done) -> Map.Map Natural.Type.Natural [done] -> [RollSlot open done] -> Game.Type.Game (Map.Map Natural.Type.Natural [done], [done])
settledSlots closed held slots =
  let settledSlot owed slot = case slot of
        OpenDie die -> pure (owed, [closed die])
        DoneDie die -> pure (owed, [die])
        RerolledDice dice settle -> do
          (owed', inner) <- settledSlots closed owed dice
          fmap ((,) owed') (settle inner)
        SharedDice key inner -> do
          (owed', kept) <- settledSlot owed inner
          pure (Map.insert key (drop 1 kept) owed', take 1 kept)
        -- Defensive: a place no reroll owes answers nothing.
        TakenDie key -> pure (Map.adjust (drop 1) key owed, take 1 (Map.findWithDefault [] key owed))
   in case slots of
        [] -> pure (held, [])
        slot : rest -> do
          (held', here) <- settledSlot held slot
          (held'', after) <- settledSlots closed held' rest
          pure (held'', here <> after)

-- | `throwDice` once CR 614.1a's loop has settled the roll. Throwing the dice
-- is the action; the offers, CR 706.6's ignore and the adjustments are the
-- steps it leaves (LandedThrow), so dice another player throws at the same time
-- have landed by then.
throwSettled :: Runner.Runner -> Throw.Throw -> Game.Type.Game Integer -> Game.Type.Game (LandedThrow.LandedThrow ([Natural.Type.Natural], [ThrownDie.ThrownDie]))
throwSettled runSubgame roll perDie = do
  let controller = Throw.thrower roll
      sides = sidesOf (Throw.kind roll)
      -- CR 901.9d: an effect reading a die's number ignores the planar die, so
      -- only a reroll that names no number reaches it, and an adjustment
      -- changes nothing (Night Shift of the Living Dead's ruling: the life is
      -- paid, the result stands).
      numbered = Throw.kind roll /= ThrowKind.PlanarDie
      -- CR 706.1a's outcomes, the answer filtered back to a face the die could
      -- show, the planar die's blanks to one of them, since nothing tells them
      -- apart (CR 901.3a).
      faceOf rolled = if rolled >= 1 && rolled <= sides && (numbered || Planechase.faceOf rolled /= PlanarDieFace.Blank) then rolled else 1
      -- What a die of this roll shows a seat: the planar die its face, since
      -- which number stands for which is Planechase.faceOf's own.
      showing natural = if numbered then ThrowResult.DieCameUp natural else ThrowResult.PlanarDieCameUp (Planechase.faceOf natural)
      -- The planar die's reroll event reads no face, so dice differing in it
      -- alone are not told apart.
      readFace face = if numbered then face else 1
      -- CR 706.2b's FIRST step, taken before the instruction's own modifier is
      -- added below: a source other than this instruction offers to throw the
      -- same die again and take the new number as the natural result.
      --
      -- Over every die thrown at once: the roller picks which die's offer is
      -- put next (cr-706-2b-the-roller-rerolls-a-later-die-first). A die a
      -- reroll throws rejoins them, open to the offers again. Terminating
      -- because every round costs some player a Prompt.Rethrow they may
      -- decline. The offers are re-read each round: a reroll can move the board
      -- a later offer is read off.
      --
      -- A reroll IS a roll, and records CR 706.1's event again under the player
      -- who throws it. The discarded number is not CR 706.6's ignored roll, so
      -- its event stands, unless the die it belongs to is ignored later, which
      -- is why it is recorded late, over the board it came up on
      -- (`recordRerolls`).
      --
      -- Answers each die's natural result, repeated where no coin gave it, with
      -- the player who THREW it, the face of the die's first roll with its
      -- thrower, none where a coin gave it, and the die's rerolls not yet
      -- recorded, each with its own natural result. Each roll is read at the
      -- face it came up
      -- (docs/decisions/whether-a-natural-20-rerolled-away-was-rolled.md). The
      -- static offers and the activations in the window below compete in the
      -- one step.
      --
      -- A die still open (OpenDie) holds whether an offer gated on a number
      -- reaches it (False for a natural result a coin gave), its thrower and
      -- natural result, the candidates declined over it, and what builds its
      -- answer from what the offers leave.
      opened byNumber thrower natural finish = OpenDie (byNumber, thrower, natural, [], finish . prefixed byNumber thrower natural)
      prefixed byNumber thrower natural (by, number, faces, pending) =
        ( by,
          number,
          (Monad.guard byNumber *> [(thrower, natural)])
            <> faces,
          pending
        )
      closed (byNumber, thrower, natural, _, finish) = finish (thrower, (natural, Monad.guard byNumber *> Just natural), [], [])
      -- The standing offers over one open die, each tagged with the die's place
      -- and natural result. A declined candidate is not asked again over the
      -- same die, nor is another stating the same question.
      candidatesOver dice (index, slot) = case slot of
        Left _ -> pure []
        Right (byNumber, _, natural, declined, _) -> do
          gs <- State.get
          modifiers <- Dice.modifiersFor controller
          (activations, _) <- opening index (shownDice natural dice) (State.gets windowCandidates)
          let gated (_, offer) = byNumber || Maybe.isNothing (ModifiedRoll.natural offer)
              alike (payer, stated, kind) (payer', stated', kind') = case (kind, kind') of
                (Left offer, Left offer') -> Dice.sameOffer (payer, stated, offer) (payer', stated', offer')
                _ -> False
              fresh candidate = Foldable.notElem candidate declined && not (Foldable.any (alike candidate) declined)
              static = distinct [] (filter (\(payer, stated, offer) -> fresh (payer, stated, Left offer)) (fmap (offerOf gs) (filter gated (Dice.rerollOffers RerollReach.ThatDie sides (Just natural) modifiers))))
              offers = fmap (\(payer, stated, offer) -> (payer, stated, Left offer)) static <> filter fresh activations
          (standing, _) <- opening index (shownDice natural dice) (State.gets (\now -> filter (live now) offers))
          pure (fmap (\(payer, stated, kind) -> (payer, stated, (index, natural, kind))) standing)
      -- CR 109.5's "you" on the modifier, whose "may" and CR 706.2a cost it is.
      -- The ROLLER where the carrier names no object, as CR 611.2a's stored
      -- form would, which no printing of this family is.
      offerOf gs (stated, offer) = (payerOf gs stated, stated, offer)
      payerOf gs stated = Maybe.fromMaybe controller (stated >>= \oid -> Projection.controllerOf oid gs)
      -- Two offers stating the same question are asked once, the first kept.
      -- Where the cost reads the object stating it, or a budget is spent
      -- against it, each is asked.
      distinct kept candidates = case candidates of
        [] -> []
        candidate : rest
          | Foldable.any (Dice.sameOffer candidate) kept -> distinct kept rest
          | otherwise -> candidate : distinct (candidate : kept) rest
      -- CR 706.2b's pick: the roller chooses which standing offer, over which
      -- die, is put next, and its payer decides whether to take it (CR 706.2a).
      -- A declined offer leaves the rest to be re-checked against the board as
      -- it then stands.
      --
      -- A die's place is its place among every die of the roll, a reroll's dice
      -- taking the place of the die it rerolled (`slotDice`).
      --
      -- The roller picks among EFFECTS. Which die another player's effect
      -- reaches is that player's choice (CR 608.2d), so one reaching several
      -- dice is one candidate, and its payer then picks the die (`effectsOf`);
      -- the roller's own are put over each die at once
      -- (cr-608-2d-the-activating-player-picks-the-die-their-reroll-reaches).
      --
      -- An offer reaching several dice (`severalOver`) is one more candidate in
      -- the same pick
      -- (cr-706-2b-the-roller-turns-to-another-die-after-monitor-monitor-s-reroll).
      --
      -- `next` is the `key` the next reroll of several dice takes, and `taken`
      -- whether an offer has been; both are answered with the places the offers
      -- leave, still open, since a throw made beside this one may yet change
      -- the board (Parun.Engine.Throwing.offering).
      offeringAll taken next slots = do
        let dice = Foldable.concatMap slotDice slots
            settle = (taken, next, slots)
        candidates <- fmap (unrepeated (ownDice slots) . Foldable.concat) (traverse (candidatesOver dice) (zip [0 :: Natural.Type.Natural ..] dice))
        several <- severalOver dice
        let dieOf = either (const Nothing) (\reached -> case reached of [(index, natural, _)] -> Just (index, showing natural); _ -> Nothing)
        effect <- Dice.pickModifier controller dieOf (fmap (\(payer, stated, reached) -> (payer, stated, Right reached)) (effectsOf candidates) <> several)
        case effect of
          Just ((payer, stated, Left (offer, reached)), _) -> rerollingDice taken next slots dice payer stated offer reached
          Just ((payer, stated, Right reached), _) -> do
            picked <- Dice.pickModifier payer (\(index, natural, _) -> Just (index, showing natural)) (fmap (\die -> (payer, stated, die)) reached)
            case (picked, picked >>= \((_, _, (index, _, _)), _) -> Maybe.listToMaybe (List.genericDrop index dice)) of
              (Just ((_, _, (index, natural, kind)), _), Just (Right (byNumber, thrower, _, declined, finish))) -> do
                again <- takeOffer (shownDice natural dice) index thrower payer stated kind
                case again of
                  [] -> offeringAll taken next (replacingDie index (OpenDie (byNumber, thrower, natural, (payer, stated, kind) : declined, finish)) slots)
                  _ -> rethrownEach again slots >>= offeringAll True next . snd
              -- A candidate naming no open die is unreachable.
              _ -> pure settle
          Nothing -> pure settle
      -- A candidate over a die is dropped where an earlier die is its twin and
      -- carries the same candidate: rerolling either leaves the same board.
      -- Twins are two of the roll's own places (not a reroll's, whose keep
      -- waits on its own dice) in a roll of single-die units (none a CR 706.4
      -- choice sets apart), showing the same natural result by the same
      -- thrower, with the same history and the same offers declined over each
      -- (cr-706-2b-one-offer-over-two-dice-nothing-tells-apart-is-one-question).
      unrepeated held candidates =
        do
          (k, candidate@(payer, stated, (index, _, kind))) <- zip [0 :: Int ..] candidates
          Monad.guard (not (Foldable.any (\(payer', stated', (index', _, kind')) -> payer' == payer && stated' == stated && kind' == kind && twins held index' index) (take k candidates)))
          pure candidate
      twins held i j =
        i /= j && Foldable.all (== 1) (Throw.units roll) && case (List.genericDrop i held, List.genericDrop j held) of
          ((True, Right a@(byNumber, thrower, natural, declined, _)) : _, (True, Right b@(byNumber', thrower', natural', declined', _)) : _) ->
            byNumber == byNumber' && thrower == thrower' && natural == natural' && declined == declined' && closed a == closed b
          _ -> False
      -- The candidates as effects, in the order first offered: one of another
      -- player's, over every die it reaches, and one of the roller's per die.
      effectsOf candidates = case candidates of
        [] -> []
        (payer, stated, die@(_, _, kind)) : rest
          | payer == controller -> (payer, stated, [die]) : effectsOf rest
          | otherwise ->
              let (same, others) = List.partition (\(payer', stated', (_, _, kind')) -> payer' == payer && stated' == stated && kind' == kind) rest
               in (payer, stated, die : fmap (\(_, _, reached) -> reached) same) : effectsOf others
      -- What every die of the roll shows now, in roll order, for the seat
      -- deciding on one of them. Defensive: no slot at all shows the die the
      -- offer reaches.
      shownDice natural slots = Maybe.fromMaybe (showing natural :| []) (NonEmpty.nonEmpty (fmap (showing . either (\(_, (number, _), _, _) -> number) (\(_, _, number, _, _) -> number)) slots))
      -- The places with each die asked for rerolled by the player asking, in
      -- order. A die is asked for by its place as the window opened: `origins`
      -- holds that of each die now standing, a reroll's dice taking the place
      -- of the die they rerolled. Answered beside those places.
      rethrownEach asked held =
        let step (origins, now) (place, by) = case lookup place (zip origins [0 :: Natural.Type.Natural ..]) of
              Nothing -> pure (origins, now)
              Just index -> do
                after <- rethrownAt index now by
                let (before, later) = fmap (drop 1) (List.genericSplitAt index origins)
                    thrown = Foldable.length (Foldable.concatMap slotDice after) - Foldable.length before - Foldable.length later
                pure (before <> replicate thrown place <> later, after)
         in Foldable.foldlM step (zipWith const [0 ..] (Foldable.concatMap slotDice held), held) asked
      -- An act run with the roll open over its `index`th die
      -- (Common.withThrowing).
      opening index dice act = do
        member <- State.gets (Scratch.thrownFor . GameState.scratch)
        Common.withThrowing index (ThrownBeside.MkThrownBeside controller (fmap ((,) member) (NonEmpty.toList dice))) act
      -- The places with the `index`th of their dice rerolled by this player.
      rethrownAt index held by = case List.genericDrop index (Foldable.concatMap slotDice held) of
        Right (_, _, _, _, finish) : _ -> do
          rerolled <- rethrowOne by
          pure (replacingDie index (finishingSlot finish rerolled) held)
        -- Defensive: a die no longer open is left as it stands.
        _ -> pure held
      -- One offer put to its payer over one die, the `index`th of `dice`: which
      -- dice are rerolled and by whom, in order. Empty where it is declined,
      -- and several where an ability activated inside this one asked for one of
      -- the roll's dice too
      -- (cr-706-2b-a-die-creature-s-outer-reroll-is-thrown-again-for-each-reroller,
      -- cr-706-2b-a-roll-s-other-die-is-rerolled-from-inside-a-nested-reroll).
      takeOffer dice index thrower payer stated kind = do
        let mCost = either ModifiedRoll.cost (Just . ActivatedAbility.cost . snd) kind
            ask = do
              gs <- State.get
              answer <- Game.choose (Prompt.Rethrow (Decide.deciderFor payer gs) payer (fmap ((,) (Scratch.thrownFor (GameState.scratch gs))) dice) index mCost)
              pure $ case answer of
                OptionalDecision.Exercises -> Just ()
                OptionalDecision.Declines -> Nothing
        case kind of
          Left offer -> do
            (taken, again) <- askPaying (opening index dice) Set.empty thrower payer stated offer ask
            case taken of
              Nothing -> pure again
              -- The roller throws it, whoever pays, once the rerolls the payment
              -- asked for are made
              -- (docs/decisions/when-an-outer-throw-is-thrown-again.md).
              Just () -> pure (again <> [(index, controller)])
          Right (oid, ability) -> do
            answer <- ask
            case answer of
              Nothing -> pure []
              Just () -> fmap snd (opening index dice (activateWhileRolling runSubgame payer oid ability))
      -- CR 706.2b's reroll goes through CR 614's loop as ONE roll of `count`
      -- dice of the same size, so a row adds its dice and its ignore to the lot
      -- (CR 614.1a, 706.6;
      -- cr-706-2b-barbarian-class-adds-one-die-to-a-reroll-of-several-dice).
      -- Each die it throws is offered its own rerolls before CR 706.6 drops
      -- any.
      --
      -- The die a coin stood in for is offered again (Wall of Fortune's
      -- ruling), but only by an offer that names no number, since no die came
      -- up that 1 or 20.
      --
      -- A die the CR 706.6 ignore would take may still be rerolled first:
      -- docs/decisions/whether-a-reroll-reaches-a-die-before-the-lowest-roll-is-ignored.md.
      --
      -- Answers the `count` dice, in the order thrown, each carrying its
      -- rerolls' events, this one's last: `key` names this one where several
      -- dice share it, and none where a coin stood in for it.
      --
      -- A die is answered still open to its offers. A reroll that keeps or
      -- ignores some of what it threw answers its dice so too, as one place
      -- (RerolledDice) whose CR 706.4 choice and CR 706.6 ignore wait until no
      -- offer is left over the roll
      -- (cr-706-2b-the-roller-turns-to-another-die-before-a-reroll-s-ignore).
      rethrow by key count =
        let -- Defensive: a short answer is filled with a die of 1.
            padded filler xs = take (Natural.toIntSaturating count) (xs <> repeat filler)
            rerolled stamp again face (thrower, (natural, shown), faces, pending) = (thrower, (readBack again natural, shown), [], pending <> foldMap (\(up, landed) -> (stamp, key, Right (by, up), landed) : fmap (\(who, came) -> (stamp, Nothing, Left (Common.naturalResult sides who came), landed)) faces) face)
         in do
              -- Tells this reroll apart from the roll's others where a CR 706.6
              -- tie asks between dice carrying them (`asOption`).
              stamp <- State.state Game.freshTimestamp
              -- The planar die through the same loop, whose rows leave it
              -- planar.
              settled <-
                if numbered
                  then Event.proposeDiceRoll (reflipWindow runSubgame) by sides count 0
                  else fmap Right (Event.replacedThrow roll {Throw.thrower = by, Throw.units = Seq.replicate (Natural.toIntSaturating count) 1, Throw.ignored = 0, Throw.ignoredAtWill = []})
              case settled of
                -- Each coin's event rides with the die it stood in for, ahead
                -- of that die's later rerolls: a die CR 706.6 ignores never
                -- happened, so neither did the flip standing in for its reroll
                -- (docs/decisions/whether-a-coin-flipped-for-an-ignored-dies-reroll-was-flipped.md).
                Left land -> do
                  flipped <- land >>= Throwing.alone
                  landed <- State.gets Trigger.battlefieldCandidates
                  pure (fmap (\(result, event) -> opened False by result (\(thrower, natural, rolls, pending) -> (thrower, natural, rolls, foldMap (\e -> [(stamp, Nothing, Left e, landed)]) event <> pending))) (padded (1, Nothing) (fmap (fmap Just) flipped)))
                Right again
                  -- One die per unit and none ignored: nothing the reroll decides
                  -- waits on its dice's offers, so they join the roll's.
                  | Foldable.all (== 1) (Throw.units again) && Throw.ignored again == 0 && Foldable.null (Throw.ignoredAtWill again) && not (Throw.instead again) -> do
                      faces <- traverse (const (fmap faceOf (Game.ask (Prompt.RollDie sides)))) (Foldable.toList (Throw.units again))
                      landed <- State.gets Trigger.battlefieldCandidates
                      pure (padded (DoneDie (by, (1, Nothing), [], [])) (fmap (\face -> opened numbered (Throw.thrower again) face (rerolled stamp again (Just (readFace face, landed)))) faces))
                Right again -> do
                  (thrownFaces, landed, dice) <- throwing again
                  -- `count` kept: every die a row adds comes with an ignore. A
                  -- d20 rolled for a coin flipped for the reroll reads back as
                  -- that coin's 1 or 20.
                  --
                  -- Each kept die carries the face it came up, before any
                  -- reroll of it
                  -- (docs/decisions/which-result-a-rerolls-trigger-reads.md). A
                  -- d20 rolled for that coin keeps its own face, the one "a
                  -- natural 20" reads (Pokey, the Scallywagg's rulings).
                  --
                  -- The reroll's natural result rides beside its event, over
                  -- the board it came up on, rather than with the die's first
                  -- roll.
                  let keeping done = do
                        kept <- settling False again (pure 0) thrownFaces landed done
                        pure (padded (by, (1, Nothing), [], []) (fmap (\((total, thrower, faces, pending), (face, shown)) -> rerolled stamp again face (thrower, (Integer.toNaturalSaturating total, shown), faces, pending)) kept))
                  pure [RerolledDice dice keeping]
      -- CR 706.1's event for each reroll a kept die carries, once the roll's
      -- own CR 706.6 ignore is done: an ignored die's rerolls never happened
      -- (docs/decisions/whether-a-reroll-reaches-a-die-before-the-lowest-roll-is-ignored.md).
      --
      -- One event per `key`, so "whenever you roll one or more dice" triggers
      -- once for a reroll of several (CR 603.2). The planar die's has no number
      -- (CR 901.9d).
      --
      -- Checked against the board the reroll came up on (CR 603.10), not the
      -- board a later payment left
      -- (cr-603-10-a-reroll-triggers-a-brazen-dwarf-sacrificed-for-a-later-reroll).
      --
      -- A coin flipped instead of a reroll (Left) is that coin's own event, and
      -- a reroll's natural result (Left) is its own per die, uncounted.
      --
      -- No result per die, which "whenever you roll a 6" reads: a rerolled die
      -- counts as a single roll, its last (Resolute Veggiesaur's ruling), which
      -- Common.recordRoll records.
      recordRerolls pending = do
        board <- State.get
        let -- A reroll of the planar die is a roll of the planar die too, with no
            -- result of its own: it modifies the roll's, which
            -- Parun.Engine.Planechase.roll records
            -- (docs/decisions/which-face-of-a-rerolled-planar-die-a-trigger-reads.md).
            rolled by faces =
              if numbered
                then [Common.rolledDice by faces]
                else [Event.actEvent board PlayerAction.RollDice by, planarRolled by Nothing]
            over landed = fmap (\event -> (event, landed))
            groups seen entries = case entries of
              [] -> []
              (_, _, Left event, landed) : rest -> (event, landed) : groups seen rest
              (_, Nothing, Right (by, face), landed) : rest -> over landed (rolled by [face]) <> groups seen rest
              (_, Just key, Right (by, face), landed) : rest
                | Set.member key seen -> groups seen rest
                | otherwise ->
                    over
                      landed
                      ( rolled
                          by
                          ( face
                              : ( do
                                    (_, Just k, Right (_, other), _) <- rest
                                    Monad.guard (k == key)
                                    pure other
                                )
                          )
                      )
                      <> groups (Set.insert key seen) rest
            -- The coins one reroll flipped share its stamp, and are one
            -- PlayerAction.FlipCoin.
            flips =
              fmap snd . ListUtils.nubOrdOn fst $ do
                (stamp, _, Left event, landed) <- pending
                act <- Foldable.toList (Event.flipAct board [event])
                pure (stamp, (act, landed))
        Foldable.for_ (groups Set.empty pending <> flips) $ \(event, landed) ->
          State.modify' (Event.recordEventOver landed event)
      planarRolled by face = GameEvent.PlanarDieRolled (PlanarDieRolled.MkPlanarDieRolled by face PlanarRollCause.Instruction Nothing)
      rethrowOne by = fmap (Maybe.fromMaybe (DoneDie (by, (1, Nothing), [], [])) . Maybe.listToMaybe) (rethrow by Nothing (1 :: Natural.Type.Natural))
      readBack again natural = if Throw.instead again then maybe natural Event.resultOfFace (Event.faceOfResult natural) else natural
      -- Whether an offer can still go through; an activation passes the gate a
      -- priority activation takes.
      live gs (payer, stated, kind) = case kind of
        Left offer -> Dice.withinLimit gs payer stated offer && payable gs payer stated (ModifiedRoll.cost offer)
        Right (oid, ability) -> Activatable.activatable payer oid ability gs
      -- CR 118.3: a cost the payer has not the resources to pay fully is not
      -- offered. A stated cost with no object behind it cannot be paid at all,
      -- every component being paid against the permanent that printed it.
      payable gs payer stated mCost = case (stated, mCost) of
        (_, Nothing) -> True
        (Just oid, Just cost) -> Cost.canPay (PaymentSubject.ForNeither Nothing (ManaNarrowing.resolvingFrom oid)) payer oid cost gs
        (Nothing, Just _) -> False
      -- CR 706.2b's SECOND step, once every die is up and every reroll done, so
      -- a result moved onto Clam-I-Am's 3 is never offered a reroll. Every
      -- result is shown before the choice, and the answer names the die.
      --
      -- An offer TAKEN is spent. One declined, or not standing, waits out the
      -- rest of this look and is offered again once another modifier applies,
      -- over the number that left (`waiting`). The budget and the cost are
      -- re-read before each question.
      --
      -- A swap is taken among them, in the order the roller picks
      -- (docs/decisions/when-a-result-is-exchanged-or-replaced-by-a-stored-one.md),
      -- and reaches no planar die (CR 706.7). It stands while it has a number to
      -- give, and is taken once a roll (Vedalken Squirrel-Whacker's ruling).
      --
      -- Unprinted: a permanent with this offer and several results stored on it,
      -- each of which would be a use of its own.
      --
      -- What nobody is asked about (CR 706.2a) moves every result first, sums
      -- commuting, so the numbers shown are what a choice is made over.
      --
      -- Unprinted: a mana cost here, whose window would want the roll open as a
      -- reroll's does. Parun.CardSpec's "CR 706.2a no card writes an increase or
      -- decrease of a die roll with a mana cost, or a swap with any" keeps it out
      -- of card data.
      adjusting results = do
        modifiers <- Dice.modifiersFor controller
        gs <- State.get
        adjustingThrough (fmap (\(stated, offer, how) -> (payerOf gs stated, stated, (offer, how, []))) (Dice.adjustOffers numbered sides modifiers)) [] (if numbered then fmap (+ Dice.mandatoryShift sides modifiers) results else results)
      -- An offer with no budget stands once for each die (Xenosquirrels), each
      -- carrying the places of the dice it has moved
      -- (xenosquirrels-moves-each-die-of-a-roll-once).
      adjustingThrough offers waiting results = case NonEmpty.nonEmpty results of
        Nothing -> pure results
        Just shown -> do
          gs <- State.get
          let standing (payer, stated, (offer, how, _)) = Dice.withinLimit gs payer stated offer && payable gs payer stated (ModifiedRoll.cost offer) && either (not . Foldable.null . Dice.swapNumbers sides stated gs) (const True) how
              (up, idle) = List.partition standing offers
          picked <- Dice.pickModifier controller (const Nothing) up
          case picked of
            Nothing -> pure results
            Just (chosen@(payer, Just source, (offer, Left swap, _)), rest)
              | Just numbers <- NonEmpty.nonEmpty (Dice.swapNumbers sides (Just source) gs swap) -> do
                  (taken, _) <- askPaying (fmap (flip (,) [])) Set.empty controller payer (Just source) offer (Game.choose (Prompt.SwapDieRoll (Decide.deciderFor payer gs) payer source shown numbers))
                  case taken of
                    Nothing -> adjustingThrough rest (chosen : idle <> waiting) results
                    Just (index, which) -> do
                      -- FILTERED, NOT TRUSTED: an index past the end is the first.
                      let at = if index < List.genericLength results then index else 0
                          number@(_, given) = Maybe.fromMaybe (NonEmpty.head numbers) (Maybe.listToMaybe (List.genericDrop which (Foldable.toList numbers)))
                      State.modify' (Dice.takeSwapped source sides number (Maybe.fromMaybe (NonEmpty.head shown) (Maybe.listToMaybe (List.genericDrop at results))))
                      adjustingThrough (rest <> idle <> waiting) [] (zipWith (\i n -> if i == at then given else n) [0 :: Natural.Type.Natural ..] results)
            -- Unreachable: a swap with no object behind it has no number to give.
            Just ((_, _, (_, Left _, _)), rest) -> adjustingThrough (rest <> idle) waiting results
            Just (chosen@(payer, stated, (offer, Right shifting@(RollShift.MkRollShift amount ways _), moved)), rest) -> do
              let mCost = ModifiedRoll.cost offer
                  places = filter (\(i, _) -> Foldable.notElem i moved) (zip [0 :: Natural.Type.Natural ..] (Foldable.toList shown))
                  openDice = Maybe.fromMaybe (NonEmpty.zip (0 NonEmpty.:| [1 ..]) shown) (NonEmpty.nonEmpty places)
                  passed = adjustingThrough rest (chosen : idle <> waiting) results
              (taken, _) <- askPaying (fmap (flip (,) [])) Set.empty controller payer stated offer (State.get >>= \now -> Game.choose (Prompt.AdjustDieRoll (Decide.deciderFor payer now) payer (fmap (\(_, n) -> if numbered then Right n else Left (Planechase.faceOf (Integer.toNaturalSaturating n))) openDice) amount ways mCost))
              case taken of
                Nothing -> passed
                Just (index, direction) -> do
                  -- FILTERED, NOT TRUSTED: an index past the end shifts
                  -- the first die offered, and a way not offered is the first offered.
                  let at = maybe (fst (NonEmpty.head openDice)) fst (Maybe.listToMaybe (List.genericDrop index (Foldable.toList openDice)))
                      further = Monad.guard (ModifiedRoll.limit offer == PermissionLimit.Unlimited && Foldable.length openDice > 1) *> [(payer, stated, (offer, Right shifting, at : moved))]
                      way = if Foldable.elem direction ways then direction else NonEmpty.head ways
                      shift n
                        | not numbered = n
                        | otherwise = case way of
                            RollAdjustment.Increase -> n + toInteger amount
                            RollAdjustment.Decrease -> n - toInteger amount
                  adjustingThrough (rest <> further <> idle <> waiting) [] (zipWith (\i n -> if i == at then shift n else n) [0 :: Natural.Type.Natural ..] results)
      -- CR 706.2a's cost, charged between the offer and the modifier's
      -- application: a declined payment leaves the number standing. `failed`
      -- holds the answers already paid for in vain. CR 734.1 / 118.12a: a
      -- failed payment is reversed and the offer asked again; the same answer
      -- paid the same way failing twice stands as declined (Common.payAgain;
      -- "CR 734.1 a Monitor Monitor payment that fails is asked again").
      --
      -- DuringResolution, so the payment is CR 734.1's own reversible action
      -- and the CR 605.3a window it opens is the payer's to keep.
      --
      -- CR 706.2a's second sentence gives the ROLLER a chance to activate mana
      -- abilities before a modifier with a mana cost applies: `rollerWindow`,
      -- run ahead of the payment
      -- (docs/synthetic-readings/when-the-rollers-mana-window-opens-for-a-modifier-another-player-pays-for.md).
      -- Where the roller pays, the payment's window is that chance ("CR 706.2a
      -- the roller gets a mana window before another player's mana-cost
      -- reroll").
      --
      -- The payment is read against no slots and with the bound slots dropped:
      -- the cost is printed on the MODIFIER's object, so no text of the
      -- resolving one can name what it took (Parun.DiceSpec's "a modifier's
      -- waterbend cost is weighed").
      --
      -- `open` runs the payment with the roll open to an ability activated
      -- inside it, and the rerolls it asks for are answered beside the choice
      -- (cr-706-2b-goblin-bookie-inside-monitor-monitor-s-payment-rerolls-the-die-creature).
      -- Where a failed payment left some standing the offer is not asked again
      -- here: they change the dice it is asked over.
      --
      -- The budget is spent as the offer is taken, so a roll made inside the
      -- payment is not offered it, and given back where the payment fails.
      askPaying open failed roller payer stated offer ask = do
        answer <- ask
        Monad.when (Maybe.isJust answer) (State.modify' (Dice.spendLimit stated offer))
        case (answer, stated, ModifiedRoll.cost offer) of
          (Just taken, Just oid, Just cost) -> do
            ((paid, answered), again) <- open . Throwing.throwingFor Nothing $ do
              rollerWindow runSubgame roller payer cost
              payGateCost runSubgame (PaymentMoment.DuringResolution Seq.empty False) Map.empty (PaymentSubject.ForNeither Nothing (ManaNarrowing.resolvingFrom oid)) payer oid cost
            Monad.when (Maybe.isNothing paid) (State.modify' (Dice.unspendLimit stated offer))
            if Maybe.isNothing paid && not (Foldable.null again)
              then pure (Nothing, again)
              else Common.payAgain failed (taken, answered) paid (\p -> (fmap (const taken) p, again)) (\failed' -> askPaying open failed' roller payer stated offer ask)
          _ -> pure (answer, [])
      windowCandidates = fmap (\(pid, oid, ability) -> (pid, Just oid, Right (oid, ability))) . windowAbilities
      -- CR 706.2b's first step over several dice at once: a modifier reaching
      -- any number of the dice its payer rolled at the same time, for one
      -- payment. "Dice you rolled": the open dice whose natural result its
      -- payer threw, a reroll's included. A budget keeps a spent one out, so a
      -- second Monitor Monitor sees the dice the first left.
      --
      -- One declined is declined over every die it reached, but a die a later
      -- reroll throws is asked over (Monitor Monitor's ruling;
      -- cr-706-2b-monitor-monitor-declined-is-offered-again-over-a-die-thrown-since).
      severalOver dice = do
        modifiers <- Dice.modifiersFor controller
        gs <- State.get
        let reachable (payer, stated, offer) = do
              (index, Right (_, thrower, natural, declined, _)) <- zip [0 :: Natural.Type.Natural ..] dice
              Monad.guard (thrower == payer)
              Monad.guard (Foldable.notElem (payer, stated, Left offer) declined)
              pure (index, natural)
            standing candidate@(payer, stated, offer) = not (Foldable.null (reachable candidate)) && Dice.withinLimit gs payer stated offer && payable gs payer stated (ModifiedRoll.cost offer)
        pure
          ( do
              candidate@(payer, stated, offer) <- fmap (offerOf gs) (Dice.rerollOffers RerollReach.AnyOfTheDice sides Nothing modifiers)
              Monad.guard (standing candidate)
              pure (payer, stated, Left (offer, reachable candidate))
          )
      -- Its payer picks the dice, rerolled as one roll under one event, the new
      -- dice taking the picked places in order, each open to the offers beside
      -- the roll's others and keeping the rerolls the die it replaces carried.
      -- A reroll whose keep waits on its dice (RerolledDice) sits at the first
      -- picked place (SharedDice), the others answering from it (TakenDie;
      -- cr-706-2b-a-reroll-of-dice-apart-under-barbarian-class-takes-their-places).
      --
      -- The rerolls the payment asked for are made first, and each picked die is
      -- then the first standing in its place
      -- (cr-706-2b-monitor-monitor-rerolls-the-die-picked-once-its-payment-s-rerolls-are-made).
      rerollingDice already next slots dice payer stated offer reached = case NonEmpty.nonEmpty reached of
        -- Unreachable: `severalOver` offers only a modifier with a die to reach.
        Nothing -> offeringAll already next slots
        Just shown ->
          let declining (index, _) held = case List.genericDrop index dice of
                Right (byNumber, thrower, natural, declined, finish) : _ -> replacingDie index (OpenDie (byNumber, thrower, natural, (payer, stated, Left offer) : declined, finish)) held
                _ -> held
           in do
                let mCost = ModifiedRoll.cost offer
                (taken, again) <- askPaying (opening (fst (NonEmpty.head shown)) (shownDice (snd (NonEmpty.head shown)) dice)) Set.empty payer payer stated offer $ do
                  now <- State.get
                  chosen <- Game.choose (Prompt.RerollDice (Decide.deciderFor payer now) payer (fmap (showing . snd) shown) mCost)
                  -- FILTERED, NOT TRUSTED: an index past the end is dropped.
                  let kept = Set.filter (< List.genericLength reached) chosen
                  pure (if Set.null kept then Nothing else Just kept)
                (origins, slots') <- rethrownEach again slots
                case taken of
                  Nothing
                    | Foldable.null again -> offeringAll already next (Foldable.foldr declining slots reached)
                    | otherwise -> offeringAll True next slots'
                  Just chosen -> do
                    let found = do
                          picked <- Set.toAscList chosen
                          (index, _, Right (_, _, _, _, finish)) <- take 1 (filter (\(_, origin, _) -> origin == fst (List.genericIndex reached picked)) (zip3 [0 :: Natural.Type.Natural ..] origins (Foldable.concatMap slotDice slots')))
                          pure (index, finish)
                        targets = fmap fst found
                        finishes = fmap snd found
                    thrown <- rethrow payer (Just next) (List.genericLength targets)
                    let placed = case (thrown, targets) of
                          ([RerolledDice inner keep], first : others@(_ : _)) -> (first, SharedDice next (RerolledDice inner (fmap (zipWith ($) finishes) . keep))) : fmap (\index -> (index, TakenDie next)) others
                          _ -> zip targets (zipWith finishingSlot finishes thrown)
                    -- The last place first, so each place's index still holds.
                    offeringAll True (next + 1) (Foldable.foldr (uncurry replacingDie) slots' placed)
      -- The roll's units again, `flat` cut back to their sizes.
      regroup units flat = case units of
        [] -> []
        unit : rest -> let (here, after) = List.splitAt (Foldable.length unit) flat in here : regroup rest after
      -- CR 706.6: every die is thrown and every face asked for before any die
      -- is offered a reroll and before the ignore runs (Night Shift of the
      -- Living Dead's ruling, 2022-10-07). `throwing` asks for the faces and
      -- opens each die, and `settling` takes the dice once the offers are done.
      --
      -- A unit of several dice is Krark's Thumb's "flip two coins and ignore
      -- one" carried across by Pokey, or Krark's Other Thumb's own: one of them
      -- is kept, chosen once every die is up (CR 706.4). Elided where they
      -- agree: the same number thrown by the same player with the same face.
      -- FILTERED, NOT TRUSTED: an index past the end keeps the first die.
      --
      -- Each die keeps the player who threw its final natural result, which a
      -- Goblin Bookie reroll can make another seat's, so dice tied for
      -- CR 706.6's lowest but thrown by different players are asked about.
      -- Planar dice have no lowest (CR 901.3a), so all of them tie, told apart
      -- by face as well.
      --
      -- `atTop` is whether this is the roll itself or a die `rethrow` rerolls.
      --
      -- Answers, beside each die kept, the face it was thrown with before any
      -- reroll of it and the board once every face was up, for a reroll's
      -- event; Nothing at the top, whose event is the roll's once every
      -- modifier has applied
      -- (docs/decisions/which-board-a-rolls-trigger-is-checked-against.md).
      -- Carried through the choice and the ignore with the die's rerolls not
      -- yet recorded, so none is read for a die not kept, and two dice
      -- differing in any are told apart there.
      throwing settled = do
        thrownFaces <- traverse (\n -> traverse (const (fmap faceOf (Game.ask (Prompt.RollDie sides)))) [1 .. n]) (Foldable.toList (Throw.units settled))
        landed <- State.gets Trigger.battlefieldCandidates
        pure (thrownFaces, landed, fmap (\face -> opened numbered (Throw.thrower settled) face id) (Foldable.concat thrownFaces))
      settling atTop settled modifierOf thrownFaces landed done = do
        let thrown = regroup thrownFaces done
            faces = fmap (fmap (\face -> if atTop then Nothing else Just (readFace face, landed))) thrownFaces
        -- After the rerolls, CR 706.2b's order: what they leave is the natural
        -- result the instruction's own modifier adds to.
        --
        -- Left unclamped: CR 706.2's result is the number after EVERY modifier,
        -- so only the final figure is clamped below.
        units <- traverse (traverse (\((thrower, (natural, shown), rolls, pending), face) -> fmap (\modifier -> ((toInteger natural + modifier, thrower, rolls, pending), (face, shown))) modifierOf)) (zipWith zip thrown faces)
        picked <- Traversable.for units $ \dice -> case NonEmpty.nonEmpty dice of
          -- Unreachable: a unit starts at one die and only a scaling that
          -- cannot reach zero resizes it.
          Nothing -> pure ((1, Throw.thrower settled, [], []), (Nothing, Nothing))
          Just offered
            | Foldable.all ((== unstamped (NonEmpty.head offered)) . unstamped) (NonEmpty.tail offered) -> pure (NonEmpty.head offered)
            | otherwise -> do
                gs <- State.get
                answer <- Game.choose (Prompt.ChooseDieResult (Decide.deciderFor (Throw.thrower settled) gs) (Throw.thrower settled) Nothing False (fmap (asOption (Throw.thrower settled) (rerollsOf dice)) offered))
                pure (Replacement.at dice answer (NonEmpty.head offered))
        let ignoring picker valueOf = Dice.ignoreLowest picker valueOf (\die -> let ((total, thrower, rolls, pending), face) = unstamped die in (total, thrower, rolls, pending, face)) (asOption (Throw.thrower settled) (rerollsOf picked))
        kept <- ignoring (Throw.thrower settled) (\((total, _, _, _), _) -> if numbered then total else 0) (Throw.ignored settled) picked
        -- CR 706.6: any of them, so all of one value and a tie the picker breaks.
        Foldable.foldlM (\left picker -> ignoring picker (const 0) 1 left) kept (Throw.ignoredAtWill settled)
      -- A die without when its rerolls were made: the board each came up on and
      -- the group it records under are what a card can tell, and two rerolls
      -- alike in both record alike.
      unstamped ((total, thrower, rolls, pending), face) = ((total, thrower, rolls, fmap (\(_, key, entry, landed) -> (key, entry, landed)) pending), face)
      -- The rerolls the dice carry, in the order they were made.
      rerollsOf dice =
        Set.toAscList
          ( Set.fromList
              ( do
                  ((_, _, _, pending), _) <- dice
                  (stamp, _, _, _) <- pending
                  pure stamp
              )
          )
      -- One die as Prompt.ChooseDieResult shows it: its number, its thrower,
      -- its natural-result events beside a coin's, and each reroll it carries
      -- as its place among `made`, the rerolls of the dice offered beside it,
      -- which tells apart the dice Dice.ignoreLowest's key does. A planar die's
      -- number is no result (CR 901.9d): its events are the face it shows and
      -- each reroll of it.
      asOption by made ((total, thrower, rolls, pending), (face, _)) =
        ( Integer.toNaturalSaturating total,
          thrower,
          (if numbered then foldMap (\(came, _) -> [Common.naturalResult sides by came]) face else [planarRolled thrower (Just (Planechase.faceOf (Integer.toNaturalSaturating total)))])
            <> fmap (uncurry (Common.naturalResult sides)) rolls
            <> fmap (\(_, _, entry, _) -> either id (\(who, came) -> if numbered then Common.naturalResult sides who came else planarRolled who Nothing) entry) pending,
          fmap fst (filter (\(_, stamp) -> Foldable.any (\(carried, _, _, _) -> carried == stamp) pending) (zip [1 ..] made))
        )
      -- The offers are begun again only where a throw made at the same time has
      -- changed. A static offer declined stays so (Monitor Monitor's ruling);
      -- an ability activated "any time it makes sense" may be activated now
      -- (docs/decisions/whether-an-offer-declined-stands-once-another-throw-changes.md;
      -- cr-101-4d-a-reroll-declined-is-offered-again-once-another-player-rerolls).
      reopened slot = case slot of
        OpenDie (byNumber, thrower, natural, declined, finish) -> OpenDie (byNumber, thrower, natural, filter (\(_, _, kind) -> either (const True) (const False) kind) declined, finish)
        DoneDie _ -> slot
        RerolledDice dice settle -> RerolledDice (fmap reopened dice) settle
        SharedDice key inner -> SharedDice key (reopened inner)
        TakenDie _ -> slot
      shownAs = ThrownBeside.MkThrownBeside controller . fmap ((,) Nothing . showing)
      landedDice thrownFaces landed next slots =
        LandedThrow.MkLandedThrow
          { LandedThrow.showing = shownAs (fmap (either (\(_, (number, _), _, _) -> number) (\(_, _, number, _, _) -> number)) (Foldable.concatMap slotDice slots)),
            LandedThrow.offers = do
              (taken, next', slots') <- offeringAll False next (fmap reopened slots)
              pure (taken, landedDice thrownFaces landed next' slots'),
            LandedThrow.keep = do
              (_, done) <- settledSlots closed Map.empty slots
              kept <- settling True roll perDie thrownFaces landed done
              recordRerolls (foldMap (\((_, _, _, pending), _) -> pending) kept)
              -- Every roll of a rerolled die but its last
              -- (as-luck-would-have-it-counts-both-rolls-of-a-rerolled-die).
              Monad.when numbered . Foldable.for_ kept $ \((_, _, firsts, pending), _) ->
                let landings = do (_, _, Right came, _) <- pending; pure came
                 in Foldable.for_ (zipWith const (firsts <> landings) landings) (State.modify' . Event.recordEvent . uncurry (Common.replacedResult sides))
              let totals = fmap (\((total, _, _, _), _) -> total) kept
              -- CR 706.6 before the second step: an ignored roll is not offered
              -- for an adjustment.
              pure
                ( shownAs (fmap Integer.toNaturalSaturating totals),
                  do
                    -- CR 107.1b once, on the final figure, after every modifier
                    -- (data/scenarios/dice's "a shift applies to the unclamped
                    -- sum").
                    results <- fmap (fmap Integer.toNaturalSaturating) (adjusting totals)
                    pure (shownAs results, (results, fmap (\((_, thrower, faces, _), (_, shown)) -> ThrownDie.MkThrownDie {ThrownDie.thrower = thrower, ThrownDie.first = faces, ThrownDie.natural = shown}) kept))
                )
          }
  (thrownFaces, landed, dice) <- throwing roll
  pure (landedDice thrownFaces landed (0 :: Natural.Type.Natural) dice)

-- What Parun.Engine.Cost reaches through the Parun.Types.ManaAbilityPerformer
-- parameter, being unable to import this module.
--
-- `runSubgame` is CR 730.1a's runner for a subgame. Only a triggered mana
-- ability can start one: CR 605.1a's library clause keeps an activated ability
-- that plays one off the mana-ability road, and CR 605.1b has no such clause
-- (data/scenarios/game's "a triggered mana ability's subgame winner").
performManaAbility :: Runner.Runner -> ManaAbilityPerformer.ManaAbilityPerformer
performManaAbility runSubgame =
  ManaAbilityPerformer.MkManaAbilityPerformer
    { ManaAbilityPerformer.effects = performManaAbilityEffects runSubgame,
      ManaAbilityPerformer.triggered = performTriggeredManaAbility runSubgame,
      ManaAbilityPerformer.payGate = performManaPayGate runSubgame,
      ManaAbilityPerformer.optional = \source controller bound cIdx clause ->
        fmap (fmap (\players -> if Set.null players then bound else Map.insert Binding.mayPlayers players bound)) (manaAbilityMay source controller bound (ModeIndex.MkModeIndex 0) cIdx clause),
      ManaAbilityPerformer.settle = settleWith runSubgame
    }

-- CR 118.12 on a mana ability's clause, which CR 605.3b gives no stack object:
-- the SOURCE stands in for the resolving one. The seats selected are not bound
-- under Binding.gatePlayers: no mana ability prints a "they" (MTGJSON,
-- 2026-08-23).
performManaPayGate :: Runner.Runner -> ObjectId.ObjectId -> PlayerId.PlayerId -> ClauseIndex.ClauseIndex -> PayGate.PayGate -> Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural)) -> Game.Type.Game (Bool, Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural)))
performManaPayGate runSubgame source controller cIdx gate answers = do
  let offerAt = Maybe.fromMaybe cIdx (PayGate.offeredAt gate)
  asked <- maybe (payGatePaid runSubgame (Resolution.ofSource source controller Map.empty) (PayOffer.AtClause (ModeIndex.MkModeIndex 0) cIdx) Nothing Set.empty Nothing gate) pure (Map.lookup offerAt answers)
  pure (not (Set.null (Common.branchSelects (PayGate.branch gate) asked)), Map.insert offerAt asked answers)

-- CR 603.5 / 608.2d: the players who take the "may" of a mana ability's clause,
-- none for a mandatory one and Nothing where nobody does. Resolve.exercises'
-- question, the SOURCE standing in for the stack object CR 605.3b denies. An
-- option impossible for a player is not offered to them.
manaAbilityMay :: ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game (Maybe (Set.Set Recipient.Recipient))
manaAbilityMay source controller env idx cIdx clause = case Clause.optionality clause of
  Optionality.Mandatory -> pure (Just Set.empty)
  Optionality.Optional asker _ -> do
    gs <- State.get
    let resolution = Resolution.ofSource source controller env
        able pid = not (Common.clauseIsImpossibleFor Binding.mayPlayers pid Feasibility.AsOption resolution gs clause)
    answers <-
      Foldable.foldlM
        ( \made pid -> do
            asked <- State.get
            decision <- Game.choose (Prompt.ChooseOptional (Decide.deciderFor pid asked) pid source idx cIdx made)
            pure (made |> (pid, decision))
        )
        Seq.empty
        (filter able (Common.apnapDecidersOf asker resolution gs))
    let yes = Set.fromList (fmap (Recipient.ToPlayer . fst) (filter ((== OptionalDecision.Exercises) . snd) (Foldable.toList answers)))
    pure (if Set.null yes then Nothing else Just yes)

-- CR 605.4a: apply one triggered mana ability where it stands. CR 605.1b's
-- classification and CR 603.4's intervening "if" are already spent by
-- Parun.Engine.Cost.applyManaTriggers.
--
-- No stack object, so the SOURCE stands in for the resolving one, and what the
-- event bound is the whole environment: Binding.manaSource, which is how Wild
-- Growth's "its controller" names the land rather than the Aura, and
-- Binding.triggerPlayer.
--
-- A SOURCELESS pending trigger cannot arrive: no inherent ability the rulebook
-- states adds mana.
--
-- Unprinted: a modal triggered mana ability, which would want the CR 700.2b
-- prompt TriggerPlacement.placeBorne raises; only a FORCED selection is applied.
-- Parun.CardSpec's "CR 605.1b no card writes a trigger limit, a mode choice or
-- an unread clause rider on a triggered mana ability" keeps it out of card
-- data.
--
-- Its resolution is recorded with the mana it added to every pool, the source's
-- own (CR 106.3;
-- cr-605-4a-tyvar-counts-the-mana-of-a-creature-s-triggered-mana-ability).
performTriggeredManaAbility :: Runner.Runner -> PendingTrigger.PendingTrigger -> Game.Type.Game ()
performTriggeredManaAbility runSubgame pending = Mana.producing $ case PendingTrigger.source pending of
  TriggerSource.Sourceless -> pure ()
  TriggerSource.OfObject source -> do
    let controller = PendingTrigger.controller pending
        modal = TriggeredAbility.modal (PendingTrigger.ability pending)
        -- Every PRINTED mode is fillable, by CR 605.1b's no-target clause.
        -- Zipped against the modes rather than counted through Modal.modeCount,
        -- whose Natural predecessor would underflow on a modeless ability.
        every = Set.fromList (fmap fst (zip (fmap ModeIndex.MkModeIndex [0 ..]) (Modal.modeEffects modal)))
        bound =
          Map.union
            (Binding.targetsOf (PendingTrigger.bindings pending))
            ( Map.fromList
                [ (Binding.triggerSource, Set.singleton (Recipient.ToObject source)),
                  (Binding.you, Set.singleton (Recipient.ToPlayer controller))
                ]
            )
    gs <- State.get
    -- CR 113.7a / 613.1f: the arms carry what their names mean to this ability.
    -- A regression fence: `jq` over data/cards/ for a triggered ability holding
    -- both AddMana and ArmDelayedTrigger, 2026-11-13, finds only Kari Zev, Crew
    -- of Two's attack trigger, no mana ability; a Mana Flare that drew at the
    -- next upkeep would refute it.
    let carrying = Projection.carryingDelayed (TriggeredAbility.name (PendingTrigger.ability pending)) (Projection.delayedSnapshotOf source gs)
        -- CR 608.2c / 603.5: each clause's printed "if" and "may", the way
        -- Resolve.gateHolds and Resolve.exercises ask them of a stack object
        -- (Snowfall's scenarios).
        runClause acc (mi, cIdx, clause) = do
          now <- State.get
          let env = Map.union acc bound
              holds = Foldable.all (Condition.holds (Projection.viewWithLastKnownAnywhere now) (Slots.effectContext now (Resolution.ofSource source controller env) (PendingTrigger.bindings pending)) now source) (Clause.condition clause)
          accepted <- if holds then manaAbilityMay source controller env (ModeInstance.index mi) cIdx clause else pure Nothing
          case accepted of
            Nothing -> pure acc
            Just players ->
              let fixed = if Set.null players then bound else Map.insert Binding.mayPlayers players bound
               in runCarrying runSubgame source controller fixed acc (fmap carrying (Clause.effects clause))
    case Modal.forcedSelection every (Modal.Type.selection modal) of
      Nothing -> pure ()
      Just selection -> Monad.void (Foldable.foldlM runClause Map.empty (Modal.modesClauses selection modal))
    let pooled = Natural.length . Foldable.concatMap Production.unitsOf . GameState.manaPool
    State.modify' $ \after -> Event.recordEvent (GameEvent.ManaAbilityResolved (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = source, ManaAbilityResolved.amount = Natural.minusSaturating (pooled after) (pooled gs)})) after

-- CR 405.6c: run some non-mana effects of a mana ability, in printed order.
-- CR 605.3b gives the ability no stack object, so the SOURCE stands in for the
-- resolving one. The amounts its cost's payment bound arrive on
-- Scratch.ambientAmounts.
--
-- CR 608.2c / 608.2d: each effect reads the slots handed in and the ones its
-- predecessors bound, and the answer is all of them.
--
-- Unprinted: an object of the ability's own to carry the OBJECTS that payment
-- bound; a read of one would fall through to the source PERMANENT's bindings.
-- Parun.AbilitySlotLintSpec's "CR 405.6c no card writes a mana ability whose
-- other effects read an object its cost paid" keeps that read out of card data.
--
-- CR 113.7a / 613.1f: nor has it an object to freeze its source's delayed
-- abilities on, so each arm carries the one its name means to the ability named
-- `reader`
-- (myr-welder-s-acquired-mana-ability-arms-the-delayed-trigger-of-its-card).
performManaAbilityEffects :: Runner.Runner -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
performManaAbilityEffects runSubgame source reader controller bound effects = do
  gs <- State.get
  -- CR 109.5's "you" and the reserved self slot (CR 113.7) are bound here,
  -- there being no ability object to stamp.
  --
  -- CR 605.3b: performed as no outer effect, so one activated while its own
  -- permanent's ability resolves causes what it does as a mana ability, not as
  -- that ability.
  Event.causedBy Nothing $
    runCarrying
      runSubgame
      source
      controller
      ( Map.fromList
          [ (Binding.triggerSource, Set.singleton (Recipient.ToObject source)),
            (Binding.you, Set.singleton (Recipient.ToPlayer controller))
          ]
      )
      bound
      (fmap (Projection.carryingDelayed reader (Projection.delayedSnapshotOf source gs)) effects)

-- CR 608.2c: run instructions that have no stack object in printed order, with
-- `holder` both resolving and source (CR 113.7), carrying what each one binds
-- onto `holder` into the slot maps of the next. A group of several objects is
-- carried as their recipients (data/scenarios/sacellum-godspeaker-*). `fixed`
-- is unioned in under every instruction; the slots an instruction defines are
-- cleared off `holder` first, so a stale value cannot stand in for one it never
-- bound.
runCarrying :: (Foldable t) => Runner.Runner -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> t (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
runCarrying runSubgame holder controller fixed =
  let holderBindings gs = case Game.lookupObject holder gs of
        Just obj -> Object.bindings obj
        Nothing -> Map.findWithDefault Map.empty holder (GameState.detachedBindings gs)
      run bound effect = do
        let defined = Slots.boundSlots effect
            env = Map.union bound fixed
        State.modify' $ \gs ->
          (Common.overHolderBindings holder (\x -> Map.withoutKeys x defined) gs)
            { GameState.detachedBindings = Map.adjust (\x -> Map.withoutKeys x defined) holder (GameState.detachedBindings gs)
            }
        applyEffectWith runSubgame (Resolution.ofSource holder controller env) env effect
        after <- State.get
        let carried = Binding.recipientsBySlot (Binding.targetsOf (holderBindings after)) (holderBindings after)
        pure (Map.union (Map.filter (not . Set.null) (Map.restrictKeys carried defined)) bound)
   in Foldable.foldlM run

-- "Activate only any time it makes sense" reaches a die being rolled (Pippa,
-- Duchess of Dice's rulings of 2020-02-29), and a coin just flipped the same
-- way. No priority falls inside a roll or a flip (CR 117.1, 117.3b), so each
-- ability ActivationRestriction.DuringThrow marks is offered through the gate a
-- priority activation takes and resolves at once. Parun.CardSpec keeps such an
-- ability to an untargeted Effect.Rethrow, which is what lets Prompt.Rethrow
-- ask for it.
--
-- In APNAP order, and within a player in object order, behind the static
-- offers: only where the roller's pick (CR 706.2b) starts.
windowAbilities :: GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId, ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
windowAbilities opened =
  do
    pid <- Game.apnapOrder opened
    oid <- Activatable.activationSources pid opened
    ability <- Activatable.abilitiesFor oid opened
    Monad.guard (Foldable.elem ActivationRestriction.Type.DuringThrow (ActivatedAbility.restrictions ability))
    pure (pid, oid, ability)

-- | CR 705.1's coins, every one flipped and none yet read: the window Goblin
-- Bookie's "reflip any coin" is activated in, answering the places of the coins
-- to be flipped again (Parun.Engine.Event.Flip.flipSettled does it). The
-- flipper picks which standing activation is offered next; its payer then picks
-- the coin it reaches (CR 608.2d), asked over each of `places` in turn, each
-- question showing every coin
-- (coin/cr-705-1-goblin-bookie-reflips-one-of-krark-s-thumb-s-coins-before-the-flipper-keeps-one).
reflipWindow :: Runner.Runner -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Type.Natural] -> Game.Type.Game [Natural.Type.Natural]
reflipWindow runSubgame flipper faces places = do
  let shown = fmap (fmap ThrowResult.CoinCameUp) faces
      open = ThrownBeside.MkThrownBeside flipper (NonEmpty.toList shown)
      offering offers = do
        (standing, _) <- Common.withThrowing 0 open (State.gets (\gs -> filter (\(payer, _, (oid, ability)) -> Activatable.activatable payer oid ability gs) offers))
        picked <- Dice.pickModifier flipper (const Nothing) standing
        case picked of
          Nothing -> pure []
          Just ((payer, _, (oid, ability)), rest) -> do
            reflipped <- asking payer oid ability places
            if Foldable.null reflipped then offering rest else pure reflipped
      asking payer oid ability remaining = case remaining of
        [] -> pure []
        place : later -> do
          gs <- State.get
          answer <- Game.choose (Prompt.Rethrow (Decide.deciderFor payer gs) payer shown place (Just (ActivatedAbility.cost ability)))
          case answer of
            OptionalDecision.Declines -> asking payer oid ability later
            OptionalDecision.Exercises -> do
              -- Each coin once, however many asked for it: a reflip records
              -- nothing, so only the last shows.
              (_, again) <- Common.withThrowing place open (activateWhileRolling runSubgame payer oid ability)
              pure (ListUtils.nubOrdOn id (fmap fst again))
  offers <- State.gets (fmap (\(pid, oid, ability) -> (pid, Just oid, (oid, ability))) . windowAbilities)
  offering offers

-- | `payer` takes the reroll the modifier `stated` states on the die permanent
-- `die`, paying CR 706.2a's cost, and the die's roller rerolls it. A payment
-- that fails leaves the die as it was.
rerollShownDieWith :: Runner.Runner -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
rerollShownDieWith runSubgame payer stated die = do
  gs <- State.get
  Foldable.for_ (Foldable.find (\(s, _, d, _) -> s == stated && d == die) (Dice.shownDieRerolls gs)) $ \(_, offer, _, roller) -> do
    -- Spent as throwSettled's `askPaying` spends it.
    State.modify' (Dice.spendLimit (Just stated) offer)
    paid <- case ModifiedRoll.cost offer of
      Nothing -> pure True
      Just cost -> do
        rollerWindow runSubgame roller payer cost
        fmap (Maybe.isJust . fst) (payGateCost runSubgame (PaymentMoment.DuringResolution Seq.empty False) Map.empty (PaymentSubject.ForNeither Nothing (ManaNarrowing.resolvingFrom stated)) payer stated cost)
    if paid
      then Damage.rerollShownDie throwDice runSubgame roller die
      else State.modify' (Dice.unspendLimit (Just stated) offer)

-- CR 706.2a's second sentence: a modifier with a mana cost gives the player who
-- ROLLED a chance to activate mana abilities before it applies, as a mana
-- window over an EMPTY cost. None where the roller is the payer, whose payment
-- opens their CR 605.3a window anyway.
rollerWindow :: Runner.Runner -> PlayerId.PlayerId -> PlayerId.PlayerId -> Cost.Type.Cost Keyword.Type.Keyword -> Game.Type.Game ()
rollerWindow runSubgame roller payer cost =
  Monad.when (roller /= payer && maybe False (not . Cost.requiresNoMana) (Cost.Type.mana cost)) $
    Monad.void (Cost.payManaWindow (performManaAbility runSubgame) Set.empty Nothing (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced roller Nothing (\mc -> pure (mc, [])) (ManaCost.MkManaCost []))

-- Activate an ability inside a throw's or a flip's window and resolve it at
-- once: CR 602.2b's cost, with CR 601.2f's adjustments, and no stack object.
-- Parun.CardSpec keeps these abilities to one untargeted mode and no X, so
-- there is nothing else to announce.
--
-- A window opened by an entry's flip falls inside runEntry's loop, so the whole
-- activation runs with the entering permanents held off the battlefield
-- (CR 614.12a).
activateWhileRolling :: Runner.Runner -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
activateWhileRolling runSubgame pid oid ability = Throwing.throwingFor Nothing . Common.withEnteringHeldOff . Event.activating $ do
  before <- State.get
  -- CR 602.2b: recorded with no stack object to name, and under way as such.
  let activation = Game.activationBy AbilityKind.NonManaAbility pid Nothing oid (Just ability)
      cost = ActivatedAbility.cost ability
      gathered = Cost.activationAdjustments Set.empty (AbilityWasActivated.facts activation) pid oid before
      paying = Cost.announcing cost (Activatable.spendableFor oid ability before (Seq.singleton (ModeIndex.MkModeIndex 0)))
  State.modify' (Event.nowActivating activation)
  announced <- Cost.announceNonManaActivation paying 0 pid oid ability gathered before cost
  adjustments <- Cost.announceReductions pid oid before announced gathered
  (payment, manaPayment) <- Cost.payNonManaActivation (const False) (performManaAbility runSubgame) before Nothing paying pid oid ability cost (Cost.totalWith adjustments announced)
  case payment of
    -- CR 734.1: the payment already reversed the activation back to `before`.
    Payment.Unpaid -> pure ()
    -- CR 602.2b: the activation is recorded with no stack object to name, so a
    -- trigger copying "that ability" copies nothing
    -- (docs/decisions/whether-copying-an-activation-that-never-reached-the-stack-copies-anything.md).
    Payment.Paid paidSlots -> do
      State.modify' (ActivationRestriction.recordActivation oid ability)
      State.modify' (ActivationRestriction.logActivation before pid oid (Just ability) AbilityKind.NonManaAbility Set.empty)
      State.modify' (Event.recordEvent (GameEvent.AbilityActivated (Game.activationPaidFor paidSlots activation)))
      State.modify' (Event.recordTaxes pid (Natural.length (foldMap ManaPayment.units manaPayment)) (PlayerEffect.activationTaxes Set.empty (AbilityWasActivated.facts activation) pid oid before))
      State.modify' (Cost.armSpentOnAbility pid (foldMap ManaPayment.units manaPayment) Nothing)
      let modal = ActivatedAbility.modal ability
          every = Set.fromList (fmap fst (zip (fmap ModeIndex.MkModeIndex [0 ..]) (Modal.modeEffects modal)))
          bound =
            Map.fromList
              [ (Binding.triggerSource, Set.singleton (Recipient.ToObject oid)),
                (Binding.you, Set.singleton (Recipient.ToPlayer pid))
              ]
      Foldable.for_ (Modal.forcedSelection every (Modal.Type.selection modal)) $ \selection ->
        Foldable.traverse_ (applyEffectWith runSubgame (Resolution.ofSource oid pid bound) bound) (Modal.modesEffects selection modal)

-- CR 101.4: the choices of an instruction Common.announces names, made under
-- `legal` and not acted on, in a state the caller undoes (Common.announcing).
announceWith :: Runner.Runner -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()
announceWith runSubgame resolving source controller effect legal =
  let resolution = Resolution.MkResolution {Resolution.resolving = resolving, Resolution.source = source, Resolution.controller = controller, Resolution.legal = legal}
   in case effect of
        Effect.PlayerSacrifices payload -> Zones.announceSacrifices resolution payload
        Effect.Discard payload -> Zones.announceDiscard resolution payload
        _ -> applyEffectWith runSubgame resolution legal effect

-- CR 608.2c: a loop body's instructions in written order, each read against
-- what the loop's earlier instructions bound. The maps handed down win, being
-- CR 608.2b's re-validated targets (data/scenarios/zone-change's Ad Nauseam
-- scenarios).
applyLoopBody :: Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
applyLoopBody runSubgame resolution chosen bodyDefined body =
  let applyOne began effect = do
        defined <- State.gets (\gs -> Map.restrictKeys (Binding.targetsOf (Slots.slotBindings (Resolution.resolving resolution) gs)) bodyDefined)
        applyEffectAsOf began runSubgame (resolution {Resolution.legal = Map.union (Resolution.legal resolution) defined}) (Map.union chosen defined) effect
   in Common.applyClauseEffects (Resolution.resolving resolution) (Resolution.source resolution) applyOne (Foldable.toList body)

-- The offer itself: who was offered this gate's cost, and which of them paid?
-- CR 118.12's MANDATORY limb is not offered: a mandatory cost the payer can
-- afford leaves nothing to choose, and CR 118.3 is asked first so an unpayable
-- one takes the "can't" branch with no prompt either.
--
-- Narrowed by `announcedOnly` to the seats that announced this branch of a
-- CR 608.2d pair.
--
-- In CR 101.4's APNAP order, each payer told which option and objects the
-- payers before them paid with (CR 101.4b). Nothing a payer chose has happened
-- when the next is asked, since each rehearsal is undone (Parun.ResolveSpec's
-- "a later opponent is told"). Only then does every payment happen, made again
-- from its answers, and two or more are ONE event (Perforating Artist's
-- ruling), which CR 603.10a's look-back reads. A payment the others have since
-- made fail asks its payer again (payAgain). A lone payment's staying outside
-- the bracket is a fence.
--
-- The mana windows are not in the event: every payer's window closes, in APNAP
-- order, before any payment is made (CR 601.2g, 605.3a;
-- cr-605-3a-each-altar-sacrifice-paying-for-rhystic-tutor-is-its-own-event).
--
-- A player the reference names who has LEFT the game stays in this list and is
-- answered unpaid by payGatePaidBy, CR 800.4f.
--
-- CR 118.12 / 118.12a: the payment is caused by the spell or ability resolving
-- (ajanis-last-stand-makes-an-avatar-discarded-to-an-opponents-painful-quandary).
--
-- A Jointly gate is one offer to the players named as a team: jointOffer
-- settles it into each sharer's own mandatory share, paid as above. Every
-- player named still playing answers the team's answer.
--
-- `consequence` is what follows from the answers, where it is carried out here
-- rather than by the caller, which no Jointly gate has.
payGatePaid :: Runner.Runner -> Resolution.Resolution -> PayOffer.PayOffer -> Maybe (Set.Set PlayerId.PlayerId) -> Set.Set PlayerId.PlayerId -> Maybe (Consequence.Consequence (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))) -> PayGate.PayGate -> Game.Type.Game (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))
payGatePaid runSubgame resolution offer announced committed consequence gate =
  let mandatory g = g {PayGate.obligation = PayObligation.Mandatory}
   in caused resolution $ do
        gs <- State.get
        let named = Common.announcedOnly announced (Common.apnapDecidersOf (PayGate.payer gate) resolution gs)
        case PayGate.grouping gate of
          -- A COMMITTED payer already chose to pay when they announced the
          -- branch, so their offer is CR 118.12's mandatory limb.
          PayerGrouping.Severally ->
            payOffers runSubgame resolution offer consequence gate (fmap (\payer -> (payer, if Set.member payer committed then mandatory gate else gate)) named)
          PayerGrouping.Jointly -> do
            let team = filter (\x -> Foldable.elem x (Game.stillPlaying gs)) named
            shares <- jointOffer resolution offer committed gate team
            paid <- maybe (pure Map.empty) (payOffers runSubgame resolution offer Nothing gate) shares
            let together = Maybe.isJust shares && Foldable.all Maybe.isJust paid
            pure (Map.fromList (fmap (\payer -> (payer, Nothing)) named <> fmap (\payer -> (payer, if together then Just (Maybe.fromMaybe 0 (Monad.join (Map.lookup payer paid))) else Nothing)) team))

-- payGatePaid's offers made, each payer with the gate offered to them, in the
-- order given; `gate` is the offer as printed. `consequence` is run after the
-- offer where it is one player's: there is no other payment for it to join and
-- no later player to choose ahead of, and what triggers on not paying still
-- finds the source its sacrifice takes (Thought Lash).
payOffers :: Runner.Runner -> Resolution.Resolution -> PayOffer.PayOffer -> Maybe (Consequence.Consequence (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))) -> PayGate.PayGate -> [(PlayerId.PlayerId, PayGate.PayGate)] -> Game.Type.Game (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))
payOffers runSubgame resolution offer consequence gate offers = do
  gs <- State.get
  let offerTo payer = Maybe.fromMaybe gate (List.lookup payer offers)
      several = Foldable.length offers > 1
      answerOf (plan, chose) = Common.declinedWith (ChosenAhead.picked chose) (Common.payerAnswerOf gs plan)
      -- A player who does not pay then chooses for what follows, as "they".
      rehearse earlier payer = do
        plan <- payGatePaidBy runSubgame resolution offer (fmap (fmap answerOf) earlier) payer (offerTo payer)
        chose <- case consequence >>= Consequence.announce of
          Just choose
            | several && Maybe.isNothing (snd plan) -> Common.announcing gs (Common.takenBy (fmap (fmap answerOf) earlier)) choose [Map.insert Binding.gatePlayers (Set.singleton (Recipient.ToPlayer payer)) (Resolution.legal resolution)]
          _ -> pure []
        pure (plan, Maybe.fromMaybe Common.nothingAnnounced (Maybe.listToMaybe chose))
      -- The option each payment was made with, against the options the
      -- rehearsal offered.
      --
      -- Unprinted: a branch or mark naming that option here, off a loop's
      -- per-member offer; Parun.CardSpec's "CR 118.12 no card names the option
      -- paid outside a loop's per-member offer" keeps it out of card data.
      optionOf payer attempts = case Seq.viewr attempts of
        _ :> (_, cost, _) -> Common.payGateOption (snd (Common.gateCostOf resolution (offerTo payer) gs)) cost
        Seq.EmptyR -> 0
      answeredBy made = fmap (\(payer, ((attempts, bound), _)) -> (payer, bound, optionOf payer attempts)) (Foldable.toList made)
      outcomesOf made = Map.fromList (fmap (\(payer, bound, option) -> (payer, option <$ bound)) (answeredBy made))
      -- PayGate.marks: the source performs each outcome's act. IfPaid once
      -- anybody has paid, carrying the mana every payer spent (CR 702.24a) and
      -- every player who paid. IfNotPaid for the players who did not pay,
      -- before the clause's sacrifice, so CR 603.10's board still holds the
      -- source: Heart of Bogardan.
      --
      -- Unprinted: an act on IfNonePaid, recorded nowhere; Parun.Codec.PayGate
      -- rejects it.
      settleUp made = do
        let answered = answeredBy made
            outcomes = outcomesOf made
            paid = Foldable.foldr Binding.mergePaid Map.empty (Maybe.mapMaybe (\(_, bound, _) -> bound) answered)
            selected branch = case branch of
              PayBranch.IfNonePaid -> []
              _ -> filter (\payer -> Set.member payer (Common.branchSelects branch outcomes)) (fmap (\(payer, _, _) -> payer) answered)
            spentOn branch = case branch of
              PayBranch.IfPaid _ -> Binding.Type.mana =<< Map.lookup Binding.paidMana paid
              _ -> Nothing
        State.modify' (Common.foldPaid (Resolution.resolving resolution) paid)
        Foldable.for_ answered $ \(payer, bound, _) ->
          recordAnswer resolution gate payer [snd (Common.gateCostOf resolution (offerTo payer) gs)] bound
        Foldable.for_ (Map.toAscList (PayGate.marks gate)) $ \(branch, action) ->
          Monad.unless (Foldable.null (selected branch)) (State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed action (Resolution.source resolution) Nothing (spentOn branch) (selected branch) Nothing))))
      -- The choices are what the consequence asks first, in the order given.
      perform made act = Replay.replaying (Foldable.concatMap (ChosenAhead.answers . snd . snd) made) (Consequence.perform act (outcomesOf made))
      inside = Monad.mfilter (\act -> several && Consequence.joins act) consequence
  made <- payRehearsed runSubgame (Resolution.source resolution) (\payer -> Common.gateSubject resolution (offerTo payer) gs) False False rehearse (fmap (\act made -> settleUp made *> perform made act) inside) (fmap fst offers)
  Monad.when (Maybe.isNothing inside) (settleUp made)
  -- CR 118.12 / 608.2c: a payment is an action too, and what it ended is over
  -- before the clause it is for
  -- (braids-arisen-nightmare-s-opponent-may-sacrifice-the-creature-her-sacrifice-returned).
  Common.observeAction (settleWith runSubgame) (Just (Resolution.resolving resolution))
  State.modify' Trigger.fileBoards
  Monad.when (Maybe.isNothing inside) (Foldable.for_ consequence (perform made))
  pure (outcomesOf made)

-- CR 118.12: what `payer` answered a gate: the mana they paid it with, or each
-- of the offers refused, each given as its options. Only an optional offer of
-- mana alone is recorded as refused, whether or not its payer could afford it
-- (CR 118.3), and a player who has left the game refuses nothing:
-- docs/decisions/what-a-tax-is-and-who-did-not-pay-the-1.md.
recordAnswer :: Resolution.Resolution -> PayGate.PayGate -> PlayerId.PlayerId -> [NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Type.Keyword)] -> Maybe (Map.Map SlotName.SlotName Binding.Type.Binding) -> Game.Type.Game ()
recordAnswer resolution gate payer offered paid = do
  playing <- State.gets (Foldable.elem payer . Game.stillPlaying)
  let record answer = State.modify' (Event.recordEvent (GameEvent.CostAnswered (CostAnswered.MkCostAnswered payer (Resolution.controller resolution) answer)))
      spent = maybe 0 (Natural.length . Mana.unwrap) (Binding.Type.mana =<< Map.lookup Binding.paidMana =<< paid)
  case paid of
    Just _ -> Monad.when (spent > 0) (record (CostAnswer.Paid spent))
    Nothing ->
      let refuse options = case options of
            Cost.Type.MkCost (Just mana) [] :| [] -> record (CostAnswer.Declined (CostAdjustments.Engine.applyAdjustments CostAdjustments.Engine.noAdjustments mana))
            _ -> pure ()
       in Monad.when (playing && PayGate.obligation gate == PayObligation.Optional) (Foldable.traverse_ refuse offered)

-- CR 805.2 / 118.12: a Jointly gate's one offer to `team`, the players it names
-- still playing, in APNAP order, as each sharer's mandatory share of the cost;
-- Nothing when the team does not pay. The team answers through its primary
-- player: whether to pay (unless the cost is mandatory or every player
-- committed to it) and which permanents, from everything any of the team
-- controls matching the cost (the rulings of My Forces Are Innumerable and Bow
-- to My Command).
--
-- A sacrifice's pick is elided where the count leaves no choice; a total-power
-- tap's never, the total being the team's. A share is the gate's component
-- narrowed to the picked permanents its controller controls, exactly that many,
-- which Cost.pay takes without asking again. CR 118.3 first: a team that cannot
-- pay between them is not asked.
--
-- CR 734.1: an answer outside the offer, or one short of the count or the
-- total, is reversed and the team asked again; the same answer twice stands as
-- declined
-- (bow-to-my-command-a-total-power-of-7-is-reversed-and-the-team-asked-again).
--
-- A cost Common.jointComponent refuses, or a choice of costs, is offered to
-- nobody; Parun.CardSpec's "no card writes a joint offer the team cannot split"
-- keeps both out of card data.
jointOffer :: Resolution.Resolution -> PayOffer.PayOffer -> Set.Set PlayerId.PlayerId -> PayGate.PayGate -> [PlayerId.PlayerId] -> Game.Type.Game (Maybe [(PlayerId.PlayerId, PayGate.PayGate)])
jointOffer resolution offer committed gate team = do
  gs <- State.get
  let (slots, options) = Common.gateCostOf resolution gate gs
  case (team, options) of
    (first : _, option :| [])
      | Just component <- Common.jointComponent option -> do
          let asker = Maybe.fromMaybe first (Foldable.find (== Game.primaryOf gs first) team)
              decider = Decide.deciderFor asker gs
              forced = PayGate.obligation gate == PayObligation.Mandatory || Foldable.all (\x -> Set.member x committed) team
              among picked = Filter.Type.Or (fmap Filter.Type.IsObject (Set.toAscList picked))
              shareOf part = gate {PayGate.grouping = PayerGrouping.Severally, PayGate.cost = CostChoice.MkCostChoice (NonEmpty.singleton option {Cost.Type.components = [part]}), PayGate.obligation = PayObligation.Mandatory}
              split pools part chosen = do
                (payer, mine) <- pools
                let picked = Set.intersection chosen (Set.fromList mine)
                Monad.guard (not (Set.null picked))
                pure (payer, shareOf (part picked))
              offered payable pick =
                let attempt failed = do
                      decision <- if forced then pure PaymentDecision.Pays else Game.chooseRestarting (Common.restartingOffer gate) (Prompt.ChooseToPay decider asker (Resolution.resolving resolution) offer option Seq.empty)
                      if decision /= PaymentDecision.Pays
                        then pure Nothing
                        else do
                          (chosen, shares) <- pick
                          Common.payAgain failed chosen shares id attempt
                 in if not payable
                      then pure Nothing
                      else attempt Set.empty
          case component of
            CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed n)) criterion _) -> do
              -- None from a member this resolution can't cause to sacrifice.
              let pools = fmap (\payer -> (payer, Common.causable CausedAct.Sacrifice payer resolution gs (Replacement.sacrificeCandidates (Just payer) slots payer (Just (Resolution.source resolution)) criterion gs))) team
                  pool = Foldable.concatMap snd pools
                  part picked = CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed (Natural.length picked))) (Filter.Type.And [criterion, among picked]) Set.empty)
              offered (Natural.length pool >= n) $ do
                chosen <-
                  if n == 0 || Natural.length pool <= n
                    then pure (Set.fromList (List.genericTake n pool))
                    else Game.choose (Prompt.ChooseSacrifices decider asker (Resolution.source resolution) pool n Seq.empty)
                pure
                  ( chosen,
                    if Set.isSubsetOf chosen (Set.fromList pool) && Natural.length chosen == n
                      then Just (split pools part chosen)
                      else Nothing
                  )
            CostComponent.TapForTotalPower (TapForTotalPower.MkTapForTotalPower n criterion keyword TotalPowerAct.Tap) -> do
              let pools = fmap (\payer -> (payer, filter (\c -> Projection.controllerOf c gs == Just payer) (Cost.tapCandidates (Snapshot.each gs) slots payer (Resolution.source resolution) criterion))) team
                  powers = do
                    (payer, mine) <- pools
                    c <- mine
                    pure (c, Cost.tapPower keyword payer (Resolution.source resolution) c gs)
                  total picked =
                    Foldable.sum
                      (fmap snd (filter (\(c, _) -> Set.member c picked) powers))
                  part picked = CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed (Natural.length picked)) (Filter.Type.And [criterion, among picked]) Nothing TapState.Tapped)
              offered (Foldable.sum (fmap (max 0 . snd) powers) >= toInteger n) $ do
                chosen <- Game.choose (Prompt.ChooseForTotalPower decider asker (Resolution.source resolution) TotalPowerAct.Tap powers n)
                pure
                  ( chosen,
                    if Set.isSubsetOf chosen (Set.fromList (fmap fst powers)) && total chosen >= toInteger n
                      then Just (split pools part chosen)
                      else Nothing
                  )
            _ -> pure Nothing
    _ -> pure Nothing

-- CR 118.12a over CR 608.2f's loop: the members whose ForEach.payGate branch
-- selects anybody, in the loop's own order. CR 101.4: every payer answers all
-- of their offers before the next payer in APNAP order answers theirs (Killing
-- Wave's and Whirlwind Denial's rulings), told what the payers before them
-- answered for THAT member, or for their own offer where the members are the
-- payers (CR 101.4b). Affordability is of everything the payer has agreed to so
-- far (CR 118.3), plus the life their teammates sharing a total have agreed to
-- pay (CR 810.9b, "CR 810.9b Killing Wave caps two teammates' payments at the
-- team's life total") and the cards the payers before them agreed to have
-- someone draw (CR 121.2b, data/scenarios/decoy-gambit).
--
-- Unprinted: a loop's offers having different players draw, whose slot is read
-- for the later member alone.
--
-- Each payer pays everything they agreed to as ONE payment: Killing Wave paid
-- for three creatures is one loss of 3X life. Every payer's is one event once
-- all have chosen what they pay with, but for an offer of mana alone, paid in
-- turn. A payer whose combined payment fails has paid for none of them, and is
-- asked again (CR 734.1; "CR 734.1 a Spirit owner whose payment for Cut the
-- Tethers fails is asked again"). No body runs until every payment is made, and
-- what the payments bound is folded on first (foldPaid).
--
-- A loop over numbers offers the same way, one offer per number (numberOffers;
-- rottenmouth-viper-each-opponent-makes-every-choice-before-the-next).
--
-- Unprinted: a loop over numbers whose gate reads the loop's number, which no
-- offer binds; Parun.EffectLintSpec's "no pay-gated ForEachNumber's gate reads
-- its number" keeps it out of card data.
memberOffers :: Runner.Runner -> Resolution.Resolution -> SlotName.SlotName -> Maybe (Consequence.Consequence [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> [Recipient.Recipient] -> PayGate.PayGate -> Game.Type.Game [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]
memberOffers runSubgame resolution slot =
  loopOffers runSubgame resolution PayOffer.ForMember (\member -> Map.insert slot (Set.singleton member) (Resolution.legal resolution))

numberOffers :: Runner.Runner -> Resolution.Resolution -> Consequence.Consequence [(Natural.Type.Natural, (Set.Set PlayerId.PlayerId, [Response.Response]))] -> [Natural.Type.Natural] -> PayGate.PayGate -> Game.Type.Game ()
numberOffers runSubgame resolution consequence numbers gate =
  let selecting = filter (not . Set.null . fst . snd) . fmap (fmap (Bifunctor.first (Common.branchSelects (PayGate.branch gate))))
   in Monad.void (loopOffers runSubgame resolution PayOffer.ForNumber (const (Resolution.legal resolution)) (Just consequence {Consequence.perform = Consequence.perform consequence . selecting}) numbers gate)

-- Each member with its offer's answers and what its payer chose for the body in
-- answering, the offer made under the map `legalFor` gives it. `consequence` is
-- the body, run here once every answer is in, in the payments' own event or
-- after it. A lone payer chooses for it as it runs: Read the Runes' discards
-- follow its sacrifices.
--
-- Unprinted: several payers of one member's offer whose body asks one of them
-- to choose, who chooses as the body runs. Parun.CardSpec's "CR 101.4 no
-- per-member offer leaves its shape to the engine" keeps it out of card data.
--
-- Unprinted: a gate reading what an earlier loop bound for the member
-- (Binding.perMember), which the offer does not put in scope;
-- Parun.EffectLintSpec's "no pay-gated ForEach's gate reads an earlier loop's
-- or vote's per-member amount" keeps it out of card data.
loopOffers :: (Eq member) => Runner.Runner -> Resolution.Resolution -> (member -> PayOffer.PayOffer) -> (member -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)) -> Maybe (Consequence.Consequence [(member, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> [member] -> PayGate.PayGate -> Game.Type.Game [(member, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]
loopOffers runSubgame resolution offerOf legalFor consequence members gate = do
  gs <- State.get
  let resolutionFor member = resolution {Resolution.legal = legalFor member}
      payersOf member = Common.apnapDecidersOf (PayGate.payer gate) (resolutionFor member) gs
      offeredTo payer = filter (Foldable.elem payer . payersOf) members
      payers = filter (not . Foldable.null . offeredTo) (Game.apnapOrder gs)
      agreedIn entries = do
        (_, (Just taken, _)) <- Foldable.toList entries
        pure taken
      -- A loop over players offering each their own payment: the members differ,
      -- but the offer is the same one.
      ownOffer payer member = offerOf member == PayOffer.ForMember (Recipient.ToPlayer payer)
      agreeOne earlier payer entries member = do
        (slots, options) <- State.gets (Common.gateCostOf (resolutionFor member) gate)
        let told = do
              (p, ((attempts, bound), theirs)) <- Foldable.toList earlier
              (m, (taken, chose)) <- Foldable.toList theirs
              Monad.guard (m == member || (ownOffer p m && ownOffer payer member))
              pure (p, Common.declinedWith (ChosenAhead.picked chose) (maybe (PayerAnswer.Declined Set.empty) (Common.narrowedTo (Common.payerAnswerOf gs (attempts, bound)) . snd) taken))
            teammates = do
              (p, (_, theirs)) <- Foldable.toList earlier
              Monad.guard (Foldable.elem p (Game.lifeSharers payer gs))
              fmap (Cost.lifePart . snd) (agreedIn theirs)
            drawn = do
              (_, (_, theirs)) <- Foldable.toList earlier
              (_, cost) <- agreedIn theirs
              let part = Cost.drawPart cost
              Monad.guard (not (Foldable.null (Cost.Type.components part)))
              pure part
            owed = fmap Cost.together (NonEmpty.nonEmpty (fmap snd (agreedIn entries) <> teammates <> drawn))
        agreed <- Common.payGateAgreed resolution (offerOf member) (Seq.fromList told) payer gate slots owed options
        pure (entries |> (member, (fmap ((,) slots) agreed, Common.nothingAnnounced)))
      -- One payer's offers all answered, then paid as one payment.
      rehearse earlier payer =
        let moment = PaymentMoment.DuringResolution (Common.takenBy (fmap (fmap (Common.payerAnswerOf gs . fst)) earlier)) True
            attempt tried failed = do
              entries <- Foldable.foldlM (agreeOne earlier payer) Seq.empty (offeredTo payer)
              case NonEmpty.nonEmpty (agreedIn entries) of
                Nothing -> pure ((tried, Nothing), entries)
                Just agreed -> do
                  -- One payment for every member agreed to, so its slots hold
                  -- them all.
                  let slots = Map.unionsWith Set.union (fmap fst (NonEmpty.toList agreed))
                      cost = Cost.together (fmap snd agreed)
                  -- One that only has someone draw is made once every payer has
                  -- chosen, so the drawer isn't asked before then (payRehearsed).
                  (bound, answers) <-
                    if Cost.onlyDraws cost
                      then pure (Just Map.empty, [])
                      else payGateCost runSubgame moment slots (Common.gateSubject resolution gate gs) payer (Resolution.source resolution) cost
                  let attempts = tried |> (slots, cost, answers)
                  Common.payAgain failed (slots, NonEmpty.toList (fmap snd agreed), answers) bound (\paid -> ((attempts, paid), entries)) (attempt attempts)
         in attempt Seq.empty Set.empty >>= choosing earlier payer
      -- Then the payer chooses for the body of each of their members left
      -- unpaid, on the board the event begins on: this payer's where payments
      -- are made in turn.
      choosing earlier payer plan@(paid, entries) = case consequence >>= Consequence.announce of
        Just choose | Foldable.length payers > 1 -> do
          now <- State.get
          let owes (member, (taken, _)) = (Maybe.isNothing taken || Maybe.isNothing (snd paid)) && payersOf member == [payer]
              takenIn (p, ((attempts, bound), theirs)) = (p, Common.declinedWith (foldMap (ChosenAhead.picked . snd . snd) theirs) (Common.payerAnswerOf gs (attempts, bound)))
          chose <- Common.announcing (if manaAlone then now else gs) (Common.takenBy (fmap takenIn earlier)) choose (fmap (they payer . legalFor . fst) (filter owes (Foldable.toList entries)))
          let settled = zip (fmap fst (filter owes (Foldable.toList entries))) chose
          pure (paid, fmap (\(member, (taken, none)) -> (member, (taken, Maybe.fromMaybe none (List.lookup member settled)))) entries)
        _ -> pure plan
      they payer = Map.insert Binding.gatePlayers (Set.singleton (Recipient.ToPlayer payer))
      manaAlone = Foldable.all (Foldable.null . Cost.Type.components) (CostChoice.unwrap (PayGate.cost gate))
      optionsFor member = snd (Common.gateCostOf (resolutionFor member) gate gs)
      askedAbout made member =
        Map.fromList
          ( do
              (p, ((_, bound), entries)) <- Foldable.toList made
              (m, (taken, _)) <- Foldable.toList entries
              Monad.guard (m == member)
              pure (p, if Maybe.isJust bound then fmap (Common.payGateOption (optionsFor member) . snd) taken else Nothing)
          )
      chosenFor made member = do
        (_, (_, entries)) <- Foldable.toList made
        (m, (_, chose)) <- Foldable.toList entries
        Monad.guard (m == member)
        ChosenAhead.answers chose
      answersOf made = fmap (\member -> (member, (askedAbout made member, chosenFor made member))) members
      joined = Monad.mfilter Consequence.joins consequence
      settleUp made = do
        State.modify' (Common.foldPaid (Resolution.resolving resolution) (Foldable.foldr Binding.mergePaid Map.empty (Maybe.mapMaybe (snd . fst . snd) (Foldable.toList made))))
        -- One payment for every member agreed to, and one refusal for each
        -- member not paid for.
        Foldable.for_ made $ \(payer, ((_, bound), entries)) -> do
          let refused = filter (\(_, (taken, _)) -> Maybe.isNothing taken || Maybe.isNothing bound) (Foldable.toList entries)
          recordAnswer resolution gate payer [] bound
          recordAnswer resolution gate payer (fmap (optionsFor . fst) refused) Nothing
  made <- payRehearsed runSubgame (Resolution.source resolution) (const (Common.gateSubject resolution gate gs)) manaAlone True rehearse (fmap (\act made -> settleUp made *> Consequence.perform act (answersOf made)) joined) payers
  Monad.when (Maybe.isNothing joined) (settleUp made)
  -- CR 118.12 / 608.2c: the payments are over before the body
  -- (cr-610-3-read-the-runes-discards-to-the-megrim-its-sacrificed-banishing-light-held).
  -- The board filed (CR 603.4) is a regression fence: no test reads an
  -- intervening "if" off it.
  Common.observeAction (settleWith runSubgame) (Just (Resolution.resolving resolution))
  State.modify' Trigger.fileBoards
  Monad.when (Maybe.isNothing joined) (Foldable.for_ consequence (\act -> Consequence.perform act (answersOf made)))
  pure (answersOf made)

-- CR 101.4 / 608.2e: `payers`, in the order given, each choose and then all
-- pay. `rehearse` asks one payer and makes their payment, told what the payers
-- before them did; it is undone, so nobody chooses against another's payment
-- (CR 101.4a), but it was asked (Game.rollBackTo). Then each payment is made
-- again from its answers, as ONE event judged on the one board it began on: a
-- lone payer's too where the offers are a loop's (`looped`). One the others
-- have since made fail asks its payer again. Each caller keeps what it needs of
-- a payer's answers in `x`.
--
-- `joined` runs last inside that event, on the payments made: what follows from
-- not paying, where it is no later action
-- (killing-wave-s-payments-and-sacrifices-are-one-event).
--
-- CR 605.3a's mana windows run ahead of the bracket (CR 601.2g): the attempt a
-- payer paid with is replayed up to its window's close, and every failed one
-- whole, in APNAP order, before any payment is made, so a later payer's window
-- opens on the board a reversal left
-- (cr-734-1-an-elf-a-failed-payer-takes-back-still-counts-for-a-later-payer-s-priest-of-titania).
-- A payment that fails once others are made reverses only its own payer's
-- actions (CR 734.1;
-- cr-734-1-a-later-payer-s-failed-sacrifice-to-perforating-artist-leaves-an-earlier-discard-made).
--
-- Payments that only have someone draw are no such event (CR 121.2): they are
-- made in turn, once every payer has chosen, each on the board the one before
-- left (Decoy Gambit's ruling, 2020-04-17;
-- cr-101-4-you-draw-only-once-every-opponent-has-chosen,
-- cr-121-2-each-draw-for-an-opponent-is-its-own-event).
--
-- `inTurn` keeps each payment as it is rehearsed: a loop's offer of mana alone
-- (docs/decisions/whether-a-loops-mana-payments-are-made-in-turn.md;
-- whirlwind-denial-an-opponent-pays-before-the-next-one-chooses).
payRehearsed :: Runner.Runner -> ObjectId.ObjectId -> (PlayerId.PlayerId -> PaymentSubject.PaymentSubject) -> Bool -> Bool -> (Seq.Seq (PlayerId.PlayerId, ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)) -> PlayerId.PlayerId -> Game.Type.Game ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)) -> Maybe (Seq.Seq (PlayerId.PlayerId, ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)) -> Game.Type.Game ()) -> [PlayerId.PlayerId] -> Game.Type.Game (Seq.Seq (PlayerId.PlayerId, ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)))
payRehearsed runSubgame source subjectOf inTurn looped rehearse joined payers = do
  gs <- State.get
  rehearsed <-
    Foldable.foldlM
      ( \earlier payer -> do
          before <- State.get
          plan <- rehearse earlier payer
          Monad.unless inTurn (Game.rollBackTo before)
          pure (earlier |> (payer, plan))
      )
      Seq.empty
      payers
  let before payer = Seq.takeWhileL ((/= payer) . fst) rehearsed
      settling = do
        settles <-
          Traversable.for rehearsed $ \(payer, plan@((attempts, bound), _)) -> do
            let moment = PaymentMoment.DuringResolution (Common.takenBy (fmap (fmap (Common.payerAnswerOf gs . fst)) (before payer))) looped
                again made = Foldable.for_ made (\(slots, cost, answers) -> Replay.replaying answers (payGateCost runSubgame moment slots (subjectOf payer) payer source cost))
            case Seq.viewr attempts of
              failed :> (slots, cost, answers) | Maybe.isJust bound -> do
                again failed
                (settle, unused) <- Replay.replayingRest answers (payGateCostThen runSubgame moment slots (subjectOf payer) payer source cost)
                shut <- State.get
                pure (payer, plan, State.get >>= \resumed -> Replay.replaying unused (settle [Cost.unreversibleStretch payer source shut resumed]))
              _ -> (payer, plan, pure Nothing) <$ again attempts
        board <- State.get
        let paying = Foldable.length (Seq.filter (Maybe.isJust . snd . fst . snd) rehearsed)
            drawing = Foldable.all (\(_, ((attempts, _), _)) -> Foldable.all (\(_, cost, _) -> Cost.onlyDraws cost) attempts) rehearsed
            asOne
              | drawing && Maybe.isNothing joined = id
              | Maybe.isJust joined || paying > (if looped then 0 else 1 :: Int) = Event.simultaneously . Event.asPartOf board DestructionCause.ByEffect
              | otherwise = id
        asOne $ do
          made <- Traversable.for settles $ \(payer, ((attempts, paid), x), settle) -> do
            replayed <- settle
            case (paid, replayed) of
              (Just _, Nothing) -> fmap ((,) payer) (rehearse (before payer) payer)
              _ -> pure (payer, ((attempts, replayed), x))
          -- CR 614.4: what the payments took is still in force for what enters
          -- or is dealt beside them.
          Foldable.for_ joined (\act -> Event.noteDeparted *> act made)
          pure made
  if inTurn then pure rehearsed else settling

-- One player's answer to one gate. Every reader below sees the PRINTED cost
-- with CR 107.3's X resolved and then multiplied by the gate's "for each"
-- (PayGate.perEach). The multiplier is read HERE, so a payer asked again is
-- measured against the board they face.
--
-- Measured against the RESOLUTION, not against the payer: the context is the
-- resolving controller's (`effectContext`, never Filter.contextFor), so
-- Rakshasa's Disdain counts the graveyard of the player who cast it. The
-- quantity is evaluated against the ability's SOURCE through `effectViewOf`, so
-- CR 113.7a's last known record answers for one that has already left. An
-- unevaluable or negative count is zero copies (CR 107.2, 107.1b); an
-- intervening "if" is what stops the offer (Parun.CounterKeywordTriggerSpec's
-- "a Unicorn murdered in response").
--
-- CR 800.4f, asked BEFORE CR 118.3 and before the offer: a payer who has left
-- the game does not pay, and is not asked whether to. That is an answer of
-- False and not a removal from payGatePaid's map, because an unpaid cost is
-- what selects CR 118.12a's "unless" limb. It cannot ride the CR 118.3 test
-- beneath it: a departed player keeps their CR 102.1 row, so an affordability
-- question can still answer yes (data/scenarios/departure's "a departed player
-- is not offered a ward cost").
--
-- CR 800.4g's answer for a choice that is NOT a payment is the opposite one:
-- Parun.Engine.Resolve.Common.askedChooser.
--
-- The answer is each attempt at the payment, the slots and cost it was made
-- against and how it was answered, for payGatePaid to make again, and what the
-- last one bound, if it was paid. A failed attempt counts: a mana ability the
-- payer kept stands (CR 734.1).
payGatePaidBy :: Runner.Runner -> Resolution.Resolution -> PayOffer.PayOffer -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> PlayerId.PlayerId -> PayGate.PayGate -> Game.Type.Game (Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding))
payGatePaidBy runSubgame resolution offer earlier payer gate =
  let -- CR 734.1 / 118.12a: a payment that fails is reversed, which returns the
      -- payer to the choice.
      attempt tried failed = do
        (slots, options) <- State.gets (Common.gateCostOf resolution gate)
        agreed <- Common.payGateAgreed resolution offer earlier payer gate slots Nothing options
        case agreed of
          Nothing -> pure (tried, Nothing)
          Just cost -> do
            subject <- State.gets (Common.gateSubject resolution gate)
            (paid, answered) <- payGateCost runSubgame (PaymentMoment.DuringResolution (Common.takenBy earlier) False) slots subject payer (Resolution.source resolution) cost
            let attempts = tried |> (slots, cost, answered)
            Common.payAgain failed (cost, answered) paid ((,) attempts) (attempt attempts)
   in attempt Seq.empty Set.empty

-- CR 118.3 / 118.12: Effect.PayAny's amount of mana paid during resolution,
-- whether it went through and the answers it was given.
payManaUnits :: Runner.Runner -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ManaCost.ManaCost -> Natural.Type.Natural -> Game.Type.Game (Bool, [Response.Response])
payManaUnits runSubgame legal source payer unit n =
  fmap (Bifunctor.first Maybe.isJust) (payGateCost runSubgame (PaymentMoment.DuringResolution Seq.empty False) legal (PaymentSubject.ForNeither Nothing (ManaNarrowing.resolvingFrom source)) payer source (Common.manaUnitsCost unit n))

-- The payment of a cost the payer agreed to, against `source` (CR 113.7a): the
-- slots it bound when it was paid, Nothing when it was not, and the answers the
-- payment was given.
payGateCost :: Runner.Runner -> PaymentMoment.PaymentMoment -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName Binding.Type.Binding), [Response.Response])
payGateCost runSubgame moment slots subject payer source cost = Replay.recording (($ []) =<< payGateCostThen runSubgame moment slots subject payer source cost)

-- `payGateCost` unrecorded and split at its mana window (Cost.payReadingThen).
payGateCostThen :: Runner.Runner -> PaymentMoment.PaymentMoment -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Game.Type.Game ([ManaWindow.ManaWindow] -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)))
payGateCostThen runSubgame moment slots subject payer source cost = do
  gs <- State.get
  -- CR 118.13b: a symbol payable in multiple ways is announced by the PAYER
  -- after CR 118.12's "may" and before the mana window Cost.pay opens.
  --
  -- CR 601.2f's totalling is the identity: parun gathers cost adjustments for a
  -- SPELL and for an ACTIVATION and nowhere else, so the announced cost IS the
  -- cost paid, but for the price of its draws, which Cost.payReadingThen adds
  -- and Cost.canPay counts. A card that reduced a CR 118.12 cost would refute
  -- that; data/cards/ prints none. It also keeps the offer exactly as
  -- permissive as `Cost.canPay`, so Mana.announce's no-payable-route fallback
  -- stays unreachable from here. CR 701.67a's taps are folded into the totalling
  -- for the same reason. Discarded: rule 702.150a asks about a spell's own cost.
  (announced, _, _) <- Cost.announce subject ManaSpending.AsProduced payer source (Cost.substitutedManas (Cost.statedSubstitutions (Cost.Type.components cost) slots payer source gs) pure) cost
  -- DuringResolution, so the payment's events keep the resolution's cause
  -- (Cost.payComponent). CR 734.1's reversal base: rule 118.12's payment IS the
  -- whole of the action that can fail, so the state it begins in is where a
  -- failure returns to and the CR 605.3a window is the payer's to keep. Taken
  -- after the announcement above, which writes no state of its own.
  began <- State.get
  settle <- Cost.payReadingThen slots (performManaAbility runSubgame) began moment subject ManaSpending.AsProduced payer source announced
  pure (fmap (fmap (\outcome -> case outcome of Payment.Paid bound -> Just bound; Payment.Unpaid -> Nothing)) settle)
