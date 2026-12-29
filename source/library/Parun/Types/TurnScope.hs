{-# LANGUAGE Safe #-}

module Parun.Types.TurnScope where

import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 102.1 / 109.5: whose turn a phase-scoped ability means. "At the
-- beginning of EACH end step" is @Relative AnyPlayer@, "YOUR upkeep" is
-- @Relative You@, and "enchanted creature's controller" a reference read from
-- the reader's source.
--
-- A relation names no player, so each READER supplies its own: for a triggered
-- ability the controller when it triggered (CR 603.3a); for an activated one,
-- the CR 602.2 activator. A relation is judged between that seat and the active
-- player directly (Parun.Engine.Turn.turnScopeAdmits), so CR 801's range cuts
-- no turn.
--
-- A CR 603.7 delayed ability keyed to "the NEXT end step" is @Relative
-- AnyPlayer@: its once-ness comes from the delayed store (CR 603.7b), never
-- from the scope.
data TurnScope
  = -- | CR 102.1: the turn of a player the reference names.
    PlayersTurn PlayerRef.PlayerRef
  | -- | CR 103.8: the game's first turn, whoever takes it ("the first upkeep of the game", Two Streams Facility).
    FirstTurnOfGame
  deriving (Eq, Ord, Show)
