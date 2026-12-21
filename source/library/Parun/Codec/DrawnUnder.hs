{-# LANGUAGE Safe #-}

module Parun.Codec.DrawnUnder where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.RevealTiming as RevealTiming
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DrawnUnder as DrawnUnder

codec :: Codec.Codec DrawnUnder.DrawnUnder
codec =
  Fields.object $
    DrawnUnder.MkDrawnUnder
      <$> Fields.required "under" ObjectId.codec DrawnUnder.under
      <*> Fields.required "timing" RevealTiming.codec DrawnUnder.timing
