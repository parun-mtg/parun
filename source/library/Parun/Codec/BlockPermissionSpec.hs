{-# LANGUAGE Safe #-}

module Parun.Codec.BlockPermissionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockPermission as BlockPermission
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockPermission" $ do
  -- Echo Circlet's shape (CR 301.5f): the equipped creature is the one that may
  -- block one creature more than CR 509.1a allows.
  Spec.it s "MkBlockPermission" $
    CommonSpec.assertCodec
      s
      BlockPermission.codec
      (BlockPermission.MkBlockPermission Affected.Attached (Just (Quantity.Literal 1)) Nothing)
      " {\"affected\":{\"type\":\"Attached\"},\"additional\":{\"type\":\"Literal\",\"value\":1}} "
  -- Palace Guard's: "any number of creatures", an explicit null rather than an
  -- absent key.
  Spec.it s "an unbounded permission" $
    CommonSpec.assertCodec
      s
      BlockPermission.codec
      (BlockPermission.MkBlockPermission (Affected.Matching Filter.IsSource) Nothing Nothing)
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"additional\":null} "
  -- Entourage of Trest's: "as long as you're the monarch" (CR 611.3a, 726.1).
  Spec.it s "a gated permission" $
    CommonSpec.assertCodec
      s
      BlockPermission.codec
      ( BlockPermission.MkBlockPermission
          (Affected.Matching Filter.IsSource)
          (Just (Quantity.Literal 1))
          (Just (Condition.Compares (Compares.MkCompares (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) (PlayerRef.Relative PlayerRelation.You) CrownMoment.Now)) Comparison.AtLeast (Quantity.Literal 1))))
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"additional\":{\"type\":\"Literal\",\"value\":1},\"while\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"IsMonarch\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}}} "
  -- Kemba's Legion's: the arity itself is counted (CR 301.5a), so "additional"
  -- holds a whole Quantity rather than a number.
  Spec.it s "a counted permission" $
    CommonSpec.assertCodec
      s
      BlockPermission.codec
      ( BlockPermission.MkBlockPermission
          (Affected.Matching Filter.IsSource)
          ( Just
              ( Quantity.Count
                  Count.MkCount
                    { Count.scope = Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)),
                      Count.filter = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment), Filter.IsAttachedTo Anchor.Source],
                      Count.aggregation = Aggregation.Members
                    }
              )
          )
          Nothing
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"additional\":{\"type\":\"Count\",\"value\":{\"aggregation\":{\"type\":\"Members\"},\"filter\":{\"type\":\"And\",\"value\":[{\"type\":\"HasSubtype\",\"value\":\"Equipment\"},{\"type\":\"IsAttachedTo\",\"value\":{\"type\":\"Source\"}}]},\"scope\":{\"type\":\"InZone\",\"value\":{\"zone\":\"Battlefield\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}}}}} "
