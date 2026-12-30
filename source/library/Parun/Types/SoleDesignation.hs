{-# LANGUAGE Safe #-}

module Parun.Types.SoleDesignation where

import qualified Parun.Types.Crown as Crown

-- | A designation only one player at a time has (CR 726.3, 727.3).
data SoleDesignation
  = -- | CR 726.1: a crown.
    Crown Crown.Crown
  | -- | CR 727.1: the initiative.
    Initiative
  deriving (Eq, Ord, Show)
