{-# LANGUAGE Safe #-}

module Parun.Types.TurnScope where

import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 102.1 / 109.5: whose turn a phase-scoped ability means: "each" is
-- @Relative AnyPlayer@ and "your" @Relative You@.
--
-- Each reader supplies the "you": a triggered ability's controller when it
-- triggered (CR 603.3a), an activated one's activator (CR 602.2). "The next end
-- step" is AnyPlayer, its once-ness coming from the delayed store (CR 603.7b).
data TurnScope
  = -- | CR 102.1: the turn of a player the reference names.
    PlayersTurn PlayerRef.PlayerRef
  | -- | CR 103.8: the game's first turn, whoever takes it.
    FirstTurnOfGame
  deriving (Eq, Ord, Show)
