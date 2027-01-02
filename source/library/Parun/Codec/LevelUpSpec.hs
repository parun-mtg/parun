{-# LANGUAGE Safe #-}

module Parun.Codec.LevelUpSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.LevelUp as LevelUp
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.LevelUp as LevelUp
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LevelUp" $ do
  let cost = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []
  Spec.it s "MkLevelUp, no split second" $
    CommonSpec.assertCodec s (LevelUp.codec Keyword.codec) (LevelUp.MkLevelUp cost False) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}} "
  Spec.it s "MkLevelUp, split second" $
    CommonSpec.assertCodec s (LevelUp.codec Keyword.codec) (LevelUp.MkLevelUp cost True) " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]},\"splitSecond\":true} "
