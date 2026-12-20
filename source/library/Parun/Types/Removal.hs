{-# LANGUAGE Safe #-}

module Parun.Types.Removal where

-- | The keyword action that moved a permanent off the battlefield (Moved.removal).
data Removal
  = -- | CR 701.8a: a destruction.
    Destruction
  | -- | CR 701.21a: a sacrifice.
    Sacrifice
  deriving (Bounded, Enum, Eq, Ord, Show)
