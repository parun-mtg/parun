{-# LANGUAGE Safe #-}

module Parun.Codec.BoundMeasureSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BoundMeasure as BoundMeasure
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BoundMeasure" $ do
  Spec.it s "MkBoundMeasure" $
    CommonSpec.assertCodec
      s
      BoundMeasure.codec
      (BoundMeasure.MkBoundMeasure (SlotName.MkSlotName (Text.pack "thatExploitedCreature")) Measure.Toughness)
      " {\"slot\":\"thatExploitedCreature\",\"measure\":\"Toughness\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BoundMeasure.codec
