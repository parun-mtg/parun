{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Hop where

import qualified Data.Data as Data

-- | Which object a Parun.Types.PlayerRef.HolderOfBound or a
-- Parun.Types.Filter.ControllerRelatesToBound reads its player from: the one its
-- slot names, or the permanent that one is attached to.
data Hop
  = -- | The object the slot names.
    Itself
  | -- | CR 303.4b / 301.5a: the object it is attached to.
    Host
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
