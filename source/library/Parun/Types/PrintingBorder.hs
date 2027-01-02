{-# LANGUAGE Safe #-}

module Parun.Types.PrintingBorder where

import qualified Data.Text as Text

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

-- | The word a player chooses it by.
word :: PrintingBorder -> Text.Text
word border = Text.pack $ case border of
  MkBlack -> "black-bordered"
  MkWhite -> "white-bordered"
  MkSilver -> "silver-bordered"
  MkGold -> "gold-bordered"
  MkYellow -> "yellow-bordered"
  MkBorderless -> "borderless"
