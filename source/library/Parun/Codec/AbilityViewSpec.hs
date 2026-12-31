{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityViewSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityView as AbilityView
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.StackedAbility as StackedAbility

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let triggered = StackedAbility.Triggered TriggeredAbilitySourceSpec.ability
      json = "\"ability\":{\"type\":\"Triggered\",\"value\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}}"
   in Spec.describe s "Parun.Codec.AbilityView" $ do
        Spec.it s "a known source" $
          CommonSpec.assertCodec s AbilityView.codec (AbilityView.MkAbilityView (Just (ObjectId.MkObjectId 5)) Nothing (Just triggered)) (" {\"source\":5," <> json <> "} ")
        Spec.it s "a source its zone hides" $
          CommonSpec.assertCodec s AbilityView.codec (AbilityView.MkAbilityView Nothing (Just (CardName.MkCardName (Text.pack "Bear"))) (Just triggered)) (" {\"source\":null,\"hiddenSource\":\"Bear\"," <> json <> "} ")
        Spec.it s "one hidden from the seat" $
          CommonSpec.assertCodec s AbilityView.codec (AbilityView.MkAbilityView Nothing Nothing Nothing) " {\"source\":null,\"ability\":null} "
