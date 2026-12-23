{-# LANGUAGE Safe #-}

-- CR 611.2b: the "for as long as" durations stated by the spells and abilities
-- still waiting to resolve. One that ends while its spell or ability waits never
-- applies, though its condition holds again by the resolution, so each is
-- followed from the stack on (Snapshots.waitingPeriods) and
-- Parun.Engine.Expiry.arm reads the answer.
module Parun.Engine.WaitingPeriod where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.WaitingPeriod as WaitingPeriod

-- CR 611.2b: every waiting duration's period brought up to the board as it
-- stands. Run wherever Parun.Engine.Expiry.sweepConditional is, and after it, so
-- control an ended effect hands back is read. `resolving` is that function's:
-- the resolution under way, inside which an ended duration may begin again.
--
-- An object off the stack is forgotten. A copy is an object of its own (CR
-- 707.10), so its periods start with it.
sample :: Maybe ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
sample resolving gs =
  let before = Snapshots.waitingPeriods (GameState.snapshots gs)
      waiting = Set.toList (Set.fromList (Foldable.toList resolving <> Foldable.toList (Game.allStacks gs)))
      periods oid = Map.mapMaybe id (Map.fromList (fmap (\(condition, holds) -> (condition, advance (resolving == Just oid) holds (Map.lookup condition =<< Map.lookup oid before))) (conditionsOf oid gs)))
      after = Map.filter (not . Map.null) (Map.fromList (fmap (\oid -> (oid, periods oid)) waiting))
   in if after == before
        then gs
        else gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.waitingPeriods = after}}

-- One period, given whether its own resolution is under way and whether its
-- condition holds now. The `own` arm is CR 611.2b's "doesn't begin again during
-- that spell or ability's resolution"; no printed card reaches it.
advance :: Bool -> Bool -> Maybe WaitingPeriod.WaitingPeriod -> Maybe WaitingPeriod.WaitingPeriod
advance own holds period = case (holds, period) of
  (True, Nothing) -> Just WaitingPeriod.Running
  (True, Just WaitingPeriod.Ended) | not own -> Just WaitingPeriod.Resumed
  (True, Just _) -> period
  (False, Nothing) -> Nothing
  (False, Just _) -> Just WaitingPeriod.Ended

-- The "for as long as" conditions an object on the stack states in its chosen
-- modes, baked as Parun.Engine.Expiry.arm will bake them, each with whether it
-- holds now.
conditionsOf :: ObjectId.ObjectId -> GameState.GameState -> [(Condition.Type.Condition, Bool)]
conditionsOf oid gs = Maybe.fromMaybe [] $ do
  obj <- Game.lookupObject oid gs
  let modes = modesOf obj oid gs
      targets = Binding.targetsOf (Object.bindings obj)
      printed = Map.unions (fmap (uncurry Modal.modeInstanceTargetSlots) modes)
      stated (mi, mode) = fmap (Condition.bakeBound (Modal.instanceView printed mi (Mode.targetSlots mode) targets)) (followed (foldMap (Foldable.toList . Clause.effects) (Mode.clauses mode)))
      source = Maybe.fromMaybe oid (Game.abilitySourceOf oid gs)
      -- CR 113.8: an ability's controller is stamped at its creation; a spell's
      -- is read live (CR 405.4).
      controller = case Slots.resolvingKind oid gs of
        StackObjectKind.Spell -> Maybe.fromMaybe (Projection.defaultControllerOf obj) (Projection.controllerOf oid gs)
        _ -> Object.owner obj
  pure (fmap (\condition -> (condition, Expiry.conditionHolds controller source condition gs)) (foldMap stated modes))

-- The modes chosen for an object on the stack: a spell's as projected, an
-- ability's off its own modal, as each will resolve.
modesOf :: Object.Object -> ObjectId.ObjectId -> GameState.GameState -> [(ModeInstance.ModeInstance, Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card))]
modesOf obj oid gs =
  let ofModal = Modal.chosenModes (Binding.modesOf (Object.bindings obj))
   in case Object.source obj of
        Source.OfAbility a -> ofModal (ActivatedAbility.modal (ActivatedAbilitySource.ability a))
        Source.OfTrigger t -> ofModal (TriggeredAbility.modal (TriggeredAbilitySource.ability t))
        Source.OfInherentTrigger t -> ofModal (TriggeredAbility.modal (InherentTriggerSource.ability t))
        _ -> Slots.modesOf oid gs

-- The conditions of the "for as long as" durations a mode's instructions state,
-- less each that measures an object an instruction ahead of it names: "Tap
-- target permanent. ... for as long as it remains tapped" (Braided Net) starts
-- with that instruction, not before it
-- (docs/decisions/when-a-for-as-long-as-duration-starts-while-its-ability-waits.md).
followed :: [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> [Condition.Type.Condition]
followed =
  let step named effect =
        ( Set.union named (Map.keysSet (Slots.slotsOf effect)),
          filter (Set.disjoint named . Map.keysSet . Slots.conditionSlots) (durationConditions effect)
        )
   in Foldable.fold . snd . Traversable.mapAccumL step Set.empty

-- Every condition a duration of this effect holds, a nested instruction's
-- included.
durationConditions :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card) -> [Condition.Type.Condition]
durationConditions =
  Const.getConst
    . Children.effectChildren
      Children.effectLeaves
        { Children.onEffect = Const.Const . durationConditions,
          Children.onDuration = Const.Const . Const.getConst . Children.durationChildren Children.durationLeaves {Children.durationCondition = \condition -> Const.Const [condition]}
        }
