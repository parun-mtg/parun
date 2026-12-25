{-# LANGUAGE Safe #-}

-- CR 603.8 / 603.4 / 611.2b / 611.3a: is this Condition currently true? The
-- only module that may evaluate a Parun.Types.Condition -- the standing
-- Parun.Engine.Expiry has over Parun.Types.Expiry and Parun.Engine.Projection over
-- Modification.
--
-- Total, so it must collapse the Maybe its two inputs carry: a quantity with no
-- answer on EITHER side makes the condition FALSE. That is an unfilled slot (CR
-- 608.2b) or an object gone with nothing known of it, not a number. An object's
-- missing power or toughness (CR 208.3) is CR 107.2's 0 instead, which Compares
-- asks the Measure arm for (Filter.zeroMissingPowerToughness; One with the Stars'
-- ruling of 2020-01-24).
--
-- The VIEW is the caller's, and picking it is a rules decision rather than a
-- detail. Three answers, one per kind of question:
--
--   * CR 603.4's intervening "if" asks about objects that may no longer exist --
--     the source of a leaves-the-battlefield ability, or the entrant rule
--     702.100a's clause is about -- so Event.interveningHolds and both arms of
--     Parun.Engine.Stack's CR 608.2a re-check (the object-borne one and the
--     inherent one) pass Projection.viewWithLastKnownAnywhere, which owes CR
--     608.2h to every id it is aimed at rather than to one. Nothing here can
--     compensate for the wrong view -- an object read as an empty one simply
--     answers False.
--   * CR 604.7 settles a static ability's "as long as" clause the other way: it
--     "can't use an object's last known information", so
--     Projection.conditionHolds passes a live Projection.viewAdmitting --
--     bounded rather than full, which is a layer question rather than a last-known one.
--   * CR 702.178a's max speed gate is the same static-ability genre and gets a
--     different answer again: Projection.abilitiesGiven asks it OVER the finished
--     projection rather than inside the fold, so there is no layer to bound
--     against and it passes Projection.fullView.
module Parun.Engine.Condition where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Map.Strict as Map
import qualified Data.Monoid as Monoid
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.NumberClass as NumberClass
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TriggerCondition as TriggerCondition

