{-# LANGUAGE Safe #-}

module Parun.Codec.EntryExtentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryExtent as EntryExtent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryExtent as EntryExtent

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryExtent" $ do
  Spec.it s "EveryMatching" $
    CommonSpec.assertCodec
      s
      EntryExtent.codec
      EntryExtent.EveryMatching
      " \"EveryMatching\" "
