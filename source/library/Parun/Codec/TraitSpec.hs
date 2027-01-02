{-# LANGUAGE Safe #-}

module Parun.Codec.TraitSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Trait as Trait

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Trait" $ do
  Spec.it s "Sector" $
    CommonSpec.assertCodec
      s
      Trait.codec
      Trait.Sector
      " {\"type\":\"Sector\"} "
  Spec.it s "Color" $ CommonSpec.assertCodec s Trait.codec Trait.Color " {\"type\":\"Color\"} "
  Spec.it s "Name" $ CommonSpec.assertCodec s Trait.codec Trait.Name " {\"type\":\"Name\"} "
  Spec.it s "Owner" $ CommonSpec.assertCodec s Trait.codec Trait.Owner " {\"type\":\"Owner\"} "
  Spec.it s "Controller" $ CommonSpec.assertCodec s Trait.codec Trait.Controller " {\"type\":\"Controller\"} "
  Spec.it s "CreatureType" $ CommonSpec.assertCodec s Trait.codec Trait.CreatureType " {\"type\":\"CreatureType\"} "
  Spec.it s "LandType" $ CommonSpec.assertCodec s Trait.codec Trait.LandType " {\"type\":\"LandType\"} "
  Spec.it s "NameWord" $ CommonSpec.assertCodec s Trait.codec Trait.NameWord " {\"type\":\"NameWord\"} "
  Spec.it s "NameInitial" $ CommonSpec.assertCodec s Trait.codec Trait.NameInitial " {\"type\":\"NameInitial\"} "
  Spec.it s "CardTypeSet" $ CommonSpec.assertCodec s Trait.codec Trait.CardTypeSet " {\"type\":\"CardTypeSet\"} "
  Spec.it s "NamedAbility" $ CommonSpec.assertCodec s Trait.codec Trait.NamedAbility " {\"type\":\"NamedAbility\"} "
  Spec.it s "Watermark" $ CommonSpec.assertCodec s Trait.codec Trait.Watermark " {\"type\":\"Watermark\"} "
  Spec.it s "ManaValue" $ CommonSpec.assertCodec s Trait.codec Trait.ManaValue " {\"type\":\"ManaValue\"} "
  Spec.it s "Attacked" $ CommonSpec.assertCodec s Trait.codec Trait.Attacked " {\"type\":\"Attacked\"} "
  Spec.it s "Artist" $ CommonSpec.assertCodec s Trait.codec Trait.Artist " {\"type\":\"Artist\"} "
  Spec.it s "Illustration" $ CommonSpec.assertCodec s Trait.codec Trait.Illustration " {\"type\":\"Illustration\"} "
  Spec.it s "CardType, any" $ CommonSpec.assertCodec s Trait.codec (Trait.CardType Nothing) " {\"type\":\"CardType\"} "
  Spec.it s "CardType, among some" $
    CommonSpec.assertCodec
      s
      Trait.codec
      (Trait.CardType (Just (Set.fromList [CardType.Artifact, CardType.Land])))
      " {\"type\":\"CardType\",\"value\":[\"Artifact\",\"Land\"]} "
