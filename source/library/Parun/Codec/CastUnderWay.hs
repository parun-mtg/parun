{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CastUnderWay where

import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastUnderWay as CastUnderWay

-- | A bare object keyed by the record's field names. Runtime-only, as
-- GameEvent is.
codec :: Codec.Codec CastUnderWay.CastUnderWay
codec = Fields.object $ do
  player <- Fields.required "player" PlayerId.codec CastUnderWay.player
  keywords <- Fields.required "keywords" (Common.set Keyword.codec) CastUnderWay.keywords
  pure CastUnderWay.MkCastUnderWay {CastUnderWay.player = player, CastUnderWay.keywords = keywords}
