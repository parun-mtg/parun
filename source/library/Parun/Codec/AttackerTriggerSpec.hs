{-# LANGUAGE Safe #-}

module Parun.Codec.AttackerTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackerTrigger as AttackerTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackerTrigger" $ do
  -- Hanweir Garrison's "whenever this creature attacks".
  Spec.it s "the defaults write no key" $
    CommonSpec.assertCodec
      s
      AttackerTrigger.codec
      (AttackerTrigger.MkAttackerTrigger Filter.IsSource AttackerTarget.AnyTarget AttackCompany.AnyCompany TriggerFrequency.EveryTime Nothing)
      " {} "
  -- Every key away from its default, so a codec dropping any one would fail
  -- rather than round-trip the default.
  Spec.it s "every key writes itself" $
    CommonSpec.assertCodec
      s
      AttackerTrigger.codec
      ( AttackerTrigger.MkAttackerTrigger
          Filter.IsToken
          (AttackerTarget.Defending PlayerRelation.You)
          (AttackCompany.Alone AloneAmong.EveryAttacker)
          TriggerFrequency.FirstTimeEachTurn
          (Just (Condition.Compares (Compares.MkCompares (Quantity.Literal 0) Comparison.Exactly (Quantity.Literal 0))))
      )
      " {\"creature\":{\"type\":\"IsToken\"},\"target\":{\"type\":\"Defending\",\"value\":\"You\"},\"company\":{\"type\":\"Alone\"},\"frequency\":\"FirstTimeEachTurn\",\"while\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":0},\"comparison\":\"Exactly\",\"threshold\":{\"type\":\"Literal\",\"value\":0}}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackerTrigger.codec
