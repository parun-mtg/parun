{-# LANGUAGE Safe #-}

-- Carrying out one effect (CR 608.2): applyOneEffect, the sole casing on
-- Effect at resolution, with the prevention riders, hand actions and mana
-- abilities that share its recursion. Split out of Parun.Engine.Resolve for
-- size; the spell and ability resolution that drives it stays there, and both
-- are imported by callers under the same Resolve alias. Each arm's body is a
-- function in Parun.Engine.Resolve.Arms, handed the recursion below that it
-- calls back into; the helpers that never recurse into resolving an effect are
-- Parun.Engine.Resolve.Common.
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
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Dice as Dice
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Copy as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Flip as Event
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
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Modal as Modal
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
import qualified Parun.Types.OnePer as OnePer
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
import qualified Parun.Types.PermissionCost as PermissionCost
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
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RerollReach as RerollReach
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Result as Result
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.RollAdjustment as RollAdjustment
import qualified Parun.Types.RollReading as RollReading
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
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.UpToCasts as UpToCasts
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- CR 608.2g: make the offer Effect.OfferCast carries, once or over again.
--
-- CR 608.2d's choice among the named cards is `offerCastOnce` below; this is
-- the repetition Parun.Types.CastRepetition names -- Fevered Suspicion's "you
-- may cast ANY NUMBER of spells from among those nonland cards", where Shell of
-- the Last Kappa's "cast A SPELL from among cards exiled with Shell of the Last
-- Kappa" stops after one. CR 608.2g's own "which may include casting other
-- spells this way" is what admits the repeat.
--
-- The card a round took is dropped from the next round's candidates rather than
-- the round re-reading the whole set: CR 400.7 has already made the cast card a
-- new object, so it would be dropped anyway, and dropping it HERE is what bounds
-- the recursion -- a round that somehow left its card where it was cannot offer
-- it for ever.
--
-- A cast taken back twice the same way (offerCastOnce) drops that half of its
-- card (CR 709.3a) for the same bound, and spends no part of the offer: CR 601.2
-- returns to the moment before it, so Once still has its one spell to cast. The
-- scenarios sram-s-expertise-still-offers-* prove that, and
-- cr-608-2g-invoke-calamity-the-same-cast-abandoned-twice-drops-its-card-alone
-- the count.
--
-- A DECLINE ENDS IT, and no reachable board can tell that from a decline that
-- skipped one card and went on: the caster names which card they are declining by
-- picking it at Prompt.ChooseOfferedCastSpell, so every card they wanted was
-- reachable before they said no.
--
-- Mandatory repeats too, and terminates for the same reason: each round casts a
-- different card, and a card the rules will not let them cast never reaches the
-- offer (question 4 below).
-- CR 707.12's copy is minted BEFORE the first round rather than at the cast, and
-- once for the whole offer rather than once per round: rule 707.12a's "an effect
-- that creates multiple copies and says a player 'may cast' those objects" makes
-- the creation one act and the casting a decision per object, so a repeated
-- offer asks about the same copies over again. A copy nobody casts is left where
-- it was made, for CR 704.5e to sweep at the next check (Parun.Engine.Sba).
--
-- Rod of Absorption's total is the repeat with a budget
-- (Parun.Types.TotalCap, Game.pickCounted's bound): each round offers only a
-- half whose weight fits what is left (CR 202.3d, read per face beside
-- CastOffer.restriction, so a split card's half is measured as the spell it
-- becomes -- unobserved, no board casting a split card this way), and the
-- cast spell's weight is spent from it.
-- `reading Nothing` reads the budget's Quantity once, before the first round
-- (CR 608.2h), and `reading (Just candidate)` a weight against that
-- candidate's view. UpTo's count is the same repeat with a cap on casts, read
-- once the same way, and Invoke Calamity's UpTo carries both. OnePer is the
-- repeat over the cards `admits` still lets join the ones already cast, read
-- off the board the offer began on, a cast card having left its zone.
--
-- Answers the spells the offer's casts put on the stack, for CR 400.7h's
-- OfferCast.slot.
offerCast :: Game.Type.Game Result.Result -> Filter.Context -> (Maybe (ObjectId.ObjectId, Filter.View) -> Quantity.Type.Quantity -> Maybe Integer) -> (OnePer.OnePer -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastRepetition.CastRepetition -> Bool -> CastOffer.CastOffer -> Game.Type.Game [ObjectId.ObjectId]
offerCast runSubgame context reading admits named caster optionality verb retake repetition copied offer =
  let budgetOf (TotalCap.MkTotalCap weight most) = (weighs weight, Maybe.fromMaybe 0 (reading Nothing most))
      -- TotalCap.weight's read; a negative one is unobserved, mana value having
      -- none (CR 202.3).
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
            -- CR 601.2: no cast was made, so neither the count, the total nor
            -- OnePer's cards have changed.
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
-- created outside the game (Event.mintOutside), bracketing the offer with the
-- mint and the discard. Under CopyChoice.CastOne, CR 608.2d's choice of which
-- copy is offerCast's. Under CopyChoice.ChooseThenTokenOrCast the caster first
-- chooses one among them all (CR 608.2d), unasked for one: a permanent card's
-- copy offers a token copy of it (CR 111.1, 707.2), through CreateCopy's
-- funnel, and an instant or sorcery card's its cast, and any other nothing. An
-- uncast copy is deleted as the offer returns: CR 109.1 and CR 400.11c leave
-- nothing able to observe it afterwards, and it bounds Object.zone's
-- placeholder to one resolution, in which no player gets priority and no SBA is
-- checked.
offerOutsideCopy :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> Filter.Context -> PlayerId.PlayerId -> [PrintingId.PrintingId] -> CastOffer.CastOffer -> CopyChoice.CopyChoice -> Game.Type.Game ()
offerOutsideCopy runSubgame resolving context caster printingIds offer choice = do
  copyIds <- traverse (State.state . Event.mintOutside caster) printingIds
  let castAmong copies = Monad.void (offerCast runSubgame context (\_ _ -> Nothing) (\_ _ _ -> True) copies caster CastObligation.Optional PermissionVerb.Cast Nothing CastRepetition.Once False offer)
  case choice of
    CopyChoice.CastOne -> castAmong copyIds
    CopyChoice.ChooseThenTokenOrCast -> do
      chosen <- Game.chooseAmong (\decider asked -> Prompt.ChooseCardFromAmong decider asked resolving) caster copyIds
      gs <- State.get
      Foldable.for_ ((,) <$> chosen <*> (chosen >>= Projection.fullView gs)) $ \(copy, view) ->
        let types = Filter.cardTypes view
            name = Maybe.fromMaybe (CardName.MkCardName Text.empty) (Set.lookupMin (Filter.names view))
            token = do
              decision <- Game.choose (Prompt.OfferedTokenCopy (Decide.deciderFor caster gs) caster copy name)
              Monad.when (decision == OptionalDecision.Exercises) (Foldable.for_ (Event.copiedTokenCard copy gs) mint)
            mint card = Monad.void (Event.simultaneously (Event.together (Event.createTokens (settleWith runSubgame) caster (pure (card, Just (Event.copiedToken copy gs), 1)) Nothing TapState.Untapped Map.empty Nothing (Common.resolvingMarks resolving gs))))
         in if Foldable.any Card.isPermanentType types
              then token
              else Monad.when (Set.member CardType.Instant types || Set.member CardType.Sorcery types) (castAmong [copy])
  State.modify' $ \g ->
    let uncast = filter (\x -> Set.member x (GameState.outsideCopies g)) copyIds
     in g {GameState.objects = Foldable.foldr Map.delete (GameState.objects g) uncast, GameState.outsideCopies = Foldable.foldr Set.delete (GameState.outsideCopies g) uncast}

-- CR 118.12 on an instruction's own gate (Parun.Types.OfferNamedCopy's and
-- Parun.Types.Repeat's payGate): payGatePaid's offer and payment, and whether
-- its branch selects anybody.
instructionGatePaid :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PayGate.PayGate -> Game.Type.Game Bool
instructionGatePaid runSubgame resolving source controller legal gate = do
  asked <- payGatePaid runSubgame resolving source controller PayOffer.OfInstruction legal Nothing Set.empty Nothing gate
  pure (not (Set.null (Common.branchSelects (PayGate.branch gate) asked)))

-- One round of the offer above: CR 608.2d's choice among the cards `named`
-- still holds, and the cast if it is taken. Answers what came of it
-- (Parun.Types.OfferOutcome), which tells the caller whether to go round again.
--
-- The four questions, in the order the rules ask them:
--
--   1. IS THERE ANYTHING TO OFFER -- an id the reference named (CR 400.7) may no
--      longer resolve to an object (CR 603.7c).
--   2. WHICH FACE: CR 712.8a for the `transformed` rider, otherwise
--      Game.castableFacesOf (CR 709.3, CR 712.8b, CR 716.3, CR 721.3) plus CR
--      702.102a's fused face for a fuse card in the caster's hand, less the face
--      CR 702.162a's or CR 702.146a's alternative cost is the only road to, when
--      this offer states an alternative cost of its own (CR 118.9a); and in
--      WHICH FACING, face down being an alternative cost too (CR 702.37c).
--   3. WHAT IT COSTS (CR 118.9): `withoutPayingManaCost`, the half's own mana
--      value (`payingManaValue`), or `payingInstead`'s stated cost (CR 702.94a)
--      or one read off the half itself (CR 702.62a's suspend cost, a granted
--      madness cost);
--      otherwise CR 601.2b's own candidates, and
--      how mana may be spent toward it (CR 118.14's `spending`).
--   4. MAY IT BE CAST AT ALL -- Cast.castableWhenOffered, asked BEFORE the
--      prompt so no cast is offered that the announcement would reverse, and
--      beside it whatever quality the offer's own CastOffer.restriction states of
--      the resulting spell (CR 702.85a).
--
-- Questions 3 and 4 are asked of EACH half and facing of EACH named card
-- separately (CR 709.3a, 712.8c, 708.4); where more than one survives, CR 608.2d's choice is put
-- to the caster before
-- the "may" below, since CR 118.8c's excuse is a property of the spell being
-- cast. At CastObligation.Mandatory the cast is not a decision, so
-- Prompt.OfferedCast is elided; question 4 is what a printed "if able" comes to
-- (CR 601.3, CR 609.3). CR 118.8c is the exception: `excused` turns the
-- mandatory branch back into a may, classified by Cost.statesHiddenQuality.
--
-- The caster is a parameter and not the resolving controller: CR 608.2g says "a
-- player". Everything above is a CLASSIFICATION carried by the opcode's
-- CastOffer and its CastObligation; nothing here asks which card is offered.
--
-- Under PermissionVerb.Play a named land is offered too, as CR 305.2a's land
-- play during a resolution (CR 601.1a's "play"), under the special action's
-- per-player limits (Cast.landDropOpen: CR 305.2b, 305.3) and CR 101.2's
-- prohibitions, and not CR 305.1's phase or empty stack, which an instruction lifts.
-- data/scenarios/game's "CR 305.2a gameplay: Word of Command makes bob play a land
-- on his turn" proves it.
--
-- `retake` is CR 724.2's second span: the player who controls the caster while
-- the spell this cast makes resolves (Word of Command). Keyed to the spell's
-- own id, which is the one object CR 608.2g puts on top of the stack.
--
-- CR 601.2 / 734.1: a cast taken back returns to the moment before it, the offer
-- still open, so it is made again; the same answers failing twice stand
-- (Common.payAgain), which leaves a mandatory cast unmade too. The scenarios
-- cr-734-1-a-cast-wild-evocation-forces-is-asked-again-once-taken-back and
-- cr-118-3c-a-cast-wild-evocation-forces-stays-unmade-when-its-player-taps-nothing
-- prove it.
--
-- A forced cast its player could have announced without mana must be made (Wild
-- Evocation's ruling of 2010-08-15), so once it stands reversed it is offered a
-- last time with every announcement that adds mana withheld (Cast.castSpellWith's
-- `bare`), to the same bound: withheld no sooner, since the player may yet mean
-- to pay. That asking also leaves out each answer the spell cannot be cast with,
-- so a free gift its only target needs is promised
-- (docs/decisions/whether-a-forced-cast-must-pay-an-optional-cost.md). The
-- scenarios wild-evocation-casts-*-twice prove it.
--
-- `dropped` is the halves, each in a facing, offerCast no longer offers.
offerCastOnce :: Game.Type.Game Result.Result -> Filter.Context -> (ObjectId.ObjectId -> Filter.View -> Bool) -> Set.Set (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastOffer.CastOffer -> Game.Type.Game OfferOutcome.OfferOutcome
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
offerCastAttempt :: Game.Type.Game Result.Result -> Bool -> Filter.Context -> (ObjectId.ObjectId -> Filter.View -> Bool) -> Set.Set (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastOffer.CastOffer -> Game.Type.Game OfferOutcome.OfferOutcome
offerCastAttempt runSubgame bare context fits dropped named caster optionality verb retake offer = do
  gs <- State.get
  let -- Whether this offer states CR 118.9's alternative cost, in any of the
      -- wordings `applied` below reads. NOT `transformed`, which is CR
      -- 712.8a's rider about which face goes on the stack and says nothing about
      -- payment.
      alternative = CastOffer.withoutPayingManaCost offer || Maybe.isJust (CastOffer.payingManaValue offer) || Maybe.isJust (CastOffer.payingInstead offer)
      -- CR 712.8a for the transformed rider; CR 709.3, CR 712.8b, CR 716.3 and
      -- CR 721.3 otherwise, via Game.castableFacesOf. Nothing for a card with no back face,
      -- CR 712.8a's cast having no face to put on the stack: an offer that cannot
      -- be made is not made.
      --
      -- Less Card.convertedFace under an alternative, which is CR 118.9a: a spell
      -- takes one alternative cost, and that face is on the list only because CR
      -- 702.162a's or CR 702.146a's alternative cost put it there, so an offer
      -- spending the spell's one alternative on something else cannot also reach
      -- it. CR 712.8's default -- the front face -- is then the whole answer.
      --
      -- Unobserved for rule 702.146a's half: no board in the pool offers a cast
      -- of a disturb card under an alternative cost of the offer's own, so only
      -- rule 702.162a's limb is driven (the scenario
      -- data/scenarios/investigate/cr-118-9a-a-free-offer-does-not-also-offer-the-converted-face.json).
      --
      -- Game.castableFacesOf carries the HALVES and never Card.fusedFace, so rule
      -- 702.102a's third offer is added here, beside them and never instead of
      -- them: "if a player casts a split card with fuse FROM THEIR HAND, the
      -- player may choose to cast both halves of that split card rather than
      -- choose one half". CR 608.2g's offer is a permission about a zone, so it
      -- reaches that cast exactly as the ordinary action does; which of the three
      -- is taken stays the caster's choice below.
      --
      -- THE ZONE is the rule's own -- fuse "applies while the card with fuse is in
      -- a player's hand" -- and so is the SEAT: "from their hand", the seat
      -- Game.zoneMembers indexes a hand by. So an offer letting a player cast
      -- out of somebody ELSE'S hand offers those halves alone -- the rule's own
      -- narrowing and not an elision. The scenario
      -- reversal-of-fortune-offers-either-half-of-a-copied-wear-tear-but-not-both
      -- proves it. Parun.Engine.Cast.castableSpells'
      -- fusedProposals is this same offer on the ordinary-action road, and the two
      -- read the same zone and seat for the same reason.
      --
      -- FACE UP alone, that road's other narrowing.
      fusedFaces oid
        | Foldable.elem oid (Game.zoneMembers Zone.Hand caster gs) = Maybe.maybeToList (Cast.fusedFaceOf oid gs)
        | otherwise = []
      -- Each face beside the facing it is cast in.
      faces oid card
        -- CR 708.4: CastOffer.faceDown's cast is turned face down before it is put
        -- onto the stack, as CR 708.2a's 2/2 under the offer's own reason and with
        -- the events the offer turns it face up before. A face-down spell has no
        -- halves to choose among (CR 708.2 leaves it the listed characteristics
        -- alone), so the card is proposed once, under its front face's name -- the
        -- face it shows when turned up.
        | Just events <- CastOffer.faceDown offer = Just [(Card.frontFace card, Facing.FaceDown FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.CastFaceDown, FaceDownState.listed = FaceDownCharacteristics.defaultValue, FaceDownState.turnsUpBefore = events})]
        | CastOffer.transformed offer = fmap (pure . faceUp) (Card.backFace card)
        | alternative = Just (fmap faceUp (filter (\face -> fmap Face.name (Card.convertedFace card) /= Just (Face.name face)) (Game.castableFacesOfId oid gs) <> fusedFaces oid))
        -- CR 702.37c / 702.168b: face down is an alternative cost, so only an
        -- offer stating none of its own reaches it (CR 118.9a), as the scenario
        -- cr-118-9a-a-free-offer-of-skirk-marauder-is-face-up-alone proves.
        | otherwise = Just (Foldable.concatMap (\face -> fmap ((,) face) (facingsOf oid face)) (Cast.castableFacesFor oid gs) <> fmap faceUp (fusedFaces oid))
      faceUp face = (face, Facing.FaceUp)
      facingsOf oid face = Cast.castFacings (Projection.project oid (Cast.asProposed oid (Face.name face) Facing.FaceUp (Cast.underHeld oid Nothing gs)))
      -- One proposal per half and facing, gated on its own (CR 709.3a, CR 712.8c), which
      -- is why the whole tuple is built per face rather than once per card.
      --
      -- The excuse below being the HALF's and not the card's is what CR 709.3a
      -- makes it, and Parun.InvestigateSpec's "CR 118.8c the excuse is the half's,
      -- so one half is offered and the other forced" is the board that proves it:
      -- one mandatory offer of a split card whose front half states a hidden-zone
      -- additional cost and whose back half states none.
      proposal oid (face, facing) =
        let name = Face.name face
            -- CR 118.9a: at most ONE alternative cost, so the applied one
            -- replaces the candidates rather than joining them; the riders
            -- are asked in order, free first. CR 118.9d in every case -- an
            -- alternative replaces only the MANA cost, so the face's additional
            -- costs ride along.
            --
            -- CR 601.2b's tag rides along: an offer stating which keyword
            -- ability is behind its cost (rule 702.62a's third ability, rule
            -- 702.35a's second and rule 702.88a's delayed one) hands that keyword to
            -- the candidate, so the cast records it as Object.castUsing exactly as a
            -- printed alternative does.
            -- CastOffer.offeredBy is Nothing for every other offer, which is
            -- Cost.untagged's own value.
            --
            -- One offer can still be SEVERAL candidates, and CR 118.8's choice
            -- costs are why: the face's additional costs ride the applied cost,
            -- and one of them may offer the caster a choice of payments, which
            -- Cost.choiceVariants expands here exactly as it does for a cast the
            -- board itself offers. CR 702.48a's offering and an effect's optional
            -- addition are the others, which Cost.withOffering and
            -- Cost.withOptionalAdditions add the same way.
            --
            -- CR 719.3: and once more for a prototyped cast, an alternative cost
            -- being one it may take (Blitz Automaton's ruling of 2022-10-14),
            -- priced on its own board (CR 719.3a). The scenario
            -- anrakyr-the-traveller-casts-a-prototyped-blitz-automaton-for-3-life
            -- proves it.
            -- CR 702.62a's "its suspend cost", read off the spell as proposed, so
            -- each half prices its own. Its "X can't be 0" binds that cost's X
            -- however it is paid (CR 101.1; docs/decisions/
            -- suspend-x-floor-outside-the-special-action.md). A suspend granted
            -- with no cost has none to pay, and the offer is no cast (CR 118.6).
            -- That is also all The Face of Boe's "a spell with suspend" needs:
            -- the scenario the-face-of-boe-casts-ancestral-vision-for-its-suspend-cost
            -- proves a card with none is not offered at its mana cost.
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
              -- What a keyword offers is lent only where the card does not print
              -- it, which Cost.lentBy reads off the keyword.
              | otherwise = fmap (\c -> (CandidateCost.plain (CastOffer.offeredBy offer) (c {Cost.Type.components = Cost.Type.components c <> CastingCosts.additionalCosts (Face.castingCosts priced)})) {CandidateCost.stated = if Maybe.isNothing (CastOffer.offeredBy offer) then Cost.Type.components c else []}) (CastOffer.payingInstead offer >>= insteadOn board priced)
            appliedOn board priced = fmap (Cost.withSpendRules priced) . Foldable.concatMap (Cost.withOptionalAdditions caster oid board) . Foldable.concatMap (Cost.withOffering (Map.keysSet (Cost.spellKeywords caster oid board)) caster oid board) $ Foldable.concatMap (Cost.choiceVariants priced) (Maybe.maybeToList (appliedOne board priced))
            applied =
              appliedOn proposed (pricedOn proposed)
                <> do
                  (prototype, board) <- Cost.prototypedBoards here oid proposed
                  fmap (Cost.asPrototyped prototype) (appliedOn board (Cost.prototypedFace prototype (pricedOn board)))
            -- CR 708.4: a cast proposed face down is measured against the
            -- face-down characteristics, so it is the stamped state's face that
            -- prices it and carries the additional costs -- none, CR 708.2a's 2/2
            -- printing no text.
            --
            -- CR 601.3 / 608.2g: and off any permission the card holds, the cast
            -- being made under this offer. The scenario
            -- toshiro-umezawa-offers-an-instant-mavinda-targeted-at-its-printed-cost
            -- proves it.
            proposed = Cast.asProposed oid name facing (Cast.underHeld oid Nothing gs)
            here = Projection.project oid proposed
            --
            -- CR 113.6d / 612.1: its costs as the spell states them
            -- (Projection.faceAsCast).
            pricedOn board = Projection.faceAsCast (Cost.asSpellProjected caster oid board) (if Facing.isFaceDown facing then Maybe.fromMaybe face (Cast.proposedFace oid name proposed) else face)
            -- CR 601.2f: the offer's own reduction (CastOffer.reduction) rides
            -- every candidate, the printed cost and an alternative alike, so it
            -- applies after any increase.
            lessened candidate = candidate {CandidateCost.reductions = CandidateCost.reductions candidate <> [AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic (CastOffer.reduction offer)]) 0 Nothing]}
            -- CR 118.8 / 601.2f: the offer's additional mana joins every
            -- candidate the same way, appended so the printed mana cost stays
            -- its prefix (Cost.overPrinted, Cast.manaCostPaid).
            laden candidate = case CastOffer.additionalMana offer of
              Nothing -> candidate
              Just extra -> candidate {CandidateCost.cost = Cost.plus (CandidateCost.cost candidate) (Cost.Type.MkCost (Just extra) [])}
            priceable =
              fmap
                (if CastOffer.reduction offer == 0 then laden else lessened . laden)
                (if alternative then applied else Cost.candidateCostsGiven True here (Cost.asSpellProjected caster oid proposed) caster name oid proposed)
            -- The cast is handed the candidates the offer's quality admits rather
            -- than finding its own, so a prototyped cast that has it brings no
            -- normal one that lacks it. The scenario
            -- barals-expertise-casts-blitz-automaton-prototyped-and-not-at-mana-value-7
            -- proves it.
            candidates = filter atSomeValue priceable
            -- CR 601.3e: the spell this half would be as `candidate` announces it
            -- (CR 702.103d, 719.3a), under its caster and the continuous effects
            -- that would reach it there. The scenario
            -- anrakyr-the-traveller-casts-a-creature-spell-encroaching-mycosynth-makes-an-artifact
            -- proves the effects; no scenario observes the move to the stack
            -- (Game.asSpell), kept because the rule states it.
            boardFor candidate = Cast.proposedFor caster oid (CandidateCost.castAs candidate) proposed
            faceView candidate = Projection.viewOfSpell caster oid (Game.asSpell caster oid (boardFor candidate))
            -- CR 702.85a's second condition, asked of THIS HALF: the offer may
            -- state a quality the resulting spell must have, and CR 709.3a makes
            -- that a per-half question like the two above. Against `faceView`
            -- and the resolution's context, so a source-comparing atom reads
            -- the same source the reference did. An offer stating none narrows
            -- nothing. `fits` is the repetition's total asking the same half
            -- (CastRepetition.WithinTotal, or UpTo with a total).
            --
            -- Also CR 406.3b's quality half for a card exiled face down: the
            -- face's view is the spell it becomes, where the reference's walk
            -- saw no characteristics (CR 406.3a). The scenario
            -- the-dragon-kami-reborn-hatches-a-face-down-creature-card-and-not-an-instant-when-its-egg-dies
            -- proves it. Its look half asks Exile.mayLookAt of the caster, so
            -- only an offer stating a quality refuses a card it may not look at;
            -- the scenario
            -- cr-406-3b-an-offer-stating-a-quality-refuses-a-face-down-card-its-caster-may-not-look-at
            -- proves it.
            --
            -- At the spell's mana value, which CR 107.3c's defined X moves off the
            -- card's (CR 202.3e): any value the candidate's X can take is enough to
            -- begin (PlayerEffect.proposedViews, as a CR 601.3 permission is
            -- judged), and CR 601.2e re-asks the value cast (`admitsAtValue`). The
            -- scenario electrodominance-does-not-offer-spoils-of-war-past-x-at-its-defined-x
            -- and its -control prove the first; the second is proved by
            -- electrodominance-takes-back-spoils-of-war-cast-at-an-opponent-s-x-past-it
            -- and its -control.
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
                -- announced with: CR 118.9d keeps the face's additional costs on
                -- an alternative, so every candidate already carries them. A
                -- cost APPLIED from another effect (CR 118.8) is appended by
                -- Cost.plusComponents, the funnel Cast.payableCostAt measures
                -- through. Parun.InvestigateSpec's "CR 118.8c an additional cost
                -- another effect applies excuses the cast too" proves it.
                let excused = Foldable.any ((\cost -> Cost.statesHiddenQuality (Cost.plusComponents (Cost.spellAdjustments (Cost.asSpellProjected caster oid proposed) cost Map.empty caster oid proposed) cost)) . CandidateCost.cost) candidates
                 in Just (oid, name, facing, candidates, excused, admitsAtValue, Cast.announcementNarrows caster oid candidates proposed)
              else Nothing
      -- EVERY object the reference names, each contributing one entry per
      -- castable half (CR 709.3a) -- Shell of the Last Kappa's whole exiled pile
      -- as readily as Tinybones, the Pickpocket's one target. The caller's
      -- objectRefObjects is what makes the two the same read.
      offers =
        Foldable.concatMap
          ( \oid -> Maybe.fromMaybe [] $ do
              card <- Game.cardOf oid gs
              fmap (Maybe.mapMaybe (proposal oid)) (faces oid card)
          )
          named
      -- One entry per land face (CR 712.9), beside the spells above, which
      -- hold no land face (CR 305.9, Cast.printedRestrictionsOk), so no pair is
      -- offered both ways.
      landOffers
        | verb == PermissionVerb.Play && Cast.landDropOpen (PlayerEffect.applying caster gs) caster gs =
            do
              oid <- named
              Just obj <- [Game.lookupLayerOne oid gs]
              Just card <- [Game.cardOf oid gs]
              (mName, face) <- Cast.playableFaces (PlayerEffect.applying caster gs) caster oid obj card gs
              pure (oid, mName, Face.name face)
        | otherwise = []
      everything = fmap Left landOffers <> fmap Right offers
      keyOf entry = case entry of
        Left (oid, _, name) -> (oid, name, Facing.FaceUp)
        Right (oid, name, facing, _, _, _, _) -> (oid, name, facing)
  -- No survivor is no offer; one survivor is one outcome, so CR 608.2d's choice
  -- is elided there rather than asked.
  chosen <- case everything of
    [] -> pure Nothing
    [sole] -> pure (Just sole)
    first : rest -> do
      let decider = Decide.deciderFor caster gs
      picked <- Game.choose (Prompt.ChooseOfferedCastSpell decider caster (fmap keyOf (first :| rest)))
      -- Reject-not-repair: a triple the offer did not include is no cast at all.
      -- The TRIPLE and not the name alone, for castWhileSearching's reason: one
      -- card's half must not answer another card's.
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
            Cast.playLand (settleWith runSubgame) True caster oid mName
            pure (OfferOutcome.Played oid)
      case optionality of
        CastObligation.Mandatory -> play
        CastObligation.Optional -> mayDo oid name Facing.FaceUp play
    Just (Right (oid, name, facing, applied, excused, admitsAtValue, narrows)) -> do
      let obligation = if excused then CastObligation.Optional else optionality
          cast = do
            stackBefore <- State.gets (TurnRegisters.stack . GameState.turn)
            Cast.castSpellWith (performManaAbility runSubgame) False True bare obligation admitsAtValue applied (CastOffer.spending offer) caster oid name facing
            -- CR 608.2g: the spell is the new topmost object. A cast that was
            -- reversed put nothing new on top.
            stackAfter <- State.gets (TurnRegisters.stack . GameState.turn)
            let spell = case stackAfter of
                  sid : _ | Foldable.notElem sid stackBefore -> Just sid
                  _ -> Nothing
            -- CR 724.2's second span, dormant until the spell resolves
            -- (Parun.Engine.Stack.resolveTopWith). A reversed cast waits on
            -- nothing.
            case (retake, spell) of
              (Just controller, Just sid) -> do
                stamp <- State.state Game.freshTimestamp
                State.modify' $
                  Common.pushControl
                    caster
                    PlayerControl.MkPlayerControl
                      { PlayerControl.decider = Decider.MkDecider controller,
                        PlayerControl.duration = ControlDuration.WhileResolving sid,
                        -- CR 724.7: Word of Command's mana clause is
                        -- "while doing so", the playing of the card.
                        PlayerControl.manaFromLandsOnly = False,
                        PlayerControl.timestamp = stamp
                      }
              _ -> pure ()
            pure (maybe (OfferOutcome.Reversed oid name facing (narrows && obligation == CastObligation.Mandatory)) (OfferOutcome.Cast oid) spell)
      case obligation of
        CastObligation.Mandatory -> cast
        CastObligation.Optional -> mayDo oid name facing cast

-- CR 609.1: `body` as the effect of the spell or ability resolving as
-- `resolving`. The cause is read BEFORE the body runs, while the resolving
-- ability is surely still an object to read.
caused :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game a -> Game.Type.Game a
caused resolving source controller body = do
  cause <- State.gets (Common.causeOf resolving source controller)
  -- Forced, as the log keeps it and a thunk of it would hold the state.
  seq cause (Event.causedBy (Just cause) body)

-- One effect, applied, wrapped in the window CR 607.2a's link is filed from:
-- what was in exile before, and what is in it after.
--
-- CR 609.1: and performed as the effect of the spell or ability resolving
-- (Event.causedBy, Common.causeOf), the one door every instruction of a spell, an
-- ability, a mana ability and a replacement's own effects goes through, so the
-- moves it makes record their cause. Sacred Ground's scenarios prove it.
applyEffectWith :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyEffectWith = applyEffectAsOf Nothing

-- applyEffectWith for a change joined to the one before it, told the board the
-- first of them began on (Common.applyClauseStep).
applyEffectAsOf :: Maybe GameState.GameState -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyEffectAsOf began runSubgame resolving source controller legal chosen effect = caused resolving source controller $ do
  before <- State.gets GameState.exile
  logged <- State.gets (Seq.length . (TurnRegisters.events . GameState.turn))
  -- Read BEFORE the effect runs, while the resolving ability is surely still an
  -- object to read.
  ability <- State.gets (Slots.resolvingAbilityName resolving)
  acquisition <- State.gets (\g -> Game.readingAcquisition resolving source g source)
  applyOneEffect began runSubgame resolving source controller legal chosen effect
  State.modify' (Common.recordExiledWith ExileLink.MkExileLink {ExileLink.source = source, ExileLink.ability = ability, ExileLink.acquisition = acquisition, ExileLink.chosen = False, ExileLink.controller = Just controller, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty} before)
  State.modify' (Common.recordCounteredWith source acquisition logged)
  State.modify' (Common.recordExilePile before)
  -- CR 614.1c: the as-enters effects of what this instruction put onto the
  -- battlefield, before the next instruction reads the board. After the window
  -- above, so what they exile is filed by their own windows, not this one's.
  runEntryEffects runSubgame (const True)
  -- CR 608.2c: then the shuffles a ForEach pass's searches left for after it.
  Common.runPendingShuffles
  -- CR 614.1a: what a replacement put in a lost game's place (Lich's Mirror),
  -- before the next instruction reads the board. A fence rather than a proof:
  -- no test loses a player the game mid-resolution and reads the board after,
  -- so Engine.performSettle's drain answers every test the same without it.
  runReplacementEffects runSubgame
  -- CR 608.2c: what this instruction ended or returned.
  Common.observeAction (settleWith runSubgame) (Just resolving)
  -- CR 101.4 / 611.3a: a Topsy Turvy this instruction put onto or took off the
  -- battlefield, observed before the next one reads the turn order.
  State.modify' PlayerEffect.sampleTurnOrder
  -- CR 401.6: a revealed top card this instruction covered, re-minted before
  -- the next one can uncover it (Event.settleShown).
  State.modify' Event.settleShown
  -- CR 603.4: the board this instruction's events left, before the next one
  -- changes it. data/scenarios/trigger's Slaughterhouse Bouncer scenario proves
  -- it.
  State.modify' Trigger.fileBoards

-- One effect, applied. `runSubgame` is the injected nested-game runner; only
-- the PlaySubgame arm consults it.
--
-- `controller` is the controller of the resolving spell or ability, never the
-- effect `source`, which for an ability may already have been sacrificed as a
-- cost. Every arm evaluating a Quantity views through
-- `effectViewOf source legal gs` (CR 608.2h).
--
-- `resolving` is the object ON THE STACK -- the spell, or the ABILITY object --
-- where every slot this fold defines is bound, where CR 603.7c's captured
-- environment is read back, and where CR 601.2b's announced X lives. Not
-- `source`: for an ability the two differ (CR 113.7a), and that permanent can be
-- gone before a later effect of the same list runs.
-- Exhaustive, not over Parun.Engine.Children: an interpreter, every arm a call into its own Parun.Engine.Resolve.Arms function.
applyOneEffect :: Maybe GameState.GameState -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyOneEffect began runSubgame resolving source controller legal chosen effect = case effect of
  Effect.DealDamage payload -> Damage.dealDamage runPreventionRiders settleWith runSubgame resolving source controller legal payload
  Effect.Fight payload -> Damage.fight runPreventionRiders settleWith runSubgame resolving controller legal payload
  Effect.ModifyTarget payload -> Damage.modifyTarget began resolving source controller legal chosen payload
  Effect.ChangeText payload -> Damage.changeText resolving source controller legal payload
  Effect.AddMana payload -> Damage.addMana resolving source controller legal payload
  Effect.ActivateManaAbilities payload -> Damage.activateManaAbilities performManaAbility runSubgame resolving source controller legal payload
  Effect.MoveMana payload -> Damage.moveMana (settleWith runSubgame) resolving source controller legal payload
  Effect.Search payload -> Damage.search (settleWith runSubgame) performManaAbility runSubgame resolving source controller legal payload
  Effect.ExileAllGraveyards -> Damage.exileAllGraveyards (settleWith runSubgame) source controller
  Effect.ExileHandThenDraw -> Damage.exileHandThenDraw (settleWith runSubgame) controller
  Effect.Note kind -> Damage.noteFor resolving source controller legal kind
  Effect.RestartGame payload -> Damage.restartGame performHandAction runSubgame resolving source controller legal payload
  Effect.PlaySubgame payload -> Damage.playSubgame runSubgame resolving payload
  Effect.ChoosePlayer payload -> Damage.choosePlayer resolving source controller legal payload
  Effect.ChoosePlayerAtRandom payload -> Damage.choosePlayerAtRandom resolving source controller legal payload
  Effect.ChooseDamageSource payload -> Damage.chooseDamageSource resolving source controller legal payload
  Effect.ChooseCastSpell payload -> Damage.chooseCastSpell resolving source controller legal payload
  Effect.ChoosePermanents payload -> Damage.choosePermanents resolving source controller legal payload
  Effect.ChooseGroup payload -> Damage.chooseGroup resolving source controller legal payload
  Effect.RollDie payload -> Damage.rollDieArm proposeDice runSubgame resolving source controller legal payload
  Effect.Rethrow -> Damage.rethrow throwDice runSubgame resolving controller
  Effect.RerollStoredResults payload -> Damage.rerollStoredResults throwDice runSubgame resolving source controller legal payload
  Effect.FlipCoin payload -> Damage.flipCoinArm settleWith runSubgame resolving source controller legal chosen payload
  Effect.Guess payload -> Zones.guess resolving source controller legal chosen payload
  Effect.ControlPlayerNext payload -> Damage.controlPlayerNext resolving source controller legal payload
  Effect.ControlPlayerThisResolution payload -> Damage.controlPlayerThisResolution controller legal payload
  Effect.Destroy payload -> Damage.destroy (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.Sacrifice payload -> Damage.sacrifice (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.TurnFaceDown payload -> Damage.turnFaceDown resolving source controller legal payload
  Effect.TurnFaceUp payload -> Damage.turnFaceUp resolving source controller legal payload
  Effect.RemoveFromCombat payload -> Damage.removeFromCombat resolving source controller legal payload
  Effect.BecomesBlocked payload -> Damage.becomesBlocked legal payload
  Effect.BlockAttacker payload -> Damage.blockAttacker resolving source controller legal payload
  Effect.JoinAttack payload -> Damage.joinAttack resolving source controller legal payload
  Effect.ReselectAttack payload -> Damage.reselectAttack resolving source controller legal payload
  Effect.SwitchBlockers payload -> Damage.switchBlockers legal payload
  Effect.ExchangeBlocks payload -> Damage.exchangeBlocks legal payload
  Effect.MoveToZone payload -> Zones.moveToZone (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.ExchangeZones payload -> Zones.exchangeZones (settleWith runSubgame) resolving source controller legal payload
  Effect.ExchangeCardZones payload -> Zones.exchangeCardZones (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.ShuffleIntoLibrary payload -> Zones.shuffleIntoLibrary (settleWith runSubgame) resolving source controller legal payload
  Effect.SetOwner payload -> Zones.setOwner resolving source controller legal payload
  Effect.ExchangeOwnership payload -> Zones.exchangeOwnership resolving source controller legal payload
  Effect.Ante payload -> Zones.ante (settleWith runSubgame) resolving source controller legal payload
  Effect.PutSticker payload -> Zones.putSticker resolving source controller legal chosen payload
  Effect.Shuffle payload -> Zones.shuffle Set.empty resolving source controller legal payload
  Effect.OfferCast payload -> Zones.offerCastArm offerCast runSubgame resolving source controller legal chosen payload
  Effect.OfferNamedCopy payload -> Zones.offerNamedCopy (offerOutsideCopy runSubgame resolving) (instructionGatePaid runSubgame resolving source controller legal) resolving source controller legal payload
  Effect.OfferNotedCopy payload -> Zones.offerNotedCopy (offerOutsideCopy runSubgame resolving) resolving source controller legal payload
  Effect.GrantPlayFromExile payload -> Zones.grantPlayFromExile resolving source controller legal payload
  Effect.GrantCopyCast payload -> Zones.grantCopyCast resolving source controller legal payload
  Effect.GrantLookAtExiled payload -> Zones.grantLookAtExiled resolving source controller legal payload
  Effect.MakePlotted payload -> Zones.makePlotted resolving source controller legal payload
  Effect.MakeForetold payload -> Zones.makeForetold resolving source controller legal payload
  Effect.MakeWarped payload -> Zones.makeWarped resolving source controller legal payload
  Effect.Heal payload -> Zones.healArm resolving source controller legal payload
  Effect.ForEach payload -> Zones.forEach (settleWith runSubgame) (Monad.void . Damage.dealBatch runPreventionRiders settleWith runSubgame) applyEffectAsOf memberOffers (announceWith runSubgame resolving source controller) runSubgame resolving source controller legal chosen payload
  Effect.ForEachNumber payload -> Zones.forEachNumber (settleWith runSubgame) applyLoopBody numberOffers (announceWith runSubgame resolving source controller) runSubgame resolving source controller legal chosen payload
  Effect.Repeat payload -> Zones.repeatArm applyLoopBody (instructionGatePaid runSubgame resolving source controller legal) runSubgame resolving source controller legal chosen payload
  Effect.RepeatIf payload -> Zones.repeatIf applyLoopBody runSubgame resolving source controller legal chosen payload
  Effect.Discover payload -> Zones.discover applyLoopBody runSubgame resolving source controller legal chosen payload
  Effect.Draw payload -> Zones.draw (settleWith runSubgame) resolving source controller legal payload
  Effect.Mill payload -> Zones.mill (settleWith runSubgame) resolving source controller legal payload
  Effect.Reveal payload -> Zones.reveal resolving source controller legal chosen payload
  Effect.LookAt payload -> Zones.lookAt resolving source controller legal chosen payload
  Effect.Arrange payload -> Zones.arrange resolving source controller legal chosen payload
  Effect.Scry payload -> Zones.scry (settleWith runSubgame) resolving source controller legal payload
  Effect.Surveil payload -> Zones.surveil (settleWith runSubgame) resolving source controller legal payload
  Effect.Fateseal payload -> Zones.fateseal resolving source controller legal payload
  Effect.Clash payload -> Zones.clash resolving source controller legal payload
  Effect.AsYouCascade payload -> Zones.asYouCascade (applyOneEffect Nothing) runSubgame resolving source controller legal chosen payload
  Effect.Explore payload -> Zones.explore (settleWith runSubgame) resolving source controller legal payload
  Effect.Connive payload -> Zones.connive (settleWith runSubgame) resolving source controller legal payload
  Effect.Discard payload -> Zones.discard (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.LoseLife payload -> Zones.loseLife (settleWith runSubgame) resolving source controller legal payload
  Effect.GainLife payload -> Zones.gainLife (settleWith runSubgame) resolving source controller legal payload
  Effect.ExchangeLifeTotals payload -> Zones.exchangeLifeTotals (settleWith runSubgame) resolving controller legal payload
  Effect.ExchangeValues payload -> Zones.exchangeValues (settleWith runSubgame) resolving source controller legal payload
  Effect.SetLifeTotal payload -> Zones.setLifeTotal (settleWith runSubgame) resolving source controller legal payload
  Effect.LoseGame payload -> Zones.loseGame resolving source controller legal payload
  Effect.WinGame payload -> Zones.winGame resolving source controller legal payload
  Effect.DrawGame -> Zones.drawGame source controller
  Effect.RedistributeLifeTotals -> Zones.redistributeLifeTotals (settleWith runSubgame) source controller
  Effect.IncreaseSpeed payload -> Zones.increaseSpeed resolving source controller legal payload
  Effect.DecreaseSpeed payload -> Zones.decreaseSpeed resolving source controller legal payload
  Effect.PlayerSacrifices payload -> Zones.playerSacrifices (settleWith runSubgame) resolving source controller legal payload
  Effect.Vote payload -> Zones.vote resolving source controller legal payload
  Effect.Bid payload -> Zones.bid resolving source controller legal payload
  Effect.Create payload -> Objects.create (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.Conjure payload -> Objects.conjure (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.CreateCopy payload -> Objects.createCopy (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.BecomeCopy payload -> Objects.becomeCopy resolving source controller legal chosen payload
  Effect.CopyStackObject payload -> Objects.copyStackObject resolving source controller legal payload
  Effect.SetX payload -> Objects.setX resolving source controller legal payload
  Effect.ChooseNewTargets payload -> Objects.chooseNewTargets resolving source controller legal payload
  Effect.ChangeTargets payload -> Objects.changeTargets resolving source controller legal payload
  Effect.ArmDelayedTrigger payload -> Objects.armDelayedTrigger resolving source controller legal payload
  Effect.Replace payload -> Objects.replace resolving source controller legal payload
  Effect.PreventNextDamage payload -> Objects.preventNextDamage resolving source controller legal payload
  Effect.LaterPayment payload -> Objects.laterPayment resolving source controller legal payload
  Effect.PreventAllDamage payload -> Objects.preventAllDamage resolving source controller legal payload
  Effect.NextDamageInstance payload -> Objects.nextDamageInstance resolving source controller legal payload
  Effect.RedirectDamage payload -> Objects.redirectDamage resolving source controller legal payload
  Effect.SkipPhase payload -> Objects.skipPhase resolving source controller legal payload
  Effect.AffectPlayers payload -> Objects.affectPlayers resolving source controller legal payload
  Effect.RequireBlock payload -> Objects.requireBlock resolving source controller legal payload
  Effect.Prohibit payload -> Objects.prohibit resolving source controller legal payload
  Effect.ForbidAttack payload -> Objects.forbidAttack resolving source controller legal payload
  Effect.ForbidBeingBlocked payload -> Objects.forbidBeingBlocked resolving source controller legal payload
  Effect.WaiveRule payload -> Objects.waiveRule resolving source controller legal payload
  Effect.RequireAttack payload -> Objects.requireAttack resolving source controller legal payload
  Effect.CreateEmblem payload -> Objects.createEmblem resolving source controller legal payload
  Effect.BecomeMonarch payload -> Objects.becomeMonarch resolving source controller legal payload
  Effect.TakeTheInitiative payload -> Objects.takeTheInitiative resolving source controller legal payload
  Effect.Designate payload -> Objects.designate resolving source controller legal payload
  Effect.SetClassLevel payload -> Objects.setClassLevel legal payload
  Effect.Undesignate payload -> Objects.undesignate resolving source controller legal payload
  Effect.SetHalfLocked payload -> Objects.setHalfLocked resolving source controller legal payload
  Effect.BecomeProtector payload -> Objects.becomeProtector controller legal payload
  Effect.CounterAndMark payload -> Objects.counterAndMark controller legal payload
  Effect.Mentor payload -> Objects.mentor source controller legal payload
  Effect.Exploit -> Objects.exploit (settleWith runSubgame) resolving source controller legal
  Effect.GiveGift -> Objects.giveGift controller
  Effect.ItBecomes payload -> Objects.itBecomes payload
  Effect.Attach payload -> Objects.attach resolving source legal payload
  Effect.AttachAsThoughCreature payload -> Objects.attachAsThoughCreature source legal payload
  Effect.AttachTarget payload -> Objects.attachTarget resolving source controller legal payload
  Effect.AttachTargetToEach payload -> Objects.attachTargetToEach resolving source controller legal payload
  Effect.AttachBound payload -> Objects.attachBound resolving source controller legal payload
  Effect.AttachAll payload -> Objects.attachAll resolving source controller legal chosen payload
  Effect.Unattach payload -> Objects.unattach resolving source controller legal chosen payload
  Effect.ExileHaunting payload -> Objects.exileHaunting (settleWith runSubgame) resolving legal payload
  Effect.Counter payload -> Counters.counter (settleWith runSubgame) resolving source controller legal payload
  Effect.PutCounters payload -> Counters.putCounters resolving source controller legal chosen payload
  Effect.Divide payload -> Counters.divide resolving source controller legal payload
  Effect.PutCountersFrom payload -> Counters.putCountersFrom resolving source controller legal payload
  Effect.PutCounterOfEachKind payload -> Counters.putCounterOfEachKind resolving source controller legal chosen payload
  Effect.ChooseCardName payload -> Counters.chooseCardName resolving source controller legal payload
  Effect.ChooseQuality payload -> Counters.chooseQuality resolving source controller legal payload
  Effect.FromOutsideTheGame payload -> Counters.fromOutsideTheGame source controller payload
  Effect.ExileThisSpell -> Counters.exileThisSpell (settleWith runSubgame) resolving
  Effect.RemoveCounters payload -> Counters.removeCounters resolving source controller legal payload
  Effect.RemoveCountersAmong payload -> Counters.removeCountersAmong resolving source controller legal payload
  Effect.MoveCounters payload -> Counters.moveCounters resolving source controller legal payload
  Effect.Proliferate payload -> Counters.proliferate resolving source controller legal payload
  Effect.Bolster payload -> Counters.bolster resolving source controller legal payload
  Effect.Adapt payload -> Counters.adapt resolving source controller legal payload
  Effect.Earthbend payload -> Counters.earthbendArm applyEffectWith runSubgame resolving source controller legal chosen payload
  Effect.Airbend payload -> Counters.airbend applyEffectWith runSubgame resolving source controller legal chosen payload
  Effect.Assimilate payload -> Counters.assimilate applyEffectWith runSubgame resolving source controller legal chosen payload
  Effect.Firebend payload -> Counters.firebend applyEffectWith runSubgame resolving source controller legal chosen payload
  Effect.Amass payload -> Counters.amass (settleWith runSubgame) resolving source controller legal payload
  Effect.Blight payload -> Counters.blight resolving source controller legal payload
  Effect.TemptWithTheRing -> Counters.temptWithTheRing controller
  Effect.OpenAttraction -> Counters.openAttraction (settleWith runSubgame) controller
  Effect.RollToVisit -> rollToVisit runSubgame controller
  Effect.Assemble payload -> Counters.assemble (settleWith runSubgame) resolving source controller legal payload
  Effect.Reassemble payload -> Counters.reassemble applyEffectWith runSubgame resolving source controller legal chosen payload
  Effect.Crank -> Counters.crank controller
  Effect.Planeswalk p -> Counters.planeswalk resolving source controller legal p
  Effect.ChaosEnsues ref -> Counters.chaosEnsues resolving source controller legal ref
  Effect.RollPlanarDie -> Counters.rollPlanarDie (throwRecorded runSubgame) controller
  Effect.Abandon -> Counters.abandon source
  Effect.SetInMotion ref -> Counters.setInMotion resolving source controller legal ref
  Effect.ClaimPrize -> Counters.claimPrize controller
  Effect.Forage -> Counters.forage (settleWith runSubgame) resolving source controller
  Effect.Populate mSlot -> Counters.populate (settleWith runSubgame) resolving controller mSlot
  Effect.TimeTravel -> Counters.timeTravel resolving controller
  Effect.Recruit -> Counters.recruit (settleWith runSubgame) controller
  Effect.Learn -> Counters.learn (settleWith runSubgame) resolving source controller
  Effect.Cloak payload -> Counters.cloak (settleWith runSubgame) resolving source controller legal chosen payload
  Effect.ManifestDread payload -> Counters.manifestDread (settleWith runSubgame) resolving source controller legal payload
  Effect.Venture payload -> Counters.venture controller payload
  Effect.GainPlayerCounters payload -> Counters.gainPlayerCounters resolving source controller legal payload
  Effect.RemovePlayerCounters payload -> Counters.removePlayerCounters resolving source controller legal payload
  Effect.PayAny payload -> Counters.payAny (settleWith runSubgame) (payManaUnits runSubgame legal source) resolving source controller legal payload
  Effect.ChooseNumber payload -> Counters.chooseNumber resolving source controller legal payload
  Effect.BindAmount payload -> Counters.bindAmount resolving source controller legal payload
  Effect.BindPlayers payload -> Counters.bindPlayers resolving source controller legal payload
  Effect.BindObjects payload -> Counters.bindObjects resolving source controller legal chosen payload
  Effect.BindLeaders payload -> Counters.bindLeaders resolving source controller legal payload
  Effect.Tap payload -> Counters.tap resolving source controller legal payload
  Effect.Untap payload -> Counters.untap resolving source controller legal chosen payload
  Effect.Detain payload -> Counters.detain resolving source controller legal payload
  Effect.Goad payload -> Counters.goad resolving source controller legal payload
  Effect.Pair payload -> Counters.pair resolving source controller legal chosen payload
  Effect.DoesNotUntapNext payload -> Counters.doesNotUntapNext resolving source controller legal payload
  Effect.ReturnDuringNextUntap ref -> Counters.returnDuringNextUntap resolving source controller legal ref
  Effect.Transform payload -> Counters.transform resolving source controller legal chosen payload
  Effect.Convert payload -> Counters.convert resolving source controller legal chosen payload
  Effect.Flip payload -> Counters.flipArm resolving source controller legal payload
  Effect.Meld payload -> Counters.meld (settleWith runSubgame) resolving source controller legal payload
  Effect.PhaseOut payload -> Counters.phaseOut resolving source controller legal payload
  Effect.AddPhases payload -> Counters.addPhases controller payload
  Effect.AddStep payload -> Counters.addStep payload
  Effect.EndTurn -> Counters.endTurn runDamageRewriteEffect runReplacementEffects runSubgame
  Effect.EndCombatPhase -> Counters.endCombatPhase runDamageRewriteEffect runReplacementEffects runSubgame
  Effect.GainControl payload -> Counters.gainControl resolving source controller legal payload
  Effect.ExchangeControl payload -> Counters.exchangeControl resolving source controller legal payload
  Effect.TakeExtraTurn payload -> Counters.takeExtraTurnArm resolving source controller legal payload
  Effect.ReverseTurnOrder -> Counters.reverseTurnOrder

-- The no-subgame executor, for a test that drives one effect directly: a
-- PlaySubgame resolves as a draw here (see noSubgame).
applyEffect :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
applyEffect = applyEffectWith Common.noSubgame

-- CR 615.5: run the additional effect of every prevention that has just been
-- applied. Drains StoredEffects.pendingPreventionRiders, which Parun.Engine.Damage
-- filled -- that module is below this one and cannot run a card's effects. Every
-- caller runs it before the board can be observed and before the next
-- state-based action check, and that ordering IS the rule: a 1/1 dealt 6 through
-- Test of Faith ends as a 4/4 rather than dying to CR 704.5g first. Emptied
-- BEFORE the riders run, so a rider whose own damage is prevented appends to a
-- fresh queue instead of being re-run here.
runPreventionRiders :: Game.Type.Game Result.Result -> Game.Type.Game ()
runPreventionRiders runSubgame = do
  queued <- State.gets (StoredEffects.pendingPreventionRiders . GameState.stored)
  State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingPreventionRiders = Seq.empty}})
  Foldable.traverse_ (runPreventionRider runSubgame) queued

-- One queued prevention's additional effect; nothing runs unless the prevention
-- carries a rider.
--
-- Run as often as preventionRuns says, each run with the sources it covers bound
-- under the reserved Binding.preventedDamageSource and its own amounts: CR
-- 615.5's "amount of damage that was prevented" a Quantity.InSlot read of the
-- reserved Binding.eventAmount slot, and the damage the effect was applied to,
-- which CR 615.12 may have let through, of Binding.offeredDamage. Both are
-- published through Scratch.ambientAmounts rather than bound onto an object,
-- because the shielded recipient may be a PLAYER. Restored rather than cleared,
-- so this cannot clobber an outer amount.
--
-- `resolving` and `source` are both the rider's own source (CR 113.7). Every slot
-- the rider names is treated as a LEGAL target, Common.preventionRider having
-- stored only those CR 608.2b left as the installing spell resolved. Run as
-- runRider says.
--
-- An optional rider (PreventionRider.obligation) asks its controller before
-- each run (CR 608.2d), unless its instructions cannot be carried out at all
-- (Common.clauseIsImpossible), which leaves nothing to choose. The scenario
-- channel-harm-prevents-damage-from-sources-you-do-not-control-and-redirects-it
-- proves both answers and the elision for a gone target, and
-- channel-harm-asks-nothing-once-its-target-is-no-longer-a-creature for a
-- noncreature one. The elided run's value is unobservable: such a rider deals
-- no damage either way.
runPreventionRider :: Game.Type.Game Result.Result -> Prevention.Prevention -> Game.Type.Game ()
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
        if Common.clauseIsImpossible Feasibility.AsOption src src controller targets gs (Mint.mandatory (PreventionRider.effects rider))
          then pure False
          else (== OptionalDecision.Exercises) <$> Game.choose (Prompt.ChoosePreventionRider (Decide.deciderFor controller gs) controller src damagers amount)
    Monad.when runs (runRider runSubgame targets rider)
    State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.ambientAmounts = was}})

-- The runs runPreventionRider makes of one rider, each as the sources and the
-- recipients it covers, the latter bound under Binding.became ("that creature"),
-- and what was prevented and what was offered between them. One run for the
-- whole application, as Phantom Wurm's ruling has it, but
--
--   * one per source where the text says "if a source would deal damage"
--     (PreventionRider.eachSource; Nine Lives) or the rider names the source
--     (Comeuppance's "deals that much damage to that creature"), and
--   * one per recipient where the rider names the recipient: Vigor's "put a
--     +1/+1 counter on that creature for each 1 damage prevented this way" counts
--     each creature's damage against that creature alone (CR 615.5)
--
-- (docs/decisions/how-many-times-a-preventions-additional-effect-runs.md).
-- Ascending by source and then by recipient.
--
-- The binding shadows a `became` a triggered installer snapshotted into a
-- floating rider's targets; no such rider in data/cards/ reads one (a walk of
-- every rider for InSlot "became", 2026-12-22: Vigor, Panther Habit and Weeping
-- Angel, all static abilities').
-- The scenarios phantom-wurm-loses-one-counter-to-two-blockers,
-- nine-lives-prevents-damage-to-you-and-counts-each-source and
-- vigor-prevents-damage-to-each-other-creature-you-control-and-counts-each-one-s-own-share
-- prove the three.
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

-- CR 116.2c: what a paid Parun.Engine.LaterPayment row runs, in the environment
-- the resolution baked, runPreventionRider's way: `source` is both resolving and
-- source (CR 113.7), and every slot is treated as a legal target, CR 608.2b having
-- been applied when the row was stored.
runLaterPayment :: Game.Type.Game Result.Result -> PreventionRider.PreventionRider -> Game.Type.Game ()
runLaterPayment runSubgame payoff = runRider runSubgame (PreventionRider.targets payoff) payoff

-- CR 615.5 / 609.1: a rider's effects, `targets` its slots, performed as the
-- installing spell's or ability's instruction (Common.causeOf keeps the
-- PreventionRider.kind this cause carries), though that object left the stack.
-- See
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
runRider :: Game.Type.Game Result.Result -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PreventionRider.PreventionRider -> Game.Type.Game ()
runRider runSubgame targets rider =
  let src = PreventionRider.source rider
      controller = PreventionRider.controller rider
   in Event.causedBy (Just (Cause.MkCause controller src Nothing (PreventionRider.kind rider))) $
        Monad.void (runCarrying runSubgame src controller Map.empty targets (PreventionRider.effects rider))

-- CR 307.5: run the effects of the sorcery-timed special action `source` grants
-- (SpecialAction.PerformAsASorcery), `pid` being CR 109.5's "you", without the
-- stack (CR 116.1). The first such grant: no printing prints two.
runSorcerySpeedAction :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
runSorcerySpeedAction runSubgame pid source = do
  gs <- State.get
  case ( do
           SpecialAction.PerformAsASorcery effects <- Projection.specialActionsOf source gs
           pure effects
       ) of
    effects : _ -> Monad.void (runCarrying runSubgame source pid Map.empty Map.empty effects)
    [] -> pure ()

-- CR 707.10: a StoredEffects.copyCasts row's "if you cast a spell this way,
-- copy this ability if ...", run as the spell it allowed becomes cast (CR
-- 601.2i), and no delayed triggered ability, the sentence having no "when" or
-- "at" (CR 603.7). The ability is the one that stored the row, by its stack id, which
-- Game.cease archived as it left the stack, so it is copied off
-- Snapshots.stackArchive as CR 702.50a's epic copies its spell; the holder
-- copies it, and the condition is asked of the row's source then.
-- runLaterPayment's environment: `source` is resolving and source, and the
-- ability is the one slot. Discord, Lord of Disharmony's scenarios prove it.
recopyAbility :: Game.Type.Game Result.Result -> ActiveCopyCast.ActiveCopyCast -> Game.Type.Game ()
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
            CopyStackObject.carrier = Nothing
          }
  Monad.when (Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just holder) source) gs source condition) $
    Monad.void (runCarrying runSubgame source holder Map.empty (Map.singleton Binding.thisAbility (Set.singleton (Recipient.ToObject (ActiveCopyCast.ability row)))) [Effect.CopyStackObject copyIt])

-- CR 614.1c: run the effects of every as-enters rewrite that has applied and not
-- run yet. Drains StoredEffects.pendingEntryEffects, which Parun.Engine.Event.Core filled
-- -- runPreventionRiders above in every structural respect and for the same
-- reason. Emptied before the effects run.
--
-- Four callers. Settle.entryEffects runs it as each EntryRun.AsEnters rewrite
-- applies, inside the entry loop, so that CR 616.1f's next search reads the
-- permanent as the effects left it (Event.Entry.runEntryEffectNow; the scenario
-- deadpool-trading-card-enters-with-the-counters-of-spike-feeder-s-text-box
-- proves it), before a land play files its board
-- (Cast.playLandAs) and after each member of a batch
-- entering the battlefield, so the next member's entry applies after it (CR
-- 616.1g's Voice of All example, Event.orderEntries), for EntryRun.AsEnters
-- alone: EntryRun.ThenByPutter's effects follow the whole event (CR 614.12,
-- 616.1), so they run once the batch has entered, and the scenario
-- cr-614-12-splendid-reclamation-s-two-lands-are-both-replaced-before-either-sacrifice
-- proves it. Only the effects `which` admits run, and EntryRun.ThenByPutter's
-- only once no event is open (Event.eventOpen): a drain inside an outer
-- bracket (a ForEach pass's applyEffectWith, a nested changeZonesPutTogether)
-- leaves them for the drain after the outermost bracket closes (a ForEach
-- pass's own, Resolve.Arms.Zones.forEach), each then its
-- own event (docs/decisions/what-follows-a-replaced-entry-is-its-own-event.md)
-- -- cr-603-2c-natural-balance-s-sacrifices-are-two-gitrog-events proves it.
-- The rest wait, held out of the queue while those run so that no drain nested
-- in them (applyEffectWith's) runs them inside the batch, and are queued again
-- after, in order --
-- cr-614-12-rise-of-the-dark-realms-judges-both-arbors-around-an-as-enters-bodyguard
-- proves it. applyEffectWith runs it as each instruction
-- finishes, so a later instruction of the same resolution reads the board the
-- effects left (CR 608.2h) -- data/scenarios/face-down's "CR 614.1c / 608.2h the
-- reanimated Ixidron's power is read after its own sweep" proves it.
-- Parun.Engine.Engine.performSettle runs it for every other road onto the
-- battlefield (a permanent spell, a land play's EntryRun.ThenByPutter), before the
-- SBA pass and the trigger scan.
runEntryEffects :: Game.Type.Game Result.Result -> (EntryRun.EntryRun -> Bool) -> Game.Type.Game ()
runEntryEffects runSubgame which = do
  open <- State.gets Event.eventOpen
  let runs run = which run && (run == EntryRun.AsEnters || not open)
  (queued, waiting) <- State.gets (Seq.partition (runs . PendingEntryEffect.run) . StoredEffects.pendingEntryEffects . GameState.stored)
  let setQueue q gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingEntryEffects = q}}
  State.modify' (setQueue Seq.empty)
  -- CR 603.4 / 614.12: the effects are part of the entry, so a board their own
  -- instructions file (Trigger.fileBoards) is dropped, the entry not yet over:
  -- its siblings are still held off the battlefield. The filing after the drain
  -- stands. data/scenarios/trigger's Battering Krasis scenario proves it.
  filed <- State.gets (Snapshots.boardAfterEvent . GameState.snapshots)
  Foldable.traverse_ (runEntryEffect runSubgame) queued
  State.modify' (\gs -> setQueue (waiting <> StoredEffects.pendingEntryEffects (GameState.stored gs)) gs)
  State.modify' (\gs -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAfterEvent = filed}})

-- One entered permanent's as-enters effects, in printed order.
--
-- `resolving` and `source` are both the permanent (CR 113.7), runPreventionRider's
-- posture. The slot maps hold Binding.triggerSource alone, the permanent
-- (Knight in _____ Armor's "put a name sticker on it"), because a static
-- ability targets nothing (CR 115.10a).
--
-- CR 107.3m: an X these effects read is the one announced for the spell that
-- became the permanent (Neverwinter Hydra's "roll X d6"), bound on the permanent
-- only while they run, since that clause makes the permanent's own X 0.
runEntryEffect :: Game.Type.Game Result.Result -> PendingEntryEffect.PendingEntryEffect -> Game.Type.Game ()
runEntryEffect runSubgame pending = do
  let oid = PendingEntryEffect.object pending
      setX value gs = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.alter (const value) Binding.variableX (Object.bindings o)}) oid (GameState.objects gs)}
  entering <- State.gets (Game.lookupObject oid)
  let announced = entering >>= Object.announcedX
      before = entering >>= Map.lookup Binding.variableX . Object.bindings
  Foldable.for_ announced $ \n -> State.modify' (setX (Just (Binding.toAmount n)))
  -- CR 614.12: what entered in the same event is held off the battlefield while
  -- as-enters effects run, as it was when the rewrite applied (enteredBeside). CR
  -- 614.12a: the permanent itself is a subject with no origin to restore, so a
  -- choice among permanents can't name it (Slots.chosenCandidates).
  outer <- State.gets (Scratch.enteringBeside . GameState.scratch)
  outerSubjects <- State.gets (Scratch.enteringSubjects . GameState.scratch)
  beside <- State.gets (Common.enteredBeside oid)
  -- CR 614.1a: EntryRun.ThenByPutter's effects follow the entry, so the
  -- permanent and its batch are on the battlefield for them -- Land
  -- Equilibrium's ruling (2009-10-01) lets the player sacrifice the land just
  -- put there, and
  -- cr-614-12-rise-of-the-dark-realms-s-sacrifice-sees-ashaya-s-batch-mate
  -- proves the batch. The permanent's own line is a fence:
  -- Effect.PlayerSacrifices' candidates ignore Scratch.enteringSubjects.
  let (held, subjects) = case PendingEntryEffect.run pending of
        EntryRun.AsEnters -> (Set.union outer beside, Map.insert oid Nothing outerSubjects)
        EntryRun.ThenByPutter -> (outer, outerSubjects)
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringBeside = held, Scratch.enteringSubjects = subjects}})
  Monad.void (runCarrying runSubgame oid (PendingEntryEffect.controller pending) (Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject oid))) Map.empty (PendingEntryEffect.effects pending))
  State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.enteringBeside = outer, Scratch.enteringSubjects = outerSubjects}})
  Foldable.for_ announced $ \_ -> State.modify' (setX before)
  -- CR 508.4: EntryRewrite.EntersAttacking, whose guards (CR 506.3) and
  -- choice are Combat's, the road Create's attacking rider takes. An effect's
  -- own rider (a mobilize token, a ninja) cleared the flag, met or failed (CR
  -- 508.4e); skipped for a creature a second row already put in combat, since
  -- it enters attacking once.
  attacking <- State.gets (Map.member oid . Combat.Type.attackers . TurnRegisters.combat . GameState.turn)
  Monad.when (PendingEntryEffect.attacking pending && not attacking) (Combat.putOntoBattlefieldAttacking AttackChoice.Any oid)
  State.modify' (Trigger.resampleEntry oid)

