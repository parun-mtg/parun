{-# LANGUAGE Safe #-}

module Parun.Play.SeriesSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Setup as Setup
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Series" $ do
  let one = PlayerId.MkPlayerId 0
      two = PlayerId.MkPlayerId 1
      won = Series.MkWonBy
      scope = Setup.newMatch GameSettings.plain
      -- The match after these games, the first's chooser drawn: seat 1.
      after :: [Series.Outcome] -> Series.Series
      after = Foldable.foldl' (flip (Series.after (Just one))) (Series.new [])

  Spec.it s "CR 100.6a a match goes on until one player has won two games, a drawn or a stopped one counting for no one" $ do
    let scored games = let series = after games in ((Series.wins one series, Series.wins two series), Series.number series, Series.winner series)
    Spec.assertEqWith s "no game" (scored []) ((0, 0), 1, Nothing)
    Spec.assertEqWith s "one win" (scored [won one]) ((1, 0), 2, Nothing)
    Spec.assertEqWith s "two wins" (scored [won one, won one]) ((2, 0), 3, Just one)
    Spec.assertEqWith s "one each" (scored [won one, won two]) ((1, 1), 3, Nothing)
    Spec.assertEqWith s "the third" (scored [won one, won two, won two]) ((1, 2), 4, Just two)
    Spec.assertEqWith s "draws" (scored [won two, Series.MkDrawn, Series.MkDrawn]) ((0, 1), 4, Nothing)
    Spec.assertEqWith s "stopped" (scored [won two, Series.MkStopped]) ((0, 1), 2, Nothing)

  Spec.it s "CR 103.1 the loser of the game before chooses who plays first, or after a draw whoever chose in the drawn game" $ do
    let chooses = Series.chooser . after
    Spec.assertEqWith s "the first game's is drawn" (chooses []) Nothing
    Spec.assertEqWith s "after a win" (chooses [won one]) (Just two)
    Spec.assertEqWith s "after a loss" (chooses [won two]) (Just one)
    Spec.assertEqWith s "after the first game drawn, its chooser drawn at random" (chooses [Series.MkDrawn]) (Just one)
    Spec.assertEqWith s "after a win and a draw" (chooses [won one, Series.MkDrawn]) (Just two)
    Spec.assertEqWith s "after a win and two draws" (chooses [won one, Series.MkDrawn, Series.MkDrawn]) (Just two)
    Spec.assertEqWith s "a stopped game played again" (chooses [won one, Series.MkStopped]) (Just two)
    Spec.assertEqWith s "the first stopped" (chooses [Series.MkStopped]) (Just one)
    Spec.assertEqWith s "stopped before one was drawn" (Series.chooser (Series.after Nothing Series.MkStopped (Series.new []))) Nothing

  Spec.it s "counts the games each player lost, a drawn one for neither and a subgame for its loser" $ do
    Spec.assertEqWith s "one each and a draw" (Series.losses (after [won one, Series.MkDrawn, won two])) (Map.fromList [(one, 1), (two, 1)])
    let lostSubgame = scope {MatchScope.losses = Map.singleton one 1}
        noted outcome = Series.losses (Series.after Nothing outcome (Series.noting lostSubgame outcome (Series.new [])))
    Spec.assertEqWith s "a subgame lost in a game won" (noted (won one)) (Map.fromList [(one, 1), (two, 1)])
    Spec.assertEqWith s "in one drawn" (noted Series.MkDrawn) (Map.singleton one 1)
    Spec.assertEqWith s "in one stopped, which is played again" (noted Series.MkStopped) Map.empty

  Spec.it s "has Snap Judgment's game or subgame win the match" $ do
    let deciding = scope {MatchScope.decides = True}
        results from outcome before = Series.winner (Series.after Nothing outcome (Series.noting from outcome (after before)))
    Spec.assertEqWith s "the first game" (results deciding (won two) []) (Just two)
    Spec.assertEqWith s "from a game behind" (results deciding (won two) [won one]) (Just two)
    Spec.assertEqWith s "a draw" (results deciding Series.MkDrawn []) Nothing
    Spec.assertEqWith s "stopped" (results deciding Series.MkStopped []) Nothing
    Spec.assertEqWith s "a game without it" (results scope (won two) []) Nothing
    Spec.assertEqWith s "a subgame, whoever wins the main game" (results scope {MatchScope.wonBy = Just one} (won two) []) (Just one)

  Spec.it s "says the score to one of the two, or to no one in particular" $ do
    let named = Naming.MkNaming (Map.singleton two (Text.pack "Maya"))
        said reader = Text.unpack . Series.heading named reader . after
        ended reader = Text.unpack . Series.standing named reader . after
    Spec.assertEqWith s "at the start" (said (Just one) []) "Game 1, best of three"
    Spec.assertEqWith s "leading" (said (Just one) [won one]) "Game 2, you lead 1-0"
    Spec.assertEqWith s "behind" (said (Just one) [won two]) "Game 2, Maya leads 1-0"
    Spec.assertEqWith s "tied" (said (Just one) [won two, won one]) "Game 3, tied 1-1"
    Spec.assertEqWith s "to no one" (said Nothing [won one]) "Game 2, Player 1 leads 1-0"
    Spec.assertEqWith s "won" (ended (Just one) [won one, won two, won one]) "you win the match 2-1"
    Spec.assertEqWith s "lost" (ended (Just one) [won two, won two]) "Maya wins the match 2-0"
    Spec.assertEqWith s "unnamed" (Text.unpack (Series.standing Wording.unnamed Nothing (after [won two, won two]))) "Player 2 wins the match 2-0"

  Spec.it s "reads back as it was written" $
    CommonSpec.assertCodec s Series.codec (Series.MkSeries (Seq.fromList [Just one, Nothing]) (Just two) [Text.pack "20 Forest"] [Text.pack "19 Forest"] True (Map.singleton two 1) (Just one)) "{\"winners\":[0,null],\"chooser\":1,\"began\":[\"20 Forest\"],\"started\":[\"19 Forest\"],\"sideboards\":true,\"losses\":[{\"key\":1,\"value\":1}],\"decided\":0}"
