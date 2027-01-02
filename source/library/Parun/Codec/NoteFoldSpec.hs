{-# LANGUAGE Safe #-}

module Parun.Codec.NoteFoldSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NoteFold as NoteFold
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.NoteFold as NoteFold

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NoteFold" $ do
  Spec.it s "Total" $
    CommonSpec.assertCodec
      s
      NoteFold.codec
      NoteFold.Total
      " \"Total\" "
  Spec.it s "Highest" $
    CommonSpec.assertCodec
      s
      NoteFold.codec
      NoteFold.Highest
      " \"Highest\" "
  Spec.it s "Colors, of these" $
    CommonSpec.assertCodec
      s
      NoteFold.codec
      (NoteFold.Colors (Just (Set.fromList [Color.White, Color.Red])))
      " {\"Colors\":[\"White\",\"Red\"]} "
  Spec.it s "Colors, of the object measured" $
    CommonSpec.assertCodec
      s
      NoteFold.codec
      (NoteFold.Colors Nothing)
      " \"Colors\" "