-- CR 614.1a: run the effects a replacement put in an event's place -- Kill-Suit
-- Cultist's destruction, Lich's Mirror's reset, Forbidden Crypt's loss. Drains
-- StoredEffects.pendingReplacementEffects, which Parun.Engine.Event.Core filled --
-- runPreventionRiders above in every structural respect and for the same reason.
-- Emptied before the effects run, so an effect whose own damage is replaced
-- appends to a fresh queue instead of being re-run here.
--
-- For damage, every caller runs it BEFORE runPreventionRiders and before the
-- next state-based action check: the replaced event and the rest of its batch
-- were simultaneous (CR 608.2f, 614.6), so what happens instead of it lands
-- before CR 704.5g reads the board. A destruction's drains inside its own
-- event instead (Event.destroyIn, Sba.checkOnce). For a loss of the game or a
-- draw, it runs
-- after each draw of a sequence, an instruction's or a replacement's (Event.drawSeries, CR
-- 614.11a), after each resolved instruction and in every settle before
-- priority; a loss a
-- state-based action check meets runs inside that check instead (Sba.performStateBasedActions' `instead`, runDamageRewriteEffect).
-- The callers StoredEffects.pendingReplacementEffects lists keep it empty at every
-- priority window.
runReplacementEffects :: Game.Type.Game Result.Result -> Game.Type.Game ()
runReplacementEffects runSubgame = do
  queued <- State.gets (StoredEffects.pendingReplacementEffects . GameState.stored)
  State.modify' (\gs -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingReplacementEffects = Seq.empty}})
  Foldable.traverse_ (runDamageRewriteEffect runSubgame) queued

-- The Parun.Types.Settle every road below Resolve takes from a resolution:
-- runReplacementEffects, runEntryEffects, throwRecorded, rollOne, reflipWindow and
-- Common.observeAction around CR 730.1a's subgame runner.
settleWith :: Game.Type.Game Result.Result -> Settle.Settle
settleWith runSubgame =
  Settle.MkSettle
    { Settle.queued = runReplacementEffects runSubgame,
      Settle.entryEffects = runEntryEffects runSubgame,
      Settle.throwRecorded = Just (throwRecorded runSubgame),
      Settle.rollDie = rollOne runSubgame,
      Settle.reflipWindow = reflipWindow runSubgame,
      Settle.observed = Common.observeAction (settleWith runSubgame) Nothing,
      Settle.entering = \_ -> pure ()
    }

-- One queued row's effects, in printed order: for damage, one run for all of a
-- batch it replaced, or a source's or a recipient's share (Replacement.joinInsteads).
--
-- `resolving` and `source` are both the row's own source (CR 113.7),
-- runPreventionRider's posture. Every slot the row carries is treated as a LEGAL
-- target, CR 608.2b having been applied when the installing ability resolved and
-- never again (Harm's Way's 2009-10-01 ruling); Words of War's scenario
-- "still-damages-a-creature-that-gained-hexproof" proves it.
-- An effect (CR 609.1) even when drained inside CR 118.12's cost, so the
-- paying flag is cleared (Event.resolvingDiscardCause).
--
-- A ZoneChangeR rider's (PendingOrigin.ZoneChangeRider) also gets CR
-- 400.7's new object under Binding.became, found off the turn's log now that
-- the move has happened: what the departed permanent became in a public zone,
-- none where it went to a hidden one (CR 400.7e's posture). The card it became
-- in a hand is bound under Binding.handArrival instead, since the replacement
-- itself names it: Firestorm Phoenix's "that card". An "as this
-- transforms" row's (PendingOrigin.AsTransforms) is part of the transform, so
-- the transform's event is sampled again after it (Event.resampleTransformed).
--
-- CR 609.1 / 614.1a: a life gain, loss or draw the effects make is the replaced
-- event's cause's (PendingReplacementEffect.replaced, Scratch.substituting), so
-- Firesong and Sunspeaker sees Fateful Absence cause the life The Darkness
-- Crystal gains. The scenario
-- firesong-and-sunspeaker-triggers-on-the-darkness-crystal-s-gain-for-a-fateful-absence-kill
-- proves it.
--
-- The row's amount (PendingReplacementEffect.amount) is published as
-- Binding.eventAmount through Scratch.ambientAmounts, runPreventionRider's
-- channel, and restored after.
--
-- CR 614.5: the rows spent on the replaced event (PendingReplacementEffect.spent)
-- are published as Scratch.spentReplacements and restored after, so Blood
-- Scrivener's two draws are not offered to Blood Scrivener.
--
-- CR 118.3 / 118.12: a row's "If you can't" (PendingReplacementEffect.ifCant)
-- runs in place of the effects where they cannot be carried out in full, asked
-- once the amount is published: Nefarious Lich exiles nothing and loses. The
-- scenarios under data/scenarios/nefarious-lich prove it.
runDamageRewriteEffect :: Game.Type.Game Result.Result -> PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()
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
        cant <- State.gets (\now -> not (Foldable.null fallback) && Common.clauseIsImpossible Feasibility.AsCost src src controller targets now (Mint.mandatory attempted))
        Monad.void (Event.payingOnResolution False (runCarrying runSubgame src controller Map.empty targets (if cant then fallback else attempted)))
  -- CR 607.5: the effects read the source's links as the abilities it had as
  -- they began, so Olag, Ludevic's Hubris's counters, put after it becomes a
  -- copy, still count the cards exiled with it. data/scenarios/
  -- ludevic-necrogenius-transforms-into-olag-a-copy-of-a-chosen-exiled-creature-card.json
  -- is the proof.
  State.modify' (frozen (Map.insert src (Game.acquisitionOf src gs) outer))
  State.modify' (substituting (Map.alter (const (PendingReplacementEffect.replaced pending)) src wasSubstituting))
  State.modify' (ambient (maybe id (Map.insert Binding.eventAmount . toInteger) (PendingReplacementEffect.amount pending) wasAmbient))
  State.modify' (spentOn (Set.union wasSpent (PendingReplacementEffect.spent pending)))
  case PendingReplacementEffect.origin pending of
    -- CR 702.89a: "destroy this Aura" changes the replaced destruction, so its
    -- cause destroys the Aura, and nothing does for lethal damage's (Hyena
    -- Umbra's ruling of 2024-06-07). data/scenarios/cobra-trap's hyena-umbra
    -- scenarios prove it.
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
-- player's hand, or a vanguard's from the command zone. Parun.Engine.Mulligan's
-- window loops and Parun.Engine.Setup.takeGameStartActions reach this through the
-- HandActionPerformer parameter (see Parun.Types.HandActionPerformer).
--
-- The action does not use the stack, so there is nothing to put on it and no
-- modes to bind.
performHandAction :: Game.Type.Game Result.Result -> HandActionPerformer.HandActionPerformer
performHandAction runSubgame source player =
  Foldable.traverse_
    ( applyEffectWith
        runSubgame
        source
        source
        player
        -- CR 115.1: the reserved self slot is NOT a target, so there is no CR
        -- 608.2b legality question -- the card is in the acting player's hand, or
        -- is their vanguard, by construction. Binding it is how "this card" is
        -- expressible with no self-variant opcode.
        (Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject source)))
        (Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject source)))
    )

