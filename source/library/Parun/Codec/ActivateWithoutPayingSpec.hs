{-# LANGUAGE Safe #-}

module Parun.Codec.ActivateWithoutPayingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActivateWithoutPaying as ActivateWithoutPaying
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActivateWithoutPaying as ActivateWithoutPaying
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActivateWithoutPaying" $ do
  Spec.it s "MkActivateWithoutPaying, both keys" $
    CommonSpec.assertCodec
      s
      ActivateWithoutPaying.codec
      ( ActivateWithoutPaying.MkActivateWithoutPaying
          { ActivateWithoutPaying.cost = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [],
            ActivateWithoutPaying.filter = Filter.HasCardType CardType.Creature
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
