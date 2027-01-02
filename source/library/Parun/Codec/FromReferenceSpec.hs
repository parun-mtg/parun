{-# LANGUAGE Safe #-}

module Parun.Codec.FromReferenceSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FromReference as FromReference
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FromReference" $ do
  Spec.it s "MkFromReference, no amount" $
    CommonSpec.assertCodec
      s
      FromReference.codec
      (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing Nothing Nothing)
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "MkFromReference, an amount" $
    CommonSpec.assertCodec
      s
      FromReference.codec
      (FromReference.MkFromReference (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly Operand.EnclosingAmount)) (Just (Quantity.Literal 3)) Nothing Nothing)
      " {\"amount\":{\"type\":\"Literal\",\"value\":3},\"filter\":{\"type\":\"Measures\",\"value\":{\"measure\":\"ManaValue\",\"comparison\":\"Exactly\",\"operand\":{\"type\":\"EnclosingAmount\"}}}} "
  Spec.it s "MkFromReference, a set" $
    CommonSpec.assertCodec
      s
      FromReference.codec
      (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing (Just (Text.pack "ECL")) Nothing)
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"set\":\"ECL\"} "
  Spec.it s "MkFromReference, a pool" $
    CommonSpec.assertCodec
      s
      FromReference.codec
      (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing Nothing (Just (Text.pack "vintage")))
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"pool\":\"vintage\"} "
