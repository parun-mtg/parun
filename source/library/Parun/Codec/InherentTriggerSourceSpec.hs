{-# LANGUAGE Safe #-}

module Parun.Codec.InherentTriggerSourceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InherentTriggerSource" $ do
  -- CR 726.2 / CR 702.179d: no source object, so the first key is the
  -- controller baked in at trigger time. The ability is the one
  -- Parun.Codec.TriggeredAbilitySourceSpec writes under `source`, so the two
  -- cases differ in exactly the key that separates the records.
  Spec.it s "a sourceless triggered ability and the player controlling it" $
    CommonSpec.assertCodec
      s
      InherentTriggerSource.codec
      InherentTriggerSource.MkInherentTriggerSource
        { InherentTriggerSource.controller = PlayerId.MkPlayerId 1,
          InherentTriggerSource.ability = TriggeredAbilitySourceSpec.ability
        }
      " {\"controller\":1,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s InherentTriggerSource.codec
