{-# LANGUAGE Safe #-}

module Parun.Types.Rarity where

-- | How rare a printing is in its set (CR 206.2), as MTGJSON records it. No
-- rule reads it.
data Rarity
  = -- | A basic land too.
    MkCommon
  | MkUncommon
  | MkRare
  | MkMythic
  | -- | None of those: Time Spiral's "timeshifted" cards.
    MkSpecial
  deriving (Bounded, Enum, Eq, Ord, Show)
