{-# LANGUAGE Safe #-}

module Parun.Types.LandedThrow where

import qualified Parun.Types.Game as Game
import qualified Parun.Types.ThrownBeside as ThrownBeside

-- | Coins or dice that have landed and are not yet settled, what is left taken
-- apart into steps so that throws made at once (CR 608.2f) each take a step
-- before any takes the next (Parun.Engine.Throwing.together).
data LandedThrow a = MkLandedThrow
  { -- | The thrower and what the coins or dice show now.
    showing :: ThrownBeside.ThrownBeside,
    -- | CR 706.2b's first step and its coin twin: offer to throw each again
    -- until no offer is left, answering whether one was taken.
    offers :: Game.Game (Bool, LandedThrow a),
    -- | Choose what is kept (Krark's Thumb, CR 706.4) and ignored (CR 706.6);
    -- then, within, CR 706.2b's second step, the events and the answer.
    keep :: Game.Game (ThrownBeside.ThrownBeside, Game.Game (ThrownBeside.ThrownBeside, a))
  }

-- | A throw whose answer is then acted on, as its last step.
finishing :: (a -> Game.Game b) -> LandedThrow a -> LandedThrow b
finishing act throw =
  MkLandedThrow
    { showing = showing throw,
      offers = fmap (fmap (finishing act)) (offers throw),
      keep = fmap (fmap (>>= traverse act)) (keep throw)
    }
