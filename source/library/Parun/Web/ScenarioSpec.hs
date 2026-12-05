{-# LANGUAGE Safe #-}

module Parun.Web.ScenarioSpec where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified GHC.Stack as Stack
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Spec as Spec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Entrant as Entrant
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.Label as Label
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.ScenarioFailure as ScenarioFailure
import qualified Parun.Types.Start as Start
import qualified Parun.Web.History as History
import qualified Parun.Web.HistorySpec as HistorySpec
import qualified Parun.Web.Replay as Web.Replay
import qualified Parun.Web.Scenario as Web.Scenario

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Scenario" $ do
  let parsed :: (Stack.HasCallStack) => String -> Scenario.Type.Scenario
      parsed = either (error . Text.unpack) id . Load.parse . Encoding.encodeUtf8 . Text.pack
      -- Two seats on a board, two positions on one turn.
      board = parsed "{\"description\":\"A board.\",\"board\":{\"active\":\"alice\",\"step\":\"BeginningOfCombat\",\"seats\":[{\"name\":\"alice\"},{\"name\":\"bob\"}]},\"timeline\":[{\"turn\":1,\"step\":\"BeginningOfCombat\",\"player\":\"alice\",\"check\":{\"Defenders\":{\"players\":[\"bob\"]}}},{\"turn\":1,\"step\":\"BeginningOfCombat\",\"player\":\"alice\",\"check\":{\"Defenders\":{\"players\":[\"bob\"]}}}]}"
      entrant label deck = Entrant.MkEntrant (Label.MkLabel (Text.pack label)) (fmap Text.pack deck) GraveyardOrder.Indifferent
      dealt :: Scenario.Type.Scenario
      dealt = board {Scenario.Type.start = Start.FromDecks GameSettings.plain (NonEmpty.fromList [entrant "player1" ["Name: Elves", "20 Forest"], entrant "player2" ["20 Swamp"]]) Nothing Nothing}
      alice = PlayerId.MkPlayerId 0
      bob = PlayerId.MkPlayerId 1

  Spec.describe s "nameOf" $ do
    Spec.it s "names a path by where it lies beneath the root, less its extension" $ do
      Spec.assertEqWith s "nested" (Web.Scenario.nameOf "data/scenarios" "data/scenarios/rules/601 cast.json") (Text.pack "rules/601 cast")
      Spec.assertEqWith s "no extension" (Web.Scenario.nameOf "root" "root/notes.txt") (Text.pack "notes.txt")

  Spec.describe s "seatsOf" $ do
    Spec.it s "numbers each seat in seating order, by its label" $ do
      Spec.assertEqWith s "board" (Web.Scenario.seatsOf board) [(alice, Text.pack "alice"), (bob, Text.pack "bob")]
      Spec.assertEqWith s "decks" (Web.Scenario.seatsOf dealt) [(alice, Text.pack "player1"), (bob, Text.pack "player2")]

  Spec.describe s "placesOf" $ do
    Spec.it s "names a board's seats as the board stands" $ do
      Spec.assertEq s (Web.Scenario.placesOf Nothing board) [Text.pack "alice, as the board stands", Text.pack "bob, as the board stands"]

    Spec.it s "names each dealt deck by its list's name, else by its seat's label" $ do
      Spec.assertEq s (Web.Scenario.placesOf Nothing dealt) [Text.pack "Elves", Text.pack "player2"]

    Spec.it s "names a game finished here's decks as its match-up did, a seat each" $ do
      Spec.assertEqWith s "matched" (Web.Scenario.placesOf (Just HistorySpec.game) dealt) (fmap History.deck (History.seats HistorySpec.game))
      Spec.assertEqWith s "a seat short" (Web.Scenario.placesOf (Just HistorySpec.game {History.seats = take 1 (History.seats HistorySpec.game)}) dealt) [Text.pack "Elves", Text.pack "player2"]

  Spec.describe s "importedOf" $ do
    Spec.it s "keeps a downloaded game's file as a game imported: each seat a person's, in its last entry's turn, with no result" $ do
      let imported :: History.Game
          imported = either (error . Text.unpack) (Web.Scenario.importedOf 5 60 (Text.pack "build")) (History.scenarioOf HistorySpec.scenario)
      Spec.assertEqWith s "imported" (History.imported imported) True
      Spec.assertEqWith s "when" (History.key imported, History.offset imported, History.build imported) (Text.pack "5", 60, Text.pack "build")
      Spec.assertEqWith s "turn" (History.turns imported) 7
      Spec.assertEqWith s "said" (History.said imported) []
      Spec.assertEqWith s "seats" (History.seats imported) (fmap (\deck -> History.MkSeat History.MkPerson (Text.pack deck) Nothing Set.empty Nothing) ["player1", "player2"])
      Spec.assertEqWith s "views the first seat" (History.viewerLabel imported) Nothing

    Spec.it s "keeps a board's scenario with each seat as the board stands" $ do
      let imported = Web.Scenario.importedOf 5 0 (Text.pack "build") board
      Spec.assertEqWith s "decks" (fmap History.deck (History.seats imported)) (Web.Scenario.placesOf Nothing board)
      Spec.assertEqWith s "turn" (History.turns imported) 1

  Spec.describe s "frameOf" $ do
    let lookUp :: CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)
        lookUp = const (Right Nothing)
        failure = ScenarioFailure.MkDuplicateLabel (Label.MkLabel (Text.pack "alice"))
        frame = Web.Scenario.frameOf lookUp Map.empty (Text.pack "a-board") board (Web.Scenario.seatsOf board) 2 True 1 (Left failure) bob Nothing
    Spec.it s "shows a failed run's failure, and no board" $ do
      Spec.assertEqWith s "failure" (Web.Replay.failure frame) (Just (Scenario.render failure))
      Spec.assertEqWith s "board" (Web.Replay.board frame) Nothing
      Spec.assertEqWith s "question" (Web.Replay.question frame) Nothing

    Spec.it s "titles the frame by the scenario, at its position, as the seat sees it" $ do
      Spec.assertEqWith s "name" (Web.Replay.name frame) (Text.pack "a-board")
      Spec.assertEqWith s "description" (Web.Replay.description frame) (Text.pack "A board.")
      Spec.assertEqWith s "viewer" (Web.Replay.viewer frame) bob
      Spec.assertEqWith s "position" (Web.Replay.position frame, Web.Replay.positions frame) (1, 2)
      Spec.assertEqWith s "turns" (Web.Replay.turns frame) [0]
      Spec.assertEqWith s "playing" (Web.Replay.playing frame) True
