{-# LANGUAGE Safe #-}

module Parun.Codec.Misplay where

import qualified Parun.Codec.Answer as Answer
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Misplay as Misplay

codec :: Codec.Codec Misplay.Misplay
codec =
  Fields.object $
    Misplay.MkMisplay
      <$> Fields.required "at" Common.natural Misplay.at
      <*> Fields.required "bot" Answer.codec Misplay.bot
