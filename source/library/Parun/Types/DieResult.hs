{-# LANGUAGE Safe #-}

module Parun.Types.DieResult where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.RollCause as RollCause
import qualified Parun.Types.RollReading as RollReading

-- | CR 706.2: one number a die roll came out as, which number it is and the
-- kind of die, beside the player the `player` parameter names: the roller on an
-- event, a relation to CR 109.5's "you" on Parun.Types.RollTrigger.
data DieResult player = MkDieResult
  { roller :: player,
    -- | CR 706.1a: the N of the die rolled.
    sides :: Natural.Natural,
    result :: Natural.Natural,
    reading :: RollReading.RollReading,
    -- | Its place among its roller's dice this turn, a rerolled die once; a FinalResult alone has one.
    nth :: Maybe Natural.Natural,
    -- | CR 706.1: what told its roller to roll it; a FinalResult alone has one. Nothing for a cost,
    -- a mana ability or a static ability.
    cause :: !(Maybe RollCause.RollCause)
  }
  deriving (Eq, Ord, Show)
