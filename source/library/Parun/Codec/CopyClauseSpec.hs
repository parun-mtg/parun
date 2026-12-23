{-# LANGUAGE Safe #-}

module Parun.Codec.CopyClauseSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyClause as CopyClause
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.WithCounters as WithCounters

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyClause" $ do
  -- CR 707.9b: Quicksilver Gargantuan's unconditional "except it's 7/7", the
  -- condition and counters keys defaulted away.
  Spec.it s "MkCopyClause, unconditional exceptions" $
    CommonSpec.assertCodec
      s
      (CopyClause.codec Common.text)
      (CopyClause.MkCopyClause Nothing [CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness 7 7))] Nothing False)
      " {\"exceptions\":[{\"type\":\"SetPowerToughness\",\"value\":{\"type\":\"Numbers\",\"value\":{\"power\":7,\"toughness\":7}}}]} "
  -- CR 707.9e: Altered Ego's counters alone.
  Spec.it s "MkCopyClause, unconditional counters" $
    CommonSpec.assertCodec
      s
      (CopyClause.codec Common.text)
      (CopyClause.MkCopyClause Nothing [] (Just (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.Literal 1))) False)
      " {\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}}]} "
  -- CR 707.9: Vizier of Many Faces' colour, under its embalmed condition.
  Spec.it s "MkCopyClause, a condition" $
    CommonSpec.assertCodec
      s
      (CopyClause.codec Common.text)
      (CopyClause.MkCopyClause (Just (Condition.Compares (Compares.MkCompares (Quantity.HasDesignation Designation.Embalmed) Comparison.AtLeast (Quantity.Literal 1)))) [CopyException.SetColors ChangeMode.Replace (Set.singleton Color.White)] Nothing False)
      " {\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"HasDesignation\",\"value\":\"Embalmed\"},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}},\"exceptions\":[{\"type\":\"SetColors\",\"value\":{\"mode\":\"Replace\",\"colors\":[\"White\"]}}]} "
  -- CR 707.9e: Dominion Saboteur's copied counters alone.
  Spec.it s "MkCopyClause, copied counters" $
    CommonSpec.assertCodec
      s
      (CopyClause.codec Common.text)
      (CopyClause.MkCopyClause Nothing [] Nothing True)
      " {\"copiedCounters\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (CopyClause.codec Common.text)
