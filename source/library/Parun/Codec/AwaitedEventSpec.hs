{-# LANGUAGE Safe #-}

module Parun.Codec.AwaitedEventSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AwaitedEvent as AwaitedEvent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AwaitedEvent as AwaitedEvent
import qualified Parun.Types.AwaitedRoll as AwaitedRoll
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AwaitedEvent" $ do
  -- CR 610.3 / 726: the player whose opponent's crowning is awaited.
  Spec.it s "an opponent crowned" $
    CommonSpec.assertCodec
      s
      AwaitedEvent.codec
      (AwaitedEvent.OpponentCrowned (PlayerId.MkPlayerId 1))
      " {\"type\":\"OpponentCrowned\",\"value\":1} "
  Spec.it s "CR 901.11 a planeswalk" $
    CommonSpec.assertCodec
      s
      AwaitedEvent.codec
      AwaitedEvent.Planeswalked
      " {\"type\":\"Planeswalked\"} "
  Spec.it s "CR 706.2 a roll to visit" $
    CommonSpec.assertCodec
      s
      AwaitedEvent.codec
      (AwaitedEvent.DieRolled AwaitedRoll.MkAwaitedRoll {AwaitedRoll.controller = PlayerId.MkPlayerId 1, AwaitedRoll.roll = RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.AtMost, RollTrigger.result = RolledNumber.Stated 3, RollTrigger.roll = RollKind.ToVisit, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.FinalResult, RollTrigger.nth = Nothing}})
      " {\"type\":\"DieRolled\",\"value\":{\"controller\":1,\"roll\":{\"roller\":\"You\",\"comparison\":\"AtMost\",\"result\":{\"type\":\"Stated\",\"value\":3},\"roll\":\"ToVisit\"}}} "
