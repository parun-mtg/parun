{-# LANGUAGE Safe #-}

module Parun.Types.NoteKind where

import qualified Parun.Types.Quantity as Quantity

-- | CR 607.2e: what an ability notes for its source.
data NoteKind
  = -- | CR 602.2b: the type and amount of mana spent to activate this ability (Ice Cauldron).
    ManaSpent
  | -- | CR 607.2e: a number, evaluated as the note is made (Sigarda's Splendor's life total, Soulgorger Orgg's life lost).
    Number Quantity.Quantity
  deriving (Eq, Ord, Show)
