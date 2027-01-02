{-# LANGUAGE Safe #-}

module Parun.Codec.LifeLossR where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.LifeLossPattern as LifeLossPattern
import qualified Parun.Codec.LifeLossRewrite as LifeLossRewrite
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LifeLossR as LifeLossR

codec ::
  (Typeable.Typeable effect, Eq effect) =>
  Codec.Codec effect ->
  Codec.Codec (LifeLossR.LifeLossR effect)
codec effectCodec =
  Fields.object $
    LifeLossR.MkLifeLossR
      <$> Fields.required "matching" LifeLossPattern.codec LifeLossR.matching
      <*> Fields.required "rewrite" (LifeLossRewrite.codec effectCodec) LifeLossR.rewrite
