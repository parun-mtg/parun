{-# LANGUAGE Safe #-}

module Parun.Codec.TappedForMana where

import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TappedForMana as TappedForMana

-- | A bare object keyed by the record's field names. Every key required: this
-- is a log entry rather than card data, written by producers that always know
-- every field (Parun.Engine.Cost.applyManaTriggers), so an absent `mana` would
-- only ever be a truncated document.
codec :: Codec.Codec TappedForMana.TappedForMana
codec =
  Fields.object $
    TappedForMana.MkTappedForMana
      <$> Fields.required "permanent" ObjectId.codec TappedForMana.permanent
      <*> Fields.required "mana" (Common.set ManaType.codec) TappedForMana.mana
      <*> Fields.required "player" PlayerId.codec TappedForMana.player
      <*> Fields.required "snapshot" ObjectSnapshot.codec TappedForMana.snapshot
