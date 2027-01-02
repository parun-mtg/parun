{-# LANGUAGE Safe #-}

module Parun.Engine.Cast where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import Data.List ((\\))
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), (<|))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.ActivationProhibition as ActivationProhibition
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.AnnouncedX as AnnouncedX
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.CardAdvantage as CardAdvantage
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Companion as Companion
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Carry as Event
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Copy as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Specialize as Event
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
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.SplitSecond as SplitSecond
import qualified Parun.Engine.Sticker as Sticker
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.TokenMaking as TokenMaking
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
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.CastAs as CastAs
import qualified Parun.Types.CastDoor as CastDoor
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CopiedFrom as CopiedFrom
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostChoice as CostChoice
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
import qualified Parun.Types.Foretelling as Foretelling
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
import qualified Parun.Types.Links as Links
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaPayment as ManaPayment
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OfferedCast as OfferedCast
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
import qualified Parun.Types.PlayedAs as PlayedAs
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Response as Response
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

-- CR 117.1a: the window a noninstant spell is cast in. Priority is implicit:
-- the engine only offers actions to the player who holds it.
sorcerySpeed :: PlayerId.PlayerId -> GameState.GameState -> Bool
sorcerySpeed = Turn.sorcerySpeedWindow

-- CR 117.1a: the window the rules give a spell. A card's own printed
-- restriction (CR 601.3) is printedRestrictionsOk's.
--
-- Widened by what the card is or says about itself (instantSpeed) and,
-- separately, by what an effect says about the player (CR 601.3b).
--
-- `effects` is `pid`'s PlayerEffect.applying list on `gs`, and `here` the
-- card's Projection.project there.
timingOk :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
timingOk effects here pid oid name gs = timingWith here (PlayerEffect.mayCastAsThoughItHadFlash effects pid oid gs) pid oid name gs

-- timingOk with the player's flash permission answered by the caller.
timingWith :: PC.ProjectedCharacteristics -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
timingWith here flash pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just face -> instantSpeed here face || flash || sorcerySpeed pid gs

-- CR 117.1a and CR 702.190a: timingOk widened by sneak's declare blockers step.
-- Which cost may then be announced is windowedCandidates' question.
--
-- Sneak is read off the proposed half, the spell on the stack and the card
-- where it lies, so a granted sneak widens the window as a printed one does.
--
-- `spell` is Cost.asSpellProjected's answer on `gs`; `effects` and `here` are
-- timingOk's.
cardTimingOk :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
cardTimingOk effects here spell pid oid name gs = cardTimingWith effects here spell (timingOk effects here pid oid name gs) pid oid name gs

-- cardTimingOk over a card window the caller has already answered.
cardTimingWith :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
cardTimingWith effects here spell window pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just face ->
    window
      -- The cheap conjunct first, so the projections below seldom run.
      || ( Turn.declareBlockersWindow pid gs
             && ( Keyword.hasSneak (Face.keywordSet face)
                    || Keyword.hasSneak (Map.keysSet (PC.keywords spell))
                    -- A grant confined to the zone the card lies in (Ninja
                    -- Teen's).
                    || Keyword.hasSneak (Map.keysSet (PC.keywords here))
                )
         )
      -- CR 702.48a's offering and CR 601.3c / 601.3d's flash permissions: open
      -- only while some candidate carries the window, and to those candidates
      -- only (windowedCandidates).
      || ( ( not (Foldable.null (Keyword.offeringQualities (Map.keysSet (PC.keywords spell))))
               || Foldable.any isFlashPermission (Cost.permissionsOf pid here oid face gs)
               || PlayerEffect.appliesFlashCost effects
           )
             && Foldable.any CandidateCost.instantSpeed (Cost.candidateCostsGiven False here spell pid name oid gs)
         )

-- CR 601.2e / 601.3b / 601.3d: the timing half of CR 601.2e's check at the
-- announced X. A cast only a flash permission let begin is illegal once that X
-- leaves the permission not naming the spell at `manaValue`, or `lapsed` says
-- the chosen candidate's own window (CandidateCost.windowIf) no longer holds,
-- and no other window is open to the CHOSEN candidate. Asked on the proposal
-- board, whose stack the spell is not yet on. A window open to a candidate
-- passed over does not count:
-- cr-601-2e-untimely-aluren-takes-back-a-hasty-hydra-cast-for-its-printed-cost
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

-- CR 601.2b's candidates less the ones their own window shuts out. Both
-- `castable`'s gate and the list Prompt.ChooseCost is built from must go
-- through this, or a cost the gate refused could be offered and paid.
--
-- IDENTITY unless some candidate brings a window of its own, cardTimingOk
-- having answered for all of them at once. Otherwise a candidate's window is
-- timingOk's, NOT cardTimingOk's, which the candidate windows widen. CR
-- 702.190a's sneak REPLACES it, so in the declare blockers step a sorcery's
-- printed cost is still refused, and in an upkeep an instant's sneak cost is.
-- CR 702.48a's offering and a CR 601.3c / 601.3d flash permission or
-- alternative cost WIDEN it.
--
-- A window only a CR 601.3b flash permission opens is open to the candidates
-- whose own choice leaves it naming the spell
-- (PlayerEffect.flashNamesCandidate): CR 601.2e would take back any other.
--
-- `timed` is False for a cast an effect offers mid-resolution (CR 608.2g) and
-- for one made while searching (CR 601.3), whose timing no window governs.
--
-- CR 307.5a: a candidate arming a delayed ability (CandidateCost.arms) is
-- offered only where a sorcery couldn't have been cast, its other candidate
-- being the same cast everywhere else. An untimed cast is made under another
-- effect's permission, which Spider Climb's ruling (2022-12-08) has create
-- nothing (spider-climb-cast-by-cascade-is-kept).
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

-- CR 709.3a: the half whose cast is being proposed. Nothing when the id is
-- unknown or no card stands behind it.
--
-- NOT Game.faceOf: the card is still in a hand or a graveyard here, where
-- Object.face is unset and the two halves would come back combined (CR 709.4).
--
-- CR 708.4 overrules the name: a cast `asProposed` stamped face down is
-- measured by CR 708.2a's characteristics.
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

-- CR 304.1 / 702.8a: may this card be cast whenever its controller has
-- priority? The player's permission (CR 601.3b) is timingOk's.
--
-- Flash is NOT lifted inside Turn.sorcerySpeedWindow, which CR 307.5 shares:
-- that would make an equip ability instant speed.
--
-- `here` is the card's projection on the board asked, which carries the stamp of
-- the half being cast (asProposed), so its card types are that half's under
-- every continuous effect reaching it (CR 601.3e;
-- text-change/cr-601-3e-*-under-deceptive-divination-*).
instantSpeed :: PC.ProjectedCharacteristics -> Face.Face Card.Type.Card -> Bool
instantSpeed here face = Set.member CardType.Instant (PC.cardTypes here) || flashOn here (Just face)

-- CR 702.8a: does this card carry flash where it now sits? The ONE reader for
-- both a cast and a land play, each "playing a card" (CR 601.1a).
--
-- Either the PROPOSED HALF prints it (CR 709.3a) or the OBJECT has it after
-- layers, where a grant to a card off the battlefield lands (CR 613.1f).
--
-- The projection reads a split card's printed flash as flash on either half (CR
-- 709.4c), which a split card printing it on one half only would refute; an
-- api.scryfall.com search for is:split o:flash on 2026-08-18 returned none.
--
-- The PRINTED limb is dropped once a layer-6 wipe is in force on the object
-- (data/scenarios/patriars-humiliation's "CR 702.8a a Pouncing Cheetah that
-- perpetually lost all abilities has no flash"), and where no face is given: a
-- card played as a copy is played as no printed face of its own (CR 707.2). The
-- PRINTED limb is unobservable for a land, no land face printing flash
-- (api.scryfall.com, keyword:flash type:land, 2026-08-20).
--
-- `projected` is the card's Projection.project on the board the play is
-- proposed on.
flashOn :: PC.ProjectedCharacteristics -> Maybe (Face.Face Card.Type.Card) -> Bool
flashOn projected face =
  (Foldable.any (Keyword.hasFlash . Face.keywordSet) face && not (Set.member AbilityKind.NonManaAbility (PC.lostAbilities projected)))
    || Keyword.hasFlash (Map.keysSet (PC.keywords projected))

-- CR 305.1 / 116.2a: whether `pid` may play `oid` now as far as timing goes,
-- `face` being the face played (Nothing for a copy, CR 707.2) and `board` the
-- board the play is proposed on (asPlayed, stampedAsCopy).
--
-- The player axis's flash (CR 601.3b) is read PLAY-scoped: a grant to cast
-- never widens a land play, and one to "play" does (CR 601.1a).
--
-- `effects` is `pid`'s PlayerEffect.applying list on `board`.
landTimingOk :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (Face.Face Card.Type.Card) -> GameState.GameState -> Bool
landTimingOk effects pid oid face board =
  Turn.sorcerySpeedWindow pid board
    || flashOn (Projection.project oid board) face
    || PlayerEffect.mayPlayAsThoughItHadFlash effects pid oid board

-- CR 601.2c / 700.2a: castable when the fillable modes admit some selection at
-- all.
--
-- `pid` is a parameter because a card in a hand has no controller (CR 109.5).
--
-- Every card is still where it was, so candidateModes measures the targets as
-- CR 601.2a's move would leave the board. `gs` carries asProposed's stamp of
-- the half being cast.
--
-- CR 303.4a's enchant slot and CR 702.140a's mutate slot come off the OBJECT's
-- projection on the board the announcement produces (`proposedFor`; CR
-- 702.103b): read printed, a bestow candidate is fillable with no creature on
-- the board.
--
-- `seed` is empty, or CR 601.2b's X alone where the gate asks at an X
-- (fillableXs). `here` is the card's Projection.project on `gs`, which carries
-- the optional costs declared.
--
-- `modes` is the selection asked about, or Nothing for any the instruction
-- admits. Last, so one gate asking several shares the modes' own targets.
targetable :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Keyword.Type.Keyword -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Bool
targetable seed castFor here pid oid name gs = case proposedFace oid name gs of
  Nothing -> const False
  Just printed ->
    let -- CR 612.1: the spell text castProposed's announcement will read.
        face = instructedSpell pid oid (asOnStack pid oid gs) printed
        -- CR 700.2e: castable when SOME player the caster could have choose
        -- has a selection to make, on that player's own slots. The bake is a
        -- REGRESSION FENCE: Fatal Lore's slot admits zero targets, so its
        -- unbaked reading is castable too.
        legals = fmap (\chooser -> candidateModes seed castFor here pid oid (chosenBy chooser face) gs) (modeChoosers pid face gs)
        selection = Modal.Type.selection (Face.spell face)
     in \modes -> Foldable.any (\legal -> maybe (Modal.selectionPossible legal selection) (Modal.selectionSatisfiedBy legal selection) modes) legals

-- CR 601.2b / 700.2h: the mode selections a gate prices one at a time -- every
-- one the instruction admits where a mode has a cost of its own, fewest modes
-- first, and otherwise Nothing, standing for all of them at once.
--
-- instructedSpell is a REGRESSION FENCE here: each card pricing its modes may
-- already choose the fewest Far Out lets it, which cost least.
pricedSelections :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Maybe (Seq.Seq ModeIndex.ModeIndex)]
pricedSelections pid oid gs = case fmap (instructedSpell pid oid gs) (Game.faceOf oid gs) of
  Just face
    | not (Map.null (Face.modeCosts face)) ->
        let modal = Face.spell face
            every = Set.fromList (List.genericTake (Modal.modeCount modal) (fmap ModeIndex.MkModeIndex [0 ..]))
         in fmap Just (Modal.selections every (Modal.Type.selection modal))
  _ -> [Nothing]

-- CR 700.2a: the modes of `face`, as its mode chooser leaves it (chosenBy),
-- that a cast for `castFor` can find legal targets for on `gs`, at `seed`'s
-- announcements and under the optional costs `gs` has declared on it.
--
-- Per candidate, whose own clauses decide which declared targets it needs
-- (trimModalForCandidate; CR 702.33g, 702.113b, 702.96b).
--
-- CR 601.2a: the card is on the stack by then, so no candidate counts it in its
-- old zone; CR 115.5 keeps it out of the stack pools
-- (cr-601-2c-maro-does-not-count-the-spell-being-cast-as-its-target).
candidateModes :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe Keyword.Type.Keyword -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Set.Set ModeIndex.ModeIndex
candidateModes seed castFor here pid oid face gs =
  let given = wholeSpellSlots here oid gs
      onStack = Game.asSpell pid oid gs
      pools = Target.wholePools onStack
      paid = foldMap Object.paidCosts (Game.lookupObject oid gs)
   in Target.fillableModesGiven StackObjectKind.Spell Nothing (Target.requirementsOf given (Face.spell face)) pools (Just pid) (Map.union seed (printedPayments oid face gs)) oid given (trimModalForCandidate castFor paid (Face.spell face))

-- CR 303.4a / 702.140a: the target slots `oid` has whatever its modes: its
-- projected enchant slot (a bestowed spell prints none, CR 702.103b) and its
-- mutate slot. `here` is its Projection.project on `gs`.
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
-- "that player" (Binding.modeChooser) baked to them (Target.bakeModal).
chosenBy :: PlayerId.PlayerId -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
chosenBy chooser face = case Face.modeChooser face of
  PlayerRelation.You -> face
  _ -> face {Face.spell = Target.bakeModal (Map.singleton Binding.modeChooser chooser) (Face.spell face)}

-- CR 601.2b's least X measured at CR 601.2f's total: a candidate cost is
-- affordable when the TOTAL, not the printed cost, is payable at the least X
-- the caster may announce (leastX).
--
-- The HALF being cast reaches CR 601.2f's adjustments through the state, which
-- every caller must stamp (asProposed;
-- cr-716-3a-601-2f-thalia-leaves-one-mountain-short-of-either-half).
--
-- The SPENDING permission (CR 118.14) is an argument because the stack
-- incarnation holds none after CR 601.2a's move.
--
-- Asked at every X `gateXs` names rather than the least alone: the cast is
-- legal if SOME announcement can be complied with (CR 601.2), and where the
-- cost reads the X its least may be its dearest, or unpayable.
--
-- `among` narrows those values to the ones the rest of the announcement admits:
-- `const id` once the targets are not in question, fillableXs at an offer gate.
--
-- `window` is the condition the targets must meet as well (aimedWindow), and
-- `boardReads` is proposalReads of `gs`.
payableCost :: (Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCost among modes window extra spending narrowing boardReads pid oid gs =
  let board = castSnapshot pid oid gs
   in payableCostGiven among modes window board (castSources board pid oid) extra spending narrowing boardReads pid oid

-- `payableCost` with the board's snapshot and CR 601.2g supply sweep handed
-- in, so an enumeration over a hand builds each once.
payableCostGiven :: (Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> Snapshot.Snapshot -> Mana.Sources -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCostGiven among modes window board@(Snapshot.MkSnapshot {Snapshot.state = gs}) sources extra spending narrowing boardReads pid oid cost = Foldable.any (\x -> payableCostAt modes window board sources x extra spending narrowing boardReads pid oid cost) (among cost (gateXs boardReads pid oid gs cost))

-- The snapshot `oid`'s cast is priced off, `gs` its board. The card is on the
-- stack before a cost is worked out or paid (CR 601.2a), so no permanent's
-- projection counts it in its old zone
-- (cr-601-2a-anger-gives-no-haste-to-the-creature-tapped-to-cast-it).
castSnapshot :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Snapshot.Snapshot
castSnapshot pid oid gs
  | Game.beingCast gs oid =
      let onStack = Game.asSpell pid oid gs
       in Snapshot.given (Projection.projectAll onStack) (Projection.projectOffBoard gs) (Projection.controlGrants onStack) gs
  | otherwise = Snapshot.whole gs

-- CR 601.2g: the mana `pid` could activate for as `oid` is cast, swept off
-- `board`, a castSnapshot. The spell is on the stack by then (CR 601.2a), so no
-- yield counts its card
-- (cr-601-2a-deathbloom-ritualist-does-not-count-the-spell-being-cast).
--
-- The player rows stay `board`'s, from before the spell is stacked: no row
-- reaching a mana ability in `data/cards/` turns on that move (2026-12-30).
castSources :: Snapshot.Snapshot -> PlayerId.PlayerId -> ObjectId.ObjectId -> Mana.Sources
castSources board pid oid =
  let onStack = Game.asSpell pid oid (Snapshot.state board)
      stacked = (Snapshot.withState onStack board) {Snapshot.activationProhibitions = ActivationProhibition.gathered onStack}
   in Cost.supplyManaSourcesGiven stacked pid

-- A board a cast's cost is priced on, with the reads its prices share, each a
-- thunk until read. Built by pricedBoard alone, so all are of one board.
data PricedBoard = MkPricedBoard ProposalReads Snapshot.Snapshot Mana.Sources Target.Pools

pricedBoard :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> PricedBoard
pricedBoard pid oid board =
  let snapshot = castSnapshot pid oid board
      boardReads = proposalReads pid oid board
   in MkPricedBoard boardReads snapshot (castSources snapshot pid oid) (Target.poolsOf snapshot)

-- CR 118.3c: the same board with only the mana already in the pool paying.
unaided :: PlayerId.PlayerId -> PricedBoard -> PricedBoard
unaided pid (MkPricedBoard boardReads snapshot _ pools) =
  MkPricedBoard boardReads snapshot (Mana.supplySourcesGiven (\_ _ _ _ _ _ _ -> Mana.noActivations) snapshot pid) pools

-- `payableCost (const id)` on a board pricedBoard took.
payableOn :: PricedBoard -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableOn priced modes = payableAmong (const id) priced modes Nothing

-- `payableCost` on a board pricedBoard took.
payableAmong :: (Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural]) -> PricedBoard -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableAmong among (MkPricedBoard boardReads snapshot sources _) modes window extra spending narrowing = payableCostGiven among modes window snapshot sources extra spending narrowing boardReads

-- The values of X a gate asks a cost at, ascending: the least X, each value at
-- which a component's criterion comparing against X changes its answer, and
-- more where payability is not monotone in X:
--
-- Where the spell's own reduction reads X (readsAnnouncedX), or X feeds the
-- cost's own graveyard or hand readers (Cost.growthFeeds), every X up to the
-- first whose components alone cannot be paid. That climb stops when a
-- component's demand grows with X (Cost.componentDemandGrowsWith) or at CR
-- 101.1's ceiling.
--
-- Where a cost change, restricted mana or mana spent as another reads the
-- spell's mana value, each X that can bring one in (pricedXs).
--
-- CR 107.3c: a face whose text defines X is asked at that X alone, once per
-- player its caster may choose before it (Face.chosenPlayer), so the cast is
-- offered where SOME choice is payable; nobody to choose offers none. So is a
-- cost that says what X is (Cost.variableIs).
gateXs :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural]
gateXs boardReads pid oid gs cost = case Game.faceOf oid gs of
  Just face | Maybe.isJust (Face.definedX face) -> Set.toAscList (Cost.definedXs pid oid face gs)
  _ | Just x <- Cost.variableIs cost -> [x]
  _ -> announcedGateXs boardReads pid oid gs cost

-- gateXs for an X its caster announces.
announcedGateXs :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural]
announcedGateXs boardReads@(MkProposalReads _ spell _) pid oid gs cost =
  let least = leastX (Game.faceOf oid gs) cost
      ceiling_ = (\face -> Cost.maximumX pid oid face gs) =<< Game.faceOf oid gs
      componentsAt x = Cost.componentsPayable (Snapshot.each gs) Map.empty pid oid (Cost.Type.components (Cost.substituteCounts (Map.fromSet (const 0) (Set.fromList (Cost.announcedCounts cost))) (Cost.substituteX x cost {Cost.Type.components = Cost.climbedOver Binding.variableX (Cost.Type.components cost)})))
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

-- CR 101.1: the least X a cast for this cost may announce, the greater of the
-- face's printed floor and the cost's own, which binds only the candidate
-- carrying it (Parun.CostSpec's "Light Up the Night" group).
leastX :: Maybe (Face.Face card) -> Cost.Type.Cost Keyword.Type.Keyword -> Natural.Type.Natural
leastX face cost = max (maybe 0 Face.minimumX face) (Cost.variableFloor cost)

-- Whether this cost still carries an X that the spell's own CR 601.2f
-- reduction reads. False once the X is substituted, so a measure of the
-- announced cost reads the announced binding rather than one of its own.
readsAnnouncedX :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
readsAnnouncedX spell pid oid cost gs =
  Cost.hasVariable cost && Foldable.any (Quantity.hasRead StaticRead.ReadsX . CostReduction.perEach) (Cost.selfSentences spell pid oid gs)

-- `payableCost` at one X. `affordableX` climbs this same predicate, so the
-- gate and the reported bound cannot drift apart.
--
-- CR 601.2b's COMPLETION comes before CR 601.2f's totalling, hence
-- Cost.canPaySomeCompletion and not Cost.canPay over Cost.total: a {2/R}
-- totalled as {2/R} hides the generic reduction the announcement would expose.
--
-- `extra` is the candidate's own reductions (CR 702.119a's). CR 118.7e's choice
-- inside a hybrid reduction is the payer's, so this asks whether SOME
-- resolution pays.
--
-- CR 601.2c's targets do not exist yet, and three costs read them: one whose
-- criterion NAMES a slot (Cost.readsBoundSlot), one whose spell's own cost
-- sentence reads them (Cost.readsTargets), and one another object's change
-- counts them for. Such a cost is payable if SOME aiming complies (CR 601.2).
-- Whole aimings rather than one candidate at a time, because a "costs more"
-- sentence (Vanish into Eternity) is not monotone in the targets.
--
-- Cost.readsBoundSlot is asked of the cost AFTER the adjustments have added to
-- it (CR 118.8), so a criterion on an added component counts
-- (Parun.CostSpec's "Synthetic Spiteful Edict" group).
--
-- CR 702.51b's, CR 702.66b's and CR 702.126b's substitutes count here
-- (Cost.manaSubstitutions), and CR 702.132a's assisting player after the
-- totalling and ahead of them, the order castProposed pays in.
--
-- `sources` is castSources' sweep off `board`.
--
-- A cost still carrying its X is totalled with `x` bound on the spell under
-- Binding.variableX, so CR 601.2f's adjustments see the X being asked about,
-- through the spell's mana value too (CR 202.3e).
--
-- A count the cost still leaves to CR 601.2b beside X (Cost.announcedCounts) is
-- asked at every value `countValues` names, bound on the spell likewise: a
-- reduction reading the count makes its least value its dearest.
payableCostAt :: Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> Snapshot.Snapshot -> Mana.Sources -> Natural.Type.Natural -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCostAt modes window board@(Snapshot.MkSnapshot {Snapshot.state = gs}) sources x extra spending unannounced boardReads pid oid cost =
  let -- CR 601.2f: the total's {X}, a kicker's among it, kept for Rosheen
      -- Meanderer's mana (Cost.announcing), whatever the candidate printed.
      narrowing = Cost.announcing cost unannounced
      -- A count bound on the spell changes its board, so its reads and the
      -- snapshot's off-battlefield half are taken afresh.
      readsOn counts bound = if Map.null counts then boardReads else proposalReads pid oid bound
      boardOn counts bound = if Map.null counts then board else Snapshot.given (Snapshot.projected board) (Projection.projectOffBoard bound) (Projection.controlGrants bound) bound
      countedAt counts = let bound = bindAnnounced counts oid gs in payableCountedAtGiven modes window (boardOn counts bound) sources x extra spending narrowing (readsOn counts bound) pid oid (Cost.substituteCounts counts cost)
   in Foldable.any
        (countedAt . Map.fromList)
        (traverse (\slot -> fmap ((,) slot) (countValues pid oid gs x cost slot)) (Cost.announcedCounts cost))

-- CR 601.2b: the values a gate asks one count announced beside X at -- every
-- value up to the first whose COMPONENTS alone cannot be paid, since neither a
-- reduction reading the count nor a count feeding the cost's own graveyard or
-- hand readers (Cost.climbedOver, which leaves those out) is monotone in it.
-- The other counts are asked at 0 and X at `x`. Zero alone where no component's
-- demand grows with the count (Cost.componentDemandGrowsWith): the climb would
-- never end.
countValues :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural -> Cost.Type.Cost Keyword.Type.Keyword -> SlotName.SlotName -> [Natural.Type.Natural]
countValues pid oid gs x cost slot =
  let atX = Cost.substituteX x cost
      zeroed = Map.fromSet (const (0 :: Natural.Type.Natural)) (Set.fromList (Cost.announcedCounts atX))
      componentsAt n = Cost.componentsPayable (Snapshot.each gs) Map.empty pid oid (Cost.Type.components (Cost.substituteCounts (Map.insert slot n zeroed) atX {Cost.Type.components = Cost.climbedOver slot (Cost.Type.components atX)}))
   in if Foldable.any (Cost.componentDemandGrowsWith slot) (Cost.Type.components atX)
        then 0 : takeWhile componentsAt [1 ..]
        else [0]

-- CR 601.2b: the counts announced beside X bound on the spell, each under its
-- own slot, for CR 601.2f's reductions to read.
bindAnnounced :: Map.Map SlotName.SlotName Natural.Type.Natural -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindAnnounced counts oid gs
  | Map.null counts = gs
  | otherwise = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.union (Binding.fromAnnounced counts) (Object.bindings o)}) oid (GameState.objects gs)}

