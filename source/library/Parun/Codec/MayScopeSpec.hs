{-# LANGUAGE Safe #-}

module Parun.Codec.MayScopeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.MayScope as MayScope
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.MayScope as MayScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MayScope" $ do
  Spec.it s "AfterOffer" $
    Common.assertCodec
      s
      MayScope.codec
      MayScope.AfterOffer
      " \"AfterOffer\" "
  Spec.it s "OverOffer" $
    Common.assertCodec
      s
      MayScope.codec
      MayScope.OverOffer
      " \"OverOffer\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s MayScope.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s MayScope.codec
