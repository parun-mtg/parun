{-# LANGUAGE Safe #-}

module Parun.Codec.AugmentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Augment as Augment
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Augment as Augment
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (Augment.Augment Keyword.Keyword)
codec = Augment.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Augment" $ do
  let augment instantSpeed = Augment.MkAugment {Augment.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2]), Cost.components = []}, Augment.instantSpeed = instantSpeed}
  Spec.it s "only as a sorcery" $
    CommonSpec.assertCodec s codec (augment False) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}} "
  Spec.it s "at instant speed" $
    CommonSpec.assertCodec s codec (augment True) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]},\"instantSpeed\":true} "
