{-# LANGUAGE Safe #-}

module Parun.Codec.SeatSideSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SeatSide as SeatSide
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SeatSide as SeatSide

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SeatSide" $ do
  Spec.it s "Leftward" $
    CommonSpec.assertCodec
      s
      SeatSide.codec
      SeatSide.Leftward
      " \"Leftward\" "
  -- Parun.Codec.DamageKindSpec's reason.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s SeatSide.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SeatSide.codec
