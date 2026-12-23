{-# LANGUAGE Safe #-}

module Parun.Codec.CausedActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CausedAct as CausedAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CausedAct as CausedAct.Type
import qualified Parun.Types.Designation as Designation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CausedAct" $ do
  Spec.it s "Sacrifice" $
    CommonSpec.assertCodec s CausedAct.codec CausedAct.Type.Sacrifice " \"Sacrifice\" "
  Spec.it s "Designate" $
    CommonSpec.assertCodec s CausedAct.codec (CausedAct.Type.Designate Designation.Suspected) " \"Suspected\" "
  Spec.it s "round trips every act" $ CommonSpec.assertValuesCodec s CausedAct.codec CausedAct.values
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CausedAct.codec
