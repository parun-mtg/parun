{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.AttachDirection where

import qualified Data.Data as Data

-- | CR 701.3a / 701.3d: whether a link was made or broken.
data AttachDirection
  = -- | CR 701.3a: "becomes attached".
    Attaches
  | -- | CR 701.3d: "becomes unattached".
    Unattaches
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
