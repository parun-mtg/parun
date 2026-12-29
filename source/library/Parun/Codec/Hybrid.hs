{-# LANGUAGE Safe #-}

module Parun.Codec.Hybrid where

import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Hybrid as Hybrid

codec :: Codec.Codec Hybrid.Hybrid
codec =
  Fields.object $
    Hybrid.MkHybrid
      <$> Fields.required "left" ManaType.codec Hybrid.left
      <*> Fields.required "right" ManaType.codec Hybrid.right
