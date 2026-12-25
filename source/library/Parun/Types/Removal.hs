{-# LANGUAGE Safe #-}

module Parun.Types.Removal where

-- | The keyword action that moved an object (Moved.removal).
data Removal
  = -- | CR 701.8a: a destruction.
    Destruction
  | -- | CR 701.21a: a sacrifice.
    Sacrifice
  | -- | CR 701.25a: a card a surveil put into the graveyard.
    Surveil
  deriving (Bounded, Enum, Eq, Ord, Show)
