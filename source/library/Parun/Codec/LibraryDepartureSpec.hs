{-# LANGUAGE Safe #-}

module Parun.Codec.LibraryDepartureSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LibraryDeparture as LibraryDeparture
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LibraryDeparture as LibraryDeparture

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LibraryDeparture" $ do
  Spec.it s "Milled" $
    CommonSpec.assertCodec
      s
      LibraryDeparture.codec
      LibraryDeparture.Milled
      " \"Milled\" "
