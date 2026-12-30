{-# LANGUAGE Safe #-}

-- CR 701.35: detain.
--
-- Parun.Engine.CombatRestriction answers CR 701.35a's first two clauses and the
-- third is split across the two activation gates
-- (Parun.Engine.Activatable.activatableGiven for CR 602.2, Parun.Engine.Cost's
-- manaActivations for CR 605.3a's mana windows): it has no carve-out for mana
-- abilities, unlike CR 702.61b's split second.
--
-- CR 613.11's axis rather than the layer system's, so Parun.Engine.Projection
-- never sees it.
module Parun.Engine.Detain where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- CR 701.35a. `until_` is the controller of the detaining spell or ability (CR
-- 109.5's "you"), resolved once here, since the sweep that ends this has no
-- resolution left to read it off.
--
-- An addition rather than an assignment: a permanent two players have detained
-- stays detained until both of their next turns have come.
detain :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
detain until_ oid gs =
  gs
    { GameState.objects =
        Map.adjust
          (\o -> o {Object.detainedUntil = Set.insert until_ (Object.detainedUntil o)})
          oid
          (GameState.objects gs)
    }

detained :: ObjectId.ObjectId -> GameState.GameState -> Bool
detained oid gs = maybe False (not . Set.null . Object.detainedUntil) (Map.lookup oid (GameState.objects gs))
