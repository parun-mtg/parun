{-# LANGUAGE Safe #-}

module Parun.Codec.ManaRiderEffectSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaRiderEffect as ManaRiderEffect
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.WithCounters as WithCounters

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaRiderEffect" $ do
  Spec.it s "CantBeCountered" $
    CommonSpec.assertCodec
      s
      ManaRiderEffect.codec
      ManaRiderEffect.CantBeCountered
      " { \"type\": \"CantBeCountered\" } "
  Spec.it s "GainsKeyword" $
    CommonSpec.assertCodec
      s
      ManaRiderEffect.codec
      (ManaRiderEffect.GainsKeyword Keyword.Riot Duration.Indefinite)
      " { \"type\": \"GainsKeyword\", \"value\": { \"duration\": { \"type\": \"Indefinite\" }, \"keyword\": { \"type\": \"Riot\" } } } "
  Spec.it s "EntersWithCounters" $
    CommonSpec.assertCodec
      s
      ManaRiderEffect.codec
      (ManaRiderEffect.EntersWithCounters (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.Literal 1)))
      " { \"type\": \"EntersWithCounters\", \"value\": [{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}}] } "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaRiderEffect.codec
