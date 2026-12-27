{-# LANGUAGE Safe #-}

module Parun.Codec.PuzzleSpec where

import qualified Data.Either as Either
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Puzzle as Puzzle
import qualified Parun.Codec.Scenario as Scenario
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Entrant as Entrant.Type
import qualified Parun.Types.GameSettings as GameSettings.Type
import qualified Parun.Types.Goal as Goal.Type
import qualified Parun.Types.GraveyardOrder as GraveyardOrder.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Puzzle as Puzzle.Type
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.Start as Start.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Puzzle" $ do
  let scenario =
        Scenario.Type.MkScenario
          { Scenario.Type.description = Text.pack "a title",
            Scenario.Type.start = Start.Type.FromDecks GameSettings.Type.plain (Entrant.Type.MkEntrant (Label.Type.MkLabel (Text.pack "alice")) [Text.pack "20 Forest"] GraveyardOrder.Type.Indifferent :| []) Nothing Nothing,
            Scenario.Type.timeline = Seq.empty,
            Scenario.Type.final = Seq.empty
          }
      keys = "\"description\":\"a title\",\"game\":[{\"name\":\"alice\",\"deck\":[\"20 Forest\"]}]"
      parsed codec json = Common.parse (Text.pack json) >>= Codec.decode codec
  Spec.it s "a scenario's keys, the goal and the brief" $
    CommonSpec.assertCodec s Puzzle.codec (Puzzle.Type.MkPuzzle scenario (Goal.Type.WinBy 1) (Text.pack "a hint")) (" {" <> keys <> ",\"goal\":{\"WinBy\":1},\"brief\":\"a hint\"} ")
  Spec.it s "the goal and the brief are required" $ do
    Spec.assertBool s (Either.isLeft (parsed Puzzle.codec ("{" <> keys <> ",\"goal\":{\"WinBy\":1}}"))) "no brief"
    Spec.assertBool s (Either.isLeft (parsed Puzzle.codec ("{" <> keys <> ",\"brief\":\"\"}"))) "no goal"
  Spec.it s "a puzzle's file decodes as its scenario" $
    Spec.assertEqWith s "the scenario" (parsed Scenario.codec ("{" <> keys <> ",\"goal\":{\"WinBy\":1},\"brief\":\"a hint\"}")) (Right scenario)
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Puzzle.codec
