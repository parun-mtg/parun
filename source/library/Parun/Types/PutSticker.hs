{-# LANGUAGE Safe #-}

module Parun.Types.PutSticker where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerKind as StickerKind

-- | CR 123.3: the players `player` names each put an available sticker of
-- one of `kinds` on each named object they own.
data PutSticker = MkPutSticker
  { player :: PlayerRef.PlayerRef,
    ref :: ObjectRef.ObjectRef,
    kinds :: Set.Set StickerKind.StickerKind,
    -- | CR 123.3c: "with ticket cost X or less" (Pin Collection).
    ticketCap :: Maybe Quantity.Quantity,
    -- | CR 123.3c: "without paying that sticker's ticket cost".
    free :: Bool,
    -- | CR 123.6e: the slot the placed sticker is bound under.
    bound :: Maybe SlotName.SlotName,
    -- | CR 123.3: whether the placer may decline among the stickers.
    optional :: Bool,
    -- | CR 123.3d: the objects whose stickers are moved, their costs unpaid; Nothing takes an available one.
    from :: Maybe ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
