{-# LANGUAGE Safe #-}

module Parun.Codec.CostSubjectSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostSubject as CostSubject
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.CostSubject as CostSubject.Type
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ProhibitedCost as ProhibitedCost

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostSubject" $ do
  Spec.it s "Spells" $
    CommonSpec.assertCodec
      s
      CostSubject.codec
      CostSubject.Type.Spells
      " {\"type\":\"Spells\"} "
  -- Every criterion absent writes an empty object: Heartstone's shape.
  Spec.it s "Activations, every ability" $
    CommonSpec.assertCodec
      s
      CostSubject.codec
      (CostSubject.Type.Activations (ActivationCriteria.MkActivationCriteria Nothing Nothing Nothing Nothing ProhibitedCost.EveryCost False))
      " {\"type\":\"Activations\",\"value\":{}} "
  Spec.it s "Activations, every criterion" $
    CommonSpec.assertCodec
      s
      CostSubject.codec
      (CostSubject.Type.Activations (ActivationCriteria.MkActivationCriteria (Just (KeywordDesignator.OfFamily KeywordFamily.Equip)) (Just AbilityKind.NonManaAbility) (Just LoyaltyKind.LoyaltyAbility) (Just (AbilityName.MkAbilityName (Text.pack "tap"))) ProhibitedCost.WithTapSymbol True))
      " {\"type\":\"Activations\",\"value\":{\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Equip\"},\"thisAbility\":true,\"whichAbility\":\"tap\",\"whichCost\":\"WithTapSymbol\",\"whichKind\":\"NonManaAbility\",\"whichLoyalty\":\"LoyaltyAbility\"}} "
  Spec.it s "SpecialActions" $
    CommonSpec.assertCodec
      s
      CostSubject.codec
      (CostSubject.Type.SpecialActions CostedSpecialAction.Unlock)
      " {\"type\":\"SpecialActions\",\"value\":{\"type\":\"Unlock\"}} "
  Spec.it s "KeywordCosts" $
    CommonSpec.assertCodec
      s
      CostSubject.codec
      (CostSubject.Type.KeywordCosts KeywordFamily.Buyback)
      " {\"type\":\"KeywordCosts\",\"value\":\"Buyback\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CostSubject.codec
