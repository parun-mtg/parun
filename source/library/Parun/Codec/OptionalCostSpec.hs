{-# LANGUAGE Safe #-}

module Parun.Codec.OptionalCostSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OptionalCost as OptionalCost
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.OptionalCost as OptionalCost

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OptionalCost" $ do
  let generic = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2]), Cost.components = []}
  Spec.it s "a limit of one" $
    CommonSpec.assertCodec s OptionalCost.codec (OptionalCost.MkOptionalCost generic (Just 1)) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]},\"limit\":1} "
  Spec.it s "an absent limit is any number of times" $
    CommonSpec.assertCodec s OptionalCost.codec (OptionalCost.MkOptionalCost generic Nothing) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s OptionalCost.codec
