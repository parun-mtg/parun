{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSubstituteSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaSubstitute as ManaSubstitute
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaSubstitute as ManaSubstitute

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaSubstitute" $ do
  Spec.it s "TapPermanent" $
    CommonSpec.assertCodec
      s
      (ManaSubstitute.codec Keyword.codec)
      (ManaSubstitute.TapPermanent (Filter.HasCardType CardType.Creature))
      " {\"type\":\"TapPermanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "SpendLoyalty" $
    CommonSpec.assertCodec
      s
      (ManaSubstitute.codec Keyword.codec)
      (ManaSubstitute.SpendLoyalty (Filter.HasCardType CardType.Planeswalker))
      " {\"type\":\"SpendLoyalty\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Planeswalker\"}} "
