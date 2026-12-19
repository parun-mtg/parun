{-# LANGUAGE Safe #-}

module Parun.Types.NoteKind where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 607.2e: what an ability notes for its source.
data NoteKind
  = -- | CR 602.2b: the type and amount of mana spent to activate this ability (Ice Cauldron, Jeweled Amulet).
    ManaSpent
  | -- | A number, evaluated as the note is made: without a player, CR 607.2e's note replacing the earlier one (Sigarda's Splendor's life total); with one, CR 607.1's action added to the running total of each player it names (Soulgorger Orgg's life lost).
    Number Quantity.Quantity (Maybe PlayerRef.PlayerRef)
  deriving (Eq, Ord, Show)
