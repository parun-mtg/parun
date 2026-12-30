{-# LANGUAGE Safe #-}

module Parun.Codec.OwnPriceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OwnPrice as OwnPrice
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.OwnPrice as OwnPrice

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OwnPrice" $ do
  Spec.it s "ManaValue" $
    CommonSpec.assertCodec
      s
      OwnPrice.codec
      OwnPrice.ManaValue
      " \"ManaValue\" "
