{-# LANGUAGE Safe #-}

module Parun.Codec.SeatSideSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SeatSide as SeatSide
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SeatSide as SeatSide

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SeatSide" $ do
  Spec.it s "Leftward" $
    CommonSpec.assertCodec
      s
      SeatSide.codec
      SeatSide.Leftward
      " \"Leftward\" "
