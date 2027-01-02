{-# LANGUAGE Safe #-}

-- | CR 603.3: putting one object's triggered ability on the stack, its modes
-- and targets chosen there. Below Parun.Engine.Resolve, so that an effect
-- copying an ability that is on no stack puts it there by the same road.
module Parun.Engine.TriggerPlacement where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Limit as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Target as Target
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.Zone as Zone

-- The id `reserve` gave a pending trigger, or a fresh one for a trigger placed
-- without passing through `reactions`.
stackIdOf :: PendingTrigger.PendingTrigger -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
stackIdOf pending gs = maybe (Game.freshObjectId gs) (\abilId -> (abilId, gs)) (PendingTrigger.stackId pending)

-- CR 603.3d, as a fresh OfTrigger object. A mode choice is forced and
-- unprompted when the fillable modes are no more than the selection demands
-- (CR 700.2b). CR 603.3c/700.2b: if no mode is chosen, the ability is removed
-- from the stack -- the trigger-only half of the rule, a SPELL that can't choose
-- a mode never being offered for casting (CR 700.2a).
placeBorne :: ObjectId.ObjectId -> PendingTrigger.PendingTrigger -> Game.Type.Game ()
placeBorne srcId pending = do
  gs <- State.get
  let controller = PendingTrigger.controller pending
      ability = PendingTrigger.ability pending
      (abilId, gs1) = stackIdOf pending gs
      (ts, gs2) = Game.freshTimestamp gs1
      decider = Decide.deciderFor controller gs
      -- CR 603.2/603.3d: the event's own bindings are known before a target is
      -- chosen, so a slot saying "that player controls" is baked before either
      -- the mode gate or the target prompt reads it. NOT stored: the stack
      -- object keeps the printed ability, and CR 608.2b's re-check bakes again.
      --
      -- CR 601.2c through CR 603.3d: a target only a kicked spell's clause reads
      -- is chosen only if the spell was kicked
      -- (data/scenarios/nantuko-slicer-unkicked-needs-no-card-in-an-opponents-graveyard.json).
      modal = Cast.trimModal controller srcId gs (Target.bakeModal (Binding.playerSlots (PendingTrigger.bindings pending)) (TriggeredAbility.modal ability))
      -- A slot that reads a bound OBJECT ("the same name as that spell") or a
      -- CR 202.3 bound computed from the event's own amount cannot be baked, so
      -- the mode gate and the target prompt are both handed the whole
      -- environment; an empty map would admit nothing.
      bound = PendingTrigger.bindings pending
      -- CR 601.2c's number of targets, at the value of X this ability reads:
      -- zero for almost every trigger. A slot counted by a COMPUTED number needs
      -- none of this, its Quantity being read off the board against `srcId`.
      --
      -- CR 107.3m: an object's enters-the-battlefield triggered ability reads
      -- the X announced for the spell that became it, the permanent's other
      -- abilities still reading zero (Parun.VariableEffectSpec's "CR 107.3m a
      -- trigger's target count reads the X announced for the spell that became
      -- the permanent"). Parun.CardSpec's CR 603.3d lint admits an announced-X
      -- count on exactly this shape of ability.
      --
      -- CR 702.37f, 702.168e: a turned-face-up ability reads the X chosen for
      -- the special action, bound off the event
      -- (data/scenarios/face-down/cr-702-168e-aurelia-s-vindicator-exiles-up-to-the-x-paid-to-turn-it-face-up.json).
      --
      -- CR 107.3i: a "when you cast this spell" ability reads the X the spell
      -- announced, off the spell's own bindings. Read again as the ability
      -- resolves (Stack.rereadCastX).
      --
      -- CR 107.3e: a "when you cycle this card" ability reads the X announced
      -- for the cycling cost, bound off the discard
      -- (data/scenarios/rampaging-war-mammoth-cycled-for-two-destroys-up-to-two-artifacts-before-the-draw.json).
      inheritedX = case TriggeredAbility.condition ability of
        TriggerCondition.Enters (EntersTrigger.MkEntersTrigger ActingPermanent.Self _ _ _ _) -> Game.announcedXOf srcId gs
        TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.MkTurnedFaceUpTrigger ActingPermanent.Self _) -> Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX bound)
        TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self _ _ _) -> Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX bound)
        TriggerCondition.SpellCast (SpellCast.MkSpellCast ActingPermanent.Self _ _ _ _ _ _ _ _ _) -> Maybe.fromMaybe 0 (Game.lookupObject srcId gs >>= Binding.amountOf Binding.variableX . Object.bindings)
        _ -> 0
      -- CR 107.3m / 107.3i: the X these two abilities' effects read, as their
      -- target count does (inheritedX;
      -- data/scenarios/genesis-hydra-reveals-x-and-puts-a-permanent-of-mana-value-x-or-less-onto-the-battlefield.json).
      -- Nothing for every other trigger, so a delayed ability's captured X (CR
      -- 107.3n) is not overwritten.
      enteredX = case TriggeredAbility.condition ability of
        TriggerCondition.Enters (EntersTrigger.MkEntersTrigger ActingPermanent.Self _ _ _ _) -> Just inheritedX
        TriggerCondition.SpellCast (SpellCast.MkSpellCast ActingPermanent.Self _ _ _ _ _ _ _ _ _) -> Just inheritedX
        _ -> Nothing
      -- CR 700.2b: a mode an earlier choice bars "can't be chosen", like an
      -- unfillable one, so CR 603.3c removes an ability left with none. A
      -- source gone before placement answers from its last known information
      -- (CR 113.7a;
      -- data/scenarios/demonic-pact-dying-before-its-trigger-is-placed-still-bars-its-chosen-mode.json).
      -- ThisTurn bars a mode stamped with this turn's number, so a cleanup
      -- step's trigger (CR 514.3a) still sees it
      -- (data/scenarios/monument-to-endurance-offers-each-mode-once-a-turn-and-again-next-turn.json).
      remembered = Target.rememberedModes memoryKey modal controller srcId gs
      -- CR 612.1 / 607.5: a text change rewrites the ability, not which ability
      -- it is, and an ability copied again is a new one
      -- (data/scenarios/copy/cr-607-5-a-silent-hallcreeper-copying-another-has-every-mode-again.json).
      memoryKey = fmap StackedAbility.Triggered (Projection.triggeredAbilityKey srcId gs ability)
      -- Unprinted: an enters trigger's target filter reading CR 107.3m's X
      -- through Operand.AmountInSlot, which this gate, judging `bound` without
      -- the inherited X, would refuse; Parun.CardSpec's "CR 107.3m no card
      -- reads an enters trigger's X in its target filter" keeps it out of card
      -- data.
      legal = Set.difference (Target.fillableModes StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) (Just controller) bound srcId Map.empty modal gs) remembered
      -- CR 603.3c: the instruction as the modes are announced, with its
      -- condition and its computed ceiling read then (Modal.settle). The ceiling
      -- reads the X inherited above
      -- (data/scenarios/the-ruinous-wrecking-crew-chooses-up-to-the-x-its-spell-announced.json).
      seed = Map.unionWith Binding.mergeBinding (Binding.fromChoices Map.empty enteredX Seq.empty) bound
      selection =
        Modal.settle
          (Condition.holds (Projection.fullView gs) (Target.slotContext (TriggeredAbility.name ability) (Just controller) False seed (Game.acquisitionFor (TriggeredAbility.name ability) srcId gs) srcId Nothing gs) gs srcId)
          (Just . Target.countingBy (TriggeredAbility.name ability) (Just controller) seed srcId gs)
          (Modal.Type.selection (PlayerEffect.withModeEffects controller gs modal))
      obj =
        Object.newSettled
          controller
          ( Source.OfTrigger
              TriggeredAbilitySource.MkTriggeredAbilitySource
                { TriggeredAbilitySource.source = srcId,
                  TriggeredAbilitySource.ability = ability,
                  -- CR 603.7a's creation moment, for a delayed entry's firing
                  -- and Nothing for every other trigger. The one thing on the
                  -- stack that tells the two apart (CR 701.27g).
                  TriggeredAbilitySource.createdAt = PendingTrigger.createdAt pending,
                  -- CR 113.7a's frozen declarations, as the ability triggered.
                  TriggeredAbilitySource.delayed = PendingTrigger.delayed pending,
                  -- CR 607.5: the pair the ability belongs to, as it goes on the
                  -- stack. A delayed one belongs to none of the source's.
                  TriggeredAbilitySource.acquisition = Event.acquisitionOfPending gs pending,
                  TriggeredAbilitySource.printed = Projection.unrewrittenTriggeredAbility srcId gs ability,
                  TriggeredAbilitySource.audience = PendingTrigger.audience pending,
                  TriggeredAbilitySource.asEnters = Projection.asEntersHalfOf (TriggeredAbility.name ability) srcId gs
                }
          )
          Zone.Stack
          ts
  State.put (Game.putOnStack (PendingTrigger.since pending) abilId gs2 {GameState.objects = Map.insert abilId obj (GameState.objects gs2)})
  -- CR 701.20a: a card whose reveal caused this ability to trigger stays revealed
  -- until the ability leaves the stack
  -- (data/scenarios/event-trigger/cr-702-94b-lasting-reveal-the-miracle-card-stays-revealed-while-its-trigger-is-on-the-stack.json).
  Foldable.for_ (foldMap (fmap LoggedEvent.event . NonEmpty.toList) (PendingTrigger.firedBy pending)) $ \event -> case event of
    GameEvent.Revealed revealed -> Foldable.traverse_ (Event.stampReveal (RevealWindow.WhileOnStack abilId)) (Event.revealedObjects revealed gs2)
    _ -> pure ()
  -- CR 700.2b: forced when there is nothing to choose, prompted otherwise.
  -- Sorted on the way in, for Cast.castProposed's reason (CR 608.2c, 700.2d).
  --
  -- Where a mode's targets read another mode's, a selection whose modes'
  -- targets admit no announcement together "can't be chosen" either
  -- (Target.announceableSelections). It is asked of the selections, so one left
  -- forces it and none removes the ability.
  --
  -- An answer Modal.selectionSatisfiedBy refuses is RE-ASKED, for the reason
  -- the target announcement below gives. Bounded the same way, keyed on the
  -- answer narrowed to `legal` and cut one past the most the instruction allows,
  -- a finite set.
  let announceable = Target.announceableSelections StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) controller seed srcId modal legal selection gs
      askModes rejected = do
        answer <- fmap Seq.sort (Game.choose (Prompt.ChooseModes decider controller abilId legal selection))
        if Modal.selectionSatisfiedBy legal selection answer && Foldable.all (Foldable.elem answer) announceable
          then pure (Just answer)
          else
            let key = Seq.take (Natural.toIntSaturating (Maybe.fromMaybe (Natural.length legal) (Modal.mostOf selection) + 1)) (Seq.filter (\y -> Set.member y legal) answer)
             in if Set.member key rejected
                  then pure Nothing
                  else askModes (Set.insert key rejected)
  answeredModes <- case announceable of
    _ | not (Modal.selectionPossible legal selection) -> pure Nothing
    Just [] -> pure Nothing
    Just [only] -> pure (Just only)
    _ -> case Modal.forcedSelection legal selection of
      Just forced -> pure (Just forced)
      Nothing
        -- CR 700.2b: drawn before the targets are announced (CR 603.3d; Summon:
        -- Magus Sisters's ruling). Still the controller choosing modes (its
        -- ruling, "you choose a mode at random"), so the dilemma below is faced
        -- (CR 700.17).
        | Modal.drawsModes selection -> Game.drawModes decider controller abilId (Maybe.fromMaybe (Modal.selections legal selection) announceable)
        | otherwise -> askModes Set.empty
  case answeredModes of
    -- CR 603.3c: no selection satisfies the instruction, or none was made.
    Nothing -> State.modify' (Game.cease abilId)
    -- CR 603.3c: "If no mode is chosen, the ability is removed from the stack",
    -- which only an instruction whose floor is zero admits.
    Just chosenModes | Seq.null chosenModes -> State.modify' (Game.cease abilId)
    Just chosenModes -> do
      -- CR 700.17: the controller faced a dilemma.
      Monad.when (Modal.facesDilemma chosenModes modal) $
        State.modify' (Event.recordEvent (GameEvent.Instructed (Instructed.MkInstructed InstructedAct.FaceDilemma (Just controller) abilId)))
      -- CR 700.2b: drawn at random, whether or not one selection alone was legal.
      Monad.when (Modal.drawsModes selection) $
        State.modify' (Event.recordAct PlayerAction.ChooseModeAtRandom controller)
      -- Remembered as chosen, before targets: a mode chosen for an instance
      -- that never resolves still counts (Demonic Pact's rulings;
      -- data/scenarios/demonic-pact-counts-a-mode-chosen-for-a-countered-trigger.json).
      State.modify' (Target.rememberModes memoryKey modal srcId chosenModes)
      -- CR 603.3d: targets for the chosen mode(s) only. Offered, announced and
      -- judged against `seed`, so a slot's bound reads the X CR 107.3m inherits
      -- (data/scenarios/dune-drifter-returns-a-card-up-to-the-x-its-spell-announced.json).
      let slots = Target.slotsToAnnounce controller srcId gs (Modal.modesTargetSlots chosenModes modal)
          sets = Target.legalSets StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) (Just controller) False seed srcId slots gs
          -- CR 603.3d: an answer whose slots read each other is judged WHOLE,
          -- as a cast's is (Target.selectionLegal); membership in `sets` alone
          -- would admit one object in both of two such slots.
          --
          -- RE-ASKED rather than reversed: CR 603.3d imports rules 601.2c-d and
          -- not 601.2e. `rejected` bounds the recursion, since a pure decider
          -- repeats its answer; what it degrades to is removal from the stack,
          -- since the engine may not announce for the player.
          --
          -- Keyed on the answer NARROWED TO THE OFFER, which makes the
          -- recursion terminate: an interpreter naming a fresh object id every
          -- call never repeats (TargetSpec's "CR 603.3d an announcement outside
          -- the offer, made afresh each time, is refused rather than asked
          -- forever").
          --
          -- The KEY only. Judging the narrowed answer would silently drop an
          -- unoffered target instead of asking again (CR 601.2c), and would
          -- drop the card Target.drawFromPiles legitimately draws from outside
          -- the slot's own set.
          --
          -- Judged against `gs`, the board `sets` was offered from, so the
          -- offer and this check cannot disagree about one announcement.
          --
          -- Implementation-defined: a card CR 406.4's draw picked out of a
          -- face-down pile here is shown to nobody. The rule orders a reveal
          -- only for casting and activating.
          attempt rejected = do
            (chosen, _, seats) <- Target.chooseTargets (Target.selectionAdmitted StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) (Just controller) seed srcId inheritedX slots sets gs) Map.empty (TriggeredAbility.name ability) controller abilId srcId seed inheritedX slots sets
            if Target.selectionLegal StackObjectKind.TriggeredAbility (TriggeredAbility.name ability) (Target.requirementsOf Map.empty (TriggeredAbility.modal ability)) (Just controller) seed srcId inheritedX slots sets chosen gs
              then pure (Just (chosen, seats))
              else
                let key = Map.intersectionWith Set.intersection chosen sets
                 in if Set.member key rejected
                      then pure Nothing
                      else attempt (Set.insert key rejected)
      answered <- attempt Set.empty
      case answered of
        -- CR 603.3d: a required choice with no legal answer forthcoming.
        Nothing -> State.modify' (Game.cease abilId)
        Just (chosen, seats) -> do
          -- CR 603.3d / 601.2d: the division among the targets just fixed, of a
          -- total that may be the X CR 107.3m inherits
          -- (data/scenarios/broodlord-distributes-the-x-its-spell-announced-among-other-creatures.json).
          announcedDivisions <- Target.announceDivision Map.empty (TriggeredAbility.name ability) controller abilId srcId seed slots seats chosen
          case announcedDivisions of
            Nothing -> State.modify' (Game.cease abilId)
            Just divisions -> do
              -- CR 113.7: the ability's SOURCE is bound under the reserved slot
              -- as it is placed, so it resolves as an ordinary slot read even
              -- after the source has left. CR 603.7c: a delayed ability's
              -- CAPTURED environment rides alongside the choices made now, and
              -- the two DO collide, the captured one carrying the arming spell's
              -- OWN reserved slots. Binding.mergeBinding is left-biased per
              -- FIELD, so placement-time bindings must be the LEFT argument;
              -- backwards, the arming spell's mode or X wins. unionWith, not
              -- Map.union, which would drop the whole captured entry.
              --
              -- CR 702.165d: the source's copiable values are stamped too, off
              -- its last known information when it is gone (CR 113.7a).
              --
              -- The thisAbility slot is stamped OVER the captured environment,
              -- whose thisAbility names the ability that armed a delayed trigger
              -- rather than the trigger itself.
              --
              -- CR 201.5a / 608.2h: a granted ability's granter too.
              --
              -- Unprinted: a triggered target slot whose Filter reads the seat
              -- announcing it (SlotChooser.slot) would need that seat stamped
              -- here for CR 608.2b, as the cast and activation roads do
              -- (Target.stampChoosers); Parun.CardSpec's "no card writes a
              -- chooser's seat binding on a triggered ability" keeps it out of
              -- card data.
              let placedSource = maybe (Projection.copiableCharacteristics srcId gs) LastKnown.copiable (Game.lastKnownOf srcId gs)
              State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = maybe id Binding.setGranter (Referent.granterReferredTo (PendingTrigger.delayed pending) (Right (PendingTrigger.ability pending))) (Binding.setThisAbility abilId (Binding.setPlacedSourceCopy placedSource (Binding.setYou controller (Binding.setTriggerSource srcId (Map.unionWith Binding.mergeBinding (Target.stampDefendingPlayers srcId slots chosen g (Binding.setDivisions divisions (Binding.fromChoices chosen enteredX chosenModes))) (PendingTrigger.bindings pending))))))}) abilId (GameState.objects g)})
              -- CR 601.2c through CR 603.3d, which CR 702.21a's ward watches.
              -- Raised only on an announcement the joint check accepted, so a
              -- re-asked answer never made anything a target.
              announced <- State.get
              Event.becameTarget announced abilId StackObjectKind.TriggeredAbility controller Nothing (Target.playerChose slots chosen) chosen
              Event.selectedAtRandom announced (Target.drewTargets slots seats chosen)
              -- CR 700.13: putting it on the stack may be a crime.
              Event.committedCrime announced abilId controller chosen
              -- CR 603.3: what TriggerCondition.PutOntoStack watches.
              -- placeSourceless records none: no inherent ability targets, and
              -- the one printing, Grip of Chaos, asks for a single target.
              State.modify' (Event.recordEvent (GameEvent.AbilityPutOntoStack (AbilityPutOntoStack.MkAbilityPutOntoStack controller abilId (Maybe.isJust (PendingTrigger.audience pending)))))
