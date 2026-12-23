{-# LANGUAGE Safe #-}

module Parun.Codec.ActiveRuleWaiverSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActiveRuleWaiver" $ do
  -- CR 611.2c. Distinct numbers in every numeric field, so a swap cannot pass.
  Spec.it s "a class of creatures attacking doesn't tap" $
    CommonSpec.assertCodec
      s
      ActiveRuleWaiver.codec
      ActiveRuleWaiver.MkActiveRuleWaiver
        { ActiveRuleWaiver.source = ObjectId.MkObjectId 1,
          ActiveRuleWaiver.controller = PlayerId.MkPlayerId 4,
          ActiveRuleWaiver.timestamp = Timestamp.MkTimestamp 2,
          ActiveRuleWaiver.expiry = Expiry.AtCleanup,
          ActiveRuleWaiver.affected = Filter.HasCardType CardType.Creature,
          ActiveRuleWaiver.waives = RuleWaiver.AttackTap,
          ActiveRuleWaiver.while = Just (Condition.All [])
        }
      " {\"source\":1,\"controller\":4,\"timestamp\":2,\"expiry\":{\"type\":\"AtCleanup\"},\"affected\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"waives\":\"AttackTap\",\"while\":{\"type\":\"All\",\"value\":[]}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ActiveRuleWaiver.codec
