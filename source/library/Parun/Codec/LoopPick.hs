{-# LANGUAGE Safe #-}

module Parun.Codec.LoopPick where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LoopPick as LoopPick

-- | A bare object keyed by the record's field names, @secret@ elided where
-- false.
codec :: Codec.Codec LoopPick.LoopPick
codec =
  Fields.object $
    LoopPick.MkLoopPick
      <$> Fields.required "chooser" PlayerId.codec LoopPick.chooser
      <*> Fields.required "picked" (Common.set ObjectId.codec) LoopPick.picked
      <*> Fields.defaulted "secret" False Common.boolean LoopPick.secret
