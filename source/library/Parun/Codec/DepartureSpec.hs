{-# LANGUAGE Safe #-}

module Parun.Codec.DepartureSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Departure as Departure
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Departure as Departure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Departure" $ do
  Spec.it s "Lost" $
    CommonSpec.assertCodec
      s
      Departure.codec
      Departure.Lost
      " \"Lost\" "
  Spec.it s "Conceded" $
    CommonSpec.assertCodec
      s
      Departure.codec
      Departure.Conceded
      " \"Conceded\" "
  Spec.it s "Drew" $
    CommonSpec.assertCodec
      s
      Departure.codec
      Departure.Drew
      " \"Drew\" "
