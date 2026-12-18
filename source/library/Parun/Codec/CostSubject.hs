{-# LANGUAGE Safe #-}

module Parun.Codec.CostSubject where

import qualified Parun.Codec.ActivationCriteria as ActivationCriteria
import qualified Parun.Codec.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CostSubject as CostSubject

codec :: Codec.Codec CostSubject.CostSubject
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Spells" CostSubject.Spells,
      Arm.payload "Activations" (ActivationCriteria.codec Keyword.codec) CostSubject.Activations (\x -> case x of CostSubject.Activations y -> Just y; _ -> Nothing),
      Arm.payload "SpecialActions" CostedSpecialAction.codec CostSubject.SpecialActions (\x -> case x of CostSubject.SpecialActions y -> Just y; _ -> Nothing),
      Arm.payload "KeywordCosts" KeywordFamily.codec CostSubject.KeywordCosts (\x -> case x of CostSubject.KeywordCosts y -> Just y; _ -> Nothing)
    ]

tagOf :: CostSubject.CostSubject -> String
tagOf x = case x of
  CostSubject.Spells {} -> "Spells"
  CostSubject.Activations {} -> "Activations"
  CostSubject.SpecialActions {} -> "SpecialActions"
  CostSubject.KeywordCosts {} -> "KeywordCosts"