-- | CR 701.52a: roll a six-sided die to visit this player's Attractions. A die
-- roll like any other (CR 706), then the result the Visit triggers read.
rollToVisit :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> Game.Type.Game ()
rollToVisit runSubgame pid = do
  rolled <- rollOne runSubgame pid 6
  Foldable.for_ rolled $ \result ->
    State.modify' (Event.recordEvent (GameEvent.RolledToVisit DieResult.MkDieResult {DieResult.roller = pid, DieResult.sides = 6, DieResult.result = result, DieResult.reading = RollReading.FinalResult}))

-- | CR 706.1: one die with `sides` sides, thrown for `pid` by no effect -- a roll
-- to visit, or a cost's (Settle.rollDie) -- and recorded; answers its result.
rollOne :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Maybe Natural.Type.Natural)
rollOne runSubgame pid sides = do
  (results, throwers, rolled) <- throwDice runSubgame pid sides 1 0 (pure 0)
  Monad.unless (Foldable.null rolled) (Common.recordRoll pid sides throwers rolled)
  -- CR 706.6 can throw a second die and ignore the lower; one is left.
  pure (Maybe.listToMaybe results)

-- | CR 706.1-706.6: throw `named` dice with `sides` sides for `controller`,
-- through every modification rule 706 names -- CR 614.1a's replacements, CR
-- 706.2b's rerolls and adjustments, CR 706.6's ignored rolls -- and answer each
-- kept die's final result beside the player who threw its final natural result
-- and the natural result of the die's first roll, with its thrower, none where
-- a coin gave it; each reroll's is recorded with the reroll (`throwSettled`).
-- `ignore` is the instruction's own CR 706.6 ignore (what
-- Parun.Types.RollDie's `keep` leaves out), and
-- `perDie` its own modifier (CR 706.2). Shared by
-- Effect.RollDie's arm and `rollOne`, and records nothing
-- here: each caller records its own events.
--
-- Answers what the INSTRUCTION reads, the throwers, and what was actually
-- ROLLED, which is what a caller records. They part where Pokey, the Scallywagg
-- replaced the roll (CR 614.6): a coin flipped instead reads as 1 or 20 and
-- rolls nothing, and a roll standing for that flip (Pokey's other half, applied
-- in the same loop) is recorded as rolled and read back through the face it is
-- -- nothing where it was neither.
throwDice :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game ([Natural.Type.Natural], [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])], [Natural.Type.Natural])
throwDice runSubgame controller sides named ignore perDie = do
  throw <- proposeDice runSubgame controller sides named ignore perDie
  -- Exactly one answer, the one throw's.
  Foldable.fold . Maybe.listToMaybe <$> Throwing.together [throw]

