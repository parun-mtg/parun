{-# LANGUAGE Safe #-}

module Parun.Types.StickerPlacement where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 123.1: a sticker on an object.
data StickerPlacement = MkStickerPlacement
  { sticker :: StickerRef.StickerRef,
    -- | CR 613.7k.
    timestamp :: Timestamp.Timestamp,
    -- | CR 123.6b-c: how many words precede a name sticker as placed; Nothing for the other kinds.
    position :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
