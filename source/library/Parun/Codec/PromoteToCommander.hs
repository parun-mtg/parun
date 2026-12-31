{-# LANGUAGE Safe #-}

module Parun.Codec.PromoteToCommander where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PromoteToCommander as PromoteToCommander

codec :: Codec.Codec PromoteToCommander.PromoteToCommander
codec =
  Fields.object $
    PromoteToCommander.MkPromoteToCommander
      <$> Fields.required "objects" ObjectRef.codec PromoteToCommander.objects
      <*> Fields.defaulted "only" False Common.boolean PromoteToCommander.only