-- | `throwDice` in steps, for the dice several players throw at once (CR
-- 608.2f, Parun.Engine.Throwing): the outer settles CR 614's loop, the inner
-- lands the dice.
proposeDice :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game (Game.Type.Game (LandedThrow.LandedThrow ([Natural.Type.Natural], [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])], [Natural.Type.Natural])))
proposeDice runSubgame controller sides named ignore perDie = do
  settled <- Event.proposeDiceRoll (reflipWindow runSubgame) controller sides named ignore
  pure $ case settled of
    Left land -> flip fmap land . LandedThrow.finishing $ \flipped -> do
      let events = fmap snd flipped
      flipping <- State.gets (\gs -> Event.flipAct gs events)
      Foldable.for_ (events <> Foldable.toList flipping) (State.modify' . Event.recordEvent)
      pure (fmap fst flipped, fmap (const (controller, [])) flipped, [])
    Right roll ->
      -- A roll standing for Pokey's flip throws with no modifier of the
      -- instruction's own, throwRecorded's reason: the flip named none, and
      -- the instruction sees only the 1 or 20 the face is read as.
      let readBack results = if Throw.instead roll then Maybe.mapMaybe (fmap Event.resultOfFace . Event.faceOfResult) results else results
       in fmap
            (LandedThrow.finishing (\(results, throwers) -> pure (readBack results, throwers, results)))
            (throwSettled runSubgame roll (if Throw.instead roll then pure 0 else perDie))

-- | CR 706.1: a roll settled below Resolve, thrown through `throwSettled` and
-- recorded -- the CR 706 road Parun.Engine.Event.Core.proposeFlips and
-- Parun.Engine.Planechase.roll cannot reach. Pokey, the Scallywagg's roll
-- instead of a coin flip, and the planar die (CR 901.9). No modifier of the
-- instruction's own: neither names one.
throwRecorded :: Game.Type.Game Result.Result -> Throw.Throw -> Game.Type.Game (LandedThrow.LandedThrow [Natural.Type.Natural])
throwRecorded runSubgame roll = flip fmap (throwSettled runSubgame roll (pure 0)) . LandedThrow.finishing $ \(results, throwers) -> do
  Monad.unless (Foldable.null results) $ case Throw.kind roll of
    -- CR 901.9d: a roll of dice, but no number came up for "whenever you roll
    -- a 6" to read.
    ThrowKind.PlanarDie -> State.modify' (Event.recordAct PlayerAction.RollDice (Throw.thrower roll))
    _ -> Common.recordRoll (Throw.thrower roll) (sidesOf (Throw.kind roll)) throwers results
  pure results

-- | How many sides what a roll throws has (CR 706.1a). Unreachable for coins:
-- both funnels settle a flip themselves (Event.flipSettled), so a thrower is
-- handed dice alone.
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

-- | Every place's answer once no offer is left, in roll order: a reroll's
-- dice are settled into what it keeps only then, inner rerolls first, and
-- what a reroll of several places keeps is handed out over those places in
-- order, `held` carrying what is still owed to a later one.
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

-- | `throwDice` once CR 614.1a's loop has settled the roll: how many dice to
-- throw, which to keep, and how many of the lowest CR 706.6 then ignores
-- (Parun.Types.Throw). Throwing them is the action; the offers, CR 706.6's
-- ignore and the adjustments are the steps it leaves (LandedThrow), so dice
-- another player throws at the same time have landed by then.
throwSettled :: Game.Type.Game Result.Result -> Throw.Throw -> Game.Type.Game Integer -> Game.Type.Game (LandedThrow.LandedThrow ([Natural.Type.Natural], [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])]))
throwSettled runSubgame roll perDie = do
  let controller = Throw.thrower roll
      sides = sidesOf (Throw.kind roll)
      -- CR 901.9d: an effect reading a die's number ignores the planar die, so
      -- only a reroll that names no number reaches it (Wall of Fortune, Monitor
      -- Monitor), and an adjustment changes nothing (Night Shift of the Living
      -- Dead's ruling: the life is paid, the result stands).
      numbered = Throw.kind roll /= ThrowKind.PlanarDie
      -- CR 706.1a's outcomes "numbered from 1 to N", BOTH ends included: the
      -- answer filtered back to a face the die could show, the planar die's
      -- blanks to one of them, since nothing tells them apart (CR 901.3a). Its
      -- own binding because a reroll runs it a second time.
      faceOf rolled = if rolled >= 1 && rolled <= sides && (numbered || Planechase.faceOf rolled /= PlanarDieFace.Blank) then rolled else 1
      -- What a die of this roll shows a seat: the planar die its face, since
      -- which number stands for which is Planechase.faceOf's own (CR 901.3a).
      showing natural = if numbered then ThrowResult.DieCameUp natural else ThrowResult.PlanarDieCameUp (Planechase.faceOf natural)
      -- The face a reroll's event reads, which the planar die's reads none of
      -- (`recordRerolls`), so that dice differing in it alone are not told apart.
      readFace face = if numbered then face else 1
      -- CR 706.2b's FIRST step, taken before the instruction's own modifier
      -- is added below: a source other than this instruction offers to throw
      -- the same die again and take the new number as the natural result
      -- (Clam-I-Am). CR 706.2b's "rerolling that die", so `sides` is unchanged and
      -- the second answer is filtered back against the same range.
      --
      -- Over every die thrown at once: the roller picks which die's offer is
      -- put next, from all of them (CR 706.2b's "chooses one to apply"), so a
      -- 3 can be rerolled before the 2 beside it is decided on. A die a reroll
      -- throws rejoins them, open to the offers again, since its gate is on the
      -- natural result: a rerolled 3 that comes up 3 again is a 3 the Clam
      -- sees, and rule 706.2 puts no limit on how many times a roll is
      -- modified. Terminating because every round costs some player a
      -- Prompt.Rethrow they may decline. The scenario
      -- cr-706-2b-the-roller-rerolls-a-later-die-first proves it.
      --
      -- The offers are re-read each round, rather than captured before the
      -- first die: a reroll can move the board a later offer is read off.
      --
      -- A reroll IS a roll, and records CR 706.1's event again under the
      -- player who throws it -- Pippa, Duchess of Dice's ruling, which has a
      -- reroll trigger "whenever you roll a die". The discarded number is not
      -- CR 706.6's ignored roll: it happened, and its event stands -- unless
      -- the die it belongs to is ignored later (`recordRerolls`), which is
      -- why it is recorded late, over the board it came up on.
      --
      -- Answers each die's natural result with the player who THREW it: the
      -- roller, or whoever activated a reroll in the window below
      -- (`windowCandidates`), the face of the die's first roll with its
      -- thrower, none where a coin gave it, and the die's rerolls not yet
      -- recorded, each with its own natural result (`rethrow`). Each roll is
      -- read at the face it came up: CR 706.2's natural result is "before any
      -- modifiers", and a reroll is a modifier (CR 706.2b) and a roll of its
      -- own (docs/decisions/whether-a-natural-20-rerolled-away-was-rolled.md).
      -- The static offers and those activations compete in the one step, so
      -- both are candidates for the roller's pick.
      --
      -- A die still open (OpenDie) holds whether an offer gated on a number
      -- reaches it (False for a natural result a coin gave: no die came up
      -- that number, so "if you roll a 3" is not offered, where an offer
      -- reaching any die the player rolled is), its thrower and natural
      -- result, the candidates declined over it, and what builds its answer
      -- from what the offers leave.
      opened byNumber thrower natural finish = OpenDie (byNumber, thrower, natural, [], finish . prefixed byNumber thrower natural)
      prefixed byNumber thrower natural (by, number, faces, pending) =
        ( by,
          number,
          (Monad.guard byNumber *> [(thrower, natural)])
            <> faces,
          pending
        )
      closed (_, thrower, natural, _, finish) = finish (thrower, natural, [], [])
      -- The standing offers over one open die, each tagged with the die's
      -- place and natural result. A declined candidate is not asked again
      -- over the same die, nor is another stating the same question
      -- (`distinct`'s reason).
      candidatesOver (index, slot) = case slot of
        Left _ -> pure []
        Right (byNumber, _, natural, declined, _) -> do
          gs <- State.get
          modifiers <- Dice.modifiersFor controller
          activations <- duringRoll natural (State.gets windowCandidates)
          let gated (_, offer) = byNumber || Maybe.isNothing (ModifiedRoll.natural offer)
              alike (payer, stated, kind) (payer', stated', kind') = case (kind, kind') of
                (Left offer, Left offer') -> Dice.sameOffer (payer, stated, offer) (payer', stated', offer')
                _ -> False
              fresh candidate = Foldable.notElem candidate declined && not (Foldable.any (alike candidate) declined)
              static = distinct [] (filter (\(payer, stated, offer) -> fresh (payer, stated, Left offer)) (fmap (offerOf gs) (filter gated (Dice.rerollOffers RerollReach.ThatDie sides (Just natural) modifiers))))
              offers = fmap (\(payer, stated, offer) -> (payer, stated, Left offer)) static <> filter fresh activations
          standing <- duringRoll natural (State.gets (\now -> filter (live now) offers))
          pure (fmap (\(payer, stated, kind) -> (payer, stated, (index, natural, kind))) standing)
      -- CR 109.5's "you" on the modifier, which is the player its "may" and
      -- its CR 706.2a cost belong to -- Clam-I-Am's own controller, who is
      -- also the roller, and Wall of Fortune's, who need not be. The ROLLER
      -- where the carrier names no object, which CR 611.2a's stored form would
      -- be and no printing of this family is.
      offerOf gs (stated, offer) = (payerOf gs stated, stated, offer)
      payerOf gs stated = Maybe.fromMaybe controller (stated >>= \oid -> Projection.controllerOf oid gs)
      -- Two offers stating the same question (Dice.sameOffer) are asked once,
      -- the first kept: two Clam-I-Ams, or two Walls of Fortune. Where the cost
      -- reads the object stating it, or a budget is spent against it, the
      -- offers stand apart, so each is asked.
      distinct kept candidates = case candidates of
        [] -> []
        candidate : rest
          | Foldable.any (Dice.sameOffer candidate) kept -> distinct kept rest
          | otherwise -> candidate : distinct (candidate : kept) rest
      -- CR 706.2b's pick: the roller chooses which standing offer, over which
      -- die, is put next (Dice.pickModifier), and its payer decides whether to
      -- take it -- the modifier's own "may" (CR 706.2a). A declined offer
      -- leaves the rest to be re-checked against the board as it then stands.
      --
      -- A die's place is its place among every die of the roll, a reroll's
      -- dice taking the place of the die it rerolled (`slotDice`).
      --
      -- The roller picks among EFFECTS. Which die another player's effect
      -- reaches is that player's choice in applying it (CR 608.2d), so one
      -- reaching several dice is one candidate, and its payer then picks the
      -- die (`effectsOf`); the roller's own are put over each die at once,
      -- both choices being the roller's. The scenario
      -- cr-608-2d-the-activating-player-picks-the-die-their-reroll-reaches
      -- proves it.
      --
      -- An offer reaching several dice (`severalOver`) is one more candidate
      -- in the same pick, so the roller may take it before deciding on another
      -- die, and decide on that die having seen what it came up. The scenario
      -- cr-706-2b-the-roller-turns-to-another-die-after-monitor-monitor-s-reroll
      -- proves it.
      --
      -- `next` is the `key` the next reroll of several dice takes, and `taken`
      -- whether an offer has been; both are answered with the places the offers
      -- leave, still open, since a throw made beside this one may yet change
      -- the board (Parun.Engine.Throwing.offering).
      offeringAll taken next slots = do
        let dice = Foldable.concatMap slotDice slots
            settle = (taken, next, slots)
        candidates <- fmap (unrepeated (ownDice slots) . Foldable.concat) (traverse candidatesOver (zip [0 :: Natural.Type.Natural ..] dice))
        several <- severalOver dice
        let dieOf = either (const Nothing) (\reached -> case reached of [(index, natural, _)] -> Just (index, showing natural); _ -> Nothing)
        effect <- Dice.pickModifier controller dieOf (fmap (\(payer, stated, reached) -> (payer, stated, Right reached)) (effectsOf candidates) <> several)
        case effect of
          Just ((payer, stated, Left (offer, reached)), _) -> rerollingDice taken next slots dice payer stated offer reached
          Just ((payer, stated, Right reached), _) -> do
            picked <- Dice.pickModifier payer (\(index, natural, _) -> Just (index, showing natural)) (fmap (\die -> (payer, stated, die)) reached)
            case (picked, picked >>= \((_, _, (index, _, _)), _) -> Maybe.listToMaybe (List.genericDrop index dice)) of
              (Just ((_, _, (index, natural, kind)), _), Just (Right (byNumber, thrower, _, declined, finish))) -> do
                outcome <- takeOffer (shownDice natural dice) index thrower natural payer stated kind
                case outcome of
                  Nothing -> offeringAll taken next (replacingDie index (OpenDie (byNumber, thrower, natural, (payer, stated, kind) : declined, finish)) slots)
                  Just rerolled -> offeringAll True next (replacingDie index (finishingSlot finish rerolled) slots)
              -- A candidate naming no open die is unreachable.
              _ -> pure settle
          Nothing -> pure settle
      -- A candidate over a die is dropped where an earlier die is its twin and
      -- carries the same candidate: rerolling either leaves the same board, so
      -- the pick would be among options nothing tells apart. Twins are two of
      -- the roll's own places (not a reroll's, whose keep waits on its own
      -- dice) in a roll of single-die units (none a CR 706.4 choice sets apart),
      -- showing the same natural result by the same thrower, with the same
      -- history and the same offers declined over each. The scenario
      -- cr-706-2b-one-offer-over-two-dice-nothing-tells-apart-is-one-question
      -- proves it.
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
      -- deciding on one of them (Night Shift of the Living Dead's ruling).
      -- Defensive: no slot at all shows the die the offer reaches.
      shownDice natural slots = Maybe.fromMaybe (showing natural :| []) (NonEmpty.nonEmpty (fmap (showing . either (\(_, number, _, _) -> number) (\(_, _, number, _, _) -> number)) slots))
      -- One offer put to its payer over one die, the `index`th of `dice`:
      -- Nothing where it is declined, or the die the reroll threw.
      takeOffer dice index thrower natural payer stated kind = do
        let mCost = either ModifiedRoll.cost (Just . ActivatedAbility.cost . snd) kind
            ask = do
              gs <- State.get
              answer <- Game.choose (Prompt.Rethrow (Decide.deciderFor payer gs) payer (fmap ((,) (Scratch.thrownFor (GameState.scratch gs))) dice) index mCost)
              pure $ case answer of
                OptionalDecision.Exercises -> Just ()
                OptionalDecision.Declines -> Nothing
        case kind of
          Left offer -> do
            taken <- askPaying Set.empty thrower payer stated mCost ask
            case taken of
              Nothing -> pure Nothing
              -- The roller throws it: Clam-I-Am's "you may reroll
              -- it", Wall of Fortune's "have any player reroll a die
              -- that player rolled".
              Just () -> do
                State.modify' (Dice.spendLimit stated offer)
                fmap Just (rethrowOne controller)
          Right (oid, ability) -> do
            answer <- ask
            case answer of
              Nothing -> pure Nothing
              Just () -> do
                requested <- duringRoll natural $ do
                  activated <- activateWhileRolling runSubgame payer oid ability
                  after <- State.get
                  pure (activated && Scratch.rethrowRequested (GameState.scratch after))
                if requested
                  then fmap Just (rethrowOne payer)
                  else pure Nothing
      -- CR 706.2b's reroll is a roll: Pippa, Duchess of Dice's ruling has it
      -- trigger "whenever you roll a die", so it is CR 706.1's event and goes
      -- through CR 614's loop, Event.proposeDiceRoll, as ONE roll of `count`
      -- dice of the same size: the dice one modifier rerolls at once (Monitor
      -- Monitor's ruling) are one roll, so Barbarian Class adds one die to
      -- the lot and ignores the single lowest (CR 614.1a, 706.6). Pokey, the
      -- Scallywagg may flip a coin for a d20, whose 1 or 20 is the die's new
      -- natural result. Each die it throws is offered its own rerolls, before
      -- CR 706.6 drops any, so the numbers that come back have had every offer
      -- already. The scenario
      -- cr-706-2b-barbarian-class-adds-one-die-to-a-reroll-of-several-dice
      -- proves it.
      --
      -- The die a coin stood in for is still one the player rolled, so it is
      -- offered again -- Wall of Fortune's ruling, "you can tap another
      -- untapped Wall ... to have them reroll again" -- but only by an offer
      -- that names no number: the coin "counts as flipping a coin, not rolling
      -- a die" (Pokey), so no die came up that 1 or 20.
      --
      -- Recorded as the rerolling player's roll: Pippa's ruling gives a reroll
      -- of another player's die to the rerolling player's "whenever you roll
      -- a die".
      --
      -- A die the CR 706.6 ignore would take may still be rerolled first:
      -- docs/decisions/whether-a-reroll-reaches-a-die-before-the-lowest-roll-is-ignored.md.
      --
      -- Answers the `count` dice, in the order thrown, each carrying its
      -- rerolls' events, this one's last: `key` names this one where several
      -- dice share it (`rerollingDice`), and none where a coin stood in for
      -- it. Recorded once the roll's own ignore is done (`recordRerolls`).
      --
      -- A die is answered still open to its offers (`offeringAll`), for the
      -- caller to put beside the roll's other dice. A reroll that keeps or
      -- ignores some of what it threw answers its dice so too, as one place
      -- (RerolledDice) whose CR 706.4 choice and CR 706.6 ignore wait until
      -- no offer is left over the roll: the roller may turn to another die
      -- before deciding on these (CR 706.2b's "chooses one to apply"). The
      -- scenario cr-706-2b-the-roller-turns-to-another-die-before-a-reroll-s-ignore
      -- proves it.
      rethrow by key count =
        let -- Defensive: a short answer is filled with a die of 1.
            padded filler xs = take (Natural.toIntSaturating count) (xs <> repeat filler)
            rerolled stamp again face (thrower, natural, faces, pending) = (thrower, readBack again natural, [], pending <> foldMap (\(came, landed) -> (stamp, key, Right (by, came), landed) : fmap (\(who, shown) -> (stamp, Nothing, Left (Common.settledResult RollReading.NaturalResult sides who shown), landed)) faces) face)
         in do
              -- What tells this reroll apart from the roll's others where a CR 706.6
              -- tie asks between dice carrying them: when it was made (`asOption`).
              stamp <- State.state Game.freshTimestamp
              -- The planar die through the same loop, whose rows leave it
              -- planar: Ichor Elixir adds a die to its reroll too.
              settled <-
                if numbered
                  then Event.proposeDiceRoll (reflipWindow runSubgame) by sides count 0
                  else fmap Right (Event.replacedThrow roll {Throw.thrower = by, Throw.units = Seq.replicate (Natural.toIntSaturating count) 1, Throw.ignored = 0})
              case settled of
                -- Each coin's event rides with the die it stood in for, ahead
                -- of that die's later rerolls: a die CR 706.6 ignores never
                -- happened, its rerolls included, so neither did the flip
                -- standing in for one
                -- (docs/decisions/whether-a-coin-flipped-for-an-ignored-dies-reroll-was-flipped.md).
                Left land -> do
                  flipped <- land >>= Throwing.alone
                  landed <- State.gets Trigger.battlefieldCandidates
                  pure (fmap (\(result, event) -> opened False by result (\(thrower, natural, rolls, pending) -> (thrower, natural, rolls, foldMap (\e -> [(stamp, Nothing, Left e, landed)]) event <> pending))) (padded (1, Nothing) (fmap (fmap Just) flipped)))
                Right again
                  -- One die per unit and none ignored: nothing the reroll decides
                  -- waits on its dice's offers, so they join the roll's.
                  | Foldable.all (== 1) (Throw.units again) && Throw.ignored again == 0 && not (Throw.instead again) -> do
                      faces <- traverse (const (fmap faceOf (Game.ask (Prompt.RollDie sides)))) (Foldable.toList (Throw.units again))
                      landed <- State.gets Trigger.battlefieldCandidates
                      pure (padded (DoneDie (by, 1, [], [])) (fmap (\face -> opened numbered (Throw.thrower again) face (rerolled stamp again (Just (readFace face, landed)))) faces))
                Right again -> do
                  (thrownFaces, landed, dice) <- throwing again
                  -- `count` kept: every die a row adds comes with an ignore. A d20
                  -- rolled for a coin flipped for the reroll reads back as that
                  -- coin's 1 or 20.
                  --
                  -- Each kept die carries the face it came up, before any reroll of
                  -- it: a later reroll modifies the original roll, not this one
                  -- (docs/decisions/which-result-a-rerolls-trigger-reads.md).
                  -- A d20 rolled for that coin keeps its own face, the one "a
                  -- natural 20" reads (Pokey, the Scallywagg's rulings).
                  --
                  -- The reroll's natural result rides beside its event, over the
                  -- board it came up on, rather than with the die's first roll.
                  let keeping done = do
                        kept <- settling False again (pure 0) thrownFaces landed done
                        pure (padded (by, 1, [], []) (fmap (\((total, thrower, faces, pending), face) -> rerolled stamp again face (thrower, Integer.toNaturalSaturating total, faces, pending)) kept))
                  pure [RerolledDice dice keeping]
      -- CR 706.1's event for each reroll a kept die carries, once the roll's
      -- own CR 706.6 ignore is done: a die it ignores "never happened", so
      -- neither did its rerolls, and "no abilities trigger because of the
      -- ignored roll"
      -- (docs/decisions/whether-a-reroll-reaches-a-die-before-the-lowest-roll-is-ignored.md).
      --
      -- A reroll rerolls its dice at once, so "whenever you roll one or more
      -- dice" triggers once for it (CR 603.2): one event per `key`, its results
      -- those of the kept dice carrying it, as recordRoll's are. Under
      -- the rerolling player (Pippa, Duchess of Dice's ruling). The planar
      -- die's has no number (CR 901.9d).
      --
      -- Checked against the board the reroll came up on (CR 603.10), which
      -- every die it threw carries (`throwing`), not the board a later
      -- payment left: a Brazen Dwarf sacrificed to pay for a later reroll
      -- still triggers for this one. The scenario
      -- cr-603-10-a-reroll-triggers-a-brazen-dwarf-sacrificed-for-a-later-reroll
      -- proves it.
      --
      -- A coin flipped instead of a reroll (Left) is that coin's own event, and
      -- a reroll's natural result (Left) is its own per die, uncounted.
      --
      -- Beside it, per die, the result "whenever you roll a 6" reads: the face
      -- the reroll came up, as Farideh's reading has it
      -- (docs/decisions/which-result-a-rerolls-trigger-reads.md). The scenario
      -- night-shift-of-the-living-dead-triggers-for-a-6-rerolled-away proves
      -- it.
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
            settled by face landed = Monad.guard numbered *> [(Common.settledResult RollReading.FinalResult sides by face, landed)]
            groups seen entries = case entries of
              [] -> []
              (_, _, Left event, landed) : rest -> (event, landed) : groups seen rest
              (_, Nothing, Right (by, face), landed) : rest -> over landed (rolled by [face]) <> settled by face landed <> groups seen rest
              (_, Just key, Right (by, face), landed) : rest
                | Set.member key seen -> settled by face landed <> groups seen rest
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
                      <> settled by face landed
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
      planarRolled by face = GameEvent.PlanarDieRolled (PlanarDieRolled.MkPlanarDieRolled by face PlanarRollCause.Instruction)
      rethrowOne by = fmap (Maybe.fromMaybe (DoneDie (by, 1, [], [])) . Maybe.listToMaybe) (rethrow by Nothing (1 :: Natural.Type.Natural))
      readBack again natural = if Throw.instead again then maybe natural Event.resultOfFace (Event.faceOfResult natural) else natural
      -- Whether an offer can still go through: a static offer's budget admits
      -- it and its cost is payable, an activation passes the gate a priority
      -- activation takes.
      live gs (payer, stated, kind) = case kind of
        Left offer -> Dice.withinLimit gs payer stated offer && payable gs payer stated (ModifiedRoll.cost offer)
        Right (oid, ability) -> Activatable.activatable payer oid ability gs
      -- CR 118.3, Prompt.ChooseToPay's posture for CR 118.12: a cost the
      -- payer has not the resources to pay fully is not offered. A stated
      -- cost with no object behind it cannot be paid at all -- every
      -- component is paid against the permanent that printed it -- and is
      -- skipped for that reason.
      payable gs payer stated mCost = case (stated, mCost) of
        (_, Nothing) -> True
        (Just oid, Just cost) -> Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) payer oid cost gs
        (Nothing, Just _) -> False
      -- CR 706.2b's SECOND step, once every die is up and every reroll done:
      -- a source other than this instruction offers to move one result up or
      -- down (Night Shift of the Living Dead). After the rerolls, which is
      -- the rule's order, so a result an adjustment moved onto Clam-I-Am's 3
      -- is never offered a reroll. Every result is shown before the choice,
      -- the printed ruling's reading of "after you roll a die", and the answer
      -- names the die.
      --
      -- CR 706.2b's pick, `offeringAll`'s: the roller chooses which standing offer
      -- is put next. An offer TAKEN is spent, since a modifier applies to a
      -- roll once. One declined, or not standing, waits out the rest of this
      -- look and is offered again once another modifier applies, over the
      -- number that left (`waiting`). The budget and the cost are re-read
      -- before each question.
      adjusting results = do
        modifiers <- Dice.modifiersFor controller
        gs <- State.get
        adjustingThrough (fmap (\(stated, offer, amount) -> (payerOf gs stated, stated, (offer, amount))) (Dice.adjustOffers sides modifiers)) [] results
      adjustingThrough offers waiting results = case NonEmpty.nonEmpty results of
        Nothing -> pure results
        Just shown -> do
          gs <- State.get
          let standing (payer, stated, (offer, _)) = Dice.withinLimit gs payer stated offer && payable gs payer stated (ModifiedRoll.cost offer)
              (up, idle) = List.partition standing offers
          picked <- Dice.pickModifier controller (const Nothing) up
          case picked of
            Nothing -> pure results
            Just (chosen@(payer, stated, (offer, amount)), rest) -> do
              let mCost = ModifiedRoll.cost offer
                  passed = adjustingThrough rest (chosen : idle <> waiting) results
              taken <- askPaying Set.empty controller payer stated mCost (State.get >>= \now -> Game.choose (Prompt.AdjustDieRoll (Decide.deciderFor payer now) payer (fmap (\n -> if numbered then Right n else Left (Planechase.faceOf (Integer.toNaturalSaturating n))) shown) amount mCost))
              case taken of
                Nothing -> passed
                Just (index, direction) -> do
                  State.modify' (Dice.spendLimit stated offer)
                  -- FILTERED, NOT TRUSTED: an index past the end shifts
                  -- the first die.
                  let at = if index < List.genericLength results then index else 0
                      shift n
                        | not numbered = n
                        | otherwise = case direction of
                            RollAdjustment.Increase -> n + toInteger amount
                            RollAdjustment.Decrease -> n - toInteger amount
                  adjustingThrough (rest <> idle <> waiting) [] (zipWith (\i n -> if i == at then shift n else n) [0 :: Natural.Type.Natural ..] results)
      -- CR 706.2a's cost, charged between the offer and the modifier's
      -- application: a declined payment leaves the number standing. `ask`
      -- puts the offer, Nothing declining it, and the answer taken is paid
      -- for; `failed` holds the answers already paid for in vain. CR 734.1 / 118.12a: a failed payment is reversed, which returns
      -- the payer to the choice, so the offer is asked again; the same answer
      -- paid the same way failing twice stands as declined (Common.payAgain);
      -- the scenario "CR 734.1 a Monitor Monitor payment that fails is asked
      -- again" proves it.
      --
      -- DuringResolution, payGatePaidBy's moment and for its reason -- the
      -- roll is a resolution being followed -- so the payment is CR 734.1's
      -- own reversible action and the CR 605.3a window it opens is the
      -- payer's to keep.
      --
      -- CR 706.2a's second sentence gives the ROLLER a chance to activate mana
      -- abilities before a modifier with a mana cost applies, beside the
      -- payer's own CR 605.3a window: `rollerWindow`, run ahead of the payment
      -- (docs/synthetic-readings/when-the-rollers-mana-window-opens-for-a-modifier-another-player-pays-for.md).
      -- Where the roller pays, the payment's window is that chance. The
      -- scenario "CR 706.2a the roller gets a mana window before another
      -- player's mana-cost reroll" proves it.
      --
      -- payGateCost's payment, read against no slots and with the bound slots
      -- dropped, which is not an elision: the cost is printed on the
      -- MODIFIER's object, not on the one resolving, so no text of the
      -- resolving object can name what it took, and the modifier's own change
      -- to the die reads no slot. Proved by Parun.DiceSpec's "CR 701.67a a
      -- modifier's waterbend cost is weighed" case.
      askPaying failed roller payer stated mCost ask = do
        answer <- ask
        case (answer, stated, mCost) of
          (Just taken, Just oid, Just cost) -> do
            (paid, answered) <- Throwing.throwingFor Nothing $ do
              rollerWindow runSubgame roller payer cost
              payGateCost runSubgame (PaymentMoment.DuringResolution Seq.empty False) Map.empty (PaymentSubject.ForNeither Nothing ManaNarrowing.none) payer oid cost
            Common.payAgain failed (taken, answered) paid (fmap (const taken)) (\failed' -> askPaying failed' roller payer stated mCost ask)
          _ -> pure answer
      duringRoll natural = Common.withThrowing (showing natural)
      windowCandidates = fmap (\(pid, oid, ability) -> (pid, Just oid, Right (oid, ability))) . windowAbilities
      -- CR 706.2b's first step over several dice at once: a modifier reaching
      -- any number of the dice its payer rolled at the same time, for one
      -- payment (Monitor Monitor, Parun.Types.RerollReach), standing beside
      -- the offers over each die (`offeringAll`). "Dice you rolled": the open
      -- dice whose natural result its payer threw, a reroll's included. Night
      -- Shift's budget (Dice.withinLimit) keeps a spent one out, so a second
      -- Monitor Monitor sees the dice the first left.
      --
      -- One declined is declined over every die it reached, which it is not
      -- asked over again, but a die a later reroll throws is: Monitor
      -- Monitor's ruling has its payer decide "right after you monitor the
      -- result" and not "wait and use it to reroll that die later", and a
      -- reroll is a roll (Pippa, Duchess of Dice's ruling). The scenario
      -- cr-706-2b-monitor-monitor-declined-is-offered-again-over-a-die-thrown-since
      -- proves it.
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
      -- Its payer picks the dice (Prompt.RerollDice), and the picked dice are
      -- rerolled as one roll (`rethrow`) under one event (`recordRerolls`),
      -- the new dice taking the picked places in order, each open to the
      -- offers beside the roll's others and keeping the rerolls the die it
      -- replaces carried. A reroll whose keep waits on its dice (RerolledDice)
      -- sits at the first picked place (SharedDice), the others answering
      -- from it (TakenDie). The scenario
      -- cr-706-2b-a-reroll-of-dice-apart-under-barbarian-class-takes-their-places
      -- proves it.
      rerollingDice already next slots dice payer stated offer reached = case NonEmpty.nonEmpty reached of
        -- Unreachable: `severalOver` offers only a modifier with a die to reach.
        Nothing -> offeringAll already next slots
        Just shown ->
          let declining (index, _) held = case List.genericDrop index dice of
                Right (byNumber, thrower, natural, declined, finish) : _ -> replacingDie index (OpenDie (byNumber, thrower, natural, (payer, stated, Left offer) : declined, finish)) held
                _ -> held
           in do
                let mCost = ModifiedRoll.cost offer
                taken <- askPaying Set.empty payer payer stated mCost $ do
                  now <- State.get
                  chosen <- Game.choose (Prompt.RerollDice (Decide.deciderFor payer now) payer (fmap (showing . snd) shown) mCost)
                  -- FILTERED, NOT TRUSTED: an index past the end is dropped.
                  let kept = Set.filter (< List.genericLength reached) chosen
                  pure (if Set.null kept then Nothing else Just kept)
                case taken of
                  Nothing -> offeringAll already next (Foldable.foldr declining slots reached)
                  Just chosen -> do
                    State.modify' (Dice.spendLimit stated offer)
                    let targets = fmap (fst . List.genericIndex reached) (Set.toAscList chosen)
                        finishes = do
                          index <- targets
                          Right (_, _, _, _, finish) <- take 1 (List.genericDrop index dice)
                          pure finish
                    thrown <- rethrow payer (Just next) (List.genericLength targets)
                    let placed = case (thrown, targets) of
                          ([RerolledDice inner keep], first : others@(_ : _)) -> (first, SharedDice next (RerolledDice inner (fmap (zipWith ($) finishes) . keep))) : fmap (\index -> (index, TakenDie next)) others
                          _ -> zip targets (zipWith finishingSlot finishes thrown)
                    -- The last place first, so each place's index still holds.
                    offeringAll True (next + 1) (Foldable.foldr (uncurry replacingDie) slots placed)
      -- The roll's units again, `flat` cut back to their sizes.
      regroup units flat = case units of
        [] -> []
        unit : rest -> let (here, after) = List.splitAt (Foldable.length unit) flat in here : regroup rest after
      -- CR 706.6: every die is thrown and every face asked for -- an ignored
      -- roll HAPPENED and is only then treated as never having happened -- so
      -- the ignore runs on the results and not on the count -- and could not
      -- run any earlier in any case, the lowest roll not being known until
      -- every die has come up.
      --
      -- A unit of several dice is Krark's Thumb's "flip two coins and ignore
      -- one" carried across by Pokey (Parun.Types.Throw): one of them is kept,
      -- chosen once every die is up, the Thumb's ruling's order -- "you will
      -- know the results of all simultaneous flips before choosing which to
      -- ignore". Through Prompt.ChooseDieResult, CR 706.4's question of which
      -- result to use; elided where they agree, since no board can tell the
      -- answers apart: the same number thrown by the same player with the same
      -- face. Each option is shown with its thrower, the natural results and
      -- coins it carries, and when each reroll it carries was made
      -- (`asOption`), which is what tells apart options reading the same
      -- number, Dice.ignoreLowest's posture.
      -- FILTERED, NOT TRUSTED: an index past the end keeps the first die.
      --
      -- Each die keeps the player who threw its final natural result, which a
      -- Goblin Bookie reroll can make another seat's (Pippa's ruling), so
      -- dice tied for CR 706.6's lowest but thrown by different players are
      -- asked about (Dice.ignoreLowest). Planar dice have no lowest (CR
      -- 901.3a), so all of them tie, told apart by face as well.
      --
      -- `atTop` is whether this is the roll itself or a die `rethrow` rerolls.
      --
      -- Answers, beside each die kept, the face it was thrown with before any
      -- reroll of it and the board once every face was up, for a reroll's event
      -- (`rethrow`); Nothing at the top, whose event is the roll's once every
      -- modifier has applied
      -- (docs/decisions/which-board-a-rolls-trigger-is-checked-against.md).
      -- Carried through the choice and the ignore with the die's rerolls not
      -- yet recorded, so none is read for a die not kept (CR 706.6), and two
      -- dice differing in any are told apart there.
      --
      -- Every die's face is asked for before any die is offered a reroll:
      -- the dice are thrown at once, and Night Shift of the Living Dead's
      -- ruling has the roller "see all the results before deciding", which
      -- Prompt.Rethrow shows them.
      --
      -- `throwing` asks for the faces and opens each die, and `settling`
      -- takes the dice once the offers are done.
      throwing settled = do
        thrownFaces <- traverse (\n -> traverse (const (fmap faceOf (Game.ask (Prompt.RollDie sides)))) [1 .. n]) (Foldable.toList (Throw.units settled))
        landed <- State.gets Trigger.battlefieldCandidates
        pure (thrownFaces, landed, fmap (\face -> opened numbered (Throw.thrower settled) face id) (Foldable.concat thrownFaces))
      settling atTop settled modifierOf thrownFaces landed done = do
        let thrown = regroup thrownFaces done
            faces = fmap (fmap (\face -> if atTop then Nothing else Just (readFace face, landed))) thrownFaces
        -- After the rerolls (`offeringAll`), which is CR 706.2b's order: rerolls are
        -- considered first, and what they leave is the natural result the
        -- instruction's own modifier adds to.
        --
        -- Left unclamped: CR 706.2's result is the number after EVERY
        -- modifier, so a shift from another source applies to this sum as it
        -- stands, negative or not, and only the final figure is clamped below.
        units <- traverse (traverse (\((thrower, natural, rolls, pending), face) -> fmap (\modifier -> ((toInteger natural + modifier, thrower, rolls, pending), face)) modifierOf)) (zipWith zip thrown faces)
        picked <- Traversable.for units $ \dice -> case NonEmpty.nonEmpty dice of
          -- Unreachable: a unit starts at one die and only a scaling that
          -- cannot reach zero resizes it. Defensive: a die of 1.
          Nothing -> pure ((1, Throw.thrower settled, [], []), Nothing)
          Just offered
            | Foldable.all ((== unstamped (NonEmpty.head offered)) . unstamped) (NonEmpty.tail offered) -> pure (NonEmpty.head offered)
            | otherwise -> do
                gs <- State.get
                answer <- Game.choose (Prompt.ChooseDieResult (Decide.deciderFor (Throw.thrower settled) gs) (Throw.thrower settled) Nothing False (fmap (asOption (Throw.thrower settled) (rerollsOf dice)) offered))
                pure (Replacement.at dice answer (NonEmpty.head offered))
        Dice.ignoreLowest (Throw.thrower settled) (\((total, _, _, _), _) -> if numbered then total else 0) (\die -> let ((total, thrower, rolls, pending), face) = unstamped die in (Monad.guard (not numbered) *> Just total, thrower, rolls, pending, face)) (asOption (Throw.thrower settled) (rerollsOf picked)) (Throw.ignored settled) picked
      -- A die without when its rerolls were made, which only `asOption`
      -- reads: the board each came up on and the group it records under are
      -- what a card can tell, and two rerolls alike in both record alike.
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
      -- as natural-result events the face it was thrown with by `by`, the
      -- results it came up and the rerolls it carries, beside a coin's event,
      -- and each reroll it carries as its place among `made`, the rerolls of
      -- the dice offered beside it. Rerolls differing in board or group are
      -- different rerolls, so the places tell apart dice Dice.ignoreLowest's
      -- key does. A planar die's number is no result (CR 901.9d): its events
      -- are the face it shows and each reroll of it.
      asOption by made ((total, thrower, rolls, pending), face) =
        ( Integer.toNaturalSaturating total,
          thrower,
          (if numbered then foldMap (\(came, _) -> [Common.settledResult RollReading.NaturalResult sides by came]) face else [planarRolled thrower (Just (Planechase.faceOf (Integer.toNaturalSaturating total)))])
            <> fmap (uncurry (Common.settledResult RollReading.NaturalResult sides)) rolls
            <> fmap (\(_, _, entry, _) -> either id (\(who, came) -> if numbered then Common.settledResult RollReading.NaturalResult sides who came else planarRolled who Nothing) entry) pending,
          fmap fst (filter (\(_, stamp) -> Foldable.any (\(carried, _, _, _) -> carried == stamp) pending) (zip [1 ..] made))
        )
      -- The offers are begun again only where a throw made at the same time has
      -- changed (Parun.Engine.Throwing.offering). A static offer declined stays
      -- so, Monitor Monitor's ruling having its payer decide "right after you
      -- monitor the result"; an ability activated "any time it makes sense"
      -- (Goblin Bookie) may be activated now
      -- (docs/decisions/whether-an-offer-declined-stands-once-another-throw-changes.md).
      -- The scenario
      -- cr-101-4d-a-reroll-declined-is-offered-again-once-another-player-rerolls
      -- proves it.
      reopened slot = case slot of
        OpenDie (byNumber, thrower, natural, declined, finish) -> OpenDie (byNumber, thrower, natural, filter (\(_, _, kind) -> either (const True) (const False) kind) declined, finish)
        DoneDie _ -> slot
        RerolledDice dice settle -> RerolledDice (fmap reopened dice) settle
        SharedDice key inner -> SharedDice key (reopened inner)
        TakenDie _ -> slot
      shownAs = ThrownBeside.MkThrownBeside controller . fmap ((,) Nothing . showing)
      landedDice thrownFaces landed next slots =
        LandedThrow.MkLandedThrow
          { LandedThrow.showing = shownAs (fmap (either (\(_, number, _, _) -> number) (\(_, _, number, _, _) -> number)) (Foldable.concatMap slotDice slots)),
            LandedThrow.offers = do
              (taken, next', slots') <- offeringAll False next (fmap reopened slots)
              pure (taken, landedDice thrownFaces landed next' slots'),
            LandedThrow.keep = do
              (_, done) <- settledSlots closed Map.empty slots
              kept <- settling True roll perDie thrownFaces landed done
              recordRerolls (foldMap (\((_, _, _, pending), _) -> pending) kept)
              let totals = fmap (\((total, _, _, _), _) -> total) kept
              -- CR 706.6 before the second step: an ignored roll is one "no
              -- effects apply to", so it is not offered for an adjustment.
              pure
                ( shownAs (fmap Integer.toNaturalSaturating totals),
                  do
                    -- CR 107.1b once, on the final figure, after every
                    -- modifier: The Deck of Many Things' natural 3, four cards
                    -- in hand and a shift up is a 0, not a 1 (data/scenarios/dice's
                    -- "CR 706.2 a shift applies to the unclamped sum").
                    results <- fmap (fmap Integer.toNaturalSaturating) (adjusting totals)
                    pure (shownAs results, (results, fmap (\((_, thrower, faces, _), _) -> (thrower, faces)) kept))
                )
          }
  (thrownFaces, landed, dice) <- throwing roll
  pure (landedDice thrownFaces landed (0 :: Natural.Type.Natural) dice)

-- What Parun.Engine.Cost reaches through the Parun.Types.ManaAbilityPerformer
-- parameter: CR 405.6c's other effects of the activated mana ability being paid,
-- CR 605.4a's triggered mana ability, CR 118.12's resolution cost, and the CR
-- 706 roll Pokey, the Scallywagg makes for a cost's coin flip and the planar
-- die's (throwRecorded),
-- and CR 614.11a's settle for a life payment's draws.
--
-- `runSubgame` is CR 730.1a's runner for a subgame either one starts. Only the
-- triggered half can: CR 605.1a's library clause (ManaAbility.movesLibraryCard)
-- keeps an activated ability that plays one off the mana-ability road, and CR
-- 605.1b has no such clause. data/scenarios/game's "CR 605.4a / 730.1b gameplay: a
-- triggered mana ability's subgame winner draws a card" proves the triggered road.
performManaAbility :: Game.Type.Game Result.Result -> ManaAbilityPerformer.ManaAbilityPerformer
performManaAbility runSubgame =
  ManaAbilityPerformer.MkManaAbilityPerformer
    { ManaAbilityPerformer.effects = performManaAbilityEffects runSubgame,
      ManaAbilityPerformer.triggered = performTriggeredManaAbility runSubgame,
      ManaAbilityPerformer.payGate = performManaPayGate runSubgame,
      ManaAbilityPerformer.settle = settleWith runSubgame
    }

-- CR 118.12 on a mana ability's clause, which CR 605.3b gives no stack object:
-- the SOURCE stands in for the resolving one, performManaAbilityEffects'
-- posture. Offered and answered as Parun.Engine.Resolve.payGateAdmits offers a
-- resolving clause's gate, and reusing an answer already recorded for the
-- ordinal a sharing clause names. The seats selected are not bound under
-- Binding.gatePlayers: there is no ability object to bind them on, and no mana
-- ability prints a "they" (MTGJSON's dump of 2026-08-23: Rhystic Cave is the one
-- mana ability with a resolution cost).
performManaPayGate :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> PlayerId.PlayerId -> ClauseIndex.ClauseIndex -> PayGate.PayGate -> Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural)) -> Game.Type.Game (Bool, Map.Map ClauseIndex.ClauseIndex (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural)))
performManaPayGate runSubgame source controller cIdx gate answers = do
  let offerAt = Maybe.fromMaybe cIdx (PayGate.offeredAt gate)
  asked <- maybe (payGatePaid runSubgame source source controller (PayOffer.AtClause (ModeIndex.MkModeIndex 0) cIdx) Map.empty Nothing Set.empty Nothing gate) pure (Map.lookup offerAt answers)
  pure (not (Set.null (Common.branchSelects (PayGate.branch gate) asked)), Map.insert offerAt asked answers)

-- CR 605.4a: apply one triggered mana ability where it stands. CR 605.1b's
-- classification and CR 603.4's intervening "if" are already spent by
-- Parun.Engine.Cost.applyManaTriggers, which is the only caller; this is the
-- resolution half, and it lives here because Parun.Engine.Cost cannot reach
-- applyEffect.
--
-- No stack object, exactly as for the activated mana ability above, so the
-- SOURCE stands in for the resolving one and the slots are stamped rather than
-- read off an object. CR 605.1b leaves no targets to bind, so what the event
-- bound (Parun.Engine.Event.Binding.eventBindings) is the whole environment --
-- Binding.manaSource, which is how Wild Growth's "its controller" names the
-- land rather than the Aura, and Binding.triggerPlayer, Mana Flare's "that
-- player". What one effect binds, a later one reads
-- (runCarrying): Synthetic Wellspring of Legends' subgame winner.
--
-- A SOURCELESS pending trigger cannot arrive: no inherent ability the rulebook
-- states adds mana, and Parun.Engine.Cost gathers only from an object's
-- conditions. Answered by doing nothing rather than by a partial pattern.
--
-- Unprinted: a modal triggered mana ability, which would want the CR 700.2b
-- prompt Engine.placeBorne raises where CR 605.4a leaves no stack object; only
-- a FORCED selection is applied. Parun.CardSpec's "CR 605.1b no card writes a
-- trigger limit or a mode choice on a triggered mana ability" keeps it out of
-- card data.
--
-- CR 605.4a: its resolution is recorded as an activated one's is
-- (GameEvent.ManaAbilityResolved), with the mana it added to every pool, the
-- source's own (CR 106.3): Tyvar the Bellicose beside Nirkana Revenant, the
-- scenario cr-605-4a-tyvar-counts-the-mana-of-a-creature-s-triggered-mana-ability.
performTriggeredManaAbility :: Game.Type.Game Result.Result -> PendingTrigger.PendingTrigger -> Game.Type.Game ()
performTriggeredManaAbility runSubgame pending = case PendingTrigger.source pending of
  TriggerSource.Sourceless -> pure ()
  TriggerSource.OfObject source -> do
    let controller = PendingTrigger.controller pending
        modal = TriggeredAbility.modal (PendingTrigger.ability pending)
        -- Every PRINTED mode is fillable: CR 605.1b's no-target clause leaves
        -- nothing for Target.fillableModes to reject, which is the gate
        -- Engine.placeBorne applies instead. Zipped against the modes themselves
        -- rather than counted through Modal.modeCount, whose Natural predecessor
        -- would underflow on a modeless ability.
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
    -- CR 113.7a / 613.1f: the arms carry what their names mean to this
    -- ability, as performManaAbilityEffects' do. A regression fence: `jq`
    -- over data/cards/ for a triggered ability holding both AddMana and
    -- ArmDelayedTrigger, 2026-11-13, finds only Kari Zev, Crew of Two's
    -- attack trigger, no mana ability; a Mana Flare that drew at the next
    -- upkeep would refute it.
    let carrying = Projection.carryingDelayed (TriggeredAbility.name (PendingTrigger.ability pending)) (Projection.delayedSnapshotOf source gs)
        -- CR 608.2c / 603.5: each clause's printed "if" and "may", the way
        -- Resolve.gateHolds and Resolve.exercises ask them of a stack object.
        -- Snowfall's "may add an additional {U}" and "If that Island is snow"
        -- are the card; its scenarios prove both.
        runClause acc (mi, cIdx, clause) = do
          now <- State.get
          let env = Map.union acc bound
              holds = Foldable.all (Condition.holds (Projection.viewWithLastKnownAnywhere now) (Slots.effectContext now source controller source env (PendingTrigger.bindings pending)) now source) (Clause.condition clause)
          accepted <-
            if not holds
              then pure Nothing
              else case Clause.optionality clause of
                Optionality.Mandatory -> pure (Just Set.empty)
                Optionality.Optional asker _ -> do
                  answers <-
                    Foldable.foldlM
                      ( \made pid -> do
                          asked <- State.get
                          decision <- Game.choose (Prompt.ChooseOptional (Decide.deciderFor pid asked) pid source (ModeInstance.index mi) cIdx made)
                          pure (made |> (pid, decision))
                      )
                      Seq.empty
                      (Common.apnapDecidersOf asker env source source controller now)
                  let yes = Set.fromList (fmap (Recipient.ToPlayer . fst) (filter ((== OptionalDecision.Exercises) . snd) (Foldable.toList answers)))
                  pure (if Set.null yes then Nothing else Just yes)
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

-- CR 405.6c: run some non-mana effects of a mana ability, as
-- Parun.Engine.Cost.tapForManaWith reaches them in printed order.
--
-- CR 605.3b gives the ability no stack object, so the SOURCE stands in for the
-- resolving one, performHandAction's posture.
--
-- CR 608.2c / 608.2d: what one effect binds, a later one reads -- Spectral
-- Searchlight's "Choose a player. That player adds". The ability has no object
-- to hold its slots, so they are threaded: each effect reads the slots handed in
-- and the ones its predecessors bound, and the answer is all of them. What an
-- effect binds lands on the SOURCE (it is the resolving id here), so each slot
-- the effect defines (boundSlots) is cleared there first and read back after:
-- a slot an earlier activation left behind is never mistaken for this one's.
--
-- The amounts its cost's payment bound arrive on Scratch.ambientAmounts
-- (Cost.tapForManaWith); CR 605.1a leaves it no targets to have bound.
--
-- Unprinted: an object of the ability's own to carry the OBJECTS that payment
-- bound; a read of one would fall through to the source PERMANENT's bindings.
-- Parun.AbilitySlotLintSpec's "CR 405.6c no card writes a mana ability whose
-- other effects read an object its cost paid" keeps that read out of card data.
--
-- CR 113.7a / 613.1f: nor has it an object to freeze its source's delayed
-- abilities on, so each arm carries the one its name means to the ability
-- named `reader` (Projection.carryingDelayed). The scenario
-- myr-welder-s-acquired-mana-ability-arms-the-delayed-trigger-of-its-card
-- proves it.
performManaAbilityEffects :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
performManaAbilityEffects runSubgame source reader controller bound effects = do
  gs <- State.get
  -- CR 109.5's "you" is the player who activated the ability, and the reserved
  -- self slot is CR 113.7's source. Both are bound here rather than read off an
  -- object, because there is no ability object carrying them:
  -- Parun.Engine.Activate.activateAbility stamps them for every ability that does
  -- go on the stack.
  --
  -- CR 605.3b: performed as no outer effect (Event.causedBy Nothing), so one
  -- activated while its own permanent's ability resolves causes what it does
  -- as a mana ability, not as that ability (Common.causeOf's `riding`).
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
-- onto `holder` into the slot maps of the next -- the re-read resolveSpellWith
-- makes off the stack object before each effect. PlaySubgame's winner is what a
-- following Draw reads (Synthetic Threshold of Legends), and a group of several
-- objects is carried as their recipients, as Sacellum Godspeaker's revealed
-- cards reach its count (data/scenarios/sacellum-godspeaker-*). `fixed` is unioned in
-- under every instruction; the slots an instruction defines are cleared off
-- `holder` first, so a stale value cannot stand in for one it never bound.
runCarrying :: (Foldable t) => Game.Type.Game Result.Result -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> t (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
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
        applyEffectWith runSubgame holder holder controller env env effect
        after <- State.get
        let carried = Binding.recipientsBySlot (Binding.targetsOf (holderBindings after)) (holderBindings after)
        pure (Map.union (Map.filter (not . Set.null) (Map.restrictKeys carried defined)) bound)
   in Foldable.foldlM run

-- "Activate only any time it makes sense" reaches a die being rolled: Pippa,
-- Duchess of Dice's rulings of 2020-02-29, on the same words ("any die roll,
-- not just yours"; "the result still counts"), and a coin just flipped the same
-- way. No priority falls inside a roll or a flip (CR 117.1, 117.3b), so each
-- ability ActivationRestriction.DuringThrow marks is offered through the gate a
-- priority activation takes (CR 602.5a; Activatable.activatable) and resolves at
-- once, as the ruling needs it to reach the die. CR 706.2b's pick is the
-- roller's, throwSettled's `offeringAll` and reflipWindow's; the order below is
-- only where that pick starts. Parun.CardSpec keeps such an ability to an
-- untargeted Effect.Rethrow, which is what lets Prompt.Rethrow ask for it.
--
-- In APNAP order, and within a player in object order, behind the static
-- offers: the order the roller's pick starts from.
windowAbilities :: GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId, ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
windowAbilities opened =
  do
    pid <- Game.apnapOrder opened
    oid <- Activatable.activationSources pid opened
    ability <- Activatable.abilitiesFor oid opened
    Monad.guard (Foldable.elem ActivationRestriction.Type.DuringThrow (ActivatedAbility.restrictions ability))
    pure (pid, oid, ability)

-- | CR 705.1's coins, every one flipped and none yet read: the window Goblin
-- Bookie's "reflip any coin" is activated in, answering the place of the coin
-- to be flipped again (Parun.Engine.Event.Flip.flipSettled does it), Nothing for
-- none. The flipper picks which standing activation is offered next,
-- throwSettled's `offeringAll` without its static offers, since no printing
-- offers a reflip but this window's; its payer then picks the coin it reaches
-- (CR 608.2d), asked over each of `places` in turn, each question showing
-- every coin (Krark's Thumb's ruling: every simultaneous flip is known
-- first). The scenario
-- coin/cr-705-1-goblin-bookie-reflips-one-of-krark-s-thumb-s-coins-before-the-flipper-keeps-one
-- proves it.
reflipWindow :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Type.Natural] -> Game.Type.Game (Maybe Natural.Type.Natural)
reflipWindow runSubgame flipper faces places = do
  let shown = fmap (fmap ThrowResult.CoinCameUp) faces
      offering offers = do
        standing <- Common.withThrowing (snd (NonEmpty.head shown)) (State.gets (\gs -> filter (\(payer, _, (oid, ability)) -> Activatable.activatable payer oid ability gs) offers))
        picked <- Dice.pickModifier flipper (const Nothing) standing
        case picked of
          Nothing -> pure Nothing
          Just ((payer, _, (oid, ability)), rest) -> do
            reflipped <- asking payer oid ability places
            maybe (offering rest) (pure . Just) reflipped
      asking payer oid ability remaining = case remaining of
        [] -> pure Nothing
        place : later -> do
          gs <- State.get
          answer <- Game.choose (Prompt.Rethrow (Decide.deciderFor payer gs) payer shown place (Just (ActivatedAbility.cost ability)))
          case answer of
            OptionalDecision.Declines -> asking payer oid ability later
            OptionalDecision.Exercises -> do
              let landed = snd . Maybe.fromMaybe (NonEmpty.head shown) $ Maybe.listToMaybe (List.genericDrop place (NonEmpty.toList shown))
              requested <- Common.withThrowing landed $ do
                activated <- activateWhileRolling runSubgame payer oid ability
                after <- State.get
                pure (activated && Scratch.rethrowRequested (GameState.scratch after))
              pure (if requested then Just place else Nothing)
  offers <- State.gets (fmap (\(pid, oid, ability) -> (pid, Just oid, (oid, ability))) . windowAbilities)
  offering offers

-- | Action.RerollShownDie: `payer` takes the reroll the modifier `stated`
-- states on the die permanent `die` (Dice.shownDieRerolls), paying CR 706.2a's
-- cost through payGateCost, and the die's roller rerolls it
-- (Damage.rerollShownDie). A payment that fails leaves the die as it was.
rerollShownDieWith :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
rerollShownDieWith runSubgame payer stated die = do
  gs <- State.get
  Foldable.for_ (Foldable.find (\(s, _, d, _) -> s == stated && d == die) (Dice.shownDieRerolls gs)) $ \(_, offer, _, roller) -> do
    paid <- case ModifiedRoll.cost offer of
      Nothing -> pure True
      Just cost -> do
        rollerWindow runSubgame roller payer cost
        fmap (Maybe.isJust . fst) (payGateCost runSubgame (PaymentMoment.DuringResolution Seq.empty False) Map.empty (PaymentSubject.ForNeither Nothing ManaNarrowing.none) payer stated cost)
    Monad.when paid $ do
      State.modify' (Dice.spendLimit (Just stated) offer)
      Damage.rerollShownDie throwDice runSubgame roller die

-- CR 706.2a's second sentence: a modifier with a mana cost gives the player who
-- ROLLED a chance to activate mana abilities before it applies. A
-- `Cost.payManaWindow` over an EMPTY cost, `Cost.offerAssist`'s posture: a
-- chance to activate and nothing to pay. None where the roller is the payer,
-- whose payment opens their CR 605.3a window anyway, nor where the cost needs no
-- mana (Wall of Fortune's).
rollerWindow :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> PlayerId.PlayerId -> Cost.Type.Cost Keyword.Type.Keyword -> Game.Type.Game ()
rollerWindow runSubgame roller payer cost =
  Monad.when (roller /= payer && maybe False (not . Cost.requiresNoMana) (Cost.Type.mana cost)) $
    Monad.void (Cost.payManaWindow (performManaAbility runSubgame) Set.empty Nothing (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced roller Nothing (\mc -> pure (mc, [])) (ManaCost.MkManaCost []))

-- Activate an ability inside throwDice's or reflipWindow's window and resolve
-- it at once, answering whether it was paid for. The payment is
-- Parun.Engine.Activate.activateAbilityWith's, without the stack object
-- (Cost.announceNonManaActivation, Cost.payNonManaActivation): CR 602.2b's
-- cost, with CR 601.2f's
-- adjustments, charged against the activator's own mana window. Parun.CardSpec
-- keeps these abilities to one untargeted mode and no X, so there is no mode,
-- target or X to announce.
--
-- The effects then run as performManaAbilityEffects runs a mana ability's, the
-- source standing in for the ability object.
--
-- A window opened by an entry's flip (Molten Sentry) falls inside runEntry's
-- loop, so the whole activation runs with the entering permanents held off the
-- battlefield (Common.withEnteringHeldOff, CR 614.12a).
activateWhileRolling :: Game.Type.Game Result.Result -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game Bool
activateWhileRolling runSubgame pid oid ability = Throwing.throwingFor Nothing . Common.withEnteringHeldOff . Event.activating $ do
  before <- State.get
  -- CR 602.2b: recorded with no stack object to name, and under way as such.
  let activation = Game.activationBy AbilityKind.NonManaAbility pid Nothing oid (Just ability)
      cost = ActivatedAbility.cost ability
      gathered = Cost.activationAdjustments Set.empty (AbilityWasActivated.facts activation) pid oid before
      paying = Cost.announcing cost (ActivationRestriction.spendable oid (ActivatedAbility.restrictions ability) before)
  State.modify' (Event.nowActivating activation)
  announced <- Cost.announceNonManaActivation paying 0 pid oid ability gathered before cost
  adjustments <- Cost.announceReductions pid oid before announced gathered
  (payment, manaPayment) <- Cost.payNonManaActivation (const False) (performManaAbility runSubgame) before Nothing paying pid oid ability cost (Cost.totalWith adjustments announced)
  case payment of
    -- CR 734.1: the payment reversed the activation back to `before` itself.
    Payment.Unpaid -> pure False
    -- CR 602.2b: the activation is recorded with no stack object to name, so a
    -- trigger copying "that ability" copies nothing
    -- (docs/decisions/whether-copying-an-activation-that-never-reached-the-stack-copies-anything.md).
    Payment.Paid paidSlots -> do
      State.modify' (ActivationRestriction.recordActivation oid ability)
      State.modify' (ActivationRestriction.logActivation before pid oid (Just ability) AbilityKind.NonManaAbility Set.empty)
      State.modify' (Event.recordEvent (GameEvent.AbilityActivated (Game.activationPaidFor paidSlots activation)))
      State.modify' (Cost.armSpentOnAbility pid (foldMap ManaPayment.units manaPayment) Nothing)
      let modal = ActivatedAbility.modal ability
          every = Set.fromList (fmap fst (zip (fmap ModeIndex.MkModeIndex [0 ..]) (Modal.modeEffects modal)))
          bound =
            Map.fromList
              [ (Binding.triggerSource, Set.singleton (Recipient.ToObject oid)),
                (Binding.you, Set.singleton (Recipient.ToPlayer pid))
              ]
      Foldable.for_ (Modal.forcedSelection every (Modal.Type.selection modal)) $ \selection ->
        Foldable.traverse_ (applyEffectWith runSubgame oid oid pid bound bound) (Modal.modesEffects selection modal)
      pure True

-- CR 101.4: the choices of an instruction Common.announces names, made under
-- `legal` and not acted on, in a state the caller undoes (Common.announcing).
announceWith :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()
announceWith runSubgame resolving source controller effect legal = case effect of
  Effect.PlayerSacrifices payload -> Zones.announceSacrifices resolving source controller legal payload
  Effect.Discard payload -> Zones.announceDiscard resolving source controller legal payload
  _ -> applyEffectWith runSubgame resolving source controller legal legal effect

-- CR 608.2c: a loop body's instructions in written order, each read against what
-- the loop's earlier instructions bound -- a clause re-reads its bindings per
-- instruction (Parun.Engine.Resolve's applyOne), and a body is read the same way
-- over the slots the loop defines, Effect.ForEach's `defined`. The maps handed
-- down win, being CR 608.2b's re-validated targets. Parun.ZoneChangeSpec's Ad
-- Nauseam group proves it: the loss reads the card the body's own move put into
-- the hand.
applyLoopBody :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
applyLoopBody runSubgame resolving source controller legal chosen bodyDefined body =
  let applyOne began effect = do
        defined <- State.gets (\gs -> Map.restrictKeys (Binding.targetsOf (Slots.slotBindings resolving gs)) bodyDefined)
        applyEffectAsOf began runSubgame resolving source controller (Map.union legal defined) (Map.union chosen defined) effect
   in Common.applyClauseEffects resolving source applyOne (Foldable.toList body)

-- The offer itself: who was offered this gate's cost, and which of them paid?
-- CR 118.12's MANDATORY limb is not offered, and that is the rule rather than an
-- elision -- it asks whether the player "started to pay", so a mandatory cost the
-- payer can afford leaves nothing to choose, and CR 118.3 is asked first so an
-- unpayable one takes the "can't" branch with no prompt either.
--
-- Narrowed by `announcedOnly` to the seats that announced this branch of a CR
-- 608.2d pair, where the clause is one: the offer belongs to the players who
-- took it, so Worms of the Earth's sacrifice is offered to nobody who announced
-- its damage instead.
--
-- CR 101.4's APNAP order over the players the reference names, which is what
-- `apnapDecidersOf` imposes, each told which option and objects the payers
-- before them paid with (CR 101.4b, Common.payerAnswerOf), at ChooseCost and
-- ChooseToPay and in the ChooseSacrifices and ChooseDiscard their own payment
-- raises (Common.takenBy). Nothing a payer chose has happened when the next is
-- asked, since each rehearsal is undone (CR 101.4a's hidden card stays
-- hidden). Parun.ResolveSpec's "CR 101.4b a later opponent is told" and "CR
-- 101.4b a later payer's sacrifice prompt" cases prove it. Only then does every payment
-- happen, made again from its answers, and two or more are ONE event: the
-- "then the actions happen simultaneously" of CR 101.4 and Perforating
-- Artist's ruling, which CR 603.10a's look-back reads. The scenarios
-- named perforating-artist prove both. A payment the others have since made fail
-- asks its payer again (payAgain), as a teammate's life payment can
-- (payRehearsed's CR 810.9b scenario). A lone payment's staying outside the
-- bracket is a fence.
--
-- The mana windows are not in the event: CR 605.3a's activations come before
-- the payment they are for (CR 601.2g's order), so every payer's window
-- closes, in APNAP order, before any payment is made (Cost.payReadingThen), and
-- a creature Ashnod's Altar sacrificed for mana dies apart from another
-- payer's. The scenario
-- cr-605-3a-each-altar-sacrifice-paying-for-rhystic-tutor-is-its-own-event
-- proves it.
--
-- A player the reference names who has LEFT the game stays in this list and is
-- answered unpaid by payGatePaidBy, CR 800.4f.
--
-- CR 118.12 / 118.12a: the payment is caused by the spell or ability resolving
-- (Event.causedBy; Tamiyo, Collector of Tales' ruling of 2019-05-03). The
-- scenario ajanis-last-stand-makes-an-avatar-discarded-to-an-opponents-painful-quandary
-- proves it.
--
-- A Jointly gate (Parun.Types.PayerGrouping) is one offer to the players named
-- as a team: jointOffer settles it into each sharer's own mandatory share, and
-- those shares are paid as above. Every player named still playing answers
-- the team's answer.
--
-- `consequence` is what follows from the answers, where it is carried out here
-- rather than by the caller (Common.joinsPayments, Common.announces), which no
-- Jointly gate has.
payGatePaid :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> PayOffer.PayOffer -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe (Set.Set PlayerId.PlayerId) -> Set.Set PlayerId.PlayerId -> Maybe (Consequence.Consequence (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))) -> PayGate.PayGate -> Game.Type.Game (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))
payGatePaid runSubgame resolving source controller offer legal announced committed consequence gate =
  let mandatory g = g {PayGate.obligation = PayObligation.Mandatory}
   in caused resolving source controller $ do
        gs <- State.get
        let named = Common.announcedOnly announced (Common.apnapDecidersOf (PayGate.payer gate) legal resolving source controller gs)
        case PayGate.grouping gate of
          -- A COMMITTED payer (Parun.Engine.Resolve.chosenBranch) already chose to
          -- pay when they announced the branch, so their offer is CR 118.12's
          -- mandatory limb: paid when CR 118.3 allows, and not asked.
          PayerGrouping.Severally ->
            payOffers runSubgame resolving source controller offer legal consequence gate (fmap (\payer -> (payer, if Set.member payer committed then mandatory gate else gate)) named)
          PayerGrouping.Jointly -> do
            let team = filter (\x -> Foldable.elem x (Game.stillPlaying gs)) named
            shares <- jointOffer resolving source controller offer legal committed gate team
            paid <- maybe (pure Map.empty) (payOffers runSubgame resolving source controller offer legal Nothing gate) shares
            let together = Maybe.isJust shares && Foldable.all Maybe.isJust paid
            pure (Map.fromList (fmap (\payer -> (payer, Nothing)) named <> fmap (\payer -> (payer, if together then Just (Maybe.fromMaybe 0 (Monad.join (Map.lookup payer paid))) else Nothing)) team))

-- payGatePaid's offers made, each payer with the gate offered to them, in the
-- order given (CR 101.4's APNAP order); `gate` is the offer as printed, whose
-- PayGate.marks the source performs once anybody pays. `consequence` is
-- payGatePaid's, run after the offer where it is one player's: a lone payer
-- either pays or does not, so there is no payment for it to join and no later
-- player to choose ahead of, and what triggers on not paying still finds the
-- source its sacrifice takes (Thought Lash).
payOffers :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> PayOffer.PayOffer -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe (Consequence.Consequence (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))) -> PayGate.PayGate -> [(PlayerId.PlayerId, PayGate.PayGate)] -> Game.Type.Game (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural))
payOffers runSubgame resolving source controller offer legal consequence gate offers = do
  gs <- State.get
  let offerTo payer = Maybe.fromMaybe gate (List.lookup payer offers)
      several = Foldable.length offers > 1
      answerOf (plan, chose) = Common.declinedWith (ChosenAhead.picked chose) (Common.payerAnswerOf gs plan)
      -- A player who does not pay then chooses for what follows, as "they".
      rehearse earlier payer = do
        plan <- payGatePaidBy runSubgame resolving source controller offer (fmap (fmap answerOf) earlier) legal payer (offerTo payer)
        chose <- case consequence >>= Consequence.announce of
          Just choose
            | several && Maybe.isNothing (snd plan) -> Common.announcing gs (Common.takenBy (fmap (fmap answerOf) earlier)) choose [Map.insert Binding.gatePlayers (Set.singleton (Recipient.ToPlayer payer)) legal]
          _ -> pure []
        pure (plan, Maybe.fromMaybe Common.nothingAnnounced (Maybe.listToMaybe chose))
      -- Each payer's answer carries the option the payment was made with
      -- (Common.payGateOption), against the options the rehearsal offered.
      --
      -- Unprinted: a branch or mark naming that option here, off a loop's
      -- per-member offer; Parun.CardSpec's "CR 118.12 no card names the option
      -- paid outside a loop's per-member offer" keeps it out of card data.
      optionOf payer attempts = case Seq.viewr attempts of
        _ :> (_, cost, _) -> Common.payGateOption (snd (Common.gateCostOf resolving source controller legal (offerTo payer) gs)) cost
        Seq.EmptyR -> 0
      answeredBy made = fmap (\(payer, ((attempts, bound), _)) -> (payer, bound, optionOf payer attempts)) (Foldable.toList made)
      outcomesOf made = Map.fromList (fmap (\(payer, bound, option) -> (payer, option <$ bound)) (answeredBy made))
      -- PayGate.marks: the source performs each outcome's act. IfPaid once anybody
      -- has paid (CR 702.30a's echo cost, Shah of Naar Isle), carrying the mana
      -- every payer spent (Binding.paidMana): CR 702.24a's cumulative upkeep, whose
      -- payment Balduvian Fallen counts -- and every player who paid, Hibernation's
      -- End's "whenever you pay". IfNotPaid for the players who did not pay, before
      -- the clause's sacrifice, so CR 603.10's board still holds the source: Heart
      -- of Bogardan's "when a player doesn't pay".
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
        State.modify' (Common.foldPaid resolving paid)
        Foldable.for_ (Map.toAscList (PayGate.marks gate)) $ \(branch, action) ->
          Monad.unless (Foldable.null (selected branch)) (State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed action source Nothing (spentOn branch) (selected branch) Nothing))))
      -- The choices are what the consequence asks first, in the order given.
      perform made act = Replay.replaying (Foldable.concatMap (ChosenAhead.answers . snd . snd) made) (Consequence.perform act (outcomesOf made))
      inside = Monad.mfilter (\act -> several && Consequence.joins act) consequence
  made <- payRehearsed runSubgame source (\payer -> Common.gateSubject resolving (offerTo payer) gs) False False rehearse (fmap (\act made -> settleUp made *> perform made act) inside) (fmap fst offers)
  Monad.when (Maybe.isNothing inside) (settleUp made)
  -- CR 118.12 / 608.2c: a payment is an action too, and what it ended is over
  -- before the clause it is for. Braids, Arisen Nightmare's scenario
  -- braids-arisen-nightmare-s-opponent-may-sacrifice-the-creature-her-sacrifice-returned
  -- proves it.
  Common.observeAction (settleWith runSubgame) (Just resolving)
  State.modify' Trigger.fileBoards
  Monad.when (Maybe.isNothing inside) (Foldable.for_ consequence (perform made))
  pure (outcomesOf made)

-- CR 805.2 / 118.12: a Jointly gate's one offer to `team`, the players it
-- names still playing, in APNAP order, as each sharer's mandatory share of the
-- cost; Nothing when the team does not pay. The team answers through its
-- primary player, to whom CR 805.2 gives a team's unsettled choice: whether to
-- pay (Prompt.ChooseToPay, unless the cost is mandatory or every player
-- committed to it) and which permanents, from everything any of the team
-- controls matching the cost -- the rulings of My Forces Are Innumerable and
-- Bow to My Command, "may be controlled by different teammates".
--
-- A sacrifice's permanents are picked by Prompt.ChooseSacrifices, elided where
-- the count leaves no choice; a total-power tap's by
-- Prompt.ChooseForTotalPower, never elided (Cost.pay's posture), the total
-- being the team's. Each controller then sacrifices (CR 701.21a) or taps
-- their own: a share is the gate's component narrowed to the picked
-- permanents they control, exactly that many, which Cost.pay takes without
-- asking again, and payOffers makes the shares one event. CR 118.3 first: a
-- team controlling too few, or too little power, between them is not asked.
-- CR 734.1, payGatePaidBy's posture: an answer outside the offer, or one short
-- of the count or the total, is reversed and the team asked again
-- (Common.payAgain); the same answer twice stands as declined. The scenario
-- bow-to-my-command-a-total-power-of-7-is-reversed-and-the-team-asked-again
-- proves it.
--
-- A cost Common.jointComponent refuses, or a choice of costs, is offered to
-- nobody; Parun.CardSpec's "no card writes a joint offer the team cannot
-- split" keeps both out of card data.
jointOffer :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> PayOffer.PayOffer -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set PlayerId.PlayerId -> PayGate.PayGate -> [PlayerId.PlayerId] -> Game.Type.Game (Maybe [(PlayerId.PlayerId, PayGate.PayGate)])
jointOffer resolving source controller offer legal committed gate team = do
  gs <- State.get
  let (slots, options) = Common.gateCostOf resolving source controller legal gate gs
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
                      decision <- if forced then pure PaymentDecision.Pays else Game.chooseRestarting (Common.restartingOffer gate) (Prompt.ChooseToPay decider asker resolving offer option Seq.empty)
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
              -- None from a member this resolution can't cause to sacrifice
              -- (Tamiyo, Collector of Tales).
              let pools = fmap (\payer -> (payer, Common.causable CausedAct.Sacrifice payer resolving source controller gs (Replacement.sacrificeCandidates (Just payer) slots payer (Just source) criterion gs))) team
                  pool = Foldable.concatMap snd pools
                  part picked = CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed (Natural.length picked))) (Filter.Type.And [criterion, among picked]) Set.empty)
              offered (Natural.length pool >= n) $ do
                chosen <-
                  if n == 0 || Natural.length pool <= n
                    then pure (Set.fromList (List.genericTake n pool))
                    else Game.choose (Prompt.ChooseSacrifices decider asker source pool n Seq.empty)
                pure
                  ( chosen,
                    if Set.isSubsetOf chosen (Set.fromList pool) && Natural.length chosen == n
                      then Just (split pools part chosen)
                      else Nothing
                  )
            CostComponent.TapForTotalPower (TapForTotalPower.MkTapForTotalPower n criterion keyword TotalPowerAct.Tap) -> do
              let pools = fmap (\payer -> (payer, filter (\c -> Projection.controllerOf c gs == Just payer) (Cost.tapCandidates slots payer source criterion gs))) team
                  powers = do
                    (payer, mine) <- pools
                    c <- mine
                    pure (c, Cost.tapPower keyword payer source c gs)
                  total picked =
                    Foldable.sum
                      (fmap snd (filter (\(c, _) -> Set.member c picked) powers))
                  part picked = CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed (Natural.length picked)) (Filter.Type.And [criterion, among picked]) Nothing TapState.Tapped)
              offered (Foldable.sum (fmap (max 0 . snd) powers) >= toInteger n) $ do
                chosen <- Game.choose (Prompt.ChooseForTotalPower decider asker source TotalPowerAct.Tap powers n)
                pure
                  ( chosen,
                    if Set.isSubsetOf chosen (Set.fromList (fmap fst powers)) && total chosen >= toInteger n
                      then Just (split pools part chosen)
                      else Nothing
                  )
            _ -> pure Nothing
    _ -> pure Nothing

