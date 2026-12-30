{-# LANGUAGE Safe #-}

module Parun.Types.PlaneswalkRewrite where

import qualified Data.Sequence as Seq

-- | CR 701.31b / 614.1a: how a replacement rewrites a planeswalk.
data PlaneswalkRewrite effect
  = -- | Look at the planar deck's top two, bottom one, then planeswalk after all (Susan Foreman).
    ArrangeTopTwo
  | -- | The planeswalk does not happen, and these effects do.
    RunEffects (Seq.Seq effect)
  deriving (Eq, Ord, Show)
