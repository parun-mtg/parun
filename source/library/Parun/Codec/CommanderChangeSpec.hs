{-# LANGUAGE Safe #-}

module Parun.Codec.CommanderChangeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CommanderChange as CommanderChange
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CommanderChange as CommanderChange

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CommanderChange" $ do
  Spec.it s "Joins" $
    CommonSpec.assertCodec
      s
      CommanderChange.codec
      CommanderChange.Joins
      " \"Joins\" "
  Spec.it s "Replaces" $
    CommonSpec.assertCodec
      s
      CommanderChange.codec
      CommanderChange.Replaces
      " \"Replaces\" "
  Spec.it s "Ends" $
    CommonSpec.assertCodec
      s
      CommanderChange.codec
      CommanderChange.Ends
      " \"Ends\" "
