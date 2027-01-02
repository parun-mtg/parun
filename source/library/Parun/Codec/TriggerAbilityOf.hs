{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerAbilityOf where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.TriggerChoice as TriggerChoice
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Types.TriggerChoice as TriggerChoice.Type

codec :: Codec.Codec TriggerAbilityOf.TriggerAbilityOf
codec =
  Fields.object $
    TriggerAbilityOf.MkTriggerAbilityOf
      <$> Fields.required "ref" ObjectRef.codec TriggerAbilityOf.ref
      <*> Fields.defaulted "which" TriggerChoice.Type.Chosen TriggerChoice.codec TriggerAbilityOf.which