-- CR 601.2h: the mana a candidate's spend rules admit
-- (CandidateCost.spendOnly). The total's {X} is added where the total is priced
-- (payableCostAt) or announced (castProposed's chosenNarrowing), so a kicker's
-- {X} counts.
--
-- `way` is the spend rule of the permission the cast is made under
-- (PlayerEffect.permissionSpendOnly).
candidateNarrowing :: ObjectId.ObjectId -> GameState.GameState -> Maybe ManaSpecification.ManaSpecification -> CandidateCost.CandidateCost -> ManaNarrowing.ManaNarrowing
candidateNarrowing oid gs way candidate = ActivationRestriction.narrowingOfAll oid (CandidateCost.spendOnly candidate <> Maybe.maybeToList way) gs

-- CR 111.1: the narrowing knowing whether the spell, cast for these modes
-- (Nothing for any), could create a token. `board` carries the announced costs.
tokened :: Maybe (Seq.Seq ModeIndex.ModeIndex) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> ManaNarrowing.ManaNarrowing -> ManaNarrowing.ManaNarrowing
tokened modes pid oid board spell narrowing =
  narrowing {ManaNarrowing.makesTokens = Foldable.any (\face -> TokenMaking.spellMakesTokens (announcedConditionAt pid oid board) modes (Face.spell face) spell) (Game.faceOf oid board)}

-- `payableCostAt` once every count beside X is announced.
payableCountedAtGiven :: Maybe (Seq.Seq ModeIndex.ModeIndex) -> Maybe Condition.Type.Condition -> Snapshot.Snapshot -> Mana.Sources -> Natural.Type.Natural -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCountedAtGiven modes window board@(Snapshot.MkSnapshot {Snapshot.state = gs}) sources x extra spending narrowing (MkProposalReads here spell _) pid oid cost =
  let substituted = Cost.substituteX x cost
      subject = PaymentSubject.Casting oid (tokened modes pid oid priced pricedSpell narrowing)
      -- Mana.costClausesFor's answer for `subject`, once for every completion
      -- asked. With the X bound, on the board it is a spell on, for a clause
      -- reading its mana value (CR 202.3e):
      -- emissarys-ploy-spends-any-color-on-a-creature-whose-announced-x-makes-its-mana-value
      costClauses = Mana.withSpending spending (PlayerEffect.spendManaAsThoughCasting here pid oid (if unbound && x > 0 then Game.asSpell pid oid priced else gs))
      -- Priced with the X bound: CR 106.6 restricts the helper's mana too.
      assisted = Cost.assistable pricedSpell subject pid oid priced
      withX o = o {Object.bindings = Map.union (Binding.fromChoices Map.empty (Just x) Seq.empty) (Object.bindings o)}
      -- Whether `x` is still to be bound: the cost carries its {X}, or the face
      -- defines one (CR 107.3c) not yet bound, as under Omniscience's {0}, or
      -- the cost says what X is.
      unbound =
        Cost.hasVariable cost
          || ( (Maybe.isJust (Cost.variableIs cost) || maybe False (Maybe.isJust . Face.definedX) (Game.faceOf oid gs))
                 && Maybe.isNothing (Game.lookupObject oid gs >>= Binding.amountOf Binding.variableX . Object.bindings)
             )
      -- The X bound on the spell changes its mana value (CR 202.3e), so its
      -- projection is taken afresh for CR 601.2f's reductions and CR 106.6's
      -- restriction. At X 0 nothing moves unless the spell's own reduction
      -- reads it. Proved by
      -- spoils-of-war-at-mana-value-5-is-offered-for-spectacle-mage-s-reduced-cost
      (priced, pricedSpell) =
        if unbound && (x > 0 || readsAnnouncedX spell pid oid cost gs)
          then let bound = gs {GameState.objects = Map.adjust withX oid (GameState.objects gs)} in (bound, Cost.asSpellProjected pid oid bound)
          else (gs, spell)
      adjustmentsFor aiming = CostAdjustments.Engine.plusReductions extra (Cost.spellAdjustments pricedSpell cost aiming pid oid priced)
      -- The X CR 601.2h's "Spend only black mana on X" confines: `x`, or the X
      -- announced on the spell once castSpell has substituted it.
      confinedX
        | unbound = x
        | otherwise = Maybe.fromMaybe 0 (Game.lookupObject oid gs >>= Binding.amountOf Binding.variableX . Object.bindings)
      askWith adjustments aiming =
        let totalled = Cost.plusComponents adjustments substituted
            slots = Binding.withAnnouncedTargets aiming
            totals m = foldMap (assisted . snd) (Cost.resolvedTotals (xConfinement spell oid gs) confinedX adjustments m)
         in Cost.canPaySomeCompletionGiven slots subject spending costClauses sources (Snapshot.withState priced board) pid oid totals (Cost.manaSubstitutions pricedSpell (Cost.Type.components totalled) slots pid oid) totalled
      -- The adjustments with nothing aimed at, which hold under EVERY aiming
      -- unless they read the targets, so the components they add are inspected
      -- for a criterion naming a slot too.
      blind = adjustmentsFor Map.empty
      blindCost = Cost.plusComponents blind substituted
      -- CR 601.2e: only the aimings `window` holds under, told apart target by
      -- target since it may ask anything of them:
      -- flash-photography-is-not-offered-where-only-bobs-creature-is-cheap-enough
      apart recipient = recipient <$ window
      admitted aiming = Foldable.all (\condition -> Foldable.any (\face -> Cost.flashConditionHolds aiming pid oid face gs condition) (Game.faceOf oid gs)) window
      -- CR 601.2a / 601.2c: the targets are chosen with the spell on the stack,
      -- so they are listed, and told apart, on that board. Its own sentences
      -- come off `gs`, where the permission it is cast under is. Proved by
      -- cr-601-2c-under-hinata-defeat-is-offered-for-the-adamaro-its-move-shrinks
      -- and, for the key,
      -- cr-601-2c-not-of-this-world-is-offered-free-for-the-murder-whose-target-keeps-power-7
      onStack = Game.asSpell pid oid gs
      costKey = Cost.aimingKey (Cost.spellSentences pid oid gs) pid oid onStack blindCost
      (walked, beyond) = castAimable (\recipient -> (apart recipient, costKey recipient)) modes x pid oid onStack
      aimable = filter admitted walked
   in if Cost.readsBoundSlot blindCost || Cost.readsTargets spell pid oid gs
        then Foldable.any (\aiming -> askWith (adjustmentsFor aiming) aiming) aimable || beyond
        else askWith blind Map.empty && (Maybe.isNothing window || not (Foldable.null aimable) || beyond)

-- What CR 601.2c could still bind for this proposal: every aiming
-- (Target.aimingsBy) of every selection of fillable modes CR 601.2b could
-- announce (CR 700.2), or of the one it did, each at the target counts the X
-- `x` admits. `gs` is the board CR 601.2a's move leaves (Game.asSpell), and the
-- slots must be `targetable`'s, so the two gates agree.
--
-- CR 601.2b's seed holds no X and `unannounced` is True, so a slot's CR 202.3
-- bound reading the X states NO bound; False would refuse a legal cast.
--
-- The Bool says a walk was cut short at Target.subsetBudget (`aimingsOf`),
-- which payableCountedAtGiven answers as payable: a false offer CR 601.2h's
-- payment takes back with nothing changed (CR 734.1), where a false refusal
-- would deny a legal cast. The list is lazy and asked before the Bool, so the
-- gate stops at the first aiming that pays.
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
        -- `targetable`'s union.
        enchant = Map.union (Card.enchantSlotMapGiven enchants) (Card.mutateSlotMapGiven mutating)
        -- CR 700.2e: the slots baked to the mode chooser castProposed stamped
        -- before pricing anything. A REGRESSION FENCE: Fatal Lore's cost reads
        -- no target, so nothing it prices reaches here.
        --
        -- CR 612.1: and as the text changes reaching the spell leave them, and
        -- the effects changing how many modes it has, a REGRESSION FENCE too.
        face = instructedSpell pid oid (asOnStack pid oid gs) . maybe printedFace (\y -> chosenBy y printedFace) $ Game.lookupObject oid gs >>= Map.lookup Binding.modeChooser . Binding.playerSlots . Object.bindings
        -- CR 601.2c's alternative targets: the slots the cost being priced
        -- chooses, off the announcements stamped on the board. Read printed,
        -- the gate binds every reading's slot at once, and a tax on one prices
        -- out a cast whose real targets owe none (data/scenarios/cast's "CR
        -- 601.2f cleaved Lunar Rejection is priced on its own target").
        trimmed = trimModal pid oid gs (Face.spell face)
        -- CR 601.2c's per-player copies. A REGRESSION FENCE: no card pairs a
        -- per-player slot with a target-reading cost.
        --
        -- CR 702.47d: the spliced text's targets beside them (splicedUnder).
        slotsOf modal chosen = Target.announcedSlots pid oid gs (Map.union (Card.modesTargetSlotsGiven enchants mutating chosen face {Face.spell = modal}) spliced)
        spliced = splicedSlots oid gs
        -- CR 115.1: what the spell can target, whatever this cast trims away.
        requirements = Target.requirementsOf enchant (Face.spell face) <> Map.elems spliced
        -- CR 601.2c: the printed optional costs declared, which a slot's filter
        -- may read (Cleaver Blow).
        declared = printedPayments oid face gs
        setsOf slots = Target.legalSets StackObjectKind.Spell Nothing requirements (Just pid) True declared oid slots gs
        -- CR 601.2c's joint check, needed because the sets are measured slot by
        -- slot and let one object answer both of "target" and "another target"
        -- (Parun.CastSpec's kicked Jilt under Kopala). Asked as `setsOf` asks,
        -- ahead of the X, so a bound reading it states none (Parun.TargetSpec's
        -- Synthetic Borrowed Exhumation under Kopala).
        pools = Target.wholePools gs
        coherent = Target.jointlyCoherentGiven StackObjectKind.Spell Nothing requirements pools (Just pid) True declared oid
        -- Every aiming of one selection's slots, at the counts CR 601.2c admits
        -- for this X (Target.aimingRanges), and whether the walk was cut short.
        -- Recipients the cost cannot tell apart may still differ to the joint
        -- check, so:
        --
        -- A slot a pool names is walked once per answer it could take
        -- (Target.poolSplits), and a Sharing slot once per value its targets
        -- could share (Target.sharingSplits).
        --
        -- The members of a slot the check tells apart one by one
        -- (Target.apartSlots) are each their own class; those of every other
        -- jointly judged slot are classed by what the check reads of them
        -- (Target.jointSignature).
        --
        -- A Differing slot taking several targets is walked by counts per
        -- class, and each aiming refilled with candidates no two of which share
        -- a value (Target.matchedSlots, Target.apartAiming), or dropped.
        --
        -- Only where classes of one may sit in a slot taking several targets
        -- does the walk stop at Target.subsetBudget (Target.cappedWalk).
        --
        -- (cr-601-2f-under-hinata-drafna-*; Parun.CostSpec's "Synthetic Wide
        -- Verdict" and "Behold the Sinister Six!" groups)
        aimingsOf slots =
          let sets = setsOf slots
              rangesOf legal = Target.aimingRanges Nothing (Just pid) oid (Just x) slots legal gs
              ranges = rangesOf sets
              legalUnder bindings = Target.legalRecipientsGiven StackObjectKind.Spell Nothing requirements pools (Just pid) True (Map.union bindings declared) (Game.acquisitionFor Nothing oid gs) oid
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
              -- Lazy: only the prefix the gate asks of is built.
              (visited, beyond) = if capped then List.genericSplitAt Target.subsetBudget walk else (walk, [])
           in (filter (coherent slots) visited, not (Foldable.null beyond))
        -- CR 700.2: the modes announced, or every selection the instruction
        -- admits among the fillable modes.
        selected modal = maybe (Modal.selections (Target.fillableModesGiven StackObjectKind.Spell Nothing requirements pools (Just pid) declared oid enchant modal) (Modal.Type.selection modal)) pure announced
        walks = do
          chosen <- selected trimmed
          pure (aimingsOf (slotsOf trimmed chosen))
     in (ListUtils.nubOrd (Foldable.concatMap fst walks), Foldable.any snd walks)

-- CR 601.2b: the greatest value of X this player could actually pay for, or
-- Nothing where they could for any. Advisory: nothing here clamps
-- (Prompt.ChooseX).
--
-- FOUND BY ASCENDING SEARCH from the greatest payable X among `pricedXs`, 0
-- where there is none, sound because payability is MONOTONE in X from there, by
-- each way X reaches a cost:
--
--   * as GENERIC MANA (Mana.substituteX): past the mana values `pricedXs`
--     covers, CR 601.2f's adjustments and CR 106.6 treat every X alike, and a
--     CostScale counts only coloured symbols (CR 107.4a);
--   * as LIFE (CR 119.4) or ENERGY (CR 118.3), each a >= against a total X
--     cannot move; and
--   * as a BLIGHT, vacuously: CR 701.68b names no number of counters that is
--     too many, so only `mCeiling`, CR 101.1's (Cost.maximumX), stops the climb.
--
-- NOT monotone are a spell whose own reduction reads the X (readsAnnouncedX), a
-- cost whose X feeds its own graveyard or hand readers (Cost.growthFeeds), and
-- one whose criterion compares against it (Activatable.criterionReadsX). Those
-- take the greatest payable X among `gateXs`. A cost with no X bounds none
-- (freeX).
affordableX :: Seq.Seq ModeIndex.ModeIndex -> Maybe Natural.Type.Natural -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Maybe Natural.Type.Natural
affordableX modes mCeiling extra spending narrowing pid oid gs cost =
  let boardReads@(MkProposalReads _ spell _) = proposalReads pid oid gs
      board = castSnapshot pid oid gs
      sources = castSources board pid oid
      greatestOf = Maybe.fromMaybe 0 . Foldable.find (payableAt cost) . reverse
      payableAt asked x = payableCostAt (Just modes) Nothing board sources x extra spending narrowing boardReads pid oid asked
   in if readsAnnouncedX spell pid oid cost gs || Activatable.criterionReadsX cost || Cost.growthFeeds Binding.variableX (Cost.Type.components cost)
        then Just (greatestOf (gateXs boardReads pid oid gs cost))
        else
          if Cost.hasVariable cost
            then Cost.greatestPayableX (greatestOf (pricedXs boardReads pid oid gs cost)) mCeiling payableAt cost
            else mCeiling

-- CR 601.2b: the greatest amount of mana (Chorus of the Conclave) announceable
-- under the slot, ahead of X: the greatest at any X a gate asks (gateXs), or
-- Nothing where any amount is payable (Cost.endlessX's question). Never through
-- the cost's own {X}: a reduction reading X would read the amount as X.
-- cr-601-2b-chorus-of-the-conclave-s-amount-is-bounded-past-torgaar-s-dearer-least-x
-- proves it.
affordableAmount :: Seq.Seq ModeIndex.ModeIndex -> [AppliedReduction.AppliedReduction] -> ManaSpending.ManaSpending -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> SlotName.SlotName -> Cost.Type.Cost Keyword.Type.Keyword -> Maybe Natural.Type.Natural
affordableAmount modes extra spending narrowing pid oid gs slot cost =
  let boardReads = proposalReads pid oid gs
      board = castSnapshot pid oid gs
      sources = castSources board pid oid
      payableWith symbols x n = payableCostAt (Just modes) Nothing board sources x extra spending narrowing boardReads pid oid (Cost.withManaBeside symbols (Cost.substituteCounts (Map.singleton slot n) cost))
      payableAt = payableWith []
      climb x n = if payableAt x (n + 1) then climb x (n + 1) else n
      xs = filter (\x -> payableAt x 0) (gateXs boardReads pid oid gs cost)
   in if Foldable.any (\x -> payableWith [ManaSymbol.Endless (ManaSymbol.Generic 1)] x 0) xs
        then Nothing
        else Just (Foldable.maximum (0 : fmap (\x -> climb x 0) xs))

-- CR 118.8a / 601.2f: additional costs summed. Nothing for the empty list.
costTotal :: [Cost.Type.Cost Keyword.Type.Keyword] -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
costTotal costs = case costs of
  [] -> Nothing
  cost : rest -> Just (Foldable.foldl' Cost.plus cost rest)

-- CR 702.120a: every escalate cost, once for each mode chosen beyond the first.
-- The rule states no "may", so this is folded into the candidate costs rather
-- than asked.
--
-- The guard is there because `chosen - 1` underflows at zero modes.
escalateTotal :: [Cost.Type.Cost Keyword.Type.Keyword] -> Natural.Type.Natural -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
escalateTotal costs chosen =
  costTotal (Foldable.concat (List.genericReplicate (if chosen <= 1 then 0 else chosen - 1) costs))

-- CR 700.2h: the summed costs printed before the chosen modes. Owed rather than
-- asked. Over the chosen SEQUENCE, so a mode chosen twice is charged twice (CR
-- 700.2d).
modeCostTotal :: Map.Map ModeIndex.ModeIndex (Cost.Type.Cost Keyword.Type.Keyword) -> Seq.Seq ModeIndex.ModeIndex -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
modeCostTotal costs chosen =
  costTotal (Maybe.mapMaybe (\index -> Map.lookup index costs) (Foldable.toList chosen))

-- CR 118.3c: does this cost ask mana, which its payer may decline to produce? A
-- {0} asks none (CR 118.5).
addsMana :: Cost.Type.Cost Keyword.Type.Keyword -> Bool
addsMana = Foldable.any (\(ManaCost.MkManaCost symbols) -> Foldable.any (/= ManaSymbol.Generic 0) symbols) . Cost.Type.mana

-- CR 601.2b: could casting `oid` as `candidates` be announced in a way that a
-- `bare` cast would not offer (OfferedCast.bare) -- mana added, an optional cost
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
-- this modal spell's modes, or Nothing when entwining is not on offer.
--
-- Every printed mode must be LEGAL (CR 700.2a): otherwise castSpell's own size
-- check would turn the whole cast into a silent no-op. And some candidate cost
-- plus this one must be payable (CR 601.2f).
--
-- `candidates` is handed in rather than read from `Cost.costsFor`: a candidate
-- cost is offered BY ZONE, and CR 601.2a has already moved the card.
entwineOffer :: PlayerId.PlayerId -> ObjectId.ObjectId -> [([AppliedReduction.AppliedReduction], ManaNarrowing.ManaNarrowing, ManaSpending.ManaSpending, Cost.Type.Cost Keyword.Type.Keyword)] -> PricedBoard -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
entwineOffer pid oid candidates priced@(MkPricedBoard (MkProposalReads _ spell _) (Snapshot.MkSnapshot {Snapshot.state = gs}) _ pools) = case Game.faceOf oid gs of
  Nothing -> Nothing
  Just face -> do
    cost <- costTotal (Keyword.entwineCosts (Map.keysSet (PC.keywords spell)))
    let modal = Face.spell face
        legal = Target.fillableModesGiven StackObjectKind.Spell Nothing (Target.requirementsOf (Card.enchantSlotMap face) modal) pools (Just pid) Map.empty oid (Card.enchantSlotMap face) modal
    Monad.guard (Natural.length legal == Modal.modeCount modal)
    Monad.guard (Foldable.any (\(extra, narrowing, spending, candidate) -> payableOn priced (Just (Seq.fromList (Set.toAscList legal))) extra spending narrowing pid oid (Cost.plus candidate cost)) candidates)
    pure cost

-- CR 601.2f: one candidate cost with every optional additional payment announced
-- so far added to it, one declared N times N times (CR 702.33c, CR 702.157a).
--
-- `face` is the spell's, whose own {X} a candidate paying none fixes at 0 in
-- these costs too (Cost.additionalAtX).
withOptionalPayments :: PlayerId.PlayerId -> GameState.GameState -> Maybe (Face.Face card) -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Cost.Type.Cost Keyword.Type.Keyword -> Cost.Type.Cost Keyword.Type.Keyword
withOptionalPayments pid gs face paid candidate =
  Map.foldrWithKey
    (\keyword times acc -> maybe acc (Foldable.foldl' Cost.plus acc . List.genericReplicate (Foldable.sum times) . Cost.additionalAtX face candidate . OptionalCost.cost) (Cost.optionalCostFor pid gs keyword))
    candidate
    paid

-- CR 601.2b: the announcement of this spell's optional additional costs, each
-- answered as a count, and empty for a player who declared none. A cost each
-- instance pays at most once is one question for all the spell's instances of
-- it, recorded as the first that many (Keyword.paymentLimit says why that is no
-- choice); one Keyword.paidPerInstance names is a question per instance (CR
-- 702.56b, 702.157b, 702.174a), and any other is one question for its
-- instances' combined count.
--
-- Two conditions per cost:
--
--   1. The spell HAS that keyword, as some candidate's announcement makes it:
--      `questions` is optionalQuestions over the candidates' boards, and one is
--      asked only where a candidate `allows` it beside what is declared. CR
--      702.103b's bestowed spell is no creature spell, so an effect may give it
--      a cost its other candidates lack, or the reverse.
--   2. Some candidate cost plus this one is payable (CR 601.2f) beside the
--      answers already given. How high a multikicker count may go is not gated
--      here: castProposed rejects a total nothing can pay.
--
-- CR 700.2a's mode legality is NOT tested: kicker widens no mode choice.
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
-- `reaches`, given for a `bare` cast alone (OfferedCast.bare), says whether what
-- is declared can still make a complete announcement, given the questions left.
-- A cost no such announcement pays is not offered, and one every such
-- announcement pays is declared unasked, there being nothing left to choose.
announceOptionalCosts :: (key -> GameState.GameState) -> (key -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Bool) -> [[(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)]] -> Seq.Seq ModeIndex.ModeIndex -> PlayerId.PlayerId -> ObjectId.ObjectId -> [(key, (Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural] -> [Natural.Type.Natural], ([AppliedReduction.AppliedReduction], ManaNarrowing.ManaNarrowing, ManaSpending.ManaSpending, Cost.Type.Cost Keyword.Type.Keyword)))] -> Maybe ([OptionalQuestion] -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Bool) -> [OptionalQuestion] -> GameState.GameState -> Game.Type.Game (Maybe (Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural)))
announceOptionalCosts boardOf allows splicings modes pid sid candidates reaches questions gs =
  let -- Priced on the board this one more declaration and the candidate would
      -- make (CR 601.2c's slots, castAimable).
      --
      -- `lawful` is `paid` with each answer held to its limit: an answer past one
      -- rejects the cast in castProposed, and closes no later question.
      --
      -- The face's own optional costs are asked about later, so each is priced
      -- with any that widens what the spell targets (printedDeclarations):
      -- cr-601-2f-under-kopala-cleaver-blow-s-replicate-is-asked-for-the-target-a-payment-allows
      payable question (paid, lawful) =
        let declared = declareOptional question paid
            pricedAt (key, (among, (extra, narrowing, spending, candidate))) printed cards =
              let board = bindAnnounced printed sid (stampSpliced (fmap fst cards) sid (Cost.stampPaidCosts declared sid (boardOf key)))
                  face = Game.faceOf sid board
                  owed = Cost.plus (withOptionalPayments pid gs face paid candidate) (Cost.additionalAtX face candidate (questionCost question))
               in payableCost (among declared) (Just modes) Nothing extra spending narrowing (proposalReads pid sid board) pid sid board (withPrintedPayments face printed (Foldable.foldl' Cost.plus owed (fmap snd cards)))
         in Foldable.any (\priced -> allows (fst priced) (declareOptional question lawful) && Foldable.any (\printed -> Foldable.any (pricedAt priced printed) splicings) (printedDeclarations (Game.faceOf sid (boardOf (fst priced))))) candidates
      -- What `times` payments record: a once-each cost as that many instances
      -- paid once, an unlimited one as one combined count, an instance asked
      -- apart as its own entry (Cost.nextPromise reads it back for a gift).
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
  OptionalCost.MkOptionalCost cost limit <- Maybe.maybeToList (Cost.optionalCostFor pid gs keyword)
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
-- additional cost's declaration (gateDeclarations, printedDeclarations),
-- priced on the board it stamps, so a reduction "if it's bargained" lowers the
-- total too.
--
-- `boardReads` is proposalReads of `board`, and `payable` is handed
-- proposalReads of the board it is asked on: `boardReads` where no declaration
-- stamps anything new.
--
-- `admits` is asked of each stamped board: CR 601.2e takes back a declaration
-- it refuses, so none is priced.
--
-- CR 601.2c / 700.2h: and with SOME of the mode selections pricedSelections
-- names. `payable` is told the declaration and the selection, so targets and
-- price are asked of the same ones (bloodchief-s-thirst-is-not-offered-*).
--
-- CR 702.47d / 601.2f: and with SOME of the splices whose targets could lower
-- the total (loweringSplices).
payableDeclaring :: (GameState.GameState -> Bool) -> (Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> ProposalReads -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool) -> ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableDeclaring admits payable boardReads@(MkProposalReads _ spell _) pid oid board cost =
  let unpaid = maybe False (Map.null . Object.paidCosts) (Game.lookupObject oid board)
      modeCosts = foldMap Face.modeCosts (Game.faceOf oid board)
      withModes modes priced = maybe priced (Cost.plus priced) (modeCostTotal modeCosts =<< modes)
      face = Game.faceOf oid board
      declaring (paid, printed) =
        let stamped = bindAnnounced printed oid (Cost.stampPaidCosts paid oid board)
            asked = payable paid
            stampedReads = if Map.null paid && Map.null printed && unpaid then boardReads else proposalReads pid oid stamped
            -- Nothing spliced first, so no splice is looked for where the
            -- spell is payable without one.
            -- CR 601.2a: its targets are judged with the spell on the stack:
            -- cr-601-2a-under-hinata-kodama-s-reach-is-offered-for-the-splice-target-its-move-frees
            onStack = Game.asSpell pid oid stamped
            splicings = List.subsequences (loweringSplices spell pid oid stamped (spliceable pid oid (Target.wholePools onStack)))
            askedWith cards modes = asked modes stampedReads (stampSpliced (fmap fst cards) oid stamped) (Foldable.foldl' Cost.plus (withModes modes (withPrintedPayments face printed (withOptionalPayments pid board face paid cost))) (fmap snd cards))
         in Foldable.any (\cards -> Foldable.any (askedWith cards) (pricedSelections pid oid stamped)) splicings
   in Foldable.any
        declaring
        ( do
            paid <- filter (\paid -> admits (Cost.stampPaidCosts paid oid board)) (Cost.gateDeclarations (Map.keysSet (PC.keywords spell)))
            fmap ((,) paid) (printedDeclarations face)
        )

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

-- CR 702.47c: the priced board with these cards spliced onto the spell. The
-- board's reads and target pools stand.
--
-- Unprinted: a cost change or target asking for a keyword splice can give, which
-- would need them taken afresh.
splicedUnder :: [ObjectId.ObjectId] -> ObjectId.ObjectId -> PricedBoard -> PricedBoard
splicedUnder cards sid priced@(MkPricedBoard boardReads snapshot sources pools)
  | Foldable.null cards = priced
  | otherwise =
      let spliced = Snapshot.withState (stampSpliced cards sid (Snapshot.state snapshot)) snapshot
       in MkPricedBoard boardReads spliced sources pools {Target.board = spliced}

-- CR 702.47a/b: the splice ability a card in the caster's hand offers the spell
-- being cast, with the cost it adds -- the first one whose [quality] the spell
-- has, and only if every target the card's text asks for can be chosen. Read
-- off the card's PROJECTED keywords, so a granted splice is offered too.
spliceOffer :: PlayerId.PlayerId -> ObjectId.ObjectId -> Target.Pools -> ObjectId.ObjectId -> Maybe (ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)
spliceOffer pid sid pools cid = do
  let gs = Snapshot.state (Target.board pools)
  face <- Game.faceOf cid gs
  splicing <- Foldable.find (\splicing -> PlayerEffect.matchesObjectFrom (PlayerEffect.liveSource (Just cid)) (Splice.onto splicing) sid gs) (Keyword.splices (Map.keysSet (Projection.keywordsOf cid gs)))
  let -- CR 612.1: the text under the text changes reaching the spell.
      modal = Face.spell (textChangedSpell sid gs face)
      -- CR 702.47c: the spell it is spliced onto keeps its own targets beside these.
      requirements = foldMap (\host -> Target.requirementsOf (Card.enchantSlotMap host) (Face.spell (textChangedSpell sid gs host))) (Game.faceOf sid gs) <> Target.requirementsOf Map.empty modal
      fillable = Target.fillableModesGiven StackObjectKind.Spell Nothing requirements pools (Just pid) Map.empty sid Map.empty modal
      every = List.genericTake (Modal.modeCount modal) (fmap ModeIndex.MkModeIndex [0 ..])
  Monad.guard (Foldable.all (\x -> Set.member x fillable) every)
  pure (cid, Splice.cost splicing)

-- CR 702.47a: every splice the caster's hand offers the spell, the spell's own
-- card left out while it is still there (CR 601.2a).
spliceable :: PlayerId.PlayerId -> ObjectId.ObjectId -> Target.Pools -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)]
spliceable pid sid pools = Maybe.mapMaybe (spliceOffer pid sid pools) (filter (/= sid) (Game.zoneMembers Zone.Hand pid (Snapshot.state (Target.board pools))))

-- CR 702.47d / 601.2f: the splices among `offers` whose targets could lower the
-- total: those adding one, where a cost change reads the targets. `spell` is
-- the spell's projection (Cost.asSpellProjected). Proved by
-- cr-601-2f-under-hinata-kodama-s-reach-is-offered-for-the-target-torrent-of-stone-adds
loweringSplices :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)] -> [(ObjectId.ObjectId, Cost.Type.Cost Keyword.Type.Keyword)]
loweringSplices spell pid sid gs offers
  | Cost.readsTargets spell pid sid gs = filter (\(cid, _) -> not (Map.null (splicedSlots sid (stampSpliced [cid] sid gs)))) offers
  | otherwise = []

-- CR 702.27a's "if the buyback cost was paid", written onto the spell's stack
-- incarnation. Never cleared: CR 400.7 ends the record with the incarnation.
stampBoughtBack :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampBoughtBack sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.boughtBack = True}) sid (GameState.objects gs)
    }

-- CR 601.2b: record on the spell the keyword that offered the candidate the
-- announcement settled on. A rejected proposal takes it back with the spell.
stampCastUsing :: Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampCastUsing castFor sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castUsing = castFor}) sid (GameState.objects gs)
    }

-- CR 702.152b: which instance of that keyword was paid for
-- (CandidateCost.instanced).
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

-- CR 400.7g: record on the spell the granted ability that ALLOWED it to be
-- cast, NOT the cost paid (`castUsing`). CR 611.2f's keywords join it
-- (castGrantsOf).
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
-- cast (CR 611.2f), then `held`, the keywords the exile permission it is cast
-- under gives it (CR 400.7h, 613.1f).
castGrantsOf :: [Keyword.Type.Keyword] -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> [Keyword.Type.Keyword] -> GameState.GameState -> [Keyword.Type.Keyword]
castGrantsOf held castFor sid rows gs = Maybe.maybeToList (grantedCastKeyword castFor sid gs) <> rows <> held

-- CR 400.7g's premise, asked of the keyword CR 601.2b's announcement settled
-- on: does it ALLOW the card to be cast, and was it GRANTED rather than
-- printed?
--
-- An alternative cost that states no permission (evoke, dash) carries nothing
-- here; Event.castForGrant stores its battlefield half (CR 611.3d). A
-- REGRESSION FENCE: no card in data/cards/ reads the keywords of a spell cast
-- for such a cost.
--
-- Warp passes it too
-- (docs/decisions/whether-a-warp-granted-to-a-card-in-a-hand-carries-onto-the-spell.md).
--
-- A printed keyword is in every projection of the spell already, so carrying it
-- would report CR 113.2c's two instances of one ability (data/scenarios/cast's
-- "CR 613.1f a PRINTED flashback is ONE instance on the spell it was cast
-- for"). Printed means copiable (CR 707.2), NOT on the face, for a card that is
-- a copy.
grantedCastKeyword :: Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Maybe Keyword.Type.Keyword
grantedCastKeyword castFor oid gs = do
  keyword <- castFor
  let copiable = Projection.copiableCharacteristics oid gs
  Monad.guard (not (Foldable.null (Keyword.permissionsFor (PC.cardTypes copiable) keyword)) || not (Foldable.null (Keyword.warpCosts (Set.singleton keyword))))
  Monad.guard (not (Map.member keyword (PC.keywords copiable)))
  pure keyword

-- | CR 607.2a: the link `oid` has, in exile in `before`, to the object that
-- exiled it, which the move out drops with the card (CR 400.7).
exileLinkLeaving :: ObjectId.ObjectId -> GameState.GameState -> Maybe ExileLink.ExileLink
exileLinkLeaving oid before
  | Game.zoneOf oid before == Just Zone.Exile = Map.lookup oid (Links.exiledWith (GameState.links before))
  | otherwise = Nothing

-- CR 601.2a: record on the spell the zone it was moved to the stack from, and
-- whose hand, library or graveyard that was, which CR 400.7 otherwise forgets.
-- A cast whose origin nothing recorded taxes and discounts nobody.
stampCastFrom :: ObjectId.ObjectId -> Maybe Zone.Zone -> Maybe PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
stampCastFrom sid castFrom pileOf gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castFrom = Just (Game.castOrigin castFrom), Object.castFromPileOf = pileOf}) sid (GameState.objects gs)
    }

-- CR 723.3d: record on the spell that it was cast from the copy CR 723.3c
-- minted, which CR 400.7 would otherwise forget
-- (docs/decisions/what-a-prepared-spell-names.md).
stampCastPrepared :: ObjectId.ObjectId -> Bool -> GameState.GameState -> GameState.GameState
stampCastPrepared sid prepared gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.castPrepared = prepared}) sid (GameState.objects gs)
    }

-- CR 702.143c: record on the spell the turn the card it was became foretold,
-- which CR 400.7 would otherwise forget, whatever cost it was cast for.
--
-- Harmless to the stamp's other readers, which each ask about a card in exile.
stampForetold :: ObjectId.ObjectId -> Maybe Foretelling.Foretelling -> GameState.GameState -> GameState.GameState
stampForetold sid foretold gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.foretold = foretold}) sid (GameState.objects gs)
    }

-- CR 702.140a: records that the spell was announced as a mutating creature
-- spell, stamped when CR 601.2b settles on that candidate.
stampMutating :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampMutating sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.mutating = True}) sid (GameState.objects gs)
    }

-- CR 702.103a: was this the bestow candidate?
castBestowed :: Maybe Keyword.Type.Keyword -> Bool
castBestowed castFor = case castFor of
  Just (Keyword.Type.Bestow _) -> True
  _ -> False

-- CR 702.140a: was this the mutate candidate?
castMutating :: Maybe Keyword.Type.Keyword -> Bool
castMutating castFor = case castFor of
  Just (Keyword.Type.Mutate _) -> True
  _ -> False

-- CR 702.103d, CR 719.3a: the board ONE candidate's cast is judged against, the
-- bestow or prototype stamp and the candidate's own record (stampCastUsing) on
-- it. Only for a state the caller READS: a candidate is priced before the
-- player has chosen it, so none of these may land on the game.
proposedFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> CastAs.CastAs -> GameState.GameState -> GameState.GameState
proposedFor pid oid castAs gs = proposedUnder (Cost.permissionKeywords pid oid gs) pid oid castAs gs

-- proposedFor with `held` the keywords the exile permission the cast is made
-- under gives the spell (CR 400.7h), which the spell on the stack no longer
-- carries (CR 400.7).
proposedUnder :: [Keyword.Type.Keyword] -> PlayerId.PlayerId -> ObjectId.ObjectId -> CastAs.CastAs -> GameState.GameState -> GameState.GameState
proposedUnder held pid oid castAs gs =
  let castFor = CastAs.keyword castAs
      bestowedGs = if castBestowed castFor then Game.stampBestowed oid gs else gs
      -- CR 702.140a's stamp is for the TARGET gate: `targetable` reads it.
      mutatingGs = if castMutating castFor then stampMutating oid bestowedGs else bestowedGs
      prototypedGs = if CastAs.prototyped castAs then Projection.stampPrototyped oid mutatingGs else mutatingGs
      -- CR 601.2c's alternative targets: castAimable trims the slots by the
      -- candidate this tag names.
      usingGs = stampCastUsing castFor oid prototypedGs
   in -- CR 400.7g: a candidate offered by a GRANTED flashback makes a spell that
      -- has flashback (CR 106.6), so it must be priced as one. Inert on a card
      -- not yet on the stack, where the grant itself is in force.
      --
      -- CR 611.2f's keywords join it for CR 601.2h's sake (convoke can make a
      -- spell payable), and CR 400.7h's for CR 601.2f's (undaunted lowers the
      -- total).
      stampCastGrants (castGrantsOf held castFor oid (PlayerEffect.spellKeywords pid oid usingGs) usingGs) oid usingGs

