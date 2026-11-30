{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.MulliganDecision where

import qualified Data.Data as Data

-- | CR 103.5: a player's per-round mulligan declaration. A sum type, not a Bool.
data MulliganDecision
  = Mulligan
  | Keep
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
