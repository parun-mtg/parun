{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingArtSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PrintingArt as PrintingArt
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PrintingArt as PrintingArt
import qualified Parun.Types.SetArt as SetArt

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PrintingArt" $ do
  Spec.it s "each number beside its faces' credits, and illustrations only where a set has some" $
    CommonSpec.assertCodec
      s
      PrintingArt.codec
      ( PrintingArt.MkPrintingArt
          (Seq.fromList [Set.singleton (Text.pack "Dan Frazier"), Set.fromList [Text.pack "Gabor Szikszai", Text.pack "Zoltan Boros"]])
          ( Map.fromList
              [ (Text.pack "APC", SetArt.MkSetArt (Map.fromList [(Text.pack "128", [1, 0]), (Text.pack "129", [0])]) Map.empty),
                (Text.pack "LEA", SetArt.MkSetArt (Map.singleton (Text.pack "292") [0]) (Map.singleton (Text.pack "292") [4]))
              ]
          )
      )
      " {\"credits\":[[\"Dan Frazier\"],[\"Gabor Szikszai\",\"Zoltan Boros\"]],\"sets\":{\"APC\":{\"numbers\":[\"128\",\"129\"],\"artists\":[[1,0],[0]]},\"LEA\":{\"numbers\":[\"292\"],\"artists\":[[0]],\"illustrations\":{\"292\":[4]}}}} "
