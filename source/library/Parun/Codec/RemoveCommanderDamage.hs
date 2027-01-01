{-# LANGUAGE Safe #-}

module Parun.Codec.RemoveCommanderDamage where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage

codec :: Codec.Codec RemoveCommanderDamage.RemoveCommanderDamage
codec =
  Fields.object $
    RemoveCommanderDamage.MkRemoveCommanderDamage
      <$> Fields.required "commanders" ObjectRef.codec RemoveCommanderDamage.commanders
      <*> Fields.required "from" PlayerRef.codec RemoveCommanderDamage.from
