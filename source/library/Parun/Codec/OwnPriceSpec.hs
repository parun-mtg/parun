{-# LANGUAGE Safe #-}

module Parun.Codec.OwnPriceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OwnPrice as OwnPrice
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.OwnPrice as OwnPrice

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OwnPrice" $ do
  Spec.it s "ManaValue" $
    Common.assertCodec
      s
      OwnPrice.codec
      OwnPrice.ManaValue
      " \"ManaValue\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s OwnPrice.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s OwnPrice.codec
