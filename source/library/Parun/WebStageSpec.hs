{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Web.Stage: a game as scenes, and what the page answers; and the
-- setting Parun.Web.Manabrew.Match settles a question by.
module Parun.WebStageSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Json.Value as Value
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Reply as R
import qualified Parun.Web.Manabrew.Match as Match
import qualified Parun.Web.Manabrew.View as View
import qualified Parun.Web.Question as Question.Web
import qualified Parun.Web.Stage as Stage
import qualified Parun.Web.Stops as Stops
import qualified Parun.WebManabrewSpec as WebManabrewSpec
import qualified Parun.WebQuestionSpec as WebQuestionSpec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "WebStage" $ do
  let at = WebManabrewSpec.at
      bolted = WebManabrewSpec.begun s registry (Just S.alice) WebManabrewSpec.burn >>= WebManabrewSpec.untilWhen (WebManabrewSpec.asks "payManaCost") (WebManabrewSpec.casting "Lightning Bolt")
      lifeOfBob match = do
        players <- at ["players"] (Match.gameView Nothing match) >>= WebManabrewSpec.listed
        Maybe.listToMaybe (drop 1 players) >>= at ["life"]
      events value = Foldable.concat (at ["events"] value >>= WebManabrewSpec.listed)
  Spec.it s "a scene tells what its viewer saw happen since the last" $ do
    before <- bolted
    after <- WebManabrewSpec.untilWhen ((== Just (Value.integer 17)) . lifeOfBob) WebManabrewSpec.stacking before
    let boardOf match = View.boardFor (Match.table (Match.setup match)) (Just S.alice) (Match.gameOf match)
        (marks, opening) = Stage.scene Map.empty (Just S.alice) (boardOf before)
        (read', bolt) = Stage.scene marks (Just S.alice) (boardOf after)
        moves = Maybe.mapMaybe (\e -> (,) <$> at ["fromZone"] e <*> at ["toZone"] e) (events bolt)
        dealt = filter ((== Just (Value.string "damage")) . at ["type"]) (events bolt)
    Spec.assertBool s (not (Foldable.null (events opening))) "the first tells the game so far"
    Spec.assertEqWith s "the bolt is spent" (Foldable.elem (Value.string "stack", Value.string "graveyard") moves) True
    Spec.assertEqWith s "CR 120.3a it hits bob" (fmap (\e -> (at ["target"] e, at ["amount"] e, at ["combat"] e)) dealt) [(Just (Value.string "player-1"), Just (Value.integer 3), Just (Value.boolean False))]
    Spec.assertBool s (Foldable.elem (Value.object [Value.pair "type" (Value.string "life"), Value.pair "player" (Value.string "player-1"), Value.pair "amount" (Value.integer (-3))]) (events bolt)) "and he loses the life"
    Spec.assertEqWith s "told once" (events (snd (Stage.scene read' Nothing (boardOf after)))) []
  Spec.it s "CR 601.2h a cost is paid for the seat unless it has full control" $ do
    match <- bolted
    case Match.position match of
      Match.MkAsking pending _ _ -> do
        let settledBy control = fst (Match.settle (Stage.stops control) Match.unremembered (Match.request pending))
        Spec.assertEqWith s "paid" (Maybe.isJust (settledBy False)) True
        Spec.assertEqWith s "asked" (settledBy True) Nothing
      _ -> Spec.assertFailure s "alice should be asked to pay"
  Spec.it s "the seat's own first main phase always stops, though all it can do is pass" $ do
    let request = WebQuestionSpec.requestFor (WebQuestionSpec.inMain (Setup.emptyGame S.bothPlayers)) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
    Spec.assertEqWith s "passed for the web client" (Question.Web.automatic Stops.auto request) (Just (R.Number 0))
    Spec.assertEqWith s "asked on the stage" (Question.Web.automatic (Stage.stops False) request) Nothing
  Spec.it s "a match's config and answers are read as the page writes them" $ do
    let texts = Value.array . fmap Value.string
        config level = Value.object [Value.pair "names" (texts ["You", "Elves"]), Value.pair "decks" (texts ["a", "b"]), Value.pair "known" (texts ["c"]), Value.pair "level" (Value.string level), Value.pair "control" (Value.boolean False)]
        said = Value.object [Value.pair "control" (Value.boolean True), Value.pair "output" (Value.string "x")]
    Spec.assertEqWith s "config" (Stage.configOf (config "hard")) (Right Stage.MkConfig {Stage.names = (Text.pack "You", Text.pack "Elves"), Stage.decks = (Text.pack "a", Text.pack "b"), Stage.known = [Text.pack "c"], Stage.level = Difficulty.MkHard, Stage.setting = Stage.stops False})
    Spec.assertEqWith s "no such level" (Stage.configOf (config "brutal")) (Left (Text.pack "no such level: brutal"))
    Spec.assertEqWith s "an answer" (Stage.saidOf said) (Right (Stage.MkSaid (Stage.stops True) (Value.string "x")))
    Spec.assertEqWith s "a concession" (Stage.saidOf (Value.object [Value.pair "concede" (Value.boolean True)])) (Right Stage.MkConcede)
  Spec.it s "how a match ended names whoever won, if anyone did" $ do
    Spec.assertEqWith s "bob" (at ["winner"] (Stage.ending (Right (Just S.bob)))) (Just (Value.string "player-1"))
    Spec.assertEqWith s "a draw" (at ["winner"] (Stage.ending (Right Nothing))) (Just Value.null)
    Spec.assertEqWith s "stopped short" (at ["stopped"] (Stage.ending (Left (Text.pack "why")))) (Just (Value.string "why"))
