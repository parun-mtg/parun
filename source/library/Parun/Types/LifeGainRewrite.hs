{-# LANGUAGE Safe #-}

module Parun.Types.LifeGainRewrite where

import qualified Parun.Types.Scaling as Scaling

-- | CR 614.1a: how a replacement rewrites a would-gain-life event.
data LifeGainRewrite
  = -- | The gain is resized (Boon Reflection).
    Scaled Scaling.Scaling
  | -- | CR 614.6: the gain never happens, and the player draws that many cards.
    DrawInstead
  | -- | CR 614.6 / 119.3: the gain never happens, and the player loses that much life.
    LoseInstead
  deriving (Eq, Ord, Show)
