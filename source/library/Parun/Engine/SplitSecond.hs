{-# LANGUAGE Safe #-}

-- CR 702.61: split second, a rules-modifying continuous effect (CR 611.1's
-- third clause) rather than an ability object, so nothing is minted from it.
--
-- Its own module because Parun.Engine.Cast (CR 601.3) and Parun.Engine.Activate
-- (CR 602.5) both ask it and neither imports the other.
--
-- Gathered LIVE on every read and never captured, so the spell leaving the
-- stack lifts the restriction.
module Parun.Engine.SplitSecond where

import qualified Data.Foldable as Foldable
import qualified Data.Map as Map
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ProjectedCharacteristics as PC

-- CR 702.61a: is a spell with split second on the stack right now?
--
-- Membership and never a tally: multiple instances are redundant (CR 702.61c).
--
-- No player is named: the restriction reaches the split-second spell's
-- controller too.
--
-- Read off the CR 613 PROJECTION, so a spell that was GRANTED split second is
-- seen, by its own ability (Molten Disaster, CR 113.6) or by another
-- permanent's (Parun.SplitSecondSpec's "granted by another permanent" group). A
-- spell cast face down is measured by CR 708.4 against CR 708.2a's no-text
-- characteristics, which the projection seeds from Game.faceOf and so answers
-- unchanged.
inForce :: GameState.GameState -> Bool
inForce gs =
  let -- One gather for every object on the stack rather than one apiece: a stack
      -- of many triggers asked this for every legal-action menu; see #11541.
      projected = Projection.projectFrom (Projection.gather gs)
      onStack oid = Map.member Keyword.SplitSecond (PC.keywords (projected oid gs))
   in Foldable.any onStack (Game.allStacks gs)