-- CR 601.3a asked of ONE candidate, on the board CR 702.103d judges it on: a
-- prohibition on creature spells leaves a bestow cost alone.
--
-- The prohibition alone, not payability: CR 601.2f's additional costs are
-- announced after this, before anything can say whether it is payable.
--
-- JUDGED exactly per candidate, not under CR 601.3a's lenience
-- (Parun.Engine.PlayerEffect.choiceCouldEscape), which is for a choice parun
-- cannot enumerate (CR 601.2b's X): a player who announced a prohibited
-- candidate would lose the whole casting at CR 601.2e's check.
--
-- The X search is told its candidate because CR 107.3b fixes X for one
-- that pays neither the mana cost nor an alternative cost including X. That
-- also withholds such a candidate from a face printing a floor on X (CR 101.1,
-- Face.minimumX; Mind Grind).
candidateAllowed :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
candidateAllowed pid oid proposed candidate =
  let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
      choice = candidateChoice pid oid board candidate
      fixedBelow least = case choice of
        VariableChoice.FixedAt x -> x < least
        _ -> False
      fixedBelowFloor = case Game.faceOf oid board of
        Just face ->
          fixedBelow (Face.minimumX face)
            && Cost.hasVariable (Cost.Type.MkCost (Face.manaCost face) [])
        Nothing -> False
      -- CR 118.9 / 101.2: does it pay some other cost than the mana cost, where
      -- an effect says the caster can't?
      barred = PlayerEffect.prohibitsAlternativeCosts pid board && maybe True (\face -> Maybe.isNothing (manaCostPaid (Cost.asSpellProjected pid oid board) face candidate)) (Game.faceOf oid board)
   in not barred && not fixedBelowFloor && not (PlayerEffect.prohibitsCasting pid oid choice board)

-- CR 107.3: the X a candidate's announcement leaves, on the board it produces
-- (proposedFor). CR 107.3c's defined X must come first, whatever the candidate
-- pays: CR 107.3a and 107.3b each apply only where the text defines none.
candidateChoice :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> VariableChoice.VariableChoice
candidateChoice pid oid board candidate = case Cost.castChoice pid oid board of
  VariableChoice.Announced
    | freeX oid board -> VariableChoice.Announced
    | otherwise -> Cost.variableChoice (CandidateCost.cost candidate)
  choice -> choice

-- CR 107.3f: is X in this spell's text and no longer in its mana cost, an
-- effect having set that cost to one without the {X} it prints? Its caster then
-- announces any X, whatever cost is paid: CR 107.3b's 0 is for a spell with an
-- {X} in its mana cost. So for what a permanent enters with:
-- docs/decisions/what-x-a-permanent-whose-set-cost-has-none-enters-with.md
freeX :: ObjectId.ObjectId -> GameState.GameState -> Bool
freeX oid gs = case Game.faceOf oid gs of
  Just face -> Cost.choosesX face && Maybe.isJust (PC.setManaCost (Projection.project oid gs)) && AnnouncedX.readBy face
  Nothing -> False

-- CR 601.2b: does a cast of `oid` for `cost` leave an X to announce?
hasX :: ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
hasX oid gs cost = Cost.hasVariable cost || freeX oid gs

-- CR 601.3 / 601.2e: does the permission `way` (a castWays option) admit the
-- spell `candidate` makes, on the board its choice produces? At the X `x` where
-- one is named, else at every X the candidate leaves; CR 107.3b's fixed X
-- either way
-- (cr-601-3-molten-disaster-cast-through-fist-of-suns-is-not-cast-under-glarb).
--
-- Asked of each way and each X together, since one X must be both admitted and
-- payable (CR 601.2):
-- cast-permission/cr-601-3-molten-disaster-under-glarb-is-not-offered-where-no-payable-x-reaches-mana-value-4
wayAdmits :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Bool
wayAdmits x pid oid proposed candidate way =
  let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
   in PlayerEffect.admitsUnder (choiceAt x pid oid board candidate) pid way oid board

-- CR 601.2 / 601.3: the X's of `costXs` at which one of `ways` admits the
-- spell (`admits`, wayAdmits at an X) and `aims` leaves it, the two asked of one
-- X together. An announced X is asked also where a way's verdict changes
-- (PlayerEffect.reachableXs), which `costXs` may miss. `board` is the one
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
-- board candidateAllowed judged it on? True for a candidate no effect applied.
-- Proved by
-- spoils-of-war-under-fires-of-invention-is-re-asked-at-the-chosen-opponent-s-x
grantAdmits :: Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
grantAdmits x pid oid proposed candidate = case CandidateCost.granted candidate of
  Nothing -> True
  Just offer ->
    let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
     in Foldable.elem offer (PlayerEffect.ratherThanManaCost (choiceAt (Just x) pid oid board candidate) pid oid board)

-- CR 107.3: the X a candidate is judged at: the X `x` where one is named,
-- else every X it leaves (candidateChoice); CR 107.3b's fixed X either way.
choiceAt :: Maybe Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> VariableChoice.VariableChoice
choiceAt x pid oid board candidate = case (candidateChoice pid oid board candidate, x) of
  (VariableChoice.FixedAt fixed, _) -> VariableChoice.FixedAt fixed
  (_, Just at) -> VariableChoice.Defined (Set.singleton at)
  (own, Nothing) -> own

-- CR 601.2c asked of ONE candidate, on the same board CR 702.103d judges it on:
-- a bestowed cast is announceable only where a creature is. An announcement CR
-- 601.2e would take straight back is withheld, not a choice made for the
-- player.
--
-- Not part of `candidateAllowed`: CR 601.2f's additional costs land between
-- them and can add target slots, so castProposed asks fillability again at CR
-- 601.2c.
--
-- `x` is the X it is asked at, or Nothing for any (fillableXs narrows those),
-- `modes` is targetable's, and `proposed` carries the declaration asked about.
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

-- CR 601.2b / 601.2c / 601.2e: where a target reads the X, a candidate is
-- castable only at an X that both fills its targets and pays its cost: of the
-- cost's own values (`costXs`, gateXs) and the bound's (Activatable.boundXs),
-- the ones its targets fill at (data/scenarios/cast's "Stir the Grave is not
-- offered where no X pays the cost and names a target"). `costXs` unchanged
-- otherwise. The bound's are asked only of an X the caster announces: CR
-- 107.3b's fixed X and CR 107.3c's defined X are `costXs` already.
--
-- So where a permanent's protection or hexproof names a quality the X may give
-- the spell (CR 702.16b / 202.3e): `aimedXs` samples it. Proved by
-- death-wind-is-not-offered-where-lavabrink-venturer-escapes-every-payable-x
-- and, for a slot only the announcement gives the spell,
-- nyxborn-hydra-is-not-offered-under-aether-storm-where-no-payable-x-can-target
--
-- And only at an X whose spell has the ability offering the candidate
-- (offeredXs). A REGRESSION FENCE.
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
-- `fillsAt` whether an X leaves its targets legal.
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
-- caster announces asked also where that verdict changes (Cost.keywordXs):
-- henzie-does-not-offer-endless-one-a-blitz-three-mountains-cannot-bring-to-mana-value-4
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
-- board its own choice produces and at its own X. cardGatesOk's lookahead lets
-- the cast begin; this withholds the candidates the permission does not name:
-- cast-permission/cr-601-3e-serra-paragon-admits-the-prototyped-assembler-and-not-the-printed-one
candidateInZone :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
candidateInZone pid oid name proposed candidate =
  let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
      choice = candidateChoice pid oid board candidate
   in case (Game.zoneOf oid board, proposedFace oid name board) of
        (Just zone, Just face) -> permittedFrom choice pid oid face board zone
        (Nothing, Just _) -> permittedOutside choice pid oid name board
        _ -> False

-- CR 400.11 / 601.3: may this player cast this stand-in for a card outside the
-- game (Event.offerOutside)? A CastFrom permission opening outside the game
-- allows it, or the open permission the stand-in carries: a companion's
-- (Companion.offer), or, for a copy a StoredEffects.copyCasts row stands in
-- (GameState.copyStandIns), the row's. The row's is a permission to cast "a
-- spell with that name", so it admits only the face `name` is the row's name.
permittedOutside :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
permittedOutside choice pid oid name gs =
  not (Foldable.null (PlayerEffect.castPermissionsFrom choice pid CastOrigin.OutsideTheGame oid gs))
    || (maybe (Map.member oid (GameState.outsideFinds gs)) ((== name) . ActiveCopyCast.name) (Game.copyCastOf oid gs) && not (Foldable.null (Expiry.openPermissions pid oid gs)))

-- CR 601.3: the zones a spell can be cast from at all, in the engine's
-- canonical order. A permission scoped to a search is castableWhileSearching's.
castZones :: [Zone.Zone]
castZones = [Zone.Hand, Zone.Graveyard, Zone.Exile, Zone.Command, Zone.Library, Zone.Battlefield]

-- May THIS player cast THIS half of THIS object from this zone of castZones?
permittedFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Zone.Zone -> Bool
permittedFrom choice pid oid face gs zone = case zone of
  -- CR 304.1 / 307.1: the rules' own allowance is worded "from their hand", so
  -- the owner (CR 400.3) needs no permission. zoneCandidates offers every
  -- player's hand, hence the conjunct.
  Zone.Hand -> ownedBy pid oid gs || PlayerEffect.mayCastFrom choice pid Zone.Hand oid gs
  Zone.Graveyard -> permitsCastFromGraveyard choice pid oid face gs
  Zone.Exile -> permitsCastFromExile choice pid oid face gs
  -- CR 903.8: a FORMAT's permission, not a card's, owner test included.
  Zone.Command -> Commander.canCastFromCommandZone pid oid gs
  -- CR 601.3. CastingPermission.CastFromLibraryWhileSearching is deliberately
  -- NOT read here: it is castableWhileSearching's.
  Zone.Library -> PlayerEffect.mayCastFrom choice pid Zone.Library oid gs
  -- Spellmorph's, for the permanent's controller, whoever cast it.
  Zone.Battlefield -> Projection.controllerOf oid gs == Just pid && Cost.familyPermissionOpens KeywordFamily.Morph Zone.Battlefield pid oid face gs
  -- No other zone is in castZones.
  _ -> False

-- CR 601.3: may this player cast this half of this exiled card? Any one
-- permission suffices: one the card carries (exileOpen), or a player's CastFrom
-- grant naming exile.
--
-- CR 716.3d's "it can't be cast as an Adventure THIS WAY" scopes to that rule's
-- own permission (heldAdmits), so another still allows the Adventure face:
-- cast-restriction/cr-716-3d-another-effect-s-permission-to-play-the-exiled-card-allows-its-adventu
permitsCastFromExile :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastFromExile choice pid oid face gs =
  exileOpen True pid oid face gs
    || PlayerEffect.mayCastFrom choice pid Zone.Exile oid gs
    || flashforwardOpens pid oid face gs

-- Does flashforward let `pid`, the exiled card's owner, cast it for that cost?
-- No way of castWays', so candidatesWithWays withholds every other cost
-- (a-boltfire-in-exile-is-not-cast-for-one-red-mana).
flashforwardOpens :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
flashforwardOpens pid oid face gs = ownedBy pid oid gs && Cost.familyPermissionOpens KeywordFamily.Flashforward Zone.Exile pid oid face gs

-- The permissions an exiled card carries for itself: a cast one of these admits
-- pays none of a player's CR 601.3 CastFrom grant's additional costs
-- (castWays). `foretold` says whether CR 702.143a's permission counts, which
-- castWays asks only of a foretell cost.
exileOpen :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
exileOpen foretold pid oid face gs =
  exileGranted foretold pid oid face gs
    || Cost.ownPermissionOpens Zone.Exile pid oid face gs

-- exileOpen's permissions other than the card's own text: what a card exiled
-- face down may still be cast under, its text being none until it is turned up
-- (CR 406.3a, faceDownGateOk).
exileGranted :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
exileGranted foretold pid oid face gs =
  Foldable.any (heldAdmits oid face gs) (Expiry.openPermissions pid oid gs)
    || Cost.permitsCastPlotted pid oid gs
    || (foretold && Cost.permitsCastForetold pid oid gs)
    || permitsCastPrepared pid oid gs
    || permitsCastWarped pid oid gs

-- CR 723.3c: the prepared permanent's controller may cast the copy for as long
-- as it remains in exile.
--
-- Read LIVE off the permanent the copy names, NOT stamped at the mint: CR
-- 613.1b can move the permanent's CONTROLLER while the copy sits in exile.
permitsCastPrepared :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsCastPrepared pid oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just copy -> case Prepare.preparedCopyOf copy of
    Nothing -> False
    Just permanentId -> Prepare.copyStands oid gs && Projection.controllerOf permanentId gs == Just pid

-- May `face` be cast under this held permission? CR 716.3d: not the Adventure
-- face under a permission that rule itself wrote. CR 601.3: nor a spell none of
-- whose card types (CR 205.2b) the permission's per-type budget has left
-- (unspentTypes), the types projected on `board`, the proposal's stamp of
-- `oid`:
-- cr-601-3-aminatous-augury-casts-hill-giant-as-the-artifact-encroaching-mycosynth-made-it
--
-- CR 601.3e: nor a spell without the quality the permission states, judged on
-- `board` (chandra-hopes-beacon-casts-stomp-and-not-bonecrusher-giant).
heldAdmits :: ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
heldAdmits oid face board permission =
  not (Card.isAdventure face && ExilePlayPermission.origin permission == PlayPermissionOrigin.Adventure)
    && verbAdmits face permission
    && maybe True (not . Set.null) (unspentTypes (PC.cardTypes (Projection.project oid board)) permission)
    && Filter.matches (Projection.sourceContext board (Just (ExilePlayPermission.player permission)) (ExilePlayPermission.source permission)) (Projection.viewOfObject oid board) (ExilePlayPermission.matching permission)

-- CR 601.3 / 716.3: may `face` be cast under this permission's verb?
-- Proved by
-- cr-716-3-mosswood-dreadknight-casts-dread-whispers-from-its-graveyard-but-not-the-creature
-- and the-omenkeel-plays-an-exiled-mdfc-by-its-land-face-and-casts-none-of-the-cards
verbAdmits :: Face.Face Card.Type.Card -> ExilePlayPermission.ExilePlayPermission -> Bool
verbAdmits face permission = case ExilePlayPermission.verb permission of
  PermissionVerb.CastAsAdventure -> Card.isAdventure face
  PermissionVerb.PlayLand -> False
  PermissionVerb.Cast -> True
  PermissionVerb.Play -> True

-- CR 305.1 / 601.3: does a permission with this verb let a land be played (CR
-- 305.9)?
verbPlaysLand :: PermissionVerb.PermissionVerb -> Bool
verbPlaysLand verb = case verb of
  PermissionVerb.Play -> True
  PermissionVerb.PlayLand -> True
  PermissionVerb.Cast -> False
  PermissionVerb.CastAsAdventure -> False

-- CR 601.3: does some open permission in Object.playPermissions name this
-- player and admit this face?
permitsCastUnderPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastUnderPermission pid oid face gs = Foldable.any (heldAdmits oid face gs) (Expiry.openPermissions pid oid gs)

-- CR 601.3 / 205.2b: which of `types` a spell may still be cast as under this
-- permission's per-type budget (PlayAllowance.EachCardTypeBut); Nothing for a
-- permission with no such budget.
unspentTypes :: Set.Set CardType.CardType -> ExilePlayPermission.ExilePlayPermission -> Maybe (Set.Set CardType.CardType)
unspentTypes types permission = case fmap PlayBudget.remaining (ExilePlayPermission.budget permission) of
  Just (PlayAllowance.EachCardTypeBut spent) -> Just (Set.difference types spent)
  _ -> Nothing

-- The land side of permitsCastUnderPermission (CR 305.9 / 601.3;
-- cr-305-9-ragavan-s-exiled-mountain-may-not-be-played), by any land face (CR
-- 712.9).
--
-- permitsCastFromExile's other disjuncts permit a CAST alone (CR 702.170d,
-- 702.143a, 702.185a).
permitsLandPlayUnderPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsLandPlayUnderPermission pid oid gs =
  Foldable.any (verbPlaysLand . ExilePlayPermission.verb) (Expiry.openPermissions pid oid gs)

-- CR 118.14: how may this player spend mana toward casting THIS object, as the
-- object lies right now?
--
-- BEFORE CR 601.2a's move and nowhere after it: Object.newIncarnation clears
-- the permission (CR 400.7), so this answers AsProduced for a spell already on
-- the stack.
--
-- The first open permission is the one the cast is made under on a board
-- underHeld narrowed.
spendingFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaSpending.ManaSpending
spendingFor pid oid gs = case Expiry.openPermissions pid oid gs of
  permission : _ -> ExilePlayPermission.spending permission
  [] -> ManaSpending.AsProduced

-- CR 118.14: `offered`, the rider an offering effect or a standing permission
-- states, joined with the one riding an exile permission.
--
-- The wider wins, CR 118.14 never restricting (Parun.CastSpec's
-- PickpocketAnyType for the offer, data/scenarios/cast-restriction's Dire Fleet
-- Daredevil scenarios for the permission). The case where BOTH say AnyType is a
-- regression fence, no card in data/cards/ carrying an offer over a card that
-- also holds the permission.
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
manaCostSpending pid oid face candidate gs spending
  | Foldable.null (PlayerEffect.manaCostGrants pid oid gs) = spending
  | otherwise = maybe spending (\owed -> withManaCost owed spending) (face >>= \f -> manaCostPaid (Cost.asSpellProjected pid oid gs) f candidate)

-- CR 609.4b: `spending` with the symbols `owed` accounts for payable by mana of
-- any type.
withManaCost :: ManaCost.ManaCost -> ManaSpending.ManaSpending -> ManaSpending.ManaSpending
withManaCost owed = widerSpending (ManaSpending.AnyTypeOn owed Nothing)

-- CR 601.2f / 118.9: the mana cost a cast for `candidate` pays; Nothing where it
-- pays an alternative cost instead. Cost.candidateFace's, with the mana
-- it is a prefix of: any additional mana Cost.plus appended.
manaCostPaid :: PC.ProjectedCharacteristics -> Face.Face card -> CandidateCost.CandidateCost -> Maybe ManaCost.ManaCost
manaCostPaid spell printedFace candidate = do
  Monad.guard (not (CandidateCost.alternative candidate) && Maybe.isNothing (CandidateCost.granted candidate) && Maybe.isNothing (CandidateCost.printedAlternative candidate))
  let face = Cost.candidateFace spell candidate printedFace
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
-- mana cost does not account for. Only widerSpending's AnyTypeOn arm may ask,
-- AnyType being handled ahead of it.
riderOf :: ManaSpending.ManaSpending -> Maybe ManaFilter.ManaFilter
riderOf spending = case spending of
  ManaSpending.AnyColor which -> Just which
  ManaSpending.AnyTypeOn _ rest -> rest
  ManaSpending.AnyType -> Nothing
  ManaSpending.AsProduced -> Nothing

-- CR 702.185a: may this player cast this WARPED card? Its owner may, on a turn
-- later than the one it was exiled on (Object.warped, CR 702.185b). "For as
-- long as it remains exiled" needs no conjunct: the stamp is per-incarnation
-- (CR 400.7).
permitsCastWarped :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsCastWarped pid oid gs = Maybe.fromMaybe False $ do
  obj <- Game.lookupObject oid gs
  turn <- Object.warped obj
  pure (Object.owner obj == pid && TurnRegisters.turnNumber (GameState.turn gs) > turn)

-- The objects in a castable zone that this player might cast, BEFORE any
-- permission is consulted: the one list both the offer and the gate must read.
--
-- EXILE is the shared zone rather than Game.zoneMembers, which files it by
-- OWNER: a CR 601.3 permission may name a player who does not own the card. Of
-- a HAND, A GRAVEYARD and a LIBRARY every player's is offered for that reason.
--
-- The command zone keeps the owner-filed list (CR 903.8).
--
-- A card exiled FACE DOWN is a candidate too: CR 601.3f is faceDownGateOk's.
zoneCandidates :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
zoneCandidates zone pid gs = case zone of
  Zone.Exile -> Set.toList (GameState.exile gs)
  Zone.Battlefield -> Set.toList (GameState.battlefield gs)
  Zone.Hand -> Game.ownedMembers zone Nothing gs
  Zone.Graveyard -> Game.ownedMembers zone Nothing gs
  Zone.Library -> Foldable.concatMap (\owner -> pileCandidates zone owner gs) (Game.stillPlaying gs)
  _ -> Game.zoneMembers zone pid gs

-- What a permission naming ONE player's copy of a zone opens: every member of
-- that pile, except a library, which is its top card alone, as every printing
-- of that permission names it. Game.zoneMembers hands a library back top first.
--
-- CR 401.2 keeps a library hidden, and parun offers this card anyway: every
-- printing of the permission pairs it with a clause that makes the top card
-- visible, and Parun.Engine.Visibility hides it from everyone else.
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
    -- permission. CR 601.3: at every X the cast could still leave, before a
    -- candidate is chosen.
    Just face ->
      let choice = Cost.castChoice pid oid gs
       in Foldable.any (\zone -> Foldable.elem oid (zoneCandidates zone pid gs) && permittedFrom choice pid oid face gs zone) castZones || permittedOutside choice pid oid name gs

-- CR 205.4e, for a legendary instant or sorcery.
--
-- The SPELL's own supertypes and card types are read off its projection on the
-- stack (`spell`), NOT the printed face: CR 205.4b lets an effect grant or
-- remove a supertype, and CR 601.2a starts an effect modifying the spell as it
-- is put on the stack
-- (docs/synthetic-readings/whether-cr-205-4e-sees-a-supertype-the-spell-gains-on-the-stack.md).
-- Proved by cr-205-4e-a-bolt-made-legendary-needs-a-legendary-creature.
legendaryRestrictionOk :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
legendaryRestrictionOk spell pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just _ ->
    let types = PC.cardTypes spell
     in not (Set.member (Supertype.Listed ListedSupertype.Legendary) (PC.supertypes spell) && (Set.member CardType.Instant types || Set.member CardType.Sorcery types))
          || controlsLegendaryCreatureOrPlaneswalker pid gs

-- CR 205.4e's condition, read through the PROJECTION.
controlsLegendaryCreatureOrPlaneswalker :: PlayerId.PlayerId -> GameState.GameState -> Bool
controlsLegendaryCreatureOrPlaneswalker pid gs =
  let qualifies oid =
        Projection.controllerOf oid gs == Just pid
          && Set.member (Supertype.Listed ListedSupertype.Legendary) (Projection.supertypesOf oid gs)
          && ( Projection.isCreatureOf oid gs
                 || Set.member CardType.Planeswalker (Projection.cardTypesOf oid gs)
             )
   in Foldable.any qualifies (GameState.battlefield gs)

-- CR 601.3's PROHIBITION half as printed on the card about ITSELF. ALL of them
-- must hold.
--
-- Read off the face being cast less a layer-6 wipe reaching the spell (CR
-- 113.6e, 613.1f;
-- cr-113-6e-a-humiliated-serra-avenger-is-cast-on-turn-one).
--
-- CR 305.9's "it can't be cast as a spell" rides here too: without it a CR
-- 118.9 waiver would cast a land for free (data/scenarios/exile's "CR 305.9 a
-- hidden Forest is played as the turn's land and never cast for free").
--
-- So does CR 702.127a's second static ability, off the FACE, so the other half
-- is still castable from a hand.
--
-- CR 113.6e: a restriction functions where the card lies and on the stack both,
-- so one a text change reaches only there (CR 612.1) is asked as printed and as
-- the spell words it:
-- cr-113-6e-talaras-battalion-under-swirl-the-mists-needs-the-named-colour-too
--
-- `spell` is Cost.asSpellProjected's answer on `gs`.
printedRestrictionsOk :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
printedRestrictionsOk spell pid oid name gs = case proposedFace oid name gs of
  Nothing -> False
  Just face ->
    let restrictions = foldMap Face.castingRestrictions [Projection.wipedFace spell face, Projection.faceAsCast spell face]
        aftermath = if Keyword.hasAftermath (Face.keywordSet face) then [CastingRestriction.OnlyFrom Zone.Graveyard] else []
     in not (Card.isLand face) && Foldable.all (restrictionMet pid oid gs) (restrictions <> aftermath)

-- The mana a printed "Spend only [colour] mana on X" lets pay the spell's X, as
-- the spell states it. None where an effect set a mana cost with no {X} (freeX),
-- no mana being spent on X
-- (thought-partition-leaves-drain-life-no-mana-to-confine-to-black). `spell` is
-- Cost.asSpellProjected's answer on `gs`.
xConfinement :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Maybe XConfinement.XConfinement
xConfinement spell oid gs = do
  face <- Game.faceOf oid gs
  Monad.guard (not (freeX oid gs))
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
        -- CR 500.1's phases and steps, by CONTAINMENT rather than equality,
        -- since a rider may name a phase that has steps.
        --
        -- CR 109.5: "your end step" is the would-be caster's, `pid`.
        CastingRestriction.DuringPhase (DuringPhase.MkDuringPhase window scope) ->
          Turn.duringRunningTurn named gs (Just window) scope pid
        -- CR 508.3b.
        CastingRestriction.AttackedThisStep -> Turn.attackedThisStep pid gs
        -- CR 506.8b, read off the combat record rather than off
        -- TurnRegisters.phase.
        CastingRestriction.AfterBlockersDeclared -> Turn.afterBlockersDeclared gs
        -- CR 506.8 / 506.8d.
        CastingRestriction.AfterCombat -> Turn.afterCombat gs
        -- CR 506.8a, 506.8d and 506.8e.
        CastingRestriction.BeforeStep target -> Turn.beforeStep target gs
        -- CR 506.8b, 506.8c and 506.8e, read off the phase rather than the
        -- combat record.
        CastingRestriction.DuringCombatBefore target -> Turn.duringCombatBefore target (TurnRegisters.phase (GameState.turn gs))
        -- CR 102.1.
        CastingRestriction.DuringTurn scope -> Turn.duringRunningTurn named gs Nothing scope pid
        -- CR 500.7: the caster's own turns, extra ones included; another player's
        -- turn is never one of them (Serra Avenger's rulings).
        CastingRestriction.NotDuringFirstTurns n -> not (Turn.hasTurnRunning gs pid && Turn.turnsBegun TurnKind.AnyTurn pid gs <= n)
        -- CR 601.3, with the would-be caster as CR 109.5's "you". Against the
        -- board BEFORE CR 601.2a's move, since CR 601.3 asks whether the player
        -- can BEGIN to cast
        -- (illusory-angel-is-not-castable-before-another-spell-this-turn).
        CastingRestriction.OnlyIf condition -> ActivationRestriction.onlyIfHolds Map.empty pid oid gs condition
        -- CR 113.6f, against the board before CR 601.2a's move, where the card
        -- still lies: so an effect's offer (castableWhenOffered) is refused
        -- too, by Haakon's ruling naming Spelljack.
        CastingRestriction.OnlyFrom zone -> Game.zoneOf oid gs == Just zone
        -- A payment rule, not a gate: `xConfinement` hands it to Cost.confineX.
        CastingRestriction.SpendOnlyOnX _ -> True
        -- A payment rule, not a gate: Cost.withSpendRules lays it on every
        -- candidate.
        CastingRestriction.SpendOnly _ -> True

-- CR 709.3a / 716.3a: the half being cast, RECORDED ON THE OBJECT, so that
-- every characteristic read of it resolves to that half alone (CR 709.3b /
-- 716.3b).
--
-- The GATE's writer, and only for a state the caller READS: CR 601.2a's move
-- stamps the incarnation on the stack itself (Event.changeZoneCasting).
--
-- NOT a simulation of that move, before which CR 709.3a and CR 716.3a judge the
-- half: no object is minted (CR 400.7), no CR 616.1 replacement loop runs, and
-- nothing prompts.
--
-- The zone the cast comes FROM is written because the move changes it and a
-- cost adjustment reads it (Filter.WasCastFrom). `stampCastFrom` must write the
-- same value onto the spell, or the gate's price and the payment's diverge. A
-- CR 707.13 copy outside the game (CR 400.11) is cast from no zone at all.
--
-- The object's own ZONE still differs: the CR 601.3 prohibitions want the old
-- one, while the abilities reducing the spell's own cost are projected off
-- Game.asSpell's board, so an effect confined to the old zone (Yixlid Jailer)
-- does not reach them.
--
-- CR 708.4 turns a card face down BEFORE it is put onto the stack, so `facing`
-- is written alongside the half.
asProposed :: ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> GameState.GameState
asProposed oid name facing gs =
  turnedUpForPlay oid facing gs {GameState.objects = Map.adjust (\o -> o {Object.face = Just name, Object.facing = facing, Object.castFrom = Just (Game.castOrigin (Game.zoneOf oid gs)), Object.castFromPileOf = Game.pileHolderOf oid gs}) oid (GameState.objects gs)}

-- CR 700.2: the offer `oid` is cast under lets its caster choose this many more
-- modes than printed (instructedSpell).
stampAdditionalModes :: Natural.Type.Natural -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampAdditionalModes more oid gs
  | more == 0 = gs
  | otherwise = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.insert Binding.additionalModes (Binding.toAmount more) (Object.bindings o)}) oid (GameState.objects gs)}

-- CR 712.9: `asProposed` for a land play, the board a permission is judged on:
-- the land face the player chose where the card has one to choose, and per
-- Kazandu Mammoth's ruling only that face's characteristics.
asPlayed :: ObjectId.ObjectId -> Maybe CardName.CardName -> GameState.GameState -> GameState.GameState
asPlayed oid mName gs = maybe (turnedUpForPlay oid Facing.FaceUp gs) (\name -> asProposed oid name Facing.FaceUp gs) mName

-- CR 712.9 / 101.2: the land faces of `oid` no effect prohibits `pid` from
-- playing, each judged as the face being played
-- (data/scenarios/cast-prohibition's "CR 712.9, 712.16: Conjurer's Ban naming
-- Kazandu Valley stops only that face of Kazandu Mammoth"). `effects` is
-- `pid`'s PlayerEffect.applying list on `gs`, and `obj` is `oid` as layer 1a
-- leaves it.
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
-- announces they are playing it. A card being cast face down (CR 708.4) turns
-- nothing up. A secret commander is turned up likewise. Written as STATE, so the
-- gate, the cost and the announcement all see the turn.
turnedUpForPlay :: ObjectId.ObjectId -> Facing.Facing -> GameState.GameState -> GameState.GameState
turnedUpForPlay oid facing gs = case facing of
  Facing.FaceDown _ -> gs
  Facing.FaceUp -> Commander.unveil oid gs {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = False}) oid (GameState.objects gs)}

-- CR 601.3, 601.2b and 601.2h: correctly timed, in a zone this player may cast
-- it from, fillable, prohibited by nothing, and payable for at least ONE
-- candidate cost.
--
-- Asked of ONE HALF, named (CR 709.3a, CR 716.3a). The name reaches the
-- conjuncts twice, each needed: as an ARGUMENT for those that read the CARD,
-- and as `asProposed`'s STAMP for those that read the OBJECT. And of one FACING
-- (CR 708.4), through the stamp.
castable :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> Bool
castable = castableGiven Nothing Nothing

-- `castable` with the board's control grants and projection handed in, which
-- castableSpells builds once for a whole hand. Nothing is the plain path, kept
-- so a differential test can hold the two against each other.
--
-- Both are exact on a proposal's board: `asProposed` and `proposedFor` stamp
-- only the card being cast, which is off the battlefield (castableSpellsGiven
-- shares nothing with a permanent's cast), and Projection.projectGiven projects
-- such a card afresh whatever the map holds.
-- The supply SWEEP is not shared: CR 601.2a's move is part of the proposal
-- (Game.withoutBeingCast), and a mana ability's rider may read it
-- (data/scenarios/mana's Synthetic Hollow Spring), so it is taken on each
-- proposal's board except where the shared board's own sweep is provably the
-- same (castableUnderHeld).
--
-- CR 601.3: castable under SOME permission the card holds, each asked on a
-- board narrowed to it (heldBoards), since a cast is made under one and that
-- one alone sets its cost, rider and Adventure exclusion.
--
-- `up` is proposalReads of `asProposed oid name Facing.FaceUp gs` where the
-- caller already took them, handed on only to the proposal made on that same
-- board: face up, on `gs` itself.
castableGiven :: Maybe SharedBoard -> Maybe ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> Bool
castableGiven shared up pid oid name facing gs =
  Foldable.any (\(narrowed, board) -> castableUnderHeld shared (if not narrowed && facing == Facing.FaceUp then up else Nothing) pid oid name facing board) (heldBoards pid oid gs)

-- What an enumeration shares among its casts: the board's control grants, its
-- projection, and its supply sweep where CR 601.2a's move leaves that as it is
-- (Cost.castMoveQuiet).
data SharedBoard = MkSharedBoard [Projection.ControlGrant] (Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics) (Maybe Mana.Sources)

-- CR 601.2a: Nothing where the card leaving its zone can change a permanent, so
-- each cast is priced on its own board's projection:
-- cr-601-2a-viridian-joiner-with-bonehoard-does-not-count-the-spell-being-cast
sharedBoard :: [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Maybe Mana.Sources -> GameState.GameState -> Maybe SharedBoard
sharedBoard grants pcs swept gs
  | Projection.projectsByCards pcs gs = Nothing
  | otherwise = Just (MkSharedBoard grants pcs swept)

-- castableGiven on one board heldBoards narrowed. `given` is proposalReads of
-- the proposal board, where the caller already took them.
castableUnderHeld :: Maybe SharedBoard -> Maybe ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> GameState.GameState -> Bool
castableUnderHeld shared given pid oid name facing gs =
  let proposed = asProposed oid name facing gs
      -- The proposal board's reads, each taken once for every reader below.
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
      payable castAs among modes window extra spending narrowing boardReads board cost = case shared of
        Just (MkSharedBoard grants pcs swept) ->
          let snapshot = Snapshot.given pcs (Projection.projectOffBoard board) grants board
              own = castSources snapshot pid oid
           in payableCostGiven among modes window snapshot (if sharesSweep castAs then Maybe.fromMaybe own swept else own) extra spending narrowing boardReads pid oid cost
        Nothing -> payableCost among modes window extra spending narrowing boardReads pid oid board cost
      -- The board one candidate's own choice produces (proposedFor) and its
      -- reads, taken once for every reader of that candidate below: the
      -- proposal board's own where the stamps rewrite no field of the card,
      -- since they write nothing else.
      candidateBoard candidate =
        let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
         in (board, if Game.lookupObject oid board == Game.lookupObject oid proposed then shares else proposalReads pid oid board)
      -- CR 601.3, CR 601.2c and CR 601.2b, asked TOGETHER and per candidate (CR
      -- 702.103d). Split into independent `any`s, an unpayable bestow route and
      -- a prohibited printed one would together offer a cast neither of them
      -- allows.
      --
      -- CR 118.14's object-borne rider is read off the card WHERE IT LIES, the
      -- only place it can be.
      --
      -- CR 118.8 / 601.2f / 118.14: payable together with the additional costs,
      -- the reduction and the spending of SOME permission the cast could be
      -- made under.
      extras candidate = maybe [(Nothing, ([], [], ManaSpending.AsProduced, Nothing))] (\face -> permissionCostChoices pid oid face (proposedFor pid oid (CandidateCost.castAs candidate) proposed) (CandidateCost.castAs candidate)) (proposedFace oid name proposed)
      candidateOk candidate =
        lyingAdmits oid gs candidate
          && candidateAllowed pid oid proposed candidate
          && candidateInZone pid oid name proposed candidate
          && Foldable.any (wayPayable (candidateBoard candidate) candidate) (extras candidate)
      -- CR 118.9: a way's alternative cost, laid over the candidate it fits.
      wayPayable own candidate (way, (extra, less, wayGives, alternative)) = case (alternative, proposedFace oid name proposed) of
        (Nothing, _) -> payableUnder own candidate way extra less wayGives (CandidateCost.cost candidate)
        (Just _, Nothing) -> False
        (Just _, Just face) -> case underAlternative (Cost.asSpellProjected pid oid proposed) (candidateAllowed pid oid proposed) face alternative candidate of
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
      -- declaration (teamwork) is gated on that declaration, unless another
      -- window is open to it (quantum-reduction-*).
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
                && payable (CandidateCost.castAs candidate) (wayXs paid modes candidate way) modes (aimedWindow cardWindow oid proposed candidate) (CandidateCost.reductions candidate <> less) (manaCostSpending pid oid (proposedFace oid name proposed) candidate {CandidateCost.cost = cost} proposed (spendingWith wayGives pid oid proposed)) (candidateNarrowing oid proposed (PlayerEffect.permissionSpendOnly way) candidate) stampedReads stamped priced
          )
          boardReads
          pid
          oid
          board
          (withPermissionCosts extra cost)
   in cardGatesOk shares pid oid name proposed
        && faceDownGateOk pid oid name gs proposed
        -- Gated HERE because the engine never offers an illegal action and then
        -- rejects it.
        && Foldable.any candidateOk (candidatesWithWays pid oid name proposed (proposalCandidates shares pid oid name proposed))

-- `castable`'s conjuncts that are about the CARD and the board rather than
-- about one candidate cost. WHICH cost a cast may begin with is
-- windowedCandidates' narrowing, which each caller must also apply.
--
-- Takes the board `asProposed` already stamped, and its proposalReads.
cardGatesOk :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
cardGatesOk (MkProposalReads here spell effects) pid oid name proposed =
  -- CR 601.3e / 702.103d / 719.3a: on the card as printed or as a bestowed or
  -- prototyped spell, a lookahead; candidateInZone narrows the candidates.
  -- Asked before the timing window, which projects the card several times over.
  Foldable.any (inCastableZone pid oid name) (proposed : PlayerEffect.announcedReadings here oid proposed)
    && cardTimingOk effects here spell pid oid name proposed
    -- CR 601.3's prohibit half from a spell on the stack (CR 702.61a). It names
    -- neither a player nor a quality of the spell, so no candidate can escape
    -- it.
    && not (SplitSecond.inForce proposed)
    && printedRestrictionsOk spell pid oid name proposed
    && legendaryRestrictionOk spell pid oid name proposed

-- CR 116.2f: could they begin to cast that card, prohibitions included (CR
-- 702.62c)?
--
-- `castable` less its payability and fillability, which are later steps than CR
-- 601.2a's: a card whose targets or mana cannot be found could still be BEGUN.
--
-- FACE UP, since CR 116.2f's subject is a card in a hand, or a commander with
-- Suspend.fromCommandZone.
couldBeginToCast :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
couldBeginToCast pid oid name gs =
  let proposed = asProposed oid name Facing.FaceUp gs
      shares = proposalReads pid oid proposed
      allowed candidate = candidateAllowed pid oid proposed candidate && candidateInZone pid oid name proposed candidate
   in cardGatesOk shares pid oid name proposed && faceDownGateOk pid oid name gs proposed && Foldable.any allowed (proposalCandidates shares pid oid name proposed)

-- A board's reads of the card being proposed, each a thunk until a reader
-- forces it: the card's projection where it lies, the caster its would-be
-- controller (Game.underCaster), the spell's on the stack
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
-- (windowedCandidates).
proposalCandidates :: ProposalReads -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> [CandidateCost.CandidateCost]
proposalCandidates (MkProposalReads here spell effects) pid oid name proposed =
  windowedCandidates effects here True pid oid name proposed (Cost.candidateCostsGiven False here spell pid name oid proposed)

-- CR 406.3a / 601.3f: the permissions a card exiled face down may be cast
-- under. Asked of the board BEFORE `asProposed` turns the card face up.
--
-- Not the card's own text: CR 406.3a leaves the card no characteristics until
-- the turn, which comes only once something else lets it be played:
-- khan-vengeful-heart-exiled-face-down-by-necropotence-is-not-cast-under-its-own-permission
--
-- CR 601.3f: a CastFrom grant, a Filter over a zone, opens the card only to a
-- player who may look at it. Each of `exileGranted`'s permissions names ONE
-- object, so CR 406.3a alone governs it.
faceDownGateOk :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> GameState.GameState -> Bool
faceDownGateOk pid oid name before proposed =
  not (maybe False Object.exiledFaceDown (Game.lookupObject oid before))
    || maybe False (\face -> exileGranted True pid oid face proposed || (Exile.mayLookAt pid oid before && PlayerEffect.mayCastFrom (Cost.castChoice pid oid proposed) pid Zone.Exile oid proposed)) (proposedFace oid name proposed)

-- CR 406.3a: may `candidate` be paid for a card lying as on `before`? A card
-- exiled face down has no flashforward, and the permission that turns it up is
-- not that ability's
-- (a-boltfire-exiled-face-down-is-not-cast-for-its-flashforward-cost).
lyingAdmits :: ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
lyingAdmits oid before candidate =
  (CandidateCost.keyword candidate >>= Keyword.familyOf) /= Just KeywordFamily.Flashforward
    || not (maybe False Object.exiledFaceDown (Game.lookupObject oid before))

-- `castWays`' options a cast may still be made under once CR 601.3f has been
-- asked: where the caster may not look at the card, only those made under no
-- CastFrom grant.
lookedWays :: Bool -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)] -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
lookedWays looks ways = if looks then ways else filter Maybe.isNothing ways

