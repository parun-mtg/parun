{-# LANGUAGE Safe #-}

module Parun.Types.SoleDesignation where

import qualified Parun.Types.Crown as Crown

-- | A designation only one player at a time has, as something asks who holds it
-- (CR 726.3, 727.3). Wider than Parun.Types.Crown, which is what a player can
-- become: the initiative is taken, under CR 727's own abilities.
data SoleDesignation
  = -- | CR 726.1: a crown.
    Crown Crown.Crown
  | -- | CR 727.1: the initiative.
    Initiative
  deriving (Eq, Ord, Show)
