{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePawprintsSpec where

import qualified Data.Either as Either
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoosePawprints as ChoosePawprints
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChoosePawprints" $ do
  -- CR 700.2i (data/cards/season-of-loss.json).
  Spec.it s "MkChoosePawprints" $
    CommonSpec.assertCodec
      s
      ChoosePawprints.codec
      (ChoosePawprints.MkChoosePawprints (Quantity.Literal 5) (Seq.fromList [1, 2, 3]) True 0)
      " {\"most\":{\"type\":\"Literal\",\"value\":5},\"pawprints\":[1,2,3],\"repeats\":true} "
  -- CR 700.2d (data/cards/blustering-barnyard.json).
  Spec.it s "elides repeats" $
    CommonSpec.assertCodec
      s
      ChoosePawprints.codec
      (ChoosePawprints.MkChoosePawprints (Quantity.Literal 5) (Seq.fromList [1, 2, 3]) False 0)
      " {\"most\":{\"type\":\"Literal\",\"value\":5},\"pawprints\":[1,2,3]} "
  Spec.it s "rejects a mode worth no pawprints" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"most\":{\"type\":\"Literal\",\"value\":5},\"pawprints\":[1,0]} ") >>= Codec.decode ChoosePawprints.codec))
      "expected a decode failure"
