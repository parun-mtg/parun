{-# LANGUAGE Safe #-}

module Parun.Codec.RollExtremeSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollExtreme as RollExtreme
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RollEnd as RollEnd
import qualified Parun.Types.RollExtreme as RollExtreme
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollExtreme" $ do
  -- Ricochet's "the player with the lowest result".
  Spec.it s "the lowest, ties rerolled" $
    CommonSpec.assertCodec
      s
      RollExtreme.codec
      RollExtreme.MkRollExtreme {RollExtreme.end = RollEnd.LowestBreakingTies, RollExtreme.slot = SlotName.MkSlotName (Text.pack "lowest")}
      " {\"end\":\"LowestBreakingTies\",\"slot\":\"lowest\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RollExtreme.codec
