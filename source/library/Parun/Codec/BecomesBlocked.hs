{-# LANGUAGE Safe #-}

module Parun.Codec.BecomesBlocked where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BecomesBlocked as BecomesBlocked

codec :: Codec.Codec BecomesBlocked.BecomesBlocked
codec =
  Fields.object $
    BecomesBlocked.MkBecomesBlocked
      <$> Fields.required "attackers" ObjectRef.codec BecomesBlocked.attackers
      <*> Fields.optional "by" SlotName.codec BecomesBlocked.by
