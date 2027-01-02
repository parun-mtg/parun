{-# LANGUAGE Safe #-}

module Parun.Types.EntrySticker where

import qualified Parun.Types.StickerKind as StickerKind

-- | CR 123.3: one sticker a token's creator puts on it before it enters.
data EntrySticker = MkEntrySticker
  { kind :: StickerKind.StickerKind,
    -- | CR 123.3: whether the creator may decline.
    optional :: Bool
  }
  deriving (Eq, Ord, Show)