-- CR 118.12a over CR 608.2f's loop: the members whose ForEach.payGate branch
-- selects anybody, in the loop's own order. Each member is its own offer, read
-- through the loop's slot, so a payment for one member buys nothing for
-- another. CR 101.4: every payer answers all of their offers, one per member,
-- before the next payer in APNAP order answers theirs -- Killing Wave's and
-- Whirlwind Denial's rulings -- and is told what the payers before them
-- answered for THAT member, or for their own offer where the members are the
-- payers (CR 101.4b). Affordability is of everything the
-- payer has agreed to so far (CR 118.3), plus the life their teammates sharing
-- a total have agreed to pay (CR 810.9b): the scenario "CR 810.9b Killing Wave
-- caps two teammates' payments at the team's life total" proves it. So are the
-- cards the payers before them agreed to have someone draw (Cost.drawPart), CR
-- 121.2b: data/scenarios/decoy-gambit proves it.
--
-- Unprinted: a loop's offers having different players draw, whose slot is read
-- for the later member alone.
--
-- Each payer pays everything they agreed to as ONE payment (Cost.together), and
-- every payer's is one event once all have chosen what they pay with
-- (payRehearsed), CR 101.4's "Then the actions happen simultaneously" -- but
-- for an offer of mana alone, paid in turn: Killing Wave paid for
-- three creatures is one loss of 3X life, not three. A payer whose combined
-- payment fails has paid for none of them, and is asked again (CR 734.1,
-- payAgain): the scenario "CR 734.1 a Spirit owner whose payment for Cut the
-- Tethers fails is asked again" proves it. No body runs until every payment
-- is made, and what the payments bound is folded on first (foldPaid). Proved
-- by Parun.ResolveSpec's "an offer per member" group, whose Exquisite Blood case
-- counts the life-loss events.
--
-- A loop over numbers (CR 608.2c) offers the same way, one offer per number
-- (numberOffers), the players each number's branch selects handed back for the
-- body: Rottenmouth Viper's opponents answer once per blight counter each. The
-- scenario rottenmouth-viper-each-opponent-makes-every-choice-before-the-next
-- proves the order.
--
-- Unprinted: a loop over numbers whose gate reads the loop's number, which no
-- offer binds; Parun.EffectLintSpec's "no pay-gated ForEachNumber's gate reads
-- its number" keeps it out of card data.
memberOffers :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe (Consequence.Consequence [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> [Recipient.Recipient] -> PayGate.PayGate -> Game.Type.Game [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]
memberOffers runSubgame resolving source controller slot legal =
  loopOffers runSubgame resolving source controller PayOffer.ForMember (\member -> Map.insert slot (Set.singleton member) legal)

numberOffers :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Consequence.Consequence [(Natural.Type.Natural, (Set.Set PlayerId.PlayerId, [Response.Response]))] -> [Natural.Type.Natural] -> PayGate.PayGate -> Game.Type.Game ()
numberOffers runSubgame resolving source controller legal consequence numbers gate =
  let selecting = filter (not . Set.null . fst . snd) . fmap (fmap (Bifunctor.first (Common.branchSelects (PayGate.branch gate))))
   in Monad.void (loopOffers runSubgame resolving source controller PayOffer.ForNumber (const legal) (Just consequence {Consequence.perform = Consequence.perform consequence . selecting}) numbers gate)

-- Each member with its offer's answers (Common.branchSelects' reading) and what
-- its payer chose for the body in answering (ChosenAhead.ChosenAhead), the offer made
-- under the map `legalFor` gives it. `consequence` is the body, run here once
-- every answer is in, in the payments' own event or after it. A lone payer
-- chooses for it as it runs: Read the Runes' discards follow its sacrifices.
--
-- Unprinted: several payers of one member's offer whose body asks one of them to
-- choose, who chooses as the body runs. Parun.CardSpec's "CR 101.4 no per-member
-- offer leaves its shape to the engine" keeps it out of card data.
--
-- Unprinted: a gate reading what an earlier loop bound for the member
-- (Binding.perMember), which the offer does not put in scope;
-- Parun.EffectLintSpec's "no pay-gated ForEach's gate reads an earlier
-- loop's per-member amount" keeps it out of card data.
loopOffers :: (Eq member) => Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> (member -> PayOffer.PayOffer) -> (member -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)) -> Maybe (Consequence.Consequence [(member, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> [member] -> PayGate.PayGate -> Game.Type.Game [(member, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]
loopOffers runSubgame resolving source controller offerOf legalFor consequence members gate = do
  gs <- State.get
  let payersOf member = Common.apnapDecidersOf (PayGate.payer gate) (legalFor member) resolving source controller gs
      offeredTo payer = filter (Foldable.elem payer . payersOf) members
      payers = filter (not . Foldable.null . offeredTo) (Game.apnapOrder gs)
      agreedIn entries = do
        (_, (Just taken, _)) <- Foldable.toList entries
        pure taken
      -- A loop over players offering each their own payment: the members differ,
      -- but the offer is the same one.
      ownOffer payer member = offerOf member == PayOffer.ForMember (Recipient.ToPlayer payer)
      agreeOne earlier payer entries member = do
        (slots, options) <- State.gets (Common.gateCostOf resolving source controller (legalFor member) gate)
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
        agreed <- Common.payGateAgreed resolving source controller (offerOf member) (Seq.fromList told) payer gate slots owed options
        pure (entries |> (member, (fmap ((,) slots) agreed, Common.nothingAnnounced)))
      -- One payer's offers all answered, then paid as one payment. A failed one
      -- asks them all again (CR 734.1, payAgain).
      rehearse earlier payer =
        let moment = PaymentMoment.DuringResolution (Common.takenBy (fmap (fmap (Common.payerAnswerOf gs . fst)) earlier)) True
            attempt tried failed = do
              entries <- Foldable.foldlM (agreeOne earlier payer) Seq.empty (offeredTo payer)
              case NonEmpty.nonEmpty (agreedIn entries) of
                Nothing -> pure ((tried, Nothing), entries)
                Just agreed -> do
                  -- One payment for every member agreed to, so its slots hold
                  -- them all (Cost.pickedBy).
                  let slots = Map.unionsWith Set.union (fmap fst (NonEmpty.toList agreed))
                      cost = Cost.together (fmap snd agreed)
                  -- One that only has someone draw is made once every payer has
                  -- chosen, so the drawer isn't asked before then (payRehearsed).
                  (bound, answers) <-
                    if Cost.onlyDraws cost
                      then pure (Just Map.empty, [])
                      else payGateCost runSubgame moment slots (Common.gateSubject resolving gate gs) payer source cost
                  let attempts = tried |> (slots, cost, answers)
                  Common.payAgain failed (slots, NonEmpty.toList (fmap snd agreed), answers) bound (\paid -> ((attempts, paid), entries)) (attempt attempts)
         in attempt Seq.empty Set.empty >>= choosing earlier payer
      -- Then the payer chooses for the body of each of their members left unpaid,
      -- on the board the event begins on: this payer's where payments are made
      -- in turn.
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
      optionsFor member = snd (Common.gateCostOf resolving source controller (legalFor member) gate gs)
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
      settleUp made = State.modify' (Common.foldPaid resolving (Foldable.foldr Binding.mergePaid Map.empty (Maybe.mapMaybe (snd . fst . snd) (Foldable.toList made))))
  made <- payRehearsed runSubgame source (const (Common.gateSubject resolving gate gs)) manaAlone True rehearse (fmap (\act made -> settleUp made *> Consequence.perform act (answersOf made)) joined) payers
  Monad.when (Maybe.isNothing joined) (settleUp made)
  -- CR 118.12 / 608.2c: payOffers' reading, the payments over before the body.
  -- The scenario
  -- cr-610-3-read-the-runes-discards-to-the-megrim-its-sacrificed-banishing-light-held
  -- proves it. The board filed (CR 603.4) is a regression fence: no test reads
  -- an intervening "if" off it.
  Common.observeAction (settleWith runSubgame) (Just resolving)
  State.modify' Trigger.fileBoards
  Monad.when (Maybe.isNothing joined) (Foldable.for_ consequence (\act -> Consequence.perform act (answersOf made)))
  pure (answersOf made)

-- CR 101.4 / 608.2e: `payers`, in the order given, each choose and then all pay.
-- `rehearse` asks one payer and makes their payment, told what the payers
-- before them did; it is undone, so nobody chooses against another's payment
-- (CR 101.4a), but it was asked (Game.rollBackTo). Then each payment is made
-- again from its answers, as ONE event judged on the one board it began on
-- (Event.asPartOf): a lone payer's too where the offers are a loop's
-- (`looped`), whose parts nobody orders. One the others have since made fail
-- asks its payer again (payAgain). `payOffers` and `loopOffers` share it, each
-- keeping what it needs of a payer's answers in `x`.
--
-- `joined` runs last inside that event, on the payments made: what follows from
-- not paying, where it is no later action (Common.joinsPayments). The scenarios
-- rottenmouth-viper-s-life-loss-is-one-event-with-the-sacrifices and
-- killing-wave-s-payments-and-sacrifices-are-one-event prove it.
--
-- CR 605.3a's mana windows run ahead of the bracket (CR 601.2g): the attempt a
-- payer paid with is replayed up to its window's close, and every failed one
-- whole, in APNAP order, before any payment is made, so a later payer's window
-- opens on the board a reversal left: the scenario
-- cr-734-1-an-elf-a-failed-payer-takes-back-still-counts-for-a-later-payer-s-priest-of-titania
-- proves it. A payment that fails once
-- others are made reverses only its own payer's actions (CR 734.1); the scenarios
-- cr-734-1-a-later-payer-s-failed-sacrifice-to-perforating-artist-leaves-an-earlier-discard-made
-- and
-- cr-810-9b-a-teammate-s-dash-hopes-payment-the-shared-life-can-t-cover-leaves-the-first-made
-- prove it.
--
-- Payments that only have someone draw (Cost.onlyDraws) are no such event: cards
-- are drawn one at a time (CR 121.2), so they are made in turn, once every
-- payer has chosen, each on the board the one before left (Decoy Gambit's ruling
-- of 2020-04-17). The scenarios
-- cr-101-4-you-draw-only-once-every-opponent-has-chosen and
-- cr-121-2-each-draw-for-an-opponent-is-its-own-event prove it.
--
-- `inTurn` keeps each payment as it is rehearsed: a loop's offer of mana alone,
-- Whirlwind Denial's ruling (2020-01-24), "then pays that amount. Then each
-- other opponent in turn order does the same", read for every such loop:
-- docs/decisions/whether-a-loops-mana-payments-are-made-in-turn.md. The scenario
-- whirlwind-denial-an-opponent-pays-before-the-next-one-chooses proves it.
payRehearsed :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> (PlayerId.PlayerId -> PaymentSubject.PaymentSubject) -> Bool -> Bool -> (Seq.Seq (PlayerId.PlayerId, ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)) -> PlayerId.PlayerId -> Game.Type.Game ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)) -> Maybe (Seq.Seq (PlayerId.PlayerId, ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)) -> Game.Type.Game ()) -> [PlayerId.PlayerId] -> Game.Type.Game (Seq.Seq (PlayerId.PlayerId, ((Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)), x)))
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

