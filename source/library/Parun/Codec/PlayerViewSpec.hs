{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerViewSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EndedGameSpec as EndedGameSpec
import qualified Parun.Codec.ObjectViewSpec as ObjectViewSpec
import qualified Parun.Codec.PlayerView as PlayerView
import qualified Parun.Codec.SeatViewSpec as SeatViewSpec
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Undoing as Undoing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerView" $ do
  Spec.it s "every key" $
    CommonSpec.assertCodec s PlayerView.codec testView testViewJson
  -- CR 807.5: a parked Grand Melee turn's stack, empty, under marker 2.
  Spec.it s "a parked stack" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.parkedStacks = Map.singleton 2 []}
      (viewJsonWith ",\"parkedStacks\":{\"2\":[]}")
  -- CR 508.1b / 509.1a: an attacker, what it attacks, and its blocker.
  Spec.it s "combat" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.attackers = Map.singleton (ObjectId.MkObjectId 5) (AttackTarget.OfPlayer (PlayerId.MkPlayerId 0)), PlayerView.blockers = Map.singleton (ObjectId.MkObjectId 5) (Set.singleton (ObjectId.MkObjectId 6))}
      (viewJsonWith ",\"attackers\":{\"5\":{\"type\":\"OfPlayer\",\"value\":0}},\"blockers\":{\"5\":[6]}")
  Spec.it s "CR 508.1e a band" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.bands = [Set.fromList [ObjectId.MkObjectId 5, ObjectId.MkObjectId 7]]}
      (viewJsonWith ",\"bands\":[[5,7]]")
  Spec.it s "CR 730.1a a subgame that ended" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.endedGames = Seq.singleton EndedGameSpec.testEnded}
      (viewJsonWith (",\"endedGames\":[" <> EndedGameSpec.testEndedJson <> "]"))
  -- CR 726.1 / 727.1 / 732.1: the game's designations; CR 702.26b / 408.1:
  -- the phased-out permanents and the command zone.
  Spec.it s "designations, phased-out permanents and the command zone" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.crowns = Map.fromList [(Crown.Monarch, PlayerId.MkPlayerId 0), (Crown.HeadChef, PlayerId.MkPlayerId 1)], PlayerView.initiative = Just (PlayerId.MkPlayerId 1), PlayerView.daytime = Just Daytime.Night, PlayerView.phasedOut = [ObjectViewSpec.hidden], PlayerView.command = [ObjectViewSpec.hidden]}
      (viewJsonWith (",\"phasedOut\":[" <> ObjectViewSpec.hiddenJson <> "],\"command\":[" <> ObjectViewSpec.hiddenJson <> "],\"monarch\":0,\"headChef\":1,\"initiative\":1,\"daytime\":\"Night\""))
  -- CR 500.1 / 500.8: the steps still scheduled, and an extra step.
  Spec.it s "the steps to come and an extra step" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.remaining = Seq.singleton Phase.PostcombatMain, PlayerView.extra = True}
      (Text.unpack (Text.Extra.replace ('"' :| "phase\":{\"type\":\"PrecombatMain\"},") (Text.pack "\"phase\":{\"type\":\"PrecombatMain\"},\"remaining\":[{\"type\":\"PostcombatMain\"}],\"extra\":true,") (Text.pack testViewJson)))
  -- CR 103.5 / 103.8: a mulligan, before the first turn begins.
  Spec.it s "before the first turn" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.begun = False}
      (Text.unpack (Text.Extra.replace ('"' :| "turn\":3,") (Text.pack "\"turn\":3,\"begun\":false,") (Text.pack testViewJson)))
  Spec.it s "a view of no seat's" $
    CommonSpec.assertCodec
      s
      PlayerView.codec
      testView {PlayerView.viewer = Nothing}
      (Text.unpack (Text.Extra.replace ('"' :| "viewer\":0,") (Text.pack "\"viewer\":null,") (Text.pack testViewJson)))
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerView.codec

testView :: PlayerView.PlayerView
testView =
  PlayerView.MkPlayerView
    { PlayerView.viewer = Just (PlayerId.MkPlayerId 0),
      PlayerView.game = 2,
      PlayerView.turn = 3,
      PlayerView.begun = True,
      PlayerView.phase = Phase.PrecombatMain,
      PlayerView.remaining = Seq.empty,
      PlayerView.extra = False,
      PlayerView.active = PlayerId.MkPlayerId 1,
      PlayerView.priority = Just (PlayerId.MkPlayerId 1),
      PlayerView.seats = [SeatViewSpec.testSeat],
      PlayerView.battlefield = [],
      PlayerView.phasedOut = [],
      PlayerView.command = [],
      PlayerView.stack = [],
      PlayerView.attackers = Map.empty,
      PlayerView.blockers = Map.empty,
      PlayerView.bands = [],
      PlayerView.parkedStacks = Map.empty,
      PlayerView.witnessed = [],
      PlayerView.witnessedLastTurn = [],
      PlayerView.endedGames = Seq.empty,
      PlayerView.crowns = Map.empty,
      PlayerView.initiative = Nothing,
      PlayerView.daytime = Nothing,
      PlayerView.result = Just (Result.Won (PlayerId.MkPlayerId 1)),
      PlayerView.undone = Just Undoing.UnpaidCost
    }

testViewJson :: String
testViewJson = viewJsonWith ""

-- | testView's JSON with these keys after its stack's.
viewJsonWith :: String -> String
viewJsonWith afterStack =
  "{\"viewer\":0,\"game\":2,\"turn\":3,\"phase\":{\"type\":\"PrecombatMain\"},\"active\":1,\"priority\":1,\"seats\":["
    <> SeatViewSpec.testSeatJson
    <> "],\"battlefield\":[],\"stack\":[]"
    <> afterStack
    <> ",\"witnessed\":[],\"witnessedLastTurn\":[],\"result\":"
    <> wonJson
    <> ",\"undone\":{\"type\":\"UnpaidCost\"}}"

wonJson :: String
wonJson = "{\"type\":\"Won\",\"value\":1}"
