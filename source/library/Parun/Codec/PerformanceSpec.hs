{-# LANGUAGE Safe #-}

module Parun.Codec.PerformanceSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Performance as Performance
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Performance as Performance

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Performance" $ do
  Spec.it s "MkPerformance" $
    CommonSpec.assertCodec
      s
      (Performance.codec Common.text)
      (Performance.MkPerformance [ActivationRestriction.SorcerySpeed] Performance.free (Seq.singleton (Text.pack "suspend")))
      " {\"effects\":[\"suspend\"],\"restrictions\":[{\"type\":\"SorcerySpeed\"}]} "
  Spec.it s "MkPerformance, at a price" $
    CommonSpec.assertCodec
      s
      (Performance.codec Common.text)
      (Performance.MkPerformance [] (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.RevealSecretChoice]) (Seq.singleton (Text.pack "draw")))
      " {\"cost\":{\"components\":[{\"type\":\"RevealSecretChoice\"}],\"mana\":[]},\"effects\":[\"draw\"],\"restrictions\":[]} "
