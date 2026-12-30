{-# LANGUAGE Safe #-}

module Parun.Codec.OutsideDestinationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OutsideDestination as OutsideDestination
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.OutsideDestination as OutsideDestination

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OutsideDestination" $ do
  Spec.it s "Hand" $
    CommonSpec.assertCodec
      s
      OutsideDestination.codec
      OutsideDestination.Hand
      " \"Hand\" "
  Spec.it s "LibraryTop" $
    CommonSpec.assertCodec
      s
      OutsideDestination.codec
      OutsideDestination.LibraryTop
      " \"LibraryTop\" "
  Spec.it s "LibraryShuffled" $
    CommonSpec.assertCodec
      s
      OutsideDestination.codec
      OutsideDestination.LibraryShuffled
      " \"LibraryShuffled\" "
  Spec.it s "Exile" $
    CommonSpec.assertCodec
      s
      OutsideDestination.codec
      OutsideDestination.Exile
      " \"Exile\" "
