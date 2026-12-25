{-# LANGUAGE Safe #-}

module Parun.Types.CrownHeld where

import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SoleDesignation as SoleDesignation

-- | CR 726.1 / 727.1: whether a player holds a designation, or held it as the
-- turn began.
data CrownHeld = MkCrownHeld
  { crown :: SoleDesignation.SoleDesignation,
    player :: PlayerRef.PlayerRef,
    moment :: CrownMoment.CrownMoment
  }
  deriving (Eq, Ord, Show)
