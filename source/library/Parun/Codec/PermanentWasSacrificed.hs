{-# LANGUAGE ApplicativeDo #-}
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

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. Runtime-only: GameEvent serialises transcripts,
-- never card data.
codec :: Codec.Codec PermanentWasSacrificed.PermanentWasSacrificed
codec = Fields.object $ do
  player <- Fields.required "player" PlayerId.codec PermanentWasSacrificed.player
  permanent <- Fields.required "permanent" ObjectId.codec PermanentWasSacrificed.permanent
  cause <- Fields.defaulted "cause" SacrificeCauseType.Ordinary SacrificeCause.codec PermanentWasSacrificed.cause
  whileCasting <- Fields.defaulted "whileCasting" [] (Common.list CastUnderWay.codec) PermanentWasSacrificed.whileCasting
  pure
    PermanentWasSacrificed.MkPermanentWasSacrificed
      { PermanentWasSacrificed.player = player,
        PermanentWasSacrificed.permanent = permanent,
        PermanentWasSacrificed.cause = cause,
        PermanentWasSacrificed.whileCasting = whileCasting
      }
