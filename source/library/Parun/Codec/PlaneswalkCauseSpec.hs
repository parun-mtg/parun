{-# LANGUAGE Safe #-}

module Parun.Codec.PlaneswalkCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlaneswalkCause as PlaneswalkCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlaneswalkCause as PlaneswalkCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlaneswalkCause" $ do
  Spec.it s "PlanarDie" $
    CommonSpec.assertCodec s PlaneswalkCause.codec PlaneswalkCause.PlanarDie " \"PlanarDie\" "
  Spec.it s "Phenomenon" $
    CommonSpec.assertCodec s PlaneswalkCause.codec PlaneswalkCause.Phenomenon " \"Phenomenon\" "
  Spec.it s "OwnerLeft" $
    CommonSpec.assertCodec s PlaneswalkCause.codec PlaneswalkCause.OwnerLeft " \"OwnerLeft\" "
  Spec.it s "Instruction" $
    CommonSpec.assertCodec s PlaneswalkCause.codec PlaneswalkCause.Instruction " \"Instruction\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlaneswalkCause.codec