-- CR 113.7: the source slot names the condition's source where nothing bound
-- it (Count.withSourceSlot), so a static's "as long as its controller ..."
-- reads the Aura's host as its layer effect does. The predators-gambit
-- scenarios prove it.
holds :: Count.ViewOf -> Filter.Context -> GameState.GameState -> ObjectId.ObjectId -> Condition.Type.Condition -> Bool
holds viewOf context gs oid condition =
  let evaluate = Quantity.evaluate viewOf (Count.withSourceSlot context) {Filter.zeroMissingPowerToughness = True} gs oid
   in case condition of
        -- Both sides are evaluated against `oid` and with the same view, so a
        -- Quantity.Measure on either side reads the same object and a Quantity.Count on
        -- either side sweeps the same board. Only the Comparison is oriented.
        Condition.Type.Compares c ->
          case (evaluate (Compares.measured c), evaluate (Compares.threshold c)) of
            (Just n, Just t) -> Filter.compares (Compares.comparison c) n t
            _ -> False
        -- Each disjunct collapses its own unanswerable quantities to False, so an
        -- empty list is False and a disjunct reading a slot nothing filled cannot
        -- poison the ones beside it.
        Condition.Type.Any conditions -> Foldable.any (holds viewOf context gs oid) conditions
        -- Each conjunct collapses its own unanswerable quantities to False, so a
        -- conjunct nothing could evaluate makes the whole conjunction False rather
        -- than leaving it undetermined -- the same conservative reading the header
        -- gives one comparison. An empty list is True, the fold's unit.
        Condition.Type.All conditions -> Foldable.all (holds viewOf context gs oid) conditions
        -- CR 500.1's window by containment, and CR 109.5's "your" as the
        -- context's perspective: the reader's two conjuncts
        -- (Parun.Engine.ActivationRestriction's DuringPhase arm). With no
        -- perspective only a scope naming no player can hold.
        Condition.Type.During (DuringPhase.MkDuringPhase window scope) ->
          maybe
            (Turn.perspectiveFree scope && Foldable.any (Turn.inWindow window . snd) (Turn.runningTurns gs))
            (Turn.duringRunningTurn (Count.scopePlayers viewOf context gs) gs (Just window) scope)
            (Filter.perspective context)
        -- An unanswerable quantity is False, as for one comparison.
        Condition.Type.IsNumber kind measured -> maybe False (isNumber kind) (evaluate measured)

-- The condition with each test reading a slot in `slots` answered yes, the rest
-- left to ask. A condition holds no negation, so it then holds exactly where
-- some answer to those tests would have it hold.
-- Production.producingRoutesOfGiven asks CR 106.7's question this way.
assumingMet :: Set.Set SlotName.SlotName -> Condition.Type.Condition -> Condition.Type.Condition
assumingMet slots condition =
  let met quantities = if Foldable.all (Set.disjoint slots . QuantitySlot.allSlots) quantities then condition else Condition.Type.All []
   in case condition of
        Condition.Type.Compares c -> met [Compares.measured c, Compares.threshold c]
        Condition.Type.Any conditions -> Condition.Type.Any (fmap (assumingMet slots) conditions)
        Condition.Type.All conditions -> Condition.Type.All (fmap (assumingMet slots) conditions)
        Condition.Type.During _ -> condition
        Condition.Type.IsNumber _ measured -> met [measured]

-- CR 607.5a: does the condition count by a choice the context's source never
-- made (Filter.readsUndefinedChoice)? A state trigger's then never triggers.
readsUndefinedChoice :: Filter.Context -> Condition.Type.Condition -> Bool
readsUndefinedChoice context =
  let any_ f = Const.Const . Monoid.Any . f
      quantityReads quantity =
        Monoid.getAny
          ( Const.getConst
              ( Children.quantityChildren
                  (Children.descendingQuantities (any_ quantityReads)) {Children.nest = any_ (Filter.readsUndefinedChoice context)}
                  quantity
              )
          )
      visitors = Children.conditionLeaves {Children.conditionQuantity = any_ quantityReads, Children.conditionNested = any_ (readsUndefinedChoice context)}
   in Monoid.getAny . Const.getConst . Children.conditionChildren visitors

-- Is the number of this kind? Primality by trial division, since a game's
-- numbers are small; zero is even (Parun.Types.Parity).
isNumber :: NumberClass.NumberClass -> Integer -> Bool
isNumber kind n = case kind of
  NumberClass.Prime -> n >= 2 && Foldable.all (\d -> mod n d /= 0) (takeWhile (\d -> d * d <= n) [2 ..])
  NumberClass.OfParity Parity.Even -> even n
  NumberClass.OfParity Parity.Odd -> odd n
  NumberClass.Exactly m -> n == toInteger m

-- CR 603.4: the amounts a triggered ability's intervening "if" may read: those
-- its event bound (Verrak, Warped Sengir's life paid), and CR 107.3m's X off
-- the spell that became its source. Seeded into Filter.Context's boundAmounts by
-- CR 603.4's gather-time check (Parun.Engine.Event.Trigger.interveningHolds) and CR 608.2a's
-- re-check (Parun.Engine.Stack.interveningStillHolds) alike, which is what keeps
-- the two from disagreeing.
--
-- CASED ON THE TRIGGER'S CONDITION, rule 107.3m's own boundary and the one
-- Parun.Engine.Engine.placeBorne already draws for CR 601.2c's target count: an
-- enters-the-battlefield ability reads the spell's X, "although the value of X for
-- that permanent is 0", so every other ability of the same permanent keeps reading
-- nothing.
--
-- The CHANNEL is boundAmounts rather than the object, for the reason
-- Parun.Engine.Quantity's InSlot arm gives: CR 400.7 mints the permanent with no
-- bindings, so the announcement is off-object here. Object.announcedX is where it
-- landed instead (Parun.Engine.Event.Core.changeZoneAttaching).
--
-- ZERO and not an absent key where the permanent carries none -- a token copy, or
-- one an effect put onto the battlefield -- which is rule 107.3m's own number and
-- Game.announcedXOf's answer for the replacement half of the same keyword.
-- An absent key would leave the comparison unanswerable, which Condition.holds
-- reads as False; that agrees for "5 or more" and would not for a clause naming a
-- smaller threshold.
--
-- data/scenarios/entry-replacement's cr-702-156a pair is what proves it: CR
-- 702.156a's "if X is 5 or more" is the one condition in the pool that reads
-- this.
interveningAmounts :: Map.Map SlotName.SlotName Binding.Type.Binding -> TriggerCondition.TriggerCondition -> ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName Integer
interveningAmounts bindings condition oid gs =
  let amounts = Map.mapMaybe Binding.Type.amount bindings
   in case condition of
        TriggerCondition.Enters (EntersTrigger.MkEntersTrigger ActingPermanent.Self _ _ _) ->
          Map.insert Binding.variableX (toInteger (Game.announcedXOf oid gs)) amounts
        _ -> amounts

-- CR 611.2b: the condition with every slot-reading PlayerRef inside it baked to
-- the seat or object the resolution's chosen recipients name (Quantity.bakeBound,
-- which carries the argument). Applied where a stored condition outlives its
-- resolution -- Parun.Engine.Expiry.arm as a "for as long as" duration begins, and
-- a granted play permission's condition -- and nowhere else: a condition a STATIC
-- ability states (CR 611.3a) is re-derived every projection with no resolution
-- behind it, and an intervening "if" (CR 603.4) is read while the bindings are
-- still reachable.
bakeBound :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Condition.Type.Condition -> Condition.Type.Condition
bakeBound targets condition = case condition of
  Condition.Type.Compares c ->
    let players = Binding.playersIn targets
        objects = Binding.objectsIn targets
     in Condition.Type.Compares
          c
            { Compares.measured = Quantity.bakeBound players objects (Compares.measured c),
              Compares.threshold = Quantity.bakeBound players objects (Compares.threshold c)
            }
  Condition.Type.Any conditions -> Condition.Type.Any (fmap (bakeBound targets) conditions)
  Condition.Type.All conditions -> Condition.Type.All (fmap (bakeBound targets) conditions)
  Condition.Type.During _ -> condition
  Condition.Type.IsNumber kind measured ->
    Condition.Type.IsNumber kind (Quantity.bakeBound (Binding.playersIn targets) (Binding.objectsIn targets) measured)

-- The condition read for ONE affected player: every PlayerRef.Candidate inside
-- it substituted by that seat (Quantity.forCandidate). Angelic Arbiter's "each
-- opponent who cast a spell this turn" is a player static ability's condition
-- asked once per player it would affect (Parun.Engine.PlayerEffect.printedRows).
forCandidate :: PlayerId.PlayerId -> Condition.Type.Condition -> Condition.Type.Condition
forCandidate pid condition = case condition of
  Condition.Type.Compares c ->
    Condition.Type.Compares
      c
        { Compares.measured = Quantity.forCandidate pid (Compares.measured c),
          Compares.threshold = Quantity.forCandidate pid (Compares.threshold c)
        }
  Condition.Type.Any conditions -> Condition.Type.Any (fmap (forCandidate pid) conditions)
  Condition.Type.All conditions -> Condition.Type.All (fmap (forCandidate pid) conditions)
  Condition.Type.During _ -> condition
  Condition.Type.IsNumber kind measured -> Condition.Type.IsNumber kind (Quantity.forCandidate pid measured)
