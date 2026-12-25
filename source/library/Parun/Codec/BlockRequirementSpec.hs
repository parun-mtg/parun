{-# LANGUAGE Safe #-}

module Parun.Codec.BlockRequirementSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockRequirement as BlockRequirement
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockRequirement" $ do
  -- Lure's shape (CR 303.4m): the enchanted creature IS the attacker every
  -- creature able to block must block, so the subject axis is absent.
  Spec.it s "MkBlockRequirement" $
    CommonSpec.assertCodec
      s
      BlockRequirement.codec
      (BlockRequirement.MkBlockRequirement Nothing (Just Affected.Attached) Nothing RequirementArity.EachSubject (RequiredBlockers.AtLeast 1))
      " {\"attacker\":{\"type\":\"Attached\"}} "
  -- Razorgrass Screen's shape: the requirement names its own source and no
  -- attacker, so the object axis is the absent one.
  Spec.it s "MkBlockRequirement with no attacker" $
    CommonSpec.assertCodec
      s
      BlockRequirement.codec
      (BlockRequirement.MkBlockRequirement (Just Affected.Attached) Nothing Nothing RequirementArity.EachSubject (RequiredBlockers.AtLeast 1))
      " {\"subject\":{\"type\":\"Attached\"}} "
  -- Seton's Desire's shape: CR 509.1c's second reading, "or that it must block
  -- if some condition is met", written as an "as long as" clause (CR 611.3a)
  -- over the cards in the controller's graveyard -- the same threshold clause
  -- Parun.Codec.AttackRequirementSpec spells for Otarian Juggernaut.
  Spec.it s "a gated requirement" $
    CommonSpec.assertCodec
      s
      BlockRequirement.codec
      ( BlockRequirement.MkBlockRequirement
          Nothing
          (Just Affected.Attached)
          ( Just
              ( Condition.Compares
                  ( Compares.MkCompares
                      ( Quantity.Count
                          Count.MkCount
                            { Count.scope = Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You)),
                              Count.filter = Filter.And [],
                              Count.aggregation = Aggregation.Members
                            }
                      )
                      Comparison.AtLeast
                      (Quantity.Literal 7)
                  )
              )
          )
          RequirementArity.EachSubject
          (RequiredBlockers.AtLeast 1)
      )
      " {\"attacker\":{\"type\":\"Attached\"},\"while\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Count\",\"value\":{\"aggregation\":{\"type\":\"Members\"},\"filter\":{\"type\":\"And\",\"value\":[]},\"scope\":{\"type\":\"InZone\",\"value\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}}}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":7}}}} "
  -- Gaea's Protector's shape: CR 509.1c read as ONE requirement over every able
  -- blocker, with the object axis naming the card printing it.
  Spec.it s "a group requirement" $
    CommonSpec.assertCodec
      s
      BlockRequirement.codec
      (BlockRequirement.MkBlockRequirement Nothing (Just (Affected.Matching Filter.IsSource)) Nothing RequirementArity.AnySubject (RequiredBlockers.AtLeast 1))
      " {\"attacker\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"arity\":\"AnySubject\"} "
  -- Nacatl War-Pride's shape: Gaea's Protector's group, obeyed by exactly one
  -- blocker.
  Spec.it s "an exactly-one group requirement" $
    CommonSpec.assertCodec
      s
      BlockRequirement.codec
      (BlockRequirement.MkBlockRequirement Nothing (Just (Affected.Matching Filter.IsSource)) Nothing RequirementArity.AnySubject RequiredBlockers.ExactlyOne)
      " {\"attacker\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"arity\":\"AnySubject\",\"blockers\":{\"type\":\"ExactlyOne\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlockRequirement.codec