-- The facings a face may be cast in (CR 702.37d, 702.168c): face up always, and
-- face down once per ability that allows it.
--
-- Both abilities are the keywords the face HAS where the card lies (CR 702.37a,
-- 702.168a), so a layer-6 wipe takes a printed one away
-- (data/scenarios/patriars-humiliation's "CR 702.37a an Ainok Tracker that
-- perpetually lost all abilities cannot be cast face down"), and a grant adds
-- one (data/scenarios/commander's Disguise Agent scenario).
--
-- `up` is the card's Projection.project on `asProposed oid (Face.name face)
-- Facing.FaceUp`.
castFacings :: PC.ProjectedCharacteristics -> [Facing.Facing]
castFacings up =
  let keywords = Map.keysSet (PC.keywords up)
   in Facing.FaceUp
        -- CR 702.37c names the allower: CR 701.40b's procedure is closed to a
        -- Morphed permanent.
        : (if Keyword.hasMorph keywords then [Facing.faceDown FaceDownReason.Morphed] else [])
          -- CR 702.168b names its own allower and lists ward {2} (CR 708.2). A
          -- SECOND ENTRY and not a widened first, the two objects differing: no
          -- printing has both abilities (Scryfall `keyword:morph
          -- keyword:disguise`, 2026-08-21), but the rules allow one.
          <> ( if not (Foldable.null (Keyword.disguiseCosts keywords))
                 then [Facing.FaceDown FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.Disguised, FaceDownState.listed = FaceDownCharacteristics.disguisedValue, FaceDownState.turnsUpBefore = Set.empty}]
                 else []
             )

-- Every cast this player may propose right now, in castZones' order.
castableSpells :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castableSpells pid gs = castableSpellsGiven (PlayerEffect.printedRows gs) (PlayerEffect.applying pid gs) (sharedBoard (Projection.controlGrants gs) (Projection.projectAll gs) Nothing gs) pid gs

-- castableSpells over ONE control-grant walk and one projection of `gs`, and
-- `pid`'s PlayerEffect.applying list on it. Not for a permanent (spellmorph):
-- that projection is the face-down permanent's, not its card's. A REGRESSION
-- FENCE: no scenario tells the two apart.
castableSpellsGiven :: [PlayerEffect.PrintedRow] -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> Maybe SharedBoard -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castableSpellsGiven printed effects shared pid gs =
  let ungated = Projection.gatherUngated gs
      unopened = unpermittedWhereItLies printed ungated gs
      rowGated = unpermittedRowGated printed ungated pid gs
   in fmap fst (filter (\((oid, name, facing), up) -> castableGiven (if Game.zoneOf oid gs == Just Zone.Battlefield then Nothing else shared) (Just up) pid oid name facing gs) (castProposalReads ungated (\oid -> not (unopened oid || rowGated oid)) pid gs)) <> castableAsCopies effects shared pid gs

-- CR 601.3 / 707.2: the casts `pid` may make of a card as another card,
-- each named for that card, and with the values the card takes on and the name
-- of the face it is then cast as. That is the card's own name for the other
-- card's front face, which a stamp leaves as Game.castingFaceOf has it.
--
-- A card already cast by the other's name is left out: the two casts are the
-- same one. `effects` is `pid`'s PlayerEffect.applying list on `gs`.
castsAsCopy :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map CardName.CardName (CardName.CardName, PC.ProjectedCharacteristics)
castsAsCopy effects pid oid gs = Map.fromList $ do
  (original, pc) <- referenceCopies PlayedAs.SpellOfChoice effects pid oid gs <> gameCopies effects pid oid gs
  face <- castableFacesFor oid (stampedAsCopy pc oid gs)
  let own = fmap Face.name (castableFacesFor oid gs)
      front = fmap (Face.name . Card.frontFace) (Game.cardOf oid gs)
      name = if Maybe.isNothing (PC.halves pc) && Just (Face.name face) == front then original else Face.name face
  Monad.guard (Foldable.notElem name own)
  pure (name, (Face.name face, pc))

-- CR 601.3: the casts of castsAsCopy that are legal now, each judged on the
-- board whose card is the copy, so that its cost, timing and prohibitions are
-- the other card's. Beside the card's own casts, the choice being the player's.
castableAsCopies :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> Maybe SharedBoard -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castableAsCopies effects shared pid gs = do
  Monad.guard (Foldable.any (\(_, effect) -> case effect of PlayerEffect.Type.PlayAsCopy permission -> PlayAsCopy.playedAs permission == PlayedAs.SpellOfChoice; _ -> False) effects)
  oid <- ListUtils.nubOrd (Foldable.concatMap (\zone -> zoneCandidates zone pid gs) castZones)
  (name, (face, pc)) <- Map.toList (castsAsCopy effects pid oid gs)
  let stamped = stampedAsCopy pc oid gs
      up@(MkProposalReads here _ _) = proposalReads pid oid (asProposed oid face Facing.FaceUp stamped)
  facing <- castFacings here
  Monad.guard (castableGiven shared (Just up) pid oid face facing stamped)
  pure (oid, name, facing)

-- Every cast castableSpells asks `castable` about, in castZones' order: each
-- castable face of each card `among` admits in a zone this player could cast
-- from, in each facing it may be cast in, plus a hand's fuse card.
castProposals :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castProposals among pid gs = fmap fst (castProposalReads (Projection.gatherUngated gs) among pid gs)

-- castProposals, each beside proposalReads of its half's FACE-UP proposal
-- board. `ungated` is Projection.gatherUngated of `gs`, here and in the two
-- gates below.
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
      -- them. Named for the FUSED face (CR 709.4a), a name Game.resolveFace
      -- turns back into CR 702.102b's spell.
      --
      -- FACE UP alone: a face-down cast has no halves to combine (CR 708.2).
      --
      -- The caster's own HAND alone:
      -- sen-triplets-casts-either-half-of-an-opponent-s-wear-tear-but-not-both
      fusedProposals zone oid = do
        Monad.guard (zone == Zone.Hand && ownedBy pid oid gs)
        face <- Maybe.maybeToList (fusedFaceOf oid gs)
        pure ((oid, Face.name face, Facing.FaceUp), upReads oid (Face.name face))
      inZone zone = Foldable.concatMap (\oid -> proposals oid <> fusedProposals zone oid) (filter among (zoneCandidates zone pid gs))
      -- Spellmorph's subject is a face-down permanent, cast face up (Spellmorph
      -- Raise Dead's rulings); whose it is is permittedFrom's. Its reads are
      -- taken whole, `gathered` being of a card off the battlefield.
      fromBattlefield = do
        oid <- Set.toAscList (GameState.battlefield gs)
        Monad.guard (maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs))
        face <- Game.castableFacesOfId oid gs
        let up@(MkProposalReads here _ _) = proposalReads pid oid (asProposed oid (Face.name face) Facing.FaceUp gs)
        Monad.guard (not (Foldable.null (Keyword.spellmorphCosts (Map.keysSet (PC.keywords here)))))
        pure ((oid, Face.name face, Facing.FaceUp), up)
   in Foldable.concatMap inZone (filter (/= Zone.Battlefield) castZones) <> fromBattlefield <> Foldable.concatMap proposals (Game.standInsOf pid gs)

-- CR 601.3 / 613.1f: is `oid` a graveyard or exiled card no permission can name
-- on this board, in any half or facing? Decided without projecting it, so
-- castableSpells pays nothing per such card. False wherever any condition
-- fails, leaving the card to `castable`.
--
-- Each of permitsCastFromGraveyard's permissions needs something the card or
-- the board lacks. The card prints no casting permission on any face, no static
-- that functions in a graveyard (Projection.functionsInGraveyard), no keyword
-- whose CR 702 permission reaches a graveyard (Keyword.castingPermissionsOf,
-- and CR 702.146a's disturb) under that face's types, and carries no copy stamp
-- (CR 707.2) and no Object.playPermissions.
--
-- No effect the board gathers with every gate open, granted statics and copied
-- ones included, reaches it outside colour and power and toughness (CR 613.1e,
-- 613.4), which open nothing because Keyword.castingPermissionsOf reads only
-- types and keywords: each other effect's candidate set
-- (Projection.candidatesFor) leaves it out. No CastFrom row exists, and no
-- effect grants a player ability that could carry one.
--
-- An exiled card carries no permission of its own either (exileGranted), and
-- any static at all leaves it to `castable`. Parun.CastSpec's "an exiled card
-- with no permission is ruled out unprojected" proves that zone, "#6552 a
-- buried Serra Angel is ruled out unprojected" the keyword half, "an anthem
-- confined to the battlefield leaves a buried card unprojected" the reach, and
-- "a buried static that functions only on the battlefield is ruled out
-- unprojected" the statics.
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
            Maybe.isNothing (Prepare.preparedCopyOf obj),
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
-- grants a player ability that could carry one (CR 601.3, 613.10), so no
-- permission opens a zone a player could not already cast from.
castFromQuiet :: [PlayerEffect.PrintedRow] -> [Projection.Gathered] -> GameState.GameState -> Bool
castFromQuiet printed ungated gs = not (PlayerEffect.anyCastFromRow printed gs) && not (Foldable.any (Projection.grantsPlayerAbility . Projection.gModification) ungated)

-- CR 304.1 / 601.3: is `oid` a card in a zone only a CastFrom row opens to
-- `pid` -- a hand `pid` does not own, or a library -- on a board where no
-- permission can? Decided without projecting it: castFromQuiet rules every such
-- row out, and a card printing no static or player ability on any face, with no
-- copy stamp (CR 707.2), adds none under any proposal. permittedOutside needs
-- such a row too, or the copy-cast stand-in the card is not. False wherever any
-- of that fails, leaving the card to `castable` (Parun.CastRestrictionSpec's
-- "#9687 bob's card is ruled out for alice unprojected until the grant"; for a
-- library, data/scenarios/cast-permission's "CR 601.3 the same sentence's cast
-- half reaches the top card").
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
-- when it has no fuse there. The caller must check the zone; this asks the
-- ABILITY, through the projection (Parun.CastRestrictionSpec's "CR 702.102a a
-- fuse granted to a card in a hand offers the fused cast").
fusedFaceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
fusedFaceOf oid gs = do
  card <- Game.cardOf oid gs
  -- The split card before the projection, which only a split card needs.
  face <- Card.fusedFace card
  Monad.guard (Keyword.hasFuse (projectedKeywords oid gs))
  pure face

-- CR 601.3: may this card be cast from the library while its controller
-- searches it (Panglacial Wurm)?
permitsCastWhileSearching :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastWhileSearching pid oid face gs =
  Foldable.elem CastingPermission.CastFromLibraryWhileSearching (Cost.permissionsOf pid (Projection.project oid gs) oid face gs)

-- CR 601.3c / 601.3d: does this card carry a permission to be cast as though
-- it had flash? Its condition is Cost.candidateCostsGiven's to ask.
isFlashPermission :: CastingPermission.CastingPermission -> Bool
isFlashPermission permission = case permission of
  CastingPermission.CastAsThoughItHadFlash {} -> True
  CastingPermission.CastFrom {} -> False
  CastingPermission.PlayFromGraveyard -> False
  CastingPermission.CastFromLibraryWhileSearching -> False

-- CR 601.3 / 702.34a: may this player cast this card from the graveyard it lies
-- in? Under a permission the CARD carries about itself, a CR 613.11 effect a
-- player has, or one effect's permission about this one card for one player
-- (Object.playPermissions).
--
-- Unprinted: that permission's keywords, its per-type budget and an increase no
-- target waives, on a graveyard card, kept out of card data by
-- Parun.EffectLintSpec's "no play permission outside exile carries keywords, or
-- a land play's or per-type budget".
permitsCastFromGraveyard :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsCastFromGraveyard choice pid oid face gs =
  (PlayerEffect.inGraveyardAsYours pid oid gs && (Foldable.any (Cost.permitsFromZone Zone.Graveyard) (Cost.permissionsOf pid (Projection.project oid gs) oid face gs) || permitsDisturb oid face gs))
    || PlayerEffect.mayCastFrom choice pid Zone.Graveyard oid gs
    || permitsCastUnderPermission pid oid face gs

-- CR 702.146a's permission, which no keyword set of the PROPOSED half can
-- carry: that half is the back face and the ability is printed on the front (CR
-- 712.8d).
--
-- Scoped to the CONVERTED face: True for the front face as well would make a
-- disturb card castable from a graveyard for its printed cost.
--
-- The FRONT face's keywords are PROJECTED where the card lies (CR 613.1f), with
-- the object stamped as that face, since the caller's stamp is the back half.
-- data/scenarios/transform/cr-702-146a-613-1f-under-yixlid-jailer-a-buried-baithook-angler-offers-no-disturb-cast.json
-- proves it.
permitsDisturb :: ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
permitsDisturb oid face gs = case Game.cardOf oid gs of
  Nothing -> False
  Just card ->
    let front = Cost.frontFaceKeywords oid card gs
     in fmap Face.name (Card.convertedFaceGiven front card) == Just (Face.name face)
          && not (Foldable.null (Keyword.disturbCosts front))

-- CR 712.8d: the faces this object may be cast as, the converted face (CR
-- 702.146a, 702.162a) decided by the keywords the FRONT face HAS where the card
-- lies rather than the ones it prints (Parun.TransformSpec's "CR 702.146a a
-- disturb granted to a card in a graveyard casts it transformed").
--
-- An object carrying a copy stamp has the stamp's faces alone (CR 707.2).
castableFacesFor :: ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
castableFacesFor oid gs = case (Game.lookupObject oid gs, Game.cardOf oid gs) of
  (Just obj, _) | Maybe.isJust (Game.copyStampOf obj) -> Game.castableFacesOfId oid gs
  (_, Nothing) -> Game.castableFacesOfId oid gs
  (_, Just card) ->
    let printed = fmap Face.name (Card.convertedFace card)
        converted = Card.convertedFaceGiven (Cost.frontFaceKeywords oid card gs) card
     in filter (\face -> Just (Face.name face) /= printed) (Game.castableFacesOfId oid gs) <> Maybe.maybeToList converted

-- CR 400.1 / 400.3: is this the object's owner, and so the player whose copy of
-- a per-player zone it lies in? NOT CR 702.34a's "your graveyard", which CR
-- 609.4a widens (PlayerEffect.inGraveyardAsYours).
ownedBy :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
ownedBy pid oid gs = fmap Object.owner (Game.lookupObject oid gs) == Just pid

-- CR 613.1: the keywords a card has where it lies, of the half the caller
-- stamped (asProposed).
projectedKeywords :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Keyword.Type.Keyword
projectedKeywords oid gs = Map.keysSet (Projection.keywordsOf oid gs)

-- The library cards this player may cast while searching their own library:
-- permitted, not prohibited, affordable, and with a fillable target set.
-- Deliberately omits timingOk -- the permission excepts timing, by the card's
-- ruling ("follows all normal rules ... except for timing").
--
-- The prohibition is NOT omitted: the permission answers only the "allows" half
-- of CR 601.3, so Null Chamber still stops the cast. So do CR 205.4e and
-- printedRestrictionsOk, the ruling excepting only the RULES' own timing window
-- (CR 302.1 / 307.1). Both are regression fences: no test casts such a card
-- while searching.
--
-- ONE ENTRY PER CASTABLE HALF (CR 709.3a) AND ONE PER FACING (CR 702.37c), a
-- face-down one gated on its face-down characteristics (CR 708.4). So a printed
-- permission, text the face-down object lacks (CR 708.2a), offers only the
-- face-up cast, while a GRANTED one whose affected set still matches offers
-- both (data/scenarios/cast's "CR 702.37c a granted permission offers Skirk
-- Marauder face down while searching").
--
-- `portion` is CR 701.23f's: the cards of the library a replaced search looks
-- through, or Nothing for the whole of it. A card outside it is not offered
-- (docs/decisions/whether-a-card-outside-a-narrowed-search-can-be-cast-while-searching.md).
--
-- A token awaiting CR 704.5d there is no card (CR 108.2b, 111.8), so it is not
-- offered
-- (cr-108-2b-a-token-in-a-library-is-not-offered-face-down-while-searching).
castableWhileSearching :: Maybe (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)]
castableWhileSearching portion pid gs =
  let allowed oid face facing =
        let name = Face.name face
            -- The Panglacial ruling's exception is about TIMING alone, so the
            -- half and facing are still CR 709.3a's and CR 708.4's.
            proposed = asProposed oid name facing gs
         in permitsCastWhileSearching pid oid face proposed
              && castableWhenOffered ManaSpending.AsProduced pid oid name (Cost.candidateCostsFor pid name oid proposed) proposed
      proposals oid = do
        face <- castableFacesFor oid gs
        facing <- castFacings (Projection.project oid (asProposed oid (Face.name face) Facing.FaceUp gs))
        Monad.guard (allowed oid face facing)
        pure (oid, Face.name face, facing)
   in Foldable.concatMap proposals (filter (\oid -> maybe True (Set.member oid) portion) (Game.cardsIn Zone.Library pid gs))

-- CR 608.2g: everything a cast an EFFECT offers must still satisfy, which is
-- `castable`'s conjuncts minus the two the offer itself answers. TIMING: the
-- cast happens inside a resolution, where CR 117.1a's window is closed. CR
-- 601.3's PERMISSION and its zone: the effect is the permission, and it names
-- the object rather than a zone. Each caller must keep its own gate for the
-- half of CR 601.3 that is about the card.
--
-- The candidates arrive as an ARGUMENT because an offer carrying CR 118.9's
-- alternative cost hands in that one alone (CR 118.9a).
--
-- `gs` must already be `asProposed`-stamped for the half being offered.
--
-- `spending` is CR 118.14's rider as the OFFER's own sentence states it.
castableWhenOffered :: ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> [CandidateCost.CandidateCost] -> GameState.GameState -> Bool
castableWhenOffered spending pid oid name candidates proposed =
  -- CR 702.61a: reachable because CR 702.61b keeps triggered abilities going,
  -- so one can resolve ABOVE the split-second spell and offer a cast.
  not (SplitSecond.inForce proposed)
    -- CR 601.3's prohibit half, CR 601.2c's fillability and CR 601.2h's
    -- affordability, asked together per candidate (CR 702.103d).
    --
    -- A REGRESSION FENCE on this path: no board in the pool puts a CastOffer
    -- together with a bestow card and either a prohibition or an empty
    -- battlefield, or with an X-reading target bound (fillableXs).
    && Foldable.any
      ( \candidate ->
          candidateAllowed pid oid proposed candidate
            && let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
                in payableDeclaring
                     (const True)
                     (\paid modes boardReads@(MkProposalReads here _ _) stamped cost -> targetable Map.empty (CandidateCost.keyword candidate) here pid oid name stamped modes && payableCost (fillableXs modes pid oid name (Cost.stampPaidCosts paid oid proposed) candidate) modes Nothing (CandidateCost.reductions candidate) (manaCostSpending pid oid (proposedFace oid name proposed) candidate proposed (spendingWith spending pid oid proposed)) (candidateNarrowing oid proposed Nothing candidate) boardReads pid oid stamped cost)
                     (proposalReads pid oid board)
                     pid
                     oid
                     board
                     (CandidateCost.cost candidate)
      )
      candidates
    && printedRestrictionsOk (Cost.asSpellProjected pid oid proposed) pid oid name proposed
    && legendaryRestrictionOk (Cost.asSpellProjected pid oid proposed) pid oid name proposed

-- CR 601.3: while a player searches their own library, offer them the chance to
-- cast a castable-while-searching card from it, before any card is found
-- (Panglacial Wurm's ruling). Each cast removes a card from the library, so the
-- loop terminates.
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
          -- Reject-not-repair: an option not offered ends the loop. The TRIPLE
          -- is checked, so a half or facing not offered is rejected even when
          -- the card's other one was (CR 709.3a, 708.4).
          Monad.when (Foldable.elem (oid, name, facing) options) $ do
            castSpellWith perform CastDoor.WhileSearching pid oid name facing
            castWhileSearching portion perform pid

-- CR 601.2's own order: 601.2a moves the card to the stack FIRST, so every read
-- below sees the CR 400.7 incarnation. The spell therefore appears in its OWN
-- Pool.Spells, and CR 115.5 takes it back out (Target.legalRecipients).
--
-- TWO things are read from `before`, one step ahead of the move, whose new
-- incarnation has no memory of where it came from (CR 400.7): the zone the cast
-- was proposed FROM, and the CANDIDATE COSTS, which parun offers by zone unless
-- an effect applied an alternative cost (CR 118.9).
--
-- REJECT-NOT-REPAIR, as a genuine rewind: an illegal answer at any step
-- restores `before`, which is what undoes the CR 601.2a move
-- (data/scenarios/cast's "CR 601.2 a mis-coloured mana answer unwinds the whole
-- cast"). What the restore does NOT undo is a prompt already issued
-- (#741).
--
-- Every prompt below is answerable, legalActions offering only affordable,
-- fully-fillable casts. A legal answer CAN still fail after it, deliberately:
-- castability asks whether SOME sequence of choices pays the cost, and the
-- player may choose another (Cost.payMana argues why the engine must let them).
-- What must NOT happen is parun offering a route it can already see the total
-- cost cannot pay, which is why Cost.announce is handed CR 601.2f's totalling
-- below.
--
-- `name` is CR 709.3's half-choice and `facing` CR 702.37c's, both made before
-- the card is put onto the stack (CR 708.4).
castSpell :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Game.Type.Game ()
castSpell perform = castSpellWith perform CastDoor.InWindow

-- castSpell through any door. Whether an offered cast may be offered at all is
-- `castableWhenOffered`'s question, asked by the caller that made the offer.
--
-- A cast reversed after its modes or targets were drawn at random is made again,
-- the draw standing (Bookkeeping.drawnModes, Bookkeeping.drawnTargets), until
-- the same answers fail twice, as an offered cast's do
-- (docs/decisions/whether-a-cast-taken-back-after-its-mode-is-drawn-draws-again.md).
--
-- CR 601.3 / 707.2: a card cast by another card's name is stamped as that card
-- first (castsAsCopy), so every read of the cast is of it, and is itself again
-- where the cast is reversed (CR 734.1), its id outliving no cast that stands.
-- Only in a window: a resolving effect's offer is the one permission its cast
-- is made under (CR 608.2g).
castSpellWith :: ManaAbilityPerformer.ManaAbilityPerformer -> CastDoor.CastDoor -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Game.Type.Game ()
castSpellWith perform door pid oid name facing = do
  lying <- State.get
  let asCopy = case door of
        CastDoor.InWindow -> Map.lookup name (castsAsCopy (PlayerEffect.applying pid lying) pid oid lying)
        _ -> Nothing
  case asCopy of
    Nothing -> castSpellDrawing perform door pid oid name facing Set.empty
    Just (face, pc) -> Monad.void (castSpellStamped perform pid oid face pc facing)

-- castSpellWith's attempts at one cast, `failed` the answers that were reversed.
castSpellDrawing :: ManaAbilityPerformer.ManaAbilityPerformer -> CastDoor.CastDoor -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Set.Set [Response.Response] -> Game.Type.Game ()
castSpellDrawing perform door pid oid name facing failed = do
  ((), answered) <- Replay.recording (castSpellOnce perform door pid oid name facing)
  gs <- State.get
  let drawn = Map.member oid (Bookkeeping.drawnModes (GameState.bookkeeping gs)) || Map.member (oid, Nothing) (Bookkeeping.drawnTargets (GameState.bookkeeping gs))
      reversed = Foldable.any ((/= Zone.Stack) . Object.zone) (Game.lookupObject oid gs)
  Monad.when (drawn && reversed && Set.notMember answered failed) (castSpellDrawing perform door pid oid name facing (Set.insert answered failed))

-- CR 601.3 / 707.2: cast `oid` in a window stamped with these values, as its
-- face `face` then is. Whether the cast stood: a reversed one leaves the card
-- its id (CR 734.1), and itself again.
castSpellStamped :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> PC.ProjectedCharacteristics -> Facing.Facing -> Game.Type.Game Bool
castSpellStamped perform pid oid face pc facing = do
  lying <- State.get
  let unstamped object = maybe object (\before -> object {Object.bindings = Object.bindings before}) (Game.lookupObject oid lying)
  State.modify' (stampedAsCopy pc oid)
  castSpellDrawing perform CastDoor.InWindow pid oid face facing Set.empty
  State.modify' (\gs -> gs {GameState.objects = Map.adjust unstamped oid (GameState.objects gs)})
  State.gets (Maybe.isNothing . Game.lookupObject oid)

-- CR 201.4 / 601.3: the cards `pid` may offer to play as another they name now,
-- each with the source of the permission, the permission, and what a name must
-- meet: a card of the card's own mana cost, symbol for symbol (CR 202.1), other
-- than the card itself and every card `pid` has chosen for that source. A card
-- with no mana cost has no other (CR 202.1b).
--
-- The card must be one `pid` could play from where it lies
-- (docs/decisions/which-cards-may-be-named-for-a-card-played-as-another.md).
-- Whether any card named can be cast isn't asked: the pool is not in the game
-- state, so castAsAnother reverses one that can't.
namedCopyOffers :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, ObjectId.ObjectId, PlayAsCopy.PlayAsCopy, Filter.Type.Filter Keyword.Type.Keyword)]
namedCopyOffers effects pid gs = do
  let permissions = PlayerEffect.namedCopyPermissions effects pid gs
  Monad.guard (not (Foldable.null permissions) && not (SplitSecond.inForce gs))
  oid <- ListUtils.nubOrd (Foldable.concatMap (\zone -> zoneCandidates zone pid gs) castZones <> Game.standInsOf pid gs)
  let faces = fmap Face.name (castableFacesFor oid gs)
      opened name = inCastableZone pid oid name (asProposed oid name Facing.FaceUp gs)
  Monad.guard (Foldable.elem oid (Game.zoneMembers Zone.Hand pid gs) || Foldable.any opened faces)
  let view = Projection.viewOfObject oid gs
  Just cost <- [Filter.manaCost view]
  (source, src, permission) <- permissions
  Monad.guard (PlayerEffect.matchesObjectFrom source (PlayAsCopy.cards permission) oid gs)
  let chosen = foldMap (Map.findWithDefault Set.empty pid) (Game.choiceWithLastKnown Chosen.Names (Game.acquisitionOf src gs) src gs)
      refused = Set.unions [chosen, Filter.names view, Set.fromList faces]
  pure (oid, src, permission, Filter.Type.And (PlayAsCopy.original permission : Filter.Type.HasManaCost cost : fmap (Filter.Type.Not . Filter.Type.HasName) (Set.toList refused)))

-- CR 201.4 / 601.3 / 707.2: `pid` plays `oid` as the card they name under the
-- permission of `src` (namedCopyOffers). A name whose card can't be cast, or
-- played as a land, is an illegal action, reversed (CR 734.1): neither the name
-- nor the permission's use is spent
-- (fourth-stage-of-magic-design-casts-one-nonland-card-a-turn-as-another-of-its-mana-cost).
castAsAnother :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
castAsAnother perform pid oid src = do
  offers <- State.gets (\gs -> namedCopyOffers (PlayerEffect.applying pid gs) pid gs)
  let illegal = Game.noteUndoing pid Undoing.IllegalProposal
  Foldable.for_ (Foldable.find (\(card, source, _, _) -> card == oid && source == src) offers) $ \(_, _, permission, restriction) -> do
    named <- nameCopy pid src restriction
    gs <- State.get
    case named of
      Nothing -> illegal
      Just (name, printingId) -> do
        let front = Event.outsideSnapshot pid printingId gs
            half = Maybe.isJust (Game.stampHalfNamed name front)
            -- CR 709.3b / 712.8b: only the face named is copied. A Room's door, an
            -- Adventure and an Omen are among the front's own values; a split
            -- card's are its halves combined (CR 709.4).
            pc = if half || PC.names front == Set.singleton name then front else Event.outsideSnapshotOf pid name printingId gs
            -- The card's own name for the other card's front, as in castsAsCopy.
            face = if half then Just name else fmap (Face.name . Card.frontFace) (Game.cardOf oid gs)
            land = PlayAsCopy.playedAs permission == PlayedAs.CardNamed && not half && Set.member CardType.Land (PC.cardTypes pc)
        stood <-
          if land
            then playNamedLand perform pid oid pc
            else maybe (pure False) (castNamed perform pid oid name pc) face
        if stood
          then State.modify' (PlayerEffect.spendNamedCopy pid src permission (Set.insert name (foldMap (Set.fromList . fmap Face.name . Foldable.toList . Card.Type.faces) (Game.cardOfPrinting printingId gs))))
          else State.gets (Map.notMember pid . Bookkeeping.undone . GameState.bookkeeping) >>= \unnoted -> Monad.when unnoted illegal

-- CR 201.4: the name castAsAnother asks for, and its card in the reference.
-- Nothing where the reference has no such card left, which is asked first, a
-- name being refused until it is legal (Parun.Interpreter.policingCardNames).
nameCopy :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> Game.Type.Game (Maybe (CardName.CardName, PrintingId.PrintingId))
nameCopy pid src restriction = do
  names <- Game.ask (Prompt.ReferenceNames NameReading.Choosable restriction)
  if Foldable.null names
    then pure Nothing
    else do
      gs <- State.get
      name <- Game.choose (Prompt.ChooseCardName (Decide.deciderFor pid gs) pid src restriction Seq.empty)
      found <- Game.lookUpCard name
      pure (if Foldable.elem name names then fmap ((,) name) found else Nothing)

-- CR 601.3: castAsAnother's cast of `oid` stamped with these values, as its face
-- `face` then is, where the cast is legal. Which facing is the caster's to
-- choose where the card named may be cast face down (CR 702.37c, 702.168b).
-- Whether the cast stood.
castNamed :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> PC.ProjectedCharacteristics -> CardName.CardName -> Game.Type.Game Bool
castNamed perform pid oid name pc face = do
  gs <- State.get
  let stamped = stampedAsCopy pc oid gs
      MkProposalReads here _ _ = proposalReads pid oid (asProposed oid face Facing.FaceUp stamped)
      legal facing = Foldable.elem face (fmap Face.name (castableFacesFor oid stamped)) && castableGiven Nothing Nothing pid oid face facing stamped
  facing <- case filter legal (castFacings here) of
    [] -> pure Nothing
    [Facing.FaceUp] -> pure (Just Facing.FaceUp)
    first : rest -> do
      let offered = fmap ((,,) oid name) (first :| rest)
      picked <- Game.choose (Prompt.ChooseOfferedCastSpell (Decide.deciderFor pid gs) pid offered)
      pure (fmap (\(_, _, facing) -> facing) (Foldable.find (== picked) offered))
  maybe (pure False) (castSpellStamped perform pid oid face pc) facing

-- CR 305.1 / 707.2: castAsAnother's land play of `oid` stamped with these
-- values, where it is legal. Whether it was made.
--
-- From the hand alone, where every card played as a land this way lies: a card
-- with a mana cost is opened elsewhere as a spell.
playNamedLand :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> PC.ProjectedCharacteristics -> Game.Type.Game Bool
playNamedLand perform pid oid pc = do
  gs <- State.get
  if PlayerEffect.landDropOpen (PlayerEffect.applying pid gs) pid gs && Foldable.elem oid (Game.zoneMembers Zone.Hand pid gs) && landPlayableAsCopy pid oid gs pc
    then Event.takingSpecialAction $ do
      State.modify' (stampedAsCopy pc oid)
      playLandAs perform gs Nothing True pid oid Nothing
    else pure False

castSpellOnce :: ManaAbilityPerformer.ManaAbilityPerformer -> CastDoor.CastDoor -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Game.Type.Game ()
castSpellOnce perform door pid oid name facing = Event.announcing $ do
  let (timed, offer) = case door of
        CastDoor.InWindow -> (True, Nothing)
        CastDoor.WhileSearching -> (False, Nothing)
        CastDoor.Offered terms -> (False, Just terms)
      offered = Maybe.isJust offer
      applied = foldMap OfferedCast.applied offer
      bare = maybe False OfferedCast.bare offer
      obligation = maybe CastObligation.Optional OfferedCast.obligation offer
      spending = maybe ManaSpending.AsProduced OfferedCast.spending offer
      additionalModes = maybe 0 OfferedCast.additionalModes offer
  -- CR 601.3f, asked of the card while it is still face down (faceDownGateOk).
  looks <- State.gets (Exile.mayLookAt pid oid)
  lying <- State.get
  -- CR 406.3a, run BEFORE `before` is read, so a cast CR 601.2e rewinds leaves
  -- the card face up
  -- (docs/decisions/whether-a-reversed-cast-turns-a-face-down-card-back-down.md).
  State.modify' (turnedUpForPlay oid facing)
  before <- State.get
  -- CR 601.3: which of the card's differing permissions this cast is made
  -- under; an offered cast is made under the offer (CR 608.2g). Every read of
  -- the permission below is of `held`, the board narrowed to it, while a
  -- rejection still rewinds to `before`
  -- (squee-the-immortal-cast-from-exile-under-*).
  let playable board = not timed || castableUnderHeld Nothing Nothing pid oid name facing board
      -- Asked of the card as it lay, since CR 406.3a gives one exiled face
      -- down no permission of its own (faceDownGateOk):
      -- khan-vengeful-heart-exiled-face-down-by-tezzerets-reckoning-spends-its-one-play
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
      -- The state the GATE measured: `held` with CR 709.3's half and CR
      -- 708.4's facing stamped on. Only read from, never written to the game.
      --
      -- The additional modes are a REGRESSION FENCE: they lower no instruction's
      -- least, which is all the gate needs.
      proposed = stampAdditionalModes additionalModes oid (asProposed oid name facing held)
  case proposedFace oid name proposed of
    Nothing -> pure ()
    Just face -> do
      let castFrom = Game.zoneOf oid before
          -- CR 723.3c, captured BEFORE CR 601.2a's move, which clears the field
          -- (Object.newIncarnation).
          preparedFor = Game.lookupObject oid before >>= Prepare.preparedCopyOf
          MkProposalReads proposedHere proposedSpell proposedRows = proposalReads pid oid proposed
          -- Read off the PROPOSED state, so a face-down cast is priced at CR
          -- 702.37a's {3} rather than at the card's own mana cost.
          --
          -- CR 903.8's commander tax is added HERE, before CR 601.2a's move,
          -- because `oid` is in the command zone only at this line. Cost.total
          -- adds it only for an object currently in the command zone, which
          -- `sid` never is, so nothing is double-counted.
          --
          -- Folded into the candidate rather than kept as a separate increase:
          -- CR 601.2f applies every increase before any reduction, so the total
          -- is the same.
          --
          -- The increase the card's own permission states is no part of a
          -- candidate: castProposed charges it to a cast made under that
          -- permission alone (Cost.permissionCostChanges).
          taxed = Cost.plusCommanderTax proposedSpell pid oid proposed
          -- CR 601.2b's candidates, each carrying the keyword ability that
          -- offered it (Cost.candidateCostsFor); a cost `applied` from another
          -- effect (CR 118.9) carries the tag its OFFER stated
          -- (CastOffer.offeredBy), if any. `offered` goes to the SAME function
          -- the gate priced the offer with, so the two find the same
          -- candidates.
          --
          -- FILTERED by CR 601.3 and CR 601.2c one candidate at a time, the
          -- same predicates the gate passed: CR 702.103d judges each on the
          -- characteristics its own choice gives the spell, so a prohibition or
          -- an unfillable slot reaching only some narrows the offer rather than
          -- refusing the cast.
          --
          -- And by CR 702.190a's window, through the gate's own
          -- windowedCandidates, or the player could pay in a window the gate
          -- would have refused:
          -- cast/cr-702-190a-in-her-declare-blockers-step-alice-casts-the-sorcery-for-u-returning
          --
          -- Asked HERE, before rule 601.2a's move: prohibitsCasting's
          -- sorcery-speed arm reads an empty stack, which this spell would
          -- otherwise be standing on, and `targetable` measures the slots
          -- before the move.
          fillableDeclaring candidate =
            let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
                MkProposalReads _ spell _ = proposalReads pid oid board
             in Foldable.any
                  (\stamp -> candidateFillable Nothing pid oid name (stamp proposed) candidate Nothing)
                  ((\paid printed -> bindAnnounced printed oid . Cost.stampPaidCosts paid oid) <$> Cost.gateDeclarations (Map.keysSet (PC.keywords spell)) <*> printedDeclarations (Game.faceOf oid board))
          candidates =
            filter
              -- candidateInZone only for a timed cast: an offered one (CR
              -- 608.2g) and one made while searching carry their own
              -- permission.
              (\candidate -> lyingAdmits oid lying candidate && candidateAllowed pid oid proposed candidate && (not timed || candidateInZone pid oid name proposed candidate) && fillableDeclaring candidate)
              ( fmap
                  (\candidate -> candidate {CandidateCost.cost = taxed (CandidateCost.cost candidate)})
                  ((if timed then candidatesWithWays pid oid name proposed else id) (windowedCandidates proposedRows proposedHere timed pid oid name proposed (if Foldable.null applied then Cost.candidateCostsGiven offered proposedHere proposedSpell pid name oid proposed else applied)))
              )
          -- CR 400.7g / 613.1: the keywords the card has WHERE IT LIES, read
          -- before the move for armLeavingStack, which runs after it: a
          -- flashback granted in the graveyard (Viral Spawning's own) stops
          -- applying as the card leaves.
          keywordsBefore = projectedKeywords oid proposed
          -- CR 601.3: the held permission the cast may be made under, a VALUE
          -- since CR 400.7's new incarnation holds none. Nothing for an offered
          -- cast (CR 608.2g). Whatever zone the card was in: a copy cast from
          -- outside the game holds one too
          -- (cr-707-12-discord-s-random-name-is-cast-as-a-copy-paid-with-any-type-and-the-cast-copies-the).
          ownHeld = Monad.join chosen
          -- CR 611.2a: the one-shot rows this cast would spend, asked of the
          -- PROPOSED state, before the move that forgets the card, and consumed
          -- by castProposed only once the announcement has succeeded. Each
          -- candidate's own board, by CR 702.103d: a bestowed Aura spell is not
          -- Savage Summoning's next creature spell.
          spent castAs = PlayerEffect.spentByCast pid oid (proposedFor pid oid castAs proposed)
          -- CR 611.2f: the keywords player effects give the spell, likewise.
          rowKeywords castAs = PlayerEffect.spellKeywords pid oid (proposedFor pid oid castAs proposed)
          -- CR 601.3: the permissions this cast can be made under, asked of the
          -- PROPOSED state, so they are the ones the gate offered it under.
          -- Each candidate's own board, by CR 702.103d.
          --
          -- CR 608.2g / 601.3: an untimed cast, one an effect offers or one
          -- made while searching, is made under that instruction or the search
          -- permission alone. A static permission leaves the timing as it is
          -- (Thundermane Dragon's ruling of 2025-04-04), so it admits nothing
          -- mid-resolution: no way is chosen, no budget spent, and no rider,
          -- cost, reduction or entry counter taken:
          -- data/scenarios/cast-permission/cr-608-2g-a-turtle-djinn-of-wishes-offers-off-the-library-is-not-cast-under-mikey-and-don.json
          permissions castAs = (if timed then lookedWays looks else const []) <$> (let board = proposedFor pid oid castAs proposed in candidateWays (\src -> Event.permissionLinked pid src board oid) pid oid castFrom face board castAs)
          -- CR 400.7h / 611.3d: what the permission a cast is made under gives
          -- the spell, asked of the PROPOSED state, on which that source was
          -- offering it.
          riders spell = foldMap (\(src, _) -> Event.permissionRiders src proposed spell)
      -- CR 601.2a / 709.3a: the chosen half is part of the move rather than a
      -- stamp applied once it has landed, so every read of the new incarnation,
      -- inside the move too, sees that half alone (CR 709.3b). So is the
      -- facing (CR 708.4). `name` is the one castable's gate stamped through
      -- asProposed.
      --
      -- `pid` becomes its controller (CR 405.4), fixed by the move and never
      -- re-derived, so a spell cast off someone else's card resolves under its
      -- CASTER.
      --
      -- Nothing arriving means the id was unknown or the CR 616.1 replacement
      -- loop cancelled the move, and the game returns from the proposal (CR
      -- 601.2). A redirect that lands the card elsewhere does arrive, and the
      -- cast runs on:
      -- docs/synthetic-readings/whether-a-cast-redirected-off-the-stack-is-still-a-cast.md.
      moved <- Event.changeZoneCasting (ManaAbilityPerformer.settle perform) pid oid Zone.Stack (Just name) facing
      -- ONE object on the stack: the funnel answers with more than one arrival
      -- only for a melded permanent leaving the battlefield (CR 713.8), and a
      -- melded one is never cast (Cost.candidateCostsOn).
      case Seq.viewl moved of
        Seq.EmptyL -> State.put before
        sid :< _ -> do
          -- A card a resolved copy effect covers is cast as the copy, run
          -- BEFORE the announcement so every step below reads one board:
          -- followCopyIntoSpell for a timed copy, carryCopyIntoSpell for a
          -- stamped one.
          State.modify' (followCopyIntoSpell oid sid)
          State.modify' (carryCopyIntoSpell before oid sid)
          -- CR 106.6: mana that may be spent only to cast THIS card names the
          -- spell it has just become.
          State.modify' (followIntoPools oid sid)
          -- CR 601.2a, carried across the move that forgets it (CR 400.7) and
          -- BEFORE castProposed, which prices the spell at CR 601.2f off this
          -- field (Aven Interrupter's tax), as the gate did off the copy
          -- `asProposed` stamped.
          State.modify' (stampCastFrom sid castFrom (Game.pileHolderOf oid before))
          -- CR 702.143c, carried across the move likewise.
          State.modify' (stampForetold sid (Game.lookupObject oid before >>= Object.foretold))
          -- CR 723.3d, carried across the move likewise.
          State.modify' (stampCastPrepared sid (Maybe.isJust preparedFor))
          -- CR 700.2, carried across the move likewise.
          State.modify' (stampAdditionalModes additionalModes sid)
          -- CR 601.2e's re-asking, at the announced mana value, of a
          -- prohibition, of the permission the cast is made under, of the
          -- effect applying its alternative cost, of the keyword ability
          -- offering that cost and of the quality a resolving offer states of
          -- the spell (OfferedCast.admits), judged on candidateAllowed's own
          -- proposal board, and of a flash window where a window times the cast
          -- at all, the chosen candidate's.
          let refusedAt candidate permission lapsed x manaValue =
                let board = proposedFor pid oid (CandidateCost.castAs candidate) proposed
                 in PlayerEffect.prohibitsAtManaValue pid oid manaValue board
                      || not (wayAdmits (Just x) pid oid proposed candidate permission)
                      || not (grantAdmits x pid oid proposed candidate)
                      || not (Cost.offeredAt x pid oid board candidate)
                      || not (Foldable.all (\terms -> OfferedCast.admits terms candidate manaValue) offer)
                      || (timed && flashRefusedAt pid oid name candidate lapsed manaValue board)
          -- CR 601.2: from here to CR 601.2i the spell is being cast
          -- (Event.casting).
          Event.casting obligation pid sid (castProposed perform bare spending pid oid sid face castFrom preparedFor keywordsBefore candidates spent rowKeywords permissions (riders sid) (candidateAllowed pid oid proposed) (\x -> wayAdmits x pid oid proposed) refusedAt (aimedWindow (not timed || timingOk proposedRows proposedHere pid oid name proposed) oid proposed) ownHeld before)

-- CR 116.2a / 305.1: `pid` plays the land `oid`, as the face `mName` names.
-- Legality is the caller's.
--
-- `offer` is CastDoor.Offered's play, holding the alternative cost the offer
-- states: one an effect instructs during a resolution (CR 305.2a) is made under
-- that effect, so it spends neither a CR 601.3 permission nor a one-shot flash
-- grant, and nobody is asked which it is made under.
--
-- Answers whether the play was made: False where its cost went unpaid
-- (landPlayCost).
--
-- CR 712.9: a modal double-faced card played as a land enters with a chosen
-- land face up. NOT changeZoneEntering, where CR 712.11b turns a
-- put-onto-the-battlefield instruction away.
playLand :: ManaAbilityPerformer.ManaAbilityPerformer -> Maybe (Maybe PermissionCost.PermissionCost) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> Game.Type.Game Bool
playLand perform offer pid oid mName = do
  began <- State.get
  copy <- playedAsCopy (Maybe.isJust offer) pid oid
  case copy of
    Nothing -> playLandAs perform began offer False pid oid mName
    -- No card left to copy, which Action.legalActions does not offer.
    Just Nothing -> pure False
    -- CR 707.2: stamped before the reads below (landFacesOf, CR 101.2's
    -- prohibitions, CR 614.12's entry), so they see the land it is played as.
    Just (Just pc) -> do
      State.modify' (stampedAsCopy pc oid)
      playLandAs perform began offer True pid oid Nothing

-- CR 116.2a: what playing `oid` as the land face `mName` costs, under a play
-- permission or an offer stating `alternative`: the face's mana cost (Glade of
-- the Pump Spells' rulings), and Nothing for a land printing none, as every
-- other does. CR 601.2f's totalling is not asked, a land being no spell (CR
-- 305.1).
--
-- CR 118.9: a mana cost stated instead replaces it, an empty one waiving it. A
-- payment by mana value is left out, each such permission stating it of "a
-- spell" cast that way (Valgavoth, Terror Eater).
landPlayCost :: Maybe PermissionCost.PermissionCost -> ObjectId.ObjectId -> Maybe CardName.CardName -> GameState.GameState -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
landPlayCost alternative oid mName gs = do
  obj <- Game.lookupLayerOne oid gs
  card <- Game.cardOf oid gs
  printed <- Face.manaCost =<< lookup mName (Game.landFacesOf obj card)
  mana <- case alternative of
    Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])) -> Nothing
    Just (PermissionCost.InsteadOfManaCost instead) -> Just instead
    Just (PermissionCost.PayManaValue _) -> Just printed
    Nothing -> Just printed
  pure (Cost.Type.MkCost (Just mana) [])

-- CR 118.3: could `pid` pay landPlayCost's answer now, if it has one?
landPlayPayable :: Maybe PermissionCost.PermissionCost -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> GameState.GameState -> Bool
landPlayPayable alternative pid oid mName gs =
  Foldable.all (\cost -> Cost.actionPayableAt (PaymentSubject.SettingAside oid ManaNarrowing.none) 0 pid oid cost gs) (landPlayCost alternative oid mName gs)

-- CR 116.2a / 601.3: could `pid` pay for a play of `oid` as the land face
-- `mName` under any way the play is open to them? The same ways playLandAs
-- chooses among. True for a land with no mana cost, asked first.
landPlayAffordable :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> GameState.GameState -> Bool
landPlayAffordable pid oid mName gs =
  let permitted = fmap (CastFromZone.alternativeCost . snd) (PlayerEffect.landPermissionsFrom pid (Game.castOrigin (Game.zoneOf oid gs)) oid (asPlayed oid mName gs))
      held = fmap ExilePlayPermission.alternativeCost (filter (verbPlaysLand . ExilePlayPermission.verb) (heldOptions pid oid gs))
      bare = Monad.guard (PlayerEffect.landPlayOpen pid oid (asPlayed oid mName (underHeld oid Nothing gs))) *> [Nothing]
   in Maybe.isNothing (landPlayCost Nothing oid mName gs)
        || Foldable.any (\alternative -> landPlayPayable alternative pid oid mName gs) (ListUtils.nubOrd (bare <> held <> permitted))

-- CR 707.2: `oid` stamped as a copy of these values.
stampedAsCopy :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampedAsCopy pc oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setCopy pc (Object.bindings o)}) oid (GameState.objects gs)}

-- CR 305.1 / 707.2: what `pid`'s play of `oid` makes it a copy of under a
-- play-as-copy permission (Dakkon Blackblade Avatar): Nothing for a play made
-- as the card itself, one an effect instructs (`offered`) included, and one
-- declining the printed "may" (Prompt.OfferedExtra), asked only where the card
-- is playable as itself too. Otherwise one of playAsCopyCandidates chosen at
-- random, and Just Nothing where none is left.
--
-- ONE permission: CR 902.7's vanguard is the only printing, and a player has
-- one vanguard.
playedAsCopy :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe (Maybe PC.ProjectedCharacteristics))
playedAsCopy offered pid oid = do
  learnPlayAsCopyCards pid
  gs <- State.get
  let effects = PlayerEffect.applying pid gs
      candidates = playAsCopyCandidates effects pid oid gs
  case (offered, PlayerEffect.playAsCopyPermissions PlayedAs.LandAtRandom effects pid oid gs, Game.lookupLayerOne oid gs, Game.cardOfHandMember oid gs) of
    (False, (src, permission) : _, Just obj, Just card) -> do
      let itself = Foldable.any (\(mName, _) -> landPlayAffordable pid oid mName gs) (playableFaces effects pid oid obj card gs)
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

-- CR 305.1 / 707.2 / 108.1: the reference cards `pid` may play `oid` as a copy
-- of under its play-as-copy permission, by name, each as the copiable values
-- the copy takes: those learnPlayAsCopyCards remembered for the permission's
-- filter, and that a land play may be made as now, asked as the copy it would
-- make (CR 101.2's prohibitions, landTimingOk with no face of its own, and the
-- mana cost it would have).
-- Empty withholds the play (Action.legalActions).
--
-- Narrowed, not drawn among all and refused: CR 734.1 reverses a play CR 101.2
-- forbids, so a retry ends where the narrowed draw does.
playAsCopyCandidates :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(CardName.CardName, PC.ProjectedCharacteristics)]
playAsCopyCandidates effects pid oid gs = filter (landPlayableAsCopy pid oid gs . snd) (referenceCopies PlayedAs.LandAtRandom effects pid oid gs)

-- CR 101.2 / 116.2a: could `pid` play `oid` as a land with these values now,
-- given a land play to make?
landPlayableAsCopy :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> Bool
landPlayableAsCopy pid oid gs pc =
  let stamped = stampedAsCopy pc oid gs
      rows = PlayerEffect.applying pid stamped
   in not (PlayerEffect.prohibitsPlayingLand rows pid oid stamped) && landTimingOk rows pid oid Nothing stamped && landPlayPayable Nothing pid oid Nothing stamped

-- CR 108.1 / 707.2: the reference cards `pid`'s play-as-copy permissions admit
-- for `oid`, by name, each as the copiable values the copy takes: those
-- learnPlayAsCopyCards remembered.
referenceCopies :: PlayedAs.PlayedAs -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(CardName.CardName, PC.ProjectedCharacteristics)]
referenceCopies playedAs effects pid oid gs =
  let known predicate = Map.findWithDefault Map.empty predicate (Bookkeeping.referenceCards (GameState.bookkeeping gs))
   in fmap (\printingId -> Event.outsideSnapshot pid printingId gs) <$> Map.toList (Map.unions (fmap known (playAsCopyFilters playedAs effects pid oid gs)))

-- CR 707.2: the cards in the game `pid`'s play-as-copy permissions admit for
-- `oid`, each as the copiable values the copy takes, by each name it could be
-- cast by: its front face's, whichever it shows, and that of a back face that
-- can be cast itself (CR 712.8b). One that is face down has no name or mana
-- cost (CR 708.2a), so nothing is cast as it.
gameCopies :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(CardName.CardName, PC.ProjectedCharacteristics)]
gameCopies effects pid oid gs = do
  original <- PlayerEffect.copiedInGame effects pid oid gs
  let showing face = gs {GameState.objects = Map.adjust (\o -> o {Object.face = face}) original (GameState.objects gs)}
      valuesOf face = Event.copiedSnapshot original (showing face)
      front = valuesOf Nothing
      converted = fmap Face.name (Game.cardOf original gs >>= Card.convertedFace)
      backs = filter (\name -> Just name /= converted && Set.notMember name (PC.names front) && Maybe.isNothing (Game.stampHalfNamed name front)) (fmap Face.name (Game.castableFacesOfId original (showing Nothing)))
  take 1 (fmap (\name -> (name, front)) (Set.toList (PC.names front))) <> fmap (\name -> (name, valuesOf (Just name))) backs

-- The filter each play-as-copy permission open to `pid` admits reference cards
-- for `oid` by, the played card's colors (CR 105.2) baked in.
playAsCopyFilters :: PlayedAs.PlayedAs -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Filter.Type.Filter Keyword.Type.Keyword]
playAsCopyFilters playedAs effects pid oid gs =
  let colors = maybe Set.empty Filter.colors (Projection.fullView gs oid)
   in fmap (\(_, permission) -> Filter.bakeProducedColors (Map.singleton Binding.playedLand colors) (PlayAsCopy.original permission)) (filter ((== CopiedFrom.OracleReference) . PlayAsCopy.copiedFrom . snd) (PlayerEffect.playAsCopyPermissions playedAs effects pid oid gs))

-- CR 108.1: ask the interpreter, once per filter, for the reference cards a
-- play-as-copy permission could make each card in `pid`'s hand a copy of,
-- remembered for playAsCopyCandidates, which Action.legalActions reads and
-- cannot ask. So it must run before `pid` is offered a menu
-- (Parun.Engine.Engine). The reference does not change during a game.
learnPlayAsCopyCards :: PlayerId.PlayerId -> Game.Type.Game ()
learnPlayAsCopyCards pid = do
  gs <- State.get
  let effects = PlayerEffect.applying pid gs
      unasked = Set.filter (\x -> Map.notMember x (Bookkeeping.referenceCards (GameState.bookkeeping gs))) (Set.fromList (Foldable.concatMap (\(playedAs, oid) -> playAsCopyFilters playedAs effects pid oid gs) ((,) <$> [PlayedAs.LandAtRandom, PlayedAs.SpellOfChoice] <*> Game.zoneMembers Zone.Hand pid gs)))
  Foldable.for_ unasked $ \predicate -> do
    names <- Game.ask (Prompt.ReferenceCards predicate Nothing Nothing Nothing)
    found <- traverse (\name -> fmap (fmap ((,) name)) (Event.admittedReferenceCard predicate Nothing name)) (ListUtils.nubOrd names)
    State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.referenceCards = Map.insert predicate (Map.fromList (Maybe.catMaybes found)) (Bookkeeping.referenceCards (GameState.bookkeeping g))}})

-- The play itself, `asCopy` where playedAsCopy stamped the card, whose copy
-- then follows it onto the battlefield. `began` is the board the play began on,
-- which an unpaid cost returns to (CR 734.1). Answers playLand's Bool.
playLandAs :: ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> Maybe (Maybe PermissionCost.PermissionCost) -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> Game.Type.Game Bool
playLandAs perform began offer asCopy pid oid mName = do
  let settle = ManaAbilityPerformer.settle perform
      offered = Maybe.isJust offer
  -- CR 406.3a: turned face up just before it is played, so the reads below see
  -- the card rather than that rule's characteristicless object.
  State.modify' (turnedUpForPlay oid Facing.FaceUp)
  -- CR 611.2a / 601.1a: the one-shot flash grants this play spends, asked on
  -- the PRE-MOVE id, which CR 400.7 replaces below, and consumed only once the
  -- land has moved: a move CR 616.1 cancelled played nothing.
  spent <- if offered then pure [] else State.gets (PlayerEffect.spentByLandPlay pid oid . asPlayed oid mName)
  -- CR 305.1 / 400.7i: the Play-verb permission this play is made under, which
  -- says the budget it spends and the riders it hands the land, asked of the
  -- pre-move board likewise.
  before <- State.get
  let unheld = underHeld oid Nothing before
      board = asPlayed oid mName before
      bare = PlayerEffect.landPlayOpen pid oid (asPlayed oid mName unheld)
      heldPlays = filter (verbPlaysLand . ExilePlayPermission.verb) (heldOptions pid oid before)
      -- CR 601.3: whether a play made under no player's permission is one made
      -- under a held permission that gives or spends something:
      -- a-land-under-lightstall-inquisitor-and-yawgmoths-testament-is-played-untapped
      differs = not bare && not (Foldable.null heldPlays) && Foldable.all (landUnderDiffers oid mName before) heldPlays
      -- CR 118.3: only a way whose cost can be paid is one to choose:
      -- glade-of-the-pump-spells-played-under-hauken-s-insight-costs-nothing
      affordable alternative = landPlayPayable alternative pid oid mName before
      payableHeld = filter (affordable . ExilePlayPermission.alternativeCost) heldPlays
      payableWay way = case way of
        Nothing -> (bare && affordable Nothing) || not (Foldable.null payableHeld)
        Just (_, grant) -> affordable (CastFromZone.alternativeCost grant)
  permission <-
    if offered
      then pure Nothing
      else choosePlayPermission pid oid (filter payableWay (PlayerEffect.landPermissionOptions (\src -> Event.permissionLinked pid src board oid) (not (Foldable.null heldPlays)) differs pid oid board))
  -- CR 601.3: and, made under the card's own permissions, which of them, where
  -- it holds several land-playing ones that differ, or what opens the play
  -- without them (PlayerEffect.landPlayOpen); every read of the permission
  -- below is of `held`, the board narrowed to it
  -- (dark-depths-under-kaldring-and-kethis-is-played-untapped,
  -- a-snow-land-under-kaldring-and-crucible-of-worlds-is-played-untapped).
  chosen <- if offered || Maybe.isJust permission then pure Nothing else chooseHeldPermission pid oid (const True) (bare && affordable Nothing) (const True) (landUnderDiffers oid mName before) (\held -> Foldable.elem held payableHeld) before
  let held = maybe before (\p -> underHeld oid p before) chosen
      riders played = foldMap (\(src, _) -> Event.permissionRiders src before played) permission
  -- CR 116.2a: paid before the land moves, so it can't help pay for itself.
  let alternative = Maybe.fromMaybe ((permission >>= CastFromZone.alternativeCost . snd) Applicative.<|> (Monad.join chosen >>= ExilePlayPermission.alternativeCost)) offer
  paid <- case landPlayCost alternative oid mName before of
    Nothing -> pure True
    Just cost -> Maybe.isJust <$> Cost.payAction perform began (PaymentSubject.SettingAside oid ManaNarrowing.none) 0 pid oid cost
  Monad.when paid $ do
    entryRow <- if Maybe.isNothing permission && not offered then installLandEntry pid oid held else pure Nothing
    -- CR 110.2 / 305.1: the permanent enters under the player who PLAYED it, not
    -- the card's owner (Sen Triplets).
    --
    -- CR 614.1a: a land an EntryRewrite.PayToEnter turns into the graveyard
    -- was still played, so it spends the permission as a land that arrived does.
    State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.refusedEntries = Just Set.empty}})
    -- CR 400.11: a stand-in for a card outside the game left no zone, so its
    -- card is brought in rather than moved.
    --
    -- CarryOver.Played follows installLandEntry's row onto the arriving land.
    moved <-
      if Map.member oid (GameState.outsideFinds before)
        then Event.playFromOutside settle pid oid mName
        else Event.changeZoneWithCause settle Nothing (Relocation.plain oid Zone.Battlefield) {Relocation.under = Just pid, Relocation.shown = mName, Relocation.carrying = if asCopy then CarryOver.PlayedAsCopy else CarryOver.Played}
    -- CR 707.2: the copy follows the card onto the battlefield
    -- (CarryOver.PlayedAsCopy). A move CR 616.1 cancelled left it in the hand, played as nothing, so it is no copy there.
    Monad.when (asCopy && Seq.null moved) $
      State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.delete Binding.copySource (Object.bindings o)}) oid (GameState.objects g)})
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
      State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.cardsPlayed = Foldable.foldr (\x -> Map.insert x pid) (Links.cardsPlayed (GameState.links g)) (oid <| moved)}})
      -- CR 400.7i: the rest of the effect that allowed this play names the
      -- permanent rather than the card (Fires of Mount Doom). Nothing for a play
      -- made under another permission:
      -- a-forest-exiled-by-fires-of-mount-doom-is-played-under-yawgmoths-testament
      Foldable.for_ (Seq.lookup 0 moved) $ \land ->
        State.modify' (followIntoSpell (Monad.join chosen) oid land)
      -- CR 614.1c / 508.4: what the land does as it enters is part of the play,
      -- so it must run before the board is filed below:
      -- arni-metalbrow-triggers-on-a-dryad-arbor-djinn-of-wishes-plays-into-kira-nerys-attack
      Settle.entryEffects settle (== EntryRun.AsEnters)
      -- CR 305.1: the play itself, for TriggerCondition.PlayerPlaysLand.
      State.modify' (Event.recordEvent (GameEvent.LandPlayed (LandPlayed.MkLandPlayed pid (Maybe.fromMaybe oid (Seq.lookup 0 moved)) (Game.castOrigin (Game.zoneOf oid before)) (exileLinkLeaving oid before) (fmap fst permission))))
    -- CR 305.2a. CR 305.4: the only tally, an effect that PUTS a land onto the
    -- battlefield not being one.
    State.modify' (\g -> g {GameState.landsPlayed = Map.insertWith (+) pid 1 (GameState.landsPlayed g)})
    -- CR 603.4: the play is over, so its board is filed now rather than when the
    -- instruction allowing it finishes, which may play another land first
    -- (cr-603-4-fastbond-reads-each-land-*).
    State.modify' Trigger.fileBoards
  pure paid

-- CR 601.3: the permissions `oid` holds that a play of it by `pid` could be
-- made under, one per distinguishable outcome, oldest first. Two differing only
-- in WHICH grant's budget they spend are one where the two budgets have the
-- same plays left over the same cards, and likewise two differing only in which
-- resolution granted them where one ability of one source armed the same
-- delayed entries beside each (Havengul Lich activated twice). Both are
-- regression fences: no card in data/cards/ reaches either.
heldOptions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ExilePlayPermission.ExilePlayPermission]
heldOptions pid oid gs =
  let unstamped permission = permission {ExilePlayPermission.budget = fmap (\budget -> budget {PlayBudget.granted = Timestamp.MkTimestamp 0}) (ExilePlayPermission.budget permission), ExilePlayPermission.resolution = Nothing}
   in ListUtils.nubOrdOn unstamped (Expiry.openPermissions pid oid gs)

-- CR 601.3: the board on which `oid` holds `permission` alone, or none where a
-- play is made under the card's own ability instead.
underHeld :: ObjectId.ObjectId -> Maybe ExilePlayPermission.ExilePlayPermission -> GameState.GameState -> GameState.GameState
underHeld oid permission gs = gs {GameState.objects = Map.adjust (\o -> o {Object.playPermissions = Maybe.maybeToList permission}) oid (GameState.objects gs)}

-- CR 601.3: one board per heldOptions entry, underHeld, then the board holding
-- none, each beside True; the board itself, beside False, where `pid` may use
-- none:
-- khan-vengeful-heart-exiled-by-elite-spellbinder-is-cast-for-its-own-mana-cost
heldBoards :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(Bool, GameState.GameState)]
heldBoards pid oid gs = case heldOptions pid oid gs of
  [] -> [(False, gs)]
  options -> fmap (\permission -> (True, underHeld oid permission gs)) (fmap Just options <> [Nothing])

-- CR 601.3 / 305.1: which heldOptions entry a play of `oid` by `pid` is made
-- under, among those `admits` and on whose narrowed board `playable` holds.
-- Nothing where `pid` may use none.
--
-- Just Nothing is a play made under no held permission, `able` saying one is
-- legal. Offered where no entry can be used
-- (lava-spike-under-mavinda-is-cast-under-yawgmoths-will-for-its-mana-cost),
-- and otherwise where `apart` says of the entries that nothing asked later
-- (castWays) tells that play from theirs and every entry `differs` from it: an
-- entry that does not is that same play
-- (kaldring-the-rimestaff-under-kethis-casts-jorn-untapped).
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
-- the card's own ability (CR 400.7h, 613.1f, 118.9, 601.2f, 118.14).
castUnderDiffers :: ObjectId.ObjectId -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
castUnderDiffers oid gs permission =
  ExilePlayPermission.spellEnters permission == TapState.Tapped
    || not (Foldable.null (ExilePlayPermission.keywords permission))
    || Maybe.isJust (ExilePlayPermission.alternativeCost permission)
    || ExilePlayPermission.increase permission > 0
    || ExilePlayPermission.spending permission /= ManaSpending.AsProduced
    || Maybe.isJust (ExilePlayPermission.budget permission)
    || followsPlay oid gs permission

-- CR 601.3: castUnderDiffers for a land play (CR 400.7i, 118.9).
landUnderDiffers :: ObjectId.ObjectId -> Maybe CardName.CardName -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
landUnderDiffers oid mName gs permission =
  ExilePlayPermission.landEnters permission == TapState.Tapped
    || landPlayCost (ExilePlayPermission.alternativeCost permission) oid mName gs /= landPlayCost Nothing oid mName gs
    || Maybe.isJust (ExilePlayPermission.budget permission)
    || followsPlay oid gs permission

-- CR 400.7h / 400.7i: does the rest of the effect that granted `permission`
-- find what a play of the card `oid` under it becomes (Fires of Mount Doom)?
-- followIntoSpell's own answer, to any other id:
-- squee-the-immortal-exiled-by-fires-of-mount-doom-is-cast-under-its-own-permission
followsPlay :: ObjectId.ObjectId -> GameState.GameState -> ExilePlayPermission.ExilePlayPermission -> Bool
followsPlay oid gs permission =
  let other = ObjectId.MkObjectId (ObjectId.unwrap oid + 1)
   in GameState.stored (followIntoSpell (Just permission) oid other gs) /= GameState.stored gs

-- CR 601.3: one play spent from the budget a played card's held permission
-- shares with the other cards its grant covered, and every one of their
-- permissions closed once none is left. Another grant's permission on the same
-- card stands.
--
-- A per-type budget spends the card type `played` is cast as: the one it has
-- left, or, where it has several, the one `pid` chooses, per Aminatou's
-- Augury's 2018-07-13 ruling.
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

-- CR 400.7i / 614.1d: a land `pid` plays out of exile or a graveyard under the
-- card's own permission enters as ExilePlayPermission.landEnters says: one
-- floating EntryR row naming the land, which the move's CarryOver.Played
-- follows onto the permanent, so it competes under CR 616.1 with an "enter
-- untapped" row (Spelunking's ruling, 2023-11-10;
-- cr-616-1-the-land-played-under-lightstall-inquisitor-s-permission-enters-*).
-- Installed for this play alone, not bound to the card, so the card put onto
-- the battlefield by anything else enters untapped. The graveyard:
-- kaldring-the-rimestaff-plays-a-snow-land-from-the-graveyard-that-enters-tapped
--
-- Its timestamp, for the caller to drop the row after the move; Nothing where
-- no row is owed.
--
-- The row's "you" is the permission's source's controller (CR 109.5); CR
-- 616.1's chooser is the land's controller either way.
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
-- enters as ExilePlayPermission.spellEnters says, through one floating EntryR
-- row, which Parun.Engine.Event.Carry.reenter follows onto the permanent:
-- kaldring-the-rimestaff-casts-a-snow-creature-from-the-graveyard-that-enters-tapped
installSpellEntry :: PlayerId.PlayerId -> Maybe ExilePlayPermission.ExilePlayPermission -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installSpellEntry pid permission spell gs = case permission of
  Just held
    | ExilePlayPermission.spellEnters held == TapState.Tapped ->
        let src = ExilePlayPermission.source held
         in snd (Replacement.replacementRow src (Maybe.fromMaybe pid (Projection.controllerOf src gs)) Binding.castSpell spell (Replacement.entryRewriting Binding.castSpell (EntryRewrite.EntersTapState TapState.Tapped)) gs)
  _ -> gs

-- CR 601.3: PlayerEffect.castPermissionOptions for a cast of `oid` out of
-- `origin`, open without a grant where the card carries a permission of its
-- own. For a timed cast alone: castSpellWith's `permissions` gives an untimed
-- one no way. The graveyard arm:
-- locke-treasure-hunter-s-one-spell-is-spent-by-a-knight-not-cast-under-haakon
--
-- `castFor` is the keyword the candidate's cost came from: a permission of the
-- card's naming that keyword's family (Tenacious Underdog's "using its blitz
-- ability") opens the zone for that cost alone (ownGraveyardWays).
--
-- CR 702.185a: warp's cost names the hand, so out of a graveyard only such a
-- permission is a way to pay it, and nothing is asked:
-- timeline-culler-warped-from-the-graveyard-leaves-locke-treasure-hunter-s-one-spell
castWays :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CastOrigin.CastOrigin -> Face.Face Card.Type.Card -> GameState.GameState -> Maybe Keyword.Type.Keyword -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
castWays linked pid oid origin face gs castFor =
  let family = castFor >>= Keyword.familyOf
      ownOpen = case origin of
        -- CR 702.143a / 118.9a: a foretold card's own permission is to cast it
        -- for its foretell cost alone. CR 702.170d's still opens to every cost:
        -- no grant in data/cards/ that a way tells apart from it (a budget, a
        -- rider, a cost) reaches a plotted card.
        CastOrigin.FromZone Zone.Exile -> exileOpen (family == Just KeywordFamily.Foretell) pid oid face gs
        CastOrigin.FromZone Zone.Graveyard -> permitsCastUnderPermission pid oid face gs || PlayerEffect.mayPlayFromOwnGraveyard Map.empty PermissionVerb.Cast pid oid gs
        -- CR 702.139a: a companion's own, a way apart from a wish's:
        -- companion/old-companion-cast-under-playtest-wish-leaves-the-companion-s-one-cast
        CastOrigin.OutsideTheGame -> permitsCastUnderPermission pid oid face gs
        _ -> False
      -- CR 118.8: a cast an effect offers never asks, that offer being the
      -- permission it is made under:
      -- sticker/cr-608-2g-a-stickered-card-offered-by-chandra-acolyte-of-flame-owes-the-st
      --
      -- Only one in the caster's graveyard, the permission's "your graveyard",
      -- Shaman's Trance's CR 609.4a widening included
      -- (glimpse-the-cosmos-cast-under-trance-*).
      own = if origin == CastOrigin.FromZone Zone.Graveyard && PlayerEffect.inGraveyardAsYours pid oid gs then ownGraveyardWays pid oid face gs family else []
      -- CR 601.3: whether a cast under the permission the card holds differs
      -- from one under another. Not for one stating an alternative cost, which
      -- no other permission lends (CR 118.9b), so the free cast is made under
      -- it unasked:
      -- idol-of-endurance-beside-yawgmoths-testament-spends-its-one-free-spell
      differs = case Expiry.openPermissions pid oid gs of
        permission : _ -> castUnderDiffers oid gs permission && Maybe.isNothing (ExilePlayPermission.alternativeCost permission)
        [] -> False
   in if origin == CastOrigin.FromZone Zone.Graveyard && family == Just KeywordFamily.Warp
        then fmap (\(source, grant) -> fmap (\sid -> (sid, grant)) source) own
        else PlayerEffect.castPermissionOptions (Cost.castChoice pid oid gs) linked ownOpen differs own pid origin oid gs

-- CR 118.8 / 118.9 / 601.3: each graveyard permission the card carries for
-- itself, its condition asked of `pid` (CR 109.5), that names the `family` cast
-- for (Sabin, Master Monk), or names none and adds to its cast
-- (Cost.addsToItsCast), as the unlimited CastFrom row a way is: the choice
-- among ways is what lets a cast under another permission skip that cost and
-- those counters, and one under this permission leave another's budget unspent.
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
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )

-- CR 601.3 / 702.138a: what a cast for the cost of `castFor` is made under, the
-- one answer the gate and castProposed read. Nothing where the keyword's own
-- sentence is the permission and the cost at once (escape, flashback, disturb),
-- or the permission beside another cost (CastAs.permittedBy): none of a way's
-- costs is paid. Otherwise castWays.
candidateWays :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Zone.Zone -> Face.Face Card.Type.Card -> GameState.GameState -> CastAs.CastAs -> Maybe [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
candidateWays linked pid oid zone face gs castAs =
  let cardTypes = PC.cardTypes (Projection.copiableCharacteristics oid gs)
      -- Keyword.permissionsFor answers [] for disturb, whose permission reaches
      -- only the back face (permitsDisturb).
      ownSentence keyword = not (Foldable.null (Keyword.permissionsFor cardTypes keyword)) || Keyword.familyOf keyword == Just KeywordFamily.Disturb
      castFor = CastAs.keyword castAs
   in if Maybe.isJust (CastAs.permittedBy castAs) || Foldable.any ownSentence castFor
        then Nothing
        -- CR 601.3e / 719.3a: read off the board the candidate's choice
        -- produces.
        else Just (castWays linked pid oid (Game.castOrigin zone) face (proposedFor pid oid castAs gs) castFor)

-- CR 601.3 / 702.103d: `candidates` less any no way admits on its own board, where
-- another's way does: with only Muldrotha's creature permission left, Nyxborn
-- Rollicker's printed cost and not its bestow cost. A list with no way at all is
-- left alone, its cast being allowed by something no way names (CR 903.8).
--
-- For a timed cast alone: no way admits one an effect offers or a search cast.
candidatesWithWays :: PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> [CandidateCost.CandidateCost] -> [CandidateCost.CandidateCost]
candidatesWithWays pid oid name proposed candidates = case proposedFace oid name proposed of
  Nothing -> candidates
  Just face ->
    let hasWay candidate =
          let castAs = CandidateCost.castAs candidate
           in maybe True (not . Foldable.null) (candidateWays (const False) pid oid (Game.zoneOf oid proposed) face (proposedFor pid oid castAs proposed) castAs)
     in if Foldable.any hasWay candidates then filter hasWay candidates else candidates

-- CR 118.8 / 601.2f / 118.14 / 118.9: each way a cast could be made under,
-- beside what it would bring; one empty row, under no permission, where there
-- is none to choose among.
wayCosts :: Maybe [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)] -> [(Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone), ([CostComponent.CostComponent Keyword.Type.Keyword], [AppliedReduction.AppliedReduction], ManaSpending.ManaSpending, Maybe PermissionCost.PermissionCost))]
wayCosts ways = case Maybe.fromMaybe [] ways of
  [] -> [(Nothing, ([], [], ManaSpending.AsProduced, Nothing))]
  options -> fmap (\way -> (way, (PlayerEffect.permissionCosts way, PlayerEffect.permissionReductions way, PlayerEffect.permissionSpending way, PlayerEffect.permissionAlternative way))) options

-- CR 118.9 / 118.9a / 118.9d: what `candidate` costs under a way offering
-- `alternative`. Nothing, the way being unusable for it, where Cost.overPrinted
-- refuses the candidate
-- (warped-space-adds-no-second-alternative-cost-to-a-valgavoth-cast), or where
-- `allowed` refuses the spell that cost makes (CR 601.2e): its X fixed at 0 by
-- CR 107.3b is below Mind Grind's floor or leaves Mind Spring even under Void
-- Winnower (Zaffai and the Tempests' scenarios).
underAlternative :: PC.ProjectedCharacteristics -> (CandidateCost.CandidateCost -> Bool) -> Face.Face card -> Maybe PermissionCost.PermissionCost -> CandidateCost.CandidateCost -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
underAlternative spell allowed face alternative candidate =
  let cost = CandidateCost.cost candidate
   in case alternative of
        Nothing -> Just cost
        Just paid -> do
          laid <- Cost.overPrinted spell paid face candidate
          Monad.guard (allowed candidate {CandidateCost.cost = laid, CandidateCost.alternative = True})
          pure laid

-- wayCosts at the gate, no spell's rider weighed: such a rider is no price.
permissionCostChoices :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> CastAs.CastAs -> [(Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone), ([CostComponent.CostComponent Keyword.Type.Keyword], [AppliedReduction.AppliedReduction], ManaSpending.ManaSpending, Maybe PermissionCost.PermissionCost))]
permissionCostChoices pid oid face gs = wayCosts . candidateWays (const False) pid oid (Game.zoneOf oid gs) face gs

withPermissionCosts :: [CostComponent.CostComponent Keyword.Type.Keyword] -> Cost.Type.Cost Keyword.Type.Keyword -> Cost.Type.Cost Keyword.Type.Keyword
withPermissionCosts extra cost = cost {Cost.Type.components = Cost.Type.components cost <> extra}

-- CR 601.3 / 305.1: which of `options` (PlayerEffect.castPermissionOptions,
-- PlayerEffect.landPermissionOptions) the play of `oid` is made under. Two
-- already differ in what the play spends or is given.
choosePlayPermission :: PlayerId.PlayerId -> ObjectId.ObjectId -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)] -> Game.Type.Game (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone))
choosePlayPermission pid oid options =
  Monad.join <$> Game.chooseAmong (\decider asked -> Prompt.ChoosePlayPermission decider asked oid) pid options

-- CR 400.7h: `old` is the card as it lay in exile and `new` its incarnation on
-- the stack, so every reference the granting effect captured is moved from one
-- to the other: Dire Fleet Daredevil's exile rider was installed before the
-- spell it names existed. CR 400.7i says the same of a land card played, `new`
-- being the permanent.
--
-- Scoped to that effect: a row some other object installed keeps naming the
-- card. A delayed entry follows only where the resolution that armed it
-- (SourceChoices.resolution) granted the permission too
-- (havengul-lich-activated-twice-on-one-card-gains-the-abilities-once). A
-- floating replacement row records no resolution and follows by source alone,
-- so one source's two grants on one card move both rows, unobservably, the rows
-- being alike there. Nothing for a cast the rules themselves allowed, and for
-- CR 608.2g's offer, which binds the spell through Parun.Types.OfferCast's
-- `slot` instead.
--
-- Both captured environments must be rewritten: the floating replacement
-- store's, and a delayed triggered ability's (CR 603.7c;
-- cr-400-7h-a-delayed-trigger-armed-beside-the-grant-follows-the-spell).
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
-- (CR 601.2a, 707.2); its next move mints an id the set does not hold
-- (bombardment-makes-a-card-in-hand-a-missile-that-stays-one-as-it-is-cast).
followCopyIntoSpell :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
followCopyIntoSpell old new gs =
  let follow row = case ActiveCopy.covers row of
        CopyCoverage.These covered
          | Set.member old covered -> row {ActiveCopy.covers = CopyCoverage.These (Set.insert new (Set.delete old covered))}
        _ -> row
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = fmap follow (StoredEffects.copyEffects (GameState.stored gs))}}

-- followCopyIntoSpell's ruling for a copy effect stating no duration: the
-- stamp the card `old` carried in `before` is stamped on the spell `new`, which
-- Object.newIncarnation minted bare
-- (cr-707-2-a-graveyard-card-that-is-a-copy-is-priced-at-the-copy-s-*).
carryCopyIntoSpell :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
carryCopyIntoSpell before old new gs = case Game.lookupObject old before of
  Nothing -> gs
  Just card ->
    let stamps = Binding.copyStamps (Object.bindings card)
     in gs {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.union stamps (Object.bindings o)}) new (GameState.objects gs)}

-- CR 603.7g: the delayed triggered ability a static ability creates as its
-- player takes the action it allows (Spider Climb's sacrifice), created as the
-- cast completes, so a countered spell's still triggers. The source is the
-- object with the static ability, `source`: the spell itself for its own
-- permission, controlled by its caster. Keyword.becameSlot names the spell
-- `sid` until Parun.Engine.Stack.armBecame renames it to the permanent it
-- becomes, and names nothing if it becomes none.
armCastUnder :: ObjectId.ObjectId -> (ObjectId.ObjectId, PlayerId.PlayerId, AbilityName.AbilityName) -> GameState.GameState -> GameState.GameState
armCastUnder sid (source, controller, name) gs = case Projection.declaredDelayedAbility source name gs of
  Nothing -> gs
  Just ability -> Event.armDelayed DelayedKind.Ordinary ability (Projection.delayedSnapshotOf source gs) source (Game.acquisitionOf source gs) Nothing controller (Map.singleton Keyword.becameSlot (Binding.toObject sid)) (Just TurnWindow.AnyTurn) Nothing gs

-- CR 611.2a / 611.2c: Savage Summoning installs three rows: the flash grant,
-- whose Duration.UntilUsed names the slot, and two riders that read the slot
-- through Filter.IsBound. The cast that spends the grant (`spent`) binds
-- `spell` into every row the grant's source installed that has not bound the
-- slot yet, so two Summonings each bind their own rows to the same spell (its
-- ruling) and a row already bound keeps its spell
-- (cr-611-2a-701-6a-savage-summoning-s-creature-is-cast-in-upkeep-*,
-- cr-611-2a-two-savage-summonings-each-give-the-next-creature-a-counter).
--
-- The cast road only: a land play spends a grant (spentByLandPlay) but is no
-- spell for "that spell" to name.
bindUser :: [ActivePlayerEffect.ActivePlayerEffect] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
bindUser spent spell gs =
  let binds = do
        row <- spent
        Expiry.WhenUsed (Just slot) _ <- [ActivePlayerEffect.expiry row]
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

-- CR 614.1d / 400.7h: the entry riders (Leonardo, Sewer Samurai) of the
-- permission the cast of `spell` was made under: one floating EntryR row naming
-- the spell per rider, which Parun.Engine.Event.Carry.reenter follows onto the
-- permanent it becomes.
--
-- STORED as the spell is cast, so the rider outlives its source:
-- docs/decisions/does-a-permissions-entry-rider-outlive-its-source.md.
installPermissionEntry :: PlayerId.PlayerId -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installPermissionEntry caster permission spell gs = case permission of
  Nothing -> gs
  Just (src, grant) ->
    let install g rewrite = snd (Replacement.replacementRow src caster Binding.castSpell spell (Replacement.entryRewriting Binding.castSpell rewrite) g)
        rewrites =
          fmap EntryRewrite.WithCounters (Maybe.maybeToList (CastFromZone.entersWith grant))
            <> fmap EntryRewrite.EntersTapState (filter (== TapState.Tapped) [CastFromZone.spellEnters grant])
     in Foldable.foldl' install gs rewrites

-- CR 614.1d / 601.2i: the entry counters (Chorus of the Conclave) each optional
-- addition the cast of `spell` paid for: one floating EntryR row naming the
-- spell per addition, its amounts fixed now off the counts announced on the
-- spell (CR 601.2b), because the row follows the spell onto the permanent (CR
-- 400.7), which carries none of the spell's bindings. Created as the cost is
-- paid, so the addition's source leaving the battlefield after the cast takes
-- nothing back
-- (docs/decisions/whether-chorus-of-the-conclaves-counters-need-chorus-as-the-creature-enters.md).
-- Proved by
-- chorus-of-the-conclave-leaving-after-the-cast-still-gives-the-paid-counters.
installAdditionEntries :: PlayerId.PlayerId -> [WithCounters.WithCounters] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installAdditionEntries caster payoffs spell gs0 =
  let fixed (WithCounters.MkWithCounters counters) =
        WithCounters.MkWithCounters (Map.filter (/= Quantity.Literal 0) (fmap (Quantity.Literal . toInteger . Cost.xValue Nothing caster spell gs0) counters))
      install gs payoff
        | Map.null (WithCounters.counters payoff) = gs
        | otherwise = snd (Replacement.replacementRow spell caster Binding.castSpell spell (Replacement.entryRewriting Binding.castSpell (EntryRewrite.WithCounters payoff)) gs)
   in Foldable.foldl' install gs0 (fmap fixed payoffs)

-- CR 614.1a / 608.2n / 701.6a: a permission's exile-instead rider (The Great
-- Work; Glimpse the Cosmos's own, through ownGraveyardWays): one floating
-- ZoneChangeR row naming the spell by slot, its owner in the rider's relation
-- to the caster (CR 400.3: "your graveyard" passes over another player's card),
-- stored as the spell is cast, as installPermissionEntry's is. Event.reenter
-- re-keys no such row, so a spell that becomes a permanent leaves it behind (CR
-- 400.7).
-- The exile:
-- the-great-work-makes-treasures-then-exiles-each-spell-cast-from-any-graveyard-this-way-and
-- The relation:
-- maestros-ascendancy-leaves-an-opponent-s-card-cast-under-trance-in-its-graveyard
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

-- CR 205.1b / 400.7a: the creature types the permission the cast of `spell` was
-- made under adds: one stored effect per type naming the spell, which
-- Parun.Engine.Event.Carry.carryOver re-keys onto the permanent it becomes, so
-- it is one on the stack too (The Tomb of Aclazotz's ruling;
-- cr-205-1b-a-creature-cast-under-the-tomb-of-aclazotz-is-a-vampire-*).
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
-- last exiled card (Ice Cauldron) now name the spell the card became, CR 400.7
-- having made it a new object before CR 601.2h's payment.
followIntoPools :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
followIntoPools old new gs =
  let follow unit
        | ManaUnit.sourceLastExiled unit == Just old = unit {ManaUnit.sourceLastExiled = Just new}
        | otherwise = unit
   in gs {GameState.manaPool = fmap (Mana.Type.MkMana . fmap follow . Mana.Type.unwrap) (GameState.manaPool gs)}

-- CR 601.2c's own scope ("only if an alternative or additional cost ... was
-- chosen"), with 702.33g, 702.113b, 702.166d, 702.174m and 702.194c its
-- instances: a Quantity naming a CAST-ANNOUNCEMENT fact (CR 601.2b) rather than
-- a board or resolution one, and Quantity.Literal, the threshold side of every
-- such comparison.
--
-- Nothing else qualifies: a clash, a coin flip, or a comparison against CR
-- 601.2b's own X (not yet announced when trimModeTargetSlotsBy runs) must NOT
-- be treated as already decided here (Parun.CastSpec's "CR 702.33g unkicked
-- Jilt needs no second target").
isCastAnnouncementQuantity :: Quantity.Quantity -> Bool
isCastAnnouncementQuantity q = case q of
  Quantity.Literal _ -> True
  Quantity.TimesPaid _ -> True
  Quantity.CastUsing _ -> True
  _ -> False

-- The Condition built ENTIRELY from such quantities, so a mixed clause is not
-- mistaken for a safe one. A phase window is not one: CR 601.2c lets a spell go
-- without a target only for a cost or mode chosen for it, so Return to Dust
-- "can always target a second artifact or enchantment" (ruling, 2021-03-19;
-- return-to-dust-in-your-combat-targets-two-and-exiles-one). The window's own
-- arm is a regression fence.
isCastAnnouncementCondition :: Condition.Type.Condition -> Bool
isCastAnnouncementCondition condition = case condition of
  Condition.Type.Compares c -> isCastAnnouncementQuantity (Compares.measured c) && isCastAnnouncementQuantity (Compares.threshold c)
  Condition.Type.Any conditions -> Foldable.all isCastAnnouncementCondition conditions
  Condition.Type.All conditions -> Foldable.all isCastAnnouncementCondition conditions
  Condition.Type.During _ -> False
  Condition.Type.IsNumber _ measured -> isCastAnnouncementQuantity measured

-- CR 702.33g/702.113b: does a clause's printed "if" hold ALREADY, at CR
-- 601.2c's step? The cost announcements (Cost.stampPaidCosts, stampCastUsing)
-- must be settled above this step. Anything but a cast-announcement condition
-- is treated as APPLYING, so this only ever narrows the declared slots.
--
-- A triggered ability's source may have left before the ability is put on the
-- stack, so it is read as it last existed (CR 113.7a).
clauseAppliesAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseAppliesAt pid sid gs = announcedConditionAt pid sid gs . Clause.condition

-- The same question of an "if" wherever it is printed, an intervening one
-- included.
announcedConditionAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe Condition.Type.Condition -> Bool
announcedConditionAt pid sid gs stated = case stated of
  Nothing -> True
  Just condition
    | isCastAnnouncementCondition condition -> Condition.holds (Projection.viewWithLastKnownAnywhere gs) (Projection.sourceContext gs (Just pid) sid) gs sid condition
    | otherwise -> True

-- CR 601.2i: files the game as the spell becomes cast, if a Quantity.AsCast
-- will read it. After CR 601.2g's mana abilities, so a Dragon sacrificed for
-- mana is gone (Draconic Roar's ruling of 2015-02-25). The whole board rather
-- than the wrapped quantity's value, since a text change (CR 612.1) can reword
-- that quantity before it is read.
--
-- Every permanent spell files, whatever its text: the permanent can enter as a
-- copy of one whose abilities read it (CR 400.7d, 707.2; Clone of Orator of
-- Ojutai), chosen only as it enters.
fileCastBoard :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
fileCastBoard sid gs =
  let projected = Projection.project sid gs
      (asSpell, asPermanent) = Projection.readsCastBoard projected
      permanentSpell = Foldable.any Card.isPermanentType (Set.toList (PC.cardTypes projected))
      snapshots = GameState.snapshots gs
      board = gs {GameState.snapshots = snapshots {Snapshots.boardAfterEvent = Map.empty, Snapshots.boardBeforeEvent = Map.empty, Snapshots.boardAtControlSample = Nothing, Snapshots.heldBoards = [], Snapshots.boardAsCast = Map.empty}}
   in if asSpell || asPermanent || permanentSpell then gs {GameState.snapshots = snapshots {Snapshots.boardAsCast = Map.insert sid (sid, board) (Snapshots.boardAsCast snapshots)}} else gs

-- CR 702.33g/702.113b judged BEFORE CR 601.2b's cost is announced: no board
-- carries a kicker or awaken decision yet, only which alternative-cost
-- candidate (`castFor`) the caller is asking about.
--
-- Quantity.TimesPaid reads `paid`, a record as Object.paidCosts keeps it. The
-- callers ask one declaration at a time (Cost.gateDeclarations): a target only
-- the declared branch or only the declined one needs must never be REQUIRED to
-- offer the cast (CR 601.2c's "alternative targets", Into the Flood Maw).
--
-- Condition.During is never asked: isCastAnnouncementCondition does not pass a
-- window. True is the conservative "applies" default.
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
-- isCastAnnouncementQuantity's three shapes: everything else answers Nothing,
-- which holdsForCandidate's Compares arm reads as False.
candidateQuantity :: Maybe Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Quantity.Quantity -> Maybe Integer
candidateQuantity castFor paid q = case q of
  Quantity.Literal n -> Just n
  Quantity.TimesPaid designator -> Just (toInteger (Keyword.timesPaid Acquisition.Own designator paid))
  Quantity.CastUsing designator -> Just (if Foldable.any (Keyword.designatesCast designator) castFor then 1 else 0)
  _ -> Nothing

-- CR 601.2c before CR 601.2b: each printed optional cost of the face bound as
-- declined, so a count reading them is read: unbound, Primitive Justice's
-- "target artifact" plus one per payment reads no number and the cast is
-- offered with no artifact to target:
-- data/scenarios/primitive-justice-is-not-offered-with-no-artifact-to-target.json
unpaidPrinted :: Face.Face Card.Type.Card -> Map.Map SlotName.SlotName Binding.Type.Binding
unpaidPrinted face = Binding.fromAnnounced (0 <$ Map.fromList (printedOptionals face))

-- CR 118.8b: each printed optional cost of the face, under the name its count is
-- bound at.
printedOptionals :: Face.Face card -> [(SlotName.SlotName, OptionalCost.OptionalCost)]
printedOptionals face = zipWith (\index optional -> (Binding.optionalCostPaid index, optional)) [0 ..] (CastingCosts.optionalCosts (Face.castingCosts face))

-- CR 601.2c: unpaidPrinted under what `oid` has bound as declared
-- (bindAnnounced), which a target slot's filter or count reads.
printedPayments :: ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
printedPayments oid face gs =
  let unpaid = unpaidPrinted face
   in Map.union (foldMap (\o -> Map.restrictKeys (Object.bindings o) (Map.keysSet unpaid)) (Game.lookupObject oid gs)) unpaid

-- CR 601.2b / 601.2c: the declarations of the face's printed optional costs a
-- gate asks under, as Cost.gateDeclarations names the keywords': every set of
-- those a target slot's filter reads, each paid once, none first, since each may
-- let the spell target what the others do not
-- (cleaver-blow-is-offered-where-its-targets-passages-can-be-paid-for).
--
-- Unprinted: one read by a slot's count alone that lets a spell be cast with
-- fewer targets, or one a filter reads for more than one payment.
printedDeclarations :: Maybe (Face.Face Card.Type.Card) -> [Map.Map SlotName.SlotName Natural.Type.Natural]
printedDeclarations mFace = case mFace of
  Nothing -> [Map.empty]
  Just face ->
    let aimed = foldMap (foldMap BoundSlots.boundSlots . TargetSlot.filter) (Modal.allTargetSlots (Face.spell face))
     in fmap (Map.fromSet (const 1) . Set.fromList) (List.subsequences (filter (\name -> Set.member name aimed) (fmap fst (printedOptionals face))))

-- CR 118.8b: how many times each printed optional cost answered so far is paid,
-- in printed order.
printedCounts :: [(OptionalCost.OptionalCost, Natural.Type.Natural)] -> Map.Map SlotName.SlotName Natural.Type.Natural
printedCounts = Map.fromList . zipWith (\index (_, times) -> (Binding.optionalCostPaid index, times)) [0 ..]

-- CR 601.2f: a cost with the face's printed optional costs added, each as many
-- times as declared.
withPrintedPayments :: Maybe (Face.Face card) -> Map.Map SlotName.SlotName Natural.Type.Natural -> Cost.Type.Cost Keyword.Type.Keyword -> Cost.Type.Cost Keyword.Type.Keyword
withPrintedPayments face counts cost =
  let owed (name, optional) = List.genericReplicate (Map.findWithDefault 0 name counts) (OptionalCost.cost optional)
   in Foldable.foldl' Cost.plus cost (foldMap (Foldable.concatMap owed . printedOptionals) face)

-- clauseAppliesAt's pre-announcement twin: anything not answerable from the
-- candidate alone keeps its conservative "applies" default.
clauseAppliesForCandidate :: Maybe Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseAppliesForCandidate castFor paid clause = case Clause.condition clause of
  Nothing -> True
  Just condition
    | isCastAnnouncementCondition condition -> holdsForCandidate castFor paid condition
    | otherwise -> True

-- CR 702.33g: the target slot NAMES one clause reads, its payer, asker and
-- branch chooser included: Risk Factor's target opponent is named by its asker
-- alone, and dropping it left the "may" asked of nobody.
clauseTargetSlotNames :: Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set SlotName.SlotName
clauseTargetSlotNames = Map.keysSet . Slots.clauseSlots

-- One target slot's OWN read of a SIBLING slot: its pool's ZoneScope (Dwell on
-- the Past's "their graveyard"), its filter's bound slots (Fall of the Hammer),
-- and its CR 202.3 computed bound or count (Venerable Warsinger's X).
-- Resolve.targetSlotSlots narrowed to what this module can reach without
-- importing Resolve.hs, which would cycle.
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

-- The sibling slot ONE pool names. The wildcard is right only while
-- CardsInGraveyard and CardsInGraveyardAnd alone carry a ZoneScope.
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

-- Closed under targetSlotSiblingNames until it stops growing, a fixpoint over a
-- finite declared set, so it always terminates. Needed because a slot pulled in
-- by an applying clause may itself point at a slot no clause's effects mention.
closeTargetSlotNames :: Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Set.Set SlotName.SlotName -> Set.Set SlotName.SlotName
closeTargetSlotNames declared have =
  let siblings = Set.unions (Maybe.mapMaybe (fmap targetSlotSiblingNames . (\x -> Map.lookup x declared)) (Set.toList have))
      have' = Set.union have (Set.intersection siblings (Map.keysSet declared))
   in if have' == have then have else closeTargetSlotNames declared have'

-- CR 601.2c/700.2c narrowed by CR 702.33g/702.113b: a mode's declared target
-- slot is filled only if some clause that CURRENTLY applies reads it, or it is
-- a sibling one of those slots names (closeTargetSlotNames): Part the
-- Waterveil's awaken clause alone reads "land".
--
-- A slot read by NO clause and named by no sibling is read by a delayed ability
-- the mode arms, or by targeting alone (Oath of Druids' "target player",
-- Indicate's one instruction): it goes only where every clause arming one goes.
--
-- The modal's shared clauses read every mode's slots, so each mode's own
-- clauses are joined by them.
--
-- `applies` is clauseAppliesAt after the announcement, and
-- clauseAppliesForCandidate before it.
trimModeTargetSlotsBy :: (Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModeTargetSlotsBy applies shared mode =
  let clauses = Foldable.toList (Mode.clauses mode) <> shared
      applying = filter applies clauses
      -- CR 603.7a / 603.7c: a declared slot no clause reads is a delayed
      -- ability's (Hunter's Insight's "that creature"), filled when an applying
      -- clause arms one.
      arming = filter (Foldable.any isArm . Clause.effects) clauses
      isArm effect = case effect of
        Effect.ArmDelayedTrigger {} -> True
        _ -> False
      unread = Set.difference (Map.keysSet (Mode.targetSlots mode)) (Set.unions (fmap clauseTargetSlotNames clauses))
      direct = Set.unions (fmap clauseTargetSlotNames applying) <> (if Foldable.null arming || Foldable.any applies arming then unread else Set.empty)
      needed = closeTargetSlotNames (Mode.targetSlots mode) direct
   in mode {Mode.targetSlots = Map.restrictKeys (Mode.targetSlots mode) needed}

trimModalBy :: (Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModalBy applies modal = modal {Modal.Type.modes = fmap (trimModeTargetSlotsBy applies (Foldable.toList (Modal.Type.shared modal))) (Modal.Type.modes modal)}

-- CR 601.2c: trims against the live board.
trimModal :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModal pid sid gs = trimModalBy (clauseAppliesAt pid sid gs)

-- trimModalBy asked of one alternative-cost candidate rather than of a board:
-- CR 601.2b's modes are chosen before its cost is, and a mode illegal under the
-- printed cost (CR 700.2a) may be legal under an alternative one or vice versa
-- (Cyclonic Rift overloaded).
trimModalForCandidate :: Maybe Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
trimModalForCandidate castFor paid = trimModalBy (clauseAppliesForCandidate castFor paid)

-- CR 601.2a: the board as the move would leave the card `oid` that `pid`
-- proposes to cast, so a gate asked before the move judges the statics that
-- will reach the spell (textChangedSpell).
asOnStack :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
asOnStack pid oid gs =
  gs
    { GameState.objects = Map.adjust (\o -> o {Object.zone = Zone.Stack, Object.enteredUnder = Just pid}) oid (GameState.objects gs),
      GameState.outsideCopies = Set.delete oid (GameState.outsideCopies gs)
    }

-- CR 612.1: the face a spell's announcement reads, its spell text rewritten by
-- the text changes reaching `oid`: after CR 601.2a's move, or on asOnStack's
-- board before it, where a static text change reaches the spell (Swirl the
-- Mists).
textChangedSpell :: ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
textChangedSpell oid gs face = case Projection.textChangesAffecting oid gs of
  [] -> face
  changes -> face {Face.spell = Projection.rewriteModal changes (Face.spell face)}

-- CR 700.2 / 612.1: textChangedSpell's face, its instruction as what changes
-- how many modes `pid` may choose leaves it: the offer the spell is cast under
-- (stampAdditionalModes), then their player effects. Each speaks of a choice
-- its caster makes, so a spell whose modes another player chooses (CR 700.2e)
-- keeps its own
-- (docs/decisions/whether-far-out-changes-how-many-modes-an-opponent-chooses.md).
instructedSpell :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
instructedSpell pid oid gs printed =
  let face = textChangedSpell oid gs printed
      more = Maybe.fromMaybe 0 (Binding.amountOf Binding.additionalModes . Object.bindings =<< Game.lookupObject oid gs)
   in case Face.modeChooser face of
        PlayerRelation.You -> face {Face.spell = PlayerEffect.withModeEffects pid gs (Modal.changingSelection (Modal.withAdditional more) (Face.spell face))}
        _ -> face

-- CR 601.2b-i for a spell already on the stack. `oid` is the card before CR
-- 601.2a's move, named only to record the play. `sid` is the stack incarnation,
-- the object every step below announces for; `before` is the state to return
-- to.
--
-- `offerSpending` is CR 118.14's permission an offering effect states.
--
-- The rest are asked of the PRE-MOVE state by castSpellWith, the object they
-- were facts about no longer existing. What a cast spends of them must be spent
-- beside the CR 601.2i event below, after the last step that can reject.
--
-- `ownHeld` is the permission the card held. Its terms -- increase, keywords,
-- spending, what follows the spell -- are those of a cast made under it alone
-- (underHeldWay).
--
-- `spent` is the one-shot flash grants a cast for a candidate's keyword spends
-- (CR 611.2a), `preparedFor` CR 723.3c's prepared permanent, and `rowKeywords`
-- the keywords player effects give the spell cast for one (CR 611.2f).
--
-- `permissions` are the CR 601.3 permissions a cast for a candidate's keyword
-- can be made under (candidateWays); the one chosen spends its budget, and
-- `riders` is what it gives the spell (CR 611.3d).
--
-- `allowed` is candidateAllowed on the proposal board, asked once a
-- permission's alternative cost is laid over a candidate (underAlternative);
-- `admits` is wayAdmits there and `windowAt` aimedWindow.
castProposed :: ManaAbilityPerformer.ManaAbilityPerformer -> Bool -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> Maybe Zone.Zone -> Maybe ObjectId.ObjectId -> Set.Set Keyword.Type.Keyword -> [CandidateCost.CandidateCost] -> (CastAs.CastAs -> [ActivePlayerEffect.ActivePlayerEffect]) -> (CastAs.CastAs -> [Keyword.Type.Keyword]) -> (CastAs.CastAs -> Maybe [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]) -> (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> [ContinuousEffect.ContinuousEffect Card.Type.Card]) -> (CandidateCost.CandidateCost -> Bool) -> (Maybe Natural.Type.Natural -> CandidateCost.CandidateCost -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Bool) -> (CandidateCost.CandidateCost -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Bool -> Natural.Type.Natural -> Integer -> Bool) -> (CandidateCost.CandidateCost -> Maybe Condition.Type.Condition) -> Maybe ExilePlayPermission.ExilePlayPermission -> GameState.GameState -> Game.Type.Game ()
castProposed perform bare offerSpending pid oid sid printedFace castFrom preparedFor keywordsBefore candidateCosts spent rowKeywords permissions riders allowed admits refusedAt windowAt ownHeld before = do
  -- CR 118.14: until the announcement settles which permission the cast is made
  -- under (permissionUsed below), every question asks about SOME permission.
  let baseSpending = widerSpending offerSpending (maybe ManaSpending.AsProduced ExilePlayPermission.spending ownHeld)
      permitted = Foldable.foldr (widerSpending . PlayerEffect.permissionSpending) baseSpending (foldMap (Maybe.fromMaybe [] . permissions . CandidateCost.castAs) candidateCosts)
      -- CR 400.7h: the keywords the card's exile permission gives the spell,
      -- given only to a cast made under it.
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
  -- CR 700.2e: who chooses the modes, settled first (the caster where several
  -- players could) and bound on the spell, so every step below reads the face
  -- as that player's "that player" leaves it (chosenBy). Nobody to choose
  -- rejects the cast below.
  answeredChooser <- Players.chooseOne pid sid Nothing =<< State.gets (modeChoosers pid printedFace)
  moved <- State.get
  let modeChooser = Maybe.fromMaybe pid answeredChooser
      projectedSpell = Cost.asSpellProjected pid sid moved
      face = instructedSpell pid sid moved (Projection.faceAsCast projectedSpell (chosenBy modeChooser printedFace))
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
          Just cost <- [underAlternative projectedSpell allowed face alternative candidate]
          let under (_, offered@(owned, _)) = offered == term || (owned == own && Maybe.isNothing alternative)
          pure ((castAs, own), (fmap fst (filter under ways), candidate {CandidateCost.cost = cost}))
      -- CR 601.2f: the board an announcement is priced on, with the held
      -- permission's increase and keywords only where it is made under that
      -- permission
      -- (faithless-looting-under-mavinda-is-cast-for-its-flashback-cost-alone).
      unheldTerms = if Maybe.isNothing ownHeld then gs else stampCastCostChanges [] sid gs
      termsBoard (castAs, own) = proposedUnder (if own then held else []) pid sid castAs (if own then gs else unheldTerms)
      -- CR 609.4b: each with a North Star row's widening where it pays the
      -- mana cost, for the offers below; the payability check after the
      -- announcement asks the chosen one's.
      candidates = fmap (fmap (\(ways, candidate) -> (CandidateCost.reductions candidate, candidateNarrowing sid gs (commonRule ways) candidate, manaCostSpending pid sid (Just face) candidate gs permitted, CandidateCost.cost candidate))) offeredCosts
      -- CR 601.2h: the spend rule every way a candidate could be cast shares.
      commonRule ways = case ListUtils.nubOrd (fmap PlayerEffect.permissionSpendOnly ways) of
        [rule] -> rule
        _ -> Nothing
      decider = Decide.deciderFor pid gs
      -- CR 601.2a: the spell's keywords as it stands on the stack, which every
      -- announcement below reads but the optional costs' (optionalUnder).
      keywords = Map.keysSet (Cost.spellKeywords pid sid gs)
      modal = Face.spell face
      requirements = Target.requirementsOf (Card.enchantSlotMap face) modal
      -- `gs`'s reads, shared by everything below that asks them.
      here@(MkPricedBoard (MkProposalReads _ hereSpell _) _ _ pools) = pricedBoard pid sid gs
      fillable printed = Target.fillableModesGiven StackObjectKind.Spell Nothing requirements pools (Just pid) (Map.union (Binding.fromAnnounced printed) (unpaidPrinted face)) sid (Card.enchantSlotMap face)
      -- CR 700.2a asked one step before CR 601.2b's cost is announced, so
      -- UNIONED OVER EVERY CANDIDATE's own trimmed reading
      -- (trimModalForCandidate, CR 702.33g/702.113b): a mode unfillable as
      -- printed is still choosable while an overload candidate is on offer
      -- (Cyclonic Rift over a lone hexproof creature, CR 702.96b). A player who
      -- then picks a cost whose reading finds no legal target has the cast
      -- taken back by CR 601.2e.
      targeted =
        Set.unions
          ( do
              candidate <- candidateCosts
              paid <- Cost.gateDeclarations keywords
              printed <- printedDeclarations (Just face)
              pure (fillable printed (trimModalForCandidate (CandidateCost.keyword candidate) paid modal))
          )
      -- CR 700.2a / 601.2b / 601.2c: less, where the X decides what a mode can
      -- target (aimReadsX), each mode whose targets are legal only at an X no
      -- candidate pays, since choosing it could only be taken back. Asked only
      -- where the modes are a choice:
      -- clan-defiance-is-not-offered-a-mode-with-no-legal-target-free-under-omniscience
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
      payableAimingUnder mode candidate (way, (extra, less, wayGives, alternative)) = case underAlternative projectedSpell allowed face alternative candidate of
        Nothing -> False
        Just cost ->
          let own = underHeldWay (CandidateCost.castAs candidate) way
              board = termsBoard (CandidateCost.castAs candidate, own)
              payable paid _ boardReads = payableCost (xsAiming (Set.singleton mode) [way] candidate paid) Nothing (windowAt candidate) (CandidateCost.reductions candidate <> less) (manaCostSpending pid sid (Just face) candidate {CandidateCost.cost = cost} gs (widerSpending (spendingUnder own) wayGives)) (candidateNarrowing sid gs (PlayerEffect.permissionSpendOnly way) candidate) boardReads pid sid
           in payableDeclaring (const True) payable (proposalReads pid sid board) pid sid board (withPermissionCosts extra cost)
      announcingBoard candidate = proposedUnder held pid sid (CandidateCost.castAs candidate) gs
      -- CR 601.2b / 601.2c / 601.2e: the X's `candidate` is priced at, less
      -- each at which one of `aimed` would have no legal target under the
      -- optional costs `paid` (fillingXs), and each none of `ways` admits
      -- (admittedXs; *-under-glarb-is-not-offered-a-*). For the cost paid
      -- (payableUnder), `ways` is a regression fence.
      xsAiming aimed ways candidate paid cost =
        let board = Cost.stampPaidCosts paid sid (announcingBoard candidate)
            fillsAt x =
              let (seed, seeded) = seededX (Just x) sid board
               in Set.isSubsetOf aimed (candidateModes seed (CandidateCost.keyword candidate) (Projection.project sid seeded) pid sid face seeded)
         in admittedXs (admits . Just) (fillingXs fillsAt pid sid board face candidate cost) ways pid sid board candidate {CandidateCost.cost = cost}
      offers extra = not (bare && addsMana extra)
      -- CR 601.2e / 601.6: back to the moment before the casting was proposed,
      -- which is before CR 601.2a's move.
      reject :: Game.Type.Game ()
      reject = State.modify' (\gs2 -> Game.keepingDraws gs2 before) >> Game.noteUndoing pid Undoing.IllegalProposal
  -- CR 702.42a: entwine, asked BEFORE the mode choice CR 601.2b lists first,
  -- because that rule states the widened selection and the extra payment as ONE
  -- decision. Unasked only where there is no option to offer (entwineOffer).
  --
  -- A withdrawal (CR 734.1) asks nothing further and rewinds the cast below.
  entwineAnswer <- traverse (\extra -> (,) extra <$> Game.choose (Prompt.ChooseEntwine decider pid sid extra)) (Monad.mfilter offers (Foldable.asum (fmap (\own -> entwineOffer pid sid (fmap snd (filter ((== own) . snd . fst) candidates)) (if own || Maybe.isNothing ownHeld then here else pricedBoard pid sid unheldTerms)) [True, False])))
  let entwined = case entwineAnswer of
        Just (extra, EntwineDecision.Entwines) -> Just extra
        _ -> Nothing
      entwineWithdrawn = fmap snd entwineAnswer == Just EntwineDecision.Withdraws
  -- CR 702.42a's "all modes" overrides CR 700.2d's repeat exception along with
  -- the count: it names each printed mode once.
  let instructed = case entwined of
        Just _ -> ModeSelection.ChooseExactly (Modal.modeCount modal)
        -- CR 702.120a: a `bare` cast chooses no mode escalate would charge for.
        Nothing
          | Foldable.all offers (Keyword.escalateCosts keywords) -> Modal.Type.selection modal
          | otherwise -> Modal.fewest (Modal.Type.selection modal)
      -- CR 118.8a: the additional costs the modes bring, entwine's included.
      withModes modes candidate = Foldable.foldl' Cost.plus candidate (modeAdditions modes)
      modeAdditions modes = Maybe.catMaybes [entwined, escalateTotal (Keyword.escalateCosts keywords) (Natural.length modes), modeCostTotal (Face.modeCosts face) modes]
      -- CR 601.4: a candidate is offered only if the chosen modes satisfy the
      -- instruction its announcement settles an unsettled one to
      -- (Modal.settle), so Widow's Bite naming both modes without teamwork, or
      -- one with it, has no candidate and rewinds below.
      --
      -- CR 601.2b: "if this spell's additional cost was paid" is read off the
      -- records the candidate's payment WILL bind (Cost.announcedRecords), CR
      -- 601.2h's payment being later than the modes it decides. Presence alone,
      -- all Quantity.WasBound asks, so the amount is a stand-in
      -- (pyrrhic-strike-chooses-both-modes-when-its-blight-was-paid).
      --
      -- "Choose X" reads the X these modes will announce (Modal.announcedXs)
      -- where the cast has one (hasX), and 0 where it has none (CR 107.3b):
      -- data/scenarios/doomsday-confluence-cast-free-has-x-0-and-chooses-no-mode.json
      --
      -- `cost` is the candidate's with a permission's alternative laid over it
      -- (underAlternative), so each way is judged apart:
      -- data/scenarios/doomsday-confluence-from-bolas-s-citadel-has-x-0-and-chooses-no-mode.json
      settledAs paid laden modes candidate cost =
        let proposed = Cost.stampPaidCosts paid sid (proposedUnder held pid sid (CandidateCost.castAs candidate) gs)
            sourced = Projection.sourceContext proposed (Just pid) sid
            contextAt x = sourced {Filter.boundAmounts = Map.unions [foldMap (Map.singleton Binding.variableX . toInteger) x, Filter.boundAmounts sourced, Map.fromSet (const 0) (Cost.announcedRecords cost)]}
            modesXs = maybe [Nothing] (fmap Just) (Monad.guard (hasX sid proposed (laden cost)) *> Modal.announcedXs instructed modes)
            admitsAt x =
              let context = contextAt x
                  counting = Just . Integer.toNaturalSaturating . Maybe.fromMaybe 0 . Quantity.evaluate (Projection.fullView proposed) context proposed sid
               in Modal.selectionSatisfiedBy legal (Modal.settle (Condition.holds (Projection.fullView proposed) context proposed sid) counting instructed) modes
         in Foldable.any admitsAt modesXs
      -- Is `candidate`, `laden` with its additional costs, payable under this
      -- way for `modes`, with `paid` declared, on the boards `pricing` gives?
      payableAs pricing paid laden modes candidate (way, (extra, less, wayGives, alternative)) =
        let own = underHeldWay (CandidateCost.castAs candidate) way
         in case underAlternative projectedSpell allowed face alternative candidate of
              Nothing -> False
              Just cost ->
                allowsPaid (optionalUnder (CandidateCost.castAs candidate, own)) paid && settledAs paid laden modes candidate cost && payableAmong (xsAiming (Set.fromList (Foldable.toList modes)) [way] candidate paid) (pricing (CandidateCost.castAs candidate, own)) (Just modes) (windowAt candidate) (CandidateCost.reductions candidate <> less) (manaCostSpending pid sid (Just face) candidate {CandidateCost.cost = cost} gs (widerSpending (spendingUnder own) wayGives)) (candidateNarrowing sid gs (PlayerEffect.permissionSpendOnly way) candidate) pid sid (withPermissionCosts extra (laden cost))
      -- CR 702.103b: the optional costs each candidate's own spell has, read
      -- off the board it is priced on: a bestowed Boon Satyr has the conspire
      -- Raiding Schemes gives and not the offspring Zinnia, Valley's Voice does
      -- (boon-satyr-bestowed-under-*).
      optionalUnder key = Maybe.fromMaybe (optionalAsked key) (Map.lookup key optionalBoards)
      optionalBoards = Map.fromList (fmap (\key -> (key, optionalAsked key)) (ListUtils.nubOrd (fmap fst offeredCosts)))
      optionalAsked key = let board = termsBoard key in optionalQuestions (Cost.spellKeywords pid sid board) pid sid board
      questions = mergedQuestions (fmap (optionalUnder . fst) offeredCosts)
      -- CR 601.2: can the spell be cast for `modes` with exactly `paid` declared,
      -- every slot fillable and no mana ability activated (CR 118.3c)?
      completes modes paid =
        let laden = withOptionalPayments pid gs (Just face) paid . withModes modes
            fills candidate = let board = Cost.stampPaidCosts paid sid (announcingBoard candidate) in Set.isSubsetOf (Set.fromList (Foldable.toList modes)) (candidateModes Map.empty (CandidateCost.keyword candidate) (Projection.project sid board) pid sid face board)
         in Foldable.any (\candidate -> fills candidate && Foldable.any (payableAs (unaided pid . pricedBoard pid sid . Cost.stampPaidCosts paid sid . termsBoard) paid laden modes candidate) (wayCosts (permissions (CandidateCost.castAs candidate)))) candidateCosts
      -- The same with any of the costs still to be asked about declared too.
      reaches modes later paid = case later of
        [] -> completes modes paid
        question : rest -> reaches modes rest paid || reaches modes rest (declareOptional question paid)
      -- CR 601.2b / 601.4: a `bare` cast chooses as many modes as it can be
      -- completed with, where that is one number
      -- (wild-evocation-casts-widow-s-bite-*,
      -- wild-evocation-casts-doomsday-confluence-*).
      completable = if bare then filter (\modes -> reaches modes questions Map.empty) (Modal.selections legal instructed) else []
      selection = Modal.narrowedTo completable instructed
  -- CR 601.2b: modes are chosen BEFORE X and targets. Unprompted exactly when
  -- every legal mode must be taken (Modal.forcedSelection), which an entwined
  -- cast always is.
  --
  -- Sorted, so the stored selection is in printed order (CR 608.2c) with a
  -- repeated mode's instances adjacent (CR 700.2d).
  chosenModes <- case Modal.forcedSelection legal selection of
    _ | entwineWithdrawn -> pure Seq.empty
    Just forced -> pure forced
    -- CR 700.2a: "choose one at random", the modes an earlier cast of this card
    -- drew standing (Bookkeeping.drawnModes) while they can be chosen.
    Nothing
      | Modal.drawsModes selection -> do
          let drawable = Modal.selections legal selection
          drawn <- State.gets (Map.lookup oid . Bookkeeping.drawnModes . GameState.bookkeeping)
          Maybe.fromMaybe Seq.empty <$> maybe (Game.drawModes decider pid sid drawable) (pure . Just) (Monad.mfilter (\modes -> Foldable.elem modes drawable) drawn)
    -- CR 700.2e: asked of the chooser, who need not be the caster.
    Nothing -> fmap Seq.sort (Game.choose (Prompt.ChooseModes (Decide.deciderFor modeChooser gs) modeChooser sid legal selection))
  -- Reject-not-repair: an answer that does not satisfy the printed instruction
  -- rewinds the whole cast, guarding every step below.
  if entwineWithdrawn || Maybe.isNothing answeredChooser || not (Modal.selectionSatisfiedBy legal selection chosenModes)
    then reject
    else do
      -- CR 700.17: the chooser faced a dilemma.
      Monad.when (Modal.facesDilemma chosenModes modal) $
        State.modify' (Event.recordEvent (GameEvent.Instructed (Instructed.MkInstructed InstructedAct.FaceDilemma (Just modeChooser) sid)))
      -- CR 700.2a: drawn at random, whether or not one selection alone was
      -- legal. The event is rewound as the dilemma's is; the draw is not.
      Monad.when (Modal.drawsModes selection) $ do
        State.modify' (Event.recordAct PlayerAction.ChooseModeAtRandom modeChooser)
        State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.drawnModes = Map.insert oid chosenModes (Bookkeeping.drawnModes (GameState.bookkeeping g))}})
      -- CR 601.2b: the cost to be paid is announced after the modes and before
      -- X and targets. Only PAYABLE candidates are offered (CR 118.9b).
      -- Reject-not-repair: an answer outside the offered set rewinds the cast.
      --
      -- CR 601.2f: an announced entwine -- and the kicker announced below it --
      -- is added to every candidate BEFORE the payability filter, so the routes
      -- offered are the ones that can actually pay it (CR 118.9d).
      --
      -- CR 702.120a / 700.2h: escalate and the printed mode costs are levied
      -- HERE, after the mode choice they depend on and before CR 601.2f's total
      -- (withModes). No prompt: the rule says "you pay", not "you may pay".
      --
      -- Nothing but a `bare` cast narrows the mode prompt by what the extra
      -- cost is affordable at: a player may choose both modes, find the total
      -- unpayable and have the cast rewound (CR 601.2h, CR 734.1).
      let -- Each beside the X's its offers may be priced at (aimedHere).
          keyedCandidates = zipWith (\(_, (ways, candidate)) (key, priced) -> (key, (aimedHere ways candidate, fmap (withModes chosenModes) priced))) offeredCosts candidates
          -- Each candidate at the X's leaving every chosen mode a legal target,
          -- so neither a cost nor an additional cost payable only at another is
          -- offered:
          -- clan-defiance-s-chosen-mode-leaves-out-its-free-cost-under-omniscience
          -- illuminate-is-not-offered-its-kicker-where-only-x-0-pays-it-and-has-no-legal-target
          -- For a printed optional cost's offer and splice's, a regression
          -- fence.
          aimedHere = xsAiming (Set.fromList (Foldable.toList chosenModes))
          -- CR 601.2b: a `bare` cast that can be completed for these modes is
          -- asked what leaves it so, and any other is asked about no added mana
          -- (wild-evocation-casts-into-the-flood-maw-*,
          -- wild-evocation-casts-rushing-river-*,
          -- wild-evocation-casts-johann-s-stopgap-*).
          (reaching, asked)
            | Foldable.elem chosenModes completable = (Just (reaches chosenModes), questions)
            | otherwise = (Nothing, filter (offers . questionCost) questions)
      -- CR 702.33a: kicker, asked HERE, after the modes and before the cost,
      -- the variable and the targets (CR 601.2b). Squad and offspring ride the
      -- same question (CR 702.157a, CR 702.175a).
      --
      -- Offered against the ENTWINED and ESCALATED candidates, so a player
      -- already owing one additional cost is asked about this one only if they
      -- are payable together (CR 601.2f's one total).
      --
      -- A withdrawal (CR 734.1) asks nothing further and rewinds the cast
      -- below.
      let splices = filter (offers . snd) (spliceable pid sid pools)
          -- The cards whose targets could lower the total another cost is paid in.
          lowering = loweringSplices hereSpell pid sid gs splices
      announcedOptional <- announceOptionalCosts termsBoard (allowsPaid . optionalUnder) (List.subsequences lowering) chosenModes pid sid keyedCandidates reaching asked gs
      let paid = Maybe.fromMaybe Map.empty announcedOptional
          -- The board each candidate's key and the declarations make, priced
          -- once for the buyback, splice and cost offers below.
          pricedFor key = pricedBoard pid sid (Cost.stampPaidCosts paid sid (termsBoard key))
          pricedBoards = Map.fromList (fmap (\key -> (key, pricedFor key)) (ListUtils.nubOrd (fmap fst offeredCosts)))
          pricedUnder key = Maybe.fromMaybe (pricedFor key) (Map.lookup key pricedBoards)
          kickerWithdrawn = Maybe.isNothing announcedOptional
          payingCandidates = filter (\(key, _) -> allowsPaid (optionalUnder key) paid) keyedCandidates
          withAnnounced printed = withPrintedPayments (Just face) printed . withOptionalPayments pid gs (Just face) paid
          -- The board those make once printed optional costs are declared too,
          -- which a target slot's filter may read.
          printedUnder printed key
            | Foldable.all (== 0) printed = pricedUnder key
            | otherwise = pricedBoard pid sid (bindAnnounced printed sid (Cost.stampPaidCosts paid sid (termsBoard key)))
          -- Payable with this much declared, or with more of what a target
          -- slot's filter reads, still to be asked about, where each chosen
          -- mode then has its targets (CR 601.2c):
          -- cr-601-2f-under-hinata-cleaver-blow-is-offered-at-the-tax-on-the-target-its-payment-allows
          printedAffordable sofar =
            Foldable.any (printedPayable . Map.union (printedCounts sofar)) (filter (Map.disjoint (printedCounts sofar)) (printedDeclarations (Just face)))
          printedPayable printed =
            Foldable.any (\(key, (among, (reduced, narrowing, spending, candidate))) -> Set.isSubsetOf (Set.fromList (Foldable.toList chosenModes)) (fillable printed (trimModalForCandidate (CastAs.keyword (fst key)) paid modal)) && payableAmong (among paid) (printedUnder printed key) (Just chosenModes) Nothing reduced spending narrowing pid sid (withAnnounced printed candidate)) payingCandidates
          -- Asked only where some candidate pays it beside what is already
          -- announced; one asked nothing holds its place at 0.
          askPrinted announced (index, optional) = case announced of
            Nothing -> pure Nothing
            Just sofar
              | offers (OptionalCost.cost optional) && printedAffordable (sofar <> [(optional, 1)]) -> do
                  decision <- Game.choose (Prompt.ChooseKicker decider pid sid (OptionalCostSource.Printed index) Nothing (OptionalCost.limit optional))
                  pure $ case decision of
                    KickerDecision.Pays times -> Just (sofar <> [(optional, times)])
                    KickerDecision.Withdraws -> Nothing
              | otherwise -> pure (Just (sofar <> [(optional, 0)]))
      -- CR 118.8b / 601.2b: an optional additional cost the face prints (Taste
      -- of Paradise), asked after the keywords', in printed order. It is no
      -- kicker cost, so it must stamp nothing CR 702.33d reads: each count is
      -- bound under Binding.optionalCostPaid once the cost is chosen
      -- (paidOptional).
      printedAnswer <- if kickerWithdrawn then pure Nothing else Foldable.foldlM askPrinted (Just []) (zip [0 ..] (CastingCosts.optionalCosts (Face.castingCosts face)))
      let printedPaid = Maybe.fromMaybe [] printedAnswer
          -- CR 118.8b: how many times each printed optional cost is paid.
          printedTimes = printedCounts printedPaid
          settledBoards = Map.mapWithKey (\key _ -> printedUnder printedTimes key) pricedBoards
          settledUnder key = Maybe.fromMaybe (printedUnder printedTimes key) (Map.lookup key settledBoards)
          printedWithdrawn = Maybe.isNothing printedAnswer
      -- CR 702.33d: the DECLARATION is what designates a spell kicked, so the
      -- stamp lands here and not at CR 601.2h's payment.
      Monad.unless (Map.null paid) (State.modify' (Cost.stampPaidCosts paid sid))
      -- The printed ones too, for the cost's gates below to aim by.
      Monad.unless (Map.null printedTimes) (State.modify' (bindAnnounced printedTimes sid))
      -- CR 702.27a: buyback, asked after the kicker and before the cost, the
      -- variable and the targets (CR 601.2b), against the candidates the
      -- announcements above have already loaded (CR 601.2f's one total).
      --
      -- CR 601.2f: a change to buyback costs (Memory Crystal) applies to this
      -- cost alone, before it joins the total, so it reaches neither the
      -- spell's own mana cost nor a buyback cost paid in something else, as the
      -- Crystal's rulings say.
      let buybackOffer = fmap (\extra -> extra {Cost.Type.mana = fmap (CostAdjustments.Engine.applyAdjustments (PlayerEffect.keywordCostAdjustments KeywordFamily.Buyback pid sid gs)) (Cost.Type.mana extra)}) (Keyword.buybackCost keywords)
          buybackAffordable extra =
            Foldable.any (\(key, (among, (reduced, narrowing, spending, candidate))) -> payableAmong (among paid) (settledUnder key) (Just chosenModes) Nothing reduced spending narrowing pid sid (Cost.plus (withAnnounced printedTimes candidate) extra)) payingCandidates
      -- A withdrawal (CR 734.1) asks nothing further and rewinds the cast below.
      buybackAnswer <- traverse (\extra -> (,) extra <$> Game.choose (Prompt.ChooseBuyback decider pid sid extra)) (Monad.mfilter (\extra -> not (kickerWithdrawn || printedWithdrawn) && offers extra && buybackAffordable extra) buybackOffer)
      let boughtBack = case buybackAnswer of
            Just (extra, BuybackDecision.BuysBack) -> Just extra
            _ -> Nothing
          buybackWithdrawn = fmap snd buybackAnswer == Just BuybackDecision.Withdraws
          withdrawn = kickerWithdrawn || printedWithdrawn || buybackWithdrawn
      -- CR 702.27a's second static ability reads the DECLARATION, so the stamp
      -- lands here and not at CR 601.2h's payment.
      Monad.when (Maybe.isJust boughtBack) (State.modify' (stampBoughtBack sid))
      -- CR 702.47a / 601.2b: splice, asked after buyback and before the cost,
      -- of every card in hand that can splice onto this spell, whose text can
      -- have its targets chosen (CR 702.47b) and whose cost is payable beside
      -- what is already announced.
      --
      -- Payable alone or beside others offered with it: where a cost change
      -- reads the targets (CR 601.2f), a second card's targets may earn what
      -- this one lacks:
      -- cr-601-2f-under-hinata-evermind-is-offered-for-the-target-torrent-of-stone-adds
      let withBoughtBack candidate = maybe candidate (Cost.plus candidate) boughtBack
          spliceAffordable cards =
            Foldable.any (\(key, (among, (reduced, narrowing, spending, candidate))) -> payableAmong (among paid) (splicedUnder (fmap fst cards) sid (settledUnder key)) (Just chosenModes) Nothing reduced spending narrowing pid sid (Foldable.foldl' Cost.plus (withBoughtBack (withAnnounced printedTimes candidate)) (fmap snd cards))) payingCandidates
          spliceOffers = filter (\offer -> Foldable.any (spliceAffordable . (offer :)) (List.subsequences (filter ((/= fst offer) . fst) lowering))) splices
      spliced <- if Foldable.null spliceOffers || withdrawn then pure [] else Game.choose (Prompt.ChooseSplice decider pid sid spliceOffers)
      -- CR 702.47b: an answer naming a card twice, or one not offered, rejects
      -- the cast below rather than being repaired.
      let spliceCosts = Maybe.mapMaybe (\y -> lookup y spliceOffers) spliced
          spliceValid = Set.size (Set.fromList spliced) == Foldable.length spliced && Foldable.length spliceCosts == Foldable.length spliced
      -- A cost paid past the limit it states rejects the cast below rather than
      -- being clamped. A keyword's limit (CR 702.33a, 702.175a) is
      -- allowsPaid's: past it no candidate is payable.
      let overPrintedLimit = Foldable.any (\(optional, times) -> maybe False (times >) (OptionalCost.limit optional)) printedPaid
          withKicker = withAnnounced printedTimes
          withBuyback candidate = maybe candidate (Cost.plus candidate) boughtBack
          withSplice candidate = Foldable.foldl' Cost.plus candidate spliceCosts
          -- The additional costs are folded into each candidate's COST and
          -- never into its keyword: a kicked flashback cast is still the
          -- flashback cost being paid (CR 118.9d).
          --
          -- CR 702.103d: each candidate is priced against the board its own
          -- choice produces, so CR 601.2f's adjustments read the Aura a bestow
          -- announcement would make of the spell (Thalia).
          --
          -- CR 118.8 / 601.2f: payable with the costs and the reduction of SOME
          -- permission the cast could be made under (Demonic Embrace's 3 life).
          -- Which one is asked below, and payableCost then re-asks the cost
          -- with that permission's own reduction.
          --
          -- CR 118.9d: a permission's alternative cost (underAlternative) is
          -- laid over the candidate BEFORE the additional costs are folded in,
          -- so a kicker is still paid on top of "without paying its mana cost".
          -- So each folded candidate is kept beside the one it came from.
          folded cost = withSplice (withBuyback (withKicker (withModes chosenModes cost)))
          -- CR 702.152b: a grant only some X brings (Cost.keywordXs) is an
          -- instance too, in Projection.keywordInstances' order, and
          -- `aimedHere` holds each to the X's it has:
          -- cr-702-152b-an-endless-one-blitzed-at-x-4-for-henzie-s-instance-stays-once-henzie-dies
          instancedCosts = Foldable.concatMap eachInstance candidateCosts
          eachInstance candidate =
            let board = announcingBoard candidate
                each = Set.toAscList . Set.fromList $ Foldable.concatMap (\at -> candidatePerInstance sid at candidate) (board : fmap (\x -> Cost.withSpellX x sid board) (Cost.keywordXs pid sid board))
             in case filter (Maybe.isJust . CandidateCost.instanced) each of
                  [] -> each
                  named -> named
          withFolded = fmap (\candidate -> (candidate {CandidateCost.cost = folded (CandidateCost.cost candidate)}, candidate)) instancedCosts
          payableUnder = payableAs (splicedUnder spliced sid . settledUnder) paid folded chosenModes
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
          -- CR 702.47a's reveal and CR 702.47c's gained text, only once the
          -- answer is known to be legal.
          Foldable.for_ spliced (Event.reveal RevealCause.Ordinary pid)
          Monad.unless (Foldable.null spliced) (State.modify' (stampSpliced spliced sid))
          -- WHICH of CR 601.2b's candidates the player chose, never matched by
          -- cost alone: Henzie "Toolbox" Torre's blitz at the spell's own mana
          -- cost equals the printed cost and is a different announcement (CR
          -- 702.152a; Parun.CastSpec's "Henzie" group).
          chosenCandidate <- case payableCandidates of
            [only] -> pure only
            _ -> Game.choose (Prompt.ChooseCost decider pid sid payableCandidates Seq.empty CostStep.Announcement)
          if Foldable.notElem chosenCandidate payableCandidates
            then reject
            else do
              let unfolded = Maybe.fromMaybe chosenCandidate (lookup chosenCandidate withFolded)
                  castAs = CandidateCost.castAs chosenCandidate
                  castFor = CastAs.keyword castAs
                  -- CR 601.3 / 702.138a: Nothing where the card's OWN zone
                  -- permission offered the candidate (escape, flashback): no
                  -- player permission's budget is spent and no rider given.
                  ways = permissions castAs
                  -- CR 601.2f's reductions THIS candidate brought (CR 702.119a).
                  candidateReductions = CandidateCost.reductions chosenCandidate
              -- CR 601.3: otherwise, which of the permissions admitting the
              -- cast it is made under. CR 400.7: a permission the card carries
              -- for itself (ownGraveyardWays) is named by the spell the card
              -- has become. CR 118.9a: only the ways whose alternative cost, if
              -- any, this candidate can take, that leave the chosen modes legal
              -- (settledAs), that admit the spell it makes (wayAdmits), and
              -- under which the announced cost is payable (payableUnder):
              -- a-kicked-burst-lightning-elite-spellbinder-exiled-is-cast-under-yawgmoths-testament-unasked
              let usable costed@(way, _) = payableUnder unfolded costed && maybe False (\cost -> admits Nothing unfolded {CandidateCost.cost = cost} way) (underAlternative projectedSpell allowed face (PlayerEffect.permissionAlternative way) unfolded)
                  costedWays = if Foldable.all Foldable.null ways then [] else wayCosts ways
                  asSpell way@(src, grant) = if src == oid then (sid, grant) else way
              permissionUsed <- choosePlayPermission pid sid (fmap (fmap asSpell . fst) (filter usable costedWays))
              let ridersUsed = riders permissionUsed
                  -- CR 601.3: whether that is the card's held permission.
                  usedHeld = underHeldWay castAs permissionUsed
                  -- CR 118.9 / 601.2b: which printed alternative cost was paid.
                  -- No permission's alternative is laid over such a candidate
                  -- (underAlternative, CR 118.9a).
                  paidAlternative = foldMap (Map.singleton Binding.printedAlternativeCost . Binding.toAmount) (CandidateCost.printedAlternative chosenCandidate)
                  paidOptional = Binding.fromAnnounced printedTimes
                  -- CR 607.2i: which option of each printed cost choice was
                  -- announced.
                  paidChoices = Map.fromList (zipWith (\index option -> (Binding.additionalCostChosen index, Binding.toAmount option)) [0 ..] (CandidateCost.printedChoices chosenCandidate))
                  -- CR 118.9: the permission's alternative cost, laid over the
                  -- candidate before its additional costs; `usable` leaves no
                  -- way it refuses, so the fallback is never taken.
                  chosenCost = maybe (CandidateCost.cost chosenCandidate) folded (underAlternative projectedSpell allowed face (PlayerEffect.permissionAlternative permissionUsed) unfolded)
                  -- CR 118.8 / 601.2f.
                  unannouncedCost = withPermissionCosts (PlayerEffect.permissionCosts permissionUsed) chosenCost
                  chosenReductions = candidateReductions <> PlayerEffect.permissionReductions permissionUsed
                  -- CR 118.14: "to cast spells that way", this permission's alone.
                  waySpending = widerSpending (spendingUnder usedHeld) (PlayerEffect.permissionSpending permissionUsed)
                  -- CR 601.2h: the chosen alternative cost's spend rule, and
                  -- CR 601.2f's total with its {X}, additional costs included.
                  chosenNarrowing = Cost.announcing unannouncedCost (candidateNarrowing sid gs (PlayerEffect.permissionSpendOnly permissionUsed) chosenCandidate)
              -- CR 611.2a / 609.4b: whether this is North Star's "one spell",
              -- asked where a row would widen the mana cost the cast pays: the
              -- caster's choice, since a row kept serves a later spell. Of two
              -- such rows the first is used, the two being alike.
              manaCostUsed <- case manaCostPaid projectedSpell face unfolded {CandidateCost.cost = chosenCost} of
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
              -- candidate, so the spell becomes an Aura with enchant creature
              -- BEFORE CR 601.2c's targets below, which that rule demands.
              Monad.when (castBestowed castFor) (State.modify' (Game.stampBestowed sid))
              -- CR 702.140a, CR 719.3b: likewise BEFORE CR 601.2c's targets and
              -- CR 601.2f's pricing below, which read the spell as the stamp
              -- leaves it.
              Monad.when (castMutating castFor) (State.modify' (stampMutating sid))
              Monad.when (CastAs.prototyped castAs) (State.modify' (Projection.stampPrototyped sid))
              -- CR 601.2b: which keyword's candidate this is, for CR 702.74a's
              -- "if its evoke cost was paid" and CR 702.138b's "escaped".
              -- An evoke is recorded as printed (Keyword.paidAsPrinted).
              State.modify' (\g -> stampCastUsing (fmap (\keyword -> Projection.paidWording (CandidateCost.instanced chosenCandidate) keyword sid g) castFor) sid g)
              State.modify' (stampCastInstance (CandidateCost.instanced chosenCandidate) sid)
              -- CR 400.7g: and, where that keyword was GRANTED rather than
              -- printed, the spell keeps the ability itself. Stamped HERE and
              -- not beside armLeavingStack's replacement below, because CR
              -- 601.2h's payment reads it (Altar of the Lost).
              --
              -- CR 611.2f / 601.2a: so do the keywords player effects give it
              -- as it is cast; the payment below reads convoke off it, and CR
              -- 601.2i's event cascade.
              gsChosen <- State.get
              -- CR 400.7h / 613.1f: and so do the keywords the card's own exile
              -- permission gives the spell, where the cast is made under it.
              State.modify' (stampCastGrants (castGrantsOf (if usedHeld then held else []) castFor sid (rowKeywords castAs) gsChosen) sid)
              Monad.unless usedHeld (State.modify' (stampCastCostChanges [] sid))
              -- CR 400.7h: and the rest of the effect that allowed the cast now
              -- names the spell rather than the card:
              -- memnite-exiled-by-fires-of-mount-doom-is-cast-under-yawgmoths-testament
              Monad.when usedHeld (State.modify' (followIntoSpell ownHeld oid sid))
              -- CR 601.2b / 719.3b: read once the prototype stamp above has
              -- fixed them, and before CR 601.2g's mana abilities and CR
              -- 601.2h's costs (SpellWasCast.announcedColors).
              announcedColors <- State.gets (PC.colors . Projection.project sid)
              -- CR 601.2b: a count the cost announces beside X (March of
              -- Wretched Sorrow) is named here, ahead of X, and bound on the
              -- spell under its own slot, so CR 601.2f's "for each card exiled
              -- this way" and every gate below read it. The prompt's bound is
              -- advisory: a count the components cannot pay reverses the cast
              -- at the gate below rather than being clamped. A withdrawal (CR
              -- 734.1) asks nothing further and rewinds the cast there too.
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
              -- Re-read, because `gs` above predates the stamp and both CR
              -- 601.2c and CR 601.2f must be judged on the spell as the stamp
              -- left it (CR 702.103d, 118.9d). Every read below this line takes
              -- this board and not `gs`.
              bestowedGs <- State.get
              let -- CR 702.33g/702.113b: the face CR 601.2c reads its slots off
                  -- (trimModeTargetSlotsBy).
                  faceForTargets = face {Face.spell = trimModal pid sid bestowedGs (Face.spell face)}
                  -- CR 702.96b: an overloaded spell announces no targets, read
                  -- off the keyword cast for rather than off the face, which
                  -- prints the word "target" either way.
                  -- Parun.Engine.Resolve.Slots.targetSlotsOf drops the same
                  -- slots at CR 608.2b.
                  slots =
                    if Keyword.castOverloaded castFor
                      then Map.empty
                      else
                        -- CR 702.47d: the spliced text's targets too.
                        Target.slotsToAnnounce pid sid bestowedGs $
                          Map.union
                            (Card.modesTargetSlotsGiven (Projection.enchantOf sid bestowedGs) (maybe False Object.mutating (Game.lookupObject sid bestowedGs)) chosenModes faceForTargets)
                            splicedHere
                  splicedHere = splicedSlots sid bestowedGs
                  -- CR 115.1: with the spliced text's (CR 702.47c).
                  aimRequirements = requirements <> Map.elems splicedHere
                  -- CR 101.1: the ceiling this card's own words put on X. Read
                  -- HERE and once (CR 601.2b), so a creature that leaves in
                  -- response cannot shrink it. Off the FACE being cast less a
                  -- layer-6 wipe (CR 113.6e, Cost.maximumX).
                  mCeiling = Cost.maximumX pid sid face bestowedGs
              -- CR 601.2b's announcement is any Natural, but the player making
              -- it is told what the board can pay on the CHOSEN cost, and
              -- narrowed to what the card permits. An unaffordable announcement
              -- still reverses the whole cast. Its least value is CR 101.1's
              -- printed floor (leastX).
              --
              -- CR 601.2b: the player the spell chooses as it is announced
              -- (Face.chosenPlayer) comes before X, Activate's position for
              -- Bargaining Table's ruling
              -- (docs/decisions/which-opponents-graveyard-spoils-of-wars-x-counts.md);
              -- nobody to choose rejects the cast below, a regression fence.
              -- Then CR 107.3c: an X the face's text defines is read here and
              -- once, and is the announcement, as is an X the chosen cost says
              -- (Cost.variableIs;
              -- bringer-of-green-zeniths-twilight-cast-for-wubrg-*). Nor is
              -- "Choose X" asked (Doomsday Confluence): the number of modes
              -- chosen is the only X there is, unless an effect lets its caster
              -- choose some other number of them (Modal.announcedXs).
              announcedPlayer <- traverse (\each -> (,) (PlayerSlot.slot each) <$> Players.chooseOne pid sid Nothing (Players.offer pid bestowedGs (PlayerSlot.players each))) (Face.chosenPlayer face)
              let unchosen = Foldable.any (Maybe.isNothing . snd) announcedPlayer
                  announcesX = hasX sid bestowedGs chargedCost
                  defined = Foldable.asum [Cost.spellDefinedX (sequenceA =<< announcedPlayer) pid sid face bestowedGs, Cost.variableIs chargedCost]
                  -- The X's the chosen modes leave, if they narrow them, and the
                  -- one they leave alone.
                  modesXs = Modal.announcedXs selection chosenModes
                  modesX = case modesXs of
                    Just [only] -> Just only
                    _ -> Nothing
                  fewestX = Foldable.foldr (max . Foldable.minimum) (leastX (Just face) chargedCost) (modesXs >>= NonEmpty.nonEmpty)
                  mostX = Foldable.minimum <$> NonEmpty.nonEmpty (Maybe.catMaybes [affordableX chosenModes mCeiling chosenReductions chosenSpending chosenNarrowing pid sid bestowedGs chargedCost, fmap Foldable.maximum (modesXs >>= NonEmpty.nonEmpty)])
              xAnswer <-
                if announcesX && not countWithdrawn && not unchosen
                  then maybe (fmap Just (Game.choose (Prompt.ChooseX decider pid sid Binding.variableX fewestX mostX))) (pure . Just . XDecision.Announces) (Foldable.asum [defined, modesX])
                  else pure Nothing
              -- CR 107.3c: a defined X stands where the chosen cost left no
              -- {X} to announce, which CR 107.3b's 0 does not override.
              let mAmount = case xAnswer of
                    Just (XDecision.Announces x) -> Just x
                    _ -> defined
                  xWithdrawn = countWithdrawn || xAnswer == Just XDecision.Withdraws
              -- CR 101.1 / 101.2: an X past the card's own ceiling is REJECTED
              -- rather than clamped (CR 601.2), against the ceiling read BEFORE
              -- the prompt.
              let -- CR 601.2b: an X the chosen modes do not leave is REJECTED too
                  -- (your-wish-is-my-command-casts-doomsday-confluence-a-mode-past-its-x).
                  -- A REGRESSION FENCE: the prompt's range is already theirs.
                  unnumbered = announcesX && Foldable.any (\xs -> Foldable.any (\x -> Foldable.notElem x xs) mAmount) modesXs
                  overCeiling = case (mCeiling, mAmount) of
                    (Just c, Just x) -> x > c
                    _ -> False
                  underFloor = maybe False (< leastX (Just face) chargedCost) mAmount
              -- CR 601.2: the X just named is where the cost can first become
              -- unpayable, since every candidate offered above passed
              -- payableCost at SOME X (gateXs). The announcement is honoured
              -- and then loses the spell, never clamped to affordableX.
              --
              -- Rejected here rather than at CR 601.2h's failed payment: CR
              -- 118.13a's announcement below runs on this cost, and on a
              -- {X}{G/P} (Corrosive Gale) a large enough X leaves NEITHER of CR
              -- 107.4f's two routes payable, whereupon Mana.announce would have
              -- to invent an offer.
              let announcedAtX = maybe chargedCost (\x -> Cost.substituteX x chargedCost) mAmount
                  -- CR 107.3b: the X bound on the spell from here on, which is
                  -- 0 where the face prints a mana cost with an {X} and the cost
                  -- paid, chosen or set (Projection.statedCost), left none to
                  -- announce, so its flash window, its targets' bound and a
                  -- Filter measuring against X at resolution
                  -- (Operand.AmountInSlot) all read a number
                  -- (silver-scrutiny-is-cast-free-*,
                  -- stir-the-grave-cast-free-*, mind-into-matter-cast-free-*).
                  -- aimedSets' read below is a regression fence. So is the X
                  -- of a set cost whose face reads none (freeX).
                  boundX = case mAmount of
                    Nothing | Cost.hasVariable (Cost.Type.MkCost (Face.manaCost printedFace) []) -> Just 0
                    _ -> mAmount
                  announcedX = Binding.fromChoices Map.empty boundX Seq.empty
                  seed = Map.union paidOptional announcedX
                  -- CR 601.2e / 202.3e: the spell's mana value with X
                  -- announced. PlayerEffect.choiceCouldEscape let the cast
                  -- BEGIN; this is where the chosen X is judged, against Void
                  -- Winnower's prohibition, Serra Paragon's permission and
                  -- PlayerEffect.choiceCouldApply's flash window alike.
                  --
                  -- The payability gate and the announcement below must read
                  -- this same board, so a cost modifier naming a mana value
                  -- sees the X the CR 601.2f total will.
                  withX o = o {Object.bindings = Map.union announcedX (Object.bindings o)}
                  announcedBoard = bestowedGs {GameState.objects = Map.adjust withX sid (GameState.objects bestowedGs)}
                  -- CR 611.3d: the ability it is cast for, where a static
                  -- ability grants it. Read here, since a cost of this cast may
                  -- take the granter away, and stored with the permission's
                  -- rider below.
                  castForGranted = Event.castForGrant castFor (CandidateCost.instanced chosenCandidate) sid gsChosen {GameState.objects = Map.adjust withX sid (GameState.objects gsChosen)}
                  -- The board's reads, one gather each for every reader below.
                  announcedReads@(MkProposalReads _ announcedSpell _) = proposalReads pid sid announcedBoard
                  spentOn = PaymentSubject.Casting sid (tokened (Just chosenModes) pid sid announcedBoard announcedSpell chosenNarrowing)
                  -- CR 601.3d: the chosen candidate's window re-asked of the
                  -- spell with X announced and its optional costs declared (CR
                  -- 601.2b). One naming a target slot waits for CR 601.2c's
                  -- targets.
                  holdsAimedAt aiming = ActivationRestriction.onlyIfHolds aiming pid sid announcedBoard
                  lapsed = maybe False (\condition -> not (Cost.namesTargetSlot sid announcedBoard condition || holdsAimedAt Map.empty condition)) (CandidateCost.windowIf chosenCandidate)
                  refused = case mAmount of
                    Nothing -> lapsed && refusedWith 0
                    Just x -> refusedWith x
                  refusedWith x = maybe False (refusedAt chosenCandidate permissionUsed lapsed x) (Filter.manaValue (Projection.viewOfObject sid announcedBoard))
              if xWithdrawn || unchosen || unnumbered || overCeiling || underFloor || refused || not (payableCost (const id) (Just chosenModes) Nothing chosenReductions chosenSpending chosenNarrowing announcedReads pid sid announcedBoard announcedAtX)
                then reject
                else do
                  -- CR 601.2b's own order puts the hybrid and Phyrexian
                  -- announcements AFTER the value of X and before CR 601.2c's
                  -- targets, and CR 118.13a forbids deferring them to payment
                  -- time.
                  --
                  -- Cost.totalManas is handed in so that the routes offered are
                  -- the ones CR 601.2f's total can pay, the adjusted cost
                  -- payableCost gated this cast on, read from the same
                  -- `announcedBoard`, under CR 702.51b's, CR 702.66b's and CR
                  -- 702.126b's substitutes as well (Cost.substitutedManas).
                  --
                  -- CR 601.2f's additional components must be on the cost by
                  -- this point (Cost.plusComponents): a Phyrexian symbol
                  -- offered without the added "Sacrifice a Swamp" in view would
                  -- be offered against a board that has one Swamp too many. CR
                  -- 702.132a's assisting player likewise (Cost.assistable):
                  -- yume-chronicler-of-valor-offers-both-halves-of-a-hybrid-symbol-a-helper-makes-payable
                  --
                  -- No targets yet, so an adjustment reading them
                  -- (Cost.readsTargets) is totalled under every aiming CR
                  -- 601.2c could still make, payableCostAt's search, and a
                  -- route is offered when SOME aiming pays it: measured with no
                  -- targets, Hinata, Dawn-Crowned's reduction would hide a mana
                  -- route the payer is entitled to
                  -- (data/scenarios/mana-symbol's "CR 601.2f Dismember under
                  -- Hinata offers both mana routes").
                  let aimedSets = Target.legalSets StackObjectKind.Spell Nothing aimRequirements (Just pid) False seed sid slots announcedBoard
                      gatheredFor targets = CostAdjustments.Engine.plusReductions chosenReductions (Cost.spellAdjustments announcedSpell announcedAtX targets pid sid announcedBoard)
                      gathered = gatheredFor Map.empty
                      -- Merged by value: aimings counting alike total alike.
                      -- The empty aiming is among them only where every slot
                      -- may take none: under Kopala, Warden of Waves it is the
                      -- CHEAPEST total, so offering its routes would offer a
                      -- half no legal aiming pays (data/scenarios/mana-symbol's
                      -- "CR 601.2c Dismember at a Merfolk under Kopala is
                      -- priced with its target").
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
                      assistedTotal = Cost.assistable announcedSpell spentOn pid sid announcedBoard
                  (announcedCost, announcedSpending, phyrexianLifePaid) <- Cost.announce spentOn chosenSpending pid sid (Cost.substitutedManas (Cost.manaSubstitutions announcedSpell (Cost.Type.components totalledCost) Map.empty pid sid (Cost.asItStands announcedBoard)) (foldMap assistedTotal . routeTotals)) totalledCost
                  -- CR 400.7d's cost record, stamped on the SPELL and carried
                  -- onto the permanent it becomes by
                  -- Parun.Engine.Event.Core.changeZoneWithCause, for rule
                  -- 702.150a's compleated.
                  State.modify' (\st -> st {GameState.objects = Map.adjust (\o -> o {Object.phyrexianLifePaid = phyrexianLifePaid}) sid (GameState.objects st)})
                  -- CR 601.2c: `bestowedGs` is the post-move board, so a
                  -- "target spell" slot draws from a pool with this spell in
                  -- it, and CR 115.5 takes it back out.
                  --
                  -- SEEDED WITH CR 601.2b's X, which a slot's own CR 202.3
                  -- computed bound may read (Stir the Grave), and with the
                  -- printed optional costs' counts (paidOptional), which a
                  -- computed count reads (Primitive Justice's scenarios).
                  --
                  -- Binding.fromChoices is the same writer CR 601.2c's record
                  -- stamps the object with below, so CR 608.2b's re-check
                  -- (Target.stillLegalAmong, off Object.bindings) re-derives
                  -- the same set.
                  --
                  -- The SAME seed must reach the joint check below: otherwise a
                  -- slot that both reads a sibling and names such a bound would
                  -- be re-judged against no X at all, and CR 601.2e would
                  -- reverse a casting rule 601.2c allows (Parun.TargetSpec's
                  -- "CR 601.2c the joint check re-derives a jointly judged slot
                  -- against the announced X").
                  let -- CR 702.16b: on the announced board, so protection from
                      -- a mana value reads the X (CR 202.3e):
                      -- rebbec-protects-your-artifacts-from-each-mana-value-among-your-artifacts
                      -- The joint check below must read the same board: a
                      -- regression fence, since a lone slot is judged against
                      -- `sets`.
                      sets = Target.legalSets StackObjectKind.Spell Nothing aimRequirements (Just pid) False seed sid slots announcedBoard
                  standing <- State.gets (Target.standingDraws (oid, Nothing))
                  (chosen, drawn, seats) <- Target.chooseTargets (Target.selectionAdmitted StackObjectKind.Spell Nothing aimRequirements (Just pid) seed sid (Maybe.fromMaybe 0 mAmount) slots sets announcedBoard) standing Nothing pid sid sid seed (Maybe.fromMaybe 0 mAmount) slots sets
                  State.modify' (Target.rememberDraws (oid, Nothing) slots chosen Map.empty)
                  -- CR 601.2e: a cast only its own flash permission let begin
                  -- is illegal at targets that do not meet its condition.
                  let missed = maybe False (not . holdsAimedAt chosen) (windowAt chosenCandidate)
                  if missed || not (Target.selectionLegal StackObjectKind.Spell Nothing aimRequirements (Just pid) seed sid (Maybe.fromMaybe 0 mAmount) slots sets chosen announcedBoard)
                    then reject
                    else do
                      Target.announceChosenSubtype pid sid slots chosen
                      -- CR 601.2d.
                      announcedDivisions <- Target.announceDivision standing Nothing pid sid sid seed slots seats chosen
                      case announcedDivisions of
                        Nothing -> reject
                        Just divisions -> do
                          State.modify' (Target.rememberDraws (oid, Nothing) slots chosen divisions)
                          -- CR 601.2c's RECORD, stamped on `sid` itself rather
                          -- than whatever is on top of the stack now, and
                          -- before CR 601.2f prices the spell, not after CR
                          -- 601.2h pays for it: a cost's criterion may name a
                          -- target ("a creature other than the target",
                          -- Synthetic Spiteful Rite), which Cost.announcedSlots
                          -- reads off this object. A cost adjustment reads the
                          -- targets from `chosen` instead
                          -- (Cost.spellAdjustments). Stamping early loses
                          -- nothing: `reject` rewinds this write too.
                          --
                          -- CR 109.5: `you` is stamped alongside the chosen
                          -- targets:
                          -- cast/cr-109-5-120-3a-char-deals-4-to-bob-and-2-to-its-caster
                          --
                          -- CR 201.5: so is the spell itself, in the reserved
                          -- slot CR 113.7a gives an ability (Chronomantic
                          -- Escape exiling itself): `sid`, the incarnation that
                          -- resolves, and not the card it was cast from.
                          -- Stamped for EVERY spell; CardSpec's dataflow lint
                          -- subtracts the reserved name. The copy stamp
                          -- carryCopyIntoSpell laid on is kept.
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
                          -- CR 601.2f: the total cost. A criterion is read
                          -- against the spell's STACK incarnation, `sid`.
                          --
                          -- CR 118.7e: a reduction written with a hybrid mana
                          -- symbol has its half chosen at this step and not CR
                          -- 601.2b's announcement above. The answers arrive as
                          -- the adjustments themselves, so `totalWith` applies
                          -- exactly what was chosen; `payableCost` gated the
                          -- cast on some resolution paying, so the answer given
                          -- here can be a worse one, which fails the payment
                          -- below.
                          --
                          -- CR 601.2f's ORDER of the reductions is asked at the
                          -- same seam: two can disagree about CR 101.1's
                          -- coloured-mana confinement:
                          -- player-effect/cr-601-2f-the-payer-may-apply-the-confined-reduction-first-for-0
                          -- `announcedCost` goes in because the order is chosen
                          -- against the cost it will be applied to.
                          --
                          -- CR 601.2f's LOCK: `paidCost` is determined here,
                          -- once, and handed to Cost.pay as a VALUE, so an
                          -- effect that would change the total after this line,
                          -- including the cost's own additional cost eating the
                          -- reducer that produced it, does nothing
                          -- (data/scenarios/cost's Altar's Reap cases).
                          pricedGs <- State.get
                          -- Only now are CR 601.2c's targets fixed, which an
                          -- adjustment may read (Bury in Books, Hinata).
                          (adjustments, chosenTotal) <- Cost.announceTotal confinement (Maybe.fromMaybe 0 mAmount) pid sid pricedGs announcedCost (CostAdjustments.Engine.plusReductions chosenReductions (Cost.spellAdjustments (Cost.asSpellProjected pid sid pricedGs) announcedCost {Cost.Type.mana = Cost.Type.mana announcedAtX} chosen pid sid pricedGs))
                          -- CR 601.2f's "plus all additional costs", gathered
                          -- NOW that the targets are fixed, where `gathered` at
                          -- CR 601.2b above could not see them (Terror of the
                          -- Peaks). `announcedCost`'s components are
                          -- `announcedAtX`'s plus the early gather's plus CR
                          -- 107.4f's life for the Phyrexian symbols
                          -- Cost.announce settled; the middle term is swapped
                          -- for the target-fixed gather and the announcement's
                          -- own suffix kept, so a component that stopped
                          -- matching is dropped as well as one that started
                          -- added. The MANA is `announcedCost`'s throughout: CR
                          -- 118.13a made those choices at 601.2b.
                          let lateCost = Cost.plusComponents adjustments announcedAtX
                              announcedSuffix = Cost.Type.components announcedCost \\ Cost.Type.components (Cost.plusComponents gathered announcedAtX)
                              -- CR 601.2f: a computed amount (Urgent Necropsy's
                              -- evidence) is read off the targets just chosen
                              -- and locked in here, before any of it is paid,
                              -- per its ruling. A regression fence: no board
                              -- changes a target's mana value mid-payment.
                              totalledPaid = Cost.totalWith adjustments announcedCost {Cost.Type.components = Cost.Type.components lateCost <> announcedSuffix}
                              -- CR 601.2h's "Spend only black mana on X"
                              -- (Cost.confineX).
                              confinedPaid = totalledPaid {Cost.Type.mana = chosenTotal}
                              paidCost = Cost.fixComputedIn chosen pricedGs confinedPaid
                          -- CR 702.51b / 702.66b / 702.126b: convoke, delve and
                          -- improvise apply once the total cost is determined,
                          -- so the offer is handed to the payment rather than
                          -- made here: CR 601.2g's mana window opens first, and
                          -- the payer is asked once it closes
                          -- (Cost.paySubstituting).
                          --
                          -- CR 702.132a: assist. The chosen player's mana
                          -- window runs HERE, before CR 601.2g's own window
                          -- below, and their payment rides the substitution
                          -- hook, which `payManaWindow` runs once both windows
                          -- have shut and before a symbol is spent. It must
                          -- come AHEAD of CR 702.51b's substitution: the chosen
                          -- player pays before the caster begins to
                          -- (data/scenarios/cost's
                          -- cr-702-132a-the-chosen-player-pays-before-*).
                          assist <- Cost.offerAssist perform spentOn pid sid paidCost
                          let assisting c = do
                                assisted <- maybe (pure c) (\(h, _) -> Cost.payAssist h spentOn sid c) assist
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
                                  (Cost.lentBy pid sid pricedGs unfolded paid <> PlayerEffect.permissionCosts permissionUsed)
                                  (Cost.Type.components announcedAtX)
                                  <> repeat True
                              -- The spell's keywords on the board each is asked on,
                              -- which a mana ability in CR 601.2g's window may change.
                              substituting components named p o g =
                                Cost.withoutSpending spentOn named p o paidCost {Cost.Type.components = components} g
                                  . Cost.manaSubstitutions (Cost.asSpellProjected p o g) components named p o (Cost.asItStands g)
                          (payment, substitutedBindings, manaPayment) <- Cost.paySubstituting (const False) perform before (foldMap (pure . snd) assist) PaymentMoment.OutsideResolution spentOn (Just sid) announcedSpending pid sid assisting follows granters lent paidCost
                          case payment of
                            -- CR 601.2h / 734.1: the payment already reversed
                            -- the cast to `before`, keeping what each payer
                            -- chose to keep of their mana window, so there is
                            -- nothing left to undo here.
                            Payment.Unpaid -> Game.noteUndoing pid Undoing.UnpaidCost
                            Payment.Paid bound -> do
                              -- CR 601.2h: the slots the PAYMENT bound, folded
                              -- onto the spell, whose effects read them (Living
                              -- Destiny). CR 702.119c: the emerge cost's own
                              -- sacrifice is named apart from the rest of the
                              -- payment's.
                              let emerged = foldMap (Binding.paidObjects Binding.emergeSacrifice . Set.singleton . Recipient.ToObject) (Cost.emergeVictim chosenCandidate)
                              State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setPaid (Map.union emerged bound) (Object.bindings o)}) sid (GameState.objects g)})
                              -- CR 601.2h / 707.2: the card the option paid makes
                              -- the spell, in every zone from here on, so what
                              -- is cast (CR 601.2i) is that card:
                              -- docs/decisions/what-banned-eldraine-card-is-as-it-is-cast.md.
                              let becoming = do
                                    option <- Maybe.listToMaybe (CandidateCost.printedChoices chosenCandidate)
                                    Maybe.listToMaybe (List.genericDrop option (CastingCosts.becomesAsPaid (Face.castingCosts face)))
                              Foldable.for_ becoming (Game.lookUpCard Monad.>=> Foldable.traverse_ (State.modify' . Event.become sid))
                              -- CR 107.3 / 601.2h: which of the spent mana paid X
                              -- (Object.manaSpentOnX), split off the total as
                              -- confineX split it. None of it did where the
                              -- cost had no {X}
                              -- (thought-partition-leaves-soul-burn-no-black-mana-spent-on-x).
                              Cost.recordXShares manaPayment pid sid (Slots.hasRead StaticRead.ReadsManaSpentOnX (Card.allEffects face)) (Cost.chosenSplit chosenTotal =<< (Cost.splitX confinement <$> (if Cost.manaHasVariable chargedCost then mAmount else 0 <$ mAmount) <*> pure adjustments <*> Cost.Type.mana announcedCost <*> Cost.Type.mana totalledPaid))
                              -- CR 702.51c. Recorded at the payment, so a spell
                              -- that is countered still leaves it behind.
                              --
                              -- Off the CONVOKING substitutes' own bindings
                              -- (Cost.paySubstituting): the payment's own leave
                              -- every substitute out, and an artifact tapped
                              -- for improvise is no convoker.
                              --
                              -- A creature untapped to convoke is one too. A
                              -- fence: no spell with that convoke reads them.
                              let convokers = Set.fromList (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Maybe.mapMaybe (\turned -> Map.lookup (Binding.tapStatePermanent turned) (Binding.targetsOf substitutedBindings)) [TapState.Tapped, TapState.Untapped])))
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
                              -- reads them, so a copy of it carries them.
                              let readsConvokers = Foldable.any (Map.member Binding.convokers . Slots.modeSlots) (Modal.sharedMode (Face.spell face) Seq.<| Modal.Type.modes (Face.spell face))
                              Monad.when
                                (readsConvokers && not (Set.null convokers))
                                (State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setPaid (Binding.paidObjects Binding.convokers (Set.map Recipient.ToObject convokers)) (Object.bindings o)}) sid (GameState.objects g)}))
                              -- CR 601.2h: each permanent a keyword's optional
                              -- cost tapped became tapped to pay that cost
                              -- (Agent Maria Hill's teamwork). A case on the
                              -- rule-702 keyword's minted cost, never on an
                              -- effect; teamwork is the one optional cost
                              -- carrying TapForTotalPower, so that slot's set
                              -- is its tappers alone.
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
                              -- CR 601.2h: and those a cost naming a number of
                              -- them took.
                              Cost.recordTapsToPay sid [Nothing] (Set.fromList (Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Map.lookup Binding.tappedPermanent (Binding.targetsOf bound)))))
                              -- CR 601.2i / 611.3d: the permission's rider must
                              -- be stored before the event below snapshots the
                              -- spell. Nothing past the convoke record rejects.
                              State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.continuousEffects = castForGranted <> ridersUsed <> StoredEffects.continuousEffects (GameState.stored g)}})
                              -- CR 614.1d: its entry rider.
                              State.modify' (installPermissionEntry pid permissionUsed sid)
                              -- CR 614.1d: each paid optional addition's entry
                              -- counters.
                              State.modify' (installAdditionEntries pid (CandidateCost.entersWith chosenCandidate) sid)
                              -- CR 614.1a: its exile rider.
                              State.modify' (installPermissionExile pid permissionUsed sid)
                              -- CR 205.1b: its added creature types.
                              State.modify' (installPermissionTypes permissionUsed sid)
                              -- CR 400.7h: the card's own permission's.
                              Monad.when usedHeld (State.modify' (installSpellEntry pid ownHeld sid))
                              -- CR 702.33h: {TK} for each sticker kicker paid,
                              -- then a sticker, only on a spell the caster owns
                              -- (CR 123.3b, Sticker.place). Before CR 601.2i's
                              -- event, so a cast trigger sees it (Wicker
                              -- Picker's ruling).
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
                                Monad.void (Sticker.place False True pid sid (Set.fromList [minBound .. maxBound]) Nothing False Nothing)
                              -- CR 700.14: the mana each payer spent, against
                              -- their own running total. The spell's record
                              -- holds both payers' (CR 400.7d), so an assisting
                              -- player's is what the caster's own payment
                              -- leaves of it, and is their own expend (CR
                              -- 702.132a,
                              -- docs/decisions/mana-paid-through-assist-is-the-helpers-expend.md).
                              spentInAll <- State.gets (maybe 0 (Natural.length . Mana.Type.unwrap . Object.manaSpent) . Game.lookupObject sid)
                              let own = foldMap ManaPayment.units manaPayment
                                  assisted = foldMap (\(helper, _) -> [(helper, Natural.minusSaturating spentInAll (Natural.length own))]) assist
                              Foldable.for_ (assisted <> [(pid, Natural.length own)]) $ \(payer, spentNow) -> Monad.when (spentNow > 0) $ do
                                priorTotal <- State.gets (\y -> Game.manaExpendedThisTurn y payer)
                                State.modify' (Event.recordEvent (GameEvent.Expended Expended.MkExpended {Expended.player = payer, Expended.spell = sid, Expended.before = priorTotal, Expended.after = priorTotal + spentNow}))
                              -- CR 601.2i: the spell has been cast. Emitted
                              -- AFTER the last step that can fail, so a
                              -- rejected announcement records nothing.
                              --
                              -- The snapshot is projected off the SAME state
                              -- the event is appended to, and taken here rather
                              -- than left to a reader: by the time a look-back
                              -- count folds the log, `sid` has resolved or been
                              -- countered.
                              --
                              -- First, the board the spell's "as you cast this
                              -- spell" quantities read.
                              State.modify' (fileCastBoard sid)
                              State.modify' (CardAdvantage.noteCast before sid)
                              -- CR 601.2c's object targets, snapshotted off
                              -- `pricedGs`, the board they were fixed on, so a
                              -- cost that sacrificed one still leaves it
                              -- recorded as it was.
                              --
                              -- CR 118.8: whether the cast had an additional
                              -- cost, each place one comes from asked in turn;
                              -- one reduced to nothing was still paid (CR
                              -- 118.7).
                              faceDown <- State.gets (maybe False (Facing.isFaceDown . Object.facing) . Game.lookupObject sid)
                              -- A "you may" choice's last option asks nothing,
                              -- and {0} is a payment where each option makes the
                              -- spell a card (Banned Eldraine Card).
                              let asksNothing cost = Foldable.null (Cost.Type.components cost) && Foldable.all (Foldable.null . ManaCost.unwrap) (Cost.Type.mana cost)
                                  paysOption choice option =
                                    not (Foldable.null (CastingCosts.becomesAsPaid (Face.castingCosts face)))
                                      || Foldable.any (not . asksNothing) (take 1 (List.genericDrop option (NonEmpty.toList (CostChoice.unwrap choice))))
                                  additionalCost =
                                    CandidateCost.additional chosenCandidate
                                      || (not faceDown && Foldable.any (Maybe.isNothing . Cost.variableIs . Cost.Type.MkCost Nothing . pure) (CastingCosts.additionalCosts (Face.castingCosts face)))
                                      || Foldable.or (zipWith paysOption (CastingCosts.additionalCostChoices (Face.castingCosts face)) (CandidateCost.printedChoices chosenCandidate))
                                      || Foldable.any ((> 0) . snd) printedPaid
                                      || Foldable.any ((> 0) . Foldable.sum) paid
                                      || not (Foldable.null (modeAdditions chosenModes))
                                      || Maybe.isJust boughtBack
                                      || not (Foldable.null spliceCosts)
                                      || not (Foldable.null (PlayerEffect.permissionCosts permissionUsed))
                                      || not (Foldable.null (CostAdjustments.components adjustments))
                                      || Commander.taxedCasts pid oid before > 0
                              let aimedAt = Maybe.mapMaybe (\target -> Projection.objectSnapshot target pricedGs) (Set.toList (Set.fromList (Foldable.concatMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) (Map.elems chosen))))
                              State.modify' (\g -> let pc = Projection.project sid g in Event.recordEvent (GameEvent.SpellCast (SpellWasCast.MkSpellWasCast pid sid pc announcedColors castFrom (Object.castFromPileOf =<< Game.lookupObject sid g) (Object.castUsing =<< Game.lookupObject sid g) (maybe Map.empty Object.paidCosts (Game.lookupObject sid g)) (Projection.lapsedGrantsOf (Projection.fullView g) pc sid g) (exileLinkLeaving oid before) aimedAt (fmap fst permissionUsed) (maybe (Mana.Type.MkMana []) Object.manaSpent (Game.lookupObject sid g)) (maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject sid g)) (Game.sacrificedToPay bound) additionalCost)) g)
                              -- CR 601.2f: what others' effects added to the
                              -- cost, out of the caster's own mana.
                              State.modify' (Event.recordTaxes pid (Natural.length own) (Map.unionWith (+) (PlayerEffect.spellTaxes (Set.unions (Map.elems chosen)) pid sid pricedGs) (foldMap (\permission -> Cost.permissionTaxes (ExilePlayPermission.source permission) chosen pid sid pricedGs) ownHeld)))
                              -- CR 106.6: the delayed abilities on the mana spent to
                              -- cast it trigger, judged on the board it became cast on.
                              State.modify' (Cost.armSpentOnSpell pid (fmap fst assist) manaPayment sid)
                              -- CR 611.2a: the durations this cast ends (Soul
                              -- Sculptor's), off the spell as it became cast.
                              State.modify' (Expiry.sweep (Expiry.Cast oid sid))
                              -- CR 601.2a / 400.7h: the card was played, under
                              -- both ids.
                              State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.cardsPlayed = Map.insert sid pid (Map.insert oid pid (Links.cardsPlayed (GameState.links g)))}})
                              -- CR 723.3c / 601.2i: after the last step that
                              -- can reject. The copy has left exile by now, so
                              -- the id comes from `preparedFor` rather than
                              -- from `sid`.
                              Foldable.traverse_ Prepare.unprepare preparedFor
                              -- CR 611.2a: the rows this cast spends. Nothing
                              -- past this line rejects.
                              State.modify' (PlayerEffect.consume (spent castAs <> foldMap (pure . snd) manaCostUsed))
                              -- CR 603.7g: the delayed ability the permission
                              -- this cast used creates, and each paid
                              -- optional addition's.
                              Foldable.traverse_ (State.modify' . armCastUnder sid) (fmap ((,,) sid pid) (Maybe.maybeToList (CandidateCost.arms chosenCandidate)) <> CandidateCost.additionArms chosenCandidate)
                              -- CR 611.2c: and the spell that used them is
                              -- "that spell" to the rows their sources
                              -- installed beside them (Savage Summoning).
                              State.modify' (bindUser (spent castAs) sid)
                              -- CR 601.3: the budgeted permission this cast
                              -- spends.
                              State.modify' (PlayerEffect.spendCastPermission pid (PlayerEffect.permissionSpent permissionUsed))
                              -- CR 118.9: and the budgeted grant whose cost it
                              -- paid.
                              State.modify' (PlayerEffect.spendFreeCast (CandidateCost.spends chosenCandidate))
                              -- CR 601.3: and the card's own held permission's
                              -- budget.
                              Monad.when usedHeld (spendPlayBudget pid sid ownHeld)
                              -- CR 702.139a: and the one use of a companion cast
                              -- from outside the game (Companion.offer).
                              Monad.when usedHeld (State.modify' (Companion.markCast pid oid before))
                              -- CR 601.2c / 702.21a: each chosen object became
                              -- a target of this spell. Here rather than beside
                              -- `chosen` above, since everything between the
                              -- two can still reject the cast. The board it
                              -- samples is `pricedGs`, taken before CR
                              -- 601.2g/h's payment.
                              Event.becameTarget pricedGs sid StackObjectKind.Spell pid Nothing (Target.playerChose slots chosen) chosen
                              -- (chira-all-in's "a spell's target drawn for High
                              -- Troller triggers").
                              Event.selectedAtRandom pricedGs (Target.drewTargets slots seats chosen)
                              -- CR 700.13.
                              Event.committedCrime pricedGs sid pid chosen
                              -- CR 406.4: a target drawn out of a face-down
                              -- pile is revealed only now the cost is paid
                              -- (docs/synthetic-readings/whether-a-target-drawn-out-of-a-face-down-pile-is-revealed.md),
                              -- for CR 701.20a's brief time: none of its
                              -- extensions covers a target.
                              Foldable.traverse_ (Event.reveal RevealCause.Ordinary pid) drawn
                              Monad.when (Foldable.elem castFrom [Just Zone.Graveyard, Just Zone.Exile]) (armLeavingStack pid (if castFrom == Just Zone.Graveyard then keywordsBefore else Set.delete Keyword.Type.Aftermath keywordsBefore) (CastAs.permittedBy castAs Applicative.<|> castFor) sid)
                              -- CR 903.8: counted here rather than at CR
                              -- 601.2a's move, because a proposal the game
                              -- returned from was never a cast (CR 601.2) and
                              -- must not make the next one dearer.
                              --
                              -- Counted for the caster, who is also the owner
                              -- (Commander.canCastFromCommandZone), and
                              -- against `sid`: the count is per commander (CR
                              -- 702.124d), and the printing the designation
                              -- names rides Source.OfCard across CR 400.7's
                              -- fresh id.
                              Monad.when (castFrom == Just Zone.Command) (State.modify' (Commander.recordCast pid sid))
                              -- CR 121.8: a card drawn while the spell was
                              -- being cast turns face up, last, past everything
                              -- that can reject.
                              Event.turnUpKeptDraws
                              -- CR 603.10: the cast is over, so its board is
                              -- filed now rather than when the instruction
                              -- allowing it finishes, which may cast another
                              -- first (Etali;
                              -- data/scenarios/curse-of-shaken-faith's two free
                              -- casts scenario).
                              State.modify' Trigger.fileBoards

-- CR 702.34a's SECOND static ability, installed onto the spell's new stack
-- incarnation as a floating replacement (CR 614.3). The effects themselves come
-- from Parun.Engine.Keyword, so this installs a replacement it never inspects.
--
-- The keywords are the ones the card held IN THE GRAVEYARD, read before CR
-- 601.2a's move (castSpellWith's `keywordsBefore`): a granted flashback stops
-- applying as the card leaves, so the stack incarnation cannot be asked (CR
-- 400.7g). The KEYWORD half of that carry is stampCastGrants', one step earlier
-- so CR 601.2h's payment can read it.
--
-- Conditioned on `castFor`, the keyword that offered the candidate the
-- announcement settled on: casting the same card from the same graveyard under
-- a CR 601.3 permission that states no cost of its own pays an untagged
-- candidate, which does not satisfy CR 702.34a.
--
-- A spell countered on the stack is still exiled by the row; a COPY of the
-- spell is not cast (CR 707.10), so it never reaches this line and carries no
-- row.
armLeavingStack :: PlayerId.PlayerId -> Set.Set Keyword.Type.Keyword -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> Game.Type.Game ()
armLeavingStack caster keywords castFor spellId = State.modify' (installLeavingStack caster keywords castFor spellId)

-- `armLeavingStack`'s rows, as a pure step, which
-- Parun.Engine.Resolve.Common.rearmStackExile runs again when a spell on the
-- stack becomes a copy (CR 707.2).
installLeavingStack :: PlayerId.PlayerId -> Set.Set Keyword.Type.Keyword -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
installLeavingStack caster keywords castFor spellId gs0 =
  let arm gs (spellExile, re) =
        let (ts, gs1) = Game.freshTimestamp gs
            active =
              ActiveReplacement.MkActiveReplacement
                { ActiveReplacement.effect = re,
                  -- CR 113.7: the spell itself, which the pattern's
                  -- Filter.IsSource is compared against.
                  ActiveReplacement.source = spellId,
                  -- CR 109.5: the caster, whose PlayerEffect.KeepsJumpStartSpells
                  -- switches jump-start's row off.
                  ActiveReplacement.controller = caster,
                  ActiveReplacement.timestamp = ts,
                  ActiveReplacement.expiry = Expiry.Never,
                  ActiveReplacement.uses = Uses.Once,
                  ActiveReplacement.origin = ReplacementOrigin.Other,
                  ActiveReplacement.spellExile = spellExile,
                  -- No clause: no keyword ability this arms states one.
                  ActiveReplacement.condition = Nothing,
                  ActiveReplacement.rider = Nothing,
                  ActiveReplacement.slots = Map.empty,
                  -- CR 608.2h; no pattern here reads one.
                  ActiveReplacement.choices = SourceContext.choicesOf (Game.acquisitionOf spellId gs) spellId gs
                }
         in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored gs1)}}
   in Foldable.foldl' arm gs0 (Keyword.leavingStackReplacementsOf keywords castFor)
