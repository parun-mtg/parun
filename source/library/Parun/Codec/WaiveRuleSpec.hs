{-# LANGUAGE Safe #-}

module Parun.Codec.WaiveRuleSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.WaiveRule as WaiveRule
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.WaiveRule as WaiveRule

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.WaiveRule" $ do
  -- CR 611.2c. Every key.
  Spec.it s "MkWaiveRule, every key" $
    CommonSpec.assertCodec
      s
      WaiveRule.codec
      ( WaiveRule.MkWaiveRule
          { WaiveRule.duration = Duration.UntilEndOfCombat,
            WaiveRule.affected = Filter.HasCardType CardType.Creature,
            WaiveRule.waives = RuleWaiver.AttackTap,
            WaiveRule.while = Just (Condition.All [])
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfCombat\"},\"affected\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"waives\":\"AttackTap\",\"while\":{\"type\":\"All\",\"value\":[]}} "
  Spec.it s "omits an absent while" $
    CommonSpec.assertCodec
      s
      WaiveRule.codec
      (WaiveRule.MkWaiveRule Duration.UntilEndOfTurn (Filter.HasCardType CardType.Creature) RuleWaiver.Defender Nothing)
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"affected\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"waives\":\"Defender\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s WaiveRule.codec
