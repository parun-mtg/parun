{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.StickerPut where

import qualified Data.Data as Data
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StickerKind as StickerKind

-- | CR 123.3: a player put a sticker of this kind on this object.
data StickerPut = MkStickerPut
  { placer :: PlayerId.PlayerId,
    object :: ObjectId.ObjectId,
    kind :: StickerKind.StickerKind
  }
  deriving (Data.Data, Eq, Ord, Show)
