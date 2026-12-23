{-# LANGUAGE Safe #-}

module Parun.Codec.PayingSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Paying as Paying
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Choices as Choices.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Paying as Paying.Type
import qualified Parun.Types.PaymentDecision as PaymentDecision.Type
import qualified Parun.Types.Reference as Reference.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Paying" $ do
  Spec.it s "a decision alone" $
    CommonSpec.assertCodec s Paying.codec (Paying.Type.MkPaying PaymentDecision.Type.Declines Choices.Type.none) " {\"decision\":\"Declines\"} "
  Spec.it s "a decision and the mana that pays it" $
    CommonSpec.assertCodec
      s
      Paying.codec
      (Paying.Type.MkPaying PaymentDecision.Type.Pays Choices.Type.none {Choices.Type.manaSources = Seq.fromList [Just (Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "island")))]})
      " {\"decision\":\"Pays\",\"mana\":[\"$island\"]} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Paying.codec
