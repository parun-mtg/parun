{-# LANGUAGE Safe #-}

module Parun.Codec.CounteredEndSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounteredEnd as CounteredEnd
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounteredEnd as CounteredEnd
import qualified Parun.Types.LibraryPosition as LibraryPosition

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounteredEnd" $ do
  -- Memory Lapse's "on top".
  Spec.it s "Stated" $
    CommonSpec.assertCodec
      s
      CounteredEnd.codec
      (CounteredEnd.Stated LibraryPosition.Top)
      " {\"type\":\"Stated\",\"value\":\"Top\"} "
  -- Hinder's "your choice of the top or bottom".
  Spec.it s "CounteringPlayerChooses" $
    CommonSpec.assertCodec
      s
      CounteredEnd.codec
      CounteredEnd.CounteringPlayerChooses
      " {\"type\":\"CounteringPlayerChooses\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounteredEnd.codec
