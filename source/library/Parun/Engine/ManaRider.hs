{-# LANGUAGE Safe #-}

-- | The interpreter for CR 106.6's additional effects
-- (Parun.Types.ManaRiderEffect), kept in a module of its own so that the sites
-- that ASK a rider's question never learn its arms --
-- Parun.Engine.PlayerEffect.cantBeCountered's arrangement, and for its reason.
--
-- Below Parun.Engine.Event.Core deliberately: Parun.Engine.Mana, the module that
-- STAMPS a rider onto a unit, imports Event, so the reader cannot live there.
module Parun.Engine.ManaRider where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StoredEffects as StoredEffects

-- | CR 106.6 through CR 101.2: does a rider on the mana that PAID for this
-- object stop it from being countered (Boseiju, Who Shelters All)? ANY unit
-- suffices (CR 106.6a).
--
-- Read off CR 400.7d's record (Parun.Types.Object.manaSpent) rather than a
-- stored effect per unit, as `granted` below does. The two agree because this
-- rider has no observer but Parun.Engine.Event.Counterspell.counterOne, and CR
-- 601.2h's payment writes the record before the spell becomes cast.
uncounterable :: ObjectId.ObjectId -> GameState.GameState -> Bool
uncounterable oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just object ->
    let stops rider = case ManaRider.effect rider of
          ManaRiderEffect.CantBeCountered -> matchesCondition oid gs rider
          ManaRiderEffect.GainsKeyword {} -> False
          ManaRiderEffect.EntersWithCounters {} -> False
     in Foldable.any (maybe False stops . ManaUnit.rider) (Mana.unwrap (Object.manaSpent object))

-- | CR 106.6a: the CR 611.2 effects that spending mana creates, one per
-- matching UNIT and each with its own timestamp (CR 613.7). An
-- EntersWithCounters rider takes the same road as a CR 614.1d replacement row
-- instead: two Guildmages' Forum mana give two counters.
--
-- The effect names the paid-for object as CR 611.2c's fixed set of one and
-- rides CR 400.7a onto the permanent that spell becomes
-- (Parun.Engine.Event.Carry.carryOver), or CR 702.140f onto the permanent a
-- mutating spell merges with (Parun.Engine.Event.Carry.referTo). The Generator
-- Servant scenarios under data/scenarios/mana-source/ and
-- data/scenarios/mutate/ prove both.
--
-- `source` is the object being paid for and not the mana's own source, which
-- Parun.Types.ManaUnit does not carry. Nothing here reads it: an AtCleanup or
-- Never expiry consults no source, nor does an Affected.TheseObjects set.
--
-- CantBeCountered does NOT come this way; `uncounterable` above says why.
granted :: ObjectId.ObjectId -> Mana.Mana -> GameState.GameState -> GameState.GameState
granted oid spent gs =
  let grantOf unit = do
        rider <- ManaUnit.rider unit
        grant <- case ManaRider.effect rider of
          ManaRiderEffect.CantBeCountered -> Nothing
          ManaRiderEffect.GainsKeyword keyword duration -> Just (Left (keyword, duration))
          ManaRiderEffect.EntersWithCounters counters -> Just (Right counters)
        Monad.guard (matchesCondition oid gs rider)
        pure grant
      mint g = either (mintGrant g) (mintEntry g)
      -- CR 614.1d / 614.12: one floating EntryR row naming the spell, which
      -- Parun.Engine.Event.Carry.reenter follows onto the permanent it becomes, as
      -- Parun.Engine.Cast.installPermissionEntry's does. A spell that never
      -- enters (countered, or a mutating spell merging, CR 702.140c) leaves the
      -- row unread. No controller is mintGrant's unreachable case below.
      mintEntry g counters = case Projection.controllerOf oid g of
        Nothing -> g
        Just controller -> snd (Replacement.replacementRow oid controller Binding.castSpell oid (Replacement.entryRewriting Binding.castSpell (EntryRewrite.WithCounters counters)) g)
      mintGrant g (keyword, duration) = case Projection.controllerOf oid g of
        -- No controller is no CR 109.5 "you" to arm a duration against.
        -- Unreachable on this road -- the paid-for object is on the stack, and
        -- controllerOf falls back to its owner -- and written out because arm is
        -- total over Duration.
        Nothing -> g
        Just controller -> case Expiry.arm Nothing Map.empty controller oid duration g of
          -- A duration that reads a slot does not arm: the payment binds none,
          -- and no printed rider names one.
          Nothing -> g
          Just expiry ->
            let (ts, g1) = Game.freshTimestamp g
                effect =
                  ContinuousEffect.MkContinuousEffect
                    { ContinuousEffect.source = oid,
                      ContinuousEffect.timestamp = ts,
                      ContinuousEffect.expiry = expiry,
                      ContinuousEffect.modification = Modification.GainKeyword keyword,
                      ContinuousEffect.textBoxes = Nothing,
                      ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
                    }
             in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = effect : StoredEffects.continuousEffects (GameState.stored g1)}}
   in Foldable.foldl' mint gs (Maybe.mapMaybe grantOf (Mana.unwrap spent))

-- Both roads' shared half: does this rider's printed "if that mana is spent on
-- ..." clause hold of the object the mana paid for?
matchesCondition :: ObjectId.ObjectId -> GameState.GameState -> ManaRider.ManaRider -> Bool
matchesCondition oid gs rider = spentOnMatches (Projection.controllerOf oid gs) oid gs (ManaRider.condition rider)

-- | Does a clause about the object mana was spent on hold of it -- a rider's
-- condition, or the spells a Parun.Types.SpendTrigger watches?
--
-- Matched against the object's own view under `you`'s perspective: the object's
-- CONTROLLER for a rider, the spend trigger's controller for a spend trigger
-- (CR 603.7e). The clause names no source and binds no slot. Framed by that
-- player's commanders (Path of Ancestry), on the board the caller hands over: a
-- rider's as the payment is recorded (CR 601.2h), a spend trigger's as the
-- spell becomes cast (CR 601.2i).
spentOnMatches :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Type.Filter Keyword.Keyword -> Bool
spentOnMatches you oid gs =
  Filter.matches
    (Projection.framedByCommanders gs (Filter.contextIn gs you Nothing))
    (Projection.viewOfObject oid gs)
