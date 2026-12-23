{-# LANGUAGE Safe #-}

module Parun.Codec.CounterProhibitionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterProhibition as CounterProhibition
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterProhibition" $ do
  -- Prowling Serpopard's "creature spells you control can't be countered":
  -- every counterer, the defaulted key left out.
  Spec.it s "MkCounterProhibition" $
    CommonSpec.assertCodec
      s
      CounterProhibition.codec
      (CounterProhibition.MkCounterProhibition (Filter.HasCardType CardType.Creature) (Filter.And []))
      " {\"countered\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Autumn's Veil's "by blue or black spells".
  Spec.it s "counterers" $
    CommonSpec.assertCodec
      s
      CounterProhibition.codec
      (CounterProhibition.MkCounterProhibition (Filter.Not Filter.IsAbility) (Filter.Or [Filter.HasColor Color.Blue, Filter.HasColor Color.Black]))
      " {\"countered\":{\"type\":\"Not\",\"value\":{\"type\":\"IsAbility\"}},\"counterers\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasColor\",\"value\":\"Blue\"},{\"type\":\"HasColor\",\"value\":\"Black\"}]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterProhibition.codec
