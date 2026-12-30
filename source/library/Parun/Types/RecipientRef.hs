{-# LANGUAGE Safe #-}

module Parun.Types.RecipientRef where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The players or the permanents a resolving instruction names, by the refs a
-- resolution reads (CR 508.1b, CR 115.7b).
data RecipientRef
  = -- | CR 115.1: the players a ref names.
    Players PlayerRef.PlayerRef
  | -- | CR 115.1: the permanents a ref names.
    Permanents ObjectRef.ObjectRef
  deriving (Eq, Ord, Show)
