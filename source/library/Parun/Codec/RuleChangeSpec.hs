{-# LANGUAGE Safe #-}

module Parun.Codec.RuleChangeSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RuleChange as RuleChange
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ReplacedEvent as ReplacedEvent
import qualified Parun.Types.RuleChange as RuleChange

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RuleChange" $ do
  let trips = CommonSpec.assertCodec s RuleChange.codec
  Spec.it s "Prohibited" $
    trips (RuleChange.Prohibited Prohibition.Block) "{\"type\":\"Prohibited\",\"value\":{\"type\":\"Block\"}}"
  Spec.it s "CannotAttack" $ do
    trips (RuleChange.CannotAttack Nothing) "{\"type\":\"CannotAttack\",\"value\":null}"
    trips
      (RuleChange.CannotAttack (Just (AimedAt.MkAimedAt (AimedPlayers.BoundPlayer (PlayerId.MkPlayerId 1)) (Set.singleton AttackTargetKind.OfPlayer) Nothing)))
      "{\"type\":\"CannotAttack\",\"value\":{\"defenders\":{\"type\":\"BoundPlayer\",\"value\":1},\"kinds\":[\"OfPlayer\"]}}"
  Spec.it s "MustAttack" $
    trips (RuleChange.MustAttack (Just (AttackTarget.OfPlayer (PlayerId.MkPlayerId 1)))) "{\"type\":\"MustAttack\",\"value\":{\"type\":\"OfPlayer\",\"value\":1}}"
  Spec.it s "MustBlock" $
    trips (RuleChange.MustBlock (Just (ObjectId.MkObjectId 3))) "{\"type\":\"MustBlock\",\"value\":3}"
  Spec.it s "MustBeBlocked" $
    trips (RuleChange.MustBeBlocked Nothing) "{\"type\":\"MustBeBlocked\",\"value\":null}"
  Spec.it s "Replaced" $
    trips (RuleChange.Replaced ReplacedEvent.Destruction) "{\"type\":\"Replaced\",\"value\":{\"type\":\"Destruction\"}}"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RuleChange.codec
