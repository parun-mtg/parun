{-# LANGUAGE Safe #-}

module Parun.Types.PrintingBorder where

-- | The border of a printing, as MTGJSON records it. No characteristic
-- (CR 109.3).
data PrintingBorder
  = MkBlack
  | MkWhite
  | MkSilver
  | MkGold
  | MkYellow
  | MkBorderless
  deriving (Bounded, Enum, Eq, Ord, Show)
