{-# LANGUAGE Safe #-}

module Parun.Codec.SittingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Sitting as Sitting
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Pilot as Pilot.Type
import qualified Parun.Types.Sitting as Sitting.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Sitting" $ do
  Spec.it s "from the game's start" $
    CommonSpec.assertCodec s Sitting.codec (Sitting.Type.MkSitting 0 Pilot.Type.Person) " {\"pilot\":\"Person\"} "
  Spec.it s "from a later entry" $
    CommonSpec.assertCodec s Sitting.codec (Sitting.Type.MkSitting 12 Pilot.Type.Goldfish) " {\"from\":12,\"pilot\":\"Goldfish\"} "
