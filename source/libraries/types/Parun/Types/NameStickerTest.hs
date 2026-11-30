{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.NameStickerTest where

import qualified Data.Data as Data
import qualified Parun.Types.LetterCount as LetterCount

-- | Which name stickers Parun.Types.Quantity's NameStickers counts.
data NameStickerTest
  = -- | CR 123.6: every name sticker.
    AnyNameSticker
  | -- | CR 123.6d: a name sticker whose letters number thus.
    WithLetterCount LetterCount.LetterCount
  | -- | CR 123.6d: a name sticker beginning with the source's chosen letter (ChosenQuality.Letter), spaces and punctuation ignored.
    BeginningWithChosenLetter
  deriving (Data.Data, Eq, Ord, Show)
