{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentWasSacrificed where

import qualified Parun.Codec.CastUnderWay as CastUnderWay
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.SacrificeCause as SacrificeCause
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.SacrificeCause as SacrificeCauseType

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec PermanentWasSacrificed.PermanentWasSacrificed
codec =
  Fields.object $
    PermanentWasSacrificed.MkPermanentWasSacrificed
      <$> Fields.required "player" PlayerId.codec PermanentWasSacrificed.player
      <*> Fields.required "permanent" ObjectId.codec PermanentWasSacrificed.permanent
      <*> Fields.defaulted "cause" SacrificeCauseType.Ordinary SacrificeCause.codec PermanentWasSacrificed.cause
      <*> Fields.defaulted "whileCasting" [] (Common.list CastUnderWay.codec) PermanentWasSacrificed.whileCasting
