{-# LANGUAGE Safe #-}

module Parun.Types.CreateEmblem where

import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 114.2's "[Player] gets an emblem with [ability]": who gets it, and the
-- card its abilities ride on.
data CreateEmblem card = MkCreateEmblem
  { card :: card,
    -- | CR 114.2's [player], "you" by default; several get one each, in APNAP order.
    player :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
