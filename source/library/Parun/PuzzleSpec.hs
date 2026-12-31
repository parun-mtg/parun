{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Scenario.Puzzle, the goal a puzzle's game stops at
-- (Parun.Play.Command.branch), how the web client tells both
-- (Parun.Web.Puzzle), and every puzzle under data/puzzles: its
-- solution meets its goal, and neither passing nor playing everything does.
module Parun.PuzzleSpec where

import qualified Control.Monad.IO.Class as MonadIO
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Puzzle as Codec.Puzzle
import qualified Parun.Engine.Script as Script
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Scenario.Puzzle as Puzzle
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Board as Board
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.Goal as Goal
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Puzzle as Puzzle.Type
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.Start as Start
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Puzzle as Web.Puzzle

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> n ()
spec s registry = Spec.describe s "Parun.Scenario.Puzzle" $ do
  let at turn result = S.threePlayerGame {GameState.result = result, GameState.turn = (GameState.turn S.threePlayerGame) {TurnRegisters.turnNumber = turn}}
      judged goal = fmap (\(turn, result) -> Puzzle.judge goal S.alice (at turn result))
      won = Just (Result.Won (pure S.alice))
      lost = Just (Result.Won (pure S.bob))
      drawn = Just Result.Drawn

  Spec.it s "WinBy is met by the solver's win, its last turn's too, and failed by any other result or the turn passing" $ do
    Spec.assertEqWith s "with no result: before, on and past the turn" (judged (Goal.WinBy 2) [(1, Nothing), (2, Nothing), (3, Nothing)]) [Nothing, Nothing, Just False]
    Spec.assertEqWith s "a win: before and on the turn" (judged (Goal.WinBy 2) [(1, won), (2, won)]) [Just True, Just True]
    Spec.assertEqWith s "a loss and a draw" (judged (Goal.WinBy 2) [(2, lost), (2, drawn)]) [Just False, Just False]

  Spec.it s "SurviveTo is met by the turn beginning or the solver's win, and failed by any other result" $ do
    Spec.assertEqWith s "with no result: before, on and past the turn" (judged (Goal.SurviveTo 3) [(2, Nothing), (3, Nothing), (4, Nothing)]) [Nothing, Just True, Just True]
    Spec.assertEqWith s "a win before the turn" (judged (Goal.SurviveTo 3) [(2, won)]) [Just True]
    Spec.assertEqWith s "a loss and a draw, before the turn and on it" (judged (Goal.SurviveTo 3) [(2, lost), (2, drawn), (3, lost), (3, drawn)]) (replicate 4 (Just False))

  Spec.it s "a goal is said as this turn's only where it is the board's" $ do
    puzzle <- decoded s attackFirst
    let said goal = Web.Puzzle.goal puzzle {Puzzle.Type.goal = goal}
    Spec.assertEq s (fmap said [Goal.WinBy 1, Goal.WinBy 2, Goal.SurviveTo 3]) (fmap Text.pack ["Win this turn", "Win by the end of turn 2", "Survive until turn 3 begins"])

  Spec.it s "a puzzle's ending is the judge's, for the game's result or else the turn that settled it" $ do
    let ended goal turn result = Web.Puzzle.ended Wording.unnamed goal (result, at turn result)
        told verdict = Just . (,) verdict . fmap Text.pack
    Spec.assertEqWith s "won" (ended (Goal.WinBy 2) 2 won) (told Ending.MkWon ["You win."])
    Spec.assertEqWith s "lost" (ended (Goal.SurviveTo 3) 2 lost) (told Ending.MkLost ["Player 2 wins."])
    Spec.assertEqWith s "too late" (ended (Goal.WinBy 2) 3 Nothing) (told Ending.MkLost ["Turn 2 ended, and you hadn't won."])
    Spec.assertEqWith s "survived" (ended (Goal.SurviveTo 3) 3 Nothing) (told Ending.MkWon ["You survived until turn 3."])
    Spec.assertEqWith s "undecided" (ended (Goal.SurviveTo 3) 2 Nothing) Nothing

  Spec.it s "a game played on stops once its goal is decided, with no result, and with no goal plays on" $ do
    puzzle <- decoded s attackFirst
    cards <- traverse (S.cardOf s registry) ["Goblin Piker", "Mountain"]
    let options = PlayOptions.none {PlayOptions.goldfish = Set.fromList [1, 2]}
        ended goal = fmap (fmap (\(result, gs) -> (result, TurnRegisters.turnNumber (GameState.turn gs)))) (Command.branch (const (pure Nothing)) (pure Nothing) (const (pure ())) (const []) (pure ()) (pure options) Sample.known (S.fixtureRegistry cards) goal (Puzzle.played puzzle) 0 (Generator.key (S.seeded 7)))
    stopped <- ended (Just (Goal.WinBy 1))
    survived <- ended (Just (Goal.SurviveTo 3))
    onward <- ended Nothing
    Spec.assertEqWith s "WinBy 1, as turn 2 begins" stopped (Right (Nothing, 2))
    Spec.assertEqWith s "SurviveTo 3, as turn 3 begins" survived (Right (Nothing, 3))
    -- Bob draws from an empty library first (CR 704.5b).
    Spec.assertEqWith s "no goal, to the game's end" onward (Right (Just (Result.Won (pure S.alice)), 4))

  Spec.it s "the scenario a puzzle is played from asks the solver from the board's own step" $ do
    puzzle <- decoded s attackFirst
    let noted :: Answerer.Answerer (Asked.Asked GameState.GameState) (State.StateT (Seq.Seq Phase.Phase) IO)
        noted = Answerer.MkAnswerer (\asked -> Scenario.quietAnswer (Asked.prompt asked) <$ State.modify' (|> TurnRegisters.phase (GameState.turn (Asked.game asked))))
        halting gs = TurnRegisters.turnNumber (GameState.turn gs) > 1
    (_, phases) <- State.runStateT (Scenario.branch (\_ _ -> pure ()) const (Registry.hoist Trans.lift registry) 0 halting noted (Puzzle.played puzzle)) Seq.empty
    Spec.assertEqWith s "the first question" (Seq.lookup 0 phases) (Just Phase.PrecombatMain)

-- One case per file under data/puzzles.
corpusSpec :: (Stack.HasCallStack, MonadIO.MonadIO n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
corpusSpec dataRoot s registry = Spec.describe s "Puzzles" $ do
  paths <- MonadIO.liftIO (Load.listRoot (Load.puzzlesIn dataRoot))
  Foldable.traverse_ (puzzleCase s registry) paths

puzzleCase :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> FilePath -> n ()
puzzleCase s registry path = Spec.it s (reverse (takeWhile (/= '/') (reverse path))) $ do
  puzzle <- either (Spec.assertFailure s . Text.unpack) pure . Load.parsePuzzle =<< ByteString.readFile path
  let goal = Puzzle.Type.goal puzzle
      judged = Puzzle.judge goal Puzzle.solver
  board <- case Scenario.Type.start (Puzzle.Type.scenario puzzle) of
    Start.FromBoard board -> pure board
    Start.FromDecks {} -> Spec.assertFailure s "it starts from decks, not a board"
  Spec.assertEqWith s "its seats" (NonEmpty.length (Board.seats board)) 2
  Spec.assertBool s (ahead goal (Board.turn board)) ("its goal's turn is not already past: " <> show (goal, Board.turn board))
  solved <- Scenario.run registry (Puzzle.Type.scenario puzzle)
  case solved of
    Left failure -> Spec.assertFailure s ("its solution: " <> S.renderFailure failure)
    Right gs -> Spec.assertEqWith s "its solution meets the goal" (judged gs) (Just True)
  passing <- scripted registry puzzle Script.passing
  Spec.assertEqWith s "only passing fails the goal" (fmap judged passing) (Right (Just False))
  fighting <- scripted registry puzzle Script.fighting
  Spec.assertEqWith s "casting and attacking with everything fails the goal" (fmap judged fighting) (Right (Just False))

-- Whether the goal's turn is still to come, or under way for a win, on a
-- board at this turn.
ahead :: Goal.Goal -> Natural.Natural -> Bool
ahead goal turn = case goal of
  Goal.WinBy n -> n >= turn
  Goal.SurviveTo n -> n > turn

-- The state the puzzle's game stops in, the solver answering by this script
-- and the other seat the default bot, which thinks as long as it likes.
scripted :: Registry.Registry IO -> Puzzle.Type.Puzzle -> (forall r. Prompt.Prompt r -> r) -> IO (Either Text.Text GameState.GameState)
scripted registry puzzle script = do
  memories <- IORef.newIORef Map.empty
  aims <- IORef.newIORef Map.empty
  let options = PlayOptions.none {PlayOptions.bots = Map.singleton 2 PlayOptions.bot, PlayOptions.thinkLimit = 0}
      aim = Aim.keptBy (IORef.readIORef aims) (IORef.modifyIORef' aims) S.bob
      bot = Command.answerer registry (const (pure Nothing)) (pure Nothing) (const (pure ())) (IORef.readIORef memories) aim (pure ()) (Command.timed 0) (pure options) Sample.known 2
      seats = Map.fromList [(Puzzle.solver, Answerer.MkAnswerer (pure . script . Asked.prompt)), (S.bob, bot)]
      decided = (/= Nothing) . Puzzle.judge (Puzzle.Type.goal puzzle) Puzzle.solver
  ended <- Game.playing (S.seeded 7) (Scenario.branch (\_ _ -> pure ()) const (Game.reference registry) 0 decided (Game.consulting registry seats) (Puzzle.played puzzle))
  pure (ended >>= either (Left . Scenario.render) Right)

decoded :: (Stack.HasCallStack) => Spec.Spec IO n -> String -> IO Puzzle.Type.Puzzle
decoded s json = either (Spec.assertFailure s . Text.unpack) pure (Common.parse (Text.pack json) >>= Codec.decode Codec.Puzzle.codec)

-- A board in Alice's precombat main phase whose solution opens on an attack.
attackFirst :: String
attackFirst =
  "{\"description\":\"x\",\"goal\":{\"WinBy\":1},\"brief\":\"\",\"board\":{\"active\":\"alice\",\"step\":\"PrecombatMain\",\"seats\":["
    <> "{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Goblin Piker\",\"label\":\"piker\",\"ready\":true}],\"library\":[{\"card\":\"Mountain\"},{\"card\":\"Mountain\"}]},"
    <> "{\"name\":\"bob\",\"life\":2,\"library\":[{\"card\":\"Mountain\"}]}]},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"DeclareAttackers\",\"player\":\"alice\",\"do\":{\"Attack\":[\"$piker\"]}}]}"
