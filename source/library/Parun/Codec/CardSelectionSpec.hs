{-# LANGUAGE Safe #-}

module Parun.Codec.CardSelectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardSelection" $ do
  Spec.it s "ByChoice" $
    CommonSpec.assertCodec
      s
      CardSelection.codec
      CardSelection.ByChoice
      " \"ByChoice\" "
