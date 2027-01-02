{-# LANGUAGE Safe #-}

module Parun.Codec.AttackTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackTrigger as AttackTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackTrigger" $ do
  Spec.it s "Attacker" $
    CommonSpec.assertCodec
      s
      AttackTrigger.codec
      (AttackTrigger.Attacker (AttackerTrigger.MkAttackerTrigger Filter.IsSource AttackerTarget.AnyTarget AttackCompany.AnyCompany TriggerFrequency.EveryTime Nothing))
      " {\"type\":\"Attacker\",\"value\":{}} "
  Spec.it s "Attacked" $
    CommonSpec.assertCodec
      s
      AttackTrigger.codec
      (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger Nothing AttackedSubject.Source Nothing))
      " {\"type\":\"Attacked\",\"value\":{\"attacked\":{\"type\":\"Source\"}}} "
  Spec.it s "Declaration" $
    CommonSpec.assertCodec
      s
      AttackTrigger.codec
      (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.AnyPlayer Nothing TriggerFrequency.EveryTime Nothing Batching.EachOccurrence))
      " {\"type\":\"Declaration\",\"value\":{\"player\":\"AnyPlayer\"}} "
  Spec.it s "Banded" $
    CommonSpec.assertCodec
      s
      AttackTrigger.codec
      (AttackTrigger.Banded (AttackCount.MkAttackCount AttackMeasure.Creatures 2 (Filter.And [])))
      " {\"type\":\"Banded\",\"value\":{\"floor\":2,\"filter\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "Unblocked" $
    CommonSpec.assertCodec
      s
      AttackTrigger.codec
      (AttackTrigger.Unblocked UnblockedTrigger.defaultValue)
      " {\"type\":\"Unblocked\",\"value\":{}} "
