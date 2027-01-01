{-# LANGUAGE Safe #-}

module Parun.Codec.Played where

import qualified Parun.Codec.Sitting as Sitting
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Played as Played

codec :: Codec.Codec Played.Played
codec =
  Fields.object $
    Played.MkPlayed
      <$> Fields.required "version" Common.text Played.version
      <*> Fields.required "seats" (Common.textMap Label.Type.unwrap (Right . Label.Type.MkLabel) (Common.nonEmpty Sitting.codec)) Played.seats
