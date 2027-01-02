{-# LANGUAGE Safe #-}

module Parun.Codec.BecameTapped where

import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.TapCause as TapCause
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BecameTapped as BecameTapped

-- | A bare object keyed by the record's field names.
-- Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec BecameTapped.BecameTapped
codec =
  Fields.object $
    BecameTapped.MkBecameTapped
      <$> Fields.required "permanent" ObjectId.codec BecameTapped.permanent
      <*> Fields.required "tapper" PlayerId.codec BecameTapped.tapper
      <*> Fields.required "cause" TapCause.codec BecameTapped.cause
      <*> Fields.required "cardTypes" (Common.set CardType.codec) BecameTapped.cardTypes
