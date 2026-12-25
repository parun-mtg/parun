{-# LANGUAGE Safe #-}

module Parun.Types.ChosenSubtype where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Subtype as Subtype

-- | CR 607.2d: a subtype chosen for an object, and the player who chose it.
data ChosenSubtype = MkChosenSubtype
  { chooser :: PlayerId.PlayerId,
    subtype :: Subtype.Subtype
  }
  deriving (Eq, Ord, Show)
