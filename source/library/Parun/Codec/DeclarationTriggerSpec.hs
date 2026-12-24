{-# LANGUAGE Safe #-}

module Parun.Codec.DeclarationTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DeclarationTrigger as DeclarationTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DeclarationTrigger" $ do
  -- Boggart Prankster's "whenever you attack".
  Spec.it s "no count writes no key" $
    CommonSpec.assertCodec
      s
      DeclarationTrigger.codec
      (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You Nothing TriggerFrequency.EveryTime Nothing Batching.EachOccurrence)
      " {\"player\":\"You\"} "
  -- Hermes, Overseer of Elpis' "whenever you attack with one or more Birds".
  Spec.it s "a count writes its key" $
    CommonSpec.assertCodec
      s
      DeclarationTrigger.codec
      (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.Opponent (Just (AttackCount.MkAttackCount AttackMeasure.Creatures 1 (Filter.HasSubtype Subtype.Bird))) TriggerFrequency.EveryTime Nothing Batching.EachOccurrence)
      " {\"player\":\"Opponent\",\"attackers\":{\"floor\":1,\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Bird\"}}} "
  -- Desert Were-Worm's "for the first time each turn".
  Spec.it s "a first-time frequency writes its key" $
    CommonSpec.assertCodec
      s
      DeclarationTrigger.codec
      (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You (Just (AttackCount.MkAttackCount AttackMeasure.TotalPower 12 (Filter.And []))) TriggerFrequency.FirstTimeEachTurn Nothing Batching.EachOccurrence)
      " {\"player\":\"You\",\"attackers\":{\"measure\":\"TotalPower\",\"floor\":12,\"filter\":{\"type\":\"And\",\"value\":[]}},\"frequency\":\"FirstTimeEachTurn\"} "
  -- The Chief Warg's "whenever you attack while you control ...".
  Spec.it s "a condition writes its key" $
    CommonSpec.assertCodec
      s
      DeclarationTrigger.codec
      (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You Nothing TriggerFrequency.EveryTime (Just (Condition.Compares (Compares.MkCompares (Quantity.Literal 1) Comparison.AtLeast (Quantity.Literal 2)))) Batching.EachOccurrence)
      " {\"player\":\"You\",\"while\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":1},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":2}}}} "
  -- Lightmine Field's "whenever one or more creatures attack".
  Spec.it s "a combined attack writes its batching" $
    CommonSpec.assertCodec
      s
      DeclarationTrigger.codec
      (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.AnyPlayer Nothing TriggerFrequency.EveryTime Nothing Batching.OneOrMore)
      " {\"player\":\"AnyPlayer\",\"batching\":\"OneOrMore\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DeclarationTrigger.codec
