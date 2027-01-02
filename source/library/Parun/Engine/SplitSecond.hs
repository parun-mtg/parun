{-# LANGUAGE Safe #-}

-- CR 702.61: split second, a rules-modifying continuous effect (CR 611.1's
-- third clause) rather than an ability object, so nothing is minted from it.
-- Gathered LIVE on every read and never captured, so the spell leaving the
-- stack lifts the restriction.
module Parun.Engine.SplitSecond where

import qualified Data.Foldable as Foldable
import qualified Data.Map as Map
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Source as Source

-- CR 702.61a. The restriction reaches the split-second spell's controller too.
--
-- Read off the CR 613 PROJECTION, so a spell that was GRANTED split second is
-- seen, by its own ability (Molten Disaster, CR 113.6) or by another
-- permanent's (Parun.SplitSecondSpec's "granted by another permanent" group),
-- and one cast face down has none (CR 708.4, 708.2a). An activated ability has
-- it where the keyword stating the ability says so (Keyword.statesSplitSecond).
inForce :: GameState.GameState -> Bool
inForce gs =
  let -- One gather for every object on the stack rather than one apiece: a stack
      -- of many triggers asks this for every legal-action menu.
      projected = Projection.projectFrom (Projection.gather gs)
      onStack oid = Map.member Keyword.SplitSecond (PC.keywords (projected oid gs)) || stated oid
      stated oid = case fmap Object.source (Game.lookupObject oid gs) of
        Just (Source.OfAbility activated) -> Foldable.any Keyword.Engine.statesSplitSecond (ActivatedAbility.keyword (ActivatedAbilitySource.ability activated))
        _ -> False
   in Foldable.any onStack (Game.allStacks gs)
