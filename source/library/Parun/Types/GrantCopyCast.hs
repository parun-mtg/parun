{-# LANGUAGE Safe #-}

module Parun.Types.GrantCopyCast where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Effect's GrantCopyCast arm: a standing CR 601.3
-- permission to cast a copy (CR 707.12) of the card whose name the resolution
-- chose (CR 201.4), created outside the game (CR 707.13).
data GrantCopyCast = MkGrantCopyCast
  { duration :: Duration.Duration,
    -- | Who may cast it.
    player :: PlayerRef.PlayerRef,
    -- | CR 118.14's "and mana of any type can be spent to cast it".
    spending :: ManaSpending.ManaSpending,
    -- | CR 707.10: copies the ability if this holds as the spell becomes cast (CR 601.2i).
    recopy :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
