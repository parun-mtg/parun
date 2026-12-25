{-# LANGUAGE Safe #-}

module Parun.Codec.SpendTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.FaceSpec as FaceSpec
import qualified Parun.Codec.SpendTrigger as SpendTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SpendTrigger as SpendTrigger

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpendTrigger" $ do
  Spec.it s "every field written out" $
    CommonSpec.assertCodec
      s
      SpendTrigger.codec
      SpendTrigger.MkSpendTrigger
        { SpendTrigger.casts = Filter.HasCardType CardType.Instant,
          SpendTrigger.activations = True,
          SpendTrigger.spender = PlayerRelation.You,
          SpendTrigger.ability = FaceSpec.minimalTriggeredAbility,
          SpendTrigger.source = ObjectId.MkObjectId 4,
          SpendTrigger.controller = PlayerId.MkPlayerId 0,
          SpendTrigger.expiry = Just Expiry.AtCleanup
        }
      ( " {\"casts\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"activations\":true,\"spender\":\"You\","
          <> "\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0,\"expiry\":{\"type\":\"AtCleanup\"}} "
      )
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SpendTrigger.codec