-- One player's answer to one gate. The cost is the PRINTED one with CR 107.3's X
-- resolved (`announcedXOn`, or PayGate.x's chosen value) and then multiplied by the gate's "for each"
-- (PayGate.perEach), and that pair of rewrites is what every reader below
-- sees -- CR 118.3's affordability test, the prompt the payer is shown, and the
-- payment itself -- so none of them can disagree about what is owed.
--
-- The multiplier is read HERE rather than once for the whole gate, so a payer
-- asked again (payAgain) is measured against the board they face.
--
-- Measured against the RESOLUTION, not against the payer: the context is the
-- resolving controller's (`effectContext`, never Filter.contextFor), so
-- Rakshasa's Disdain's "for each card in your graveyard" counts the
-- graveyard of the player who cast it while the payer is the targeted spell's
-- controller. The quantity is evaluated against the ability's SOURCE through
-- `effectViewOf`, so CR 113.7a's last known record answers for a source that has
-- already left, with the announcement id CR 601.2b stamped on the RESOLVING
-- object -- Resolve.Slots' TopOfLibrary depth is the same pair. An unevaluable
-- or negative count is zero copies (CR 107.2, 107.1b). Whether such an ability should
-- be offering anything at all is its own text's business: rule 702.24a's
-- intervening "if" is what stops it (CR 603.4), proved at
-- Parun.KeywordTriggerSpec's "a Unicorn murdered in response".
--
-- CR 800.4f, asked BEFORE CR 118.3 and before the offer: a payer who has left
-- the game does not pay, and is not asked whether to. That is an answer of False
-- and not a removal from payGatePaid's map, because CR 118.12a's rewriting makes
-- "unless" mean "if they don't, [do something]" and an unpaid cost is exactly
-- what selects that limb -- rule 702.21a's ward counters the spell.
--
-- It cannot ride the CR 118.3 test beneath it. A departed player keeps their
-- CR 102.1 row, so an affordability question asked of their life total or their
-- last known board can still answer yes. Ward is the reachable case: rule
-- 702.21a targets nothing, so CR 608.2b never empties Binding.targetingObject
-- and the trigger resolves after the targeter has gone, with
-- Binding.triggerPlayer naming them still.
-- data/scenarios/departure's "CR 800.4f a departed player is not offered a ward cost,
-- and does not pay it" proves this arm.
--
-- CR 800.4g is the same situation for a choice that is NOT a payment, and the
-- opposite answer: the controller of the object picks another player to make it,
-- which Parun.Engine.Resolve.Common.askedChooser does. Not here -- a cost is the
-- whole of what this function asks about.
--
-- The answer is each attempt at the payment, the slots and cost it was made
-- against and how it was answered (payGateCost's record), for payGatePaid to make
-- again, and what the last one bound, if it was paid. A failed attempt counts: a
-- mana ability the payer kept stands (CR 734.1).
payGatePaidBy :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> PayOffer.PayOffer -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> PayGate.PayGate -> Game.Type.Game (Seq.Seq (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), Cost.Type.Cost Keyword.Type.Keyword, [Response.Response]), Maybe (Map.Map SlotName.SlotName Binding.Type.Binding))
payGatePaidBy runSubgame resolving source controller offer earlier legal payer gate =
  let -- CR 734.1 / 118.12a: a payment that fails is reversed, which returns the
      -- payer to the choice, so they are asked again (payAgain).
      attempt tried failed = do
        (slots, options) <- State.gets (Common.gateCostOf resolving source controller legal gate)
        agreed <- Common.payGateAgreed resolving source controller offer earlier payer gate slots Nothing options
        case agreed of
          Nothing -> pure (tried, Nothing)
          Just cost -> do
            subject <- State.gets (Common.gateSubject resolving gate)
            (paid, answered) <- payGateCost runSubgame (PaymentMoment.DuringResolution (Common.takenBy earlier) False) slots subject payer source cost
            let attempts = tried |> (slots, cost, answered)
            Common.payAgain failed (cost, answered) paid ((,) attempts) (attempt attempts)
   in attempt Seq.empty Set.empty

-- CR 118.3 / 118.12: Effect.PayAny's "any amount of mana", "of {R}" or
-- "{1}{W} any number of times" (Common.manaUnitsCost) paid during resolution through payGateCost, whether it
-- went through and the answers it was given (payAgain).
payManaUnits :: Game.Type.Game Result.Result -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> PlayerId.PlayerId -> ManaCost.ManaCost -> Natural.Type.Natural -> Game.Type.Game (Bool, [Response.Response])
payManaUnits runSubgame legal source payer unit n =
  fmap (Bifunctor.first Maybe.isJust) (payGateCost runSubgame (PaymentMoment.DuringResolution Seq.empty False) legal (PaymentSubject.ForNeither Nothing ManaNarrowing.none) payer source (Common.manaUnitsCost unit n))

-- The payment of a cost the payer agreed to, against `source` (CR 113.7a): the
-- slots it bound when it was paid (foldPaid), Nothing when it was not, and the
-- answers the payment was given (payAgain). Its prompts tell the payer what the
-- earlier payers of the offer took (its `moment`, PaymentMoment.DuringResolution).
payGateCost :: Game.Type.Game Result.Result -> PaymentMoment.PaymentMoment -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName Binding.Type.Binding), [Response.Response])
payGateCost runSubgame moment slots subject payer source cost = Replay.recording (($ []) =<< payGateCostThen runSubgame moment slots subject payer source cost)

