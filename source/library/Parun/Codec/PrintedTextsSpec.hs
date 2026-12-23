{-# LANGUAGE Safe #-}

module Parun.Codec.PrintedTextsSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PrintedTexts as PrintedTexts
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PrintedTexts as PrintedTexts

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PrintedTexts" $ do
  Spec.it s "a text for each face, null for one with none" $
    CommonSpec.assertCodec
      s
      PrintedTexts.codec
      (PrintedTexts.MkPrintedTexts (Text.pack "2026-12-23") (Map.singleton (Text.pack "C13") (Map.singleton (Text.pack "118") [Just 1, Nothing])) (Seq.fromList [Text.pack "Flying", Text.pack "Trample"]))
      " {\"date\":\"2026-12-23\",\"printings\":{\"C13\":{\"118\":[1,null]}},\"texts\":[\"Flying\",\"Trample\"]} "
