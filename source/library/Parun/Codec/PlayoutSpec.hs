{-# LANGUAGE Safe #-}

module Parun.Codec.PlayoutSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Playout as Playout
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Playout as Playout.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Playout" $ do
  Spec.it s "Tactical" $
    CommonSpec.assertCodec s Playout.codec Playout.Type.Tactical " \"Tactical\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Playout.codec