-- `payGateCost` unrecorded and split at its mana window (Cost.payReadingThen),
-- payGatePaid's two halves.
payGateCostThen :: Game.Type.Game Result.Result -> PaymentMoment.PaymentMoment -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Game.Type.Game ([ManaWindow.ManaWindow] -> Game.Type.Game (Maybe (Map.Map SlotName.SlotName Binding.Type.Binding)))
payGateCostThen runSubgame moment slots subject payer source cost = do
  gs <- State.get
  -- CR 118.13b: a symbol payable in multiple ways is announced by the
  -- PAYER "immediately before they pay that cost" -- after CR 118.12's
  -- "may" above, since what is announced is how to pay a cost already
  -- chosen, and before the mana window Cost.pay opens.
  --
  -- CR 601.2f's totalling is `pure`, which is the identity in the list
  -- applicative `Cost.announce` measures through: parun gathers cost
  -- adjustments for a SPELL (Cast.castSpell) and for an ACTIVATION
  -- (Activate.activateAbility) and nowhere else, and `Cost.pay` below
  -- applies none of its own, so the announced cost IS the cost that will
  -- be paid. A card that reduced a CR 118.12 cost would be the one to
  -- refute that, and `data/cards/` prints none. That also keeps the offer
  -- exactly as permissive as `Cost.canPay` above, which enumerates the
  -- same CR 601.2b nonhybrid equivalents through Mana.resolutions --
  -- so no route Mana.announce offers is one the gate refused, and its
  -- no-payable-route fallback stays unreachable from here. CR 701.67a's
  -- taps are folded into the totalling for the same reason, Activate's
  -- `substitutedManas` posture: the gate weighs them too.
  -- Discarded, Activate's reason: rule 702.150a asks about a spell's own
  -- cost, not about a cost paid during a resolution (CR 118.13b).
  (announced, _, _) <- Cost.announce subject ManaSpending.AsProduced payer source (Cost.substitutedManas (Cost.statedSubstitutions (Cost.Type.components cost) slots payer source gs) pure) cost
  -- DuringResolution: rule 118.12's cost is paid as the spell or ability
  -- resolves, so its events keep the resolution's cause (Cost.payComponent).
  -- CR 734.1's reversal base: rule 118.12's payment IS the whole of
  -- the action that can fail, so the state it begins in is where a
  -- failure returns to and the CR 605.3a window is the payer's to keep
  -- (Cost.pay). Taken after the announcement above, which writes no
  -- state of its own.
  began <- State.get
  settle <- Cost.payReadingThen slots (performManaAbility runSubgame) began moment subject ManaSpending.AsProduced payer source announced
  pure (fmap (fmap (\outcome -> case outcome of Payment.Paid bound -> Just bound; Payment.Unpaid -> Nothing)) settle)
