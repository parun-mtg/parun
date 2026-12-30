{-# LANGUAGE Safe #-}

module Parun.Codec.PairedActionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PairedAction as PairedAction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PairedAction as PairedAction

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PairedAction" $ do
  Spec.it s "Crew" $
    CommonSpec.assertCodec
      s
      PairedAction.codec
      PairedAction.Crew
      " \"Crew\" "
