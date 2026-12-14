{-# LANGUAGE Safe #-}

module Parun.Types.PlacedSticker where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Label as Label
import qualified Parun.Types.StickerKind as StickerKind

-- | CR 123.3a: a sticker a scenario's placement already carries, by where it is printed.
data PlacedSticker = MkPlacedSticker
  { -- | CR 123.3: the seat whose sheets it is on.
    owner :: Label.Label,
    -- | CR 123.3a: the sheet's position in that seat's sticker sheets.
    sheet :: Natural.Natural,
    kind :: StickerKind.StickerKind,
    -- | Which sticker of that kind on the sheet, from 0.
    index :: Natural.Natural,
    -- | CR 123.6b: a name sticker's position, the number of words before it.
    position :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
