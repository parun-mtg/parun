{-# LANGUAGE Safe #-}

module Parun.Codec.ActivationProhibitionSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActivationProhibition as ActivationProhibition
import qualified Parun.Codec.Filter as Filter.Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ProhibitedCost as ProhibitedCost

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActivationProhibition" $ do
  -- Arrest's second clause (CR 602.5 / CR 101.2), which names no kind, so the
  -- criteria are absent -- the wire form data/cards/arrest.json writes.
  Spec.it s "MkActivationProhibition, no kind named" $
    CommonSpec.assertCodec
      s
      ActivationProhibition.codec
      ( ActivationProhibition.MkActivationProhibition
          (Affected.Matching (Filter.HasCardType CardType.Creature))
          Filter.Codec.everyActivation
          Nothing
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Realmbreaker's Grasp's "unless they're mana abilities", which names one.
  Spec.it s "MkActivationProhibition, a named kind" $
    CommonSpec.assertCodec
      s
      ActivationProhibition.codec
      ( ActivationProhibition.MkActivationProhibition
          Affected.Attached
          Filter.Codec.everyActivation {ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility}
          Nothing
      )
      " {\"affected\":{\"type\":\"Attached\"},\"criteria\":{\"whichKind\":\"NonManaAbility\"}} "
  -- CR 116.2d: Volrath's Curse names the ability its own ignore refers to, and
  -- names it on all three of the rows that one sentence declares.
  Spec.it s "MkActivationProhibition, a named ability" $
    CommonSpec.assertCodec
      s
      ActivationProhibition.codec
      ( ActivationProhibition.MkActivationProhibition
          Affected.Attached
          Filter.Codec.everyActivation
          (Just (AbilityName.MkAbilityName (Text.pack "this effect")))
      )
      " {\"affected\":{\"type\":\"Attached\"},\"name\":\"this effect\"} "
  -- Serra Bestiary's "with {T} in their costs".
  Spec.it s "MkActivationProhibition, a named cost" $
    CommonSpec.assertCodec
      s
      ActivationProhibition.codec
      ( ActivationProhibition.MkActivationProhibition
          Affected.Attached
          Filter.Codec.everyActivation {ActivationCriteria.whichCost = ProhibitedCost.WithTapSymbol}
          Nothing
      )
      " {\"affected\":{\"type\":\"Attached\"},\"criteria\":{\"whichCost\":\"WithTapSymbol\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ActivationProhibition.codec
