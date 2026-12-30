{-# LANGUAGE Safe #-}

module Parun.Types.NoteKind where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 607.2e: what an ability notes for its source.
data NoteKind
  = -- | CR 602.2b: the type and amount of mana spent to activate this ability.
    ManaSpent
  | -- | A number, replacing the last (CR 607.2e) or added to the player's total (CR 607.1).
    Number Quantity.Quantity (Maybe PlayerRef.PlayerRef)
  deriving (Eq, Ord, Show)
