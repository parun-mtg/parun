{-# LANGUAGE Safe #-}

module Parun.Codec.PlaneswalkAwaySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlaneswalkAway as PlaneswalkAway
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlaneswalkAway" $ do
  Spec.it s "FromEveryCard" $
    CommonSpec.assertCodec s PlaneswalkAway.codec PlaneswalkAway.FromEveryCard " \"FromEveryCard\" "
  Spec.it s "FromPhenomenaOnly" $
    CommonSpec.assertCodec s PlaneswalkAway.codec PlaneswalkAway.FromPhenomenaOnly " \"FromPhenomenaOnly\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlaneswalkAway.codec
