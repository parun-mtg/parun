{-# LANGUAGE Safe #-}

module Parun.Codec.MovedBetween where

import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.MovedBetween as MovedBetween

codec :: Codec.Codec MovedBetween.MovedBetween
codec =
  Fields.object $
    MovedBetween.MkMovedBetween
      <$> Fields.required "from" Zone.codec MovedBetween.from
      <*> Fields.required "to" Zone.codec MovedBetween.to
