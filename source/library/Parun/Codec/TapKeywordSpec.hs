{-# LANGUAGE Safe #-}

module Parun.Codec.TapKeywordSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TapKeyword as TapKeyword
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TapKeyword as TapKeyword

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapKeyword" $ do
  -- Sulu, Heroic Helmsman's "stations Spacecraft".
  Spec.it s "Station" $
    CommonSpec.assertCodec
      s
      TapKeyword.codec
      TapKeyword.Station
      " \"Station\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s TapKeyword.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TapKeyword.codec
