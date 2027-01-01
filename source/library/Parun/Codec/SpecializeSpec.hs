{-# LANGUAGE Safe #-}

module Parun.Codec.SpecializeSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Specialize as Specialize
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Specialize as Specialize

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Specialize" $ do
  Spec.it s "MkSpecialize" $
    CommonSpec.assertCodec
      s
      (Specialize.codec Keyword.codec)
      ( Specialize.MkSpecialize
          { Specialize.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2]), Cost.components = []},
            Specialize.forms = Map.singleton Color.White (CardName.MkCardName (Text.pack "Alora, Cheerful Mastermind")),
            Specialize.condition = Nothing,
            Specialize.fromGraveyard = False
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]},\"forms\":[{\"key\":\"White\",\"value\":\"Alora, Cheerful Mastermind\"}]} "
