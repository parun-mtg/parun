{-# LANGUAGE Safe #-}

module Parun.Types.SuspendCounters where

import qualified Numeric.Natural as Natural

-- | CR 702.62a's N in "Suspend N--[cost]": how many time counters the special
-- action exiles the card with.
--
-- TWO ARMS because on some printings the N and the {X} in the cost beside it
-- are the same letter (Benalish Commander), which the player chooses
-- immediately before paying (CR 107.3d, CR 107.3i).
data SuspendCounters
  = -- | CR 702.62a's printed numeral (Rift Bolt's "Suspend 1--{R}").
    Literal Natural.Natural
  | -- | CR 107.3d's chosen X, whose payload is the LEAST value the card's own
    -- words allow -- 1 under "X can't be 0", which CR 101.1 lets override rule
    -- 107.3d's otherwise free choice and CR 101.2 gives its direction.
    Variable Natural.Natural
  deriving (Eq, Ord, Show)

-- | The floor CR 107.3d's announcement may not go under. Zero where the N is a
-- numeral, which declares no X at all -- so this is the value
-- Parun.Engine.Suspend prices the special action at before anything is announced,
-- CR 601.2b's X=0 floor one rule over.
leastX :: SuspendCounters -> Natural.Natural
leastX counters = case counters of
  Literal _ -> 0
  Variable n -> n
