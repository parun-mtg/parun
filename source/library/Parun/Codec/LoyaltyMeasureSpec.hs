{-# LANGUAGE Safe #-}

module Parun.Codec.LoyaltyMeasureSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CountedLoyalty as CountedLoyalty
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoyaltyMeasure" $ do
  Spec.it s "Toughness" $
    CommonSpec.assertCodec s LoyaltyMeasure.codec LoyaltyMeasure.Toughness " {\"type\":\"Toughness\"} "
  Spec.it s "Permanents" $
    CommonSpec.assertCodec
      s
      LoyaltyMeasure.codec
      ( LoyaltyMeasure.Permanents
          CountedLoyalty.MkCountedLoyalty
            { CountedLoyalty.permanents = Filter.HasSubtype (Subtype.Listed ListedSubtype.Beeble),
              CountedLoyalty.token = VanillaCreatureToken.MkVanillaCreatureToken Set.empty [Subtype.Listed ListedSubtype.Beeble] 1 1
            }
      )
      " {\"type\":\"Permanents\",\"value\":{\"permanents\":{\"type\":\"HasSubtype\",\"value\":\"Beeble\"},\"token\":{\"subtypes\":[\"Beeble\"],\"power\":1,\"toughness\":1}}} "
