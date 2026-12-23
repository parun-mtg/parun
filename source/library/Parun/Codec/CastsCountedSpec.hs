{-# LANGUAGE Safe #-}

module Parun.Codec.CastsCountedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastsCounted as CastsCounted
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.EventGroup as EventGroup

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastsCounted" $ do
  Spec.it s "EachTurn" $
    CommonSpec.assertCodec s CastsCounted.codec CastsCounted.EachTurn " {\"type\":\"EachTurn\"} "
  Spec.it s "FromNow" $
    CommonSpec.assertCodec s CastsCounted.codec CastsCounted.FromNow " {\"type\":\"FromNow\"} "
  Spec.it s "Since" $
    CommonSpec.assertCodec s CastsCounted.codec (CastsCounted.Since (EventGroup.MkEventGroup 3)) " {\"type\":\"Since\",\"value\":3} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CastsCounted.codec
