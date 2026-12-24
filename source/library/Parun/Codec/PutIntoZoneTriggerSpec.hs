{-# LANGUAGE Safe #-}

module Parun.Codec.PutIntoZoneTriggerSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PutIntoZoneTrigger" $ do
  -- Serra Avatar: "put into a graveyard from anywhere".
  Spec.it s "writes only the destination for the defaults" $
    CommonSpec.assertCodec
      s
      PutIntoZoneTrigger.codec
      (PutIntoZoneTrigger.self Zone.Graveyard)
      " {\"to\":\"Graveyard\"} "
  -- Narcomoeba: from the library.
  Spec.it s "round-trips an origin" $
    CommonSpec.assertCodec
      s
      PutIntoZoneTrigger.codec
      (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.from = Set.singleton Zone.Library}
      " {\"from\":[\"Library\"],\"to\":\"Graveyard\"} "
  -- CR 702.55a's haunt: during its resolution.
  Spec.it s "round-trips duringResolution" $
    CommonSpec.assertCodec
      s
      PutIntoZoneTrigger.codec
      (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.duringResolution = True}
      " {\"to\":\"Graveyard\",\"duringResolution\":true} "
  -- Stonebinder's Familiar: cards, into exile, conjured ones included, during
  -- your turn, once per batch.
  Spec.it s "round-trips a Matching card, a created one, a turn and a batch" $
    CommonSpec.assertCodec
      s
      PutIntoZoneTrigger.codec
      (PutIntoZoneTrigger.self Zone.Exile)
        { PutIntoZoneTrigger.card = ActingPermanent.Matching Filter.IsCard,
          PutIntoZoneTrigger.orFromNothing = True,
          PutIntoZoneTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You),
          PutIntoZoneTrigger.batching = Batching.OneOrMore
        }
      " {\"card\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsCard\"}},\"orFromNothing\":true,\"to\":\"Exile\",\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"batching\":\"OneOrMore\"} "
  -- Crawling Sensation: for the first time each turn.
  Spec.it s "round-trips FirstTimeEachTurn" $
    CommonSpec.assertCodec
      s
      PutIntoZoneTrigger.codec
      (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.frequency = TriggerFrequency.FirstTimeEachTurn}
      " {\"to\":\"Graveyard\",\"frequency\":\"FirstTimeEachTurn\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PutIntoZoneTrigger.codec
