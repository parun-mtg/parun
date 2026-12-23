{-# LANGUAGE Safe #-}

module Parun.Codec.LimitUnlessSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LimitUnless as LimitUnless
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.LimitUnless as LimitUnless
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LimitUnless" $ do
  -- "limit" and not "affected": a bound names no blocker, and the key set is
  -- what tells a reader of the card file which payload shape this is.
  Spec.it s "MkLimitUnless, unless elided" $
    CommonSpec.assertCodec
      s
      LimitUnless.codec
      (LimitUnless.MkLimitUnless {LimitUnless.limit = Quantity.Literal 1, LimitUnless.comparison = Comparison.AtMost, LimitUnless.attackers = Nothing, LimitUnless.counting = Nothing, LimitUnless.unless = Nothing})
      " {\"limit\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "MkLimitUnless, unless written" $
    CommonSpec.assertCodec
      s
      LimitUnless.codec
      ( LimitUnless.MkLimitUnless
          { LimitUnless.limit = Quantity.Literal 2,
            LimitUnless.comparison = Comparison.AtMost,
            LimitUnless.attackers = Nothing,
            LimitUnless.counting = Nothing,
            LimitUnless.unless =
              Just $
                Condition.Compares
                  (Compares.MkCompares (Quantity.Literal 1) Comparison.AtLeast (Quantity.Literal 1))
          }
      )
      " {\"limit\":{\"type\":\"Literal\",\"value\":2},\"unless\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":1},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}}} "
  Spec.it s "MkLimitUnless, attackers written" $
    CommonSpec.assertCodec
      s
      LimitUnless.codec
      (LimitUnless.MkLimitUnless {LimitUnless.limit = Quantity.Literal 1, LimitUnless.comparison = Comparison.AtMost, LimitUnless.attackers = Just (Affected.Matching Filter.IsSource), LimitUnless.counting = Nothing, LimitUnless.unless = Nothing})
      " {\"limit\":{\"type\":\"Literal\",\"value\":1},\"attackers\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}}} "
  -- Phyrexian Colossus: the comparison is written once it is not AtMost.
  Spec.it s "MkLimitUnless, comparison written" $
    CommonSpec.assertCodec
      s
      LimitUnless.codec
      (LimitUnless.MkLimitUnless {LimitUnless.limit = Quantity.Literal 3, LimitUnless.comparison = Comparison.AtLeast, LimitUnless.attackers = Just (Affected.Matching Filter.IsSource), LimitUnless.counting = Nothing, LimitUnless.unless = Nothing})
      " {\"limit\":{\"type\":\"Literal\",\"value\":3},\"comparison\":\"AtLeast\",\"attackers\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}}} "
  -- Tromokratis: only the blockers `counting` matches count.
  Spec.it s "MkLimitUnless, counting written" $
    CommonSpec.assertCodec
      s
      LimitUnless.codec
      (LimitUnless.MkLimitUnless {LimitUnless.limit = Quantity.Literal 2, LimitUnless.comparison = Comparison.AtLeast, LimitUnless.attackers = Just (Affected.Matching Filter.IsSource), LimitUnless.counting = Just (Affected.Matching Filter.IsToken), LimitUnless.unless = Nothing})
      " {\"limit\":{\"type\":\"Literal\",\"value\":2},\"comparison\":\"AtLeast\",\"attackers\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"counting\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsToken\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LimitUnless.codec
