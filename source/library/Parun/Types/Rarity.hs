{-# LANGUAGE Safe #-}

module Parun.Types.Rarity where

import qualified Data.Text as Text

-- | How rare a printing is in its set (CR 206.2), as MTGJSON records it. No
-- characteristic (CR 109.3).
data Rarity
  = -- | A basic land too.
    MkCommon
  | MkUncommon
  | MkRare
  | MkMythic
  | -- | None of those: Time Spiral's "timeshifted" cards.
    MkSpecial
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The word a player chooses it by.
word :: Rarity -> Text.Text
word rarity = Text.pack $ case rarity of
  MkCommon -> "common"
  MkUncommon -> "uncommon"
  MkRare -> "rare"
  MkMythic -> "mythic rare"
  MkSpecial -> "special"
