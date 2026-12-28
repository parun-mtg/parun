{-# LANGUAGE Safe #-}

module Parun.Engine.Cast where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import Data.List ((\\))
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), (<|))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Carry as Event
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.SplitSecond as SplitSecond
import qualified Parun.Engine.Sticker as Sticker
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastAs as CastAs
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaPayment as ManaPayment
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.OptionalCostSource as OptionalCostSource
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Payment as Payment
import qualified Parun.Types.PaymentMoment as PaymentMoment
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayBudget as PlayBudget
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.Splice as Splice
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.VariableChoice as VariableChoice
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.XConfinement as XConfinement
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZonePermission as ZonePermission
import qualified Parun.Types.ZoneScope as ZoneScope

-- CR 117.1a's second sentence: the window a NONINSTANT spell is cast in -- a
-- main phase of its controller's own turn, with an empty stack. Every noninstant
-- card type restates it (CR 301.1, 302.1, 303.1, 306.1, 307.1, 310.1), and this
-- one predicate is all six. The priority requirement is implicit: the engine only
-- offers actions to the player who holds priority.
--
-- The window the CARD TYPE gets, which is not always the window the card gets:
-- CR 702.8a's flash lifts a card out of it (instantSpeed below).
--
-- Shared with the CR 307.5 window an ability can carry
-- (ActivationRestriction.restrictionsOk) --
-- see Turn.sorcerySpeedWindow for why there is one copy.
sorcerySpeed :: PlayerId.PlayerId -> GameState.GameState -> Bool
sorcerySpeed = Turn.sorcerySpeedWindow

-- CR 117.1a is the default this implements: the first sentence for an instant
-- (CR 304.1), the second for everything else (CR 302.1 / 307.1). Priority is
-- implicit -- the engine only offers actions to the priority holder.
--
-- Flash is that second sentence being OVERRIDDEN rather than restated, so
-- instantSpeed's disjunction is CR 101.1 resolved, not CR 117.1a read generously.
--
-- THREE disjuncts, not two, because the widening arrives on two different axes.
-- instantSpeed is what the CARD is (CR 304.1) or what it says about itself (CR
-- 702.8a); PlayerEffect.mayCastAsThoughItHadFlash is what an effect says about
-- the PLAYER (CR 601.3b, Vedalken Orrery). They are read BESIDE each other and
-- neither is folded into the other -- see instantSpeed below for what folding
-- would cost.
--
-- The window the RULES give a spell, and not the whole of when it may be cast: a
-- card may narrow this further with a printed restriction (CR 601.3), which
-- `castable` conjoins separately through printedRestrictionsOk.
--
-- `effects` is `pid`'s PlayerEffect.applying list on `gs`, and `here` the
-- card's projection there (Projection.project), which a proposal's readers
-- share.
timingOk :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
timingOk effects here pid oid name gs = timingWith here (PlayerEffect.mayCastAsThoughItHadFlash effects pid oid gs) pid oid name gs

-- timingOk with the player's flash permission answered by the caller, so
-- flashRefusedAt and windowedCandidates below can ask the window without it.
timingWith :: PC.ProjectedCharacteristics -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
timingWith here flash pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just face -> instantSpeed here face || flash || sorcerySpeed pid gs

-- CR 117.1a and CR 702.190a: the window a cast of this CARD may begin in, which
-- is timingOk widened once more. Rule 702.190a's "any time you could cast an
-- instant during your declare blockers step" is a third axis beside the two
-- timingOk already disjoins -- the card type's, which CR 702.8a's flash is a
-- keyword on, and the player's -- and it is the only one of the three that names
-- a STEP rather than a class of moment.
--
-- A DISJUNCT here, where the same rule NARROWS at windowedCandidates below, and
-- the two are not in tension: this answers whether a cast may begin at all, and a
-- sorcery with sneak may begin one in that step; which COST may then be announced
-- is the per-candidate question, and rule 702.190a's window admits only its own.
--
-- The keyword is read three ways -- the proposed half's printed keywords, the
-- spell's post-layer ones on the stack (Cost.spellKeywords), where rule
-- 702.190a's ability functions, and the card's where it lies -- so a granted
-- sneak widens the window as a printed one does. Offering's window reads the
-- stack's for rule 702.48a's
-- same reason.
--
-- `spell` is Cost.asSpellProjected's answer on `gs`, which cardGatesOk shares
-- among its conjuncts (#9709); `effects` and `here` are timingOk's.
cardTimingOk :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
cardTimingOk effects here spell pid oid name gs = cardTimingWith effects here spell (timingOk effects here pid oid name gs) pid oid name gs

-- cardTimingOk over a card window the caller has already answered.
cardTimingWith :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
cardTimingWith effects here spell window pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just face ->
    window
      -- The WINDOW first and the keyword second, which is the cheap conjunct
      -- first: the window is False at all but one step of one player's turn, and
      -- the projection fold behind the second limb then never runs.
      || ( Turn.declareBlockersWindow pid gs
             && ( Keyword.hasSneak (Face.keywordSet face)
                    || Keyword.hasSneak (Map.keysSet (PC.keywords spell))
                    -- Ninja Teen's "creature cards in your graveyard have
                    -- sneak": a grant confined to the zone the card lies in.
                    || Keyword.hasSneak (Map.keysSet (PC.keywords here))
                )
         )
      -- CR 702.48a: offering's window, CR 601.3c / 601.3d's card's own flash
      -- permission, and CR 601.3c's effect lending flash for its alternative
      -- cost (Primal Prayers), open only while some candidate carrying the
      -- window exists, and to those candidates only (windowedCandidates).
      || ( ( not (Foldable.null (Keyword.offeringQualities (Map.keysSet (PC.keywords spell))))
               || Foldable.any isFlashPermission (Cost.permissionsOf pid here oid face gs)
               || PlayerEffect.appliesFlashCost effects
           )
             && Foldable.any CandidateCost.instantSpeed (Cost.candidateCostsGiven False here spell pid name oid gs)
         )

-- CR 601.2e / 601.3b / 601.3d: the timing half of rule 601.2e's check at the
-- announced X. A cast only a flash permission let begin is illegal once the X
-- announced leaves the permission not naming the spell at `manaValue`, or
-- `lapsed` says the chosen candidate's own window (CandidateCost.windowIf) no
-- longer holds, and no other window is open to the CHOSEN candidate: a
-- candidate it passed over carrying its own window (offering, sneak, a paid
-- flash permission) does not keep it open. windowedCandidates has already
-- judged every other choice. Asked on the proposal board, so the window reads
-- the stack the spell is not yet on. The scenarios
-- cr-601-2e-untimely-aluren-takes-back-protean-hydra-at-x-2-and-not-at-x-3,
-- cr-601-2e-untimely-aluren-takes-back-a-hasty-hydra-cast-for-its-printed-cost
-- and silver-scrutiny-* are the proof.
flashRefusedAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> CandidateCost.CandidateCost -> Bool -> Integer -> GameState.GameState -> Bool
flashRefusedAt pid oid name candidate lapsed manaValue gs =
  (lapsed || PlayerEffect.mayCastAsThoughItHadFlash (PlayerEffect.applying pid gs) pid oid gs)
    && not (timingWith (Projection.project oid gs) False pid oid name gs)
    && not (CandidateCost.instantSpeed candidate && not lapsed)
    && not (Keyword.sneakWindowed (CandidateCost.keyword candidate) && Turn.declareBlockersWindow pid gs)
    && not (PlayerEffect.mayCastAsThoughItHadFlashAt pid oid manaValue gs)

-- CR 601.2c / 601.2e / 601.3d: the condition the targets of a cast for
-- `candidate` must meet for its own flash window to be open, where that
-- condition names a target slot (Cost.namesTargetSlot) and no other window is
-- `open` to the cast. Any other condition is asked before the targets
-- (flashRefusedAt's `lapsed`).
aimedWindow :: Bool -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Maybe Condition.Type.Condition
aimedWindow open oid gs candidate = do
  Monad.guard (not open)
  condition <- CandidateCost.windowIf candidate
  Monad.guard (Cost.namesTargetSlot oid gs condition)
  pure condition

-- CR 601.2b's candidates less the ones their own window shuts out. The ONE
-- writer both roads to an announcement go through -- `castable`'s gate and the
-- list Prompt.ChooseCost is built from -- so a cost the gate would have refused
-- can never be offered and paid.
--
-- IDENTITY unless some candidate brings a window of its own. Where none does,
-- cardTimingOk has answered for all of them at once. Otherwise a candidate's
-- window is the card's own, timingOk rather than cardTimingOk, which the two
-- candidate windows widen. CR 702.190a's sneak REPLACES it -- "any time you
-- could cast an instant during your declare blockers step" -- which both widens
-- (Donatello's Technique, a sorcery, is announceable for its sneak cost there)
-- and narrows (its printed {2}{U} is not, nor is Kitsune's Technique's sneak
-- cost in an upkeep). CR 702.48a's offering and a CR 601.3c / 601.3d flash
-- permission (Cost.withFlashPermission) or alternative cost (FreeCast's
-- asThoughFlash) WIDEN it to any time its caster could cast an instant.
--
-- A window only a CR 601.3b flash permission opens is open to the candidates
-- whose own choice leaves it naming the spell (PlayerEffect.flashNamesCandidate):
-- the lookahead lets the cast begin, and CR 601.2e would take back a printed cast
-- of a bestow card Sigarda's Aid let begin.
--
-- `timed` is False for a cast an effect offers mid-resolution (CR 608.2g) and
-- for one made while searching (CR 601.3), whose timing no window governs, so
-- nothing narrows there.
--
-- CR 307.5a: a candidate arming a delayed ability (CandidateCost.arms, Spider
-- Climb's "any time a sorcery couldn't have been cast") is offered only where
-- that test holds, its other candidate being the same cast everywhere else.
-- Priority is `timed`: an untimed cast is made under another effect's
-- permission, which Spider Climb's ruling (2022-12-08) has create nothing. The
-- scenarios spider-climb-* prove each limb.
--
-- `effects` and `here` are timingOk's.
windowedCandidates :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PC.ProjectedCharacteristics -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> [CandidateCost.CandidateCost] -> [CandidateCost.CandidateCost]
windowedCandidates effects here timed pid oid name gs offered =
  let candidates = filter (\candidate -> Maybe.isNothing (CandidateCost.arms candidate) || (timed && not (sorcerySpeed pid gs))) offered
      ownWindow = timingWith here False pid oid name gs
      cardWindow = ownWindow || PlayerEffect.mayCastAsThoughItHadFlash effects pid oid gs
      windowed = timed && Foldable.any CandidateCost.instantSpeed candidates
      flashOnly = timed && cardWindow && not ownWindow
      flashNames candidate = let board = proposedFor pid oid (CandidateCost.castAs candidate) gs in PlayerEffect.flashNamesCandidate pid oid (candidateChoice pid oid board candidate) board
      inWindow candidate
        | Keyword.sneakWindowed (CandidateCost.keyword candidate) = Turn.declareBlockersWindow pid gs
        | otherwise = (timed && CandidateCost.instantSpeed candidate) || ownWindow || (cardWindow && (not flashOnly || flashNames candidate))
   in if windowed || flashOnly || Foldable.any (Keyword.sneakWindowed . CandidateCost.keyword) candidates
        then filter inWindow candidates
        else candidates

-- The half whose cast is being proposed (CR 709.3a: "Only the chosen half is
-- evaluated to see if it can be cast"). Nothing when the id is unknown or no
-- card stands behind it.
--
-- NOT Game.faceOf, and the difference is the point: the card is still in a hand
-- or a graveyard when every gate below is asked, where Object.face is unset and
-- CR 709.4 would hand back the two halves COMBINED -- one action per card,
-- priced at the sum of both costs. The name comes from the proposal instead, so
-- each half is gated and priced on its own.
--
-- Resolved through the same Game.resolveFace seam Object.face reads through, so
-- what a gate measures before the move and what the stack incarnation shows
-- after it cannot drift.
--
-- CR 708.4 is the one thing that overrules the name, and it arrives through the
-- STATE rather than as an argument: a cast proposed face down is one `asProposed`
-- has stamped Facing.FaceDown onto, and the rule says the object is turned face
-- down BEFORE it is put onto the stack, so every gate below must already be
-- measuring CR 708.2a's characteristics. Read off `Object.facing` for the same
-- reason `asProposed` exists at all -- one stamped state, so a gate and the
-- announcement it authorises cannot disagree.
proposedFace :: ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
proposedFace oid name gs = case fmap Object.facing (Game.lookupObject oid gs) of
  Nothing -> Nothing
  Just (Facing.FaceDown state) -> Just (Card.faceDownFace (FaceDownState.listed state))
  -- CR 707.2: a copy stamp's half, or its cast-time values over the printed one,
  -- and a stored copy row's spell abilities and type line besides.
  Just Facing.FaceUp -> do
    obj <- Game.lookupLayerOne oid gs
    card <- Game.cardOf oid gs
    pure (Game.storedCopyFace oid gs (Game.castingFaceNamed obj card name))

-- CR 304.1 / 702.8a: is this card one the rules let its controller cast whenever
-- they have priority, rather than only in the sorcery-speed window? Two ways in,
-- and they are two because one is a CARD TYPE and the other is a KEYWORD.
--
-- CR 702.8a's widening is this predicate's second disjunct -- flashOn below,
-- which stands on its own because CR 116.2a's land play asks it too -- and it is
-- lifted HERE and emphatically not inside Turn.sorcerySpeedWindow: that window
-- has one copy because CR 307.1 and CR 307.5 are the same three conjuncts, and
-- CR 702.8a is about neither. Flash is a permission a CARD carries about casting
-- ITSELF, so widening the shared window would make an equip ability on the same
-- board instant-speed, which no rule says.
--
-- The PLAYER-scoped sibling is NOT this and is deliberately not folded in: an
-- effect that lets a player cast OTHER spells as though they had flash (CR
-- 601.3b, Vedalken Orrery) is read in timingOk above, beside this predicate,
-- through PlayerEffect.mayCastAsThoughItHadFlash. Widening this one instead would
-- say the Orrery gave every card in every zone the flash keyword, which is not
-- what CR 702.8a's "the card it's on" means.
--
-- `here` is the card's projection on the board asked (flashOn's).
instantSpeed :: PC.ProjectedCharacteristics -> Face.Face Card.Type.Card -> Bool
instantSpeed here face = Card.isInstant face || flashOn here (Just face)

-- CR 702.8a: does this card carry flash where it now sits? The ONE reader of the
-- keyword for both things rule 702.8a's "you may play this card" reaches -- a
-- cast (instantSpeed above) and CR 116.2a's land play
-- (Parun.Engine.Action.legalActions) -- so the two windows can never disagree
-- about where flash is read from. CR 601.1a is why that is one question and not
-- two: "playing a card" means playing it as a land or casting it, whichever is
-- appropriate.
--
-- The keyword arrives two ways, so this is a disjunction. One limb is the
-- PROPOSED HALF's printed keywords (CR 709.3a: only the chosen half is
-- evaluated); the other is the OBJECT's post-layer keywords, where an effect
-- granting flash to a card off the battlefield lands (CR 613.1f) -- Teferi, Mage
-- of Zhalfir's "creature cards you own that aren't on the battlefield have
-- flash", and Crashing Tide's own "has flash as long as". Read wherever the play is being proposed from, which is CR 702.8a's
-- "functions in any zone from which you could play the card it's on".
--
-- The two limbs are disjoined rather than merged because they answer about
-- different things: a split card off the stack shows both halves' printed
-- keywords at once (CR 709.4c), so the projection cannot say WHICH half a printed
-- flash sits on, and this reads it as flash on either. What would refute that is
-- a split card printing flash on one half only; an api.scryfall.com search for
-- is:split o:flash on 2026-08-18 returned none, so nothing separates the two
-- readings today.
--
-- The PRINTED limb is dropped once a layer-6 wipe is in force on the object
-- (CR 613.1f); the projection is asked only of a face printing flash.
-- Parun.CastSpec's "CR 702.8a a Pouncing Cheetah that perpetually lost all
-- abilities has no flash" proves it. No face drops it too: a card played as a
-- copy (playedAsCopy) is played as no printed face of its own (CR 707.2).
--
-- The PRINTED limb is unobservable on the land side and asked all the same:
-- no printing puts flash on a land face, so Teferi's grant to Dryad Arbor is the
-- only route there (an api.scryfall.com search for keyword:flash type:land on
-- 2026-08-20 returns only Hydroelectric Specimen // Hydroelectric Laboratory,
-- whose flash is on the creature front face). A land card printing flash is what
-- would separate the limbs, and nothing in CR 305 or CR 702.8 forbids one.
--
-- `projected` is the card's Projection.project on the board the play is
-- proposed on.
flashOn :: PC.ProjectedCharacteristics -> Maybe (Face.Face Card.Type.Card) -> Bool
flashOn projected face =
  (Foldable.any (Keyword.hasFlash . Face.keywordSet) face && not (Set.member AbilityKind.NonManaAbility (PC.lostAbilities projected)))
    || Keyword.hasFlash (Map.keysSet (PC.keywords projected))

-- CR 305.1 / 116.2a: whether `pid` may play `oid` now as far as timing goes,
-- `face` being the face played (Nothing for a copy, CR 707.2) and `board` the
-- board the play is proposed on (asPlayed, stampedAsCopy): a main phase with
-- the stack empty, which with Action.legalActions' `canPlayLand` (CR 305.3) is
-- CR 307.5's window, stated once by Turn.sorcerySpeedWindow.
--
-- Asked per CARD, because CR 702.8a's "you may play this card any time you
-- could cast an instant" lifts the window for the card the keyword is on and
-- for no other, CR 601.1a's "playing a card" being playing it as a land or
-- casting it. Read through flashOn, the function instantSpeed reads for the
-- cast half of that sentence, so the two halves cannot disagree about where
-- flash is read from.
--
-- The CR 613.11 player axis's "as though it had flash" (CR 601.3b) is
-- PlayerEffect.mayPlayAsThoughItHadFlash, that axis's PLAY-scoped reader,
-- since a cast-scoped grant (Vedalken Orrery) says "cast" and never widens a
-- land play (CR 305.1). A printing whose permission says PLAY rather than
-- cast -- Scout's Warning -- moves this window too, by CR 601.1a.
--
-- `effects` is `pid`'s PlayerEffect.applying list on `board`.
landTimingOk :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (Face.Face Card.Type.Card) -> GameState.GameState -> Bool
landTimingOk effects pid oid face board =
  Turn.sorcerySpeedWindow pid board
    || flashOn (Projection.project oid board) face
    || PlayerEffect.mayPlayAsThoughItHadFlash effects pid oid board

-- CR 601.2c / 700.2a: castable when the fillable modes admit some selection at
-- all (Modal.selectionPossible) -- ordinarily at least as many fillable modes as
-- the selection demands, under a range as many as its floor demands, and under CR
-- 700.2d's exception a single fillable mode, which may then be chosen as many
-- times as the count asks, or none under a floor of zero. For a non-modal card
-- (one mode, count 1) this is identical to "every slot fillable".
--
-- CR 109.5 / 601.2a: the perspective a "target creature an opponent controls"
-- slot is measured against is the player CASTING the spell. Taken as a parameter
-- rather than read off the card, which is in a hand and has no controller at all.
--
-- This is an OFFER, computed by Action.legalActions while every card is still
-- where it was, so candidateModes measures the targets as CR 601.2a's move would
-- leave the board. The slots come from `proposedFace`, and `castable` hands this
-- a state with that same half stamped onto the OBJECT (asProposed), so a filter
-- that reads the spell's own characteristics reads the half being cast too.
--
-- CR 303.4a's enchant slot comes off the OBJECT's projection rather than off the
-- printed face -- CR 601.2c's own reading (Card.modesTargetSlotsGiven), brought
-- forward to the gate that decides whether to offer the cast at all:
-- CR 702.103b grants "enchant creature" to a spell cast bestowed, so the slot CR
-- 601.2c will judge exists only on the board that announcement produces
-- (`proposedFor`). Read printed, a bestow candidate is fillable on a board with
-- no creature at all and CR 601.2e then takes the whole cast back; see #2911.
--
-- CR 702.140a's mutate slot rides beside it and for the same reason: rule
-- 702.140a's spell "targets a non-Human creature", so a mutate candidate is
-- announceable only where such a creature is, and the slot exists only on the
-- board that announcement produces (`proposedFor` again).
--
-- `seed` is empty, or CR 601.2b's X alone where the gate asks at an X
-- (fillableXs): a bound reading it then narrows as at CR 601.2c. `here` is the
-- card's Projection.project on `gs`, which carries the optional costs declared
-- (candidateModes).
--
-- `modes` is the selection asked about, or Nothing for any the instruction
-- admits. Last, so one gate asking several shares the modes' own targets.
targetable :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Keyword.Type.Keyword -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Bool
targetable seed castFor here pid oid name gs = case proposedFace oid name gs of
  Nothing -> const False
  Just printed ->
    let -- CR 612.1: the spell text castProposed's announcement will read.
        face = textChangedSpell oid (asOnStack pid oid gs) printed
        -- CR 700.2e: castable when SOME player the caster could have choose
        -- has a selection to make, each reading the slots as that player's
        -- "that player" bakes them. The bake is a REGRESSION FENCE: Fatal
        -- Lore's slot admits zero targets, so its unbaked reading is castable
        -- too.
        legals = fmap (\chooser -> candidateModes seed castFor here pid oid (chosenBy chooser face) gs) (modeChoosers pid face gs)
        selection = Modal.Type.selection (Face.spell face)
     in \modes -> Foldable.any (\legal -> maybe (Modal.selectionPossible legal selection) (Modal.selectionSatisfiedBy legal selection) modes) legals

-- CR 601.2b / 700.2h: the mode selections a gate prices one at a time -- every
-- one the instruction admits where a mode has a cost of its own, fewest modes
-- first, and otherwise Nothing, standing for all of them at once.
pricedSelections :: ObjectId.ObjectId -> GameState.GameState -> [Maybe (Seq.Seq ModeIndex.ModeIndex)]
pricedSelections oid gs = case Game.faceOf oid gs of
  Just face
    | not (Map.null (Face.modeCosts face)) ->
        let modal = Face.spell face
            every = Set.fromList (List.genericTake (Modal.modeCount modal) (fmap ModeIndex.MkModeIndex [0 ..]))
         in fmap Just (Modal.selections every (Modal.Type.selection modal))
  _ -> [Nothing]

-- CR 700.2a: the modes of `face`, as its mode chooser leaves it (chosenBy),
-- that a cast for `castFor` can find legal targets for on `gs`, at `seed`'s
-- announcements and under the optional costs `gs` has declared on it
-- (Object.paidCosts). targetable's and castProposed's one reading.
--
-- CR 702.33g/702.113b generalized (CR 702.96b's overload is the
-- special case this subsumes): a candidate's own clauses decide which
-- of its declared targets it needs, trimModalForCandidate's doc has
-- the worked examples. The overload candidate's spell requires no
-- targets at all, so there is nothing here for it to fail to fill --
-- a board whose only nonland permanent has hexproof is one Cyclonic
-- Rift's overload cost is castable on and its printed cost is not;
-- Part the Waterveil over a land-less board with six mana from
-- Treasures is the awaken analogue, castable for the printed cost
-- only. The candidate's own tag answers it, which is why this gate is
-- asked per candidate (candidateFillable below); the MODES are still
-- judged.
--
-- CR 601.2a: the card is on the stack before CR 601.2c chooses targets, so no
-- candidate counts it in its old zone (Game.asSpell); CR 115.5 keeps it out of
-- the stack pools. The scenario
-- cr-601-2c-maro-does-not-count-the-spell-being-cast-as-its-target proves it.
candidateModes :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Keyword.Type.Keyword -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Set.Set ModeIndex.ModeIndex
candidateModes seed castFor here pid oid face gs =
  let given = wholeSpellSlots here oid gs
      onStack = Game.asSpell pid oid gs
      pools = Target.wholePools onStack
      paid = foldMap Object.paidCosts (Game.lookupObject oid gs)
   in Target.fillableModesGiven StackObjectKind.Spell Nothing (Target.requirementsOf given (Face.spell face)) pools (Just pid) (Map.union seed (unpaidPrinted face)) oid given (trimModalForCandidate castFor paid (Face.spell face)) onStack

-- CR 303.4a / 702.140a: the target slots `oid` has whatever its modes, as the
-- board a candidate's announcement makes leaves it: its projected enchant slot
-- (a bestowed spell prints none, CR 702.103b) and its mutate slot. `here` is
-- its Projection.project on `gs`.
wholeSpellSlots :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
wholeSpellSlots here oid gs = Map.union (Card.enchantSlotMapGiven (PC.enchant here)) (Card.mutateSlotMapGiven (maybe False Object.mutating (Game.lookupObject oid gs)))

-- | CR 700.2e: the players who may choose this face's modes -- its caster, or,
-- where the face names another chooser, those the caster may pick among
-- (Players.chooserOffer, CR 801.5c's fallback included).
modeChoosers :: PlayerId.PlayerId -> Face.Face Card.Type.Card -> GameState.GameState -> [PlayerId.PlayerId]
modeChoosers pid face gs = case Face.modeChooser face of
  PlayerRelation.You -> [pid]
  relation -> Players.chooserOffer pid gs relation

-- | CR 700.2e: the face as @chooser@'s choice leaves it -- every target slot's
-- "that player" (Binding.modeChooser) baked to them (Target.bakeModal), so CR
-- 601.2c's "target creatures that player controls" is answerable.
chosenBy :: PlayerId.PlayerId -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
chosenBy chooser face = case Face.modeChooser face of
  PlayerRelation.You -> face
  _ -> face {Face.spell = Target.bakeModal (Map.singleton Binding.modeChooser chooser) (Face.spell face)}

-- CR 601.2b's least X measured at CR 601.2f's total: a candidate cost is
-- affordable when it is payable at the least X the caster may announce -- 0, or
-- CR 101.1's printed floor (leastX, Mind Grind's "X can't be 0") --
-- against the TOTAL cost, not the printed one. Taxing castability without taxing
-- payment lets the player underpay; taxing payment without taxing castability
-- offers a cast that cannot be afforded, and nothing REPAIRS a cast partway:
-- the announcement unwinds whole or not at all (castSpell's haddock, proven by
-- Parun.CastSpec's mis-coloured-mana pair).
--
-- CR 118.13a's announcement is measured against the same total, and castSpell
-- hands Cost.totalManas in for exactly that reason: a gate and an offer that
-- disagree about what a cost is are two ways of getting the same question wrong.
-- castSpell asks this same predicate again once the announced X exists (#417).
--
-- The HALF being cast reaches CR 601.2f's adjustments through the state, not
-- through an argument: `cost` comes from the chosen face and Cost.total reads
-- the object's characteristics through Game.faceOf, so every caller hands in a
-- state with that face stamped on (asProposed) and the two cannot name different
-- halves. AdventureSpec's "Thalia taxes the Adventure half and not the creature
-- half" is what holds it.
--
-- The SPENDING permission is CR 118.14's and comes in as an argument for the
-- same reason the cost does: after CR 601.2a's move the object being priced is a
-- stack incarnation that holds no permission, so a gate that read one off the
-- board would answer this cast's question about the wrong object. `spendingWith`
-- is what the gates derive it with, and castProposed's `spendingUnder` after it.
--
-- A spell whose own reduction reads the X (readsAnnouncedX), or whose cost's
-- criterion compares against it, is asked at every X `gateXs` names rather than
-- the least alone: the cast is legal if SOME announcement can be complied with
-- (CR 601.2), and that spell's least X is its dearest, or unpayable.
--
-- `among` narrows those values to the ones the rest of the announcement
-- admits: `const id` once the targets are not in question, fillableXs at an
-- offer gate.
--
-- `window` is the condition the targets must meet as well (aimedWindow).
--
-- `boardReads` is proposalReads of `gs`, which payableDeclaring shares among this
-- gate's readers (#9713, #10847); so do gateXs, readsAnnouncedX and the
-- payableCostAt family below.
payableCost :: (Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCost among modes window extra spending narrowing boardReads@(MkProposalReads _ _ effects) pid oid gs =
  let board = castSnapshot pid oid gs
   in payableCostGiven among modes window board (castSources board effects pid oid gs) extra spending narrowing boardReads pid oid gs

-- `payableCost` with the board's snapshot and CR 601.2g supply sweep handed
-- in, so an enumeration over a hand builds the projection once (#435), and
-- every X asked shares it.
payableCostGiven :: (Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> Snapshot.Snapshot -> Mana.Sources -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCostGiven among modes window board sources extra spending narrowing boardReads pid oid gs cost = Foldable.any (\x -> payableCostAt modes window board sources x extra spending narrowing boardReads pid oid gs cost) (among cost (gateXs boardReads pid oid gs cost))

-- The snapshot `oid`'s cast is priced off, `gs` its board. CR 601.2a: the card is
-- on the stack (Game.asSpell) before a cost is worked out or paid, so no
-- permanent's projection counts it in its old zone. The scenarios
-- cr-601-2a-anger-gives-no-haste-* prove it.
castSnapshot :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Snapshot.Snapshot
castSnapshot pid oid gs
  | Game.beingCast gs oid =
      let onStack = Game.asSpell pid oid gs
       in Snapshot.given (Projection.projectAll onStack) (Projection.projectOffBoard gs) (Projection.controlGrants onStack) gs
  | otherwise = Snapshot.whole gs

-- CR 601.2g: the mana `pid` could activate for as `oid` is cast, swept off
-- `board`, the castSnapshot of `gs`. `effects` is `pid`'s PlayerEffect.applying on
-- `gs`. The spell is on the stack by then (CR 601.2a, Game.asSpell), so no yield
-- counts its card: the scenarios cr-601-2a-deathbloom-ritualist-* and
-- cr-601-2a-corrupted-grafstone-* prove it.
castSources :: Snapshot.Snapshot -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Mana.Sources
castSources board effects pid oid gs = Cost.supplyManaSourcesGiven (Cost.manaActivationsGiven effects) (Snapshot.grants board) (Snapshot.projected board) (Snapshot.offBoard board) pid (Game.asSpell pid oid gs)

-- A board a cast's cost is priced on, with the reads every price asked of it
-- shares, each a thunk until read: its proposalReads, its castSnapshot, the
-- caster's castSources and the target pools off that snapshot
-- (Target.poolsOf). Built by pricedBoard alone, so all are of one board.
data PricedBoard = MkPricedBoard GameState.GameState ProposalReads Snapshot.Snapshot Mana.Sources Target.Pools

pricedBoard :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> PricedBoard
pricedBoard pid oid board =
  let snapshot = castSnapshot pid oid board
      boardReads@(MkProposalReads _ _ effects) = proposalReads pid oid board
   in MkPricedBoard board boardReads snapshot (castSources snapshot effects pid oid board) (Target.poolsOf snapshot board)

-- CR 118.3c: the same board with no mana ability activated, only the mana
-- already in the pool paying.
unaided :: PlayerId.PlayerId -> PricedBoard -> PricedBoard
unaided pid (MkPricedBoard board boardReads snapshot _ pools) =
  MkPricedBoard board boardReads snapshot (Mana.supplySourcesGiven (\_ _ _ _ _ _ _ _ -> Mana.noActivations) (Snapshot.grants snapshot) (Snapshot.projected snapshot) (Snapshot.offBoard snapshot) pid board) pools

-- `payableCost (const id)` on a board pricedBoard took.
payableOn :: PricedBoard -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableOn priced modes = payableAmong (const id) priced modes Nothing

-- `payableCost` on a board pricedBoard took.
payableAmong :: (Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]) -> PricedBoard -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableAmong among (MkPricedBoard board boardReads snapshot sources _) modes window extra spending narrowing pid oid = payableCostGiven among modes window snapshot sources extra spending narrowing boardReads pid oid board

-- The values of X a gate asks a cost at, in ascending order: Activatable.gateXs',
-- the least X and, where a component's criterion compares against X (Nahiri's
-- Sacrifice's "an artifact or creature with mana value X"), each value at
-- which that comparison can change its answer. Where the spell's own reduction
-- reads the X (readsAnnouncedX), payability is not monotone in X either --
-- Torgaar, Famine Incarnate's "costs {2} less for each creature sacrificed this
-- way" makes its least X its dearest -- so also every X up to the first whose
-- COMPONENTS alone cannot be paid. That climb is monotone for
-- Cost.greatestPayableX's reason, and it stops when a component's demand grows
-- with X (Cost.componentDemandGrowsWith, an announced sacrifice's past the
-- matching permanents) or at CR 101.1's ceiling. Nor is it monotone where a
-- cost change or restricted mana reads the spell's mana value, so also each X
-- that can bring one in (pricedXs): Stroke of Genius under The Scarlet Witch. A
-- cost with none of these keeps the least X, the only value the climb could not
-- overrun.
--
-- The same climb where the X feeds the cost's own graveyard or hand readers
-- (Cost.growthFeeds), stopped by the rest of the components.
--
-- CR 107.3c: a face whose text defines X is asked at that X alone, once per
-- player its caster may choose before it (Face.chosenPlayer), so the cast is
-- offered where SOME choice is payable, as Activatable.leastX gates Bargaining
-- Table; nobody to choose offers none.
gateXs :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural]
gateXs boardReads pid oid gs cost = case Game.faceOf oid gs of
  Just face | Maybe.isJust (Face.definedX face) -> Set.toAscList (Cost.definedXs pid oid face gs)
  _ -> announcedGateXs boardReads pid oid gs cost

-- gateXs for an X its caster announces.
announcedGateXs :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural]
announcedGateXs boardReads@(MkProposalReads _ spell _) pid oid gs cost =
  let least = leastX (Game.faceOf oid gs) cost
      ceiling_ = (\face -> Cost.maximumX pid oid face gs) =<< Game.faceOf oid gs
      componentsAt x = Cost.componentsPayable Map.empty pid oid (Cost.Type.components (Cost.substituteCounts (Map.fromSet (const 0) (Set.fromList (Cost.announcedCounts cost))) (Cost.substituteX x cost {Cost.Type.components = Cost.climbedOver Binding.variableX (Cost.Type.components cost)}))) gs
      feeds = Cost.growthFeeds Binding.variableX (Cost.Type.components cost)
      bounded = Maybe.isJust ceiling_ || Foldable.any (Cost.componentDemandGrowsWith Binding.variableX) (Cost.Type.components cost)
      climbed
        | (feeds || readsAnnouncedX spell pid oid cost gs) && bounded = takeWhile (\x -> Foldable.all (x <=) ceiling_ && componentsAt x) [least + 1 ..]
        | otherwise = []
   in Set.toAscList (Set.fromList (Activatable.gateXs ceiling_ least pid oid gs cost <> climbed <> pricedXs boardReads pid oid gs cost))

-- CR 601.2b: the values of X, within CR 101.1's bounds, at which another
-- object's cost change or the mana in a pool can start or stop reaching the
-- spell (Cost.priceXs). None for a cost carrying no {X} (CR 107.3b).
pricedXs :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural]
pricedXs (MkProposalReads _ _ effects) pid oid gs cost
  | Cost.hasVariable cost = announceableXs pid oid gs cost (Cost.priceXs effects pid oid gs)
  | otherwise = []

-- CR 101.1: the least X a cast for this cost may announce -- the face's
-- printed floor (Face.minimumX) or the cost's own (Cost.variableFloor, Light
-- Up the Night's "if you cast this spell this way, X can't be 0"), whichever
-- is greater. The cost's binds only the candidate carrying it, proven by
-- Parun.CostSpec's "Light Up the Night" group.
leastX :: Maybe (Face.Face card) -> Cost.Type.Cost Keyword.Type.Keyword -> Natural.Type.Natural
leastX face cost = max (maybe 0 Face.minimumX face) (Cost.variableFloor cost)

-- Whether this cost still carries an X that the spell's own CR 601.2f
-- reduction reads (Cost.selfSentences, a perEach naming Binding.variableX).
-- False once the X is substituted, so a measure of the announced cost reads
-- the announced binding rather than one of its own.
readsAnnouncedX :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
readsAnnouncedX spell pid oid cost gs =
  Cost.hasVariable cost && Foldable.any (Quantity.hasRead StaticRead.ReadsX . CostReduction.perEach) (Cost.selfSentences spell pid oid gs)

-- The same question asked at some OTHER value of X. `payableCost` is this at CR
-- 601.2b's floor, and `affordableX` is this climbed; one predicate, so what the
-- gate measures and what the bound reports cannot drift apart.
--
-- CR 601.2b's COMPLETION comes before CR 601.2f's totalling, which is why this is
-- Cost.canPaySomeCompletion and not Cost.canPay over Cost.total: a {2/R} totalled
-- while still spelled {2/R} hides the generic reduction the announcement would
-- expose. Cost.totalManas is the totalling, and it is the same function castSpell
-- hands Cost.announce, so the gate and the offer read the adjustments through one
-- function.
--
-- The REDUCTIONS argument is the candidate's own (Parun.Types.CandidateCost's
-- @reductions@, CR 702.119a's), folded in by CostAdjustments.Engine.plusReductions before anything
-- is measured: the gate and CR 601.2f's total must price one emerge candidate the
-- same way, or a cast the player could afford is never offered. Empty from every
-- caller holding a bare Cost rather than a candidate.
--
-- CR 118.7e leaves the same choice inside a REDUCTION written with a hybrid
-- symbol, which is why that totalling answers one cost per resolution and this
-- gate asks whether some resolution pays: the choice is the payer's, made at CR
-- 601.2f, and a gate that priced the symbol at nothing refused casts the payer
-- was entitled to.
--
-- CR 106.6's spending restriction is asked here too, and `oid` is what it is
-- asked ABOUT: this is the only payability gate in the engine whose payment is a
-- CAST, so it is the only one that hands Cost.canPaySomeCompletion a
-- PaymentSubject.Casting. At
-- the gate `oid` is the card in a hand and at CR 601.2f it is the stack
-- incarnation, so Mana.admitsUnder reads it off Game.asSpell's board, where the
-- card is already the spell the payment asks about.
--
-- BOTH halves of CR 601.2f's totalling, exactly as Activatable.payableCostAt asks
-- them: the mana arithmetic rides in as a function, and the additional non-mana
-- components an effect applies to this spell (CR 118.8) are appended to the cost
-- before it is measured (Cost.plusComponents). Drought's "Sacrifice a Swamp" is
-- therefore a reason this gate can answer False, and the cost it measures is the
-- cost castSpell will pay.
--
-- CR 601.2c's targets do not exist at any moment this gate is asked -- every
-- caller sits at CR 601.3 or inside CR 601.2b -- and a cost whose criterion NAMES one cannot be measured without them
-- (Cost.readsBoundSlot), nor can a spell whose own cost sentence reads them
-- (Cost.readsTargets, Bury in Books' "if it targets an attacking
-- creature"), nor one another object's change counts them for (Hinata,
-- Dawn-Crowned). Such a cost is asked of every announcement still open
-- instead -- CR 601.2 makes a casting legal when the player can comply with
-- every step, so the gate's question is whether SOME aiming complies, exactly
-- as Activatable.aimingSomewhere asks it. Whole aimings rather than one
-- candidate at a time, because a "costs more" sentence (Vanish into Eternity)
-- is not monotone in the targets. A cost reading neither answers the same under
-- every aiming and skips the search.
--
-- Cost.readsBoundSlot is asked of the cost the adjustments have added to, so a
-- criterion arriving on an added component (Synthetic Spiteful Edict's) sends
-- the gate down the search too, as on the activation road. Parun.CostSpec's
-- "Synthetic Spiteful Edict" group proves it.
--
-- CR 702.51b's, CR 702.66b's and CR 702.126b's substitutes are part of this
-- question and not a later one: a Siege Wurm is castable off six creatures and no
-- land, so a gate that measured the mana alone would refuse the cast convoke is
-- printed to allow. Cost.manaSubstitutions is the offer, and castProposed asks
-- the payer to pick among the same entries.
--
-- CR 702.132a's assisting player is counted the same way, after the totalling
-- and ahead of the substitutes, which is where castProposed pays them
-- (Cost.assistable): a caster with one Forest may propose Charging Binox beside a
-- player holding seven Plains. Off Cost.spellKeywords, as castProposed reads it.
-- `board` is a snapshot of `gs` and `sources` castSources' sweep off it, both
-- shared by every X and every count asked.
--
-- A cost still carrying its X is totalled with `x` bound on the spell under
-- Binding.variableX, castProposed's own seed, so CR 601.2f's adjustments see
-- the X being asked about: the spell's own reduction reading it
-- (readsAnnouncedX), and another object's reading its mana value (CR 202.3e).
--
-- A count the cost still leaves to CR 601.2b beside X (Cost.announcedCounts,
-- March of Wretched Sorrow's cards exiled) is asked at every value `countValues`
-- names, bound on the spell as castProposed binds the announced one: the cast is
-- legal if SOME announcement complies (CR 601.2), and a reduction reading the
-- count makes its least value its dearest.
payableCostAt :: Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> Snapshot.Snapshot -> Mana.Sources -> Natural.Type.Natural -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCostAt modes window board sources x extra spending unannounced boardReads pid oid gs cost =
  let -- CR 601.2f: the total's {X}, a kicker's among it, kept for Rosheen
      -- Meanderer's mana (Cost.announcing), whatever the candidate printed.
      narrowing = Cost.announcing cost unannounced
      -- A count bound on the spell changes its board, so its reads and the
      -- snapshot's off-battlefield half are taken afresh.
      readsOn counts bound = if Map.null counts then boardReads else proposalReads pid oid bound
      boardOn counts bound = if Map.null counts then board else Snapshot.given (Snapshot.projected board) (Projection.projectOffBoard bound) (Projection.controlGrants bound) bound
      countedAt counts = let bound = bindAnnounced counts oid gs in payableCountedAtGiven modes window (boardOn counts bound) sources x extra spending narrowing (readsOn counts bound) pid oid bound (Cost.substituteCounts counts cost)
   in Foldable.any
        (countedAt . Map.fromList)
        (traverse (\slot -> fmap ((,) slot) (countValues pid oid gs x cost slot)) (Cost.announcedCounts cost))

-- CR 601.2b: the values a gate asks one count announced beside X at -- every
-- value up to the first whose COMPONENTS alone cannot be paid, `gateXs`' climb
-- over the count instead of X, and for its reason: a reduction reading the
-- count is not monotone in it, nor is a count feeding the cost's own graveyard
-- or hand readers (Cost.climbedOver, which leaves those out). The other counts are asked at 0 and X at `x`.
-- Zero alone where no component's demand grows with the count
-- (Cost.componentDemandGrowsWith), the only value the climb could not overrun.
countValues :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural -> Cost.Type.Cost Keyword.Type.Keyword -> SlotName.SlotName -> [Natural.Type.Natural]
countValues pid oid gs x cost slot =
  let atX = Cost.substituteX x cost
      zeroed = Map.fromSet (const (0 :: Natural.Type.Natural)) (Set.fromList (Cost.announcedCounts atX))
      componentsAt n = Cost.componentsPayable Map.empty pid oid (Cost.Type.components (Cost.substituteCounts (Map.insert slot n zeroed) atX {Cost.Type.components = Cost.climbedOver slot (Cost.Type.components atX)})) gs
   in if Foldable.any (Cost.componentDemandGrowsWith slot) (Cost.Type.components atX)
        then 0 : takeWhile componentsAt [1 ..]
        else [0]

-- CR 601.2b: the counts announced beside X bound on the spell, each under its
-- own slot, as Binding.fromChoices binds X -- so CR 601.2f's "for each card
-- exiled this way" reads the count announced.
bindAnnounced :: Map.Map SlotName.SlotName Natural.Type.Natural -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindAnnounced counts oid gs
  | Map.null counts = gs
  | otherwise = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.union (Binding.fromAnnounced counts) (Object.bindings o)}) oid (GameState.objects gs)}

-- CR 601.2h: the mana a candidate's spend rules admit (CandidateCost.spendOnly),
-- Security Rhox's "Spend only mana produced by Treasures to cast it this way"
-- and Myr Superion's "Spend only mana produced by creatures to cast this spell".
-- The total's {X} is added where the total is priced (payableCostAt) or
-- announced (castProposed's chosenNarrowing), so a kicker's {X} counts.
candidateNarrowing :: ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> ManaNarrowing.ManaNarrowing
candidateNarrowing oid gs candidate = ActivationRestriction.narrowingOfAll oid (CandidateCost.spendOnly candidate) gs

-- `payableCostAt` once every count beside X is announced.
payableCountedAtGiven :: Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> Snapshot.Snapshot -> Mana.Sources -> Natural.Type.Natural -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCountedAtGiven modes window board sources x extra spending narrowing (MkProposalReads here spell _) pid oid gs cost =
  let substituted = Cost.substituteX x cost
      subject = PaymentSubject.Casting oid narrowing
      -- Mana.costClausesFor's answer for `subject`, off the card's shared
      -- projection, once for every completion asked (#10847).
      costClauses = Mana.withSpending spending (PlayerEffect.spendManaAsThoughCasting here pid oid gs)
      -- Priced with the X bound: CR 106.6 restricts the helper's mana too.
      assisted = Cost.assistable pricedSpell subject pid oid priced
      withX o = o {Object.bindings = Map.union (Binding.fromChoices Map.empty (Just x) Seq.empty) (Object.bindings o)}
      -- Whether `x` is still to be bound: the cost carries its {X}, or the face
      -- defines one (CR 107.3c) that castSpell's announcedBoard has not yet
      -- bound, as under Omniscience's {0}, whose candidate has no {X}.
      unbound =
        Cost.hasVariable cost
          || ( maybe False (Maybe.isJust . Face.definedX) (Game.faceOf oid gs)
                 && Maybe.isNothing (Game.lookupObject oid gs >>= Binding.amountOf Binding.variableX . Object.bindings)
             )
      -- The X bound on the spell changes its board, so its projection is taken
      -- afresh there: CR 202.3e's mana value on the stack counts it, which
      -- Spectacle Mage reads (CR 601.2f), as castSpell's announcedBoard does,
      -- and so does CR 106.6's restriction (Mana.admitsUnder) through
      -- `priced`. At X 0 nothing moves unless the spell's own reduction reads
      -- it. The scenarios
      -- spoils-of-war-at-mana-value-5-is-offered-for-spectacle-mage-s-reduced-cost,
      -- spoils-of-war-under-omniscience-is-not-offered-where-reidane-taxes-its-defined-x
      -- and spoils-of-war-at-mana-value-4-spends-ashling-rimebound-s-mana, each
      -- with its -control, prove it.
      (priced, pricedSpell) =
        if unbound && (x > 0 || readsAnnouncedX spell pid oid cost gs)
          then let bound = gs {GameState.objects = Map.adjust withX oid (GameState.objects gs)} in (bound, Cost.asSpellProjected pid oid bound)
          else (gs, spell)
      adjustmentsFor aiming = CostAdjustments.Engine.plusReductions extra (Cost.spellAdjustments pricedSpell cost aiming pid oid priced)
      -- The X CR 601.2h's "Spend only black mana on X" confines: `x` while the
      -- cost still carries its {X}, and the X announced on the spell once
      -- castSpell has substituted it (its `announcedBoard`).
      confinedX
        | unbound = x
        | otherwise = Maybe.fromMaybe 0 (Game.lookupObject oid gs >>= Binding.amountOf Binding.variableX . Object.bindings)
      askWith adjustments aiming =
        let totalled = Cost.plusComponents adjustments substituted
            slots = Binding.withAnnouncedTargets aiming
            totals m = foldMap (assisted . snd) (Cost.resolvedTotals (xConfinement spell oid gs) confinedX adjustments m)
         in Cost.canPaySomeCompletionGiven slots subject spending costClauses sources board pid oid totals (Cost.manaSubstitutions pricedSpell (Cost.Type.components totalled) slots pid oid) totalled priced
      -- The adjustments with nothing aimed at, which are the adjustments under
      -- EVERY aiming unless they read the targets (readsTargets below), so the
      -- components they add are inspected for a criterion naming a slot exactly as
      -- the printed ones are.
      blind = adjustmentsFor Map.empty
      blindCost = Cost.plusComponents blind substituted
      -- CR 601.2e: only the aimings `window` holds under, told apart target by
      -- target since it may ask anything of them. The scenario
      -- flash-photography-is-not-offered-where-only-bobs-creature-is-cheap-enough
      -- proves the two are asked of one aiming.
      apart recipient = recipient <$ window
      admitted aiming = Foldable.all (\condition -> Foldable.any (\face -> Cost.flashConditionHolds aiming pid oid face gs condition) (Game.faceOf oid gs)) window
      -- CR 601.2a / 601.2c: the targets are chosen with the spell on the stack,
      -- so they are listed, and told apart, on that board (Game.asSpell). Its
      -- own sentences come off `gs`, where the permission it is cast under is
      -- (Cost.selfReductions). The scenarios
      -- cr-601-2c-under-hinata-defeat-is-offered-for-the-adamaro-its-move-shrinks,
      -- cr-115-5-under-hinata-a-flashed-back-pull-from-the-deep-is-not-its-own-discount
      -- and, for the key,
      -- cr-601-2c-not-of-this-world-is-offered-free-for-the-murder-whose-target-keeps-power-7
      -- prove it.
      onStack = Game.asSpell pid oid gs
      costKey = Cost.aimingKey (Cost.spellSentences pid oid gs) pid oid onStack blindCost
      (walked, beyond) = castAimable (\recipient -> (apart recipient, costKey recipient)) modes x pid oid onStack
      aimable = filter admitted walked
   in if Cost.readsBoundSlot blindCost || Cost.readsTargets spell pid oid gs
        then Foldable.any (\aiming -> askWith (adjustmentsFor aiming) aiming) aimable || beyond
        else askWith blind Map.empty && (Maybe.isNothing window || not (Foldable.null aimable) || beyond)

-- What CR 601.2c could still bind for this proposal: every aiming
-- (Target.aimings) of every selection of fillable modes CR 601.2b could
-- announce -- or of the one it did, once it has -- each at the target counts
-- the X `x` admits. Activatable.candidateSlotsGiven's cast-side twin, except that it does not
-- stop at one mode: an announcement may choose several (CR 700.2), and each
-- selection's slots are built as castProposed builds them. `gs` is the board CR
-- 601.2a's move leaves (Game.asSpell), the one candidateModes measures, and the
-- slots are `targetable`'s, including CR 702.103b's enchant slot, so the gate that offers the
-- cast and the gate that prices it cannot disagree about what could be aimed at.
--
-- CR 601.2b's seed is empty, matching `targetable`: the X is not announced at
-- any of the moments this is read. `unannounced` is True for exactly that
-- reason, as Activatable.candidateSlotsGiven's pre-X map is -- a slot's CR 202.3
-- computed bound reading the X states NO bound here rather than an unmeetable
-- one, so the gate is measured against every recipient the announcement could
-- still reach. False would price the cost against a slot that offers nothing
-- and refuse a cast CR 601.2 allows.
--
-- Inert on today's pool: this map is built only for a cost whose criterion
-- names a slot (Cost.readsBoundSlot), and no card in `data/cards/` has both
-- that and a target slot bounded by X. An EnclosingAmount operand (Filter.Measures',
-- Filter.HasCounters') is what reads boundUnannounced, so its cards are the whole list
-- (Spawnbroker and Nihiloor, its power comparisons, bound triggered abilities'
-- slots); grepped
-- over data/cards/ on 2026-09-14 the SPELLS among them are Stir the Grave,
-- Synthetic Borrowed Exhumation and Synthetic Measured Refrain, each a bare
-- mana cost with no component to carry a criterion; the rest of that list --
-- Chthonian Nightmare among them -- bounds an ACTIVATED or TRIGGERED ability's
-- slot, neither of which takes this
-- road. A card printing an X-bounded target slot beside a slot-reading
-- additional cost is what would make the two values differ.
--
-- The Bool says a walk was cut short at Target.subsetBudget (`aimingsOf`), which
-- payableCountedAtGiven answers as payable: a false offer CR 601.2h's payment
-- takes back with nothing changed (CR 734.1), where a false refusal would deny
-- a legal cast. The list is lazy and asked before the Bool, so the gate stops
-- at the first aiming that pays.
--
-- Unprinted: an exact answer past the cap where an apart slot
-- (Target.apartSlots), or an exclusion with a slot named between its two, sits
-- beside a slot taking several targets, or a Differing slot taking several
-- shares candidates with a sibling (Target.cappedWalk, Target.matchedSlots).
-- Parun.AbilitySlotLintSpec's "no card writes a joint check only the capped
-- walk prices" keeps it off every spell.
castAimable :: (Ord k) => (Recipient.Recipient -> k) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ([Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)], Bool)
castAimable key announced x pid oid gs = case Game.faceOf oid gs of
  Nothing -> ([], False)
  Just printedFace ->
    let enchants = Projection.enchantOf oid gs
        mutating = maybe False Object.mutating (Game.lookupObject oid gs)
        -- CR 702.140a's slot beside CR 303.4a's, `targetable` above's union: a
        -- mutating creature spell aims at the creature it will merge with.
        enchant = Map.union (Card.enchantSlotMapGiven enchants) (Card.mutateSlotMapGiven mutating)
        -- CR 700.2e: the slots as castProposed reads them, baked to the mode
        -- chooser it stamped before pricing anything. A REGRESSION FENCE:
        -- Fatal Lore's cost reads no target, so nothing it prices reaches here.
        --
        -- CR 612.1: and as the text changes reaching the spell leave them,
        -- `targetable`'s reading.
        face = textChangedSpell oid (asOnStack pid oid gs) . maybe printedFace (\y -> chosenBy y printedFace) $ Game.lookupObject oid gs >>= Map.lookup Binding.modeChooser . Binding.playerSlots . Object.bindings
        -- CR 601.2c's alternative targets: the slots the cost being priced
        -- chooses. The board carries every announcement the price includes, the
        -- candidate (stampCastUsing) and the optional costs (Cost.stampPaidCosts,
        -- payableDeclaring's at a gate), so they are read off it as
        -- castProposed's own CR 601.2c step reads them. Read printed instead,
        -- the gate binds every reading's slot at once, and a tax on one prices
        -- out a cast whose real targets owe none: Parun.CastSpec's "CR 601.2f
        -- cleaved Lunar Rejection is priced on its own target" and its promised
        -- Into the Flood Maw under Kopala prove the two halves.
        trimmed = trimModal pid oid gs (Face.spell face)
        -- CR 601.2c's per-player copies, as castProposed offers them. A REGRESSION
        -- FENCE: no card pairs a per-player slot with a target-reading cost.
        --
        -- CR 702.47d: the spliced text's targets beside them, on a board a
        -- splice is stamped on (splicedUnder).
        slotsOf modal chosen = Target.announcedSlots pid oid gs (Map.union (Card.modesTargetSlotsGiven enchants mutating chosen face {Face.spell = modal}) spliced)
        spliced = splicedSlots oid gs
        -- CR 115.1: what the spell can target, whatever this cast trims away.
        requirements = Target.requirementsOf enchant (Face.spell face) <> Map.elems spliced
        setsOf slots = Target.legalSets StackObjectKind.Spell Nothing requirements (Just pid) True Map.empty oid slots gs
        -- CR 601.2c's joint check, asked as `setsOf` asks: ahead of the X, so a
        -- bound reading it states none. The sets are measured slot by slot and
        -- let one object answer both of "target" and "another target";
        -- Parun.CastSpec's kicked Jilt under Kopala proves the check, and
        -- Parun.TargetSpec's Synthetic Borrowed Exhumation under Kopala that it
        -- reads neither an X nor a stand-in for the player slot.
        pools = Target.wholePools gs
        coherent slots aiming = Target.jointlyCoherentGiven StackObjectKind.Spell Nothing requirements pools (Just pid) True Map.empty oid slots aiming gs
        -- Every aiming of one selection's slots, at the counts CR 601.2c admits
        -- for the X this gate is asking about (Target.aimingRanges), and whether
        -- the walk was cut short. Recipients the cost cannot tell apart may
        -- still differ to the joint check, which is settled three ways. A slot
        -- a pool names is walked once per answer it could take
        -- (Target.poolSplits), and a Sharing slot once per value its targets
        -- could share (Target.sharingSplits). The members of a slot the check
        -- tells apart one by one (Target.apartSlots) are each their own class, and the members
        -- of every other jointly judged slot are classed by what the check reads
        -- of them (Target.jointSignature). A Differing slot taking several
        -- targets is walked by counts per class, blind to the values its
        -- candidates share, and each aiming refilled with candidates no two of
        -- which share one (Target.matchedSlots, Target.apartAiming), or
        -- dropped. Only where classes of one may sit in a slot taking several
        -- targets does the walk stop at Target.subsetBudget
        -- (Target.cappedWalk). The scenarios cr-601-2f-under-hinata-drafna-*
        -- and cr-601-2f-under-hinata-an-excluded-*, and Parun.CostSpec's
        -- "Synthetic Wide Verdict" and "Behold the Sinister Six!" groups, prove
        -- the split, the classes and the refill.
        aimingsOf slots =
          let sets = setsOf slots
              rangesOf legal = Target.aimingRanges Nothing (Just pid) oid (Just x) slots legal gs
              ranges = rangesOf sets
              legalUnder bindings slot = Target.legalRecipientsGiven StackObjectKind.Spell Nothing requirements pools (Just pid) True bindings (Game.acquisitionFor Nothing oid gs) oid slot gs
              (split, splits) = Target.poolSplits legalUnder ranges slots sets
              apart = Target.apartSlots split slots
              matched = Target.matchedSlots ranges slots sets
              joint = Target.jointSignature gs (Target.boundValueUnder Nothing (Just pid) True oid gs) legalUnder apart matched slots sets
              signatureIn narrowed =
                let holders =
                      Map.fromListWith
                        Set.union
                        ( do
                            (name, members) <- Map.toList narrowed
                            a <- Set.toList members
                            pure (Cost.aimedReferent a, Set.singleton name)
                        )
                    held r = Map.findWithDefault Set.empty r holders
                 in \r -> (key r, joint (held r) r)
              walkOne narrowed = Maybe.mapMaybe (Target.apartAiming gs (signatureIn narrowed) slots matched narrowed) (Target.aimingsBy Cost.aimedReferent (signatureIn narrowed) (rangesOf narrowed) narrowed)
              walk = Foldable.concatMap walkOne (Foldable.concatMap (Target.sharingSplits gs slots) splits)
              capped = Target.cappedWalk apart matched ranges slots
              -- Lazy, so only the prefix the gate asks of, and under a cap one
              -- aiming past it, are built.
              (visited, beyond) = if capped then List.genericSplitAt Target.subsetBudget walk else (walk, [])
           in (filter (coherent slots) visited, not (Foldable.null beyond))
        -- CR 700.2: the modes CR 601.2b announced, or every selection the printed
        -- instruction admits among the fillable modes -- a "choose two" spell
        -- (Ojutai's Command) aims across both.
        selected modal = maybe (Modal.selections (Target.fillableModesGiven StackObjectKind.Spell Nothing requirements pools (Just pid) Map.empty oid enchant modal gs) (Modal.Type.selection modal)) pure announced
        walks = do
          chosen <- selected trimmed
          pure (aimingsOf (slotsOf trimmed chosen))
     in (ListUtils.nubOrd (Foldable.concatMap fst walks), Foldable.any snd walks)

-- CR 601.2b: the greatest value of X this player could actually pay for, or
-- Nothing where they could for any, which is what Prompt.ChooseX carries -- measured on the cost the cast is measuring, with
-- the same predicate castability was gated on.
--
-- Advisory, and nothing here clamps: see Prompt.ChooseX for why announcing past
-- this is legal (CR 601.2b) and what it costs the player (#741).
--
-- The SEARCH is Cost.greatestPayableX, shared with Activatable.affordableX; the
-- PREDICATE is not, since an activation cost totals against its own adjustments
-- (Cost.activationAdjustments).
-- This haddock discharges that search's monotonicity requirement for the spell's
-- predicate.
--
-- FOUND BY ASCENDING SEARCH from the greatest payable X among `pricedXs`, 0
-- where there is none, which is sound and terminating only because payability is
-- MONOTONE in X from there, and that holds structurally rather than by
-- inspection of the pool. X reaches a cost two ways, and each is monotone on its
-- own:
--
--   * as GENERIC MANA (Mana.substituteX). CR 601.2f's adjustments forgive and
--     demand the same amounts, and CR 106.6 admits the same mana, at every X
--     past the mana values they name, which `pricedXs` runs past; and only
--     Mana.canPay's leftover comparison reads the generic count -- on the
--     demanding side of a >= whose supply side X cannot move, and which the
--     supplies must eventually fail, but where one has no end
--     (Cost.endlessX). The one adjustment that DOES read the cost is a
--     CostScale, and it reads only CR 107.4a's coloured mana symbols: substituting X writes
--     generic mana, which carries no colour, so the count is the same at every
--     X too.
--
--   * as LIFE (Cost.substituteX, a CostComponent.PayLife's
--     CostAmount.Announced X becoming a fixed amount). CR 119.4's floor is
--     Event.canPayLife's >= against a life total X cannot move either, so the
--     same argument runs a second time. Hatred is the card whose X reaches a
--     cost only this way.
--
--   * as ENERGY (Cost.substituteX again, over a CostComponent.PayEnergy). CR
--     118.3's >= against a counter total X cannot move, so the life argument
--     runs verbatim. Sphinx of the Revelation is the card whose X reaches a
--     cost only this way, and it does so from an ACTIVATION cost, which is
--     Activatable.affordableX's climb rather than this one; the monotonicity
--     argument is shared because Cost.substituteX is.
--
--   * as a BLIGHT (Cost.substituteX again, over a CostComponent.Blight).
--     Monotone VACUOUSLY, CR 701.68b refusing a blight only where no creature
--     the player controls can take the counters and naming no number of counters
--     that is too many -- so this route answers the same at every X and the
--     climb needs `mCeiling` below to stop. Soul Immolation is the card whose X
--     reaches a cost only this way.
--
-- `mCeiling` is CR 101.1's, evaluated off the face being cast (Cost.maximumX)
-- and passed straight through: it bounds the search as well as the
-- announcement, which is what makes the blight route terminate.
--
-- The two degenerate costs -- one with no X in it, which would climb forever,
-- and one unpayable even at X=0 -- both answer 0, and Cost.greatestPayableX says
-- why. Neither is reachable from castSpell, which asks only about a candidate
-- that already passed payableCost and only when Cost.hasVariable holds.
--
-- The predicates that are NOT monotone are a spell whose own reduction reads
-- the X (readsAnnouncedX), Torgaar's least X being its dearest, a cost whose X
-- feeds its own graveyard or hand readers (Cost.growthFeeds), and one whose
-- criterion compares against it (Activatable.criterionReadsX), Nahiri's
-- Sacrifice's being payable only at the mana values on the board. Those are the
-- greatest payable X among `gateXs`.
affordableX :: Seq.Seq ModeIndex.ModeIndex -> Maybe Natural.Type.Natural -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Maybe Natural.Type.Natural
affordableX modes mCeiling extra spending narrowing pid oid gs cost =
  let boardReads@(MkProposalReads _ spell effects) = proposalReads pid oid gs
      board = castSnapshot pid oid gs
      sources = castSources board effects pid oid gs
      greatestOf = Maybe.fromMaybe 0 . Foldable.find (payableAt cost) . reverse
      payableAt asked x = payableCostAt (Just modes) Nothing board sources x extra spending narrowing boardReads pid oid gs asked
   in if readsAnnouncedX spell pid oid cost gs || Activatable.criterionReadsX cost || Cost.growthFeeds Binding.variableX (Cost.Type.components cost)
        then Just (greatestOf (gateXs boardReads pid oid gs cost))
        else Cost.greatestPayableX (greatestOf (pricedXs boardReads pid oid gs cost)) mCeiling payableAt cost

-- CR 601.2b: the greatest amount of mana (Chorus of the Conclave) announceable
-- under the slot, announced ahead of X: the greatest at any X a gate asks
-- (gateXs), each climbed in the amount alone, which only adds generic mana, or
-- Nothing where any amount is payable (Cost.endlessX's question). Never
-- through the cost's own {X}: a reduction reading X (Torgaar, Famine
-- Incarnate's) would read the amount as X. The scenario
-- cr-601-2b-chorus-of-the-conclave-s-amount-is-bounded-past-torgaar-s-dearer-least-x
-- proves it.
affordableAmount :: Seq.Seq ModeIndex.ModeIndex -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> SlotName.SlotName -> Cost.Type.Cost Keyword.Type.Keyword -> Maybe Natural.Type.Natural
affordableAmount modes extra spending narrowing pid oid gs slot cost =
  let boardReads@(MkProposalReads _ _ effects) = proposalReads pid oid gs
      board = castSnapshot pid oid gs
      sources = castSources board effects pid oid gs
      payableWith symbols x n = payableCostAt (Just modes) Nothing board sources x extra spending narrowing boardReads pid oid gs (Cost.withManaBeside symbols (Cost.substituteCounts (Map.singleton slot n) cost))
      payableAt = payableWith []
      climb x n = if payableAt x (n + 1) then climb x (n + 1) else n
      xs = filter (\x -> payableAt x 0) (gateXs boardReads pid oid gs cost)
   in if Foldable.any (\x -> payableWith [ManaSymbol.Endless (ManaSymbol.Generic 1)] x 0) xs
        then Nothing
        else Just (Foldable.maximum (0 : fmap (\x -> climb x 0) xs))

-- CR 118.8a: "Any number of additional costs may be applied to a spell as it's
-- being cast", summed into the total by CR 601.2f. So a card printing two entwine
-- abilities is asked ONE question at the combined price, and Nothing here means
-- the list was empty -- no entwine, or no escalate, at all.
--
-- The SUM and not a choice, which is what separates these from flashback: rule
-- 702.34a's cost is alternative, and CR 118.9a allows only one of those per
-- spell, so Parun.Engine.Cost.costsFor offers each flashback cost as a candidate
-- of its own. Nothing in rule 702.42 or rule 702.120 makes their costs exclusive.
--
-- Left-associated in ascending Set order, which is only a spelling: Cost.plus
-- concatenates the mana parts and appends the components, so the total is the
-- same however it is nested.
costTotal :: [Cost.Type.Cost Keyword.Type.Keyword] -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
costTotal costs = case costs of
  [] -> Nothing
  cost : rest -> Just (Foldable.foldl' Cost.plus cost rest)

-- CR 702.120a: the additional cost this modal spell's escalate abilities levy for
-- a selection of `chosen` modes -- every escalate cost the spell has, taken
-- once for each mode chosen BEYOND THE FIRST -- or Nothing when there is nothing
-- extra to pay.
--
-- Not a question. Rule 702.120a states no "may": once the modes are chosen the
-- cost is owed, so this is folded into the candidate costs rather than announced,
-- and CR 601.2f-h is where the player's only remaining freedom lives.
--
-- The mode count comes from the answer to CR 601.2b's mode choice and never from
-- the card's ModeSelection: "Choose one or both" over two modes costs the extra
-- once or not at all, and which it is is the player's answer.
--
-- Zero and one mode both answer Nothing, and Natural subtraction is why that is
-- written as a guard: `chosen - 1` at chosen = 0 underflows.
escalateTotal :: [Cost.Type.Cost Keyword.Type.Keyword] -> Natural.Type.Natural -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
escalateTotal costs chosen =
  costTotal (Foldable.concat (List.genericReplicate (if chosen <= 1 then 0 else chosen - 1) costs))

-- CR 700.2h: the additional cost the modes just chosen levy -- the cost printed
-- before each chosen mode's effect (Face.modeCosts), summed, or Nothing where no
-- chosen mode prints one. CR 702.172a's spree and CR 702.183a's tiered are the
-- keywords that print them, and neither is read here: the cost is on the mode,
-- so a card is charged for what it prints rather than for the word above the
-- list.
--
-- Over the CHOSEN sequence and not over the map, so a mode chosen twice is
-- charged twice -- CR 700.2d treats the spell "as if that mode appeared that
-- many times in sequence", and rule 700.2h's own "all additional costs must be
-- paid" is what makes the several a sum (CR 118.8a).
--
-- Not a question, escalateTotal's reason: rule 700.2h says the cost "must be
-- paid", so once the modes are announced there is nothing left to ask.
modeCostTotal :: Map.Map ModeIndex.ModeIndex (Cost.Type.Cost Keyword.Type.Keyword) -> Seq.Seq ModeIndex.ModeIndex -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
modeCostTotal costs chosen =
  costTotal (Maybe.mapMaybe (\index -> Map.lookup index costs) (Foldable.toList chosen))

-- CR 118.3c: does this cost ask mana, which its payer may decline to produce? A
-- {0} asks none (CR 118.5).
addsMana :: Cost.Type.Cost Keyword.Type.Keyword -> Bool
addsMana = Foldable.any (\(ManaCost.MkManaCost symbols) -> Foldable.any (/= ManaSymbol.Generic 0) symbols) . Cost.Type.mana

-- CR 601.2b: could casting `oid` as `candidates` be announced in a way that a
-- `bare` cast would not offer (castSpellWith) -- mana added, an optional cost
-- paid or declined, or modes its instruction may not admit once settled?
announcementNarrows :: PlayerId.PlayerId -> ObjectId.ObjectId -> [CandidateCost.CandidateCost] -> GameState.GameState -> Bool
announcementNarrows pid oid candidates proposed =
  let keywords = Map.keysSet (PC.keywords (Cost.asSpellProjected pid oid proposed))
      face = Game.faceOf oid proposed
      asked = fmap (addsMana . CandidateCost.cost) candidates
      splices cid = Foldable.any (addsMana . Splice.cost) (Keyword.splices (Map.keysSet (Projection.keywordsOf cid proposed)))
   in Foldable.any addsMana (Keyword.entwineCosts keywords <> Keyword.escalateCosts keywords <> Foldable.toList (Keyword.buybackCost keywords) <> fmap OptionalCost.cost (foldMap (CastingCosts.optionalCosts . Face.castingCosts) face) <> foldMap (Map.elems . Face.modeCosts) face)
        || (Foldable.or asked && not (Foldable.and asked))
        || Foldable.any splices (Game.zoneMembers Zone.Hand pid proposed)
        || not (Foldable.null (Keyword.optionalCosts keywords))
        || Foldable.any (Modal.unsettled . Modal.Type.selection . Face.spell) face

-- CR 702.42a: the ADDITIONAL cost this player may pay right now to choose all of
-- this modal spell's modes, or Nothing when entwining is not on offer at all.
--
-- Three conditions, and each is a different rule:
--
--   1. The spell HAS entwine, at costTotal's combined price above. CR 702.42a
--      is a static ability of the spell itself, so it is read through the CR 613
--      projection of the stack object CR 601.2a has already made
--      (Cost.spellKeywords), printed and granted alike. The half being cast is
--      stamped on that object before this is asked, so CR 709.3b's "only the
--      characteristics of the half being cast" already narrows it.
--   2. Every printed mode is LEGAL (CR 700.2a), so choosing ALL modes is not open
--      when one of them cannot be chosen. Unobservable for both of the entwine
--      cards in data/cards/ -- Dream's Grip and Synthetic Twofold Braid, which
--      print the same two modes -- and written anyway: without it an entwined
--      cast would announce fewer modes than CR 702.42a says it chose, and
--      castSpell's own size check would turn the whole cast into a silent no-op.
--   3. Some candidate cost plus this one is payable -- CR 601.2f's "plus all
--      additional costs", at the X values gateXs names and with the same payableCost
--      predicate castability was gated on. An option the player cannot take is
--      not offered.
--
-- None of the three is a choice being made for the player: an option the card
-- does not have, that CR 700.2a closes, or that CR 118.3 says cannot be paid, is
-- not an option. WHICH candidate will carry the cost is not decided here --
-- castSpell narrows the candidates once the answer is in.
--
-- `candidates` is handed in rather than read from `Cost.costsFor`: by the
-- time castSpell asks, CR 601.2a has already moved the card to the stack, and
-- parun offers a candidate cost BY ZONE (flashback's only from a graveyard), so
-- the list has to come from the proposal. See castSpell.
entwineOffer :: PlayerId.PlayerId -> ObjectId.ObjectId -> [([AppliedReduction.AppliedReduction], ManaNarrowing.ManaNarrowing, ManaSpending.ManaSpending, Cost.Type.Cost Keyword.Type.Keyword)] -> PricedBoard -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
entwineOffer pid oid candidates priced@(MkPricedBoard gs (MkProposalReads _ spell _) _ _ pools) = case Game.faceOf oid gs of
  Nothing -> Nothing
  Just face -> do
    cost <- costTotal (Keyword.entwineCosts (Map.keysSet (PC.keywords spell)))
    let modal = Face.spell face
        legal = Target.fillableModesGiven StackObjectKind.Spell Nothing (Target.requirementsOf (Card.enchantSlotMap face) modal) pools (Just pid) Map.empty oid (Card.enchantSlotMap face) modal gs
    Monad.guard (Natural.length legal == Modal.modeCount modal)
    Monad.guard (Foldable.any (\(extra, narrowing, spending, candidate) -> payableOn priced (Just (Seq.fromList (Set.toAscList legal))) extra spending narrowing pid oid (Cost.plus candidate cost)) candidates)
    pure cost

-- CR 601.2f: one candidate cost with every optional additional payment announced
-- so far added to it -- CR 118.8a's "any number of additional costs may be
-- applied", so a cost declared N times is added N times (CR 702.33c, CR 702.157a).
--
-- `face` is the spell's, whose own {X} a candidate paying none fixes at 0 in
-- these costs too (Cost.additionalAtX).
withOptionalPayments :: Maybe (Face.Face card) -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Cost.Type.Cost Keyword.Type.Keyword -> Cost.Type.Cost Keyword.Type.Keyword
withOptionalPayments face paid candidate =
  Map.foldrWithKey
    (\keyword times acc -> maybe acc (Foldable.foldl' Cost.plus acc . List.genericReplicate (Foldable.sum times) . Cost.additionalAtX face candidate . OptionalCost.cost) (Keyword.optionalCost keyword))
    candidate
    paid

-- CR 601.2b: the announcement of this spell's optional additional costs -- CR
-- 702.33a/b/c's kicker costs, CR 702.157a's squad, CR 702.175a's offspring, CR
-- 702.56a's replicate and CR 702.153a's casualty --
-- each answered as a count: the record CR 702.33d's designation is made of, and
-- empty for a player who declared none. A cost each instance pays at most once
-- is one question for all the spell's instances of it, its answer how many were
-- paid, recorded as the first that many (Keyword.paymentLimit says why that is
-- no choice); one Keyword.paidPerInstance names is a question per instance,
-- the prompt naming it and each answer that instance's own (CR 702.56b,
-- 702.157b, 702.174a), and any
-- other is one question for its instances' combined count.
--
-- Two conditions per cost, and each is entwineOffer's above:
--
--   1. The spell HAS that keyword, as some candidate's announcement makes it:
--      `questions` is optionalQuestions over the candidates' boards, and one is
--      asked only where a candidate `allows` it beside what is declared. CR
--      702.103b's bestowed spell is no creature spell, so an effect may give it
--      a cost its other candidates lack, or the reverse. Each rule's first
--      ability is a static ability of the spell itself (CR 702.33a, CR
--      702.157a).
--   2. Some candidate cost plus this one is payable -- CR 601.2f's "plus all
--      additional costs", at the X values gateXs names and with the same payableCost
--      predicate castability was gated on. An option the player cannot take is not
--      offered.
--
-- What it does NOT test is rule 700.2a's mode legality, which is the third of
-- entwine's: kicker widens no mode choice, so a spell with a kicker cost is
-- offered it whatever its modes are.
--
-- Neither condition is a choice being made for the player: an option the card does
-- not have, or that CR 118.3 says cannot be paid, is not an option. WHICH candidate
-- will carry the cost is not decided here -- castProposed narrows the candidates
-- once the answers are in -- and `candidates` is handed in for entwineOffer's
-- reason.
--
-- Payability is asked against the answers already given, which is what makes CR
-- 702.33b's two kicker costs one CR 601.2f total rather than two independent
-- offers: a player who has kicked once is asked about the second cost only if both
-- together are payable. How high a multikicker count may go is not gated here at
-- all -- the answer is honoured and then measured, which is Prompt.ChooseX's
-- posture, and castProposed rejects a cast whose announced total nothing can pay.
--
-- Nothing is a withdrawal (CR 734.1), after which nothing further is asked.
--
-- `boardOf` is the board a candidate's key prices it on (castProposed's
-- termsBoard), and each candidate comes with the X's it may be priced at under
-- the costs declared (payableCost's `among`).
--
-- `splicings` are the sets of cards whose spliced targets could lower the total
-- (loweringSplices), nothing spliced first: CR 702.47a's announcement comes
-- after these, and the total after both (CR 601.2f). The scenario
-- cr-601-2f-under-hinata-a-replicate-is-asked-for-the-target-torrent-of-stone-adds
-- proves it. Unprinted: an Arcane spell with a buyback, an entwine or an
-- optional cost its face prints would need them at those questions too.
--
-- `reaches`, given for a `bare` cast alone (castSpellWith), says whether what is
-- declared can still make a complete announcement, given the questions left. A
-- cost no such announcement pays is not offered, and one every such announcement
-- pays is declared unasked, there being nothing left to choose.
announceOptionalCosts :: (key -> GameState.GameState) -> (key -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Bool) -> [[(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)]] -> Seq.Seq ModeIndex.ModeIndex -> PlayerId.PlayerId -> ObjectId.ObjectId -> [(key, (Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural], ([AppliedReduction.AppliedReduction], ManaNarrowing.ManaNarrowing, ManaSpending.ManaSpending, Cost.Type.Cost Keyword.Type.Keyword)))] -> Maybe ([OptionalQuestion] -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Bool) -> [OptionalQuestion] -> GameState.GameState -> Game.Type.Game (Maybe (Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural)))
announceOptionalCosts boardOf allows splicings modes pid sid candidates reaches questions gs =
  let -- Priced on the board this one more declaration and the candidate would
      -- make (CR 601.2c's slots, castAimable).
      --
      -- `lawful` is `paid` with each answer held to its limit: an answer past one
      -- rejects the cast once every question is answered (allowsPaid, in
      -- castProposed) and closes none of the questions after it.
      payable question (paid, lawful) =
        let declared = declareOptional question paid
            pricedAt (key, (among, (extra, narrowing, spending, candidate))) cards =
              let board = stampSpliced (fmap fst cards) sid (Cost.stampPaidCosts declared sid (boardOf key))
                  face = Game.faceOf sid board
                  owed = Cost.plus (withOptionalPayments face paid candidate) (Cost.additionalAtX face candidate (questionCost question))
               in payableCost (among declared) (Just modes) Nothing extra spending narrowing (proposalReads pid sid board) pid sid board (Foldable.foldl' Cost.plus owed (fmap snd cards))
         in Foldable.any (\priced -> allows (fst priced) (declareOptional question lawful) && Foldable.any (pricedAt priced) splicings) candidates
      -- What `times` payments record. A once-each cost's count is that many of
      -- the object's own instances paid once; an unlimited one asked together is
      -- one combined count. An instance asked apart is its own entry, which
      -- Cost.nextPromise reads back for a gift.
      recorded question times paid = case (questionInstance question, questionLimit question) of
        (Just which, _) -> Map.insertWith Map.union (questionKeyword question) (Map.singleton which times) paid
        (Nothing, Just _) -> Map.insert (questionKeyword question) (Map.fromList (fmap (\i -> (KeywordInstance.Own i, 1)) [1 .. times])) paid
        (Nothing, Nothing) -> Map.insert (questionKeyword question) (Map.singleton (KeywordInstance.Own 1) times) paid
      ask announced asking = case (announced, asking) of
        (Just answered@(paid, lawful), question : later) ->
          let possible = maybe (const True) ($ later) reaches
              declared = declareOptional question paid
              answering times = (recorded question times paid, recorded question (maybe times (min times) (questionLimit question)) lawful)
              result
                -- An instance asked nothing still holds its place.
                | not (payable question answered && possible declared) = pure (Just (if Maybe.isJust (questionInstance question) then answering 0 else answered))
                | questionLimit question == Just 1 && not (possible paid) = pure (Just (declared, declareOptional question lawful))
                | otherwise = do
                    decision <- Game.choose (Prompt.ChooseKicker (Decide.deciderFor pid gs) pid sid (OptionalCostSource.OfKeyword (questionKeyword question)) (questionInstance question) (questionLimit question))
                    pure $ case decision of
                      KickerDecision.Pays times -> Just (answering times)
                      KickerDecision.Withdraws -> Nothing
           in result
        _ -> pure announced
   in fmap (Map.filter (Foldable.any (> 0)) . fst) <$> Foldable.foldlM ask (Just (Map.empty, Map.empty)) (List.tails questions)

-- CR 601.2b: one question announceOptionalCosts may ask about an optional
-- cost -- the instance it is about where each is asked apart
-- (Keyword.paidPerInstance), how many times it may be paid, and the cost.
data OptionalQuestion = MkOptionalQuestion
  { questionKeyword :: Keyword.Type.Keyword,
    questionInstance :: Maybe KeywordInstance.KeywordInstance,
    questionLimit :: Maybe Natural.Type.Natural,
    questionCost :: Cost.Type.Cost Keyword.Type.Keyword
  }

-- Every question the spell's optional costs make, in announcement order, given
-- how many instances of each keyword it has (Cost.spellKeywords).
optionalQuestions :: Map.Map Keyword.Type.Keyword Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [OptionalQuestion]
optionalQuestions instances pid sid gs = do
  keyword <- Keyword.optionalCosts (Map.keysSet instances)
  OptionalCost.MkOptionalCost cost limit <- Maybe.maybeToList (Keyword.optionalCost keyword)
  if Keyword.paidPerInstance keyword
    then fmap (\which -> MkOptionalQuestion keyword (Just which) limit cost) (Projection.keywordInstances keyword sid (Game.asSpell pid sid gs))
    else [MkOptionalQuestion keyword Nothing (Keyword.paymentLimit (Map.findWithDefault 1 keyword instances) keyword) cost]

-- The questions of every board, each asked once, at the most any board lets it
-- be paid.
mergedQuestions :: [[OptionalQuestion]] -> [OptionalQuestion]
mergedQuestions boards =
  let named question = (questionKeyword question, questionInstance question)
      every = Foldable.concat boards
      widest question = question {questionLimit = fmap Foldable.maximum (traverse questionLimit (filter ((== named question) . named) every))}
   in fmap widest (ListUtils.nubOrdOn named every)

-- CR 601.2b: does a spell whose optional costs make these questions have every
-- cost `paid` declares, each no more times than it may be paid?
allowsPaid :: [OptionalQuestion] -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Bool
allowsPaid questions paid =
  let within keyword entries question =
        questionKeyword question == keyword && case questionInstance question of
          Nothing -> atMost question (Foldable.sum entries)
          Just which -> Map.keysSet entries == Set.singleton which && atMost question (Foldable.sum entries)
      atMost question times = maybe True (times <=) (questionLimit question)
      -- One entry per instance where each is asked apart.
      parts keyword entries
        | Keyword.paidPerInstance keyword = fmap (uncurry Map.singleton) (Map.toList entries)
        | otherwise = [entries]
      allowed (keyword, entries) = Foldable.all (\part -> Foldable.any (within keyword part) questions) (parts keyword (Map.filter (> 0) entries))
   in Foldable.all allowed (filter (Foldable.any (> 0) . snd) (Map.toList paid))

-- `paid` with this question's cost declared once more, for the instance asked
-- about or, for a cost asked once, the next of the object's own.
declareOptional :: OptionalQuestion -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural)
declareOptional question paid =
  let keyword = questionKeyword question
      next = KeywordInstance.Own (Natural.length (Map.findWithDefault Map.empty keyword paid) + 1)
   in Map.insertWith Map.union keyword (Map.singleton (Maybe.fromMaybe next (questionInstance question)) 1) paid

-- CR 601.2b/601.2f: `payable` on `board` and `cost` under SOME optional
-- additional cost's declaration (gateDeclarations), priced on the board it
-- stamps, so a reduction "if it's bargained" lowers the total a cast is gated
-- at. The one wrapper castableUnderHeld and castableWhenOffered both ask.
--
-- `boardReads` is proposalReads of `board`, and `payable` is handed proposalReads
-- of the board it is asked on: `boardReads` where no declaration stamps anything
-- new, so the readers on that board share one gather (#9713, #10847).
--
-- `admits` is asked of each stamped board: CR 601.2e takes back a declaration
-- it refuses, so none is priced.
--
-- CR 601.2c / 700.2h: and with SOME of the mode selections pricedSelections
-- names, its modes' costs added. `payable` is told the declaration and the
-- selection, so targets and price are asked of the same ones. The scenarios
-- bloodchief-s-thirst-is-not-offered-* and
-- phantom-interference-is-not-offered-on-three-islands-with-no-spell-to-counter
-- prove it.
--
-- CR 702.47d / 601.2f: and with SOME of the splices whose targets could lower
-- the total (loweringSplices).
payableDeclaring :: (GameState.GameState -> Bool) -> (Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> ProposalReads -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool) -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableDeclaring admits payable boardReads@(MkProposalReads _ spell _) pid oid board cost =
  let unpaid = maybe False (Map.null . Object.paidCosts) (Game.lookupObject oid board)
      modeCosts = foldMap Face.modeCosts (Game.faceOf oid board)
      withModes modes priced = maybe priced (Cost.plus priced) (modeCostTotal modeCosts =<< modes)
      declaring paid =
        let stamped = Cost.stampPaidCosts paid oid board
            asked = payable paid
            stampedReads = if Map.null paid && unpaid then boardReads else proposalReads pid oid stamped
            -- Nothing spliced first, so no splice is looked for where the
            -- spell is payable without one.
            -- CR 601.2a: its targets are judged with the spell on the stack. The
            -- scenario
            -- cr-601-2a-under-hinata-kodama-s-reach-is-offered-for-the-splice-target-its-move-frees
            -- proves it.
            onStack = Game.asSpell pid oid stamped
            splicings = List.subsequences (loweringSplices spell pid oid stamped (spliceable pid oid (Target.wholePools onStack) onStack))
            askedWith cards modes = asked modes stampedReads (stampSpliced (fmap fst cards) oid stamped) (Foldable.foldl' Cost.plus (withModes modes (withOptionalPayments (Game.faceOf oid board) paid cost)) (fmap snd cards))
         in Foldable.any (\cards -> Foldable.any (askedWith cards) (pricedSelections oid stamped)) splicings
   in Foldable.any declaring (filter (\paid -> admits (Cost.stampPaidCosts paid oid board)) (Cost.gateDeclarations (Map.keysSet (PC.keywords spell))))

-- CR 702.47c: the printings whose rules text the spell gains, in the order CR
-- 702.47b's announcement gave them.
stampSpliced :: [ObjectId.ObjectId] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampSpliced cards sid gs =
  let printings = Seq.fromList (Maybe.mapMaybe (\cid -> Game.printingIdOfSource . Object.source =<< Game.lookupObject cid gs) cards)
   in gs {GameState.objects = Map.adjust (\o -> o {Object.spliced = printings}) sid (GameState.objects gs)}

-- CR 702.47d: the target slots the text spliced onto the spell adds, under the
-- text changes reaching it: CR 702.47c makes that text the spell's own.
splicedSlots :: ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
splicedSlots sid gs = case Game.lookupObject sid gs of
  Just obj | not (Seq.null (Object.spliced obj)) -> fmap (Projection.rewriteTargetSlot (Projection.textChangesAffecting sid gs)) (Game.splicedTargetSlots obj gs)
  _ -> Map.empty

-- CR 702.47c: the priced board with these cards spliced onto the spell, so CR
-- 601.2f's per-target changes count the targets they bring. The board's reads
-- stand: spliced text is no characteristic any of them asks for.
splicedUnder :: [ObjectId.ObjectId] -> ObjectId.ObjectId -> PricedBoard -> PricedBoard
splicedUnder cards sid priced@(MkPricedBoard board boardReads snapshot sources pools)
  | Foldable.null cards = priced
  | otherwise = MkPricedBoard (stampSpliced cards sid board) boardReads snapshot sources pools

-- CR 702.47a/b: the splice ability a card in the caster's hand offers the spell
-- being cast, with the cost it adds -- the first one whose [quality] the spell
-- has, and only if every target the card's text asks for can be chosen.
--
-- Read off the card's PROJECTED keywords, so a granted splice ability is offered
-- as a printed one is; its text is the printing's, which is what
-- Game.splicedModes reads back.
spliceOffer :: PlayerId.PlayerId -> ObjectId.ObjectId -> Target.Pools -> GameState.GameState -> ObjectId.ObjectId -> Maybe (ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)
spliceOffer pid sid pools gs cid = do
  face <- Game.faceOf cid gs
  splicing <- Foldable.find (\splicing -> PlayerEffect.matchesObjectFrom (PlayerEffect.liveSource (Just cid)) (Splice.onto splicing) sid gs) (Keyword.splices (Map.keysSet (Projection.keywordsOf cid gs)))
  let -- CR 612.1: the text as the spell will have it, the text changes reaching
      -- the spell applied (splicedSlots).
      modal = Face.spell (textChangedSpell sid gs face)
      -- CR 702.47c: the spell it is spliced onto keeps its own targets beside these.
      requirements = foldMap (\host -> Target.requirementsOf (Card.enchantSlotMap host) (Face.spell (textChangedSpell sid gs host))) (Game.faceOf sid gs) <> Target.requirementsOf Map.empty modal
      fillable = Target.fillableModesGiven StackObjectKind.Spell Nothing requirements pools (Just pid) Map.empty sid Map.empty modal gs
      every = List.genericTake (Modal.modeCount modal) (fmap ModeIndex.MkModeIndex [0 ..])
  Monad.guard (Foldable.all (\x -> Set.member x fillable) every)
  pure (cid, Splice.cost splicing)

-- CR 702.47a: every splice the caster's hand offers the spell (spliceOffer),
-- the spell's own card left out while it is still there (CR 601.2a).
spliceable :: PlayerId.PlayerId -> ObjectId.ObjectId -> Target.Pools -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)]
spliceable pid sid pools gs = Maybe.mapMaybe (spliceOffer pid sid pools gs) (filter (/= sid) (Game.zoneMembers Zone.Hand pid gs))

-- CR 702.47d / 601.2f: the splices among `offers` whose targets could lower the
-- total: those adding one, where a cost change reads the targets. The scenario
-- cr-601-2f-under-hinata-kodama-s-reach-is-offered-for-the-target-torrent-of-stone-adds
-- proves it. `spell` is the spell's projection (Cost.asSpellProjected).
loweringSplices :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)] -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)]
loweringSplices spell pid sid gs offers
  | Cost.readsTargets spell pid sid gs = filter (\(cid, _) -> not (Map.null (splicedSlots sid (stampSpliced [cid] sid gs)))) offers
  | otherwise = []

-- CR 702.27a's designation, written onto the spell's own stack incarnation: "if
-- the buyback cost was paid". Read back by Parun.Engine.Resolve.finishSpell, which
-- is the one place rule 702.27a's rewrite is minted as a replacement row over CR
-- 608.2n's move (Parun.Engine.Replacement.installBuybackReturn).
--
-- Cost.stampPaidCosts' shape above in every respect: an idempotent write of a field no
-- layer computes, one direction only, rule 702.27a giving no way to unpay the
-- cost and CR 400.7 ending the record with the incarnation.
stampBoughtBack :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampBoughtBack sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.boughtBack = True}) sid (GameState.objects gs)
    }

-- CR 601.2b: record on the spell the keyword that offered the candidate the
-- announcement settled on (`castFor`), read back by Quantity.CastUsing.
-- Cost.stampPaidCosts' shape: an idempotent write of a field no layer computes, which a
-- rejected proposal takes back with the spell.
stampCastUsing :: Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampCastUsing castFor sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castUsing = castFor}) sid (GameState.objects gs)
    }

-- CR 702.152b: which instance of that keyword was paid for, stampCastUsing's
-- neighbour (CandidateCost.instanced).
stampCastInstance :: Maybe KeywordInstance.KeywordInstance -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampCastInstance instanced sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castInstance = instanced}) sid (GameState.objects gs)
    }

-- CR 702.152b: the candidate once per instance of its keyword the proposed
-- spell `sid` has, for a Keyword.castPerInstance one. One for all the spell's
-- own instances and one per grant: two of its own, or two from one grant, are
-- kept and lost together, so nothing tells which was paid.
candidatePerInstance :: ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> [CandidateCost.CandidateCost]
candidatePerInstance sid board candidate =
  let isFirst which = case which of
        KeywordInstance.Own n -> n == 1
        KeywordInstance.Granted _ _ n -> n == 1
   in case CandidateCost.keyword candidate of
        Just keyword
          | Keyword.castPerInstance keyword,
            instances@(_ : _) <- filter isFirst (Projection.keywordInstances keyword sid board) ->
              fmap (\which -> candidate {CandidateCost.instanced = Just which}) instances
        _ -> [candidate]

-- CR 400.7g: record on the spell the granted ability that ALLOWED it to be cast,
-- so that ability "continues to apply to the new object that card became".
-- stampCastUsing's shape above -- an idempotent write of a field no layer
-- computes -- and its neighbour for a reason: the two answer different questions
-- about one announcement, `castUsing` which cost was paid and this which ability
-- the spell still has. Parun.Engine.Projection.castGrantGathered turns it back
-- into a layer-6 grant. CR 611.2f's keywords join it (castGrantsOf).
stampCastGrants :: [Keyword.Type.Keyword] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampCastGrants granted sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castGrants = granted}) sid (GameState.objects gs)
    }

-- CR 601.2f: Object.castCostChanges, the cost changes of the permission the
-- spell `sid` is cast under.
stampCastCostChanges :: [CostReduction.CostReduction] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampCastCostChanges changes sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castCostChanges = changes}) sid (GameState.objects gs)
    }

-- What stampCastGrants writes: the granted keyword that allowed the cast (CR
-- 400.7g), then `rows`, each keyword a player effect gives the spell as it is
-- cast (CR 611.2f, PlayerEffect.spellKeywords), then `held`, the keywords the exile
-- permission it is cast under gives it (CR 400.7h, 613.1f;
-- ExilePlayPermission.keywords).
castGrantsOf :: [Keyword.Type.Keyword] -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> [Keyword.Type.Keyword] -> GameState.GameState -> [Keyword.Type.Keyword]
castGrantsOf held castFor sid rows gs = Maybe.maybeToList (grantedCastKeyword castFor sid gs) <> rows <> held

-- CR 400.7g's premise, asked of the keyword CR 601.2b's announcement settled on:
-- does it ALLOW the card to be cast, and was it GRANTED rather than printed?
--
-- The first half is Keyword.permissionsFor's, over the card types the projection
-- gives the object -- rule 400.7g is about an ability "that allows it to be
-- cast", so an alternative cost that states no permission (evoke, dash) carries
-- nothing HERE; Event.castForGrant stores its battlefield half (CR 611.3d). A REGRESSION FENCE and not a proved behaviour: dropping it leaves the
-- whole suite green (2026-09-16), no card in data/cards/ reading the keywords of
-- a spell cast for an alternative cost that grants no permission.
--
-- Warp passes it too: rule 702.185a's "you may cast this card from your hand"
-- names the zone it allows the cast from, flashback's shape, though a hand
-- needs no permission
-- (docs/decisions/whether-a-warp-granted-to-a-card-in-a-hand-carries-onto-the-spell.md).
-- The scenario
-- tannuk-steadfast-second-warps-a-red-creature-card-that-is-exiled-at-the-next-end-step
-- proves it.
--
-- The second is the difference between the keywords the object HAS and its
-- copiable ones (CR 707.2). A printed flashback is in the seed of every
-- projection of the spell already, so carrying it would report CR 113.2c's two
-- instances of one ability; only an effect's grant is missing on the far side of
-- CR 400.7's move. Read through the projection and never off the face, so a card
-- that is a copy of something else is measured against what it copies.
-- Parun.CastSpec's "CR 613.1f a PRINTED flashback is ONE instance on the spell it
-- was cast for" proves that half.
grantedCastKeyword :: Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Maybe Keyword.Type.Keyword
grantedCastKeyword castFor oid gs = do
  keyword <- castFor
  let copiable = Projection.copiableCharacteristics oid gs
  Monad.guard (not (Foldable.null (Keyword.permissionsFor (PC.cardTypes copiable) keyword)) || not (Foldable.null (Keyword.warpCosts (Set.singleton keyword))))
  Monad.guard (not (Map.member keyword (PC.keywords copiable)))
  pure keyword

-- | CR 607.2a: the link `oid` has, in exile in `before`, to the object that
-- exiled it, which the move out drops with the card (CR 400.7); recorded on
-- the play's event for Voltaic Visionary's "a card exiled with this creature".
exileLinkLeaving :: ObjectId.ObjectId -> GameState.GameState -> Maybe ExileLink.ExileLink
exileLinkLeaving oid before
  | Game.zoneOf oid before == Just Zone.Exile = Map.lookup oid (GameState.exiledWith before)
  | otherwise = Nothing

-- CR 601.2a: record on the spell the zone it was moved to the stack from, and
-- whose hand, library or graveyard that was, which CR 400.7 otherwise leaves it no memory of. `asProposed` wrote the same value
-- onto the card before the move, for the gate; this is the write CR 601.2f's
-- pricing and every later reader see (Filter.WasCastFrom).
--
-- Game.stampBestowed's shape: an idempotent write of a field no layer computes.
-- Nothing means the id was unknown before the move, and a cast whose origin
-- nothing recorded taxes and discounts nobody.
stampCastFrom :: ObjectId.ObjectId -> Maybe Zone.Zone -> Maybe PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
stampCastFrom sid castFrom pileOf gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castFrom = Just (Game.castOrigin castFrom), Object.castFromPileOf = pileOf}) sid (GameState.objects gs)
    }

-- CR 723.3d: record on the spell that it was cast as a prepare spell -- cast
-- from the copy CR 723.3c minted -- which CR 400.7 would otherwise forget, so
-- Filter.IsPreparedSpell can answer
-- (docs/decisions/what-a-prepared-spell-names.md). stampCastFrom's shape above.
stampCastPrepared :: ObjectId.ObjectId -> Bool -> GameState.GameState -> GameState.GameState
stampCastPrepared sid prepared gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castPrepared = prepared}) sid (GameState.objects gs)
    }

-- CR 702.143c: record on the spell the turn the card it was became foretold,
-- which CR 400.7 would otherwise forget, so Quantity.WasForetold answers "this
-- spell was foretold" whatever cost it was cast for. stampCastFrom's shape above.
--
-- Harmless to the stamp's other readers: each asks about a card in exile
-- (Parun.Engine.Exile, Parun.Engine.Cost.permitsCastForetold, the exile arm of
-- Parun.Engine.Cost.costsFor), and the stamp dies with the spell's incarnation.
stampForetold :: ObjectId.ObjectId -> Maybe Natural.Type.Natural -> GameState.GameState -> GameState.GameState
stampForetold sid foretold gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.foretold = foretold}) sid (GameState.objects gs)
    }

-- CR 702.140a: "if you do, it becomes a mutating creature spell and targets a
-- non-Human creature with the same owner as this spell". The record of that
-- announcement, stamped at the moment CR 601.2b settles on the candidate rule
-- 702.140a offers, and read by Parun.Engine.Card.mutateSlotMapGiven at CR
-- 601.2c's target choice, at CR 608.2b's re-check and at CR 702.140b/702.140c's
-- fork in Parun.Engine.Stack.
--
-- Game.stampBestowed's shape in every respect: an idempotent write of a field
-- no layer computes, one direction only, rule 702.140a's choice being available
-- while casting and never after.
stampMutating :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampMutating sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.mutating = True}) sid (GameState.objects gs)
    }

-- CR 702.103a: was this the bestow candidate? Asked of the keyword that offered
-- the cost CR 601.2b's announcement settled on (Cast.castProposed's `castFor`),
-- which is the record Parun.Types.CandidateCost exists to keep.
castBestowed :: Maybe Keyword.Type.Keyword -> Bool
castBestowed castFor = case castFor of
  Just (Keyword.Type.Bestow _) -> True
  _ -> False

-- CR 702.140a, castBestowed's twin: was this the mutate candidate? Asked of the
-- same `castFor` tag.
castMutating :: Maybe Keyword.Type.Keyword -> Bool
castMutating castFor = case castFor of
  Just (Keyword.Type.Mutate _) -> True
  _ -> False

-- CR 702.103d: the board ONE candidate's cast is judged against -- "when casting
-- a spell bestowed, only its characteristics as modified by the bestow ability
-- are evaluated to determine if it can be cast". CR 719.3a says the same of the
-- prototype candidate -- "while casting a prototyped spell, use only its
-- alternative power, toughness, and mana cost when evaluating those
-- characteristics to see if it can be cast" -- so both stamps go on here. The two
-- are the whole of it for characteristics: every other keyword offering a cost
-- leaves the ones the gate reads exactly as they were, and gets only the
-- candidate's record (stampCastUsing). A third such keyword would join this fold
-- rather than needing a road of its own.
--
-- Applied to a state the caller only READS -- asProposed's posture, and one zone
-- earlier than the two stamps' real writes: the castability gate and CR 601.2b's
-- payability filter both have to price a candidate before the player has chosen
-- it, so each candidate gets its own copy of the board and none of them lands on
-- the game. Projection.bestowGathered and
-- Projection.View.baseCharacteristics are what make the stamps visible on a card
-- still lying in the zone it would be cast from.
proposedFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> CastAs.CastAs -> GameState.GameState -> GameState.GameState
proposedFor pid oid castAs gs = proposedUnder (Cost.permissionKeywords pid oid gs) pid oid castAs gs

-- proposedFor with `held` the keywords the exile permission the cast is made
-- under gives the spell (CR 400.7h), passed by castProposed for the spell on
-- the stack, which no longer carries that permission (CR 400.7).
proposedUnder :: [Keyword.Type.Keyword] -> PlayerId.PlayerId -> ObjectId.ObjectId -> CastAs.CastAs -> GameState.GameState -> GameState.GameState
proposedUnder held pid oid castAs gs =
  let castFor = CastAs.keyword castAs
      bestowedGs = if castBestowed castFor then Game.stampBestowed oid gs else gs
      -- CR 702.140a's stamp joins the fold for the TARGET gate rather than for a
      -- characteristic: `targetable` reads it to decide whether rule 702.140a's
      -- target can be chosen at all, which CR 601.2e would otherwise take the
      -- whole cast back for.
      mutatingGs = if castMutating castFor then stampMutating oid bestowedGs else bestowedGs
      prototypedGs = if CastAs.prototyped castAs then Projection.stampPrototyped oid mutatingGs else mutatingGs
      -- CR 601.2c's alternative targets: castAimable trims the slots by the
      -- candidate this tag names, as castProposed's own stamp lets it after the
      -- announcement.
      usingGs = stampCastUsing castFor oid prototypedGs
   in -- CR 400.7g joins the fold for the same reason the two stamps above are in
      -- it: CR 601.2b's payability filter prices each candidate before the player
      -- has chosen it, and a candidate offered by a GRANTED flashback is one whose
      -- spell has flashback (CR 106.6, Altar of the Lost). Inert on a card still
      -- lying in the zone it would be cast from -- castGrantGathered walks the
      -- STACK, rule 400.7g's own scope -- where the grant itself is still in
      -- force.
      --
      -- CR 611.2f's keywords join it for CR 601.2h's sake: a spell the next
      -- spell's convoke makes payable is a castable one; and CR 400.7h's a
      -- permission gives, for CR 601.2f's: undaunted lowers the total.
      stampCastGrants (castGrantsOf held castFor oid (PlayerEffect.spellKeywords pid oid usingGs) usingGs) oid usingGs

-- CR 601.3a asked of ONE candidate, through the board rule 702.103d says to judge
-- it on: Aether Storm's "creature spells can't be cast" stops Nyxborn Rollicker's
-- printed cost and leaves its bestow cost alone, off one card in one hand.
--
-- The PROHIBITION half alone, where `castable` below pairs it with payability:
-- the two are settled at different moments, since CR 601.2f's additional costs
-- (kicker, entwine) are announced after this and land on the candidate before
-- anything can say whether it is payable.
--
-- JUDGED rather than searched, which is the difference from CR 601.3a's lenience
-- (Parun.Engine.PlayerEffect.choiceCouldEscape). That rule lets a player BEGIN
-- while the choice is unmade, and parun reaches for it only where the choice is a
-- value it cannot enumerate -- CR 601.2b's X. A candidate cost is not such a
-- choice: it is one of a finite offered list, so rule 702.103d can be answered
-- for each of them exactly, and castSpellWith withholds the ones it answers no
-- for. CR 601.2e is why that is not merely tidier: the legality check comes
-- AFTER rule 601.2b's announcements, so a player who announced the prohibited
-- candidate under 601.3a's lenience would lose the whole casting there.
--
-- And the X search is told which candidate it is asked about, because CR
-- 107.3b fixes X at 0 for one that pays neither the mana cost nor an
-- alternative cost including X: Omniscience's {0} route on Molten Disaster is
-- an even spell however the printed {X}{R}{R} beside it might be announced.
-- A defined X (candidateChoice) is judged at the values it can take instead,
-- whatever the candidate pays.
--
-- The same rule withholds a candidate from a face printing a floor on X (CR
-- 101.1, Face.minimumX): CR 107.3b's 0 is below it, so Mind Grind cast "without
-- paying its mana cost" is no cast at all.
candidateAllowed :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
candidateAllowed pid oid proposed candidate =
  let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
      choice = candidateChoice pid oid board candidate
      fixedBelowFloor = case Game.faceOf oid board of
        Just face ->
          choice == VariableChoice.FixedAtZero
            && Face.minimumX face > 0
            && Cost.hasVariable (Cost.Type.MkCost (Face.manaCost face) [])
        Nothing -> False
   in not fixedBelowFloor && not (PlayerEffect.prohibitsCasting pid oid choice board)

-- CR 107.3: the X a candidate's announcement leaves, on the board it produces
-- (proposedFor). CR 107.3c's defined X comes first, whatever the candidate pays,
-- since CR 107.3a and 107.3b each apply only where the text defines none: the
-- values gateXs asks, one per player chosen before X. Otherwise
-- Cost.variableChoice of the candidate's cost.
candidateChoice :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> VariableChoice.VariableChoice
candidateChoice pid oid board candidate = case Cost.castChoice pid oid board of
  VariableChoice.Announced -> Cost.variableChoice (CandidateCost.cost candidate)
  choice -> choice

-- CR 601.3 / 601.2e: does the permission `way` (a castWays option) admit the
-- spell `candidate` makes, on the board its choice produces? At the X `x` where
-- one is named, else at every X the candidate leaves (candidateChoice); CR
-- 107.3b's fixed 0 either way. Molten Disaster through Fist of Suns'
-- {W}{U}{B}{R}{G} has mana value 2, so Glarb, Calamity's Augur's permission is
-- no way for it: the scenarios
-- cast-permission/cr-601-3-molten-disaster-cast-through-fist-of-suns-is-not-cast-under-glarb
-- and its -control prove it. Asked of each way and each X together, a cast is
-- offered only where one X is both admitted and payable (CR 601.2): the
-- scenarios cast-permission/cr-601-3-molten-disaster-under-glarb-is-not-offered-where-no-payable-x-reaches-mana-value-4
-- and cast-permission/cr-601-3-spoils-of-war-under-glarb-is-not-offered-where-no-opponent-gives-a-payable-x
-- prove it.
wayAdmits :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Bool
wayAdmits x pid oid proposed candidate way =
  let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
   in PlayerEffect.admitsUnder (choiceAt x pid oid board candidate) pid way oid board

-- CR 601.2 / 601.3: the X's of `costXs` at which one of `ways` admits the
-- spell (`admits`, wayAdmits at an X) and `aims` leaves it, the two asked of one
-- X together. An announced X is asked also where a way's verdict changes
-- (PlayerEffect.reachableXs), within CR 101.1's bounds: gateXs keeps Molten
-- Disaster's least X, which Glarb's permission refuses. `board` is the one
-- `candidate`, carrying the cost priced, produces.
admittedXs :: (Natural.Type.Natural -> CandidateCost.CandidateCost -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Bool) -> ([Natural.Type.Natural] -> [Natural.Type.Natural]) -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> [Natural.Type.Natural] -> [Natural.Type.Natural]
admittedXs admits aims ways pid oid board candidate costXs =
  let sampled way = case (way, candidateChoice pid oid board candidate, Filter.manaValue (Projection.viewOfObject oid board)) of
        (Just (_, grant), VariableChoice.Announced, Just base) ->
          announceableXs pid oid board (CandidateCost.cost candidate) (Maybe.mapMaybe Integer.toNatural (PlayerEffect.reachableXs (CastFromZone.matching grant) (PlayerEffect.variablesIn oid board) base))
        _ -> []
   in filter (\x -> Foldable.any (admits x candidate) ways) (aims (Set.toAscList (Set.fromList (costXs <> Foldable.concatMap sampled ways))))

-- CR 118.9 / 601.2e: does the effect that applied `candidate`'s alternative
-- cost (CandidateCost.granted) still apply it at the announced X `x`, on the
-- board candidateAllowed judged it on? True for a candidate no effect
-- applied. Fires of Invention admits Spoils of War through carol's X 1 and
-- not through bob's X 3: the scenario
-- spoils-of-war-under-fires-of-invention-is-re-asked-at-the-chosen-opponent-s-x
-- and its -control prove it.
grantAdmits :: Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
grantAdmits x pid oid proposed candidate = case CandidateCost.granted candidate of
  Nothing -> True
  Just offer ->
    let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
     in Foldable.elem offer (PlayerEffect.ratherThanManaCost (choiceAt (Just x) pid oid board candidate) pid oid board)

-- CR 107.3: the X a candidate is judged at: the X `x` where one is named,
-- else every X it leaves (candidateChoice); CR 107.3b's fixed 0 either way.
choiceAt :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> VariableChoice.VariableChoice
choiceAt x pid oid board candidate = case (candidateChoice pid oid board candidate, x) of
  (VariableChoice.FixedAtZero, _) -> VariableChoice.FixedAtZero
  (_, Just at) -> VariableChoice.Defined (Set.singleton at)
  (own, Nothing) -> own

-- CR 601.2c asked of ONE candidate, on the same board rule 702.103d judges it on:
-- a bestowed Nyxborn Rollicker is an Aura spell with enchant creature, so it is
-- announceable only where a creature is, while its printed cast targets nothing
-- and is announceable on an empty board.
--
-- CR 700.2a is the shape this follows -- "if one of the modes would be illegal
-- (due to an inability to choose legal targets, for example), that mode can't be
-- chosen" -- one announcement over, at CR 601.2b's cost rather than at its modes.
-- Neither is a choice made for the player: an announcement CR 601.2e would take
-- straight back is not an option, and withholding it is what keeps the engine
-- from offering a cast and then rejecting it.
--
-- Not part of `candidateAllowed` above, because the two are not asked at the same
-- moments: CR 601.2f's additional costs (kicker, entwine) land between them and
-- can add target slots, so a candidate's fillability is re-derived at CR 601.2c
-- proper (Cast.castProposed) against what the whole announcement chose.
--
-- `x` is the X it is asked at, or Nothing for any (fillableXs narrows those),
-- `modes` is targetable's, and `proposed` carries the declaration asked about
-- (candidateModes).
candidateFillable :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> CandidateCost.CandidateCost -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Bool
candidateFillable x pid oid name proposed candidate =
  let unseeded = proposedFor pid oid (CandidateCost.castAs candidate) proposed
      (seed, board) = seededX x oid unseeded
   in targetable seed (CandidateCost.keyword candidate) (Projection.project oid board) pid oid name board

-- CR 601.2b: the bindings a target slot reads X from, and `board` with X on the
-- spell too, where CR 202.3e counts it in the mana value a protection reads.
seededX :: Maybe Natural.Type.Natural -> ObjectId.ObjectId -> GameState.GameState -> (Map.Map SlotName.SlotName Binding.Type.Binding, GameState.GameState)
seededX mX oid board = case mX of
  Nothing -> (Map.empty, board)
  Just x -> (Map.singleton Binding.variableX (Binding.toAmount x), Cost.withSpellX x oid board)

-- CR 601.2b / 601.2c / 601.2e: where a target reads the X (Stir the
-- Grave's "mana value X or less"), the unseeded targets admit every recipient
-- some X could reach, and the cost some other X may pay, so a candidate is
-- castable only at an X where both hold: of the cost's own values (`costXs`,
-- gateXs) and the bound's (Activatable.boundXs), the ones its targets fill at.
-- `costXs` unchanged otherwise. The cast scenarios "Stir the Grave is not
-- offered where no X pays the cost and names a target" prove it. The bound's
-- are asked only of an X the caster announces: CR 107.3b's fixed 0 and CR
-- 107.3c's defined X are `costXs` already, and the scenarios
-- stir-the-grave-is-*-free-under-omniscience-* prove the first.
--
-- So where a permanent's protection or hexproof names a quality the X may give
-- the spell (CR 702.16b / 202.3e): `aimedXs` samples it. The scenarios
-- death-wind-is-not-offered-where-lavabrink-venturer-escapes-every-payable-x
-- and, for a slot only the announcement gives the spell (wholeSpellSlots),
-- nyxborn-hydra-is-not-offered-under-aether-storm-where-no-payable-x-can-target
-- prove it.
--
-- And only at an X whose spell has the ability offering the candidate
-- (offeredXs). A REGRESSION FENCE: Henzie "Toolbox" Torre's blitz is payable
-- only where the printed cost it equals keeps the cast offered.
--
-- `modes` is targetable's, and `proposed` carries the declaration priced.
fillableXs :: Maybe (Seq.Seq ModeIndex.ModeIndex) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> CandidateCost.CandidateCost -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]
fillableXs modes pid oid name proposed candidate cost allXs =
  let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
      fillsAt x = candidateFillable (Just x) pid oid name proposed candidate modes
   in case proposedFace oid name proposed of
        Just face -> fillingXs fillsAt pid oid board face candidate cost allXs
        Nothing -> offeredXs pid oid board candidate cost allXs

-- fillableXs for `face` on `board`, the board `candidate` produces, asking
-- `fillsAt` whether an X leaves its targets legal. castProposed asks it of the
-- modes chosen.
fillingXs :: (Natural.Type.Natural -> Bool) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> CandidateCost.CandidateCost -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]
fillingXs fillsAt pid oid board face candidate cost allXs =
  let costXs = offeredXs pid oid board candidate cost allXs
      sampled = aimedXs oid board face
      askedXs = case candidateChoice pid oid board candidate {CandidateCost.cost = cost} of
        VariableChoice.Announced -> Set.toAscList (Set.fromList (Activatable.boundXs (Cost.maximumX pid oid face board) (leastX (Just face) cost) (Face.spell face) board costXs <> announceableXs pid oid board cost sampled))
        _ -> costXs
   in if aimReadsX oid board face then filter fillsAt askedXs else costXs

-- CR 601.2c: does the X announced for `face` decide what it can target -- a slot
-- reading it, or a permanent's protection or hexproof (aimedXs)?
aimReadsX :: ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Bool
aimReadsX oid board face = Activatable.boundReadsX (Face.spell face) || not (Foldable.null (aimedXs oid board face))

-- CR 702.11d / 702.16b / 202.3e: the values of X that sample every verdict the
-- battlefield's hexproof and protection abilities can give the targeting spell
-- `face` makes by its mana value. Empty where none does, or no {X} varies it.
aimedXs :: ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> [Natural.Type.Natural]
aimedXs oid board face =
  let variables = PlayerEffect.variablesIn oid board
      whole = wholeSpellSlots (Projection.project oid board) oid board
   in if variables <= 0 || Foldable.null (Target.requirementsOf whole (Face.spell face))
        then []
        else case (Target.aimedQualities (Projection.projectAll board) board, Filter.manaValue (Projection.viewOfObject oid board)) of
          (Filter.Type.Or [], _) -> []
          (quality, Just base) -> Maybe.mapMaybe Integer.toNatural (PlayerEffect.reachableXs quality variables base)
          _ -> []

-- CR 601.2b / 601.2e: `costXs` less each X at which the spell on `board` would
-- not have the keyword ability offering `candidate` (Cost.offeredAt), an X its
-- caster announces asked also where that verdict changes (Cost.keywordXs),
-- within CR 101.1's bounds. The scenario
-- henzie-does-not-offer-endless-one-a-blitz-three-mountains-cannot-bring-to-mana-value-4
-- proves it.
offeredXs :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]
offeredXs pid oid board candidate cost costXs
  | Maybe.isNothing (CandidateCost.keyword candidate) = costXs
  | otherwise = case Cost.keywordXs pid oid board of
      [] -> costXs
      sampled ->
        let asked = if candidateChoice pid oid board candidate {CandidateCost.cost = cost} == VariableChoice.Announced then announceableXs pid oid board cost sampled else []
         in filter (\x -> Cost.offeredAt x pid oid board candidate) (Set.toAscList (Set.fromList (costXs <> asked)))

-- CR 101.1: the values of `xs` a cast for `cost` may announce as X, between the
-- floor (leastX) and the ceiling (Cost.maximumX) the face on `board` prints.
announceableXs :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]
announceableXs pid oid board cost =
  let face = Game.faceOf oid board
      ceiling_ = (\f -> Cost.maximumX pid oid f board) =<< face
   in filter (\x -> x >= leastX face cost && Foldable.all (x <=) ceiling_)

-- CR 601.3e / 719.3a: CR 601.3's zone permission asked of ONE candidate, on the
-- board its own choice produces: Serra Paragon admits a graveyard Autonomous
-- Assembler's prototyped cast (mana value 2) and not its printed one (5).
-- cardGatesOk's lookahead lets the cast begin; this withholds the candidates the
-- permission does not name, so none is offered and then refused at CR 601.2e.
-- data/scenarios/cast-permission/cr-601-3e-serra-paragon-admits-the-prototyped-assembler-and-not-the-printed-one.json
-- is the proof.
--
-- Asks permittedFrom of the zone the card lies in, not inCastableZone's
-- membership: cardGatesOk asked that, and no stamp moves the card.
--
-- At the candidate's own X (candidateChoice), so CR 107.3b's free cast is
-- judged at X 0: Molten Disaster through Fist of Suns' {W}{U}{B}{R}{G} is not
-- admitted by Glarb, Calamity's Augur. Which of several permissions admits that
-- candidate is wayAdmits'.
candidateInZone :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
candidateInZone pid oid name proposed candidate =
  let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
      choice = candidateChoice pid oid board candidate
   in case (Game.zoneOf oid board, proposedFace oid name board) of
        (Just zone, Just face) -> permittedFrom choice pid oid face board zone
        (Nothing, Just _) -> permittedOutside choice pid oid name board
        _ -> False

-- CR 400.11 / 601.3: may this player cast this stand-in for a card outside the
-- game (Event.offerOutside)? Only a CastFrom permission opening outside the game
-- allows it, or, for a copy a StoredEffects.copyCasts row stands in
-- (GameState.copyStandIns), the open permission the copy carries; no rule does.
-- That row's is a permission to cast "a spell with that name", so it admits
-- only the face `name` is the row's name.
permittedOutside :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
permittedOutside choice pid oid name gs =
  not (Foldable.null (PlayerEffect.castPermissionsFrom choice pid CastOrigin.OutsideTheGame oid gs))
    || (fmap ActiveCopyCast.name (Game.copyCastOf oid gs) == Just name && not (Foldable.null (Expiry.openPermissions pid oid gs)))

-- CR 601.3: the zones a spell can be cast from at all, in the engine's
-- canonical order -- what castableSpells scans, and the list inCastableZone
-- walks, so the two can never disagree about where to look.
--
-- The LIBRARY is in the list for one permission only: "you may cast spells from
-- the top of your library", which Garruk's Horde narrows to creature spells,
-- Future Sight states unrestricted, and Johann, Apprentice Sorcerer budgets at
-- once each turn. pileCandidates narrows it to the top card and permittedFrom's
-- own arm permits it.
-- Panglacial Wurm is NOT that road -- its permission is scoped to a search in
-- progress rather than to the whole game, and castableWhileSearching walks the
-- library for it separately.
castZones :: [Zone.Zone]
castZones = [Zone.Hand, Zone.Graveyard, Zone.Exile, Zone.Command, Zone.Library]

-- May THIS player cast THIS half of THIS object from this zone of castZones --
-- where a permission turns into a zone. False for every other zone.
--
-- Takes the object and the board, where a card-carried permission would need
-- only the face: CR 716.3d's permission is state on ONE exiled incarnation and
-- names ONE player, so no function of a Face could answer for it.
permittedFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Zone.Zone -> Bool
permittedFrom choice pid oid face gs zone = case zone of
  -- CR 304.1 / 307.1: the rules' own allowance is worded "from their
  -- hand", so the hand needs no permission of its own. A prohibition taking
  -- it away (CR 702.127a's second static ability, Haakon's "but not from
  -- anywhere else") is printedRestrictionsOk's, which every cast road asks.
  --
  -- WHOSE hand, which zoneCandidates no longer answers: that list offers
  -- every player's, so rule 304.1's "their hand" is this conjunct and a
  -- permission naming somebody else's (Sen Triplets) is the disjunct beside
  -- it; see #2169. CR 400.1 gives each player their own hand and CR 400.3
  -- keeps a card in its owner's, so the owner is the seat rule 304.1 names.
  Zone.Hand -> ownedBy pid oid gs || PlayerEffect.mayCastFrom choice pid Zone.Hand oid gs
  Zone.Graveyard -> permitsCastFromGraveyard choice pid oid face gs
  Zone.Exile -> permitsCastFromExile choice pid oid face gs
  -- CR 903.8: "a player may cast a commander they own from the command
  -- zone". A
  -- FORMAT's permission, not a card's, which is why it is asked of
  -- Parun.Engine.Commander rather than read off the face -- see that module.
  -- The owner test is inside isCommander's caller: rule 903.8 lets only the
  -- commander's owner cast it from there.
  Zone.Command -> Commander.canCastFromCommandZone pid oid gs
  -- CR 601.3 / Garruk's Horde: ONE permission, where the graveyard arm
  -- above reads two. No card grants this about ITSELF, so there is no
  -- object-scoped arm to read beside the player-scoped one, and the
  -- nearest thing -- Panglacial Wurm's
  -- CastingPermission.CastFromLibraryWhileSearching -- is deliberately not
  -- read here: the card's "While you're searching your library" scopes it
  -- to a search in progress, which castableWhileSearching answers
  -- instead.
  --
  -- The FACE goes unread, where the graveyard arm needs it: the
  -- permission's Filter is matched against the object's projection, which
  -- the caller has already stamped to the half being proposed
  -- (asProposed), so the narrowing "creature spells" reads the chosen half
  -- without this arm naming it.
  Zone.Library -> PlayerEffect.mayCastFrom choice pid Zone.Library oid gs
  -- No other zone is in castZones.
  _ -> False

-- CR 601.3: may this player cast this half of this exiled card? SEVEN INDEPENDENT
-- PERMISSIONS, any of which suffices, because the rules state seven: exileOpen's
-- six below, and a player's CR 601.3 CastFrom grant naming exile (Dawnhand
-- Dissident's).
-- The first is Object.playPermissions', whose two conjuncts are below and
-- whose second is why a card its own Adventure exiled offers only the creature
-- half, while the same card in a hand -- or exiled by some other effect --
-- offers both; the second is CR 702.170d's
-- plotted card, which Cost.permitsCastPlotted answers; the third is CR 702.143a's
-- foretold card, which Cost.permitsCastForetold answers; the fourth is CR 723.3c's
-- prepare copy, which permitsCastPrepared answers; the fifth is CR 702.185a's
-- warped card, which permitsCastWarped answers; the sixth is a permission the
-- card carries for itself (CR 113.6f), Khan, Vengeful Heart's "you may cast this
-- card from exile", by its owner (CR 109.5).
--
--   * Some permission in Object.playPermissions names the player -- which is
--     what keeps a permission from being an offer to the table. Each written
--     either by CR 716.3d's own "for as long as that card remains exiled, that
--     player may play it" or by an Effect.GrantPlayFromExile a card states.
--   * CR 716.3d's "it can't be cast as an Adventure THIS WAY" -- so the proposed
--     face must not be the Adventure one, and only under rule 716.3d's own
--     permission (heldAdmits), so another permission the card holds still
--     allows it. "This way" is what scopes it, and the rule spells the scope
--     out: "although other effects that allow a player to cast it may allow a
--     player to cast it as an Adventure". Parun.CastSpec's "CR 716.3d another
--     effect's permission allows the Adventure half" and Parun.AdventureSpec's
--     "CR 716.3d from exile the creature is castable and the Adventure is not"
--     are the pair that proves both directions.
permitsCastFromExile :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastFromExile choice pid oid face gs =
  exileOpen True pid oid face gs || PlayerEffect.mayCastFrom choice pid Zone.Exile oid gs

-- permitsCastFromExile's six permissions an exiled card carries for itself,
-- without a player's CR 601.3 CastFrom grant (Dawnhand Dissident's): a cast one
-- of these admits need be made under no such grant, so it pays none of that
-- grant's additional costs (castWays). `foretold` says whether CR 702.143a's
-- permission counts, which castWays asks only of a foretell cost.
exileOpen :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
exileOpen foretold pid oid face gs =
  exileGranted foretold pid oid face gs
    || Cost.ownPermissionOpens Zone.Exile pid oid face gs

-- exileOpen's five permissions something other than the card's own text gives
-- it: what a card exiled face down may still be cast under, its text being
-- none until it is turned up (CR 406.3a, faceDownGateOk).
exileGranted :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
exileGranted foretold pid oid face gs =
  Foldable.any (heldAdmits oid face gs) (Expiry.openPermissions pid oid gs)
    || Cost.permitsCastPlotted pid oid gs
    || (foretold && Cost.permitsCastForetold pid oid gs)
    || permitsCastPrepared pid oid gs
    || permitsCastWarped pid oid gs

-- CR 723.3c's own permission, the FOURTH of permitsCastFromExile's disjuncts:
-- "for as long as the copy remains in exile, the prepared permanent's controller
-- may cast the copy."
--
-- Read LIVE off the permanent the copy names rather than off an
-- Object.playPermissions entry stamped at the mint, and the rule is why: it
-- names the prepared permanent's CONTROLLER, which CR 613.1b can move while the
-- copy sits in exile. A stored seat would keep letting the old controller cast
-- it.
--
-- Parun.Engine.Prepare.copyStands is the rest of the sentence -- the permanent is
-- still on the battlefield and still prepared -- and the same read the CR 704.5e
-- exception takes, so the copy is castable exactly while it is allowed to be in
-- exile. Nothing about the FACE is asked: the copy's printing has one, and CR
-- 716.3d's Adventure exclusion is scoped to rule 716.3d's own permission.
permitsCastPrepared :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsCastPrepared pid oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just copy -> case Object.preparedCopyOf copy of
    Nothing -> False
    Just permanentId -> Prepare.copyStands copy gs && Projection.controllerOf permanentId gs == Just pid

-- CR 716.3d's "it can't be cast as an Adventure this way": may `face` be cast
-- under this held permission? Not the Adventure face under a permission rule
-- 716.3d itself wrote, rather than an Effect.GrantPlayFromExile a card states.
-- Nor, CR 601.3, a spell none of whose card types (CR 205.2b) the permission's
-- per-type budget has left (unspentTypes): the types projected on `board`, the
-- proposal's stamp of `oid`, so an effect on cards outside the battlefield
-- widens them as spendPlayBudget's spend does. The scenario
-- cr-601-3-aminatous-augury-casts-hill-giant-as-the-artifact-encroaching-mycosynth-made-it
-- proves it.
--
-- Nor any face but the Adventure one under a permission to cast the card as an
-- Adventure (verbAdmits). Nor, CR 601.3e, a spell without the quality the
-- permission states: Chandra, Hope's Beacon's "an instant or sorcery spell"
-- admits an exiled Bonecrusher Giant's Stomp and not the Giant. Judged on
-- `board`, as PlayerEffect.mayCastFrom's is. The scenario
-- chandra-hopes-beacon-casts-stomp-and-not-bonecrusher-giant proves it.
--
-- A classification of the PERMISSION, never of the effect that wrote one --
-- ExilePlayPermission.origin has two arms and neither names a card.
heldAdmits :: ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
heldAdmits oid face board permission =
  not (Card.isAdventure face && ExilePlayPermission.origin permission == PlayPermissionOrigin.Adventure)
    && verbAdmits face permission
    && maybe True (not . Set.null) (unspentTypes (PC.cardTypes (Projection.project oid board)) permission)
    && Filter.matches (Projection.sourceContext board (Just (ExilePlayPermission.player permission)) (ExilePlayPermission.source permission)) (Projection.viewOfObject oid board) (ExilePlayPermission.matching permission)

-- CR 601.3 / 716.3: may `face` be cast under this permission's verb? Mosswood
-- Dreadknight's "you may cast it ... as an Adventure" admits the Adventure face
-- alone, and The Omenkeel's "you may play lands" admits none; every other verb
-- admits any face. The scenarios
-- cr-716-3-mosswood-dreadknight-casts-dread-whispers-from-its-graveyard-but-not-the-creature
-- and the-omenkeel-plays-an-exiled-mdfc-by-its-land-face-and-casts-none-of-the-cards
-- prove it.
verbAdmits :: Face.Face Card.Type.Card -> ExilePlayPermission.ExilePlayPermission -> Bool
verbAdmits face permission = case ExilePlayPermission.verb permission of
  PermissionVerb.CastAsAdventure -> Card.isAdventure face
  PermissionVerb.PlayLand -> False
  PermissionVerb.Cast -> True
  PermissionVerb.Play -> True

-- CR 305.1 / 601.3: does a permission with this verb let a land be played? Cast
-- and CastAsAdventure never do (CR 305.9).
verbPlaysLand :: PermissionVerb.PermissionVerb -> Bool
verbPlaysLand verb = case verb of
  PermissionVerb.Play -> True
  PermissionVerb.PlayLand -> True
  PermissionVerb.Cast -> False
  PermissionVerb.CastAsAdventure -> False

-- CR 601.3: does some open permission in Object.playPermissions name this
-- player and admit this face (heldAdmits)? Asked of a cast from a graveyard.
permitsCastUnderPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastUnderPermission pid oid face gs = Foldable.any (heldAdmits oid face gs) (Expiry.openPermissions pid oid gs)

-- CR 601.3 / 205.2b: which of `types` a spell may still be cast as under this
-- permission's per-type budget (PlayAllowance.EachCardTypeBut); Nothing for a
-- permission with no such budget.
unspentTypes :: Set.Set CardType.CardType -> ExilePlayPermission.ExilePlayPermission -> Maybe (Set.Set CardType.CardType)
unspentTypes types permission = case fmap PlayBudget.remaining (ExilePlayPermission.budget permission) of
  Just (PlayAllowance.EachCardTypeBut spent) -> Just (Set.difference types spent)
  _ -> Nothing

-- Object.playPermissions on their own -- whichever rule wrote each, with none
-- of permitsCastFromExile's other disjuncts and without its Adventure
-- conjunct: does some permission the object holds name THIS player? Asked in
-- exile and a graveyard; a cast from a graveyard asks permitsCastUnderPermission.
--
-- This is the conjunct the land side shares, through
-- permitsLandPlayUnderPermission below, which Parun.Engine.Action.playableLands
-- asks of a land in exile or a graveyard (CR 305.1's special action rather than
-- a cast). None of the other disjuncts may be shared: CR 702.170d ("a plotted
-- card's owner may cast it"), CR 702.143a ("they may cast that card") and CR
-- 702.185a ("its owner may cast this card") each permit a CAST and nothing
-- else, so a land carrying any of those keywords would still get no land play
-- out of it.
--
-- The Adventure conjunct stays with the cast side for the same reason: CR
-- 716.3d's "it can't be cast as an Adventure this way" is about a cast, and CR
-- 716.3 has the player choose between playing the card normally and casting it
-- as an Adventure -- so refusing the Adventure half says nothing about the
-- normal one, which is the half a land play would take.
--
-- CR 611.2a's WINDOW is the other conjunct, and it is asked here rather than at
-- the mint: Galvanic Relay's "during your next turn, you may play that card"
-- stores the permission as the Relay resolves and says nothing about the rest of
-- that turn, so a permission read from the moment it is stored allows a play the
-- card forbids. Parun.Engine.Expiry.begun is the question, and every other
-- duration a permission can carry answers it True. Parun.BoardEffectSpec's
-- GalvanicRelay group and the board-effect scenario "CR 611.2a Galvanic Relay" are the proof. The permission's own condition is the
-- third (Expiry.permissionOpen).
permitsPlayUnderPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsPlayUnderPermission pid oid gs = not (Foldable.null (Expiry.openPermissions pid oid gs))

-- The land side of permitsPlayUnderPermission: CR 305.9 / 601.3, a permission whose
-- verb is Cast lets a spell be cast and never lets a land be played (Ragavan,
-- Nimble Pilferer's "you may cast that card"), while one whose verb is PlayLand
-- lets a land be played by any land face (CR 712.9) and nothing be cast.
-- The scenario cr-305-9-ragavan-s-exiled-mountain-may-not-be-played proves the first, and
-- the-omenkeel-plays-an-exiled-mdfc-by-its-land-face-and-casts-none-of-the-cards
-- the second.
permitsLandPlayUnderPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsLandPlayUnderPermission pid oid gs =
  Foldable.any (verbPlaysLand . ExilePlayPermission.verb) (Expiry.openPermissions pid oid gs)

-- CR 118.14: how may this player spend mana toward casting THIS object, as the
-- object lies right now? Dire Fleet Daredevil's "and mana of any type can be
-- spent to cast that spell" is the only thing that answers anything but
-- AsProduced, and it rides the exile permission (Parun.Types.ExilePlayPermission)
-- because rule 118.14 scopes the clause to the permission its effect granted.
--
-- BEFORE CR 601.2a'S MOVE and nowhere after it. The move mints a fresh
-- incarnation on the stack (CR 400.7), and Object.newIncarnation clears the
-- permission with everything else per-incarnation -- so this answers AsProduced
-- for a spell already on the stack, and castSpellWith captures the permission
-- itself (`ownHeld`) one step ahead of the move, as it captures `castFrom`.
--
-- The PLAYER is checked, for permitsCastFromExile's reason: a permission names
-- one player, and nobody else spends mana under it. The first open one, which
-- is the one the cast is made under on a board underHeld narrowed. CR
-- 702.170d's plotted card, CR 702.143a's foretold card and CR 702.185a's warped
-- card each permit a cast and none says anything about mana, so all three
-- answer AsProduced by having no rider to read.
spendingFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaSpending.ManaSpending
spendingFor pid oid gs = case Expiry.openPermissions pid oid gs of
  permission : _ -> ExilePlayPermission.spending permission
  [] -> ManaSpending.AsProduced

-- CR 118.14 from the OTHER roads: the rider an offering effect states in its own
-- sentence (Parun.Types.CastOffer.spending) or a standing permission states
-- (Parun.Types.CastFromZone.spending), joined with the one riding an exile
-- permission above. Tinybones, the Pickpocket prints the offer's; Dire Fleet
-- Daredevil prints the exile permission's; Tinybones, Bauble Burglar the standing
-- one's.
--
-- Either sentence alone is a permission, so the wider wins -- rule 118.14 grants
-- and never restricts, and two grants are not a conflict CR 101.2 has to settle.
-- Each ARGUMENT is proved: Parun.CastSpec's PickpocketAnyType drives the offer's
-- and Parun.CastRestrictionSpec's Dire Fleet Daredevil group the permission's. The
-- case where BOTH say AnyType is a regression fence, no card in data/cards/
-- carrying an offer over a card that also holds the permission.
spendingWith :: ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaSpending.ManaSpending
spendingWith offered pid oid gs = widerSpending offered (spendingFor pid oid gs)

-- The wider of two CR 118.14 permissions.
widerSpending :: ManaSpending.ManaSpending -> ManaSpending.ManaSpending -> ManaSpending.ManaSpending
widerSpending one other = case (one, other) of
  (ManaSpending.AnyType, _) -> ManaSpending.AnyType
  (_, ManaSpending.AnyType) -> ManaSpending.AnyType
  -- The mana cost's widening and the rest's rider are separate symbols' (CR
  -- 609.4a: both apply). A cast pays one mana cost, and castProposed widens
  -- each candidate for its own, so two AnyTypeOn never meet here.
  (ManaSpending.AnyTypeOn owed rest, _) -> ManaSpending.AnyTypeOn owed (riderOf (widerSpending (maybe ManaSpending.AsProduced ManaSpending.AnyColor rest) other))
  (_, ManaSpending.AnyTypeOn {}) -> widerSpending other one
  -- CR 609.4b's "any color" is narrower than CR 118.14's "any type": a {C}
  -- demand keeps wanting colorless mana, so it is never widened to AnyType.
  -- Over every mana it is wider than over some.
  --
  -- Unprinted: two riders over different filters on one cast, whose union no
  -- ManaFilter writes; the first is kept, the stricter reading.
  (ManaSpending.AnyColor ManaFilter.Any, _) -> one
  (_, ManaSpending.AnyColor ManaFilter.Any) -> other
  (ManaSpending.AnyColor _, _) -> one
  (_, ManaSpending.AnyColor _) -> other
  (ManaSpending.AsProduced, ManaSpending.AsProduced) -> ManaSpending.AsProduced

-- CR 609.4b / 611.2a: `spending` widened by a row letting `pid` spend mana of
-- any type on the mana cost of `oid` (North Star), where a cast for
-- `candidate` pays that cost (manaCostPaid).
manaCostSpending :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (Face.Face card) -> CandidateCost.CandidateCost -> GameState.GameState -> ManaSpending.ManaSpending -> ManaSpending.ManaSpending
manaCostSpending pid oid face candidate gs spending = case face >>= \f -> manaCostPaid f candidate of
  Just owed | not (Foldable.null (PlayerEffect.manaCostGrants pid oid gs)) -> withManaCost owed spending
  _ -> spending

-- CR 609.4b: `spending` with the symbols `owed` accounts for payable by mana of
-- any type.
withManaCost :: ManaCost.ManaCost -> ManaSpending.ManaSpending -> ManaSpending.ManaSpending
withManaCost owed = widerSpending (ManaSpending.AnyTypeOn owed Nothing)

-- CR 601.2f / 118.9: the mana cost a cast for `candidate` pays; Nothing where it
-- pays an alternative cost rather than it (CR 118.9). The printed cost, the one
-- retrace (CR 702.81a), jump-start (CR 702.133a) and aftermath (CR 702.127a)
-- cast for, and CR 702.160a's prototyped one, each with the mana it is a
-- prefix of: any additional mana Cost.plus appended (Cost.overPrinted's
-- reading).
manaCostPaid :: Face.Face card -> CandidateCost.CandidateCost -> Maybe ManaCost.ManaCost
manaCostPaid printedFace candidate = do
  Monad.guard (Maybe.isNothing (CandidateCost.granted candidate) && Maybe.isNothing (CandidateCost.printedAlternative candidate))
  let face = maybe id Cost.prototypedFace (CandidateCost.prototyped candidate) printedFace
  ManaCost.MkManaCost owed <- case CandidateCost.keyword candidate of
    Nothing -> Face.manaCost face
    Just Keyword.Type.Retrace -> Face.manaCost face
    Just Keyword.Type.JumpStart -> Face.manaCost face
    Just Keyword.Type.Aftermath -> Face.manaCost face
    Just (Keyword.Type.Prototype _) -> Face.manaCost face
    Just _ -> Nothing
  ManaCost.MkManaCost symbols <- Cost.Type.mana (CandidateCost.cost candidate)
  Monad.guard (List.isPrefixOf owed symbols)
  pure (ManaCost.MkManaCost owed)

-- The AnyColor filter a spending gives the symbols ManaSpending.AnyTypeOn's
-- mana cost does not account for; Nothing where it gives them none. Only
-- widerSpending's AnyTypeOn arm asks, of a spending AnyType has already left.
riderOf :: ManaSpending.ManaSpending -> Maybe ManaFilter.ManaFilter
riderOf spending = case spending of
  ManaSpending.AnyColor which -> Just which
  ManaSpending.AnyTypeOn _ rest -> rest
  ManaSpending.AnyType -> Nothing
  ManaSpending.AsProduced -> Nothing

-- CR 702.185a: may this player cast this WARPED card? Cost.permitsCastForetold's three
-- conjuncts one rule over, and rule 702.185a states each of them:
--
--   * the card is warped, which is the Object.warped stamp Parun.Engine.Warp
--     wrote as rule 702.185a's delayed ability exiled it (CR 702.185b);
--   * this player is its OWNER, "ITS OWNER may cast this card";
--   * the turn is a LATER one, "after the current turn has ended" -- foretell's
--     clause word for word, and a strict comparison on TurnRegisters.turnNumber for
--     its reason: that counter takes in extra turns (CR 500.7), so the clause
--     needs no bookkeeping of its own.
--
-- The rule fixes no window beyond that, foretell's reading rather than CR
-- 702.170d's main phase: a warped INSTANT would be castable whenever its owner
-- has priority (CR 117.1a's first sentence), and every printing carrying warp
-- today is a permanent, for which that rule's second sentence -- the main phase
-- and the empty stack, which instantSpeed above reads -- covers the timing
-- anyway.
--
-- "For as long as it remains exiled" needs no conjunct here: the stamp is
-- per-incarnation, so CR 400.7 takes it off the moment the card leaves exile.
permitsCastWarped :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsCastWarped pid oid gs = Maybe.fromMaybe False $ do
  obj <- Game.lookupObject oid gs
  turn <- Object.warped obj
  pure (Object.owner obj == pid && TurnRegisters.turnNumber (GameState.turn gs) > turn)

-- The objects in a castable zone that this player might cast, BEFORE any
-- permission is consulted -- the membership half of inCastableZone's two
-- questions, permittedFrom being the other, and the one list both castableSpells and inCastableZone
-- read so the offer and the gate cannot disagree about where to look.
--
-- EXILE is the shared zone rather than Game.zoneMembers, which files it by
-- OWNER. CR 601.3's permission names a PLAYER, and both writers of one --
-- CR 716.3d's Adventure exile and Effect.GrantPlayFromExile -- name the
-- controller of whatever granted it, so a player permitted to play a card
-- somebody else owns has to be able to reach it (#668). CR 702.170d's plotted
-- card is the third permission this zone carries and needs the width for no
-- reason of its own: that one names the card's OWNER, whom zoneMembers would
-- have found.
-- Parun.Engine.Cast.permitsCastFromExile is what keeps that from widening into an
-- offer to the table: it answers False for every player the permission does not
-- name, this one included.
--
-- A HAND, A GRAVEYARD and a LIBRARY are per-player piles (CR 400.1) and every
-- player's is offered, exile's reason one paragraph up: a CR 601.3 permission
-- names a PLAYER, and Sen Triplets' names somebody else's hand, so the owner test
-- is the PERMISSION's rather than this list's; see #2169. permittedFrom's hand arm,
-- permitsCastFromGraveyard and Parun.Engine.PlayerEffect.mayCastFrom are the three
-- that answer it, and each refuses every player no permission names -- so the
-- widening is an enumeration and never an offer to the table.
--
-- CR 903.8 lets only a commander's owner cast it from the command zone, which
-- Parun.Engine.Commander.canCastFromCommandZone tests, so that zone keeps the
-- owner-filed list.
--
-- A card exiled FACE DOWN is a candidate like any other: CR 601.3f's gate on it
-- is `faceDownGateOk`'s, asked of the board before the card is turned up.
zoneCandidates :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
zoneCandidates zone pid gs = case zone of
  Zone.Exile -> Set.toList (GameState.exile gs)
  Zone.Hand -> Game.ownedMembers zone Nothing gs
  Zone.Graveyard -> Game.ownedMembers zone Nothing gs
  Zone.Library -> Foldable.concatMap (\owner -> pileCandidates zone owner gs) (Game.stillPlaying gs)
  _ -> Game.zoneMembers zone pid gs

-- What a permission naming ONE player's copy of a zone opens: every member of
-- that pile, except a library, which is its top card alone.
--
-- THE TOP CARD ALONE, which is the other half of "you may cast creature spells
-- from the top of your library": every printing of that permission names the top
-- card, so the narrowing lives here rather than in a Filter no card would state.
-- Game.zoneMembers hands a library back in order, top first (CR 401.2's ordered
-- pile), so `take 1` is that card.
--
-- Shared with the PLAY side, which states the same narrowing of the same zone
-- (Future Sight's one sentence says both): Parun.Engine.Action.playableLands
-- reads this where zoneCandidates above reads it for a cast, so CR 305.1's
-- special action and CR 601.3's cast cannot disagree about which card is on top.
--
-- CR 401.2 keeps a library hidden, and parun offers this card anyway: every
-- printing of the permission pairs it with a clause that makes the top card
-- visible (Garruk's Horde reveals it, Bolas's Citadel looks at it), so the offer
-- is the permission's own. Parun.Engine.Visibility hides the top card from a
-- player no such clause lets see it, and so does that seat's view
-- (Parun.Engine.Driver.seated).
pileCandidates :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
pileCandidates zone owner gs = case zone of
  Zone.Library -> take 1 (Game.zoneMembers zone owner gs)
  _ -> Game.zoneMembers zone owner gs

-- Is this object somewhere this player may cast it from?
inCastableZone :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
inCastableZone pid oid name gs =
  case proposedFace oid name gs of
    Nothing -> False
    -- Membership first, so only the zone the object lies in pays for its
    -- permission (#4698).
    -- CR 601.3: before a candidate is chosen, at every X the cast could
    -- still leave (Cost.castChoice); candidateInZone narrows it.
    Just face ->
      let choice = Cost.castChoice pid oid gs
       in Foldable.any (\zone -> Foldable.elem oid (zoneCandidates zone pid gs) && permittedFrom choice pid oid face gs zone) castZones || permittedOutside choice pid oid name gs

-- CR 205.4e: a legendary instant or sorcery can't be cast unless its caster
-- controls a legendary creature or a legendary planeswalker.
--
-- A RULE, not a card-carried permission. CR 205.4e restricts the PLAYER from the
-- rulebook, so it is checked here beside the CR 601.3 checks and is emphatically
-- not a CastingPermission -- a card-carried version would be the rules core
-- learning from data a restriction it already knows. Reading a supertype and a
-- card type is the same closed-half act as CR 704.5j's legend rule.
--
-- The SPELL's own supertypes and card types are read off its projection on the
-- stack (Cost.asSpellProjected), not the printed face: CR 205.4b lets an effect
-- grant or remove a supertype, and CR 601.2a starts an effect modifying the
-- spell as it is put on the stack
-- (docs/synthetic-readings/whether-cr-205-4e-sees-a-supertype-the-spell-gains-on-the-stack.md).
-- The scenario
-- synthetic-storied-decree/cr-205-4e-a-bolt-made-legendary-needs-a-legendary-creature
-- proves it.
--
-- `spell` is Cost.asSpellProjected's answer on `gs`, as cardTimingOk takes it.
legendaryRestrictionOk :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
legendaryRestrictionOk spell pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just _ ->
    let types = PC.cardTypes spell
     in not (Set.member Supertype.Legendary (PC.supertypes spell) && (Set.member CardType.Instant types || Set.member CardType.Sorcery types))
          || controlsLegendaryCreatureOrPlaneswalker pid gs

-- CR 205.4e's condition. Read through the PROJECTION rather than off the printed
-- card, because "controls a legendary creature" is a question about the object as
-- it exists on the battlefield: a Clone copying Thalia is a legendary creature
-- (CR 707.2 lists supertype and card type among the copiable values) though its
-- own card carries no supertype at all. BOTH disjuncts are read that way, so a
-- permanent animated into a planeswalker satisfies it and a planeswalker turned
-- into something else does not.
controlsLegendaryCreatureOrPlaneswalker :: PlayerId.PlayerId -> GameState.GameState -> Bool
controlsLegendaryCreatureOrPlaneswalker pid gs =
  let qualifies oid =
        Projection.controllerOf oid gs == Just pid
          && Set.member Supertype.Legendary (Projection.supertypesOf oid gs)
          && ( Projection.isCreatureOf oid gs
                 || Set.member CardType.Planeswalker (Projection.cardTypesOf oid gs)
             )
   in Foldable.any qualifies (GameState.battlefield gs)

-- CR 601.3's PROHIBITION half as printed on the card about ITSELF -- Rally the
-- Troops' "only during the declare attackers step and only if you've been
-- attacked this step".
--
-- The exact counterweight to Parun.Engine.Cost.permissionsOf, read off the face
-- being cast less a layer-6 wipe reaching the spell (CR 113.6e, 613.1f;
-- Projection.wipedFace). The scenario
-- patriars-humiliation/cr-113-6e-a-humiliated-serra-avenger-is-cast-on-turn-one
-- proves it.
-- ALL of them must hold, which is what CR 601.3's "no ... prohibits"
-- means; one permission, by contrast, suffices.
--
-- Casing on the arms is a classification, not an effect's identity:
-- Parun.Engine.Cast is the sole reader of Parun.Types.CastingRestriction exactly as
-- it is of CastingPermission.
--
-- CR 305.9's "it can't be cast as a spell" rides here too, since it is the one
-- prohibition every face states by its type line: without it only CR 118.6's
-- absent mana cost stops a land cast, and a CR 118.9 waiver prices that at zero.
-- The exile scenario "CR 305.9 a hidden Forest is played as the turn's land and
-- never cast for free" proves it.
--
-- So does CR 702.127a's second static ability, "this half of this split card
-- can't be cast from any zone other than a graveyard": the restriction a face
-- with aftermath prints in one word. It reads the FACE, which is how the rule's "this half" comes out right -- Dusk is castable
-- from a hand and Dawn is not, off the same card.
--
-- CR 113.6e: a restriction functions where the card lies and on the stack
-- both, so one a text change reaches only there (CR 612.1) is asked as printed
-- and as the spell words it (CR 601.2e). The scenarios
-- text-change/cr-113-6e-talaras-battalion-* prove it.
--
-- `spell` is Cost.asSpellProjected's answer on `gs`, as cardTimingOk takes it.
printedRestrictionsOk :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
printedRestrictionsOk spell pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just face ->
    let restrictions = foldMap Face.castingRestrictions [Projection.wipedFace spell face, Projection.faceAsCast spell face]
        aftermath = if Keyword.hasAftermath (Face.keywordSet face) then [CastingRestriction.OnlyFrom Zone.Graveyard] else []
     in not (Card.isLand face) && Foldable.all (restrictionMet pid oid gs) (restrictions <> aftermath)

-- The mana a printed "Spend only [colour] mana on X" lets pay the spell's X
-- (CastingRestriction.SpendOnlyOnX), as the spell states it
-- (Projection.faceAsCast). `spell` is Cost.asSpellProjected's answer on `gs`.
xConfinement :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Maybe XConfinement.XConfinement
xConfinement spell oid gs = do
  face <- Game.faceOf oid gs
  Maybe.listToMaybe
    ( do
        CastingRestriction.SpendOnlyOnX confinement <- Face.castingRestrictions (Projection.faceAsCast spell face)
        pure confinement
    )

-- Does the game state satisfy this one printed clause?
restrictionMet :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CastingRestriction.CastingRestriction -> Bool
restrictionMet pid oid gs restriction =
  let -- CR 102.1: the seats a TurnScope.PlayersTurn names, read from the spell.
      named = Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) (Projection.sourceContext gs (Just pid) oid) gs
   in case restriction of
        -- CR 500.1's phases and steps: Turn.inWindow asks whether TurnRegisters.phase
        -- falls inside the window the rider names. CONTAINMENT rather than equality,
        -- since a rider may name a phase that has steps; Necrologia names one step of
        -- the ending phase (CR 512.1), so the cleanup step of that same phase is
        -- outside its window.
        --
        -- CR 109.5 supplies the second conjunct, a genuinely separate fact: Rally the
        -- Troops names no turn (@Relative AnyPlayer@ -- the DEFENDING player casts it, on the
        -- attacker's turn), while Necrologia's "your end step" is alice's and not
        -- bob's. For a spell "you" is the would-be caster, which is `pid`.
        --
        -- The same two conjuncts Parun.Engine.ActivationRestriction.restrictionMet
        -- reads off the same Parun.Types.DuringPhase bundle; deliberately duplicated
        -- rather than shared, since the two gates differ in what else they may read
        -- (CR 307.5).
        CastingRestriction.DuringPhase (DuringPhase.MkDuringPhase window scope) ->
          Turn.duringRunningTurn named gs (Just window) scope pid
        -- CR 508.3b's question, and it lives in Parun.Engine.Turn because the ability
        -- side's clause of the same name asks exactly it: one question about the combat
        -- record, two gates that differ in what ELSE they may read (CR 307.5).
        CastingRestriction.AttackedThisStep -> Turn.attackedThisStep pid gs
        -- CR 506.8b, read off the combat record rather than off TurnRegisters.phase:
        -- Turn.afterBlockersDeclared says why the record answers CR 506.8c and CR
        -- 506.8f as well. Curtain of Light is the card; Trap Runner prints the same
        -- clause on an activation, where CR 506.8g sends
        -- Parun.Engine.ActivationRestriction to this same reader.
        CastingRestriction.AfterBlockersDeclared -> Turn.afterBlockersDeclared gs
        -- CR 506.8 / 506.8d; Turn.afterCombat says why it reads the turn's log.
        CastingRestriction.AfterCombat -> Turn.afterCombat gs
        -- CR 506.8a, 506.8d and 506.8e; Turn.beforeStep, shared with the activation
        -- side's arm of this name by CR 506.8g, says why it reads the turn's log.
        CastingRestriction.BeforeStep target -> Turn.beforeStep target gs
        -- CR 506.8b, 506.8c and 506.8e; Turn.duringCombatBefore says why it reads the
        -- phase rather than the combat record. Panic.
        CastingRestriction.DuringCombatBefore target -> Turn.duringCombatBefore target (TurnRegisters.phase (GameState.turn gs))
        -- CR 102.1 alone: DuringPhase's second conjunct with no window.
        CastingRestriction.DuringTurn scope -> Turn.duringRunningTurn named gs Nothing scope pid
        -- CR 500.7: the caster's own turns, extra ones included; another player's
        -- turn is never one of them (Serra Avenger's rulings).
        CastingRestriction.NotDuringFirstTurns n -> not (Turn.hasTurnRunning gs pid && Turn.turnsBegun TurnKind.AnyTurn pid gs <= n)
        -- CR 601.3's prohibition over a fact about the game, through the evaluation
        -- CR 602.5's activation rider uses (ActivationRestriction.onlyIfHolds), with
        -- the would-be caster as CR 109.5's "you". Against the board BEFORE CR
        -- 601.2a's move, since CR 601.3 asks whether the player can BEGIN to cast:
        -- the card is still where it lies. Illusory Angel;
        -- data/scenarios/illusory-angel-* prove it.
        CastingRestriction.OnlyIf condition -> ActivationRestriction.onlyIfHolds Map.empty pid oid gs condition
        -- CR 113.6f, against the board before CR 601.2a's move, where the card
        -- still lies: so an effect's offer (castableWhenOffered) is refused as
        -- the ordinary action is, Haakon's ruling naming Spelljack's. A card
        -- outside the game lies in no zone and is refused too.
        CastingRestriction.OnlyFrom zone -> Game.zoneOf oid gs == Just zone
        -- A payment rule, not a gate: `xConfinement` hands it to Cost.confineX.
        CastingRestriction.SpendOnlyOnX _ -> True
        -- A payment rule, not a gate: Cost.withSpendRules lays it on every
        -- candidate.
        CastingRestriction.SpendOnly _ -> True

-- CR 709.3a / 716.3a: the half being cast, RECORDED ON THE OBJECT, so that every
-- characteristic read of it resolves through Game.resolveFace to that half alone
-- (CR 709.3b / 716.3b) rather than to the unnamed fallback -- CR 709.4's combined
-- view for a split card, CR 716.4's normal half for an adventurer card.
--
-- The GATE's writer, and only the gate's: `castable` and
-- `castableWhileSearching` stamp a state they only READ, since the card has not
-- moved and nothing here moves it. The CR 400.7 incarnation on the stack is
-- stamped by the CR 601.2a move itself (Event.changeZoneShowing), from the same
-- `name` the gate was asked about -- so what a gate measures and what the
-- incarnation shows cannot name different halves.
--
-- NOT a simulation of CR 601.2a's move, and it does not need to be: both rules
-- say outright that castability is evaluated against the chosen half -- CR 709.3a
-- "only the chosen half is evaluated to see if it can be cast", CR 716.3a "only
-- the alternative characteristics are evaluated to see if it can be cast" -- and
-- both put that choice before the move rather than inside the announcement: CR
-- 709.3 "a player chooses which half of a split card they are casting BEFORE
-- putting it onto the stack", CR 716.3 "as a player plays an adventurer card,
-- the player chooses whether they play the card normally or as an Adventure". So no
-- object is minted (CR 400.7), no CR 616.1 replacement loop runs, and nothing
-- prompts.
--
-- CR 601.2a's move is what the offer's state and the real stack incarnation still
-- differ in, so the zone the cast comes FROM is written here as well: this is the
-- last moment it can be read off the card, and a cost adjustment does read it
-- (Filter.WasCastFrom, Aven Interrupter). `stampCastFrom` writes the same value
-- onto the incarnation the move mints, and the two agreeing is what keeps the
-- gate's price and the payment's from diverging -- which they did while the only
-- reader was Filter.IsInZone, whose answer the move changes; see #2363. Read
-- through Game.zoneOf, so a CR 707.13 copy outside the game (CR 400.11) is cast
-- from no zone at all.
--
-- The object's own ZONE still differs -- Filter.zone says Graveyard at the gate
-- and Stack at the payment. The CR 601.3 prohibitions (Grafdigger's Cage,
-- Drannith Magistrate, Synthetic Entry Interdiction) are asked before the move
-- and want the old zone; the abilities that reduce the spell's own cost are
-- projected off Game.asSpell's board, where the move has happened, so an effect
-- confined to the old zone (Yixlid Jailer) does not reach them.
-- Projection.viewOfObject applies no zone gate either way -- projectGiven falls
-- through to the full layer fold off the battlefield (see Parun.Types.Affected's
-- MatchingAnywhere).
--
-- CR 708.4 rides the same stamp: a cast proposed face down is measured against
-- the face-down characteristics, and the rule puts that turning-over BEFORE the
-- object is put onto the stack -- so `facing` is written here alongside the
-- half, and every gate below reads it through `proposedFace` and `Game.faceOf`
-- without knowing morph exists. FaceUp is CR 110.5b's default and what every
-- ordinary proposal passes.
--
-- CR 406.3a's turn rides it too, through `turnedUpForPlay`: the same stamp is
-- what the gate and the announcement both read, so the card's characteristics
-- come back for both at once.
asProposed :: ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> GameState.GameState
asProposed oid name facing gs =
  turnedUpForPlay oid facing gs {GameState.objects = Map.adjust (\o -> o {Object.face = Just name, Object.facing = facing, Object.castFrom = Just (Game.castOrigin (Game.zoneOf oid gs)), Object.castFromPileOf = Game.pileHolderOf oid gs}) oid (GameState.objects gs)}

-- CR 712.9: `asProposed` for a land play, the board a permission is judged on:
-- the land face the player chose where the card has one to choose, and per
-- Kazandu Mammoth's ruling only that face's characteristics.
asPlayed :: ObjectId.ObjectId -> Maybe CardName.CardName -> GameState.GameState -> GameState.GameState
asPlayed oid mName gs = maybe (turnedUpForPlay oid Facing.FaceUp gs) (\name -> asProposed oid name Facing.FaceUp gs) mName

-- CR 712.9 / 101.2: the land faces of `oid` no effect prohibits `pid` from
-- playing, each judged as the face being played (asPlayed): Conjurer's Ban
-- naming Kazandu Valley leaves Kazandu Mammoth no land play. `effects` is
-- `pid`'s PlayerEffect.applying list on `gs`, and `obj` is `oid` as layer 1a
-- leaves it. The cast-prohibition scenarios naming cr-712-9 prove it.
playableFaces :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Object.Object -> Card.Type.Card -> GameState.GameState -> [(Maybe CardName.CardName, Face.Face Card.Type.Card)]
playableFaces effects pid oid obj card gs =
  filter (\(mName, _) -> not (PlayerEffect.prohibitsPlayingLand (playedRows effects pid oid mName gs) pid oid (asPlayed oid mName gs))) (Game.landFacesOf obj card)

-- `pid`'s PlayerEffect.applying list on `asPlayed oid mName gs`, given
-- `effects`, that list on `gs`: reused where the play names no face and the
-- card is not exiled face down, since asPlayed then changes no field's value.
playedRows :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> GameState.GameState -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]
playedRows effects pid oid mName gs
  | Maybe.isNothing mName && not (maybe False Object.exiledFaceDown (Game.lookupObject oid gs)) = effects
  | otherwise = PlayerEffect.applying pid (asPlayed oid mName gs)

-- CR 406.3a: a card exiled face down is turned face up just before the player
-- announces they are playing it (CR 601.2), which is what gives the
-- announcement a card to read -- Projection.View.baseCharacteristics answers
-- CR 406.3a's characteristicless object for every other reader.
--
-- The rule's own "unless that card is being cast face down": a morph cast
-- (CR 708.4) turns nothing up, so the flag survives a FaceDown proposal.
--
-- Written as STATE rather than as an argument, `asProposed`'s posture and for
-- its reason: the gate, the cost and the announcement are one board apart, and
-- a turn only one of them saw would price a cast the other refuses.
turnedUpForPlay :: ObjectId.ObjectId -> Facing.Facing -> GameState.GameState -> GameState.GameState
turnedUpForPlay oid facing gs = case facing of
  Facing.FaceDown _ -> gs
  Facing.FaceUp -> gs {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = False}) oid (GameState.objects gs)}

-- Affordable and correctly timed, actually in a zone this player may cast it
-- from, fillable, and prohibited by nothing. CR 601.2b offers the candidate
-- costs and CR 601.2h pays one: affordable means at least ONE candidate cost is
-- payable.
--
-- THREE prohibitions, not one, because they are carried by three different
-- things: a continuous effect on the player (Rule of Law, Silence), the card's
-- own printed text, and CR 205.4e itself.
--
-- And asked of ONE CANDIDATE AT A TIME where the rules let the announcement
-- change what the spell is: CR 702.103d evaluates a bestowed cast on "only its
-- characteristics as modified by the bestow ability", so the prohibition and the
-- affordability are one `any` over the candidates rather than two conjuncts over
-- the card. `proposedFor` is the board each is judged against.
--
-- Asked of ONE HALF, named: CR 709.3a and CR 716.3a evaluate only the chosen half
-- to see if it can be cast, so a multi-face card is asked this question once per
-- half. That name reaches the conjuncts TWICE over, belt and braces rather than
-- necessity -- once stamped, the two resolve the same face -- and each carries a
-- job the other cannot: as an ARGUMENT, which is how the ones that read the CARD
-- -- the timing window, the printed restrictions, the candidate costs, the target
-- slots -- resolve their face, and where the name is used AS A NAME
-- (Cost.candidateCostsFor); and as `asProposed`'s STAMP, which is how the ones
-- that go on to read the OBJECT resolve theirs: CR 601.2f's adjustments through
-- Cost.total, and any filter measuring the spell's own characteristics, CR
-- 601.3a's prohibitions among them (Null Chamber's chosen names). Thalia's "noncreature spells
-- cost {1} more to cast" is the observable: it taxes the Sorcery half of an
-- adventurer card and not the Creature half, off one card in one hand.
--
-- And of one FACING, for the reason CR 708.4 gives: a morph cast and an ordinary
-- cast of the same card are two different proposals, gated separately, because
-- "any effects or prohibitions that would apply to casting an object with these
-- characteristics (and not the face-up object's characteristics) are applied to
-- casting this object". Every conjunct below reads the face-down face once the
-- stamp is on, so none of them names morph.
castable :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> Bool
castable = castableGiven Nothing Nothing

-- `castable` with the board's control grants and projection handed in, which
-- castableSpells builds once for a whole hand (#435). Nothing is the plain path,
-- every payability question building its own -- kept so a differential test can
-- hold the two against each other.
--
-- Both are exact on a proposal's board: `asProposed` and `proposedFor` stamp
-- only the card being cast, which is off the battlefield, and
-- Projection.projectGiven projects such a card afresh whatever the map holds.
-- The supply SWEEP is not shared: CR 601.2a's move is part of the proposal
-- (Game.withoutBeingCast), and a mana ability's rider may read it --
-- data/scenarios/mana's Synthetic Hollow Spring is the board -- so it is taken
-- on each proposal's board, off the shared projection, except where the
-- shared board's own sweep is provably the same (castableUnderHeld).
--
-- CR 601.3: castable under SOME permission the card holds, each asked on a
-- board narrowed to it (heldBoards), since a cast is made under one and that
-- one alone sets its cost, rider and Adventure exclusion.
--
-- `up` is proposalReads of `asProposed oid name Facing.FaceUp gs` where the
-- caller already took them (castProposalReads), handed on to the one proposal
-- made on that same board: face up, on `gs` itself.
castableGiven :: Maybe SharedBoard -> Maybe ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> Bool
castableGiven shared up pid oid name facing gs =
  Foldable.any (\(narrowed, board) -> castableUnderHeld shared (if not narrowed && facing == Facing.FaceUp then up else Nothing) pid oid name facing board) (heldBoards pid oid gs)

-- What an enumeration shares among its casts (#435): the board's control grants,
-- its projection, and its supply sweep where CR 601.2a's move leaves that as it
-- is (Cost.castMoveQuiet).
data SharedBoard = MkSharedBoard [Projection.ControlGrant] (Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics) (Maybe Mana.Sources)

-- CR 601.2a: Nothing where the card leaving its zone can change a permanent, so
-- each cast is priced on its own board's projection (castSnapshot). The scenarios
-- cr-601-2a-viridian-joiner-with-bonehoard-*, cr-601-2a-maro-*,
-- cr-601-2a-necrotic-ooze-* and cr-601-2a-secretkeeper-* prove it.
sharedBoard :: [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Maybe Mana.Sources -> GameState.GameState -> Maybe SharedBoard
sharedBoard grants pcs swept gs
  | Projection.projectsByCards pcs gs = Nothing
  | otherwise = Just (MkSharedBoard grants pcs swept)

-- castableGiven on one board heldBoards narrowed. `given` is proposalReads of
-- the proposal board, where the caller already took them.
castableUnderHeld :: Maybe SharedBoard -> Maybe ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> Bool
castableUnderHeld shared given pid oid name facing gs =
  let proposed = asProposed oid name facing gs
      -- The proposal board's reads, each taken once for every reader below:
      -- the card's projection where it lies, the spell's on the stack (CR
      -- 601.2a), and `pid`'s CR 613.10 rows.
      shares = Maybe.fromMaybe (proposalReads pid oid proposed) given
      -- The shared sweep is this proposal's own where the stamps leave the
      -- card's characteristics as they lie: then only CR 601.2a's move tells
      -- the two boards apart, and the sweep is handed in only where that move
      -- leaves it as it is (Cost.castMoveQuiet).
      sharesSweep castAs =
        castAs == CastAs.MkCastAs Nothing False Nothing
          && facing == Facing.FaceUp
          && maybe False (\obj -> Maybe.isNothing (Game.copyStampOf obj) && not (Object.exiledFaceDown obj)) (Game.lookupObject oid gs)
          && maybe False (\card -> Foldable.length (Card.Type.faces card) == 1) (Game.cardOf oid gs)
      payable castAs among modes window extra spending narrowing boardReads@(MkProposalReads _ _ effects) board cost = case shared of
        Just (MkSharedBoard grants pcs swept) ->
          let snapshot = Snapshot.given pcs (Projection.projectOffBoard board) grants board
              own = castSources snapshot effects pid oid board
           in payableCostGiven among modes window snapshot (if sharesSweep castAs then Maybe.fromMaybe own swept else own) extra spending narrowing boardReads pid oid board cost
        Nothing -> payableCost among modes window extra spending narrowing boardReads pid oid board cost
      -- The board one candidate's own choice produces (proposedFor) and its
      -- reads, taken once for every reader of that candidate below: the
      -- proposal board's own where the stamps rewrite no field of the card,
      -- since they write nothing else (#10847).
      candidateBoard candidate =
        let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
         in (board, if Game.lookupObject oid board == Game.lookupObject oid proposed then shares else proposalReads pid oid board)
      -- CR 601.3, CR 601.2c and CR 601.2b, asked TOGETHER and per candidate,
      -- because CR 702.103d makes them one question: a candidate is one this
      -- player may announce when the board its own choice produces neither
      -- prohibits it, nor leaves a target slot unfillable, nor leaves it
      -- unpayable -- and a cast is castable when SOME candidate is. Split into
      -- independent `any`s, an unpayable bestow route and a prohibited printed one
      -- would together offer a cast neither of them allows.
      --
      -- CR 601.3's prohibition names a quality of the spell (Null Chamber's
      -- chosen name, Damping Engine's card types), a Filter `candidateAllowed`
      -- reads off the `proposed` stamp this call already carries: a face-down
      -- proposal shows CR 708.2a's empty name, a face-up one the half's own.
      --
      -- CR 118.14's object-borne rider is read off the card WHERE IT LIES, which
      -- is the only place it can be read: this gate runs before any move, so the
      -- permission is still on the object. Off `proposed` rather than the
      -- candidate's board, since nothing rule 702.103b writes is a thing that rider
      -- reads.
      --
      -- CR 118.8 / 601.2f / 118.14: payable together with the additional costs,
      -- the reduction and the spending of SOME permission the cast could be made
      -- under (Dawnhand Dissident's costs, Urianger Augurelt's reduction, Tinybones,
      -- Bauble Burglar's mana of any type).
      extras candidate = maybe [(Nothing, ([], [], ManaSpending.AsProduced, Nothing))] (\face -> permissionCostChoices pid oid face (proposedFor pid oid (CandidateCost.castAs candidate) proposed) (CandidateCost.castAs candidate)) (proposedFace oid name proposed)
      candidateOk candidate =
        candidateAllowed pid oid proposed candidate
          && candidateInZone pid oid name proposed candidate
          && Foldable.any (wayPayable (candidateBoard candidate) candidate) (extras candidate)
      -- CR 118.9: a way's alternative cost, laid over the candidate it fits.
      wayPayable own candidate (way, (extra, less, wayGives, alternative)) = case (alternative, proposedFace oid name proposed) of
        (Nothing, _) -> payableUnder own candidate way extra less wayGives (CandidateCost.cost candidate)
        (Just _, Nothing) -> False
        (Just _, Just face) -> case underAlternative (candidateAllowed pid oid proposed) face alternative candidate of
          Nothing -> False
          Just cost -> payableUnder own candidate way extra less wayGives cost
      -- CR 601.2 / 601.3: payable at an X the way admits (admittedXs) and the
      -- declaration and modes priced can target at.
      wayXs paid modes candidate way cost =
        admittedXs
          (\x laid -> wayAdmits (Just x) pid oid proposed laid)
          (fillableXs modes pid oid name (Cost.stampPaidCosts paid oid proposed) candidate cost)
          [way]
          pid
          oid
          (proposedFor pid oid (CandidateCost.castAs candidate) proposed)
          candidate {CandidateCost.cost = cost}
      -- CR 601.2e / 601.3c: a candidate whose own window holds only under a
      -- declaration (Quantum Reduction's teamwork) is gated on that
      -- declaration, unless another window is open to it. The scenarios
      -- quantum-reduction-* prove it.
      cardWindow = let MkProposalReads here _ effects = shares in timingOk effects here pid oid name proposed
      windowOpen candidate board =
        maybe True (\condition -> maybe False (\face -> Cost.flashConditionHolds Map.empty pid oid face board condition) (proposedFace oid name proposed)) (CandidateCost.windowIf candidate)
          || cardWindow
          || Maybe.isJust (aimedWindow cardWindow oid proposed candidate)
      payableUnder (board, boardReads) candidate way extra less wayGives cost =
        payableDeclaring
          (windowOpen candidate)
          ( \paid modes stampedReads@(MkProposalReads here _ _) stamped priced ->
              targetable Map.empty (CandidateCost.keyword candidate) here pid oid name stamped modes
                && payable (CandidateCost.castAs candidate) (wayXs paid modes candidate way) modes (aimedWindow cardWindow oid proposed candidate) (CandidateCost.reductions candidate <> less) (manaCostSpending pid oid (proposedFace oid name proposed) candidate {CandidateCost.cost = cost} proposed (spendingWith wayGives pid oid proposed)) (candidateNarrowing oid proposed candidate) stampedReads stamped priced
          )
          boardReads
          pid
          oid
          board
          (withPermissionCosts extra cost)
   in cardGatesOk shares pid oid name proposed
        && faceDownGateOk pid oid name gs proposed
        -- Gated HERE, upstream of Action.legalActions, because the engine never
        -- offers an illegal action and then rejects it.
        && Foldable.any candidateOk (candidatesWithWays pid oid name proposed (proposalCandidates shares pid oid name proposed))

-- `castable`'s conjuncts that are about the CARD and the board rather than about
-- one candidate cost -- the timing window, the zone's permission, and the three
-- prohibitions no announcement can escape. Split out so CR 116.2f's
-- could-begin-to-cast test below asks exactly the same questions `castable` does
-- rather than a near-copy that can drift.
--
-- The window is cardTimingOk's rather than timingOk's, which is rule 702.190a
-- widening WHEN a cast may begin; WHICH cost it may then begin with is
-- windowedCandidates' narrowing, applied to the list in both callers.
--
-- Takes the board `asProposed` already stamped, since every conjunct reads the
-- half being proposed off it, and its proposalReads.
cardGatesOk :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
cardGatesOk (MkProposalReads here spell effects) pid oid name proposed =
  -- CR 601.3e / 702.103d / 719.3a: on the card as printed or as a bestowed or
  -- prototyped spell, a lookahead; candidateInZone narrows the candidates to the
  -- reading each one makes. Asked before the timing window, which projects the
  -- card several times over, since most candidates are cards no permission names
  -- (#4698).
  Foldable.any (inCastableZone pid oid name) (proposed : PlayerEffect.announcedReadings here oid proposed)
    && cardTimingOk effects here spell pid oid name proposed
    -- CR 601.3's prohibit half from a different CARRIER: a spell on the stack
    -- (CR 702.61a) rather than a continuous effect on a player. It names
    -- neither a player nor a quality of the spell, so no candidate can escape
    -- it and it stays out of `candidateOk` in `castable` above.
    && not (SplitSecond.inForce proposed)
    && printedRestrictionsOk spell pid oid name proposed
    && legendaryRestrictionOk spell pid oid name proposed

-- CR 116.2f: "could they begin to cast that card by putting it onto the stack",
-- the test CR 702.62a's special action is gated on, and CR 702.62c is what puts
-- the prohibitions inside it -- "while determining if you could begin to cast a
-- card with suspend, take into consideration any effects that would PROHIBIT
-- that card from being cast".
--
-- `castable` less its payability and fillability: beginning to cast is CR 601.2a,
-- which puts the card on the stack, and CR 601.2c's targets and CR 601.2h's
-- payment are both later steps of that same rule -- so a card whose targets
-- cannot be filled or whose mana cannot be found could still be BEGUN. The
-- prohibition half is still asked per candidate, `castable`'s reason: CR 702.103d
-- judges a prohibition against the spell the announcement would produce, over the
-- list windowedCandidates has already narrowed to rule 702.190a's window.
--
-- FACE UP and from the card's own zone, since rule 116.2f's subject is a card in
-- a hand.
couldBeginToCast :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
couldBeginToCast pid oid name gs =
  let proposed = asProposed oid name Facing.FaceUp gs
      shares = proposalReads pid oid proposed
      allowed candidate = candidateAllowed pid oid proposed candidate && candidateInZone pid oid name proposed candidate
   in cardGatesOk shares pid oid name proposed && faceDownGateOk pid oid name gs proposed && Foldable.any allowed (proposalCandidates shares pid oid name proposed)

-- A board's reads of the card being proposed, which that board's gates and
-- payability readers share (#10803, #10847), each a thunk until a reader
-- forces it: the card's projection where it lies, the caster its
-- would-be controller (Game.underCaster), the spell's on the stack
-- (Cost.asSpellProjected), and the caster's CR 613.10 rows
-- (PlayerEffect.applying). Built by proposalReads alone, so all three are of
-- one board.
data ProposalReads = MkProposalReads PC.ProjectedCharacteristics PC.ProjectedCharacteristics [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)]

proposalReads :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ProposalReads
proposalReads = proposalReadsGiven Nothing

-- proposalReads with the proposal board's gather, where the caller holds it
-- (Projection.gatheredAsProposed).
proposalReadsGiven :: Maybe [Projection.Gathered] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ProposalReads
proposalReadsGiven gathered pid oid proposed =
  let projected = maybe Projection.project Projection.projectFrom gathered oid
   in MkProposalReads (projected (Game.underCaster pid oid proposed)) (projected (Game.asSpell pid oid proposed)) (PlayerEffect.applying pid proposed)

-- CR 601.2b's candidates on a proposal board, narrowed by their own windows
-- (windowedCandidates), as castableUnderHeld and couldBeginToCast both ask
-- them.
proposalCandidates :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> [CandidateCost.CandidateCost]
proposalCandidates (MkProposalReads here spell effects) pid oid name proposed =
  windowedCandidates effects here True pid oid name proposed (Cost.candidateCostsGiven False here spell pid name oid proposed)

-- CR 406.3a / 601.3f: the permissions a card exiled face down may be cast under.
-- Asked of the board BEFORE `asProposed` turns the card face up, since that turn
-- is what the proposal reads and it leaves nothing face down to ask about.
--
-- Not the card's own text (exileOpen's last disjunct, Khan, Vengeful Heart's):
-- rule 406.3a leaves the card no characteristics until the turn, which comes
-- only once something else lets it be played. The scenario
-- khan-vengeful-heart-exiled-face-down-by-necropotence-is-not-cast-under-its-own-permission
-- proves it.
--
-- Rule 601.3f's "such a spell" is one cast from AMONG face-down cards by quality,
-- which is every Parun.Types.PlayerEffect.CastFrom grant -- a Filter over a zone
-- -- so such a grant opens the card only to a player who may look at it. Each
-- of `exileGranted`'s permissions names ONE object, so rule 406.3a alone governs
-- it.
faceDownGateOk :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> GameState.GameState -> Bool
faceDownGateOk pid oid name before proposed =
  not (maybe False Object.exiledFaceDown (Game.lookupObject oid before))
    || maybe False (\face -> exileGranted True pid oid face proposed || (Exile.mayLookAt pid oid before && PlayerEffect.mayCastFrom (Cost.castChoice pid oid proposed) pid Zone.Exile oid proposed)) (proposedFace oid name proposed)

-- `castWays`' options a cast may still be made under once CR 601.3f has been
-- asked (`faceDownGateOk`): every one where the caster may look at the card, and
-- otherwise only those made under no CastFrom grant.
lookedWays :: Bool -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)] -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
lookedWays looks ways = if looks then ways else filter Maybe.isNothing ways

-- The facings a face may be cast in (CR 702.37d, 702.168c): face up always,
-- and face down once per ability that allows it. castableSpells and
-- castableWhileSearching both offer every one, so neither decides a card's
-- facing for its player.
--
-- Both abilities are the keywords the face HAS where the card lies, projected
-- with the object stamped as that face up (CR 613.1f names no zone, and rules
-- 702.37a and 702.168a function in any zone the card could be played from). So a
-- layer-6 wipe takes a printed one away -- Parun.CastSpec's "CR 702.37a an Ainok
-- Tracker that perpetually lost all abilities cannot be cast face down" -- and a
-- grant adds one: data/scenarios/commander's Disguise Agent
-- scenario.
--
-- `up` is the card's Projection.project on `asProposed oid (Face.name face)
-- Facing.FaceUp`, the face-up proposal's own reads sharing it.
castFacings :: PC.ProjectedCharacteristics -> [Facing.Facing]
castFacings up =
  let keywords = Map.keysSet (PC.keywords up)
   in Facing.FaceUp
        -- CR 702.37c names the allower for the face-down cast -- "turn it face
        -- down and ANNOUNCE THAT YOU'RE USING A MORPH ABILITY" -- so the
        -- facing this proposes carries FaceDownReason.Morphed, and CR 701.40b's
        -- procedure is closed to the permanent it becomes.
        : (if not (Foldable.null (Keyword.morphCosts keywords)) then [Facing.faceDown FaceDownReason.Morphed] else [])
          -- CR 702.168b names its own allower the same way -- "turn the card face
          -- down and ANNOUNCE THAT YOU ARE USING A DISGUISE ABILITY" -- and lists
          -- ward {2} where rule 702.37c lists nothing, so this facing carries both
          -- the reason and the list (CR 708.2).
          --
          -- A SECOND ENTRY and not a widened first: a card with both abilities
          -- would offer two face-down casts, since the two objects differ (one has
          -- ward {2}) and CR 702.168d's price for turning up is not CR 702.37e's.
          -- Scryfall `keyword:morph keyword:disguise`, 2026-08-21, no hit -- a
          -- printing with both would be the card that refutes it, and the rules
          -- allow one (CR 701.58c and CR 701.58d put both procedures on one
          -- permanent).
          <> ( if not (Foldable.null (Keyword.disguiseCosts keywords))
                 then [Facing.FaceDown FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.Disguised, FaceDownState.listed = FaceDownCharacteristics.disguisedValue, FaceDownState.turnsUpBefore = Set.empty}]
                 else []
             )

-- Every cast this player may propose right now, in castZones' order, as the
-- (object, half, facing) triples Action.Cast is built from. `castable` re-checks
-- the permission per card, so a graveyard with no flashback card in it
-- contributes nothing.
--
-- ONE ENTRY PER CASTABLE FACE, which is CR 709.3's choice being offered rather
-- than made: a split card in hand with both halves affordable appears twice,
-- and the player picks by picking an action. A card whose halves are separately
-- gated appears only as often as CR 709.3a lets it.
--
-- AND ONE MORE PER FACE WITH MORPH OR DISGUISE, which is CR 702.37d's and CR
-- 702.168c's permission being offered the same way: "you can't normally cast a
-- card face down; a morph ability allows you to do so", and rule 702.168c is
-- that sentence again for disguise. Casting face up and casting face down are two
-- different casts of one card at two different costs for two different objects,
-- so they are two actions and the player picks -- the engine never decides which
-- (docs/design.md's second invariant). Both are then gated independently, since
-- CR 708.4 measures each against its own characteristics: a card whose face-up
-- cast is prohibited or unaffordable may still be castable face down, and the
-- other way round.
--
-- Read off the keywords the face being proposed HAS (castFacings), which is rule
-- 702.37a's own scope ("a static ability that functions in any zone from which
-- you could play the card"), so a multi-face card offers the morph cast only for
-- the half that has one.
--
-- AND ONE MORE FOR A HAND'S FUSE CARD, rule 702.102a's own permission, offered
-- the same way for the same reason -- see `fusedProposals` below.
castableSpells :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castableSpells pid gs = castableSpellsGiven (PlayerEffect.printedRows gs) (sharedBoard (Projection.controlGrants gs) (Projection.projectAll gs) Nothing gs) pid gs

-- castableSpells over ONE control-grant walk and one projection of `gs` for the
-- whole enumeration (#435), which Action.legalActions shares with its other
-- offers (#9709).
castableSpellsGiven :: [PlayerEffect.PrintedRow] -> Maybe SharedBoard -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castableSpellsGiven printed shared pid gs =
  let ungated = Projection.gatherUngated gs
      unopened = unpermittedWhereItLies printed ungated gs
      rowGated = unpermittedRowGated printed ungated pid gs
   in fmap fst (filter (\((oid, name, facing), up) -> castableGiven shared (Just up) pid oid name facing gs) (castProposalReads ungated (\oid -> not (unopened oid || rowGated oid)) pid gs))

-- Every cast castableSpells asks `castable` about, in castZones' order: each
-- castable face of each card `among` admits in a zone this player could cast
-- from, in each facing it may be cast in, plus a hand's fuse card. A test holds
-- castableSpells against the plain per-card `castable` over `const True`.
castProposals :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castProposals among pid gs = fmap fst (castProposalReads (Projection.gatherUngated gs) among pid gs)

-- castProposals, each beside proposalReads of its half's FACE-UP proposal
-- board, which castFacings reads and castableGiven shares (#10803). `ungated`
-- is Projection.gatherUngated of `gs`, here and in the two gates below.
castProposalReads :: [Projection.Gathered] -> (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> [((ObjectId.ObjectId, CardName.CardName, Facing.Facing), ProposalReads)]
castProposalReads ungated among pid gs =
  let gathered = Projection.gatheredAsProposed ungated gs
      upReads oid name = proposalReadsGiven (gathered oid) pid oid (asProposed oid name Facing.FaceUp gs)
      proposals oid = do
        face <- castableFacesFor oid gs
        let up@(MkProposalReads here _ _) = upReads oid (Face.name face)
        facing <- castFacings here
        pure ((oid, Face.name face, facing), up)
      -- CR 702.102a's third offer, beside the two halves and never instead of
      -- them: "if a player casts a split card with fuse FROM THEIR HAND, the
      -- player may choose to cast both halves of that split card rather than
      -- choose one half". A choice the player makes by picking an action, which
      -- is Split's own posture one line up -- the engine never decides which.
      --
      -- Named for the FUSED face (Parun.Engine.Card.fusedFace), whose name is the
      -- pair rendered (CR 709.4a) and so is neither half's;
      -- Parun.Engine.Game.resolveFace is what turns that name back into the spell
      -- rule 702.102b describes, so every conjunct of `castable` below -- the
      -- timing window, rule 702.102c's combined cost, both halves' targets --
      -- reads it without knowing fuse exists.
      --
      -- FACE UP alone: rule 702.102a is a permission to cast both halves, and a
      -- face-down cast has no halves to combine -- CR 708.2 leaves such a spell
      -- "no characteristics other than those listed by the ability or rules that
      -- allowed" it, which is one set of listed values rather than two halves.
      --
      -- HAND alone, which is rule 702.102a's own zone -- the ability "applies
      -- while the card with fuse is in a player's hand" -- so a fuse card in a
      -- graveyard or exile offers its halves and nothing more. And the caster's
      -- own: "from THEIR hand". The scenario
      -- sen-triplets-casts-either-half-of-an-opponent-s-wear-tear-but-not-both
      -- proves it.
      fusedProposals zone oid = do
        Monad.guard (zone == Zone.Hand && ownedBy pid oid gs)
        face <- Maybe.maybeToList (fusedFaceOf oid gs)
        pure ((oid, Face.name face, Facing.FaceUp), upReads oid (Face.name face))
      inZone zone = Foldable.concatMap (\oid -> proposals oid <> fusedProposals zone oid) (filter among (zoneCandidates zone pid gs))
   in Foldable.concatMap inZone castZones <> Foldable.concatMap proposals (Game.standInsOf pid gs)

-- CR 601.3 / 613.1f: is `oid` a graveyard or exiled card no permission can name
-- on this board, in any half or facing? Decided without projecting it, so
-- castableSpells pays nothing per such card (#6472).
--
-- Each of permitsCastFromGraveyard's permissions needs something the card or
-- the board lacks. The card prints no casting permission on any face, no
-- static that functions in a graveyard (Projection.functionsInGraveyard, so a
-- buried anthem is no reason to project), no keyword whose CR 702 permission
-- reaches a graveyard (Keyword.castingPermissionsOf, and CR 702.146a's
-- disturb) under that face's types, and carries no copy stamp (CR 707.2) and
-- no Object.playPermissions. No effect the board gathers with every gate open,
-- granted statics and copied ones included, reaches it outside colour and
-- power and toughness (CR 613.1e, 613.4), which open nothing because
-- Keyword.castingPermissionsOf reads only types and keywords: each other
-- effect's candidate set (Projection.candidatesFor) leaves it out, so none
-- grants it a keyword, an ability or a permission or changes its types or
-- text, under any proposal of a card adding no effect of its own. No CastFrom
-- row exists, and no effect grants a player ability that could carry one.
-- False wherever any of that fails, leaving the card to `castable`.
-- An exiled card carries no permission of its own either (exileGranted), and
-- any static at all leaves it to `castable`; Parun.CastSpec's "an exiled card
-- with no permission is ruled out unprojected" proves that zone.
-- Parun.CastSpec's "#6552 a buried Serra Angel is ruled out unprojected"
-- proves the keyword half, "an anthem confined to the battlefield leaves a
-- buried card unprojected" the reach, and "a buried static that functions only
-- on the battlefield is ruled out unprojected" the statics.
unpermittedWhereItLies :: [PlayerEffect.PrintedRow] -> [Projection.Gathered] -> GameState.GameState -> ObjectId.ObjectId -> Bool
unpermittedWhereItLies printed ungated gs =
  let opensNothing g = let l = Projection.layer (Projection.gModification g) in l == Layer.Color || (l >= Layer.CharacteristicPT && l <= Layer.SwitchPT)
      reached =
        Set.unions
          (fmap (\g -> Projection.candidatesFor (Projection.gAffected g) gs) (filter (not . opensNothing) ungated))
      quiet = castFromQuiet printed ungated gs
      keywordsPermitNothing face =
        let keywords = Face.keywordSet face
         in Foldable.null (Keyword.castingPermissionsOf (TypeLine.types (Face.typeLine face)) keywords) && Foldable.null (Keyword.disturbCosts keywords)
      printsNothing functions face = keywordsPermitNothing face && not (Foldable.any (functions face) (Face.staticAbilities face)) && Foldable.null (Face.castingPermissions face)
      -- Which statics of a face might function where the card lies; Nothing
      -- where the zone or the card's own state may open it.
      functioning oid obj = case Object.zone obj of
        Zone.Graveyard -> Just Projection.functionsInGraveyard
        Zone.Exile
          | Maybe.isNothing (Object.plotted obj),
            Maybe.isNothing (Object.foretold obj),
            Maybe.isNothing (Object.preparedCopyOf obj),
            Maybe.isNothing (Object.warped obj),
            Maybe.isNothing (Game.copyCastOf oid gs) ->
              Just (\_ _ -> True)
        _ -> Nothing
   in \oid -> case (Game.lookupObject oid gs, Game.cardOf oid gs) of
        (Just obj, Just card)
          | Just functions <- functioning oid obj ->
              Maybe.isNothing (Game.copyStampOf obj)
                && Foldable.null (Object.playPermissions obj)
                && Foldable.all (printsNothing functions) (Card.Type.faces card)
                && quiet
                && not (Set.member oid reached)
        _ -> False

-- No CastFrom row exists, printed or stored, and no effect `ungated` gathers
-- grants a player ability that could carry one (CR 601.3, 613.10): the
-- condition under which no permission opens a zone a player could not
-- already cast from.
castFromQuiet :: [PlayerEffect.PrintedRow] -> [Projection.Gathered] -> GameState.GameState -> Bool
castFromQuiet printed ungated gs = not (PlayerEffect.anyCastFromRow printed gs) && not (Foldable.any (Projection.grantsPlayerAbility . Projection.gModification) ungated)

-- CR 304.1 / 601.3: is `oid` a card in a zone only a CastFrom row opens to
-- `pid` -- a hand `pid` does not own, or a library (permittedFrom's library
-- arm) -- on a board where no permission can? Decided without projecting it,
-- as unpermittedWhereItLies decides one in a graveyard or exile (#9687):
-- castFromQuiet rules every such row out, and a card printing no static or
-- player ability on any face, with no copy stamp (CR 707.2), adds none under
-- any proposal. permittedOutside needs such a row too, or the copy-cast
-- stand-in the card is not. False wherever any of that fails, leaving the
-- card to `castable`. Parun.CastRestrictionSpec's "#9687 bob's card is ruled
-- out for alice unprojected until the grant" proves it for a hand, and its
-- Sen Triplets cases that the grant still opens the card;
-- Parun.CastPermissionSpec's "CR 601.3 the same sentence's cast half reaches
-- the top card" proves both for a library under Future Sight.
unpermittedRowGated :: [PlayerEffect.PrintedRow] -> [Projection.Gathered] -> PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> Bool
unpermittedRowGated printed ungated pid gs =
  let quiet = castFromQuiet printed ungated gs
      printsNothing face = Foldable.null (Face.staticAbilities face) && Foldable.null (Face.playerAbilities face)
      rowGated obj = case Object.zone obj of
        Zone.Hand -> Object.owner obj /= pid
        Zone.Library -> True
        _ -> False
   in \oid -> case (Game.lookupObject oid gs, Game.cardOf oid gs) of
        (Just obj, Just card) ->
          rowGated obj
            && Maybe.isNothing (Game.copyStampOf obj)
            && Maybe.isNothing (Game.copyCastOf oid gs)
            && Foldable.all printsNothing (Card.Type.faces card)
            && quiet
        _ -> False

-- CR 702.102a: the fused spell this card in a hand may be cast as, or Nothing
-- when it has no fuse there. The caller owns the zone; this asks the ABILITY,
-- through the projection (CR 613.1f names no zone), so a fuse an effect grants
-- to a card in a hand counts as a printed one does, and a printed one an effect
-- removes does not. Parun.CastRestrictionSpec's "CR 702.102a a fuse granted to a
-- card in a hand offers the fused cast" proves the grant.
fusedFaceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
fusedFaceOf oid gs = do
  card <- Game.cardOf oid gs
  -- The split card before the projection, which only a split card needs
  -- (#4698).
  face <- Card.fusedFace card
  Monad.guard (Keyword.hasFuse (projectedKeywords oid gs))
  pure face

-- CR 601.3 (Panglacial): may this card be cast from the library while its
-- controller searches their own library? A membership test on the card's casting
-- permissions -- a classification, never card identity.
permitsCastWhileSearching :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastWhileSearching pid oid face gs =
  Foldable.elem CastingPermission.CastFromLibraryWhileSearching (Cost.permissionsOf pid (Projection.project oid gs) oid face gs)

-- CR 601.3c / 601.3d: does this card carry a permission to be cast as though
-- it had flash? Cost.candidateCostsGiven asks its condition and prices it.
isFlashPermission :: CastingPermission.CastingPermission -> Bool
isFlashPermission permission = case permission of
  CastingPermission.CastAsThoughItHadFlash {} -> True
  CastingPermission.CastFrom {} -> False
  CastingPermission.PlayFromGraveyard -> False
  CastingPermission.CastFromLibraryWhileSearching -> False

-- CR 601.3 / 702.34a: may this player cast this card from the graveyard it lies
-- in?
--
-- THREE permissions read beside each other, because CR 601.3's "a rule or effect
-- allows that player" is reached from three directions and none is expressible
-- as another. The first is the flashback half of permitsCastWhileSearching's
-- membership test -- a permission the CARD carries about ITSELF. The second is a
-- CR 613.11 continuous effect a player has (Yawgmoth's Will), which no function
-- of a Face could answer: it is nowhere on the card being cast, and it names a
-- player. The third is Object.playPermissions, each one effect's permission
-- about this one card for one player (Jace, Telepath Unbound's -3), read with
-- its verb's face confinement (permitsCastUnderPermission).
--
-- Unprinted: that permission's keywords, its per-type budget and an increase no
-- target waives, on a graveyard card, kept out of card data by
-- Parun.EffectLintSpec's "no play permission outside exile carries keywords,
-- or a land play's or per-type budget".
--
-- Folding the second into the first would say the effect printed flashback onto
-- every card in the graveyard, which is neither CR 702.34a's meaning nor a thing
-- any timestamp could order; the object-scoped list is deliberately left unable
-- to say "for this player".
permitsCastFromGraveyard :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastFromGraveyard choice pid oid face gs =
  (PlayerEffect.inGraveyardAsYours pid oid gs && (Foldable.any (Cost.permitsFromZone Zone.Graveyard) (Cost.permissionsOf pid (Projection.project oid gs) oid face gs) || permitsDisturb oid face gs))
    || PlayerEffect.mayCastFrom choice pid Zone.Graveyard oid gs
    || permitsCastUnderPermission pid oid face gs

-- CR 702.146a's permission, which is the one rule 702 permission no keyword set
-- of the PROPOSED half can carry: "you may cast this card TRANSFORMED from your
-- graveyard", so the half being proposed is the back face and the ability is
-- printed on the front. CR 712.8d is the rule that lets the front face's
-- ability be read at all while the back face is what is evaluated, and
-- Parun.Engine.Card.convertedFace is the same read one function over -- it is what
-- put this face in castableFaces in the first place, so the two cannot disagree
-- about which half disturb reaches.
--
-- Scoped to the CONVERTED face for that reason. Answering True for the front
-- face as well would make a disturb card castable from a graveyard for its
-- PRINTED cost, which rule 702.146a does not say; the cost half
-- (Parun.Engine.Cost.candidateCostsGiven) is scoped the same way, so neither the
-- permission nor the price reaches the front half.
--
-- The FRONT face's keywords are PROJECTED where the card lies (CR 613.1f), with
-- the object stamped as that face, since the caller's stamp is the back half and
-- carries the back face's keywords: Yixlid Jailer's "lose all abilities" takes
-- disturb away there. data/scenarios/transform/cr-702-146a-613-1f-under-yixlid-jailer-a-buried-baithook-angler-offers-no-disturb-cast.json
-- proves it.
-- A GRANTED one counts the same way, and castableFacesFor below is what
-- proposes the face it reaches.
permitsDisturb :: ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsDisturb oid face gs = case Game.cardOf oid gs of
  Nothing -> False
  Just card ->
    let front = Cost.frontFaceKeywords oid card gs
     in fmap Face.name (Card.convertedFaceGiven front card) == Just (Face.name face)
          && not (Foldable.null (Keyword.disturbCosts front))

-- CR 712.8d: the faces this object may be cast as (Game.castableFacesOfId), with
-- the converted face -- the back face rule 702.146a's disturb or rule 702.162a's
-- more than meets the eye reaches -- decided by the keywords the FRONT face HAS
-- where the card lies (Cost.frontFaceKeywords) rather than the ones it prints.
-- So a granted one proposes the face, and a removed one withdraws it. Every road
-- to a proposed cast reads this: castProposals, castableWhileSearching and
-- Parun.Engine.Resolve.Effect.offerCast. Parun.TransformSpec's "CR 702.146a a
-- disturb granted to a card in a graveyard casts it transformed" proves it.
--
-- An object carrying a copy stamp is left to Game.castableFacesOf alone: its
-- faces are the stamp's (CR 707.2), and the printed card's back face is not one.
castableFacesFor :: ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
castableFacesFor oid gs = case (Game.lookupObject oid gs, Game.cardOf oid gs) of
  (Just obj, _) | Maybe.isJust (Game.copyStampOf obj) -> Game.castableFacesOfId oid gs
  (_, Nothing) -> Game.castableFacesOfId oid gs
  (_, Just card) ->
    let printed = fmap Face.name (Card.convertedFace card)
        converted = Card.convertedFaceGiven (Cost.frontFaceKeywords oid card gs) card
     in filter (\face -> Just (Face.name face) /= printed) (Game.castableFacesOfId oid gs) <> Maybe.maybeToList converted

-- CR 400.1 / 400.3: is this the object's owner, and so the player whose copy of a
-- per-player zone it lies in?
--
-- The conjunct the hand arm above owes once zoneCandidates offers every player's
-- hand: rule 304.1's "their hand" names one seat, and neither the candidate list
-- nor a Filter says which any more; see #2169. Rule 702.34a's "your graveyard"
-- is PlayerEffect.inGraveyardAsYours instead, which CR 609.4a widens.
--
-- An object with no record answers False, which is the only honest reading: a
-- permission scoped to a seat cannot be judged for a card that is not there.
ownedBy :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
ownedBy pid oid gs = fmap Object.owner (Game.lookupObject oid gs) == Just pid

-- CR 613.1: the keywords a card has where it lies, projected rather than
-- printed. Rule 702.34a's permission is stated by the ABILITY, and an ability
-- granted to a card lying in a graveyard (Viral Spawning's own, CR 113.6f, which
-- Projection.gather reaches there) states it as much as a printed one does
-- (#1385).
--
-- Read off the OBJECT, so the CR 709.3a half the caller stamped through
-- asProposed is the one projected -- the same posture Parun.Engine.Cost.costsFor
-- takes for the cost half of the same sentence.
projectedKeywords :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Keyword.Type.Keyword
projectedKeywords oid gs = Map.keysSet (Projection.keywordsOf oid gs)

-- The library cards this player may cast while searching their own library:
-- permitted, not prohibited, affordable, and with a fillable target set.
-- Deliberately omits timingOk -- the permission excepts timing, by the card's
-- ruling ("follows all normal rules ... except for timing").
--
-- The prohibition is NOT omitted, and that is the point: CR 601.3 is one sentence
-- with two halves, and the Panglacial permission answers only the "allows" one,
-- so a Rule of Law still stops a cast from the library, and so does a Null
-- Chamber that named the Wurm. CR 205.4e's restriction rides along for the same
-- reason; a regression fence, since no test casts a legendary sorcery while
-- searching.
--
-- Those three conjuncts, and the affordability and target-fillability beside
-- them, are `castableWhenOffered` below -- shared with CR 608.2g's other
-- producer, so the two offers cannot come to disagree about what is still asked.
--
-- printedRestrictionsOk rides along too, and it is the closest call of the three:
-- a "Cast this spell only during the declare attackers step" IS about timing, so
-- the ruling's "except for timing" could be read to lift it. parun takes the
-- narrower reading -- the ruling excepts the RULES' own timing window (CR 302.1 /
-- 307.1), not a prohibition the card prints on itself. A regression fence: no
-- test casts such a card while searching.
--
-- ONE ENTRY PER CASTABLE HALF, exactly as castableSpells offers a hand's split
-- card twice: CR 709.3's "A player chooses which half of a split card they are
-- casting" is a choice CR 601.3 does not take away, so a split card printing
-- the permission on both halves reaches the prompt as two options and the
-- player picks. Each half is gated on its own, which is CR 709.3a.
--
-- AND ONE PER FACING, castableSpells' posture for CR 702.37d's reason: a morph
-- card may be cast face down from any zone it could be cast from (CR 702.37c),
-- and CR 708.4 gates that cast on the face-down characteristics. So a printed
-- permission, text the face-down object lacks (CR 708.2a), offers only the face-up
-- cast, while a GRANTED one whose affected set still matches offers both.
-- Parun.CastSpec's "CR 702.37c a granted permission offers Skirk Marauder face
-- down while searching" proves it.
--
-- `portion` is CR 701.23f's: the cards of the library a replaced search looks
-- through (Aven Mindcensor), or Nothing for the whole of it. A card outside it
-- is not offered
-- (docs/decisions/whether-a-card-outside-a-narrowed-search-can-be-cast-while-searching.md).
--
-- A token awaiting CR 704.5d there is no card (CR 108.2b) and couldn't move to
-- the stack (CR 111.8), so it is not offered:
-- cr-108-2b-a-token-in-a-library-is-not-offered-face-down-while-searching.
castableWhileSearching :: Maybe (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castableWhileSearching portion pid gs =
  let allowed oid face facing =
        let name = Face.name face
            -- The same stamped state `castable` gates on, for the same rule:
            -- the Panglacial ruling's exception is about TIMING, so the half
            -- and facing a library cast is evaluated against are still CR
            -- 709.3a's and CR 708.4's.
            proposed = asProposed oid name facing gs
         in permitsCastWhileSearching pid oid face proposed
              && castableWhenOffered ManaSpending.AsProduced pid oid name (Cost.candidateCostsFor pid name oid proposed) proposed
      proposals oid = do
        face <- castableFacesFor oid gs
        facing <- castFacings (Projection.project oid (asProposed oid (Face.name face) Facing.FaceUp gs))
        Monad.guard (allowed oid face facing)
        pure (oid, Face.name face, facing)
   in Foldable.concatMap proposals (filter (\oid -> maybe True (Set.member oid) portion) (Game.cardsIn Zone.Library pid gs))

-- CR 608.2g: everything a cast an EFFECT offers must still satisfy, given the
-- candidate costs that offer supplies. `castable`'s conjuncts minus the two the
-- offer itself answers:
--
--   * TIMING. CR 608.2g's cast happens inside a resolution, where CR 117.1a's
--     window is closed and no player has priority. The Panglacial ruling says the
--     same of that rule's other producer -- "follows all normal rules ... except
--     for timing".
--   * CR 601.3's PERMISSION and the zone it turns into. The effect instructing
--     the cast IS the permission, and it names the object rather than a zone, so
--     inCastableZone has nothing to ask. Each caller keeps its own gate for the
--     half of rule 601.3 that is about the card -- Panglacial's printed
--     permission above, and CR 310.12b's "it" being where the exile left it.
--
-- Everything else stays, and CR 601.3's own second half is why: that rule is one
-- sentence with two limbs, and neither producer excepts the PROHIBIT one. A Rule
-- of Law still stops the cast, a Null Chamber that named the card still stops it,
-- CR 205.4e still applies, an unpayable cost is still no offer, and CR 601.2c
-- still needs a fillable target set.
--
-- The candidates arrive as an ARGUMENT rather than being read from the object,
-- because that is exactly what CR 118.9's "applied to it from another effect"
-- changes: an offer carrying that alternative hands in the one cost the rule
-- allows (CR 118.9a), where an offer carrying none hands in
-- Cost.candidateCostsFor's own list -- tagged, so CR 702.103d can tell the
-- bestow candidate from the printed one.
--
-- `gs` must already be `asProposed`-stamped for the half being offered, as
-- `castable`'s conjuncts require.
--
-- `spending` arrives as an argument for the candidates' reason: CR 118.14's rider
-- can be the OFFER's own sentence (Parun.Types.CastOffer.spending) rather than the
-- exiled card's permission, and the gate has to price the offer the way the cast
-- will pay for it.
castableWhenOffered :: ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> [CandidateCost.CandidateCost] -> GameState.GameState -> Bool
castableWhenOffered spending pid oid name candidates proposed =
  -- CR 702.61a, for CR 601.3's own reason: an offered cast is still a cast.
  -- Reachable because CR 702.61b keeps triggered abilities going on the stack, so
  -- one can resolve ABOVE the split-second spell and offer a cast while it is
  -- still there.
  not (SplitSecond.inForce proposed)
    -- CR 601.3's prohibit half, CR 601.2c's fillability and CR 601.2h's
    -- affordability (under payableDeclaring's declarations), asked per
    -- candidate for `castable`'s reason and through its predicates: CR
    -- 702.103d judges a bestow announcement on the Aura it makes of the spell,
    -- and an offer that hands in the card's own list (CR 118.9's absent)
    -- carries that candidate.
    --
    -- A REGRESSION FENCE on this path rather than a proved behaviour: no board in
    -- the pool puts a CastOffer together with a bestow card and either a
    -- prohibition or an empty battlefield, or with an X-reading target bound
    -- (fillableXs), so reverting the per-candidate reading here leaves the
    -- suite green. `castable` and `castSpellWith` are where the same predicates
    -- are proved.
    && Foldable.any
      ( \candidate ->
          candidateAllowed pid oid proposed candidate
            && let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
                in payableDeclaring
                     (const True)
                     (\paid modes boardReads@(MkProposalReads here _ _) stamped cost -> targetable Map.empty (CandidateCost.keyword candidate) here pid oid name stamped modes && payableCost (fillableXs modes pid oid name (Cost.stampPaidCosts paid oid proposed) candidate) modes Nothing (CandidateCost.reductions candidate) (manaCostSpending pid oid (proposedFace oid name proposed) candidate proposed (spendingWith spending pid oid proposed)) (candidateNarrowing oid proposed candidate) boardReads pid oid stamped cost)
                     (proposalReads pid oid board)
                     pid
                     oid
                     board
                     (CandidateCost.cost candidate)
      )
      candidates
    && printedRestrictionsOk (Cost.asSpellProjected pid oid proposed) pid oid name proposed
    && legendaryRestrictionOk (Cost.asSpellProjected pid oid proposed) pid oid name proposed

-- CR 601.3 (Panglacial): while a player searches their own library, offer them
-- the chance to cast a castable-while-searching card from it, before any card is
-- found (per the ruling). Loops so multiple copies may be cast; each cast removes
-- a card from the library, so castableWhileSearching shrinks and the loop
-- terminates. castSpellWith, untimed, is the re-entrant call -- casting
-- mid-resolution, the whole point.
castWhileSearching :: Maybe (Set.Set ObjectId.ObjectId) -> ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> Game.Type.Game ()
castWhileSearching portion perform pid = do
  gs <- State.get
  case castableWhileSearching portion pid gs of
    [] -> pure ()
    options -> do
      let decider = Decide.deciderFor pid gs
      choice <- Game.choose (Prompt.CastWhileSearching decider pid options)
      case choice of
        Nothing -> pure ()
        Just (oid, name, facing) ->
          -- Reject-not-repair: an option not in the offered set is a no-op that
          -- ends the loop, never a repair. The TRIPLE is what is checked, so a
          -- half or facing the offer did not include is rejected even when the
          -- card's other one was offered (CR 709.3a, 708.4).
          Monad.when (Foldable.elem (oid, name, facing) options) $ do
            -- Untimed: the permission IS the card's timing exception (its
            -- ruling).
            castSpellWith perform False False False CastObligation.Optional (\_ _ -> True) [] ManaSpending.AsProduced pid oid name facing
            castWhileSearching portion perform pid

-- CR 601.2's own order, walked in it: 601.2a moves the card to the stack FIRST,
-- then 601.2b chooses the modes and the cost and announces X and the Phyrexian
-- symbols, then 601.2c chooses the targets, then 601.2f-h totals the cost and
-- pays it, and 601.2i records that the spell has been cast. The spell is a stack
-- object for the whole of its own announcement, which is what makes every read
-- below see the CR 400.7 incarnation rather than the card still sitting in a
-- hand. CR 115.5 is what keeps that from being a new bug rather than a fix: the
-- spell now appears in its OWN Pool.Spells, and a spell on the stack being an
-- illegal target for itself takes it back out (Target.legalRecipients).
--
-- TWO things are read from `before`, one step ahead of the move, because CR
-- 400.7 mints an incarnation with no memory of where it came from: the zone the
-- cast was proposed FROM, which armCastFromGraveyard needs, and the CANDIDATE
-- COSTS, which parun offers by zone -- unless an effect applied an alternative
-- cost, in which case CR 118.9's is the only one (castSpellWith). CR 601.2b
-- determines those at the proposal, so locking them in there is the rule's own
-- reading rather than a workaround.
--
-- REJECT-NOT-REPAIR, as a genuine rewind: an illegal answer at any step restores
-- `before`, which is what undoes the CR 601.2a move -- CR 601.2's own remedy, and
-- the posture Activate.activateAbility already takes. Parun.CastSpec's pair "CR
-- 601.2 a mis-coloured mana answer unwinds the whole cast" and "the same cast
-- with the right colour succeeds" prove it end to end: one colour apart, and the
-- rejected one leaves the card in hand with its payer untapped. What the restore
-- does NOT undo is a prompt already issued (#741).
--
-- Every prompt below is answerable: legalActions only offers affordable,
-- fully-fillable casts. A legal answer CAN still fail after the prompt, and one
-- class of it is deliberate: castability asks whether SOME sequence of choices
-- pays the cost, and a player who then taps their only Birds of Paradise for the
-- wrong colour cannot pay (Cost.payMana argues why the engine must let them).
-- What must NOT happen is parun offering a route it can already see the total cost
-- cannot pay, which is why Cost.announce is handed CR 601.2f's totalling below.
--
-- A spell with no slots (in its chosen modes) asks nothing.
--
-- `name` is CR 709.3's half-choice, ALREADY MADE: the rule puts it before the
-- card is put onto the stack, so it arrives with the proposal rather than being
-- prompted for here. CR 601.2b's last sentence is what that buys -- a
-- previously made choice may restrict the ones announced below.
--
-- `facing` is CR 702.37c's other already-made choice, and it rides the action
-- for CR 709.3's reason one rule over: CR 708.4 puts the turning-over BEFORE the
-- object is put onto the stack, so it cannot be a prompt inside the
-- announcement.
castSpell :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Game.Type.Game ()
castSpell perform = castSpellWith perform True False False CastObligation.Optional (\_ _ -> True) [] ManaSpending.AsProduced

-- castSpell with CR 118.9's other source of an alternative cost: one "applied to
-- it from another effect" rather than listed in the spell's own text. A non-empty
-- list REPLACES the candidate list with it; the empty list is CR 601.2b's own
-- candidates, which is every cast the rules themselves offer.
--
-- A LIST because one applied cost can still be several candidates: CR 118.9d
-- keeps the face's additional costs on it, and one of those may print a CHOICE
-- of payments (Cost.choiceVariants), which CR 601.2b announces here like any
-- other candidate.
--
-- REPLACES rather than joins, and CR 118.9b is why: "an effect that allows you to
-- cast a spell may require a certain alternative cost to be paid". CR 310.12b's
-- offer is one of those -- a player casting a defeated Siege does not get to pay
-- {2}{W} instead -- and CR 118.9a's "only one alternative cost can be applied to
-- any one spell" is what keeps the printed alternatives from joining it.
--
-- Whether the cast may be offered at all is `castableWhenOffered`'s question,
-- asked by the caller that made the offer; `offerAdmits` is the one thing about
-- the offer re-checked here, the quality it states of the spell, which CR
-- 601.2e re-asks at the mana value cast.
--
-- `offered` is a different question from `applied`, and it is CR 601.3's rather
-- than CR 118.9's: whether an EFFECT is what permits this cast (CR 608.2g),
-- which is what lets Cost.candidateCostsGiven price a card in a graveyard at all.
-- It is passed to the SAME function the gate above priced the offer with, so the
-- announcement cannot be offered a candidate the cast then refuses to find.
--
-- `obligation` is CR 608.2g's: whether an effect instructs the cast rather
-- than allows it (Scratch.mustCast).
--
-- `bare` withholds every announcement that would add mana to the cost, where the
-- spell can be cast without it (addsMana, castProposed): the last asking of a
-- cast an effect forces, whose player could otherwise leave it unmade by
-- announcing a kicker and tapping nothing
-- (Parun.Engine.Resolve.Effect.offerCastOnce). It also offers no modes and no
-- answer about a keyword's optional cost that would leave the spell unable to be
-- cast without a mana ability, where some other would not
-- (docs/decisions/whether-a-forced-cast-must-pay-an-optional-cost.md).
--
-- `timed` says whether a window governs this cast at all: False for one an
-- effect offers (CR 608.2g) and for one made while searching (castWhileSearching),
-- so neither CR 601.3b's narrowing nor its CR 601.2e re-check reaches them.
--
-- `widened` is CR 118.14's, and a third question again: how the caster may spend
-- mana toward whatever cost the two above settled on. castProposed joins it
-- with the held permission's rider for a cast made under that permission.
castSpellWith :: ManaAbilityPerformer.ManaAbilityPerformer -> Bool -> Bool -> Bool -> CastObligation.CastObligation -> (CandidateCost.CandidateCost -> Integer -> Bool) -> [CandidateCost.CandidateCost] -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Game.Type.Game ()
castSpellWith perform timed offered bare obligation offerAdmits applied widened pid oid name facing = Event.announcing $ do
  -- CR 601.3f, asked of the card while it is still face down, `faceDownGateOk`'s
  -- reason; `permissions` below is what reads it.
  looks <- State.gets (Exile.mayLookAt pid oid)
  lying <- State.get
  -- CR 406.3a, run BEFORE `before` is read and so before CR 601.2e's rewind
  -- captures it: the turn happens just before the announcement rather than
  -- inside it, so a cast the player backs out of leaves the card face up
  -- (docs/decisions/whether-a-reversed-cast-turns-a-face-down-card-back-down.md).
  State.modify' (turnedUpForPlay oid facing)
  before <- State.get
  -- CR 601.3: which permission the card holds this cast is made under, where
  -- it holds several that differ; an offered cast is made under the offer (CR
  -- 608.2g). Every read of the permission below is of `held`, the board
  -- narrowed to it, while a rejection still rewinds to `before`. The
  -- scenarios squee-the-immortal-cast-from-exile-under-* prove the choice.
  let playable board = not timed || castableUnderHeld Nothing Nothing pid oid name facing board
      -- Asked of the card as it lay, since CR 406.3a gives one exiled face
      -- down no permission of its own (faceDownGateOk). The scenario
      -- khan-vengeful-heart-exiled-face-down-by-tezzerets-reckoning-spends-its-one-play
      -- proves it.
      unheld = underHeld oid Nothing lying
      -- What castWays does not tell from a cast under a held permission: the
      -- card's own ability to be cast for any cost, and, where every held
      -- permission states an alternative cost (CR 118.9b), a player's.
      apart options =
        let board = asProposed oid name facing unheld
         in PlayerEffect.mayPlayFromOwnGraveyard Map.empty PermissionVerb.Cast pid oid unheld
              || ( Game.zoneOf oid unheld == Just Zone.Exile
                     && ( maybe False (\face -> Cost.ownPermissionOpens Zone.Exile pid oid face board) (proposedFace oid name board)
                            || (Foldable.all (Maybe.isJust . ExilePlayPermission.alternativeCost) options && PlayerEffect.mayCastFrom (Cost.castChoice pid oid board) pid Zone.Exile oid board)
                        )
                 )
  chosen <- if offered then pure Nothing else chooseHeldPermission pid oid playable (playable unheld) apart (castUnderDiffers oid before) (\permission -> let board = asProposed oid name facing before in maybe False (\face -> heldAdmits oid face board permission) (proposedFace oid name board)) before
  let held = if offered then underHeld oid Nothing before else maybe before (\permission -> underHeld oid permission before) chosen
      -- The state the GATE measured, which is `held` with CR 709.3's half and
      -- CR 708.4's facing stamped on. Read from rather than written to the
      -- game: the card has not moved, and the move below is what makes the
      -- stamp real.
      proposed = asProposed oid name facing held
  case proposedFace oid name proposed of
    Nothing -> pure ()
    Just face -> do
      let castFrom = Game.zoneOf oid before
          -- CR 723.3c's last sentence, captured BEFORE CR 601.2a's move for
          -- `castFrom`'s reason: the move mints a fresh CR 400.7 incarnation and
          -- Object.newIncarnation clears this field with the rest of the
          -- per-incarnation state, so this line is the only point where the
          -- permanent the copy was minted for is still nameable.
          preparedFor = Game.lookupObject oid before >>= Object.preparedCopyOf
          -- The proposal board's reads, shared by the narrowings below.
          MkProposalReads proposedHere proposedSpell proposedRows = proposalReads pid oid proposed
          -- Read off the PROPOSED state, so a face-down cast is priced at CR
          -- 702.37a's {3} rather than at the card's own mana cost -- the same
          -- candidate list `castable` gated the offer on.
          -- CR 903.8's commander tax is added HERE, before CR 601.2a's move,
          -- and not left to Cost.total further down. The move mints a fresh CR
          -- 400.7 incarnation on the stack, and the tax is a question about the
          -- command zone -- so by the time castProposed prices `sid`, the object
          -- the rule is about is gone. `oid` is still in the command zone at this
          -- line, which is the only point where the question has an answer.
          --
          -- The castability GATE (castable, below) prices the same spell through
          -- Cost.total on this same pre-move id, so it sees the tax too, and the
          -- two agree. Nothing is double-counted: Cost.total adds the tax only
          -- for an object currently in the command zone, and `sid` never is.
          --
          -- Added to the candidate rather than kept as a separate increase
          -- because CR 601.2f applies every increase before any reduction, so
          -- {2} folded in here and {2} added as an increase reach the same total
          -- -- and a cost reduction still applies to it, which is what rule
          -- 601.2f's order says and what Commander decks expect.
          --
          -- The increase the card's own permission states is no part of a
          -- candidate: castProposed charges it to a cast made under that
          -- permission alone (Cost.permissionCostChanges).
          taxed = Cost.plusCommanderTax proposedSpell pid oid proposed
          -- CR 601.2b's candidates, each still carrying the keyword ability
          -- that offered it (Cost.candidateCostsFor). The tag is what CR
          -- 702.34a's "if the flashback cost was paid" is asked of once the
          -- payment is made; a cost `applied` from another effect (CR 118.9)
          -- carries the tag its OFFER stated (CastOffer.offeredBy) and otherwise
          -- none, because no keyword offered it.
          --
          -- FILTERED by CR 601.3 and CR 601.2c one candidate at a time, the same
          -- predicates the gate above passed: CR 702.103d judges each announcement
          -- on the characteristics its own choice gives the spell, so a
          -- prohibition or an unfillable enchant slot that reaches only some of
          -- them must narrow what CR 601.2b offers rather than refuse the cast.
          --
          -- And by CR 702.190a's window before them, through the same
          -- windowedCandidates the gate used. ONE WRITER, EVERY ROAD: a gate that
          -- kept the cast and a list that offered every cost would let the player
          -- pay in a window the gate itself would have refused, which is what
          -- Parun.CastSpec's sneak case "asked for the printed {2}{U} the answerer
          -- gets rule 702.190a's cost anyway" reddens.
          -- This is the narrowing the player SEES -- Prompt.ChooseCost is built
          -- from this list -- and it is what keeps a bestow cast on a board with
          -- no creature from being offered and then rejected; see #2911.
          --
          -- Asked HERE, one step ahead of rule 601.2a's move, because that is
          -- where both questions have an answer: prohibitsCasting's sorcery-speed
          -- arm reads an empty stack, which this spell would otherwise be standing
          -- on, and `targetable` measures the slots before the move for the reason
          -- its own haddock gives.
          --
          -- A no-op for every cast the pool can otherwise propose: with no
          -- bestow candidate every board is the same board, so the filter keeps
          -- all of them or the gate above kept none.
          fillableDeclaring candidate =
            let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
                MkProposalReads _ spell _ = proposalReads pid oid board
             in Foldable.any (\paid -> candidateFillable Nothing pid oid name (Cost.stampPaidCosts paid oid proposed) candidate Nothing) (Cost.gateDeclarations (Map.keysSet (PC.keywords spell)))
          candidates =
            filter
              -- candidateInZone only where `castable` gated the cast: an
              -- offered cast (CR 608.2g) and one made while searching carry
              -- their own permission.
              (\candidate -> candidateAllowed pid oid proposed candidate && (not timed || candidateInZone pid oid name proposed candidate) && fillableDeclaring candidate)
              ( fmap
                  (\candidate -> candidate {CandidateCost.cost = taxed (CandidateCost.cost candidate)})
                  ((if timed then candidatesWithWays pid oid name proposed else id) (windowedCandidates proposedRows proposedHere timed pid oid name proposed (if Foldable.null applied then Cost.candidateCostsGiven offered proposedHere proposedSpell pid name oid proposed else applied)))
              )
          -- CR 400.7g / 613.1: the keywords the card has WHERE IT LIES, read one
          -- step ahead of the move below for the reason `castFrom` is. The move
          -- mints a fresh incarnation on the stack, and an ability granting this
          -- card flashback while it sat in the graveyard (Viral Spawning's own)
          -- stops applying the moment it leaves -- so armCastFromGraveyard, which
          -- runs after the move, could not ask the question there.
          --
          -- Reading it here is HOW parun keeps rule 400.7g's "that ability will
          -- continue to apply to the new object that card became": the value
          -- crosses the move that the grant cannot. armCastFromGraveyard is where
          -- the carried answer is spent.
          keywordsBefore = projectedKeywords oid proposed
          -- CR 601.3: the held permission the cast may be made under, a VALUE
          -- since CR 400.7's new incarnation on the stack holds none, so
          -- castProposed has to be handed it. Nothing for an offered cast (CR
          -- 608.2g). Whatever zone the card was in: a copy cast from outside
          -- the game holds one too
          -- (cr-707-12-discord-s-random-name-is-cast-as-a-copy-paid-with-any-type-and-the-cast-copies-the).
          ownHeld = Monad.join chosen
          -- CR 611.2a: the one-shot rows this cast would spend, asked of
          -- the PROPOSED state -- the view the gate read, one step ahead of the
          -- move that forgets the card -- and consumed by castProposed only once
          -- the announcement has succeeded, so a rejection spends nothing. Each
          -- candidate's own board, by CR 702.103d: Savage Summoning's next creature
          -- spell is not a bestowed Aura spell.
          spent castAs = PlayerEffect.spentByCast pid oid (proposedFor pid oid castAs proposed)
          -- CR 611.2f: the keywords player effects give the spell, asked of the
          -- same state for the same reasons.
          rowKeywords castAs = PlayerEffect.spellKeywords pid oid (proposedFor pid oid castAs proposed)
          -- CR 601.3: the permissions this cast can be made under, asked of the
          -- same PROPOSED state and for `spent`'s reason -- the ones the gate
          -- offered the cast under are the ones castProposed chooses among, and
          -- a rejected announcement spends none. Each candidate's own board, by
          -- CR 702.103d: a bestowed spell is no creature spell.
          --
          -- CR 608.2g / 601.3: an untimed cast, one an effect offers or one made
          -- while searching, is made under that instruction or the search
          -- permission alone. A static permission leaves the timing as it is
          -- (Thundermane Dragon's ruling of 2025-04-04; Mikey & Don, Party
          -- Planners' "timing restrictions apply"), so it admits nothing
          -- mid-resolution: no way is chosen, no budget spent, and no rider,
          -- cost (Demonic Embrace's second ruling), reduction or entry counter
          -- taken.
          -- data/scenarios/cast-permission/cr-608-2g-a-turtle-djinn-of-wishes-offers-off-the-library-is-not-cast-under-mikey-and-don.json
          -- proves it.
          permissions castAs = (if timed then lookedWays looks else const []) <$> (let board = proposedFor pid oid castAs proposed in candidateWays (\src -> Event.permissionLinked pid src board oid) pid oid castFrom face board castAs)
          -- CR 400.7h / 611.3d: what the permission a cast is made under gives
          -- the spell it becomes, asked of the same PROPOSED state -- the board
          -- that source was offering it on.
          riders spell = foldMap (\(src, _) -> Event.permissionRiders src proposed spell)
      -- CR 601.2a, carrying CR 709.3a's "only that half is considered to be put
      -- onto the stack": the chosen half is part of the move rather than a
      -- stamp applied once it has landed, so the CR 400.7 incarnation never
      -- exists without it and every read of it -- inside the move as much as in
      -- CR 601.2b's announcements below -- sees that half alone (CR 709.3b)
      -- rather than CR 709.4's combined view. Event.changeZoneCasting says what
      -- it costs and what can observe it.
      --
      -- `pid` rides along for the same reason and is the rest of that rule: "that
      -- player becomes its controller" (CR 601.2a, CR 405.4). Fixed by the move
      -- and never re-derived, which is what keeps a spell cast off someone else's
      -- card resolving under its CASTER rather than its owner (#83).
      --
      -- `name` is the same name castable's gate stamped through asProposed, so
      -- the offer and the announcement cannot name different halves.
      --
      -- Nothing means the id was unknown or the CR 616.1 replacement loop
      -- cancelled the move, and a proposal whose first step did not happen is
      -- one the game returns from (CR 601.2). A redirect that lands the card
      -- elsewhere is not Nothing, and the cast runs on:
      -- docs/synthetic-readings/whether-a-cast-redirected-off-the-stack-is-still-a-cast.md.
      --
      -- CR 708.4 is the same claim about the other status: the object is turned
      -- face down BEFORE it is put onto the stack, so the move carries the
      -- facing too and no reader inside it sees a face-up incarnation.
      moved <- Event.changeZoneCasting (ManaAbilityPerformer.settle perform) pid oid Zone.Stack (Just name) facing
      -- ONE object on the stack, which is CR 601.2a's "the spell": the funnel
      -- answers with more than one arrival only for a melded permanent leaving
      -- the battlefield (CR 713.8), and CR 601.2's cast moves a CARD or a copy
      -- of one from a zone that holds no permanent.
      case Seq.viewl moved of
        Seq.EmptyL -> State.put before
        sid :< _ -> do
          -- A card a resolved copy effect covers is cast as the copy, run
          -- BEFORE the announcement so every step below reads one board:
          -- followCopyIntoSpell for a timed copy, carryCopyIntoSpell for a
          -- stamped one. CR 601.2e's rejection puts `before` back.
          State.modify' (followCopyIntoSpell oid sid)
          State.modify' (carryCopyIntoSpell before oid sid)
          -- CR 106.6: mana that may be spent only to cast THIS card names the
          -- spell it has just become, for the same step's reason.
          State.modify' (followIntoPools oid sid)
          -- CR 601.2a, carried across the move that forgets it (CR 400.7) and
          -- BEFORE castProposed, which prices the spell at CR 601.2f: the tax
          -- Aven Interrupter puts on a spell cast from a graveyard is read off
          -- this field, and the gate above priced the same cast off the copy
          -- `asProposed` stamped.
          State.modify' (stampCastFrom sid castFrom (Game.pileHolderOf oid before))
          -- CR 702.143c's "a spell that was a foretold card before it was cast",
          -- carried across the move for `castFrom`'s reason.
          State.modify' (stampForetold sid (Game.lookupObject oid before >>= Object.foretold))
          -- CR 723.3d's "a spell cast as a prepare spell", carried across the
          -- move for `castFrom`'s reason, off `preparedFor`.
          State.modify' (stampCastPrepared sid (Maybe.isJust preparedFor))
          -- CR 601.2e's re-asking, at the announced mana value, of a prohibition,
          -- of the permission the cast is made under, of the effect applying
          -- its alternative cost, of the keyword ability offering that cost and
          -- of the quality a resolving offer states of
          -- the spell (`offerAdmits`, True for any other cast), judged on the same
          -- proposal board candidateAllowed judged them on, and of a flash
          -- window where a window times the cast at all, the chosen candidate's.
          let refusedAt candidate permission lapsed x manaValue =
                let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
                 in PlayerEffect.prohibitsAtManaValue pid oid manaValue board
                      || not (wayAdmits (Just x) pid oid proposed candidate permission)
                      || not (grantAdmits x pid oid proposed candidate)
                      || not (Cost.offeredAt x pid oid board candidate)
                      || not (offerAdmits candidate manaValue)
                      || (timed && flashRefusedAt pid oid name candidate lapsed manaValue board)
          -- CR 601.2: from here to CR 601.2i the spell is being cast
          -- (Event.casting).
          Event.casting obligation pid sid (castProposed perform bare widened pid oid sid face castFrom preparedFor keywordsBefore candidates spent rowKeywords permissions (riders sid) (candidateAllowed pid oid proposed) (\x -> wayAdmits x pid oid proposed) refusedAt (aimedWindow (not timed || timingOk proposedRows proposedHere pid oid name proposed) oid proposed) ownHeld before)

-- CR 305.2a / 305.3: whether `pid` may play a land at all now -- it is their
-- turn, and the lands they have played this turn fall short of the lands they
-- can play. The per-PLAYER half of CR 116.2a's window, asked by
-- Parun.Engine.Action.legalActions of the special action and by
-- Parun.Engine.Resolve.Effect's offer of a land play during a resolution, which
-- CR 305.2a counts and CR 305.2b and 305.3 hold to the same limits.
--
-- A comparison of two counts and never a yes/no, because CR 305.2 lets a
-- continuous effect raise the first one (Exploration, Azusa Lost but Seeking).
-- Strictly greater is CR 305.2b read from the other side: it forbids the play
-- once the allowance is EQUAL TO OR LESS THAN the tally, and less than is
-- reachable -- Exploration destroyed after the second land leaves an allowance
-- of one against a tally of two. An allowance raised without bound (Naya's
-- "any number") refuses nothing.
landDropOpen :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> Bool
landDropOpen effects pid gs =
  Turn.isActive gs pid
    && Foldable.all (Map.findWithDefault 0 pid (GameState.landsPlayed gs) <) (PlayerEffect.landPlaysAllowed effects pid gs)

-- CR 116.2a / 305.1: `pid` plays the land `oid`, as the face `mName` names.
-- Legality is the caller's: Parun.Engine.Action.legalActions for the special
-- action, Parun.Engine.Resolve.Effect's offerCastOnce for a play an effect
-- instructs.
--
-- `offered` is castSpellWith's flag: a play an effect instructs during a
-- resolution (CR 305.2a) is made under that effect, so it spends neither a CR
-- 601.3 permission nor a one-shot flash grant, and is asked which of them it is
-- made under by nobody.
--
-- CR 712.9: a modal double-faced card played as a land chooses a land face
-- first and enters with it up. NOT changeZoneEntering, where CR 712.11b turns a
-- put-onto-the-battlefield instruction away: playing a land is a special action.
--
-- CR 400.7i / 614.1d: a land played under the card's own permission (rather
-- than under a player permission, or under the instruction of `offered`)
-- enters as that permission's `landEnters` says -- Lightstall Inquisitor's
-- "each land played this way enters tapped" -- through installLandEntry's row.
-- A player permission's rider is `riders` below.
playLand :: Settle.Settle -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> Game.Type.Game ()
playLand settle offered pid oid mName = do
  copy <- playedAsCopy offered pid oid
  case copy of
    Nothing -> playLandAs settle offered False pid oid mName
    -- No card left to copy, which Action.legalActions does not offer.
    Just Nothing -> pure ()
    -- CR 707.2: the card is the copy as it is played, so the reads below
    -- (landFacesOf, CR 101.2's prohibitions, CR 614.12's entry) see the land.
    Just (Just pc) -> do
      State.modify' (stampedAsCopy pc oid)
      playLandAs settle offered True pid oid Nothing

-- CR 707.2: `oid` stamped as a copy of these values (Binding.setCopy).
stampedAsCopy :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampedAsCopy pc oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setCopy pc (Object.bindings o)}) oid (GameState.objects gs)}

-- CR 305.1 / 707.2: what `pid`'s play of `oid` makes it a copy of under a
-- play-as-copy permission (Dakkon Blackblade Avatar): Nothing for a play made
-- as the card itself -- under no such permission, one an effect instructs
-- (`offered`), or one declining the printed "may" (Prompt.OfferedExtra) where
-- the card is playable as itself too. Otherwise the copiable values of one of
-- playAsCopyCandidates chosen at random, and Just Nothing where none is left.
--
-- ONE permission: CR 902.7's vanguard is the only printing, and a player has
-- one vanguard.
playedAsCopy :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe (Maybe PC.ProjectedCharacteristics))
playedAsCopy offered pid oid = do
  learnPlayAsCopyCards pid
  gs <- State.get
  let effects = PlayerEffect.applying pid gs
      candidates = playAsCopyCandidates effects pid oid gs
  case (offered, PlayerEffect.playAsCopyPermissions effects pid oid gs, Game.lookupLayerOne oid gs, Game.cardOfHandMember oid gs) of
    (False, (src, permission) : _, Just obj, Just card) -> do
      let itself = not (Foldable.null (playableFaces effects pid oid obj card gs))
      taken <-
        if itself
          then
            if Foldable.null candidates
              then pure False
              else (== OptionalDecision.Exercises) <$> Game.choose (Prompt.OfferedExtra (Decide.deciderFor pid gs) pid src (PlayerEffect.Type.PlayAsCopy permission))
          else pure True
      if not taken
        then pure Nothing
        else do
          picked <- Game.drawAmong Prompt.RandomCard (fmap fst candidates)
          pure (Just (picked >>= (\x -> lookup x candidates)))
    _ -> pure Nothing

-- CR 305.1 / 707.2 / 108.1: the cards of the Oracle reference `pid` may play
-- `oid` as a copy of under its play-as-copy permission, by name, each as the
-- copiable values the copy takes (Event.outsideSnapshot): those the
-- permission's filter admits, with the played card bound at
-- Binding.playedLand, as learnPlayAsCopyCards remembered them, and of those
-- the ones a land play may be made as now, each asked as the copy it would
-- make: CR 101.2's land-play prohibitions, and landTimingOk with no face of
-- its own (CR 707.2). Empty withholds the play (Action.legalActions).
--
-- Narrowed, not drawn among all and refused: CR 734.1 reverses a play CR 101.2
-- forbids, so a retry ends where the narrowed draw does.
playAsCopyCandidates :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(CardName.CardName, PC.ProjectedCharacteristics)]
playAsCopyCandidates effects pid oid gs =
  let known predicate = Map.toList (Map.findWithDefault Map.empty predicate (Bookkeeping.referenceCards (GameState.bookkeeping gs)))
      playable pc =
        let stamped = stampedAsCopy pc oid gs
            rows = PlayerEffect.applying pid stamped
         in not (PlayerEffect.prohibitsPlayingLand rows pid oid stamped) && landTimingOk rows pid oid Nothing stamped
   in do
        predicate <- take 1 (playAsCopyFilters effects pid oid gs)
        (name, printingId) <- known predicate
        let pc = Event.outsideSnapshot pid printingId gs
        Monad.guard (playable pc)
        pure (name, pc)

-- The filter each play-as-copy permission open to `pid` admits reference
-- cards for `oid` by, Binding.playedLand's colors (CR 105.2) baked in.
playAsCopyFilters :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Filter.Type.Filter Keyword.Type.Keyword]
playAsCopyFilters effects pid oid gs =
  let colors = maybe Set.empty Filter.colors (Projection.fullView gs oid)
   in fmap (\(_, permission) -> Filter.bakeProducedColors (Map.singleton Binding.playedLand colors) (PlayAsCopy.original permission)) (PlayerEffect.playAsCopyPermissions effects pid oid gs)

-- CR 108.1: ask the interpreter, once per filter, for the reference cards a
-- play-as-copy permission could make each card in `pid`'s hand a copy of,
-- interned (Event.admittedReferenceCard) and remembered in
-- Bookkeeping.referenceCards for playAsCopyCandidates, which Action.legalActions
-- reads and cannot ask. Asked before `pid` is offered a menu
-- (Parun.Engine.Engine) and again before the play, where nothing is left to
-- ask. The reference does not change during a game.
learnPlayAsCopyCards :: PlayerId.PlayerId -> Game.Type.Game ()
learnPlayAsCopyCards pid = do
  gs <- State.get
  let effects = PlayerEffect.applying pid gs
      unasked = Set.filter (\x -> Map.notMember x (Bookkeeping.referenceCards (GameState.bookkeeping gs))) (Set.fromList (Foldable.concatMap (\oid -> playAsCopyFilters effects pid oid gs) (Game.zoneMembers Zone.Hand pid gs)))
  Foldable.for_ unasked $ \predicate -> do
    names <- Game.ask (Prompt.ReferenceCards predicate Nothing)
    found <- traverse (\name -> fmap (fmap ((,) name)) (Event.admittedReferenceCard predicate Nothing name)) (ListUtils.nubOrd names)
    State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.referenceCards = Map.insert predicate (Map.fromList (Maybe.catMaybes found)) (Bookkeeping.referenceCards (GameState.bookkeeping g))}})

-- The play itself, `asCopy` where playedAsCopy stamped the card, whose copy
-- then follows it onto the battlefield.
playLandAs :: Settle.Settle -> Bool -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> Game.Type.Game ()
playLandAs settle offered asCopy pid oid mName = do
  -- CR 406.3a, the land half of the turn turnedUpForPlay states: a land played
  -- out of face-down exile is turned face up just before it is played, so the
  -- reads below see the card rather than that rule's characteristicless object.
  State.modify' (turnedUpForPlay oid Facing.FaceUp)
  -- CR 611.2a / 601.1a: the one-shot flash grants this play spends, asked on the
  -- PRE-MOVE id while Parun.Engine.PlayerEffect.matchesObjectFrom can still read
  -- the card -- CR 400.7 gives it a new one below -- and consumed only once the
  -- land has moved, a CR 616.1 loop that cancels the move having played nothing.
  spent <- if offered then pure [] else State.gets (PlayerEffect.spentByLandPlay pid oid . asPlayed oid mName)
  -- CR 305.1 / 400.7i: the Play-verb permission this play is made under, which
  -- says the budget it spends and the riders it hands the land, asked of the
  -- pre-move board for `spent`'s reason.
  before <- State.get
  let unheld = underHeld oid Nothing before
      board = asPlayed oid mName before
      bare = PlayerEffect.landPlayOpen pid oid (asPlayed oid mName unheld)
      heldPlays = filter (verbPlaysLand . ExilePlayPermission.verb) (heldOptions pid oid before)
      -- CR 601.3: whether a play made under no player's permission is one made
      -- under a held permission that gives or spends something. The scenario
      -- a-land-under-lightstall-inquisitor-and-yawgmoths-testament-is-played-untapped
      -- proves it.
      differs = not bare && not (Foldable.null heldPlays) && Foldable.all (landUnderDiffers oid before) heldPlays
  permission <-
    if offered
      then pure Nothing
      else choosePlayPermission pid oid (PlayerEffect.landPermissionOptions (\src -> Event.permissionLinked pid src board oid) (not (Foldable.null heldPlays)) differs pid oid board)
  -- CR 601.3: and, made under the card's own permissions, which of them, where
  -- it holds several land-playing ones (verbPlaysLand) that differ, or what
  -- opens the play without them (PlayerEffect.landPlayOpen) instead; `held` is
  -- the board narrowed to it, which every read of the permission below takes.
  -- dark-depths-under-kaldring-and-kethis-is-played-untapped and
  -- a-snow-land-under-kaldring-and-crucible-of-worlds-is-played-untapped prove
  -- the choice.
  chosen <- if offered || Maybe.isJust permission then pure Nothing else chooseHeldPermission pid oid (const True) bare (const True) (landUnderDiffers oid before) (verbPlaysLand . ExilePlayPermission.verb) before
  let held = maybe before (\p -> underHeld oid p before) chosen
      riders played = foldMap (\(src, _) -> Event.permissionRiders src before played) permission
  entryRow <- if Maybe.isNothing permission && not offered then installLandEntry pid oid held else pure Nothing
  -- CR 110.2 / 305.1: the permanent enters under the player who PLAYED it, which
  -- is not the card's owner once a permission opens somebody else's hand (Sen
  -- Triplets); see #2169.
  -- CR 614.1a: a land an EntryRewrite.PayToEnter turns into the graveyard
  -- was still played, so it spends the permission as a land that arrived does.
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.refusedEntries = Just Set.empty}})
  -- CR 400.11: a stand-in for a card outside the game left no zone, so its
  -- card is brought in rather than moved (Event.playFromOutside).
  moved <-
    if Map.member oid (GameState.outsideFinds before)
      then Event.playFromOutside settle pid oid mName
      else Event.changeZoneShowing settle (Just pid) oid Zone.Battlefield mName
  -- CR 707.2: a card played as a copy is that copy on the battlefield, and
  -- stops being one as it leaves (CR 400.7). A move CR 616.1 cancelled left
  -- it in the hand, played as nothing, so it is no copy there.
  Monad.when asCopy $
    if Seq.null moved
      then State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.delete Binding.copySource (Object.bindings o)}) oid (GameState.objects g)})
      else State.modify' (\g -> Foldable.foldr (carryCopyIntoSpell before oid) g moved)
  -- CR 614.3: the row watched this one entry, so one the entry left unapplied
  -- (a CR 614.6 redirect, PayToEnter's CR 614.1a graveyard) goes with it.
  Foldable.for_ entryRow $ \ts ->
    State.modify' (Replacement.forgetRow ts)
  refused <- State.gets (maybe False (Set.member oid) . Scratch.refusedEntries . GameState.scratch)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.refusedEntries = Nothing}})
  Monad.unless (Seq.null moved && not refused) $ do
    State.modify' (PlayerEffect.consume spent)
    State.modify' (PlayerEffect.spendCastPermission pid (PlayerEffect.permissionSpent permission))
    -- CR 601.3: a land played under the card's own exile permission spends
    -- its budget, as a cast does.
    --
    -- Unprinted: a graveyard land's, kept out of card data by
    -- Parun.EffectLintSpec's "no play permission outside exile carries
    -- keywords, or a land play's or per-type budget".
    Monad.when (Maybe.isNothing permission) (spendPlayBudget pid (Maybe.fromMaybe oid (Seq.lookup 0 moved)) (Monad.guard (Game.zoneOf oid before == Just Zone.Exile) *> Monad.join chosen))
    State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.continuousEffects = Foldable.concatMap riders (filter (\x -> Set.member x (GameState.battlefield g)) (Foldable.toList moved)) <> StoredEffects.continuousEffects (GameState.stored g)}})
    -- CR 305.1 / 400.7i: the card was played, under its pre-move id and the
    -- permanent's.
    State.modify' (\g -> g {GameState.cardsPlayed = Foldable.foldr (\x -> Map.insert x pid) (GameState.cardsPlayed g) (oid <| moved)})
    -- CR 400.7i, followIntoSpell's land half: the rest of the effect that
    -- allowed this play names the permanent rather than the card, so Fires of
    -- Mount Doom's "when you play a card this way" finds it. Nothing for a
    -- play made under another permission: the scenario
    -- a-forest-exiled-by-fires-of-mount-doom-is-played-under-yawgmoths-testament
    -- proves it.
    Foldable.for_ (Seq.lookup 0 moved) $ \land ->
      State.modify' (followIntoSpell (Monad.join chosen) oid land)
    -- CR 614.1c / 508.4: what the land does as it enters (Kira Nerys,
    -- Firebrand's "enters tapped and attacking") is part of the play, so it is
    -- on the board filed below. data/scenarios's
    -- arni-metalbrow-triggers-on-a-dryad-arbor-djinn-of-wishes-plays-into-kira-nerys-attack
    -- proves it.
    Settle.entryEffects settle (== EntryRun.AsEnters)
    -- CR 305.1: the play itself, for a condition watching land plays
    -- (TriggerCondition.PlayerPlaysLand), naming the zone it was played from.
    State.modify' (Event.recordEvent (GameEvent.LandPlayed (LandPlayed.MkLandPlayed pid (Maybe.fromMaybe oid (Seq.lookup 0 moved)) (Game.castOrigin (Game.zoneOf oid before)) (exileLinkLeaving oid before) (fmap fst permission))))
  -- CR 305.2a counts the lands played this turn, so this TALLIES rather than
  -- flagging. CR 305.4: the only tally, an effect that PUTS a land onto the
  -- battlefield not being one.
  State.modify' (\g -> g {GameState.landsPlayed = Map.insertWith (+) pid 1 (GameState.landsPlayed g)})
  -- CR 603.4: the play is over, so its board is filed now rather than when the
  -- instruction allowing it finishes, which may play another land first
  -- (Brilliant Ultimatum). data/scenarios/trigger's Fastbond and Brilliant
  -- Ultimatum scenario proves it.
  State.modify' Trigger.fileBoards

-- CR 601.3: the permissions `oid` holds that a play of it by `pid` could be
-- made under, one per distinguishable outcome, oldest first. Two differing only
-- in WHICH grant's budget they spend are one where the two budgets have the
-- same plays left over the same cards. A regression fence: every budgeted
-- grant in data/cards/ covers cards its own resolution moved, so no two share
-- one (2026-12-24). Likewise two differing only in which resolution granted
-- them: one ability of one source armed the same delayed entries beside each (Havengul Lich
-- activated twice). A regression fence: every card in data/cards/ granting a
-- play beside arming a delayed ability does both in one ability (2026-12-07).
heldOptions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ExilePlayPermission.ExilePlayPermission]
heldOptions pid oid gs =
  let unstamped permission = permission {ExilePlayPermission.budget = fmap (\budget -> budget {PlayBudget.granted = Timestamp.MkTimestamp 0}) (ExilePlayPermission.budget permission), ExilePlayPermission.resolution = Nothing}
   in ListUtils.nubOrdOn unstamped (Expiry.openPermissions pid oid gs)

-- CR 601.3: the board on which `oid` holds `permission` alone, or none where a
-- play is made under the card's own ability instead, so every reader of a held
-- permission's terms reads the one a play is made under.
underHeld :: ObjectId.ObjectId -> Maybe ExilePlayPermission.ExilePlayPermission -> GameState.GameState -> GameState.GameState
underHeld oid permission gs = gs {GameState.objects = Map.adjust (\o -> o {Object.playPermissions = Maybe.maybeToList permission}) oid (GameState.objects gs)}

-- CR 601.3: one board per heldOptions entry, underHeld, then the board holding
-- none, each beside True; the board itself, beside False, where `pid` may use
-- none. The scenario
-- khan-vengeful-heart-exiled-by-elite-spellbinder-is-cast-for-its-own-mana-cost
-- proves the board holding none.
heldBoards :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(Bool, GameState.GameState)]
heldBoards pid oid gs = case heldOptions pid oid gs of
  [] -> [(False, gs)]
  options -> fmap (\permission -> (True, underHeld oid permission gs)) (fmap Just options <> [Nothing])

-- CR 601.3 / 305.1: which heldOptions entry a play of `oid` by `pid` is made
-- under, among those `admits` and on whose narrowed board `playable` holds,
-- asked through Game.chooseAmong. Nothing where `pid` may use none.
--
-- Just Nothing is a play made under no held permission, `able` saying one is
-- legal. Offered where no entry can be used, and otherwise where `apart` says
-- of the entries that nothing asked later (castWays) tells that play from
-- theirs -- the card's own ability (Kethis, the Hidden Hand's "you may play
-- this card from your graveyard") -- and every entry `differs` from it: an
-- entry that does not is that same play.
-- kaldring-the-rimestaff-under-kethis-casts-jorn-untapped proves it, and
-- lava-spike-under-mavinda-is-cast-under-yawgmoths-will-for-its-mana-cost the
-- play no entry can make.
chooseHeldPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> (GameState.GameState -> Bool) -> Bool -> ([ExilePlayPermission.ExilePlayPermission] -> Bool) -> (ExilePlayPermission.ExilePlayPermission -> Bool) -> (ExilePlayPermission.ExilePlayPermission -> Bool) -> GameState.GameState -> Game.Type.Game (Maybe (Maybe ExilePlayPermission.ExilePlayPermission))
chooseHeldPermission pid oid playable able apart differs admits gs =
  let holds = heldOptions pid oid gs
      options = filter (\permission -> admits permission && playable (underHeld oid (Just permission) gs)) holds
      unheld = not (Foldable.null holds) && (Foldable.null options || (Foldable.all differs options && apart options)) && able
   in Game.chooseAmong
        (\decider asked -> Prompt.ChooseHeldPermission decider asked oid)
        pid
        ( ( do
              Monad.guard unheld
              [Nothing]
          )
            <> fmap Just options
        )

-- CR 601.3: whether a cast made under `permission` differs from one made under
-- the card's own ability: an entry rider (CR 400.7h), keywords (CR 613.1f), a
-- cost (CR 118.9, 601.2f), a spending rider (CR 118.14), a budget spent or the
-- rest of its effect finding the spell (followsPlay).
castUnderDiffers :: ObjectId.ObjectId -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
castUnderDiffers oid gs permission =
  ExilePlayPermission.spellEnters permission == TapState.Tapped
    || not (Foldable.null (ExilePlayPermission.keywords permission))
    || Maybe.isJust (ExilePlayPermission.alternativeCost permission)
    || ExilePlayPermission.increase permission > 0
    || ExilePlayPermission.spending permission /= ManaSpending.AsProduced
    || Maybe.isJust (ExilePlayPermission.budget permission)
    || followsPlay oid gs permission

-- CR 601.3: whether a land played under `permission` differs from one played
-- under the card's own ability: an entry rider (CR 400.7i), a budget spent or
-- the rest of its effect finding the land (followsPlay).
landUnderDiffers :: ObjectId.ObjectId -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
landUnderDiffers oid gs permission =
  ExilePlayPermission.landEnters permission == TapState.Tapped
    || Maybe.isJust (ExilePlayPermission.budget permission)
    || followsPlay oid gs permission

-- CR 400.7h / 400.7i: does the rest of the effect that granted `permission`
-- find what a play of the card `oid` under it becomes -- Fires of Mount Doom's
-- "when you play a card this way"? followIntoSpell's own answer, to any other
-- id. The scenario
-- squee-the-immortal-exiled-by-fires-of-mount-doom-is-cast-under-its-own-permission
-- proves it.
followsPlay :: ObjectId.ObjectId -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
followsPlay oid gs permission =
  let other = ObjectId.MkObjectId (ObjectId.unwrap oid + 1)
   in GameState.stored (followIntoSpell (Just permission) oid other gs) /= GameState.stored gs

-- CR 601.3: one play spent from the budget a played card's held permission
-- shares with the other cards its grant covered (Parun.Types.PlayBudget), and
-- every one of their permissions closed once none is left. Only a permission
-- holding that same grant's budget is touched, so another grant's permission
-- on the same card stands.
-- Nothing for a permission with no budget.
--
-- A per-type budget spends the card type `played` (the object played, by
-- `pid`) is cast as: the one it has left, or, where it has several (an
-- artifact creature under Aminatou's Augury), the one `pid` chooses, per the
-- card's 2018-07-13 ruling.
spendPlayBudget :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe ExilePlayPermission.ExilePlayPermission -> Game.Type.Game ()
spendPlayBudget pid played permission = Foldable.for_ (permission >>= ExilePlayPermission.budget) $ \budget -> do
  types <- State.gets (PC.cardTypes . Projection.project played)
  left <- case PlayBudget.remaining budget of
    PlayAllowance.Plays n -> pure (if n <= 1 then Nothing else Just (PlayAllowance.Plays (n - 1)))
    PlayAllowance.EachCardTypeBut spent -> do
      spending <- Game.chooseAmong (\decider asked -> Prompt.ChooseCardType decider asked played) pid (Set.toList (Set.difference types spent))
      let after = maybe spent (\x -> Set.insert x spent) spending
      pure (if after == Set.fromList [minBound .. maxBound] then Nothing else Just (PlayAllowance.EachCardTypeBut after))
  let spend held
        | fmap PlayBudget.granted (ExilePlayPermission.budget held) /= Just (PlayBudget.granted budget) = Just held
        | otherwise = fmap (\remaining -> held {ExilePlayPermission.budget = Just budget {PlayBudget.remaining = remaining}}) left
      adjust o = o {Object.playPermissions = Maybe.mapMaybe spend (Object.playPermissions o)}
  State.modify' (\gs -> gs {GameState.objects = Foldable.foldr (Map.adjust adjust) (GameState.objects gs) (Set.toList (PlayBudget.covers budget))})

-- CR 400.7i / 614.1d: a land `pid` plays out of exile or a graveyard under
-- the card's own permission enters as ExilePlayPermission.landEnters says, as
-- a replacement effect: one floating EntryR row naming the land
-- (Parun.Engine.Replacement.replacementRow), which the move's
-- CarryOver.Played follows onto the permanent, so it competes under CR 616.1
-- with an "enter untapped" row (Spelunking's ruling, 2023-11-10).
-- Installed for this play alone, not bound to the card, so the card put onto
-- the battlefield by anything else enters untapped, as #2398 settled. Its
-- timestamp, for playLand to drop the row after the move; Nothing where no row
-- is owed: a land anywhere else, one that permission does not let `pid` play,
-- or one it lets enter untapped.
--
-- The row's "you" is the permission's source's controller (CR 109.5), the
-- player whose ability it is; CR 616.1's chooser is the land's controller
-- either way. data/scenarios/cast-permission's Spelunking scenarios prove the
-- choice both ways, and
-- kaldring-the-rimestaff-plays-a-snow-land-from-the-graveyard-that-enters-tapped
-- the graveyard.
installLandEntry :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Game.Type.Game (Maybe Timestamp.Timestamp)
installLandEntry pid oid gs = case Game.lookupObject oid gs of
  Just obj
    | Foldable.elem (Object.zone obj) [Zone.Exile, Zone.Graveyard],
      permission : _ <- filter (verbPlaysLand . ExilePlayPermission.verb) (Expiry.openPermissions pid oid gs),
      ExilePlayPermission.landEnters permission == TapState.Tapped -> do
        let src = ExilePlayPermission.source permission
        live <- State.get
        let (ts, stamped) = Replacement.replacementRow src (Maybe.fromMaybe pid (Projection.controllerOf src live)) Binding.playedLand oid (Replacement.entryRewriting Binding.playedLand (EntryRewrite.EntersTapState TapState.Tapped)) live
        State.put stamped
        pure (Just ts)
  _ -> pure Nothing

-- CR 400.7h / 614.1d: a spell `pid` casts under the card's own permission
-- (`permission`, Nothing for one made under none) becomes a permanent that
-- enters as ExilePlayPermission.spellEnters says -- Kaldring, the Rimestaff's
-- "if you do, it enters tapped" -- through one floating EntryR row naming the
-- spell, which Parun.Engine.Event.Carry.reenter follows onto the permanent.
-- installLandEntry's "you", and installPermissionEntry's uses and expiry.
-- kaldring-the-rimestaff-casts-a-snow-creature-from-the-graveyard-that-enters-tapped
-- proves it.
installSpellEntry :: PlayerId.PlayerId -> Maybe ExilePlayPermission.ExilePlayPermission -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installSpellEntry pid permission spell gs = case permission of
  Just held
    | ExilePlayPermission.spellEnters held == TapState.Tapped ->
        let src = ExilePlayPermission.source held
         in snd (Replacement.replacementRow src (Maybe.fromMaybe pid (Projection.controllerOf src gs)) Binding.castSpell spell (Replacement.entryRewriting Binding.castSpell (EntryRewrite.EntersTapState TapState.Tapped)) gs)
  _ -> gs

-- CR 601.3: PlayerEffect.castPermissionOptions for a cast of `oid` out of
-- `origin`, open without a grant where the card carries a permission of its own
-- (exileOpen in exile; Object.playPermissions or
-- PlayerEffect.mayPlayFromOwnGraveyard in a graveyard). For a timed cast
-- alone: castSpellWith's `permissions` gives an untimed one no way.
--
-- The scenario
-- locke-treasure-hunter-s-one-spell-is-spent-by-a-knight-not-cast-under-haakon
-- proves the graveyard arm.
--
-- `castFor` is the keyword the candidate's cost came from: a permission of the
-- card's naming that keyword's family (Tenacious Underdog's "using its blitz
-- ability") opens the zone for that cost alone (ownGraveyardWays).
--
-- CR 702.185a: warp's cost names the hand, so out of a graveyard only such a
-- permission is a way to pay it, and nothing is asked. The scenario
-- timeline-culler-warped-from-the-graveyard-leaves-locke-treasure-hunter-s-one-spell
-- proves it.
castWays :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CastOrigin.CastOrigin -> Face.Face Card.Type.Card -> GameState.GameState -> Maybe Keyword.Type.Keyword -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
castWays linked pid oid origin face gs castFor =
  let family = castFor >>= Keyword.familyOf
      ownOpen = case origin of
        -- CR 702.143a / 118.9a: a foretold card's own permission is to cast it
        -- for its foretell cost, and for no other cost
        -- (Cost.candidateCostsGiven's foretold arm). CR 702.170d's still opens
        -- to every cost: no grant in data/cards/ that a way tells apart from
        -- it (a budget, a rider, a cost) reaches a plotted card.
        CastOrigin.FromZone Zone.Exile -> exileOpen (family == Just KeywordFamily.Foretell) pid oid face gs
        CastOrigin.FromZone Zone.Graveyard -> permitsCastUnderPermission pid oid face gs || PlayerEffect.mayPlayFromOwnGraveyard Map.empty PermissionVerb.Cast pid oid gs
        _ -> False
      -- CR 118.8: a cast an effect offers never asks, that offer being the
      -- permission it is made under (StickerSpec's "a stickered card offered
      -- by Chandra, Acolyte of Flame"). Only one in the caster's graveyard, the
      -- permission's "your graveyard", Shaman's Trance's CR 609.4a widening
      -- included: the scenarios glimpse-the-cosmos-cast-under-trance-* cast
      -- one out of another player's graveyard.
      own = if origin == CastOrigin.FromZone Zone.Graveyard && PlayerEffect.inGraveyardAsYours pid oid gs then ownGraveyardWays pid oid face gs family else []
      -- CR 601.3: whether a cast under the permission the card holds differs
      -- from one under another (castUnderDiffers). Not for one stating an
      -- alternative cost, which no other permission lends (CR 118.9b), so the
      -- free cast is made under it unasked: the scenario
      -- idol-of-endurance-beside-yawgmoths-testament-spends-its-one-free-spell.
      differs = case Expiry.openPermissions pid oid gs of
        permission : _ -> castUnderDiffers oid gs permission && Maybe.isNothing (ExilePlayPermission.alternativeCost permission)
        [] -> False
   in if origin == CastOrigin.FromZone Zone.Graveyard && family == Just KeywordFamily.Warp
        then fmap (\(source, grant) -> fmap (\sid -> (sid, grant)) source) own
        else PlayerEffect.castPermissionOptions (Cost.castChoice pid oid gs) linked ownOpen differs own pid origin oid gs

-- CR 118.8 / 118.9 / 601.3: each graveyard permission the card carries for
-- itself, its condition asked of `pid` (CR 109.5), that names the `family` cast
-- for (Sabin, Master Monk), or names none and states an additional cost, an
-- alternative cost, entry counters or an exile rider (Cost.addsToItsCast), as
-- the unlimited CastFrom row a way is: the choice among ways is what lets a cast
-- under another permission skip that cost and those counters, and one under
-- this permission leave another's budget unspent.
ownGraveyardWays :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Maybe KeywordFamily.KeywordFamily -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)]
ownGraveyardWays pid oid face gs family =
  do
    permission@(CastingPermission.CastFrom own) <- Cost.permissionsOf pid (Projection.project oid gs) oid face gs
    Monad.guard (ZonePermission.from own == Zone.Graveyard)
    Monad.guard (maybe (Cost.addsToItsCast permission) (\named -> family == Just named) (ZonePermission.using own))
    pure
      ( Just oid,
        CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You)),
            CastFromZone.matching = Filter.Type.And [],
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = ZonePermission.additionalCosts own,
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = ZonePermission.alternativeCost own,
            CastFromZone.entersWith = ZonePermission.entersWith own,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = ZonePermission.exiledInstead own,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False
          }
      )

-- CR 601.3 / 702.138a: what a cast for the cost of `castFor` is made under, the
-- one answer the gate and castProposed read. Nothing where the keyword's own
-- sentence is the permission and the cost at once (escape, flashback, disturb),
-- or the permission beside another cost (CastAs.permittedBy):
-- no way is chosen and none of a way's costs is paid. Otherwise castWays.
candidateWays :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Zone.Zone -> Face.Face Card.Type.Card -> GameState.GameState -> CastAs.CastAs -> Maybe [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
candidateWays linked pid oid zone face gs castAs =
  let cardTypes = PC.cardTypes (Projection.copiableCharacteristics oid gs)
      -- Keyword.permissionsFor answers [] for disturb, whose permission reaches
      -- only the back face (permitsDisturb).
      ownSentence keyword = not (Foldable.null (Keyword.permissionsFor cardTypes keyword)) || Keyword.familyOf keyword == Just KeywordFamily.Disturb
      castFor = CastAs.keyword castAs
   in if Maybe.isJust (CastAs.permittedBy castAs) || Foldable.any ownSentence castFor
        then Nothing
        -- CR 601.3e / 719.3a: the permissions naming the spell this
        -- candidate makes, read off the board its choice produces.
        else Just (castWays linked pid oid (Game.castOrigin zone) face (proposedFor pid oid castAs gs) castFor)

-- CR 601.3 / 702.103d: `candidates` less any no way admits on its own board, where
-- another's way does: with only Muldrotha's creature permission left, Nyxborn
-- Rollicker's printed cost and not its bestow cost. A list with no way at all is
-- left alone, its cast being allowed by something no way names (CR 903.8).
--
-- For a timed cast alone: one an effect offers and a search cast are admitted
-- by no way (castSpellWith's `permissions`).
candidatesWithWays :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> [CandidateCost.CandidateCost] -> [CandidateCost.CandidateCost]
candidatesWithWays pid oid name proposed candidates = case proposedFace oid name proposed of
  Nothing -> candidates
  Just face ->
    let hasWay candidate =
          let castAs = CandidateCost.castAs candidate
           in maybe True (not . Foldable.null) (candidateWays (const False) pid oid (Game.zoneOf oid proposed) face (proposedFor pid oid castAs proposed) castAs)
     in if Foldable.any hasWay candidates then filter hasWay candidates else candidates

-- CR 118.8 / 601.2f / 118.14 / 118.9: each way a cast could be made under,
-- beside the additional costs, the reductions, the spending and the
-- alternative cost it would bring; one empty row, under no permission, where
-- there is none to choose among.
wayCosts :: Maybe [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)] -> [(Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone), ([CostComponent.CostComponent Keyword.Type.Keyword], [AppliedReduction.AppliedReduction], ManaSpending.ManaSpending, Maybe PermissionCost.PermissionCost))]
wayCosts ways = case Maybe.fromMaybe [] ways of
  [] -> [(Nothing, ([], [], ManaSpending.AsProduced, Nothing))]
  options -> fmap (\way -> (way, (PlayerEffect.permissionCosts way, PlayerEffect.permissionReductions way, PlayerEffect.permissionSpending way, PlayerEffect.permissionAlternative way))) options

-- CR 118.9 / 118.9a / 118.9d: what `candidate` costs under a way offering
-- `alternative`. Its own cost where the way offers none. Otherwise
-- Cost.overPrinted's: Eaten Alive's {3}{B}, a waterbend {X}, a flash
-- permission's {2} kept. Nothing, the way being unusable for it, where
-- Cost.overPrinted refuses the candidate, or where `allowed` refuses the
-- spell that cost makes (CR 601.2e): its X
-- fixed at 0 by CR 107.3b is below Mind Grind's floor or leaves Mind Spring
-- even under Void Winnower. Zaffai and the Tempests' scenarios prove the
-- latter, "warped-space-adds-no-second-alternative-cost-to-a-valgavoth-cast"
-- the grant.
underAlternative :: (CandidateCost.CandidateCost -> Bool) -> Face.Face card -> Maybe PermissionCost.PermissionCost -> CandidateCost.CandidateCost -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
underAlternative allowed face alternative candidate =
  let cost = CandidateCost.cost candidate
   in case alternative of
        Nothing -> Just cost
        Just paid -> do
          laid <- Cost.overPrinted paid face candidate
          Monad.guard (allowed candidate {CandidateCost.cost = laid})
          pure laid

-- wayCosts at the gate, asked of the board castSpellWith asks: no spell's rider
-- weighed, since the gate prices a cast and such a rider is no price.
permissionCostChoices :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> CastAs.CastAs -> [(Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone), ([CostComponent.CostComponent Keyword.Type.Keyword], [AppliedReduction.AppliedReduction], ManaSpending.ManaSpending, Maybe PermissionCost.PermissionCost))]
permissionCostChoices pid oid face gs = wayCosts . candidateWays (const False) pid oid (Game.zoneOf oid gs) face gs

-- CR 601.2f: `cost` with a permission's additional costs added to it.
withPermissionCosts :: [CostComponent.CostComponent Keyword.Type.Keyword] -> Cost.Type.Cost Keyword.Type.Keyword -> Cost.Type.Cost Keyword.Type.Keyword
withPermissionCosts extra cost = cost {Cost.Type.components = Cost.Type.components cost <> extra}

-- CR 601.3 / 305.1: which of `options` (PlayerEffect.castPermissionOptions,
-- PlayerEffect.landPermissionOptions) the play of `oid` is made under, asked
-- through Game.chooseAmong: two already differ in what the play spends or
-- is given, and a play is always made under something.
choosePlayPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)] -> Game.Type.Game (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone))
choosePlayPermission pid oid options =
  Monad.join <$> Game.chooseAmong (\decider asked -> Prompt.ChoosePlayPermission decider asked oid) pid options

-- CR 400.7h: "if an effect allows a nonland card to be cast, other parts of that
-- effect can find the new object that card becomes after it moves to the stack as
-- a result of being cast this way". `old` is the card as it lay in exile and `new`
-- is the CR 400.7 incarnation on the stack, so every reference the granting effect
-- captured is moved from one to the other. Dire Fleet Daredevil's "if that spell
-- would be put into a graveyard, exile it instead" is what needs it: the ability
-- installed the redirect while the spell it names did not yet exist. CR 400.7i
-- says the same of a land card played, and `playLand` calls this with the
-- permanent as `new`.
--
-- Scoped to rule 400.7h's "that effect": a row some other object installed
-- keeps naming the card, and correctly, since no rule lets it follow. A delayed
-- entry follows only where the resolution that armed it
-- (SourceChoices.resolution) granted the permission too, so of Havengul Lich's
-- two activations on one card only the one the cast used finds the spell; the
-- scenario havengul-lich-activated-twice-on-one-card-gains-the-abilities-once
-- proves it. A floating replacement row records no resolution and follows by
-- source alone, so one source's two grants on one card move both rows; the
-- rows are alike there (Dire Fleet Daredevil's trigger copied), which makes it
-- unobservable. Nothing for a cast the rules themselves allowed (CR 601.3's
-- first clause), where there is no granting effect to have named anything, and
-- for CR 608.2g's offer, which binds the spell through Parun.Types.OfferCast's
-- `slot` instead.
--
-- Both captured environments the granting effect can leave behind are
-- rewritten: the floating replacement store's, and a delayed triggered
-- ability's (CR 603.7c), The Ruinous Powers' "when you cast a spell this way,
-- its owner loses life equal to its mana value". Proved by the scenario
-- cr-400-7h-a-delayed-trigger-armed-beside-the-grant-follows-the-spell.
followIntoSpell :: Maybe ExilePlayPermission.ExilePlayPermission -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
followIntoSpell permission old new gs = case permission of
  Nothing -> gs
  Just granted ->
    let grantedBy = (== ExilePlayPermission.source granted)
        follow row
          | grantedBy (ActiveReplacement.source row) = Event.renameSlots old new row
          | otherwise = row
        followDelayed entry
          | grantedBy (DelayedTrigger.source entry) && SourceChoices.resolution (DelayedTrigger.choices entry) == ExilePlayPermission.resolution granted =
              entry {DelayedTrigger.bindings = fmap (Binding.renameObject old new) (DelayedTrigger.bindings entry)}
          | otherwise = entry
     in gs
          { GameState.stored = (GameState.stored gs) {StoredEffects.replacements = fmap follow (StoredEffects.replacements (GameState.stored gs)), StoredEffects.delayedTriggers = fmap followDelayed (StoredEffects.delayedTriggers (GameState.stored gs))}
          }

-- Bombardment's ruling of 2019-11-12: a card that is a Missile stops being one
-- as it "changes zones other than by being cast as a Missile". So a resolved
-- copy effect's fixed set (CR 611.2c) trades the card `old` for the spell `new`
-- it becomes on the stack (CR 400.7), and the spell is announced, priced and
-- resolved as the copy (CR 601.2a, 707.2). Its next move mints an id the set
-- does not hold, so the spell leaving the stack leaves the copy behind. Proved
-- by the scenario
-- bombardment-makes-a-card-in-hand-a-missile-that-stays-one-as-it-is-cast.
followCopyIntoSpell :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
followCopyIntoSpell old new gs =
  let follow row = case ActiveCopy.covers row of
        CopyCoverage.These covered
          | Set.member old covered -> row {ActiveCopy.covers = CopyCoverage.These (Set.insert new (Set.delete old covered))}
        _ -> row
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = fmap follow (StoredEffects.copyEffects (GameState.stored gs))}}

-- followCopyIntoSpell's ruling for a copy effect stating no duration: the
-- stamp the card `old` carried in `before` (Binding.copyStamps) is stamped on
-- the spell `new`, which Object.newIncarnation minted bare. The scenario "CR
-- 707.2 a graveyard card that is a copy is priced at the copy's mana cost"
-- proves it: the spell targets and resolves as the copy.
carryCopyIntoSpell :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
carryCopyIntoSpell before old new gs = case Game.lookupObject old before of
  Nothing -> gs
  Just card ->
    let stamps = Binding.copyStamps (Object.bindings card)
     in gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.union stamps (Object.bindings o)}) new (GameState.objects gs)}

-- CR 603.7g: the delayed triggered ability a static ability creates as its
-- player takes the action it allows -- Spider Climb's "the controller of the
-- permanent it becomes sacrifices it at the beginning of the next cleanup
-- step", created as the cast completes, so a countered spell's still triggers.
-- The source is the spell and the controller its caster. Keyword.becameSlot
-- names the spell until Parun.Engine.Stack.armBecame renames it to the
-- permanent it becomes, and names nothing if it becomes none.
armCastUnder :: PlayerId.PlayerId -> ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> GameState.GameState
armCastUnder caster sid name gs = case Projection.declaredDelayedAbility sid name gs of
  Nothing -> gs
  Just ability -> Event.armDelayed DelayedKind.Ordinary ability (Projection.delayedSnapshotOf sid gs) sid (Game.acquisitionOf sid gs) Nothing caster (Map.singleton Keyword.becameSlot (Binding.toObject sid)) (Just TurnWindow.AnyTurn) Nothing gs

-- CR 611.2a / 611.2c: Savage Summoning's "the next creature spell you cast
-- this turn ... That spell can't be countered. That creature enters with an
-- additional +1/+1 counter on it." One resolution installs three rows: the flash grant,
-- whose Duration.UntilUsed names the slot, and two that read the slot through
-- Filter.IsBound. The cast that spends the grant (`spent`, consumed beside this)
-- binds `spell` into every row the grant's source installed that has not
-- bound the slot yet, so two Summonings each bind their own rows to the same
-- spell (its ruling) and a row already bound keeps its spell. The replacement
-- row then follows the spell onto the permanent it becomes
-- (Parun.Engine.Event.Carry.reenter). data/scenarios/cast-permission's Savage
-- Summoning scenarios prove both riders.
-- Theorist's Proxy spends PlayerEffect.SpellsYouCast instead, a marker with no
-- effect of its own; its cast-permission scenario proves the binding.
--
-- The cast road only: a land play spends a grant (spentByLandPlay) but is no
-- spell for "that spell" to name.
bindUser :: [ActivePlayerEffect.ActivePlayerEffect] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindUser spent spell gs =
  let binds = do
        row <- spent
        Expiry.WhenUsed (Just slot) <- [ActivePlayerEffect.expiry row]
        pure (ActivePlayerEffect.source row, slot)
      bindIn named source slots = Foldable.foldr (\(from, slot) -> if from == source then Map.insertWith (\_ old -> old) slot (Set.singleton named) else id) slots binds
      bindPlayer row = row {ActivePlayerEffect.slots = bindIn spell (ActivePlayerEffect.source row) (ActivePlayerEffect.slots row)}
      bindReplacement row = row {ActiveReplacement.slots = bindIn (Recipient.ToObject spell) (ActiveReplacement.source row) (ActiveReplacement.slots row)}
   in if Foldable.null binds
        then gs
        else
          gs
            { GameState.stored = (GameState.stored gs) {StoredEffects.playerEffects = fmap bindPlayer (StoredEffects.playerEffects (GameState.stored gs)), StoredEffects.replacements = fmap bindReplacement (StoredEffects.replacements (GameState.stored gs))}
            }

-- CR 614.1d / 400.7h: "If you cast a spell this way, that creature enters with
-- a finality counter on it" (Leonardo, Sewer Samurai) and "that artifact enters
-- tapped" (Edgar, Master Machinist), the entry riders of the permission the cast
-- of `spell` was made under: one floating EntryR row naming the spell per rider,
-- which Parun.Engine.Event.Carry.reenter follows onto the permanent it becomes.
-- Nothing for a cast made under no permission or one stating none.
--
-- STORED as the spell is cast, as Parun.Engine.Event.Leave.permissionRiders'
-- rows are, so the rider outlives its source:
-- docs/decisions/does-a-permissions-entry-rider-outlive-its-source.md.
-- Scenarios under data/scenarios/cast-permission prove it on Leonardo and on
-- Mikey & Don, Party Planners.
--
-- CR 614.3's `uses` is Once and its expiry is Never, armCastFromGraveyard's
-- reason: a spell resolves once, and the rider states no duration.
installPermissionEntry :: PlayerId.PlayerId -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installPermissionEntry caster permission spell gs = case permission of
  Nothing -> gs
  Just (src, grant) ->
    let install g rewrite = snd (Replacement.replacementRow src caster Binding.castSpell spell (Replacement.entryRewriting Binding.castSpell rewrite) g)
        rewrites =
          fmap EntryRewrite.WithCounters (Maybe.maybeToList (CastFromZone.entersWith grant))
            <> fmap EntryRewrite.EntersTapState (filter (== TapState.Tapped) [CastFromZone.spellEnters grant])
     in Foldable.foldl' install gs rewrites

-- CR 614.1d / 601.2i: "If you do, that creature enters with that many
-- additional +1/+1 counters on it" (Chorus of the Conclave), the payoff of each
-- optional addition the cast of `spell` paid: one floating EntryR row naming
-- the spell per addition, installPermissionEntry's road, its amounts fixed now
-- off the counts announced on the spell (CR 601.2b). Fixed rather than read at
-- entry, because the row follows the spell onto the permanent (CR 400.7), which
-- carries none of the spell's bindings. A kind fixed at none is dropped, and a
-- payoff left with no kind installs no row. Created as the cost is paid, so the
-- addition's source leaving the battlefield after the cast takes nothing back
-- (docs/decisions/whether-chorus-of-the-conclaves-counters-need-chorus-as-the-creature-enters.md).
-- The scenarios chorus-of-the-conclave-* prove it.
installAdditionEntries :: PlayerId.PlayerId -> [WithCounters.WithCounters] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installAdditionEntries caster payoffs spell gs0 =
  let fixed (WithCounters.MkWithCounters counters) =
        WithCounters.MkWithCounters (Map.filter (/= Quantity.Literal 0) (fmap (Quantity.Literal . toInteger . Cost.xValue Nothing caster spell gs0) counters))
      install gs payoff
        | Map.null (WithCounters.counters payoff) = gs
        | otherwise = snd (Replacement.replacementRow spell caster Binding.castSpell spell (Replacement.entryRewriting Binding.castSpell (EntryRewrite.WithCounters payoff)) gs)
   in Foldable.foldl' install gs0 (fmap fixed payoffs)

-- CR 614.1a / 608.2n / 701.6a: "If a spell cast this way would be put into a
-- graveyard, exile it instead" (The Great Work; Glimpse the Cosmos's own,
-- through ownGraveyardWays), the exile rider of the
-- permission the cast of `spell` was made under: one floating ZoneChangeR row
-- naming the spell by slot, its owner in the rider's relation to the caster
-- (CR 400.3: "your graveyard" passes over another player's card), stored as the
-- spell is cast for
-- installPermissionEntry's reason. Event.reenter re-keys no such row, so a
-- spell that becomes a permanent leaves it behind (CR 400.7). Nothing for a
-- cast made under no permission or one stating none.
-- the-great-work-makes-treasures-then-exiles-each-spell-cast-from-any-graveyard-this-way-and
-- proves it on a spell that resolves, one countered and one cast from hand;
-- maestros-ascendancy-leaves-an-opponent-s-card-cast-under-trance-in-its-graveyard
-- and glimpse-the-cosmos-cast-under-trance-asks-whether-its-caster-controls-a-giant
-- prove the relation.
installPermissionExile :: PlayerId.PlayerId -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installPermissionExile caster permission spell gs = case permission of
  Just (src, grant)
    | Just relation <- CastFromZone.exiledInstead grant ->
        let leaving =
              ZoneChangePattern.MkZoneChangePattern
                { ZoneChangePattern.whenDestination = Just Zone.Graveyard,
                  ZoneChangePattern.whoseObject = ControllerRelation.Related relation,
                  ZoneChangePattern.whatObject = Filter.Type.IsBound Binding.castSpell,
                  ZoneChangePattern.whenDiscarded = Nothing,
                  ZoneChangePattern.causedBy = Nothing,
                  ZoneChangePattern.duringResolution = False
                }
            exile = ZoneChangeR.MkZoneChangeR leaving Zone.Exile False False LibraryPosition.defaultValue False Nothing Seq.empty
         in snd (Replacement.replacementRow src caster Binding.castSpell spell (ReplacementEffect.ZoneChangeR exile) gs)
  _ -> gs

-- CR 205.1b / 400.7a: "If you do, it ... is a Vampire in addition to its other
-- types" (The Tomb of Aclazotz), the creature types the permission the cast of
-- `spell` was made under adds: one stored effect per type naming the spell,
-- which Parun.Engine.Event.Carry.carryOver re-keys onto the permanent it becomes, so
-- it is one on the stack too (the card's ruling). Nothing for a cast made under
-- no permission or one stating none. Its expiry is Never: the rider states no
-- duration. The scenarios under data/scenarios/cast-permission naming The Tomb
-- of Aclazotz prove it.
installPermissionTypes :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installPermissionTypes permission spell gs =
  let install src g subtype =
        let (ts, g1) = Game.freshTimestamp g
            effect =
              ContinuousEffect.MkContinuousEffect
                { ContinuousEffect.source = src,
                  ContinuousEffect.timestamp = ts,
                  ContinuousEffect.expiry = Expiry.Never,
                  ContinuousEffect.modification = Modification.CreatureSubtype ChangeMode.InAddition subtype,
                  ContinuousEffect.textBoxes = Nothing,
                  ContinuousEffect.affected = Affected.TheseObjects (Set.singleton spell)
                }
         in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = effect : StoredEffects.continuousEffects (GameState.stored g1)}}
   in case permission of
        Just (src, grant) -> Foldable.foldl' (install src) gs (Set.toAscList (CastFromZone.creatureTypes grant))
        Nothing -> gs

-- CR 601.2a / 106.6: the pooled units baked with this card as their source's
-- last exiled card (Parun.Types.ManaUnit.sourceLastExiled) now name the spell the
-- card became. Ice Cauldron's "spend this mana only to cast the last card exiled
-- with this artifact" is about this very cast, while CR 400.7 has already made
-- the card a new object by CR 601.2h's payment. Every other unit is untouched.
followIntoPools :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
followIntoPools old new gs =
  let follow unit
        | ManaUnit.sourceLastExiled unit == Just old = unit {ManaUnit.sourceLastExiled = Just new}
        | otherwise = unit
   in gs {GameState.manaPool = fmap (Mana.Type.MkMana . fmap follow . Mana.Type.unwrap) (GameState.manaPool gs)}

-- CR 601.2c's own scope ("only if an alternative or additional cost ... was
-- chosen"), with 702.33g, 702.113b, 702.166d, 702.174m and 702.194c its
-- instances: a Quantity naming a CAST-ANNOUNCEMENT fact rather than a board or
-- resolution one -- Quantity.TimesPaid (which optional additional costs CR
-- 601.2b's announcement declared, and how many times), Quantity.CastUsing (which
-- ALTERNATIVE cost candidate it settled on -- awaken, cleave, overload and the
-- other CR 601.2b candidates), and Quantity.Literal, the threshold side of
-- every such comparison. Nothing else qualifies, on purpose: CR 601.2c narrows
-- targets for exactly these two readings, so a clash's coin flip, a random flip, or a comparison against CR 601.2b's own X (not yet
-- announced when trimModeTargetSlotsBy runs, see below) must NOT be treated as
-- already decided here -- ClashSpec's, CoinSpec's and TargetSpec's joint-X
-- group are what this line fixes over the first cut, which read every
-- Condition and wrongly collapsed all three to False. Parun.CastSpec's Jilt
-- (kicker) and Valley Rally (gift) cases prove the TimesPaid arm.
isCastAnnouncementQuantity :: Quantity.Quantity -> Bool
isCastAnnouncementQuantity q = case q of
  Quantity.Literal _ -> True
  Quantity.TimesPaid _ -> True
  Quantity.CastUsing _ -> True
  _ -> False

-- The Condition built ENTIRELY from such quantities -- Any/All fold the same way
-- Condition.holds itself does, so a mixed clause is not mistaken for a safe one.
-- A phase window is not one: CR 601.2c lets a spell go without a target only for
-- a cost or mode chosen for it, so Return to Dust "can always target a second
-- artifact or enchantment" (ruling, 2021-03-19), proved by its scenarios under
-- data/scenarios/. The window's own arm is a regression fence: that card's
-- condition also asks whether it was cast, which is not such a quantity.
isCastAnnouncementCondition :: Condition.Type.Condition -> Bool
isCastAnnouncementCondition condition = case condition of
  Condition.Type.Compares c -> isCastAnnouncementQuantity (Compares.measured c) && isCastAnnouncementQuantity (Compares.threshold c)
  Condition.Type.Any conditions -> Foldable.all isCastAnnouncementCondition conditions
  Condition.Type.All conditions -> Foldable.all isCastAnnouncementCondition conditions
  Condition.Type.During _ -> False
  Condition.Type.IsNumber _ measured -> isCastAnnouncementQuantity measured

-- CR 702.33g/702.113b: does a clause's printed "if" hold ALREADY, at CR
-- 601.2c's step -- the same question Resolve.gateHolds asks a clause when it is
-- REACHED, narrowed to what is answerable this early and to what rule 702.33g's
-- family actually covers (isCastAnnouncementCondition above). The additional and
-- alternative cost announcements (Cost.stampPaidCosts, stampCastUsing) are settled above
-- this step, so a Quantity.TimesPaid or Quantity.CastUsing condition reads the
-- real decision. Anything else -- a board read, a resolution-time random result,
-- CR 601.2b's own X (announced only AFTER this step) -- is treated as APPLYING,
-- the same as an unconditioned clause: this function only ever NARROWS the old
-- "every declared slot" answer, never widens what a clause needs beyond it, so a
-- condition it cannot yet judge safely defaults to the old behaviour rather than
-- to a guess. A clause with no condition always applies -- Clause.condition's own
-- unmarked case.
clauseAppliesAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseAppliesAt pid sid gs clause = case Clause.condition clause of
  Nothing -> True
  Just condition
    | isCastAnnouncementCondition condition -> Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just pid) sid) gs sid condition
    | otherwise -> True

-- CR 601.2i: files the game as the spell becomes cast, if a Quantity.AsCast
-- will read it (Projection.readsCastBoard). After CR 601.2g's mana abilities,
-- so a Dragon sacrificed for mana is gone (Draconic Roar's and Orator of
-- Ojutai's rulings of 2015-02-25). The whole board rather than the wrapped
-- quantity's value, since a text change (CR 612.1) can reword that quantity
-- before it is read. Projection.withCastBoard reads it back.
--
-- Every permanent spell files, whatever its text: the permanent it becomes can
-- enter as a copy of one whose abilities read it (CR 400.7d, 707.2; Clone of
-- Orator of Ojutai), and which object it copies, if any, is chosen only as it
-- enters. Parun.Engine.Event.Carry.forgetCastBoard drops the board once no
-- ability can read it.
fileCastBoard :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
fileCastBoard sid gs =
  let projected = Projection.project sid gs
      (asSpell, asPermanent) = Projection.readsCastBoard projected
      permanentSpell = Foldable.any Card.isPermanentType (Set.toList (PC.cardTypes projected))
      snapshots = GameState.snapshots gs
      board = gs {GameState.snapshots = snapshots {Snapshots.boardAfterEvent = Map.empty, Snapshots.boardBeforeEvent = Map.empty, Snapshots.boardAtControlSample = Nothing, Snapshots.heldBoards = [], Snapshots.boardAsCast = Map.empty}}
   in if asSpell || asPermanent || permanentSpell then gs {GameState.snapshots = snapshots {Snapshots.boardAsCast = Map.insert sid (sid, board) (Snapshots.boardAsCast snapshots)}} else gs

-- CR 702.33g/702.113b judged BEFORE CR 601.2b's cost is even announced, which is
-- what Cast.targetable and Cast.castProposed's own CR 700.2a mode gate need: no
-- board carries a kicker/awaken decision yet, only WHICH alternative-cost
-- candidate (`castFor`, CandidateCost.keyword) the caller is asking about.
-- Answered from that candidate alone rather than through Condition.holds/a
-- GameState, since neither exists at this question's moment.
--
--   * Quantity.TimesPaid reads `paid`, a record as Object.paidCosts keeps it.
--     The callers ask one declaration at a time (Cost.gateDeclarations): every
--     cost it records is optional (CR 118.8b), so a target only the declared
--     branch or only the declined one needs must never be REQUIRED to offer the
--     cast (CR 601.2c's "alternative targets", Into the Flood Maw). Cast.castProposed's
--     own clauseAppliesAt (the live, post-announcement read) judges the slots
--     once the choice is in.
--   * Quantity.CastUsing reads 1 exactly when its designator names
--     `castFor` -- by family, or the one instance (Keyword.designatesCast) --
--     Parun.Engine.Quantity's CastUsing arm's board read done here without a
--     board. This is what SUBSUMES
--     Keyword.castOverloaded's old special case below -- Cyclonic Rift's two
--     CastUsing Overload clauses (one at 0, one at >=1) trim the SAME way
--     castOverloaded did, through the general mechanism rather than a keyword
--     name.
--   * Condition.During answers True, the conservative "applies" default, and
--     is never asked: isCastAnnouncementCondition does not pass a window.
holdsForCandidate :: Maybe Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Condition.Type.Condition -> Bool
holdsForCandidate castFor paid condition = case condition of
  Condition.Type.Compares c -> case (candidateQuantity castFor paid (Compares.measured c), candidateQuantity castFor paid (Compares.threshold c)) of
    (Just n, Just t) -> Filter.compares (Compares.comparison c) n t
    _ -> False
  Condition.Type.Any conditions -> Foldable.any (holdsForCandidate castFor paid) conditions
  Condition.Type.All conditions -> Foldable.all (holdsForCandidate castFor paid) conditions
  Condition.Type.IsNumber kind measured -> maybe False (Condition.isNumber kind) (candidateQuantity castFor paid measured)
  Condition.Type.During _ -> True

-- holdsForCandidate's per-Quantity read, total only over
-- isCastAnnouncementQuantity's three shapes -- everything else answers
-- Nothing, which holdsForCandidate's Compares arm collapses to False exactly
-- as Condition.holds' own undeterminable-quantity reading does.
candidateQuantity :: Maybe Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Quantity.Quantity -> Maybe Integer
candidateQuantity castFor paid q = case q of
  Quantity.Literal n -> Just n
  Quantity.TimesPaid designator -> Just (toInteger (Keyword.timesPaid Acquisition.Own designator paid))
  Quantity.CastUsing designator -> Just (if Foldable.any (Keyword.designatesCast designator) castFor then 1 else 0)
  _ -> Nothing

-- CR 601.2c before CR 601.2b: each printed optional cost of the face
-- (CastingCosts.optionalCosts) bound under Binding.optionalCostPaid as declined, so a
-- count reading them is read: unbound, Primitive Justice's "target artifact"
-- plus one per payment reads no number and the cast is offered with no artifact
-- to target. Proved by
-- data/scenarios/primitive-justice-is-not-offered-with-no-artifact-to-target.json.
--
-- Unprinted: a printed optional cost that lets a spell target what declining it
-- does not would be a declaration to price beside the keywords'
-- (Cost.gateDeclarations).
unpaidPrinted :: Face.Face Card.Type.Card -> Map.Map SlotName.SlotName Binding.Type.Binding
unpaidPrinted face = Map.fromList (zipWith (\index _ -> (Binding.optionalCostPaid index, Binding.toAmount 0)) [0 ..] (CastingCosts.optionalCosts (Face.castingCosts face)))

-- clauseAppliesAt's pre-announcement twin: a clause applies to a CANDIDATE when
-- its condition either names nothing, or is answerable from that candidate
-- alone (holdsForCandidate); anything else keeps the conservative "applies"
-- default clauseAppliesAt documents.
clauseAppliesForCandidate :: Maybe Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseAppliesForCandidate castFor paid clause = case Clause.condition clause of
  Nothing -> True
  Just condition
    | isCastAnnouncementCondition condition -> holdsForCandidate castFor paid condition
    | otherwise -> True

-- CR 702.33g's "that part of the ability includes any targets": the target slot
-- NAMES one clause reads, Slots.clauseSlots rather than Resolve.modeSlots'
-- whole-mode fold. Its payer, asker and branch chooser are that part too: Risk
-- Factor's target opponent is named by its asker alone, and dropping it left
-- the "may" asked of nobody.
clauseTargetSlotNames :: Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
clauseTargetSlotNames = Map.keysSet . Slots.clauseSlots

-- One target slot's OWN read of a SIBLING slot -- its pool's ZoneScope (Dwell on
-- the Past's "their graveyard"), its filter's IsBound and the atoms beside it
-- (Fall of the Hammer's "another target creature"), and its CR 202.3 computed
-- bound or count (Venerable Warsinger's X). Resolve.targetSlotSlots' claim
-- narrowed to NAMES rather than SlotArity and to what this module can already
-- reach without importing Resolve.hs, which would cycle back through
-- Resolve.Effect to Cast. Synthetic Borrowed Exhumation's "card" slot naming
-- "player" through its pool is the witness: trimming "card" in without
-- following this read would drop "player" out from under it.
targetSlotSiblingNames :: TargetSlot.TargetSlot -> Set.Set SlotName.SlotName
targetSlotSiblingNames slot =
  Set.unions
    [ poolSiblingName (TargetSlot.pool slot),
      maybe Set.empty BoundSlots.boundSlots (TargetSlot.filter slot),
      maybe Set.empty BoundSlots.boundSlots (TargetSlot.asCast slot),
      maybe Set.empty (Map.keysSet . Slots.quantitySlots) (TargetSlot.amount slot),
      maybe Set.empty (Map.keysSet . Slots.quantitySlots) (SlotCount.quantity (TargetSlot.count slot)),
      maybe Set.empty (Map.keysSet . Slots.quantitySlots) (TargetSlot.divided slot),
      foldMap (Map.keysSet . Slots.quantitySlots) (Slots.totalCapQuantities (TargetSlot.total slot))
    ]

-- The sibling slot ONE pool names, Card.instancePool's own two arms: only
-- CardsInGraveyard and CardsInGraveyardAnd carry a ZoneScope, and only
-- ZoneScope.InSlot/ControllerOfBound name a slot within it.
poolSiblingName :: Pool.Pool -> Set.Set SlotName.SlotName
poolSiblingName pool = case pool of
  Pool.CardsInGraveyard scope -> zoneScopeSlotName scope
  Pool.CardsInGraveyardAnd _ scope -> zoneScopeSlotName scope
  _ -> Set.empty

zoneScopeSlotName :: ZoneScope.ZoneScope -> Set.Set SlotName.SlotName
zoneScopeSlotName scope = case scope of
  ZoneScope.Scoped _ -> Set.empty
  ZoneScope.InSlot name -> Set.singleton name
  ZoneScope.ControllerOfBound name blocker -> Set.fromList (name : Foldable.toList blocker)
  ZoneScope.BoundPlayer _ -> Set.empty

-- clauseTargetSlotNames' direct answer, closed under targetSlotSiblingNames
-- until it stops growing -- a fixpoint over a finite declared set, so it always
-- terminates. Needed because a slot pulled in by an applying clause may itself
-- point at a slot no clause's effects mention by name.
closeTargetSlotNames :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Set.Set SlotName.SlotName -> Set.Set SlotName.SlotName
closeTargetSlotNames declared have =
  let siblings = Set.unions (Maybe.mapMaybe (fmap targetSlotSiblingNames . (\x -> Map.lookup x declared)) (Set.toList have))
      have' = Set.union have (Set.intersection siblings (Map.keysSet declared))
   in if have' == have then have else closeTargetSlotNames declared have'

-- CR 601.2c/700.2c narrowed by CR 702.33g/702.113b: a mode's declared target
-- slot is filled only if some clause that CURRENTLY applies reads it, or it is
-- a sibling one of those slots names (closeTargetSlotNames). Burst Lightning's
-- two clauses read the one slot they share, so nothing here narrows its offer;
-- Part the Waterveil's counters/type/subtype/P&T/haste clause is the one of its
-- three that reads "land", so trimming drops that slot on an unawakened cast --
-- CR 702.113b: "The controller of a spell with awaken chooses the target of
-- the awaken spell ability only if that player chose to pay the spell's
-- awaken cost. Otherwise the spell is cast as if it didn't have that target."
-- (Rule 702.33g states the general case, "kicked" for "chose to pay the
-- awaken cost".)
--
-- A slot read by NO clause and named by no sibling is read by a delayed ability
-- the mode arms, or not at all: the CardSpec D4 lint (`modalSlotsOffend`) holds
-- every declared slot of a mode to being read by SOME clause of that mode, SOME
-- sibling slot's pool/filter/bound, or the Filters of a delayed ability it arms,
-- union over the whole mode rather than any one clause.
--
-- The modal's shared clauses (Parun.Types.Modal's `shared`) read every mode's
-- slots, so each mode's own clauses are joined by them.
--
-- Parametric in HOW a clause's applicability is judged, so this one fold
-- serves both readers: Cast.castProposed's CR 601.2c step passes
-- clauseAppliesAt (the live, post-announcement board), and Cast.targetable and
-- the CR 700.2a mode gate below pass clauseAppliesForCandidate (no board yet,
-- only which alternative-cost candidate is being asked about).
trimModeTargetSlotsBy :: (Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModeTargetSlotsBy applies shared mode =
  let clauses = Foldable.toList (Mode.clauses mode) <> shared
      applying = filter applies clauses
      -- CR 603.7a / 603.7c: a delayed ability this creates may refer to an
      -- object the spell targeted, so a declared slot no clause reads is the
      -- armed ability's (Hunter's Insight's "that creature"), filled when an
      -- applying clause arms one.
      arms = Foldable.any (Foldable.any isArm . Clause.effects) applying
      isArm effect = case effect of
        Effect.ArmDelayedTrigger {} -> True
        _ -> False
      unread = Set.difference (Map.keysSet (Mode.targetSlots mode)) (Set.unions (fmap clauseTargetSlotNames clauses))
      direct = Set.unions (fmap clauseTargetSlotNames applying) <> (if arms then unread else Set.empty)
      needed = closeTargetSlotNames (Mode.targetSlots mode) direct
   in mode {Mode.targetSlots = Map.restrictKeys (Mode.targetSlots mode) needed}

-- trimModeTargetSlotsBy over every mode of a modal.
trimModalBy :: (Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModalBy applies modal = modal {Modal.Type.modes = fmap (trimModeTargetSlotsBy applies (Foldable.toList (Modal.Type.shared modal))) (Modal.Type.modes modal)}

-- Cast.castProposed's CR 601.2c reader: trims against the live board.
trimModal :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModal pid sid gs = trimModalBy (clauseAppliesAt pid sid gs)

-- Cast.targetable's and the CR 700.2a mode gate's own reader: trims by WHICH
-- alternative-cost candidate is being asked about, not by a board.
-- Modal.untargeted's shape one level up -- CR 700.2a's own generalization: "if
-- one of the modes would be illegal (due to an inability to choose legal
-- targets, for example), that mode can't be chosen" is judged per CANDIDATE, since CR 601.2b's modes are
-- chosen before its cost is, and a mode illegal under the printed cost may be
-- legal under an alternative one or vice versa (Cyclonic Rift overloaded,
-- Part the Waterveil awakened).
trimModalForCandidate :: Maybe Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModalForCandidate castFor paid = trimModalBy (clauseAppliesForCandidate castFor paid)

-- CR 601.2a: the board as the move would leave the card `oid` that `pid`
-- proposes to cast -- on the stack, under its caster -- so a gate asked before
-- the move judges the statics that will reach the spell (textChangedSpell).
asOnStack :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
asOnStack pid oid gs =
  gs
    { GameState.objects = Map.adjust (\o -> o {Object.zone = Zone.Stack, Object.enteredUnder = Just pid}) oid (GameState.objects gs),
      GameState.outsideCopies = Set.delete oid (GameState.outsideCopies gs)
    }

-- CR 612.1: the face a spell's announcement reads, its spell text rewritten by
-- the text changes reaching `oid` -- after CR 601.2a's move, where a static
-- text change reaches the spell (Swirl the Mists). The gate (targetable) asks
-- it of asOnStack's board, before the move.
textChangedSpell :: ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
textChangedSpell oid gs face = case Projection.textChangesAffecting oid gs of
  [] -> face
  changes -> face {Face.spell = Projection.rewriteModal changes (Face.spell face)}

-- CR 601.2b-i for a spell already on the stack -- castSpell's body once its CR
-- 601.2a move has happened. `oid` is the card before that move, named only to
-- record the play. `sid` is the stack incarnation (CR 400.7), the object
-- every step below announces for, targets relative to, is projected from and
-- stamps its choices onto; `before` is the state to return to. Split out so the
-- whole announcement reads one state and one id.
--
-- `offerSpending` is CR 118.14's permission an offering effect states, and
-- `ownHeld` the permission the card held before the move, taken as a VALUE for
-- the reason `candidates` and `keywordsBefore` are: the object it was a fact
-- about no longer exists. Its terms -- increase, keywords, spending, what
-- follows the spell -- are those of a cast made under it alone (underHeldWay).
--
-- `spent` is the one-shot flash grants a cast for a candidate's keyword spends (CR 611.2a), asked of the
-- pre-move state by castSpellWith for the reason the two above are, and dropped
-- beside the CR 601.2i event below -- after the last step that can reject.
--
-- `preparedFor` is CR 723.3c's prepared permanent, asked of the pre-move state
-- for the same reason and spent beside the CR 601.2i event for `spent`'s: that
-- rule's own words are "at the time the spell becomes cast".
--
-- `rowKeywords` are the keywords player effects give the spell cast for one (CR
-- 611.2f), asked there too.
--
-- `permissions` are the CR 601.3 permissions a cast for a candidate's keyword can
-- be made under (candidateWays), asked of the pre-move state for `spent`'s reason;
-- the one chosen spends its budget
-- beside `spent`, and `riders` is what it gives the spell (CR 611.3d), asked
-- there too and stored beside it.
--
-- `allowed` is candidateAllowed on the proposal board, which a permission's
-- alternative cost (underAlternative) is judged by once laid over a candidate;
-- `admits` is wayAdmits there, which a way is judged by for that cost, and
-- `windowAt` aimedWindow there.
castProposed :: ManaAbilityPerformer.ManaAbilityPerformer -> Bool -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> Maybe Zone.Zone -> Maybe ObjectId.ObjectId -> Set.Set Keyword.Type.Keyword -> [CandidateCost.CandidateCost] -> (CastAs.CastAs -> [ActivePlayerEffect.ActivePlayerEffect]) -> (CastAs.CastAs -> [Keyword.Type.Keyword]) -> (CastAs.CastAs -> Maybe [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]) -> (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> [ContinuousEffect.ContinuousEffect Card.Type.Card]) -> (CandidateCost.CandidateCost -> Bool) -> (Maybe Natural.Type.Natural -> CandidateCost.CandidateCost -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Bool) -> (CandidateCost.CandidateCost -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Bool -> Natural.Type.Natural -> Integer -> Bool) -> (CandidateCost.CandidateCost -> Maybe Condition.Type.Condition) -> Maybe ExilePlayPermission.ExilePlayPermission -> GameState.GameState -> Game.Type.Game ()
castProposed perform bare offerSpending pid oid sid printedFace castFrom preparedFor keywordsBefore candidateCosts spent rowKeywords permissions riders allowed admits refusedAt windowAt ownHeld before = do
  -- CR 118.14: until the announcement settles which permission the cast is made
  -- under (permissionUsed below), every question asks about SOME permission.
  let baseSpending = widerSpending offerSpending (maybe ManaSpending.AsProduced ExilePlayPermission.spending ownHeld)
      permitted = Foldable.foldr (widerSpending . PlayerEffect.permissionSpending) baseSpending (foldMap (Maybe.fromMaybe [] . permissions . CandidateCost.castAs) candidateCosts)
      -- CR 400.7h: the keywords the card's exile permission gives the spell,
      -- given only to a cast made under it, in pricing (termsBoard) and at the
      -- stamp.
      held = foldMap ExilePlayPermission.keywords exilePermission
      -- The card's own permission where the card lay in exile.
      --
      -- Unprinted: its keywords on a graveyard card, kept out of card data by
      -- Parun.EffectLintSpec's "no play permission outside exile carries
      -- keywords, or a land play's or per-type budget".
      exilePermission = if castFrom == Just Zone.Exile then ownHeld else Nothing
      -- CR 601.3: is a cast for `castAs`'s cost, `way` chosen, made under
      -- `ownHeld`? Not where the keyword's own sentence permits it (flashback,
      -- candidateWays), nor under another permission.
      underHeldWay castAs way = Maybe.isJust ownHeld && Maybe.isJust (permissions castAs) && Maybe.isNothing way
      spendingUnder own = if own then baseSpending else offerSpending
  -- CR 601.2f: the cost change the card's own permission makes once CR
  -- 601.2c's targets are announced, stamped on the spell for every pricing
  -- below but another permission's (termsBoard), and taken off again at the
  -- stamp under castGrantsOf for a cast made under one.
  State.modify' (stampCastCostChanges (foldMap Cost.permissionCostChanges ownHeld) sid)
  -- CR 700.2e: who chooses the modes, settled first -- the caster where
  -- several players could (Players.chooseOne, elided at one) -- and bound on the
  -- spell, so every step below reads the face as that player's "that player"
  -- leaves it (chosenBy). Nobody to choose rejects the cast below.
  answeredChooser <- Players.chooseOne pid sid Nothing =<< State.gets (modeChoosers pid printedFace)
  moved <- State.get
  let modeChooser = Maybe.fromMaybe pid answeredChooser
      face = textChangedSpell sid moved (Projection.faceAsCast (Cost.asSpellProjected pid sid moved) (chosenBy modeChooser printedFace))
      stampChooser = case Face.modeChooser printedFace of
        PlayerRelation.You -> id
        _ -> Binding.setModeChooser modeChooser
  State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = stampChooser (Object.bindings o)}) sid (GameState.objects g)})
  gs <- State.get
  let -- CR 118.9d: each candidate also as each way's alternative cost would
      -- price it, so an additional cost is offered on top of a free cast, each
      -- keyed by its announcement and whether it is made under the held
      -- permission (termsBoard), beside the ways that could price it so.
      offeredCosts =
        do
          candidate <- candidateCosts
          let castAs = CandidateCost.castAs candidate
              ways = fmap (\(way, _) -> (way, (underHeldWay castAs way, PlayerEffect.permissionAlternative way))) (wayCosts (permissions castAs))
              terms = fmap snd ways
          term@(own, alternative) <- ListUtils.nubOrd (fmap (\(own, _) -> (own, Nothing)) terms <> terms)
          Just cost <- [underAlternative allowed face alternative candidate]
          let under (_, offered@(owned, _)) = offered == term || (owned == own && Maybe.isNothing alternative)
          pure ((castAs, own), (fmap fst (filter under ways), candidate {CandidateCost.cost = cost}))
      -- CR 601.2f: the board an announcement is priced on, with the held
      -- permission's increase and keywords only where it is made under that
      -- permission. The scenario
      -- faithless-looting-under-mavinda-is-cast-for-its-flashback-cost-alone
      -- proves the increase.
      unheldTerms = if Maybe.isNothing ownHeld then gs else stampCastCostChanges [] sid gs
      termsBoard (castAs, own) = proposedUnder (if own then held else []) pid sid castAs (if own then gs else unheldTerms)
      -- CR 609.4b: each with a North Star row's widening where it pays the
      -- mana cost (manaCostSpending), for the offers below; the payability
      -- check after the announcement asks the chosen one's.
      candidates = fmap (fmap (\(_, candidate) -> (CandidateCost.reductions candidate, candidateNarrowing sid gs candidate, manaCostSpending pid sid (Just face) candidate gs permitted, CandidateCost.cost candidate))) offeredCosts
      decider = Decide.deciderFor pid gs
      -- CR 601.2a: the spell's keywords as it stands on the stack, printed and
      -- granted (Cost.spellKeywords), which every announcement below reads but
      -- the optional costs' (optionalUnder).
      keywords = Map.keysSet (Cost.spellKeywords pid sid gs)
      modal = Face.spell face
      -- CR 115.1: everything the spell could target, in every mode.
      requirements = Target.requirementsOf (Card.enchantSlotMap face) modal
      -- `gs`'s reads, shared by the entwine offer, the mode and splice
      -- fillability below and every candidate asked of them.
      here@(MkPricedBoard _ (MkProposalReads _ hereSpell _) _ _ pools) = pricedBoard pid sid gs
      fillable m = Target.fillableModesGiven StackObjectKind.Spell Nothing requirements pools (Just pid) Map.empty sid (Card.enchantSlotMap face) m gs
      -- CR 700.2a asked one step before CR 601.2b's cost is announced, which is
      -- the order rule 601.2b fixes -- modes, then the cost. CR 702.96b's spell
      -- requires no targets, so a mode unfillable as printed is still choosable
      -- while an overload candidate is on offer, and the announcement below is
      -- what settles whether the slots exist at all: a player who then picks the
      -- printed cost finds no legal target and CR 601.2e takes the cast back.
      -- Cyclonic Rift over a lone hexproof creature is the board that separates
      -- the two.
      --
      -- UNIONED OVER EVERY CANDIDATE's own trimmed reading (trimModalForCandidate,
      -- CR 702.33g/702.113b generalized), which is what subsumes the overload-only
      -- union this replaced: Cyclonic Rift's two CastUsing-Overload clauses trim
      -- the same way under this fold that the old `Keyword.castOverloaded` special
      -- case did by name. Part the Waterveil over a LAND-LESS board with six mana
      -- from Treasures is the awaken analogue -- the printed candidate's trimmed
      -- reading drops "land" and is fillable, so the mode is legal and the cast is
      -- offered, though the awaken candidate's own reading still requires it and
      -- falls back to CR 601.2e if chosen where none exists.
      targeted =
        Set.unions
          ( do
              candidate <- candidateCosts
              paid <- Cost.gateDeclarations keywords
              pure (fillable (trimModalForCandidate (CandidateCost.keyword candidate) paid modal))
          )
      -- CR 700.2a / 601.2b / 601.2c: less, where the X decides what a mode can
      -- target (aimReadsX), each mode whose targets are legal only at an X
      -- no candidate pays, since choosing it could only be taken back. Asked only
      -- where the modes are a choice. The scenario
      -- clan-defiance-is-not-offered-a-mode-with-no-legal-target-free-under-omniscience
      -- proves it.
      aimable = case Modal.forcedSelection targeted (Modal.Type.selection modal) of
        Just _ -> targeted
        Nothing -> Set.filter (\mode -> Foldable.any (payableAiming mode) candidateCosts) targeted
      -- CR 700.2h: less, on a `bare` cast, each mode whose cost adds mana, where
      -- the rest satisfy the instruction.
      free = Set.filter (maybe True offers . (\mode -> Map.lookup mode (Face.modeCosts face))) aimable
      legal = if Modal.selectionPossible free (Modal.Type.selection modal) then free else aimable
      payableAiming mode candidate =
        not (aimReadsX sid (announcingBoard candidate) face)
          || Foldable.any (payableAimingUnder mode candidate) (wayCosts (permissions (CandidateCost.castAs candidate)))
      -- payableUnder ahead of the modes, under some optional cost's declaration.
      payableAimingUnder mode candidate (way, (extra, less, wayGives, alternative)) = case underAlternative allowed face alternative candidate of
        Nothing -> False
        Just cost ->
          let own = underHeldWay (CandidateCost.castAs candidate) way
              board = termsBoard (CandidateCost.castAs candidate, own)
              payable paid _ boardReads = payableCost (xsAiming (Set.singleton mode) [way] candidate paid) Nothing (windowAt candidate) (CandidateCost.reductions candidate <> less) (manaCostSpending pid sid (Just face) candidate {CandidateCost.cost = cost} gs (widerSpending (spendingUnder own) wayGives)) (candidateNarrowing sid gs candidate) boardReads pid sid
           in payableDeclaring (const True) payable (proposalReads pid sid board) pid sid board (withPermissionCosts extra cost)
      announcingBoard candidate = proposedUnder held pid sid (CandidateCost.castAs candidate) gs
      -- CR 601.2b / 601.2c / 601.2e: the X's `candidate` is priced at, less each
      -- at which one of `aimed` would have no legal target under the optional
      -- costs `paid` (fillingXs), and each none of `ways` admits (admittedXs).
      -- The scenarios *-under-glarb-is-not-offered-a-* prove the last for a mode,
      -- a kicker and a buyback; for the cost paid (payableUnder) it is a FENCE.
      xsAiming aimed ways candidate paid cost =
        let board = Cost.stampPaidCosts paid sid (announcingBoard candidate)
            fillsAt x =
              let (seed, seeded) = seededX (Just x) sid board
               in Set.isSubsetOf aimed (candidateModes seed (CandidateCost.keyword candidate) (Projection.project sid seeded) pid sid face seeded)
         in admittedXs (admits . Just) (fillingXs fillsAt pid sid board face candidate cost) ways pid sid board candidate {CandidateCost.cost = cost}
      -- Whether a `bare` cast is asked about an additional cost.
      offers extra = not (bare && addsMana extra)
      -- CR 601.2e: an illegal proposal returns the game to the moment before the
      -- casting was proposed, which is the state before CR 601.2a's move. CR
      -- 601.6 says the same for a permission lost after the proposal completes.
      reject :: Game.Type.Game ()
      reject = State.put before >> Game.noteUndoing pid Undoing.IllegalProposal
  -- CR 702.42a: entwine, asked FIRST -- before the mode choice CR 601.2b lists
  -- first -- because that rule states the widened selection and the extra payment
  -- as ONE decision. A player who entwines has thereby announced their mode
  -- choice, so there is nothing left for ChooseModes to ask; a player who
  -- declines is asked the ordinary question one line below, in 601.2b's order.
  --
  -- The choice is never made for them. entwineOffer answers Nothing only where
  -- there is no option to offer -- no entwine, an illegal mode (CR 700.2a), or
  -- no payable route -- and where there IS one, both answers go to the player.
  --
  -- Carried as the additional Cost itself rather than as a flag, so the two
  -- things it changes -- the mode count just below and the candidate costs
  -- further down -- read the same value.
  --
  -- A withdrawal (CR 734.1) asks nothing further and rewinds the cast below.
  entwineAnswer <- traverse (\extra -> (,) extra <$> Game.choose (Prompt.ChooseEntwine decider pid sid extra)) (Monad.mfilter offers (Foldable.asum (fmap (\own -> entwineOffer pid sid (fmap snd (filter ((== own) . snd . fst) candidates)) (if own || Maybe.isNothing ownHeld then here else pricedBoard pid sid unheldTerms)) [True, False])))
  let entwined = case entwineAnswer of
        Just (extra, EntwineDecision.Entwines) -> Just extra
        _ -> Nothing
      entwineWithdrawn = fmap snd entwineAnswer == Just EntwineDecision.Withdraws
  -- CR 700.2 normally, CR 702.42a's "all modes" when the entwine cost is being
  -- paid. The printed ModeSelection is untouched either way: entwine overrides
  -- the selection for this ONE cast, it does not reprint the card. It overrides
  -- CR 700.2d's exception along with the count, and that is the rule rather than a
  -- simplification: "all modes" names each printed mode once, so no mode entwined
  -- onto a spell can repeat. Nor does an entwine card print CR 700.2d's
  -- exception: Scryfall keyword:entwine, 2026-08-21, no hit also saying "you may
  -- choose the same mode more than once" -- such a printing would refute this.
  let instructed = case entwined of
        Just _ -> ModeSelection.ChooseExactly (Modal.modeCount modal)
        -- CR 702.120a: a `bare` cast chooses no mode escalate would charge for.
        Nothing
          | Foldable.all offers (Keyword.escalateCosts keywords) -> Modal.Type.selection modal
          | otherwise -> Modal.fewest (Modal.Type.selection modal)
      -- CR 118.8a: the additional costs the modes bring, entwine's included,
      -- added to a candidate's.
      withModes modes candidate = Foldable.foldl' Cost.plus candidate (Maybe.catMaybes [entwined, escalateTotal (Keyword.escalateCosts keywords) (Natural.length modes), modeCostTotal (Face.modeCosts face) modes])
      -- CR 601.4: a candidate is offered only if the chosen modes satisfy
      -- the instruction its announcement settles an unsettled one to
      -- (Modal.settle), so Widow's Bite naming both modes without teamwork,
      -- or one with it, has no candidate and rewinds below.
      --
      -- CR 601.2b: the candidate's own additional costs are announced with
      -- it, so "if this spell's additional cost was paid" is read off the
      -- records its payment WILL bind (Cost.announcedRecords), CR 601.2h's
      -- payment being later than the modes it decides. Presence alone, which
      -- is all Quantity.WasBound asks, so the amount is a stand-in.
      -- The scenario
      -- pyrrhic-strike-chooses-both-modes-when-its-blight-was-paid is the
      -- proof.
      --
      -- "Choose X" reads the X these modes will announce (Modal.announcedX)
      -- where the cost paid has an {X}, and 0 where it has none (CR
      -- 107.3b), which
      -- data/scenarios/doomsday-confluence-cast-free-has-x-0-and-chooses-no-mode.json
      -- proves. `cost` is that cost: the candidate's with a permission's
      -- alternative laid over it (underAlternative), so each way is judged
      -- apart, which
      -- data/scenarios/doomsday-confluence-from-bolas-s-citadel-has-x-0-and-chooses-no-mode.json
      -- proves.
      settledAs paid laden modes candidate cost =
        let proposed = Cost.stampPaidCosts paid sid (proposedUnder held pid sid (CandidateCost.castAs candidate) gs)
            sourced = Projection.sourceContext proposed (Just pid) sid
            context = sourced {Filter.boundAmounts = Map.unions [foldMap (Map.singleton Binding.variableX . toInteger) modesX, Filter.boundAmounts sourced, Map.fromSet (const 0) (Cost.announcedRecords cost)]}
            modesX = Monad.guard (Cost.hasVariable (laden cost)) *> Modal.announcedX instructed modes
            counting = Just . Integer.toNaturalSaturating . Maybe.fromMaybe 0 . Quantity.evaluate (Projection.fullView proposed) context proposed sid
         in Modal.selectionSatisfiedBy legal (Modal.settle (Condition.holds (Projection.fullView proposed) context proposed sid) counting instructed) modes
      -- Is `candidate`, `laden` with its additional costs, payable under this
      -- way for `modes`, with `paid` declared, on the boards `pricing` gives?
      payableAs pricing paid laden modes candidate (way, (extra, less, wayGives, alternative)) =
        let own = underHeldWay (CandidateCost.castAs candidate) way
         in case underAlternative allowed face alternative candidate of
              Nothing -> False
              Just cost ->
                allowsPaid (optionalUnder (CandidateCost.castAs candidate, own)) paid && settledAs paid laden modes candidate cost && payableAmong (xsAiming (Set.fromList (Foldable.toList modes)) [way] candidate paid) (pricing (CandidateCost.castAs candidate, own)) (Just modes) (windowAt candidate) (CandidateCost.reductions candidate <> less) (manaCostSpending pid sid (Just face) candidate {CandidateCost.cost = cost} gs (widerSpending (spendingUnder own) wayGives)) (candidateNarrowing sid gs candidate) pid sid (withPermissionCosts extra (laden cost))
      -- CR 702.103b: the optional costs each candidate's own spell has, read off
      -- the board it is priced on: a bestowed Boon Satyr has the conspire Raiding
      -- Schemes gives and not the offspring Zinnia, Valley's Voice does. The
      -- scenarios boon-satyr-bestowed-under-* prove both.
      optionalUnder key = Maybe.fromMaybe (optionalAsked key) (Map.lookup key optionalBoards)
      optionalBoards = Map.fromList (fmap (\key -> (key, optionalAsked key)) (ListUtils.nubOrd (fmap fst offeredCosts)))
      optionalAsked key = let board = termsBoard key in optionalQuestions (Cost.spellKeywords pid sid board) pid sid board
      questions = mergedQuestions (fmap (optionalUnder . fst) offeredCosts)
      -- CR 601.2: can the spell be cast for `modes` with exactly `paid` declared,
      -- every slot fillable and no mana ability activated (CR 118.3c)?
      completes modes paid =
        let laden = withOptionalPayments (Just face) paid . withModes modes
            fills candidate = let board = Cost.stampPaidCosts paid sid (announcingBoard candidate) in Set.isSubsetOf (Set.fromList (Foldable.toList modes)) (candidateModes Map.empty (CandidateCost.keyword candidate) (Projection.project sid board) pid sid face board)
         in Foldable.any (\candidate -> fills candidate && Foldable.any (payableAs (unaided pid . pricedBoard pid sid . Cost.stampPaidCosts paid sid . termsBoard) paid laden modes candidate) (wayCosts (permissions (CandidateCost.castAs candidate)))) candidateCosts
      -- The same with any of the costs still to be asked about declared too.
      reaches modes later paid = case later of
        [] -> completes modes paid
        question : rest -> reaches modes rest paid || reaches modes rest (declareOptional question paid)
      -- CR 601.2b / 601.4: a `bare` cast chooses as many modes as it can be
      -- completed with, where that is one number. The scenarios wild-evocation-casts-widow-s-bite-*
      -- and wild-evocation-casts-doomsday-confluence-* prove it.
      completable = if bare then filter (\modes -> reaches modes questions Map.empty) (Modal.selections legal instructed) else []
      selection = Modal.narrowedTo completable instructed
  -- CR 601.2b: modes are chosen BEFORE X and targets. Forced and unprompted
  -- exactly when there is nothing to choose, which Modal.forcedSelection decides
  -- -- ordinarily as many legal modes as the selection demands or fewer, so every
  -- legal mode must be taken and the options are indistinguishable. An entwined
  -- cast is always in that case: entwineOffer has already established that every
  -- mode is legal, so `legal` has exactly as many members as the selection demands
  -- and CR 702.42a's "all modes" is the only answer.
  --
  -- Two cards hold this branch and its complement in place, both "Choose two --"
  -- of four (ModalSpec): Cryptic Command, whose last two modes take no targets
  -- and whose "target permanent" mode is fillable in every state that can pay for
  -- it, so the prompt is always asked and is answered only when it really offers
  -- all four; and Ojutai's Command, whose two targeting modes look at a graveyard
  -- and the stack, which a cast can leave empty -- exactly two choosable modes,
  -- and a spec that fails if a prompt is issued.
  --
  -- Sorted on the way in, so the stored selection is in printed order (CR 608.2c)
  -- with a repeated mode's instances adjacent (CR 700.2d). The answerer's order
  -- carries no information: the player chooses WHICH modes, never in what order
  -- they resolve.
  chosenModes <- case Modal.forcedSelection legal selection of
    _ | entwineWithdrawn -> pure Seq.empty
    Just forced -> pure forced
    -- CR 700.2e: asked of the chooser, who need not be the caster.
    Nothing -> fmap Seq.sort (Game.choose (Prompt.ChooseModes (Decide.deciderFor modeChooser gs) modeChooser sid legal selection))
  -- Reject-not-repair: an answer that does not satisfy the printed instruction --
  -- wrong size, an illegal mode, or a repeat the instruction does not permit (CR
  -- 700.2d) -- rewinds the whole cast, guarding every step below.
  if entwineWithdrawn || Maybe.isNothing answeredChooser || not (Modal.selectionSatisfiedBy legal selection chosenModes)
    then reject
    else do
      -- CR 700.17: the chooser faced a dilemma. A rejection below rewinds it
      -- with the rest of the proposal.
      Monad.when (Modal.facesDilemma chosenModes modal) $
        State.modify' (Event.recordEvent (GameEvent.Instructed (Instructed.MkInstructed InstructedAct.FaceDilemma (Just modeChooser) sid)))
      -- CR 601.2b: the cost to be paid is announced after the modes and before X
      -- and targets. Only PAYABLE candidates are offered (CR 118.9b makes an
      -- alternative optional, so a player who can afford both is really
      -- choosing); one payable candidate is forced and unprompted.
      -- Reject-not-repair: an answer outside the offered set rewinds the cast.
      --
      -- CR 601.2f: an announced entwine -- and the kicker announced below it -- is
      -- added to every candidate BEFORE the payability filter, so the routes
      -- offered are the ones that can actually pay it -- and CR 118.9d is what
      -- makes it apply to an alternative cost as readily as to the printed one.
      -- CR 702.120a: escalate, levied HERE -- after the mode choice, because the
      -- number of modes chosen is what it is a function of, and before CR 601.2f's
      -- total, which it is one of the "additional costs" of (rule 702.120a's own
      -- last sentence sends it through rules 601.2f-h).
      --
      -- No prompt, unlike entwine and kicker: rule 702.120a says "you pay", not
      -- "you may pay", so once the modes are announced there is nothing left to
      -- ask. Where the rules leave nothing to ask, don't prompt.
      --
      -- Nothing but a `bare` cast narrows the mode prompt by what the extra cost
      -- is affordable at.
      -- CR 601.2b puts the mode choice ahead of the cost, so a player may choose
      -- both modes and then find the total unpayable; the filter below drops every
      -- candidate, and the cast rewinds under CR 734.1 (CR 601.2h refusing the
      -- payment) to the moment before it was proposed, leaving the spell
      -- castable again for fewer modes. That is rule 734.1's own process, not a
      -- divergence from it.
      --
      -- CR 700.2h: the chosen modes' own printed costs, levied HERE for
      -- escalate's reason -- they are a function of the answer just given,
      -- and they are additional costs CR 601.2f-h then totals (withModes).
      let -- Each beside the X's its offers may be priced at (aimedHere).
          keyedCandidates = zipWith (\(_, (ways, candidate)) (key, priced) -> (key, (aimedHere ways candidate, fmap (withModes chosenModes) priced))) offeredCosts candidates
          -- Each candidate at the X's leaving every chosen mode a legal target,
          -- so neither a cost nor an additional cost payable only at another is
          -- offered. The scenarios
          -- clan-defiance-s-chosen-mode-leaves-out-its-free-cost-under-omniscience,
          -- illuminate-is-not-offered-its-kicker-where-only-x-0-pays-it-and-has-no-legal-target
          -- and
          -- spell-burst-is-not-offered-its-buyback-under-omniscience-where-x-0-has-no-legal-target
          -- prove it; a printed optional cost's offer and splice's are a FENCE.
          aimedHere = xsAiming (Set.fromList (Foldable.toList chosenModes))
          -- Each beside the keyword that offered it, so a gate pricing it reads
          -- the board that candidate makes (proposedFor).
          -- CR 601.2b: a `bare` cast that can be completed for these modes is
          -- asked what leaves it so, and any other is asked about no added mana.
          -- The scenarios wild-evocation-casts-into-the-flood-maw-*,
          -- wild-evocation-casts-rushing-river-* and
          -- wild-evocation-casts-johann-s-stopgap-* prove it.
          (reaching, asked)
            | Foldable.elem chosenModes completable = (Just (reaches chosenModes), questions)
            | otherwise = (Nothing, filter (offers . questionCost) questions)
      -- CR 702.33a: kicker, asked HERE -- after the modes and before the cost, the
      -- variable and the targets -- because that is where CR 601.2b puts the
      -- announcement of an additional cost, and rule 702.33a bundles nothing else
      -- into the question the way rule 702.42a bundles a mode choice. Squad and
      -- offspring ride the same question (CR 702.157a, CR 702.175a).
      --
      -- The choice is never made for them: announceOptionalCosts asks about every
      -- such cost the spell has and skips one only where there is no payable
      -- route, and where there IS one, every answer goes to the player.
      --
      -- Offered against the ENTWINED and ESCALATED candidates, so a player already
      -- owing one additional cost is asked about this one only if they are payable
      -- together (CR 601.2f's one total). No card carries two of the three, and the
      -- composition is the rule rather than a guess about the pool.
      --
      -- Carried as the counts per cost rather than as a flag, for entwine's
      -- reason: the candidate costs below and the CR 702.33d stamp read one value.
      --
      -- A withdrawal (CR 734.1) asks nothing further and rewinds the cast below.
      let splices = filter (offers . snd) (spliceable pid sid pools gs)
          -- The cards whose targets could lower the total another cost is paid in.
          lowering = loweringSplices hereSpell pid sid gs splices
      announcedOptional <- announceOptionalCosts termsBoard (allowsPaid . optionalUnder) (List.subsequences lowering) chosenModes pid sid keyedCandidates reaching asked gs
      let paid = Maybe.fromMaybe Map.empty announcedOptional
          -- The board each candidate's key and the declarations make, priced
          -- once for the buyback, splice and cost offers below, which all ask it.
          pricedFor key = pricedBoard pid sid (Cost.stampPaidCosts paid sid (termsBoard key))
          pricedBoards = Map.fromList (fmap (\key -> (key, pricedFor key)) (ListUtils.nubOrd (fmap fst offeredCosts)))
          pricedUnder key = Maybe.fromMaybe (pricedFor key) (Map.lookup key pricedBoards)
          kickerWithdrawn = Maybe.isNothing announcedOptional
          -- The candidates whose spell has every cost declared.
          payingCandidates = filter (\(key, _) -> allowsPaid (optionalUnder key) paid) keyedCandidates
          -- CR 118.8b: the face's printed optional costs announced so far, each
          -- with how many times it is paid, folded on top of a candidate as the
          -- keywords' are (withOptionalPayments).
          withPrinted sofar cost = Foldable.foldl' (\acc (optional, times) -> Foldable.foldl' Cost.plus acc (List.genericReplicate times (OptionalCost.cost optional))) cost sofar
          withAnnounced sofar = withPrinted sofar . withOptionalPayments (Just face) paid
          printedAffordable sofar extra =
            Foldable.any (\(key, (among, (reduced, narrowing, spending, candidate))) -> payableAmong (among paid) (pricedUnder key) (Just chosenModes) Nothing reduced spending narrowing pid sid (Cost.plus (withAnnounced sofar candidate) extra)) payingCandidates
          -- Asked only where some candidate pays it beside what is already
          -- announced, kicker's posture; one asked nothing holds its place at 0.
          askPrinted announced (index, optional) = case announced of
            Nothing -> pure Nothing
            Just sofar
              | offers (OptionalCost.cost optional) && printedAffordable sofar (OptionalCost.cost optional) -> do
                  decision <- Game.choose (Prompt.ChooseKicker decider pid sid (OptionalCostSource.Printed index) Nothing (OptionalCost.limit optional))
                  pure $ case decision of
                    KickerDecision.Pays times -> Just (sofar <> [(optional, times)])
                    KickerDecision.Withdraws -> Nothing
              | otherwise -> pure (Just (sofar <> [(optional, 0)]))
      -- CR 118.8b / 601.2b: an optional additional cost the face prints (Taste
      -- of Paradise's "you may pay {1}{G} any number of times"), asked after
      -- the keywords' and for their reason, in printed order. It is no kicker
      -- cost, so it stamps nothing CR 702.33d reads: each count is bound
      -- under Binding.optionalCostPaid once the cost is chosen (paidOptional).
      printedAnswer <- if kickerWithdrawn then pure Nothing else Foldable.foldlM askPrinted (Just []) (zip [0 ..] (CastingCosts.optionalCosts (Face.castingCosts face)))
      let printedPaid = Maybe.fromMaybe [] printedAnswer
          printedWithdrawn = Maybe.isNothing printedAnswer
      --
      -- CR 702.33d: "if a spell's controller declares the intention to pay any of
      -- that spell's kicker costs, that spell has been kicked" -- the DECLARATION
      -- is what designates it, so the stamp lands here and not at CR 601.2h's
      -- payment. A cast that fails after this point rewinds to `before`, which
      -- takes the stamp with it along with the spell.
      Monad.unless (Map.null paid) (State.modify' (Cost.stampPaidCosts paid sid))
      -- CR 702.27a: buyback, asked after the kicker and before the cost, the
      -- variable and the targets -- CR 601.2b's place for an additional cost's
      -- announcement, kicker's reason exactly, rule 702.27a bundling nothing else
      -- into the question the way rule 702.42a bundles a mode choice.
      --
      -- The choice is never made for them: the offer is skipped only where the
      -- spell has no buyback or where no candidate can pay for it, and where there
      -- IS a route both answers go to the player.
      --
      -- Offered against the candidates the entwine, escalate and kicker
      -- announcements have already loaded, so a player who already owes one
      -- additional cost is asked about this one only if they are payable together
      -- (CR 601.2f's one total). Blast from the Past prints buyback beside kicker
      -- and flashback, so the composition is a printing rather than only the rule.
      --
      -- Carried as the additional Cost itself rather than as a flag, entwine's
      -- reason: the candidate costs below and the CR 702.27a stamp read one value.
      --
      -- CR 601.2f: a change to buyback costs (Memory Crystal) applies to this
      -- cost alone, before it joins the total, so it reaches neither the spell's
      -- own mana cost nor a buyback cost paid in something else (Demonic
      -- Collusion's discard), as the Crystal's rulings say.
      let buybackOffer = fmap (\extra -> extra {Cost.Type.mana = fmap (CostAdjustments.Engine.applyAdjustments (PlayerEffect.keywordCostAdjustments KeywordFamily.Buyback pid sid gs)) (Cost.Type.mana extra)}) (Keyword.buybackCost keywords)
          buybackAffordable extra =
            Foldable.any (\(key, (among, (reduced, narrowing, spending, candidate))) -> payableAmong (among paid) (pricedUnder key) (Just chosenModes) Nothing reduced spending narrowing pid sid (Cost.plus (withAnnounced printedPaid candidate) extra)) payingCandidates
      --
      -- A withdrawal (CR 734.1) asks nothing further and rewinds the cast below.
      buybackAnswer <- traverse (\extra -> (,) extra <$> Game.choose (Prompt.ChooseBuyback decider pid sid extra)) (Monad.mfilter (\extra -> not (kickerWithdrawn || printedWithdrawn) && offers extra && buybackAffordable extra) buybackOffer)
      let boughtBack = case buybackAnswer of
            Just (extra, BuybackDecision.BuysBack) -> Just extra
            _ -> Nothing
          buybackWithdrawn = fmap snd buybackAnswer == Just BuybackDecision.Withdraws
          withdrawn = kickerWithdrawn || printedWithdrawn || buybackWithdrawn
      -- CR 702.27a's second static ability reads the DECLARATION, as rule 702.33d's
      -- designation does, so the stamp lands here and not at CR 601.2h's payment. A
      -- cast that fails after this point rewinds to `before`, which takes the stamp
      -- with it along with the spell.
      Monad.when (Maybe.isJust boughtBack) (State.modify' (stampBoughtBack sid))
      -- CR 702.47a: splice, asked after buyback and before the cost -- CR 601.2b
      -- reveals the cards to splice in the same step that announces an
      -- additional cost, and rule 702.47a's cost is one.
      --
      -- The choice is never made for them: every card in the caster's hand whose
      -- splice ability names this spell, whose text can have its targets chosen
      -- (CR 702.47b) and whose cost is payable beside what is already announced
      -- is offered, and where one is, the player answers.
      --
      -- Payable alone or beside others offered with it: where a cost change
      -- reads the targets (CR 601.2f), a second card's targets may earn what
      -- this one lacks. The scenario
      -- cr-601-2f-under-hinata-evermind-is-offered-for-the-target-torrent-of-stone-adds
      -- proves it.
      let withBoughtBack candidate = maybe candidate (Cost.plus candidate) boughtBack
          spliceAffordable cards =
            Foldable.any (\(key, (among, (reduced, narrowing, spending, candidate))) -> payableAmong (among paid) (splicedUnder (fmap fst cards) sid (pricedUnder key)) (Just chosenModes) Nothing reduced spending narrowing pid sid (Foldable.foldl' Cost.plus (withBoughtBack (withAnnounced printedPaid candidate)) (fmap snd cards))) payingCandidates
          spliceOffers = filter (\offer -> Foldable.any (spliceAffordable . (offer :)) (List.subsequences (filter ((/= fst offer) . fst) lowering))) splices
      spliced <- if Foldable.null spliceOffers || withdrawn then pure [] else Game.choose (Prompt.ChooseSplice decider pid sid spliceOffers)
      -- CR 702.47b: "you can't splice any one card onto the same spell more than
      -- once". An answer naming a card twice, or one not offered, rejects the
      -- cast below rather than being repaired.
      let spliceCosts = Maybe.mapMaybe (\y -> lookup y spliceOffers) spliced
          spliceValid = Set.size (Set.fromList spliced) == Foldable.length spliced && Foldable.length spliceCosts == Foldable.length spliced
      -- A cost paid past the limit it states is text the card does not have, so
      -- the answer rejects the cast below rather than being clamped --
      -- Prompt.ChooseX's reject-not-repair posture, and for its reason. A
      -- keyword's limit (CR 702.33a, 702.175a) is allowsPaid's: past it no
      -- candidate is payable.
      let overPrintedLimit = Foldable.any (\(optional, times) -> maybe False (times >) (OptionalCost.limit optional)) printedPaid
          withKicker = withAnnounced printedPaid
          -- CR 702.27a's cost is additional too, so it rides the same fold.
          withBuyback candidate = maybe candidate (Cost.plus candidate) boughtBack
          -- CR 702.47a's costs are additional too, one per spliced card.
          withSplice candidate = Foldable.foldl' Cost.plus candidate spliceCosts
          -- The additional costs are folded into each candidate's COST and
          -- never into its keyword: CR 702.33a's kicker, CR 702.42a's entwine,
          -- CR 702.27a's buyback, CR 702.120a's escalate and CR 700.2h's
          -- per-mode costs are paid ON TOP of
          -- whichever candidate was chosen, so a kicked flashback cast is still
          -- the flashback cost being paid (CR 118.9d sends an additional cost
          -- through an alternative one unchanged).
          --
          -- CR 702.103d again, and CR 118.9d with it: each candidate is priced
          -- against the board its own choice produces, so CR 601.2f's
          -- adjustments read the Aura a bestow announcement would make of the
          -- spell rather than the creature it prints. Thalia's "noncreature
          -- spells cost {1} more" is what tells the two apart.
          --
          -- CR 118.8 / 601.2f: payable with the costs and the reduction of SOME
          -- permission the cast could be made under (Demonic Embrace's 3 life,
          -- Urianger Augurelt's {2} less). Which one it is made under is asked
          -- below, and payableCost re-asks the cost with that permission's own
          -- reduction once it is.
          --
          -- CR 118.9d: a permission's alternative cost (underAlternative) is laid
          -- over the candidate BEFORE the additional costs are folded in, so a
          -- kicker is still paid on top of "without paying its mana cost". Each
          -- folded candidate the prompt shows is kept beside the one it came from.
          folded cost = withSplice (withBuyback (withKicker (withModes chosenModes cost)))
          -- CR 702.152b: a grant only some X brings (Cost.keywordXs) is an
          -- instance too, in Projection.keywordInstances' order, and
          -- `aimedHere` holds each to the X's it has (offeredXs). The scenario
          -- cr-702-152b-an-endless-one-blitzed-at-x-4-for-henzie-s-instance-stays-once-henzie-dies
          -- proves it.
          instancedCosts = Foldable.concatMap eachInstance candidateCosts
          eachInstance candidate =
            let board = announcingBoard candidate
                each = Set.toAscList . Set.fromList $ Foldable.concatMap (\at -> candidatePerInstance sid at candidate) (board : fmap (\x -> Cost.withSpellX x sid board) (Cost.keywordXs pid sid board))
             in case filter (Maybe.isJust . CandidateCost.instanced) each of
                  [] -> each
                  named -> named
          withFolded = fmap (\candidate -> (candidate {CandidateCost.cost = folded (CandidateCost.cost candidate)}, candidate)) instancedCosts
          payableUnder = payableAs (splicedUnder spliced sid . pricedUnder) paid folded chosenModes
          -- CR 601.2b: a `bare` cast's costs are the ones adding no mana, where
          -- one is payable.
          payableCandidates = case filter (offers . CandidateCost.cost) payableOnes of
            [] -> payableOnes
            offered -> offered
          payableOnes =
            fmap fst (filter (\(_, candidate) -> Foldable.any (payableUnder candidate) (wayCosts (permissions (CandidateCost.castAs candidate)))) withFolded)
      if withdrawn || Foldable.null payableCandidates || overPrintedLimit || not spliceValid
        then reject
        else do
          -- CR 702.47a's reveal and CR 702.47c's gained text, stamped once the
          -- answer is known to be legal. A cast that fails after this point
          -- rewinds to `before`, which takes both with it.
          Foldable.for_ spliced (Event.reveal RevealCause.Ordinary pid)
          Monad.unless (Foldable.null spliced) (State.modify' (stampSpliced spliced sid))
          -- WHICH of CR 601.2b's candidates the player chose, the keyword ability
          -- that offered it riding beside its cost: Henzie "Toolbox" Torre's
          -- blitz at the spell's own mana cost equals the printed cost and is a
          -- different announcement (CR 702.152a). Parun.CastSpec's "Henzie"
          -- group proves it.
          chosenCandidate <- case payableCandidates of
            [only] -> pure only
            _ -> Game.choose (Prompt.ChooseCost decider pid sid payableCandidates Seq.empty CostStep.Announcement)
          if Foldable.notElem chosenCandidate payableCandidates
            then reject
            else do
              let unfolded = Maybe.fromMaybe chosenCandidate (lookup chosenCandidate withFolded)
                  -- The record CR 702.34a's "if the flashback cost was paid"
                  -- reads once the cast is complete.
                  castAs = CandidateCost.castAs chosenCandidate
                  castFor = CastAs.keyword castAs
                  -- CR 601.3 / 702.138a: a candidate the card's OWN zone
                  -- permission offered (escape, flashback) is that permission's
                  -- cost, so the cast is made under it -- a player permission's
                  -- budget is not spent and its rider not given.
                  ways = permissions castAs
                  -- CR 601.2f's reductions THIS candidate brought (CR 702.119a).
                  candidateReductions = CandidateCost.reductions chosenCandidate
              -- CR 601.3: otherwise, which of the permissions admitting the cast
              -- it is made under -- the budget it spends and the rider it gets.
              -- CR 400.7: a permission the card carries for itself (ownGraveyardWays)
              -- is named by the spell the card has become.
              -- CR 118.9a: only the ways whose alternative cost, if any, this
              -- candidate can take, that leave the chosen modes legal
              -- (settledAs), under which the announced cost is payable
              -- (payableUnder), and that admit the spell it makes (wayAdmits).
              -- The scenario
              -- a-kicked-burst-lightning-elite-spellbinder-exiled-is-cast-under-yawgmoths-testament-unasked
              -- proves the payability.
              let usable costed@(way, _) = payableUnder unfolded costed && maybe False (\cost -> admits Nothing unfolded {CandidateCost.cost = cost} way) (underAlternative allowed face (PlayerEffect.permissionAlternative way) unfolded)
                  costedWays = if Foldable.all Foldable.null ways then [] else wayCosts ways
                  asSpell way@(src, grant) = if src == oid then (sid, grant) else way
              permissionUsed <- choosePlayPermission pid sid (fmap (fmap asSpell . fst) (filter usable costedWays))
              let ridersUsed = riders permissionUsed
                  -- CR 601.3: whether that is the card's held permission, whose
                  -- terms the cast then has.
                  usedHeld = underHeldWay castAs permissionUsed
                  -- CR 118.9 / 601.2b: which printed alternative cost was
                  -- paid, bound under Binding.printedAlternativeCost below. No
                  -- permission's alternative is laid over such a candidate
                  -- (underAlternative, CR 118.9a).
                  paidAlternative = foldMap (Map.singleton Binding.printedAlternativeCost . Binding.toAmount) (CandidateCost.printedAlternative chosenCandidate)
                  -- CR 118.8b: how many times each printed optional cost was
                  -- paid, under Binding.optionalCostPaid.
                  paidOptional = Map.fromList (zipWith (\index (_, times) -> (Binding.optionalCostPaid index, Binding.toAmount times)) [0 ..] printedPaid)
                  -- CR 607.2i: which option of each printed cost choice was
                  -- announced, under Binding.additionalCostChosen.
                  paidChoices = Map.fromList (zipWith (\index option -> (Binding.additionalCostChosen index, Binding.toAmount option)) [0 ..] (CandidateCost.printedChoices chosenCandidate))
                  -- CR 118.9: the permission's alternative cost, laid over the
                  -- candidate before its additional costs; `usable` leaves no
                  -- way it refuses, so the fallback is never taken.
                  chosenCost = maybe (CandidateCost.cost chosenCandidate) folded (underAlternative allowed face (PlayerEffect.permissionAlternative permissionUsed) unfolded)
                  -- CR 118.8 / 601.2f: the permission's additional costs join
                  -- the chosen candidate's.
                  unannouncedCost = withPermissionCosts (PlayerEffect.permissionCosts permissionUsed) chosenCost
                  -- CR 601.2f: and its reduction joins the candidate's.
                  chosenReductions = candidateReductions <> PlayerEffect.permissionReductions permissionUsed
                  -- CR 118.14: "to cast spells that way", this permission's alone.
                  waySpending = widerSpending (spendingUnder usedHeld) (PlayerEffect.permissionSpending permissionUsed)
                  -- CR 601.2h: the chosen alternative cost's spend rule, and
                  -- CR 601.2f's total with its {X}, additional costs included.
                  chosenNarrowing = Cost.announcing unannouncedCost (candidateNarrowing sid gs chosenCandidate)
              -- CR 611.2a / 609.4b: whether this is North Star's "one spell",
              -- asked where a row would widen the mana cost the cast pays: the
              -- caster's choice, since a row kept serves a later spell. Of two
              -- such rows the first is used, the two being alike.
              manaCostUsed <- case manaCostPaid face unfolded {CandidateCost.cost = chosenCost} of
                Nothing -> pure Nothing
                Just owed -> do
                  rows <- State.gets (PlayerEffect.manaCostGrants pid sid)
                  case rows of
                    [] -> pure Nothing
                    row : _ -> do
                      decision <- Game.choose (Prompt.OfferedExtra decider pid (ActivePlayerEffect.source row) (ActivePlayerEffect.effect row))
                      pure (if decision == OptionalDecision.Exercises then Just (owed, row) else Nothing)
              let chosenSpending = maybe waySpending (\(owed, _) -> withManaCost owed waySpending) manaCostUsed
              -- CR 702.103b: the announcement has settled on the bestow
              -- candidate, so the spell becomes an Aura enchantment with enchant
              -- creature -- BEFORE CR 601.2c's targets below, which that rule's
              -- own last sentence demands ("its controller must choose a legal
              -- target for that spell as defined by its enchant creature ability
              -- and rule 601.2c").
              Monad.when (castBestowed castFor) (State.modify' (Game.stampBestowed sid))
              -- CR 719.3b: the announcement has settled on the prototype
              -- candidate, so the spell has only its alternative mana cost,
              -- power and toughness -- and, rule 719.3b's second sentence, the
              -- colours of that cost. Stamped beside the bestow record above and
              -- for its reason: CR 601.2c's targets and CR 601.2f's pricing below
              -- both have to read the spell as rule 719.3b left it.
              -- CR 702.140a: the announcement has settled on the mutate
              -- candidate, so the spell is a mutating creature spell and targets
              -- -- BEFORE CR 601.2c's targets below, which is the only place
              -- that target can be chosen.
              Monad.when (castMutating castFor) (State.modify' (stampMutating sid))
              Monad.when (CastAs.prototyped castAs) (State.modify' (Projection.stampPrototyped sid))
              -- CR 601.2b: which keyword's candidate this is, for CR 702.74a's
              -- "if its evoke cost was paid" and CR 702.138b's "escaped".
              -- An evoke is recorded as printed (Keyword.paidAsPrinted).
              State.modify' (\g -> stampCastUsing (fmap (\keyword -> Projection.paidWording (CandidateCost.instanced chosenCandidate) keyword sid g) castFor) sid g)
              State.modify' (stampCastInstance (CandidateCost.instanced chosenCandidate) sid)
              -- CR 400.7g: and, where that keyword was GRANTED rather than
              -- printed, the spell keeps the ability itself. Stamped HERE and not
              -- beside armCastFromGraveyard's replacement below, because CR
              -- 601.2h's payment is the reader that cannot wait: Altar of the
              -- Lost's mana is spendable "only to cast spells with flashback from
              -- a graveyard", and that question is asked of the spell as it is
              -- paid for.
              --
              -- CR 611.2f / 601.2a: so do the keywords player effects give
              -- it as it is cast, which apply from the move on; the payment
              -- below reads convoke off it, and CR 601.2i's event cascade.
              gsChosen <- State.get
              --
              -- CR 400.7h / 613.1f: and so do the keywords the card's own exile
              -- permission gives the spell, where the cast is made under it.
              State.modify' (stampCastGrants (castGrantsOf (if usedHeld then held else []) castFor sid (rowKeywords castAs) gsChosen) sid)
              Monad.unless usedHeld (State.modify' (stampCastCostChanges [] sid))
              -- CR 400.7h: and the rest of the effect that allowed the cast now
              -- names the spell rather than the card. The scenario
              -- memnite-exiled-by-fires-of-mount-doom-is-cast-under-yawgmoths-testament
              -- proves it does not follow a cast made under another permission.
              Monad.when usedHeld (State.modify' (followIntoSpell ownHeld oid sid))
              -- CR 601.2b / 719.3b: the spell's colors once the announcement
              -- above has fixed its characteristics (the prototype stamp), ahead
              -- of CR 601.2g's mana abilities and CR 601.2h's costs
              -- (SpellWasCast.announcedColors).
              announcedColors <- State.gets (PC.colors . Projection.project sid)
              -- CR 601.2b: a count the cost announces beside X -- March of
              -- Wretched Sorrow's "exile any number of black cards" -- is named
              -- here, ahead of X, and bound on the spell under its own slot, so
              -- CR 601.2f's "for each card exiled this way" reads it and every
              -- gate below measures the cost it fixes. The bound is advisory,
              -- Prompt.ChooseX's posture: a count the components cannot pay
              -- reverses the cast at the gate below rather than being clamped.
              -- A withdrawal (CR 734.1) asks nothing further and rewinds the
              -- cast at that gate.
              gsCounting <- State.get
              let announceCount announced slot = case announced of
                    Nothing -> pure Nothing
                    Just named -> do
                      let greatest
                            | Cost.paysManaAmount slot unannouncedCost = affordableAmount chosenModes chosenReductions chosenSpending chosenNarrowing pid sid gsCounting slot unannouncedCost
                            | otherwise = Just . Foldable.maximum $ 0 : countValues pid sid gsCounting (leastX (Just face) unannouncedCost) unannouncedCost slot
                      decision <- Game.choose (Prompt.ChooseX decider pid sid slot 0 greatest)
                      pure $ case decision of
                        XDecision.Announces n -> Just (Map.insert slot n named)
                        XDecision.Withdraws -> Nothing
              announcedCounts <- Foldable.foldlM announceCount (Just Map.empty) (Cost.announcedCounts unannouncedCost)
              let counts = Maybe.fromMaybe Map.empty announcedCounts
                  countWithdrawn = Maybe.isNothing announcedCounts
              State.modify' (bindAnnounced counts sid)
              let chargedCost = Cost.substituteCounts counts unannouncedCost
              -- Re-read, because `gs` above predates the stamp and both CR 601.2c
              -- and CR 601.2f have to be judged on the spell as rule 702.103b
              -- left it -- CR 702.103d's "only its characteristics as modified by
              -- the bestow ability", which CR 118.9d carries onto the total. Every
              -- read below this line takes this board and not `gs`; the payability
              -- filter one step up, which runs before the stamp exists, stamps a
              -- copy of its own per candidate (proposedFor).
              bestowedGs <- State.get
              let -- CR 702.33g/702.113b: the face CR 601.2c reads its slots off,
                  -- each mode's declared targets narrowed to the ones some
                  -- currently-applying clause reads -- trimModeTargetSlotsBy's
                  -- doc has the worked example (Part the Waterveil).
                  faceForTargets = face {Face.spell = trimModal pid sid bestowedGs (Face.spell face)}
                  -- CR 702.96b: the overload candidate's spell "won't require any
                  -- targets", so CR 601.2c announces none -- read off the tag
                  -- stamped one step up rather than off the face, which prints
                  -- the word "target" either way (Parun.Types.Keyword's
                  -- Overload). Parun.Engine.Resolve.Slots.targetSlotsOf drops
                  -- the same slots at CR 608.2b.
                  slots =
                    if Keyword.castOverloaded castFor
                      then Map.empty
                      else
                        -- CR 702.47d: the spliced text's targets are chosen here
                        -- beside the spell's own.
                        Target.announcedSlots pid sid bestowedGs $
                          Map.union
                            (Card.modesTargetSlotsGiven (Projection.enchantOf sid bestowedGs) (maybe False Object.mutating (Game.lookupObject sid bestowedGs)) chosenModes faceForTargets)
                            splicedHere
                  splicedHere = splicedSlots sid bestowedGs
                  -- CR 115.1: with the spliced text's (CR 702.47c).
                  aimRequirements = requirements <> Map.elems splicedHere
                  -- CR 101.1: the ceiling this card's own words put on the value
                  -- about to be announced -- "X can't be greater than the
                  -- greatest toughness among creatures you control". Read HERE
                  -- and once, which is the timing CR 601.2b fixes: the value is
                  -- named at this step and no later rule revisits it, so a
                  -- creature that leaves in response cannot shrink it.
                  --
                  -- Off the FACE being cast less a layer-6 wipe (CR 113.6e,
                  -- Cost.maximumX), printedRestrictionsOk's reading.
                  mCeiling = Cost.maximumX pid sid face bestowedGs
              -- CR 601.2b's announcement is free of the board -- any Natural --
              -- but the player making it is told what the board can pay, and
              -- narrowed to what the card permits. The affordable half rides the
              -- CHOSEN cost, and nothing filters the answer against it: an
              -- unaffordable announcement still reverses the whole cast (#417).
              -- Its least value is CR 101.1's printed floor (leastX).
              --
              -- A withdrawal (CR 734.1) rewinds the cast at the gate below.
              --
              -- CR 601.2b: the player the spell chooses as it is announced
              -- (Face.chosenPlayer), before X, Activate's position for
              -- Bargaining Table's ruling
              -- (docs/decisions/which-opponents-graveyard-spoils-of-wars-x-counts.md);
              -- nobody to choose rejects the cast below, a fence no test
              -- reaches. Then CR 107.3c: an X the face's text defines is read
              -- here and once -- Spoils of War's "as you cast this spell" -- and
              -- is the announcement, which its caster does not get to choose. Nor
              -- is "Choose X" asked (Doomsday Confluence): the number of modes
              -- chosen is the only X there is (Modal.announcedX).
              announcedPlayer <- traverse (\each -> (,) (PlayerSlot.slot each) <$> Players.chooseOne pid sid Nothing (Players.offer pid bestowedGs (PlayerSlot.players each))) (Face.chosenPlayer face)
              let unchosen = Foldable.any (Maybe.isNothing . snd) announcedPlayer
                  defined = Cost.spellDefinedX (sequenceA =<< announcedPlayer) pid sid face bestowedGs
              xAnswer <-
                if Cost.hasVariable chargedCost && not countWithdrawn && not unchosen
                  then maybe (fmap Just (Game.choose (Prompt.ChooseX decider pid sid Binding.variableX (leastX (Just face) chargedCost) (affordableX chosenModes mCeiling chosenReductions chosenSpending chosenNarrowing pid sid bestowedGs chargedCost)))) (pure . Just . XDecision.Announces) (Foldable.asum [defined, Modal.announcedX selection chosenModes])
                  else pure Nothing
              -- CR 107.3c: a defined X stands where the chosen cost left no
              -- {X} to announce, which CR 107.3b's 0 does not override.
              let mAmount = case xAnswer of
                    Just (XDecision.Announces x) -> Just x
                    _ -> defined
                  xWithdrawn = countWithdrawn || xAnswer == Just XDecision.Withdraws
              -- CR 101.1, and CR 101.2 for its direction: the card's sentence
              -- overrides the rule that would otherwise leave X free, and a
              -- "can't" beats the permission. REJECT rather than clamp, which is
              -- this whole step's posture -- CR 601.2 returns the game to before
              -- the casting was proposed rather than choosing a legal value on
              -- the player's behalf.
              --
              -- Asked against the ceiling read BEFORE the prompt, so the answer
              -- is judged against the same board the player was shown.
              let overCeiling = case (mCeiling, mAmount) of
                    (Just c, Just x) -> x > c
                    _ -> False
                  -- The floor's side of the same sentence, rejected the same way.
                  underFloor = maybe False (< leastX (Just face) chargedCost) mAmount
              -- CR 601.2: a step the player cannot comply with makes the casting
              -- illegal and returns the game to before it was proposed. The X just
              -- named is where that can first become true, since every candidate
              -- offered above passed payableCost at SOME X (gateXs) -- usually
              -- CR 601.2b's least, the only value castability can measure before
              -- the announcement exists without searching.
              --
              -- Asked with the same predicate the floor was asked with, so a gate
              -- and an announcement cannot disagree about what a cost is. That
              -- matters beyond tidiness: CR 118.13a's announcement below runs on
              -- this cost, and on a {X}{G/P} (Corrosive Gale) a large enough X
              -- leaves NEITHER of CR 107.4f's two routes payable -- whereupon
              -- Mana.announce would have to invent an offer.
              --
              -- Reject-not-repair: the announcement is NOT clamped to affordableX
              -- (CR 601.2b lets the player name the value freely), it is honoured
              -- and then loses the spell. Reversing here rather than at CR 601.2h's
              -- failed payment costs the player nothing, since everything between
              -- is undone by the same reversal (#56 is the prompts it still owes).
              --
              -- Asked unconditionally rather than only when there is an {X}: for a
              -- cost with none, `announcedAtX` IS the chosen candidate, which buys
              -- one predicate over one cost instead of two spellings of when the
              -- gate applies.
              let announcedAtX = maybe chargedCost (\x -> Cost.substituteX x chargedCost) mAmount
                  -- CR 107.3b: the X bound on the spell from here on, which is 0
                  -- where the face's mana cost has an {X} and the chosen cost left
                  -- none to announce, so its flash window, its targets' bound and
                  -- a Filter measuring against X at resolution
                  -- (Operand.AmountInSlot) all read a number. The scenarios
                  -- silver-scrutiny-is-cast-free-*, stir-the-grave-cast-free-* and
                  -- mind-into-matter-cast-free-* prove each.
                  -- aimedSets' read below is a fence: it only picks the mana routes
                  -- offered, and no test pays a hybrid or Phyrexian cost lacking {X}
                  -- for a face with one.
                  boundX = case mAmount of
                    Nothing | Cost.hasVariable (Cost.Type.MkCost (Face.manaCost face) []) -> Just 0
                    _ -> mAmount
                  announcedX = Binding.fromChoices Map.empty boundX Seq.empty
                  -- CR 601.2e / 202.3e: the spell's mana value with X announced,
                  -- read off the stack incarnation as CR 601.2c's record will
                  -- stamp it. PlayerEffect.choiceCouldEscape let the cast
                  -- BEGIN; this is where the chosen X is judged, against Void
                  -- Winnower's prohibition and Serra Paragon's permission
                  -- alike, and PlayerEffect.choiceCouldApply's flash window
                  -- with them.
                  --
                  -- The payability gate and the announcement below read the same
                  -- board, so a cost modifier naming a mana value sees the X the
                  -- CR 601.2f total will.
                  withX o = o {Object.bindings = Map.union announcedX (Object.bindings o)}
                  announcedBoard = bestowedGs {GameState.objects = Map.adjust withX sid (GameState.objects bestowedGs)}
                  -- CR 611.3d: the ability it is cast for, where a static
                  -- ability grants it, by the announced X's mana value among
                  -- the rest. Read here, since a cost of this cast may take the
                  -- granter away, and stored with the permission's rider below.
                  castForGranted = Event.castForGrant castFor (CandidateCost.instanced chosenCandidate) sid gsChosen {GameState.objects = Map.adjust withX sid (GameState.objects gsChosen)}
                  -- The board's reads, one gather each for every reader of
                  -- them below (#9713).
                  announcedReads@(MkProposalReads _ announcedSpell _) = proposalReads pid sid announcedBoard
                  -- CR 601.3d: the chosen candidate's window re-asked of the
                  -- spell with X announced, on the board Cost.withFlashPermission
                  -- asked it of as the cast began, the card now on the stack
                  -- and its optional costs declared (CR 601.2b).
                  -- One naming a target slot waits for CR 601.2c's targets.
                  holdsAimedAt aiming = ActivationRestriction.onlyIfHolds aiming pid sid announcedBoard
                  lapsed = maybe False (\condition -> not (Cost.namesTargetSlot sid announcedBoard condition || holdsAimedAt Map.empty condition)) (CandidateCost.windowIf chosenCandidate)
                  refused = case mAmount of
                    Nothing -> lapsed && refusedWith 0
                    Just x -> refusedWith x
                  refusedWith x = maybe False (refusedAt chosenCandidate permissionUsed lapsed x) (Filter.manaValue (Projection.viewOfObject sid announcedBoard))
              if xWithdrawn || unchosen || overCeiling || underFloor || refused || not (payableCost (const id) (Just chosenModes) Nothing chosenReductions chosenSpending chosenNarrowing announcedReads pid sid announcedBoard announcedAtX)
                then reject
                else do
                  -- CR 601.2b's own order puts the hybrid and Phyrexian
                  -- announcements AFTER the value of X and before CR 601.2c's
                  -- targets; CR 118.13a is what forbids deferring them to payment
                  -- time.
                  --
                  -- Cost.totalManas is handed in so that the routes offered are the
                  -- ones CR 601.2f's total can pay -- the same adjusted cost
                  -- payableCost gated this cast on, read from the same
                  -- `announcedBoard` the total below is. Under CR 702.51b's, CR
                  -- 702.66b's and CR 702.126b's substitutes as well, for the reason
                  -- Cost.substitutedManas gives: the gate counts them, so an
                  -- announcement that did not would find no payable half on a
                  -- spell convoke alone can pay.
                  --
                  -- CR 601.2f's additional components are on the cost by this
                  -- point (Cost.plusComponents), which is what payableCost
                  -- measured and what Cost.pay will charge -- Activate's own
                  -- announcement says why it matters to the announcement itself:
                  -- a Phyrexian symbol offered without the added "Sacrifice a
                  -- Swamp" in view would be offered against a board that has one
                  -- Swamp too many. CR 702.132a's assisting player likewise
                  -- (Cost.assistable), which payableCost counts: the scenario
                  -- yume-chronicler-of-valor-offers-both-halves-of-a-hybrid-symbol-a-helper-makes-payable
                  -- proves it.
                  --
                  -- No targets yet, so an adjustment reading them
                  -- (Cost.readsTargets) is totalled under every aiming CR
                  -- 601.2c could still make, payableCostAt's search, and a
                  -- route is offered when SOME aiming pays it: measured with no
                  -- targets, Hinata, Dawn-Crowned's reduction would hide a mana
                  -- route the payer is entitled to. Parun.ManaSymbolSpec's "CR
                  -- 601.2f Dismember under Hinata offers both mana routes" proves
                  -- it.
                  let aimedSets = Target.legalSets StackObjectKind.Spell Nothing aimRequirements (Just pid) False announcedX sid slots announcedBoard
                      gatheredFor targets = CostAdjustments.Engine.plusReductions chosenReductions (Cost.spellAdjustments announcedSpell announcedAtX targets pid sid announcedBoard)
                      gathered = gatheredFor Map.empty
                      -- Merged by value: aimings counting alike total alike. The
                      -- empty aiming is among them only where every slot may take
                      -- none: under Kopala, Warden of Waves it is the CHEAPEST
                      -- total, so offering its routes would offer a half no legal
                      -- aiming pays. Parun.ManaSymbolSpec's "CR 601.2c Dismember at
                      -- a Merfolk under Kopala is priced with its target" proves it.
                      aimed = Set.toList . Set.fromList $ fmap gatheredFor (Target.aimingsBy Cost.aimedReferent (Cost.aimingKey (Cost.spellSentences pid sid announcedBoard) pid sid announcedBoard announcedAtX) (Target.aimingRanges Nothing (Just pid) sid (Just (Maybe.fromMaybe 0 mAmount)) slots aimedSets announcedBoard) aimedSets)
                      aimedGathers
                        | Cost.readsTargets announcedSpell pid sid announcedBoard && not (Foldable.null aimed) = aimed
                        | otherwise = [gathered]
                      -- CR 601.2h's confined X (Cost.confineX), so the routes
                      -- offered are the ones the gate measured. A FENCE:
                      -- Scryfall `o:"mana on X" is:hybrid` and `is:phyrexian`,
                      -- 2026-10-24, no hit, so no announcement here has a
                      -- choice the confinement could change.
                      confinement = xConfinement announcedSpell sid announcedBoard
                      routeTotals mana = Foldable.concatMap (\g -> fmap snd (Cost.resolvedTotals confinement (Maybe.fromMaybe 0 mAmount) g mana)) aimedGathers
                  let totalledCost = Cost.plusComponents gathered announcedAtX
                      assistedTotal = Cost.assistable announcedSpell (PaymentSubject.Casting sid chosenNarrowing) pid sid announcedBoard
                  (announcedCost, announcedSpending, phyrexianLifePaid) <- Cost.announce (PaymentSubject.Casting sid chosenNarrowing) chosenSpending pid sid (Cost.substitutedManas (Cost.manaSubstitutions announcedSpell (Cost.Type.components totalledCost) Map.empty pid sid (Cost.asItStands announcedBoard)) (foldMap assistedTotal . routeTotals)) totalledCost
                  -- CR 400.7d's cost record, stamped on the SPELL and carried
                  -- onto the permanent it becomes by
                  -- Parun.Engine.Event.Core.changeZoneAttaching, `Object.paidCosts`'s
                  -- route exactly. Rule 702.150a's compleated is the one reader.
                  State.modify' (\st -> st {GameState.objects = Map.adjust (\o -> o {Object.phyrexianLifePaid = phyrexianLifePaid}) sid (GameState.objects st)})
                  -- CR 601.2c, and the spell is on the stack for it: `bestowedGs`
                  -- is the same post-move board every step above read, so a "target
                  -- spell" slot draws from the pool CR 601.2a built -- with this
                  -- spell in it, and CR 115.5 taking it back out.
                  --
                  -- SEEDED WITH CR 601.2b's X, which is what makes it a binding
                  -- rather than a separate argument: a slot's own CR 202.3 computed
                  -- bound may read it (Stir the Grave's "mana value X or less"),
                  -- and the value exists by now because rule 601.2b announces the
                  -- variable before this step. That is why this binding sits HERE
                  -- rather than beside `slots` above, where it used to. With it
                  -- go the printed optional costs' counts (paidOptional), also
                  -- announced at CR 601.2b, which a computed count reads:
                  -- Primitive Justice's "for each additional {1}{R} you paid,
                  -- destroy another target artifact", proved by its scenarios
                  -- under data/scenarios/. Nothing else is seeded: no target has
                  -- been chosen yet, and the modes are not a target slot's to
                  -- read.
                  --
                  -- Binding.fromChoices is the same writer CR 601.2c's record
                  -- stamps the object with below, so the offer and the
                  -- announcement's record cannot spell one X two ways -- which
                  -- is what makes CR 608.2b's re-check (Target.stillLegalAmong, off
                  -- Object.bindings) re-derive the same set.
                  --
                  -- The COUNT reads the same announcement through its own
                  -- argument two lines down (SlotCount.at); the bound reads it
                  -- through the seed.
                  --
                  -- The SAME seed reaches the joint check below, which re-derives
                  -- every jointly judged slot: a slot that both reads a sibling
                  -- and names such a bound would otherwise be offered against the
                  -- announced X and re-judged against no X at all, and CR 601.2e
                  -- would reverse a casting rule 601.2c allows. Parun.TargetSpec's
                  -- "CR 601.2c the joint check re-derives a jointly judged slot
                  -- against the announced X" is what proves the two agree.
                  let seed = Map.union paidOptional announcedX
                      -- CR 702.16b: on the announced board, so protection from a mana
                      -- value reads the X (CR 202.3e). The scenario
                      -- rebbec-protects-your-artifacts-from-each-mana-value-among-your-artifacts
                      -- proves it.
                      -- The joint check below reads the same board: a FENCE,
                      -- since a lone slot is judged against `sets`.
                      sets = Target.legalSets StackObjectKind.Spell Nothing aimRequirements (Just pid) False seed sid slots announcedBoard
                  (chosen, drawn, seats) <- Target.chooseTargets Nothing pid sid sid seed (Maybe.fromMaybe 0 mAmount) slots sets
                  -- CR 601.2e: a cast only its own flash permission let begin
                  -- is illegal at targets that do not meet its condition.
                  let missed = maybe False (not . holdsAimedAt chosen) (windowAt chosenCandidate)
                  if missed || not (Target.selectionLegal StackObjectKind.Spell Nothing aimRequirements (Just pid) seed sid (Maybe.fromMaybe 0 mAmount) slots sets chosen announcedBoard)
                    then reject
                    else do
                      Target.announceChosenSubtype pid sid slots chosen
                      -- CR 601.2d: the division among the targets just fixed.
                      announcedDivisions <- Target.announceDivision Nothing pid sid sid seed slots seats chosen
                      case announcedDivisions of
                        Nothing -> reject
                        Just divisions -> do
                          -- CR 601.2c's RECORD, stamped on `sid` itself -- the
                          -- incarnation CR 601.2a put on the stack, rather than
                          -- whatever is on top of it now -- and written before CR
                          -- 601.2f prices the spell, not after CR 601.2h pays for
                          -- it. A cost's criterion may name a target ("a creature
                          -- other than the target", Synthetic Spiteful Rite), which
                          -- Cost.announcedSlots reads off this object; a cost
                          -- adjustment reads the targets from `chosen` instead
                          -- (Cost.spellAdjustments). Activate.activateAbility stamps at the same
                          -- step. Nothing is lost by stamping early: `reject`
                          -- rewinds this write with everything else, back to
                          -- `before`, which never held them.
                          --
                          -- CR 109.5: "The words 'you' and 'your' on an object
                          -- refer to the object's controller, its would-be
                          -- controller (if a player is attempting to play, cast,
                          -- or activate it)". `pid` is both here -- the caster is
                          -- the spell's controller -- so the slot is stamped
                          -- alongside the chosen targets, as
                          -- Activate.activateAbility does for CR 109.5's
                          -- activated-ability sentence and Engine.placeBorne for
                          -- its triggered-ability one. Char's "and 2 damage to
                          -- you" is what reads it (Parun.CastSpec's Char case).
                          --
                          -- CR 201.5 alongside it: "text that refers to the object
                          -- it's on by name means just that particular object", and
                          -- CR 608.2 resolves a spell's instructions against the
                          -- object on the stack -- so Chronomantic Escape's "exile
                          -- Chronomantic Escape with three time counters on it" is a
                          -- read of the same reserved slot CR 113.7a gives an
                          -- ability. `sid` is CR 601.2a's incarnation, which is what
                          -- resolves, so the slot names the spell itself rather than
                          -- the card it was cast from (CR 400.7 having deleted that
                          -- id). Stamped for EVERY spell, as `you` is: rule 201.5
                          -- attaches no condition, and CardSpec's dataflow lint
                          -- subtracts the reserved name rather than having a card
                          -- declare it. The copy stamp carryCopyIntoSpell laid on
                          -- is kept.
                          State.modify'
                            ( \g ->
                                g
                                  { GameState.objects =
                                      Map.adjust
                                        (\o -> o {Object.bindings = Map.union (Binding.copyStamps (Object.bindings o)) (stampChooser (Binding.setAnnouncedTargets chosen (Binding.setYou pid (Binding.setTriggerSource sid (Target.stampChoosers slots seats (Target.stampDefendingPlayers sid slots chosen g (Map.unions [paidAlternative, paidOptional, paidChoices, Binding.fromAnnounced counts, Binding.setDivisions divisions (Binding.fromChoices chosen boundX chosenModes)])))))))})
                                        sid
                                        (GameState.objects g)
                                  }
                            )
                          -- CR 601.2b then 601.2f: X substituted and the Phyrexian
                          -- symbols announced above, then the total cost. A criterion
                          -- is read against the spell's STACK incarnation, the
                          -- projection CR 601.2f's total is owed. Not the same
                          -- projection castable measured -- that one read `oid` in a
                          -- hand, this reads `sid` on the stack -- but provably the
                          -- same HALF, since asProposed stamped both.
                          --
                          -- CR 118.7e: a reduction written with a hybrid mana
                          -- symbol has its half chosen "at the time the cost
                          -- reduction is applied", which is this step and not CR
                          -- 601.2b's announcement above. The answers arrive as the
                          -- adjustments themselves, so `totalWith` applies exactly
                          -- what was chosen; `payableCost` gated the cast on some
                          -- resolution paying, so the answer given here can be a
                          -- worse one -- CR 118.7e attaches no condition to the
                          -- choice, and CR 601.2h's failed payment is what `reject`
                          -- below answers with.
                          --
                          -- CR 601.2f's ORDER of the reductions is asked at the same
                          -- seam. A SPELL can observe it: no spell reduction in the
                          -- pool states a floor, but two can still disagree about CR
                          -- 101.1's coloured-mana confinement, and Edgewalker beside
                          -- an unconfined typed reducer reaches two totals on one
                          -- Cleric spell (Parun.PlayerEffectSpec's
                          -- MixedConfinementReductions). `announcedCost` goes in
                          -- because the order is chosen against the cost it will be
                          -- applied to.
                          --
                          -- CR 601.2f's LOCK: `paidCost` is determined here, once,
                          -- and handed to Cost.pay as a VALUE -- so an effect that
                          -- would change the total after this line, including the
                          -- cost's own additional cost eating the reducer that
                          -- produced it, does nothing. data/scenarios/cost's Altar's
                          -- Reap cases are the proof (Baral pays the sacrifice, and
                          -- the Reap still costs {B}).
                          pricedGs <- State.get
                          -- CR 601.2c's targets are fixed by now, so an adjustment
                          -- reading them (Bury in Books, Hinata) is asked here.
                          (adjustments, chosenTotal) <- Cost.announceTotal confinement (Maybe.fromMaybe 0 mAmount) pid sid pricedGs announcedCost (CostAdjustments.Engine.plusReductions chosenReductions (Cost.spellAdjustments (Cost.asSpellProjected pid sid pricedGs) announcedCost {Cost.Type.mana = Cost.Type.mana announcedAtX} chosen pid sid pricedGs))
                          -- CR 601.2f's "plus all additional costs", gathered NOW
                          -- that the targets are fixed, where `gathered` at CR
                          -- 601.2b above could not see them: a component read off
                          -- the targets (Terror of the Peaks' "spells ... that
                          -- target this creature cost an additional 3 life") is
                          -- this step's. `announcedCost`'s components are
                          -- `announcedAtX`'s plus the early gather's plus CR
                          -- 107.4f's life for the Phyrexian symbols Cost.announce
                          -- settled; the middle term is swapped for the target-fixed
                          -- gather and the announcement's own suffix kept, so a
                          -- component that stopped matching once the targets were
                          -- fixed is dropped as well as one that started. The MANA
                          -- is `announcedCost`'s throughout: CR 118.13a made those
                          -- choices at 601.2b and nothing here reopens them.
                          let lateCost = Cost.plusComponents adjustments announcedAtX
                              announcedSuffix = Cost.Type.components announcedCost \\ Cost.Type.components (Cost.plusComponents gathered announcedAtX)
                              -- CR 601.2f: a computed amount (Urgent Necropsy's
                              -- evidence) is read off the targets just chosen and
                              -- locked in here, before any of it is paid, per its
                              -- ruling. A fence: the payment reads the same slots,
                              -- and no board changes a target's mana value mid-payment.
                              totalledPaid = Cost.totalWith adjustments announcedCost {Cost.Type.components = Cost.Type.components lateCost <> announcedSuffix}
                              -- CR 601.2h's "Spend only black mana on X": the
                              -- total chosen with the adjustments, confined
                              -- (Cost.confineX).
                              confinedPaid = totalledPaid {Cost.Type.mana = chosenTotal}
                              paidCost = Cost.fixComputedIn chosen pricedGs confinedPaid
                          -- CR 702.51b / 702.66b / 702.126b: convoke, delve and
                          -- improvise apply once the total cost is determined, so the
                          -- offer is handed to the payment rather than made here --
                          -- CR 601.2g's mana window opens first, and the payer is
                          -- asked once it closes (Cost.paySubstituting). The list is
                          -- the same one the gate above measured.
                          -- CR 702.132a: assist. The caster chooses another player
                          -- and that player's mana window runs HERE, before CR
                          -- 601.2g's own window below -- which is the order rule
                          -- 702.132a states -- and their payment rides the
                          -- substitution hook, which `payManaWindow` runs once both
                          -- windows have shut and before a symbol is spent. That
                          -- seam is rule 702.132a's "before you begin to pay the
                          -- total cost" word for word.
                          --
                          -- AHEAD of CR 702.51b's substitution in the composition:
                          -- convoke, delve and improvise are ways the caster pays,
                          -- and the chosen player pays before the caster begins to.
                          -- data/scenarios/cost's
                          -- cr-702-132a-the-chosen-player-pays-before-teval-s-delve-covers-the-rest
                          -- proves it.
                          assist <- Cost.offerAssist perform (PaymentSubject.Casting sid chosenNarrowing) pid sid paidCost
                          let assisting c = do
                                assisted <- maybe (pure c) (\(h, _) -> Cost.payAssist h (PaymentSubject.Casting sid chosenNarrowing) sid c) assist
                                Cost.announceSubstitutions substituting pid sid assisted
                              -- CR 734.1: a decline in the window rewinds the
                              -- cast only where neither could still pay
                              -- (Prompt.ChooseManaSource).
                              follows g = Maybe.isJust assist || Cost.substitutesOffered substituting pid sid paidCost g
                              -- CR 601.3 / 118.9: whose permission and whose
                              -- alternative cost this cast uses, recorded only
                              -- once it is cast (CR 601.2i).
                              granters = Set.fromList (foldMap (pure . fst) permissionUsed <> foldMap (pure . fst) (CandidateCost.spends chosenCandidate))
                              -- CR 607.2i: the components other effects' costs
                              -- lent this cast, a permission's and CR 601.2f's
                              -- additions among them.
                              lent =
                                Cost.lentAt
                                  (Cost.lentBy sid pricedGs unfolded paid <> PlayerEffect.permissionCosts permissionUsed)
                                  (Cost.Type.components announcedAtX)
                                  <> repeat True
                              -- The spell's keywords on the board each is asked on,
                              -- which a mana ability in CR 601.2g's window may change.
                              substituting components named p o g =
                                Cost.withoutSpending (PaymentSubject.Casting sid chosenNarrowing) named p o paidCost {Cost.Type.components = components} g
                                  . Cost.manaSubstitutions (Cost.asSpellProjected p o g) components named p o (Cost.asItStands g)
                          (payment, substitutedBindings, manaPayment) <- Cost.paySubstituting (const False) perform before (foldMap (pure . snd) assist) PaymentMoment.OutsideResolution (PaymentSubject.Casting sid chosenNarrowing) (Just sid) announcedSpending pid sid assisting follows granters lent paidCost
                          case payment of
                            -- CR 601.2h: the payment failed, so the cast is illegal
                            -- and CR 734.1 reverses it -- which is what takes the
                            -- spell back off the stack. The payment did that back to
                            -- `before`, keeping what each payer chose to keep of
                            -- their mana window, so there is nothing left to undo
                            -- here.
                            Payment.Unpaid -> Game.noteUndoing pid Undoing.UnpaidCost
                            -- WHICH of the candidate costs was paid is `castFor`
                            -- above, stamped on the spell as Object.castUsing. CR
                            -- 702.34a asks as the cast completes, and
                            -- armCastFromGraveyard turns the answer into a
                            -- replacement effect that outlives it. CR 702.33d's
                            -- kicker designation is a different record -- it says an
                            -- additional cost was announced, never which candidate
                            -- carried it.
                            Payment.Paid bound -> do
                              -- CR 601.2h: the slots the PAYMENT bound -- the card
                              -- a RevealCardsFromHand component showed -- folded
                              -- onto the spell, so "the revealed card's mana value"
                              -- has a name to read at resolution (Living Destiny).
                              -- After the payment because that is when the payment
                              -- knows them, and onto the SPELL because that is the
                              -- object whose effects read it,
                              -- Parun.Engine.Activate's route one carrier over. CR
                              -- 118.12's payment during a resolution is folded the
                              -- same way (Parun.Engine.Resolve.Common.foldPaid).
                              -- CR 702.119c: the emerge cost's own sacrifice is
                              -- named apart from the rest of the payment's.
                              let emerged = foldMap (Binding.paidObjects Binding.emergeSacrifice . Set.singleton . Recipient.ToObject) (Cost.emergeVictim chosenCandidate)
                              State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setPaid (Map.union emerged bound) (Object.bindings o)}) sid (GameState.objects g)})
                              -- CR 107.3 / 601.2h: which of the spent mana paid X
                              -- (Object.manaSpentOnX), split off the total as
                              -- confineX split it.
                              Cost.recordXShares manaPayment pid sid (Slots.hasRead StaticRead.ReadsManaSpentOnX (Card.allEffects face)) (Cost.chosenSplit chosenTotal =<< (Cost.splitX confinement <$> mAmount <*> pure adjustments <*> Cost.Type.mana announcedCost <*> Cost.Type.mana totalledPaid))
                              -- CR 702.51c: the creatures tapped to pay for mana in
                              -- this spell's total cost convoked it, so the relation
                              -- is recorded at the payment and a spell that is
                              -- countered still leaves it behind -- Activate's
                              -- GameEvent.Crewed and for its reason. A case on the
                              -- rule-702 substitute (Cost.convokes), never on an
                              -- effect.
                              --
                              -- Off the CONVOKING substitutes' own bindings
                              -- (Cost.paySubstituting): the payment's own leave
                              -- every substitute out, and an artifact tapped for
                              -- improvise is no convoker.
                              let convokers = Set.fromList (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Map.lookup Binding.tappedPermanent (Binding.targetsOf substitutedBindings))))
                              Monad.unless
                                (Set.null convokers)
                                ( State.modify'
                                    ( Event.recordEvent
                                        ( GameEvent.Convoked
                                            Convoking.MkConvoking
                                              { Convoking.spell = sid,
                                                Convoking.convokedBy = convokers
                                              }
                                        )
                                    )
                                )
                              -- CR 707.10: onto the spell too, where its text
                              -- reads them, so a copy of it carries them
                              -- (Binding.convokers).
                              let readsConvokers = Foldable.any (Map.member Binding.convokers . Slots.modeSlots) (Modal.sharedMode (Face.spell face) Seq.<| Modal.Type.modes (Face.spell face))
                              Monad.when
                                (readsConvokers && not (Set.null convokers))
                                (State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setPaid (Binding.paidObjects Binding.convokers (Set.map Recipient.ToObject convokers)) (Object.bindings o)}) sid (GameState.objects g)}))
                              -- CR 601.2h: each permanent a keyword's optional
                              -- cost tapped became tapped to pay that cost (Agent
                              -- Maria Hill's teamwork), recorded at the payment for
                              -- the convoke record's reason. A case on the rule-702
                              -- keyword's minted cost, never on an effect; teamwork is
                              -- the one optional cost carrying TapForTotalPower, so
                              -- that slot's set is its tappers alone.
                              paidKeywords <- State.gets (maybe Map.empty Object.paidCosts . Game.lookupObject sid)
                              let tapsForTotalPower component = case component of
                                    CostComponent.TapForTotalPower payload -> TapForTotalPower.act payload == TotalPowerAct.Tap
                                    _ -> False
                                  tappingFamilies =
                                    Set.fromList
                                      ( do
                                          (keyword, perInstance) <- Map.toList paidKeywords
                                          Monad.guard (Foldable.sum perInstance > 0)
                                          Just optional <- [Keyword.optionalCost keyword]
                                          Monad.guard (Foldable.any tapsForTotalPower (Cost.Type.components (OptionalCost.cost optional)))
                                          Just family <- [Keyword.familyOf keyword]
                                          pure family
                                      )
                                  tappedToPay = Set.fromList (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Map.lookup Binding.tappedForTotalPower (Binding.targetsOf bound))))
                              Cost.recordTapsToPay sid (fmap Just (Set.toAscList tappingFamilies)) tappedToPay
                              -- CR 601.2i / 611.3d: the permission's rider is an
                              -- effect that modifies the spell as it is cast, so it
                              -- is stored before the event below snapshots the spell.
                              -- Nothing past the convoke record rejects.
                              State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.continuousEffects = castForGranted <> ridersUsed <> StoredEffects.continuousEffects (GameState.stored g)}})
                              -- CR 614.1d: so is its entry rider, as a row naming the
                              -- spell.
                              State.modify' (installPermissionEntry pid permissionUsed sid)
                              -- CR 614.1d: and each paid optional addition's
                              -- entry counters (Chorus of the Conclave).
                              State.modify' (installAdditionEntries pid (CandidateCost.entersWith chosenCandidate) sid)
                              -- CR 614.1a: and its exile rider, likewise.
                              State.modify' (installPermissionExile pid permissionUsed sid)
                              -- CR 205.1b: and its added creature types, as effects
                              -- naming the spell.
                              State.modify' (installPermissionTypes permissionUsed sid)
                              -- CR 400.7h: and, made under the card's own
                              -- permission, that permission's.
                              Monad.when usedHeld (State.modify' (installSpellEntry pid ownHeld sid))
                              -- CR 702.33h: for each sticker kicker paid, the caster
                              -- gets {TK}, then may put a sticker on the spell, which
                              -- CR 123.3b allows only on a spell they own (Sticker.place).
                              -- Before CR 601.2i's event, so a cast trigger sees it
                              -- (Wicker Picker's ruling).
                              stickerKicks <-
                                State.gets
                                  ( maybe
                                      0
                                      ( \o ->
                                          Foldable.sum
                                            ( do
                                                (Keyword.Type.StickerKicker {}, n) <- Map.toList (Object.paidCosts o)
                                                pure (Foldable.sum n)
                                            )
                                      )
                                      . Game.lookupObject sid
                                  )
                              Foldable.for_ [1 .. stickerKicks] $ \_ -> do
                                Event.putPlayerCounters [(pid, Map.singleton (CounterCause.ByPayment pid) (Map.singleton PlayerCounterKind.Ticket 1))]
                                Monad.void (Sticker.place True pid sid (Set.fromList [minBound .. maxBound]) Nothing False)
                              -- CR 700.14: the mana each payer spent, against their
                              -- own running total, recorded at the payment as the
                              -- convoke record is. The spell's record holds both
                              -- payers' (CR 400.7d), so an assisting player's is what
                              -- the caster's own payment leaves of it, and is their
                              -- own expend (CR 702.132a,
                              -- docs/decisions/mana-paid-through-assist-is-the-helpers-expend.md).
                              spentInAll <- State.gets (maybe 0 (Natural.length . Mana.Type.unwrap . Object.manaSpent) . Game.lookupObject sid)
                              let own = foldMap ManaPayment.units manaPayment
                                  assisted = foldMap (\(helper, _) -> [(helper, Natural.minusSaturating spentInAll (Natural.length own))]) assist
                              Foldable.for_ (assisted <> [(pid, Natural.length own)]) $ \(payer, spentNow) -> Monad.when (spentNow > 0) $ do
                                priorTotal <- State.gets (\y -> Game.manaExpendedThisTurn y payer)
                                State.modify' (Event.recordEvent (GameEvent.Expended Expended.MkExpended {Expended.player = payer, Expended.spell = sid, Expended.before = priorTotal, Expended.after = priorTotal + spentNow}))
                              -- CR 601.2i: the spell has been cast. Emitted AFTER the
                              -- last step that can fail, so a rejected announcement
                              -- records nothing.
                              --
                              -- `sid` is the spell -- the incarnation CR 601.2a put
                              -- on the stack, which is what a "whenever you cast a
                              -- [type] spell" trigger reads its characteristics off
                              -- (TriggerCondition.SpellCast).
                              --
                              -- The snapshot is projected off the SAME state the
                              -- event is appended to, and taken here rather than
                              -- left to a reader for GameEvent.Moved's reason: by
                              -- the time a look-back count folds the log, `sid` has
                              -- resolved or been countered and the projection would
                              -- have nothing to read. CR 601.2i has already applied
                              -- the effects that modify the spell as it is cast, so
                              -- this records what became cast.
                              --
                              -- `castFrom` is the zone CR 601.2a moved the card out
                              -- of, captured before the move for the reason its own
                              -- binding above gives; a "whenever you cast ... from
                              -- your hand" trigger reads it off the event, since CR
                              -- 400.7 left `sid` no memory of it.
                              -- CR 601.2i: the board the spell's "as you cast
                              -- this spell" quantities read, once the cast is
                              -- finished.
                              State.modify' (fileCastBoard sid)
                              -- CR 601.2c's object targets, snapshotted off
                              -- `pricedGs`, the board they were fixed on, so a cost
                              -- that sacrificed one still leaves it recorded as it
                              -- was (ActivationRestriction.logActivation's posture).
                              let aimedAt = Maybe.mapMaybe (\target -> Projection.objectSnapshot target pricedGs) (Set.toList (Set.fromList (Foldable.concatMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) (Map.elems chosen))))
                              State.modify' (\g -> let pc = Projection.project sid g in Event.recordEvent (GameEvent.SpellCast (SpellWasCast.MkSpellWasCast pid sid pc announcedColors castFrom (Object.castFromPileOf =<< Game.lookupObject sid g) (Object.castUsing =<< Game.lookupObject sid g) (maybe Map.empty Object.paidCosts (Game.lookupObject sid g)) (Projection.lapsedGrantsOf (Projection.fullView g) pc sid g) (exileLinkLeaving oid before) aimedAt (fmap fst permissionUsed) (maybe (Mana.Type.MkMana []) Object.manaSpent (Game.lookupObject sid g)) (maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject sid g)))) g)
                              -- CR 106.6: the delayed abilities on the mana spent to
                              -- cast it trigger, judged on the board it became cast on.
                              State.modify' (Cost.armSpentOnSpell pid (fmap fst assist) manaPayment sid)
                              -- CR 611.2a: the durations this cast ends (Soul
                              -- Sculptor's), off the spell as it became cast.
                              State.modify' (Expiry.sweep (Expiry.Cast oid sid))
                              -- CR 601.2a / 400.7h: the card was played, under the
                              -- id it had before the move and the spell's.
                              State.modify' (\g -> g {GameState.cardsPlayed = Map.insert sid pid (Map.insert oid pid (GameState.cardsPlayed g))})
                              -- CR 723.3c's last sentence: "that permanent loses the
                              -- prepared designation AT THE TIME THE SPELL BECOMES
                              -- CAST (see rule 601.2i)". So it is here, beside rule
                              -- 601.2i's own event and after the last step that can
                              -- reject -- a proposal the game returned from was never
                              -- a cast and must not unprepare anything. The copy is
                              -- already off in the stack by now, which is why the id
                              -- comes from `preparedFor` above rather than from `sid`.
                              Foldable.traverse_ Prepare.unprepare preparedFor
                              -- CR 611.2a: the rows this cast spends, for the
                              -- event's own reason -- nothing past this line rejects.
                              State.modify' (PlayerEffect.consume (spent castAs <> foldMap (pure . snd) manaCostUsed))
                              -- CR 603.7g: the delayed ability the permission this
                              -- cast used creates, there for the same reason.
                              Foldable.traverse_ (State.modify' . armCastUnder pid sid) (CandidateCost.arms chosenCandidate)
                              -- CR 611.2c: and the spell that used them is "that
                              -- spell" to the rows their sources installed beside
                              -- them (Savage Summoning), for the same reason.
                              State.modify' (bindUser (spent castAs) sid)
                              -- CR 601.3: the budgeted permission this cast
                              -- spends, for the line above's reason -- nothing past
                              -- here rejects, and CR 734.1's reversal restores the
                              -- whole field (Parun.Engine.Reversal).
                              State.modify' (PlayerEffect.spendCastPermission pid (PlayerEffect.permissionSpent permissionUsed))
                              -- CR 118.9: and the budgeted grant whose cost it
                              -- paid, for the same reason.
                              State.modify' (PlayerEffect.spendFreeCast (CandidateCost.spends chosenCandidate))
                              -- CR 601.3: and a cast made under the card's own held
                              -- permission spends that permission's budget, for the
                              -- same reason.
                              Monad.when usedHeld (spendPlayBudget pid sid ownHeld)
                              -- CR 601.2c: each chosen object became a target of this
                              -- spell, which is what CR 702.21a's ward watches. Here
                              -- rather than beside `chosen` above for CR 601.2i's
                              -- reason one line up -- everything between the two can
                              -- still reject the cast and rewind, and rule 601.2c
                              -- holds the trigger off the stack "until the spell has
                              -- finished being cast" anyway. The board it samples
                              -- is `pricedGs`, taken before CR 601.2g/h's payment.
                              Event.becameTarget pricedGs sid StackObjectKind.Spell pid Nothing (Target.playerChose slots chosen) chosen
                              -- A FENCE: no spell in the pool aims at random as it
                              -- is cast.
                              Event.selectedAtRandom pricedGs (Target.drewTargets slots seats chosen)
                              -- CR 700.13: and casting it may be a crime.
                              Event.committedCrime pricedGs sid pid chosen
                              -- CR 406.4: a target drawn out of a face-down
                              -- pile is revealed only now the cost is paid
                              -- (docs/synthetic-readings/whether-a-target-drawn-out-of-a-face-down-pile-is-revealed.md),
                              -- for CR 701.20a's brief time: none of its
                              -- extensions covers a target.
                              Foldable.traverse_ (Event.reveal RevealCause.Ordinary pid) drawn
                              Monad.when (castFrom == Just Zone.Graveyard) (armCastFromGraveyard pid keywordsBefore (CastAs.permittedBy castAs Applicative.<|> castFor) sid)
                              -- CR 903.8: the cast is now announced, so this is a
                              -- previous cast of it from the command zone
                              -- for every later one. Here rather than at CR 601.2a's
                              -- move, because everything above this line can still
                              -- reject the cast and rewind to `before` -- a proposal
                              -- the game returned from was never a cast (CR 601.2),
                              -- and must not make the next one dearer.
                              --
                              -- Counted for the CASTER, who by
                              -- Commander.canCastFromCommandZone is also the owner:
                              -- rule 903.8 lets nobody else cast it from there.
                              --
                              -- Counted against `sid`, the spell CR 601.2a moved to
                              -- the stack: rule 903.8's count of previous casts of
                              -- IT is per commander (CR 702.124d), and the printing
                              -- the designation names rides Source.OfCard across CR
                              -- 400.7's fresh id.
                              Monad.when (castFrom == Just Zone.Command) (State.modify' (Commander.recordCast pid sid))
                              -- CR 121.8: the spell has become cast, so a card drawn
                              -- while it was being cast turns face up and its reveal
                              -- is offered -- last, past everything that can reject.
                              Event.turnUpKeptDraws
                              -- CR 603.10: the cast is over, so its board is filed
                              -- now rather than when the instruction allowing it
                              -- finishes, which may cast another first (Etali).
                              -- data/scenarios/curse-of-shaken-faith's two free
                              -- casts scenario proves it.
                              State.modify' Trigger.fileBoards

-- CR 702.34a's SECOND static ability -- exile this card instead of putting it
-- anywhere else any time it would leave the stack -- installed onto the spell's
-- new stack incarnation as a floating replacement (CR 614.3). The effects
-- themselves come from Parun.Engine.Keyword, so this installs a replacement it
-- never inspects.
--
-- The keywords are the ones the card held IN THE GRAVEYARD, read before CR
-- 601.2a's move (castSpellWith's `keywordsBefore`) -- a granted flashback stops
-- applying as the card leaves, so the stack incarnation cannot be asked.
--
-- That carry IS CR 400.7g -- "if an effect grants a nonland card an ability that
-- allows it to be cast, that ability will continue to apply to the new object
-- that card became after it moved to the stack as a result of being cast this
-- way" -- for rule 702.34a's second static ability, which this arms. The KEYWORD
-- half of the same carry is stampCastGrant's, stamped one step earlier so CR
-- 601.2h's payment can read it.
--
-- ARMED HERE rather than re-derived from the card while the spell sits on the
-- stack because CR 702.34a conditions the ability on "if the flashback cost was
-- paid": this is the one point in the engine that knows, and `castFor` is the
-- answer -- the keyword that offered the candidate CR 601.2b's announcement
-- settled on, which CR 601.2f then totals and CR 601.2h pays. Casting the same card
-- from the same graveyard under a CR 601.3 permission that states no cost of
-- its own pays an untagged candidate, and rule 702.34a's clause is not
-- satisfied by it.
--
-- The answer is turned into a replacement effect HERE rather than read back off
-- Object.castUsing later: the record is read once, as the cast completes, and
-- CR 614.3's row it installs is what the leave-the-stack move consults later. A
-- spell countered on the stack still leaves it and is still exiled by the row,
-- which is rule 702.34a's "any time it would leave
-- the stack"; a COPY of the spell is put onto the stack rather than cast (CR
-- 707.10), so it never reaches this line and carries no row.
--
-- CR 614.3's `uses` is Once and its expiry is Never: a spell leaves the stack
-- exactly once, and the ability has no duration.
armCastFromGraveyard :: PlayerId.PlayerId -> Set.Set Keyword.Type.Keyword -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> Game.Type.Game ()
armCastFromGraveyard caster keywords castFor spellId = State.modify' (installCastFromGraveyard caster keywords castFor spellId)

-- `armCastFromGraveyard`'s rows, as a pure step: also what
-- Parun.Engine.Resolve.Common.acquireChoices re-arms when a spell on the stack
-- becomes a copy and so takes on another keyword set and cast record (CR 707.2).
installCastFromGraveyard :: PlayerId.PlayerId -> Set.Set Keyword.Type.Keyword -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installCastFromGraveyard caster keywords castFor spellId gs0 =
  let arm gs re =
        let (ts, gs1) = Game.freshTimestamp gs
            active =
              ActiveReplacement.MkActiveReplacement
                { ActiveReplacement.effect = re,
                  -- CR 113.7: the source is the spell itself, which is what the
                  -- pattern's Filter.IsSource is compared against.
                  ActiveReplacement.source = spellId,
                  -- CR 109.5: the caster. Nothing in CR 702.34a's exile reads it
                  -- -- the pattern is Filter.IsSource under
                  -- ControllerRelation.Related AnyPlayer, and neither consults the
                  -- perspective the row supplies -- but the row carries it as
                  -- every other row does, and a redirect that named a
                  -- Filter.HeldBy Holder.Controller would.
                  ActiveReplacement.controller = caster,
                  ActiveReplacement.timestamp = ts,
                  ActiveReplacement.expiry = Expiry.Never,
                  ActiveReplacement.uses = Uses.Once,
                  ActiveReplacement.origin = ReplacementOrigin.Other,
                  ActiveReplacement.spellExile = Nothing,
                  -- No clause: no keyword ability this arms states one (see
                  -- Parun.Types.ActiveReplacement).
                  ActiveReplacement.condition = Nothing,
                  ActiveReplacement.rider = Nothing,
                  ActiveReplacement.slots = Map.empty,
                  -- CR 608.2h, for every row's reason; no pattern here reads one.
                  ActiveReplacement.choices = SourceContext.choicesOf (Game.acquisitionOf spellId gs) spellId gs
                }
         in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored gs1)}}
   in Foldable.foldl' arm gs0 (Keyword.castFromGraveyardReplacementsOf keywords castFor)
