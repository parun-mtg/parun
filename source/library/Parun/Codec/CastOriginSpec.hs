{-# LANGUAGE Safe #-}

module Parun.Codec.CastOriginSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastOrigin as CastOrigin
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastOrigin" $ do
  Spec.it s "FromZone" $
    CommonSpec.assertCodec s CastOrigin.codec (CastOrigin.FromZone Zone.Graveyard) " {\"type\":\"FromZone\",\"value\":\"Graveyard\"} "
  Spec.it s "OutsideTheGame" $
    CommonSpec.assertCodec s CastOrigin.codec CastOrigin.OutsideTheGame " {\"type\":\"OutsideTheGame\"} "
