{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Parun.Web.EndingSpec where

import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Result as Result
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Log as Log

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Ending" $ do
  let after :: [Series.Outcome] -> Series.Series
      after = Foldable.foldl' (flip (Series.after (Just one))) (Series.new [])
      wonBy = Series.MkWonBy
      pressing page label = Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
      holds :: (Stack.HasCallStack) => Text.Text -> String -> m ()
      holds page piece = Spec.assertBool s (Text.isInfixOf (Text.pack piece) page) (Text.unpack page)
  Spec.describe s "verdictOf" $ do
    Spec.it s "CR 104.2c: a team's win is each member's, and names the team at a shared screen" $ do
      let teams = Teams.MkTeams (Map.fromList (fmap (Bifunctor.bimap PlayerId.MkPlayerId TeamId.MkTeamId) [(0, 0), (1, 0), (2, 1), (3, 1)]))
          gs :: GameState.GameState
          gs = Setup.gameWith GameSettings.plain {GameSettings.teams = teams} (NonEmpty.fromList (fmap PlayerId.MkPlayerId [0 .. 3]))
          won :: Either () (Result.Result, GameState.GameState)
          won = Right (Result.TeamWon (TeamId.MkTeamId 1), gs)
      Spec.assertEqWith s "each seat" (fmap (\k -> Ending.verdictOf (Just (PlayerId.MkPlayerId k)) won) [0 .. 3]) [Ending.MkLost, Ending.MkLost, Ending.MkWon, Ending.MkWon]
      Spec.assertEqWith s "no seat" (Ending.verdictOf Nothing won) (Ending.MkTeamWonBy (TeamId.MkTeamId 1))
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn False ending {Ending.verdict = Ending.MkTeamWonBy (TeamId.MkTeamId 1), Ending.said = [Text.pack "Team 2 wins."], Ending.shared = True})
      Spec.assertBool s (Text.isInfixOf (Text.pack "<section class=\"verdict won\"><h1>Team 2 wins!</h1></section>") page) (Text.unpack page)

    Spec.it s "CR 104.2b: a win several players share is each one's, and names them all at a shared screen" $ do
      let winners = PlayerId.MkPlayerId 0 :| [PlayerId.MkPlayerId 2]
          won :: Either () (Result.Result, GameState.GameState)
          won = Right (Result.Won winners, Setup.gameWith GameSettings.plain (NonEmpty.fromList (fmap PlayerId.MkPlayerId [0 .. 3])))
      Spec.assertEqWith s "each seat" (fmap (\k -> Ending.verdictOf (Just (PlayerId.MkPlayerId k)) won) [0 .. 3]) [Ending.MkWon, Ending.MkLost, Ending.MkWon, Ending.MkLost]
      Spec.assertEqWith s "no seat" (Ending.verdictOf Nothing won) (Ending.MkWonBy winners)
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn False ending {Ending.verdict = Ending.MkWonBy winners, Ending.said = [Text.pack "Player 1 and Player 3 win."], Ending.shared = True})
      Spec.assertBool s (Text.isInfixOf (Text.pack "<h1>Player 1 and Player 3 win!</h1>") page) (Text.unpack page)

  Spec.describe s "leftEarly" $ do
    Spec.it s "loses the game for the seat out of time and wins it for the other of two" $ do
      Spec.assertEqWith s "the seat out of time" (Ending.leftEarly Wording.unnamed 2 outOfTime two (Just two)) (Ending.MkLost, [Text.pack "Player 1 wins.", Text.pack "Player 2 ran out of time."])
      Spec.assertEqWith s "the other" (fmap fst [Ending.leftEarly Wording.unnamed 2 outOfTime two (Just one), Ending.leftEarly Wording.unnamed 2 outOfTime two Nothing]) [Ending.MkWon, Ending.MkWonBy (pure one)]
    Spec.it s "keeps why the game ended under the headline of each seat's ending (#9819)" $ do
      let shown told shared' = let (verdict', said') = Ending.leftEarly Wording.unnamed 2 outOfTime two told in Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn False ending {Ending.verdict = verdict', Ending.said = said', Ending.shared = shared'})
          has :: (Stack.HasCallStack) => Text.Text -> String -> m ()
          has page piece = Spec.assertBool s (Text.isInfixOf (Text.pack piece) page) (Text.unpack page)
      has (shown (Just two) False) "<h1>You lose</h1><p>Player 2 ran out of time.</p></section>"
      has (shown (Just one) False) "<h1>You win!</h1><p>Player 2 ran out of time.</p></section>"
      has (shown Nothing True) "<h1>Player 1 wins!</h1><p>Player 2 ran out of time.</p></section>"
      let (verdict', said') = Ending.leftEarly Wording.unnamed 3 outOfTime two (Just two)
          page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn False ending {Ending.verdict = verdict', Ending.said = said'})
      has page "<h1>You lose</h1><p>The game stopped: Player 2 ran out of time.</p></section>"
    Spec.it s "stops a game of three for the rest where the seat's time ran out but at its priority (#9646)" $ do
      Spec.assertEqWith s "the rest" (Ending.leftEarly Wording.unnamed 3 outOfTime two (Just one)) (Ending.MkStopped, [Text.pack "The game stopped: Player 2 ran out of time."])
      Spec.assertEqWith s "the seat out of time" (fst (Ending.leftEarly Wording.unnamed 3 outOfTime two (Just two))) Ending.MkLost
    Spec.it s "CR 104.3a / 104.2a a concession in a game of two loses it for the seat conceding, saying so" $ do
      Spec.assertEqWith s "the seat conceding" (Ending.leftEarly Wording.unnamed 2 (Text.pack "conceded") one (Just one)) (Ending.MkLost, [Text.pack "Player 2 wins.", Text.pack "Player 1 conceded."])
      Spec.assertEqWith s "the other" (Ending.leftEarly Wording.unnamed 2 (Text.pack "conceded") one (Just two)) (Ending.MkWon, [Text.pack "You win.", Text.pack "Player 1 conceded."])

  Spec.describe s "note" $ do
    Spec.it s "logs what the host sees only where it last read otherwise, and every other change each time" $ do
      let sees = Change.MkHostSees
          bot = Change.MkBotSeated two
          logged changes = Foldable.toList (Ending.loggedFor (Just one) (Foldable.foldl' (\seen change -> Ending.note Wording.unnamed change (Just one) seen) Ending.unseen changes))
          said :: [Change.Change] -> [Log.Entry]
          said = fmap (Log.MkChanged . Change.sentence Wording.unnamed)
      Spec.assertEqWith s "told again" (logged [sees Viewpoint.Everything, bot, sees Viewpoint.Everything]) (said [sees Viewpoint.Everything, bot])
      Spec.assertEqWith s "changed, and back" (logged [sees Viewpoint.Everything, sees Viewpoint.Public, sees Viewpoint.Everything, bot, bot]) (said [sees Viewpoint.Everything, sees Viewpoint.Public, sees Viewpoint.Everything, bot, bot])

  Spec.describe s "view" $ do
    Spec.it s "says how the game ended once, offers a rematch, a new game and the replay, and lists the log newest first, as play does" $ do
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending)
          has :: (Stack.HasCallStack) => String -> m ()
          has piece = Spec.assertBool s (Text.isInfixOf (Text.pack piece) page) piece
      has "<section class=\"verdict won\"><h1>You win!</h1><p>Player 2 conceded.</p></section>"
      has ">Rematch</button>"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "?mine=") page)) "no rematch link"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "Share this shuffle") page)) "no share link"
      let tapping label = Html.labelled (Text.pack "button") (Text.pack label) (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending) >>= \path -> Html.handler (Text.pack "click") path (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending)
      Spec.assertEqWith s "rematch" (tapping "Rematch") (Just Ending.MkRematch)
      Spec.assertBool s (not (Text.isInfixOf (Text.pack ">Same shuffle<") page)) "no same-shuffle button"
      Spec.assertEqWith s "new game" (tapping "New game") (Just Ending.MkNewGame)
      has ">New game</button>"
      Spec.assertEqWith s "watch replay" (tapping "Watch replay") (Just Ending.MkWatchReplay)
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "Save as a scenario") page)) "no scenario download"
      has "<h2>Game log</h2>"
      has "<h3 class=\"log-turn-heading\">Turn 2 \x00b7 Player 2</h3><ul class=\"log-list\"><li class=\"minor\">Player 2 concedes.</li><li>Player 2 draws a card.</li></ul>"
      has "<h3 class=\"log-turn-heading\">Turn 1 \x00b7 You</h3><ul class=\"log-list\"><li>You draw a card.</li></ul>"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "Turn 3 \x00b7") page)) "no heading for a turn with nothing in it"
      has "<div class=\"confetti\""

    Spec.it s "keeps why play stopped under its headline" $ do
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn False ending {Ending.verdict = Ending.MkStopped, Ending.said = [Text.pack "The game stopped: end of input."]})
      Spec.assertBool s (Text.isInfixOf (Text.pack "<section class=\"verdict stopped\"><h1>Game over</h1><p>The game stopped: end of input.</p></section>") page) (Text.unpack page)

    Spec.it s "offers no replay for a game not kept among the replays" $ do
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn False ending {Ending.verdict = Ending.MkStopped})
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "Watch replay") page)) (Text.unpack page)

    Spec.it s "names a shared screen's winner and every seat, taking no seat's side, and says whose log it shows" $ do
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending {Ending.verdict = Ending.MkWonBy (pure bot), Ending.said = [Text.pack "Player 2 wins.", Text.pack "Player 1 conceded."], Ending.shared = True})
          has :: (Stack.HasCallStack) => String -> m ()
          has piece = Spec.assertBool s (Text.isInfixOf (Text.pack piece) page) piece
          hasNot :: (Stack.HasCallStack) => String -> m ()
          hasNot piece = Spec.assertBool s (not (Text.isInfixOf (Text.pack piece) page)) piece
          bot = PlayerId.MkPlayerId 1
      has "<section class=\"verdict won\"><h1>Player 2 wins!</h1><p>Player 1 conceded.</p></section>"
      Spec.assertBool s (Text.isInfixOf (Text.pack "<h1>Maya wins!</h1>") (Html.toText (Ending.view (Naming.MkNaming (Map.singleton bot (Text.pack "Maya"))) Nothing Ending.MkGoingOn True ending {Ending.verdict = Ending.MkWonBy (pure bot), Ending.shared = True}))) "the winner by its name"
      has "<div class=\"confetti\""
      has "Player 1</strong>: ended on 20 life"
      hasNot "You</strong>"
      hasNot "life-line seat-0 you"
      has "<h2>Game log, as Player 1 saw it</h2>"

    Spec.it s "CR 100.6a in a match no one has won yet, says the score and leads to the next game in place of a rematch" $ do
      let shown = Ending.view Wording.unnamed (Just (after [wonBy one])) Ending.MkGoingOn True ending
          page = Html.toText shown
      holds page "<h1>You win!</h1><p>Player 2 conceded.</p><p class=\"series-score\">Best of three: you lead 1-0.</p></section>"
      Spec.assertEqWith s "the buttons" (fmap (pressing shown) ["Next game", "Rematch", "New game", "Watch replay"]) [Just Ending.MkNext, Nothing, Just Ending.MkNewGame, Just Ending.MkWatchReplay]
      let stopped = Html.toText (Ending.view Wording.unnamed (Just (after [wonBy two, Series.MkStopped])) Ending.MkGoingOn True ending {Ending.verdict = Ending.MkStopped, Ending.said = [Text.pack "The game stopped: end of input."]})
      holds stopped "<p class=\"series-score\">Best of three: Player 2 leads 1-0. This game is played again.</p>"

    Spec.it s "asks before a match under way is given up" $ do
      let shown = Ending.view Wording.unnamed (Just (after [wonBy one])) Ending.MkLeaving True ending
      Spec.assertEqWith s "the question alone" (fmap (pressing shown) ["Stay", "Give up the match", "Next game", "New game"]) [Just Ending.MkStay, Just Ending.MkGiveUp, Nothing, Nothing]

    Spec.it s "has one watching a match from another browser wait for its next game" $ do
      let shown = Ending.view Wording.unnamed (Just (after [wonBy one])) Ending.MkOnlooking True ending {Ending.viewer = Nothing}
      holds (Html.toText shown) "Best of three: Player 1 leads 1-0."
      holds (Html.toText shown) "The next game starts once the players are ready."
      Spec.assertEqWith s "the buttons" (fmap (pressing shown) ["Next game", "Rematch", "New game"]) [Nothing, Nothing, Just Ending.MkNewGame]

    Spec.it s "goes back to its event in place of a rematch, its next game first while the match goes on" $ do
      let shown games = Ending.view Wording.unnamed (Just (after games)) Ending.MkEntered True ending
          tapping games label = Html.labelled (Text.pack "button") (Text.pack label) (shown games) >>= \path -> Html.handler (Text.pack "click") path (shown games)
      Spec.assertEqWith s "going on" (fmap (tapping [wonBy one]) ["Next game", "Back to the event", "New game"]) [Just Ending.MkNext, Just Ending.MkToEvent, Nothing]
      Spec.assertEqWith s "over" (fmap (tapping [wonBy one, wonBy one]) ["Next game", "Back to the event", "Rematch", "New game"]) [Nothing, Just Ending.MkToEvent, Nothing, Nothing]
      Spec.assertBool s (Text.isInfixOf (Text.pack "<button class=\"primary\" type=\"button\">Back to the event") (Html.toText (shown [wonBy one, wonBy one]))) "the way on"

    Spec.it s "headlines a match's result and score once it is won, and offers a rematch" $ do
      let shown = Ending.view Wording.unnamed (Just (after [wonBy one, wonBy two, wonBy one])) Ending.MkGoingOn True ending
          lost = Ending.view Wording.unnamed (Just (after [wonBy two, wonBy two])) Ending.MkGoingOn True ending {Ending.verdict = Ending.MkLost}
      holds (Html.toText shown) "<section class=\"verdict won\"><h1>You win the match 2-1</h1><p>Player 2 conceded.</p></section>"
      holds (Html.toText lost) "<section class=\"verdict lost\"><h1>Player 2 wins the match 2-0</h1>"
      Spec.assertEqWith s "the buttons" (fmap (pressing shown) ["Next game", "Rematch"]) [Nothing, Just Ending.MkRematch]

    Spec.it s "names the seats in a match's score at a shared screen, taking no side" $ do
      let shared' = ending {Ending.verdict = Ending.MkWonBy (pure one), Ending.shared = True}
          page games = Html.toText (Ending.view Wording.unnamed (Just (after games)) Ending.MkGoingOn True shared')
      holds (page [wonBy one]) "<p class=\"series-score\">Best of three: Player 1 leads 1-0.</p>"
      holds (page [wonBy one, wonBy one]) "<h1>Player 1 wins the match 2-0</h1>"

    Spec.it s "tells a match who won the game, whoever the ending speaks to" $ do
      let outcome verdict' viewer' = Ending.outcomeOf ending {Ending.verdict = verdict', Ending.viewer = viewer'}
      Spec.assertEqWith s "won" (outcome Ending.MkWon (Just two)) (wonBy two)
      Spec.assertEqWith s "lost" (outcome Ending.MkLost (Just two)) (wonBy one)
      Spec.assertEqWith s "watched" (outcome (Ending.MkWonBy (pure two)) Nothing) (wonBy two)
      Spec.assertEqWith s "drawn" (outcome Ending.MkDrawn (Just one)) Series.MkDrawn
      Spec.assertEqWith s "stopped" (outcome Ending.MkStopped (Just one)) Series.MkStopped

    Spec.it s "labels the turns between the start and the end at a round step" $ do
      let lives = [(PlayerId.MkPlayerId 0, 20 :: Integer), (PlayerId.MkPlayerId 1, 20)]
          page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending {Ending.trail = fmap (\turn -> (turn, lives)) [1 .. 15]})
          axis x said' = Text.pack ("<text class=\"axis\" x=\"" <> show (x :: Integer) <> "\" y=\"136\" text-anchor=\"middle\" dominant-baseline=\"middle\">" <> said' <> "</text>")
      -- Fifteen samples over 320: turn 5's is the fifth, turn 10's the tenth.
      Spec.assertBool s (Text.isInfixOf (axis 91 "5" <> axis 205 "10" <> Text.pack "<text class=\"axis\" x=\"320\"") page) "turns 5 and 10"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack ">15</text>") page)) "the last turn labelled once"

    Spec.it s "ends the chart on the turn the game ended in, though no life changed in it" $ do
      let lives = [(PlayerId.MkPlayerId 0, 20 :: Integer), (PlayerId.MkPlayerId 1, 20)]
          trail = Ending.sampled 3 lives (Ending.sampled 2 lives (Ending.sampled 1 lives (Ending.sampled 1 lives Seq.empty)))
          page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending {Ending.trail = Foldable.toList trail})
      Spec.assertEqWith s "a sample a turn" (fmap fst trail) (Seq.fromList [1, 2, 3])
      Spec.assertBool s (Text.isInfixOf (Text.pack "text-anchor=\"end\" dominant-baseline=\"middle\">Turn 3</text>") page) "the axis"

    Spec.it s "charts each seat's life and tells the game's numbers" $ do
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending)
          has :: (Stack.HasCallStack) => String -> m ()
          has piece = Spec.assertBool s (Text.isInfixOf (Text.pack piece) page) piece
      -- Life 20 to 17 to 0 for the bot over a chart 120 high whose floor is 0.
      has "<polyline class=\"life-line seat-1\" points=\"0,0 160,18 320,120\""
      -- Each seat in its own colour, the viewer's line bolder.
      has "<polyline class=\"life-line seat-0 you\""
      has "Player 2</strong>: ended on 0 life, lowest 0, biggest hit 17"
      has "Turn 3"
      -- The scale, 20 at the top and 0 at the floor, and each seat's final
      -- life at its line's end in its colour.
      has "<text class=\"scale\" x=\"-6\" y=\"0\" text-anchor=\"end\" dominant-baseline=\"middle\">20</text>"
      has "<text class=\"scale\" x=\"-6\" y=\"120\" text-anchor=\"end\" dominant-baseline=\"middle\">0</text>"
      has "<text class=\"value seat-0 you\" x=\"326\" y=\"0\" text-anchor=\"start\" dominant-baseline=\"middle\">20</text>"
      has "<text class=\"value seat-1\" x=\"326\" y=\"120\" text-anchor=\"start\" dominant-baseline=\"middle\">0</text>"

    Spec.it s "CR 103.4c a seat that never fell to 20 life has a lowest above it" $ do
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending {Ending.trail = [(1, [(you, 40), (bot, 40)]), (2, [(you, 33), (bot, 12)]), (3, [(you, 37), (bot, -8)])]})
          you = PlayerId.MkPlayerId 0
          bot = PlayerId.MkPlayerId 1
      Spec.assertBool s (Text.isInfixOf (Text.pack "You</strong>: ended on 37 life, lowest 33, biggest hit 7") page) (Text.unpack page)
      -- Below 0, the floor gets its own label beside the baseline's.
      Spec.assertBool s (Text.isInfixOf (Text.pack "<text class=\"scale\" x=\"-6\" y=\"120\" text-anchor=\"end\" dominant-baseline=\"middle\">-8</text>") page) "the floor"

    Spec.it s "keeps the final lives' labels apart where the lines end close together" $ do
      let page = Html.toText (Ending.view Wording.unnamed Nothing Ending.MkGoingOn True ending {Ending.trail = [(1, [(you, 20), (bot, 20)]), (2, [(you, 20), (bot, 19)])]})
          you = PlayerId.MkPlayerId 0
          bot = PlayerId.MkPlayerId 1
      -- 19 life is 6 below the top, the label 12 below the one for 20.
      Spec.assertBool s (Text.isInfixOf (Text.pack "<text class=\"value seat-1\" x=\"326\" y=\"12\"") page) (Text.unpack page)

ending :: Ending.Ending
ending =
  let you = PlayerId.MkPlayerId 0
      bot = PlayerId.MkPlayerId 1
   in Ending.MkEnding
        { Ending.verdict = Ending.MkWon,
          Ending.said = [Text.pack "You win.", Text.pack "Player 2 conceded."],
          Ending.scenario = Text.pack "{}",
          Ending.witnessed = Seq.fromList [Log.MkTurn 1 you, Log.MkEvent Log.MkMajor (Text.pack "You draw a card."), Log.MkTurn 2 bot, Log.MkEvent Log.MkMajor (Text.pack "Player 2 draws a card."), Log.MkEvent Log.MkMinor (Text.pack "Player 2 concedes."), Log.MkTurn 3 you],
          Ending.viewer = Just you,
          Ending.shared = False,
          Ending.trail = [(1, [(you, 20), (bot, 20)]), (2, [(you, 20), (bot, 17)]), (3, [(you, 20), (bot, 0)])]
        }

one :: PlayerId.PlayerId
one = PlayerId.MkPlayerId 0

two :: PlayerId.PlayerId
two = PlayerId.MkPlayerId 1

outOfTime :: Text.Text
outOfTime = Text.pack "ran out of time"
