{-# LANGUAGE Safe #-}

module Parun.Types.ControlDuration where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 724: how long one player's control of another lasts.
--
-- On Parun.Types.PlayerControl rather than on the opcode that installs it,
-- because each expiry is asked of the STATE and cannot see the effect that
-- wrote the row.
data ControlDuration
  = -- | CR 724.1: the whole of the controlled player's turn (Mindslaver).
    UntilTurnEnds
  | -- | CR 500.5: the whole of one of the controlled player's combat phases
    -- (Secret of Bloodbending).
    UntilCombatEnds
  | -- | CR 724.2: until the object that installed it finishes resolving (Word of
    -- Command).
    UntilResolutionEnds
  | -- | CR 724.2: only while the object resolves, and dormant until then (Word
    -- of Command's forced spell).
    WhileResolving ObjectId.ObjectId
  | -- | CR 724.2: while the controlled player searches their library (Opposition
    -- Agent), installed and lifted by the search itself.
    WhileSearching
  deriving (Eq, Ord, Show)
