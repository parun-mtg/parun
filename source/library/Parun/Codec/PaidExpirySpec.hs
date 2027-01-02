{-# LANGUAGE Safe #-}

module Parun.Codec.PaidExpirySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PaidExpiry as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.WhileLimit as WhileLimit

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PaidExpiry" $ do
  -- CR 116.2c's price and CR 109.5's baked seat. Runtime-only, Parun.Codec.While's
  -- situation: the one thing that serialises this is a DelayedTrigger (CR 603.7b).
  Spec.it s "MkPaidExpiry, every key" $
    CommonSpec.assertCodec
      s
      Codec.codec
      ( PaidExpiry.MkPaidExpiry
          { PaidExpiry.player = PlayerId.MkPlayerId 0,
            PaidExpiry.cost = Just (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Blue)])) []),
            PaidExpiry.resolution = ObjectId.MkObjectId 7,
            PaidExpiry.orEvent = Just (EventExpiry.MkEventExpiry (PlayerId.MkPlayerId 1) DurationEvent.SourceLeftBattlefield WhileLimit.Unlimited)
          }
      )
      " {\"player\":0,\"cost\":{\"mana\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}]},\"resolution\":7,\"orEvent\":{\"controller\":1,\"event\":{\"type\":\"SourceLeftBattlefield\"}}} "
