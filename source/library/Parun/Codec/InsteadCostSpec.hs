{-# LANGUAGE Safe #-}

module Parun.Codec.InsteadCostSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InsteadCost as InsteadCost
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InsteadCost" $ do
  -- CR 702.94a: a miracle cost the offer states.
  Spec.it s "Stated" $
    CommonSpec.assertCodec
      s
      InsteadCost.codec
      (InsteadCost.Stated (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []))
      " {\"type\":\"Stated\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}} "

  -- CR 702.94a: Aminatou, Veil Piercer's "its mana cost reduced by {4}".
  Spec.it s "ManaCostReducedBy" $
    CommonSpec.assertCodec
      s
      InsteadCost.codec
      (InsteadCost.ManaCostReducedBy (ManaCost.MkManaCost [ManaSymbol.Generic 4]))
      " {\"type\":\"ManaCostReducedBy\",\"value\":[{\"type\":\"Generic\",\"value\":4}]} "

  -- CR 702.62a: The Face of Boe's "its suspend cost".
  Spec.it s "SuspendCost" $
    CommonSpec.assertCodec
      s
      InsteadCost.codec
      InsteadCost.SuspendCost
      " {\"type\":\"SuspendCost\"} "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s InsteadCost.codec
