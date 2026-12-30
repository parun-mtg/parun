{-# LANGUAGE Safe #-}

module Parun.Types.ColorScope where

-- | What a colour change reaches: the object's colours, or only the colours
-- its damage is read as coming from.
data ColorScope
  = -- | CR 105.3: the object's colours themselves.
    AsCharacteristic
  | -- | CR 609.7b / 702.16e: only what a reader of its damage sees, the object's own unchanged.
    AsDamageSource
  deriving (Bounded, Enum, Eq, Ord, Show)
