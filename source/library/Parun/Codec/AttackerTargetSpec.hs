{-# LANGUAGE Safe #-}

module Parun.Codec.AttackerTargetSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackerTarget as AttackerTarget
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SoleDesignation as SoleDesignation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackerTarget" $ do
  Spec.it s "AnyTarget" $
    CommonSpec.assertCodec s AttackerTarget.codec AttackerTarget.AnyTarget " {\"type\":\"AnyTarget\"} "
  Spec.it s "Defending" $
    CommonSpec.assertCodec s AttackerTarget.codec (AttackerTarget.Defending PlayerRelation.You) " {\"type\":\"Defending\",\"value\":\"You\"} "
  Spec.it s "Permanent" $
    CommonSpec.assertCodec s AttackerTarget.codec (AttackerTarget.Permanent (Filter.HasCardType CardType.Battle)) " {\"type\":\"Permanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Battle\"}} "
  Spec.it s "PlayerWho" $
    CommonSpec.assertCodec
      s
      AttackerTarget.codec
      (AttackerTarget.PlayerWho (Condition.Compares (Compares.MkCompares (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) PlayerRef.Candidate CrownMoment.Now)) Comparison.AtLeast (Quantity.Literal 1))))
      " {\"type\":\"PlayerWho\",\"value\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"IsMonarch\",\"value\":{\"player\":{\"type\":\"Candidate\"}}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackerTarget.codec
