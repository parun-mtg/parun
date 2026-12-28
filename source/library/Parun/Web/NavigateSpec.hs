{-# LANGUAGE Safe #-}

module Parun.Web.NavigateSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Spec as Spec
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Key as Key.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.Bar as Bar
import qualified Parun.Web.Builder as Builder
import qualified Parun.Web.Home as Home
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Navigate as Navigate
import qualified Parun.Web.Replay as Replay
import qualified Parun.Web.Route as Route

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Navigate" $ do
  let cast = Replay.MkScenario (Text.pack "rules/601 cast")
      puzzle = Replay.MkPuzzle (Text.pack "by-a-thread")
      deck = Text.pack "saved/Elves"
      branch = Link.playedOn cast 3 (PlayerId.MkPlayerId 1)
      kept origin = Link.MkSaved (Key.Type.UnsafeKey (Seq.fromList [1, 2, 3, 4, 5, 6, 7, 8])) origin Map.empty [] Nothing
      dealt :: Link.Origin
      dealt = Link.MkLobby (Link.MkDealt (NonEmpty.fromList [(deck, Text.pack "20 Forest\n")]) Nothing [] [] Map.empty GameSettings.plain Nothing Nothing Nothing)

  Spec.describe s "nextOf" $ do
    Spec.it s "plays a replay on from its lobby, the host at the first seat" $ do
      Spec.assertEq s (Navigate.nextOf (Route.MkReplay Route.MkPlayingOn cast 3)) (Navigate.MkToPlayOn (Link.playedOn cast 3 (PlayerId.MkPlayerId 0)))

    Spec.it s "plays a puzzle at once, with no lobby, from its start whatever the position" $ do
      Spec.assertEq s (fmap (Navigate.nextOf . Route.MkReplay Route.MkPlayingOn puzzle) [0, 3]) (replicate 2 (Navigate.MkToPlayedOn (Link.playedOn puzzle 0 (PlayerId.MkPlayerId 0))))

    Spec.it s "leads a join route, which carries no offer, home" $ do
      Foldable.for_ [Route.MkGathering, Route.MkSeated, Route.MkUnderWay] $ \stage ->
        Spec.assertEqWith s (show stage) (Navigate.nextOf (Route.MkJoin stage)) Navigate.MkToHome

    Spec.it s "opens the builder on the deck named, its Back leading home" $ do
      Spec.assertEq s (Navigate.nextOf (Route.MkBuild (Just deck))) (Navigate.MkToBuilder (Just deck) Navigate.MkToHome)

    Spec.it s "names again every route but the join screen's" $ do
      let routes =
            [ Route.MkHome,
              Route.MkPlay,
              Route.MkDecks Nothing,
              Route.MkDecks (Just deck),
              Route.MkCards Nothing,
              Route.MkCards (Just (Text.pack "Fire // Ice")),
              Route.MkBuild Nothing,
              Route.MkEvent,
              Route.MkBuild (Just deck),
              Route.MkReplays,
              Route.MkReplay Route.MkWatching cast 3,
              Route.MkReplay Route.MkPlayingOn cast 3,
              Route.MkReplay Route.MkWatching (Replay.MkPlayed (Text.pack "17")) 0,
              Route.MkReplay Route.MkWatching puzzle 2,
              Route.MkReplay Route.MkPlayingOn puzzle 0
            ]
      Foldable.for_ routes $ \route -> Spec.assertEqWith s (show route) (Navigate.routeOf (Navigate.nextOf route)) route

  Spec.describe s "routeOf" $ do
    Spec.it s "names a match-up's lobby and a game resumed by the screens they reload into" $ do
      Spec.assertEqWith s "match-up" (Navigate.routeOf (Navigate.MkToMatchup Nothing (NonEmpty.fromList [deck]))) Route.MkPlay
      Spec.assertEqWith s "paused" (Navigate.routeOf Navigate.MkToPaused) Route.MkHome

    Spec.it s "names the join screen by its own stage" $ do
      Spec.assertEq s (Navigate.routeOf (Navigate.MkToJoin Route.MkSeated (Text.pack "code"))) (Route.MkJoin Route.MkSeated)

    Spec.it s "names a game played on, and its lobby, by the position played on from" $ do
      Spec.assertEqWith s "lobby" (Navigate.routeOf (Navigate.MkToPlayOn branch)) (Route.MkReplay Route.MkPlayingOn cast 3)
      Spec.assertEqWith s "game" (Navigate.routeOf (Navigate.MkToPlayedOn branch)) (Route.MkReplay Route.MkPlayingOn cast 3)

    Spec.it s "names a kept game by where it began" $ do
      Spec.assertEqWith s "dealt" (Navigate.routeOf (Navigate.MkToRestore (kept dealt))) Route.MkHome
      Spec.assertEqWith s "played on" (Navigate.routeOf (Navigate.MkToRestore (kept (Link.MkReplayed branch)))) (Route.MkReplay Route.MkPlayingOn cast 3)

    Spec.it s "names an abandoned lobby by the game it plays on, if any" $ do
      let event = (Lobby.MkStart, Text.empty)
      Spec.assertEqWith s "dealt" (Navigate.routeOf (Navigate.MkToAbandoned Lobby.new event)) Route.MkPlay
      Spec.assertEqWith s "played on" (Navigate.routeOf (Navigate.MkToAbandoned (Lobby.playingOnFrom branch [deck, deck]) event)) (Route.MkReplay Route.MkPlayingOn cast 3)

  Spec.describe s "playsOn" $ do
    Spec.it s "holds only for a game played on from this position of this replay" $ do
      Spec.assertEqWith s "same" (Navigate.playsOn cast 3 (Link.MkReplayed branch)) True
      Spec.assertEqWith s "other position" (Navigate.playsOn cast 4 (Link.MkReplayed branch)) False
      Spec.assertEqWith s "other replay" (Navigate.playsOn (Replay.MkPlayed (Text.pack "17")) 3 (Link.MkReplayed branch)) False
      Spec.assertEqWith s "dealt" (Navigate.playsOn cast 3 dealt) False
      Spec.assertEqWith s "a puzzle, whatever the position" (Navigate.playsOn puzzle 3 (Link.MkReplayed (Link.playedOn puzzle 0 (PlayerId.MkPlayerId 0)))) True

  Spec.describe s "listOf" $ do
    Spec.it s "goes back from a puzzle to the puzzles, and from another replay to the list that opens first" $ do
      Spec.assertEq s (fmap Navigate.listOf [puzzle, cast]) [Navigate.MkToReplays (Just Replay.MkPuzzles), Navigate.MkToReplays Nothing]
      Spec.assertEqWith s "the route" (Navigate.routeOf (Navigate.listOf puzzle)) Route.MkReplays

  Spec.describe s "matchup" $ do
    Spec.it s "seats your deck, then each bot's, inviting no one" $ do
      let shown :: Lobby.Lobby
          shown = Navigate.matchup Nothing (NonEmpty.fromList [deck, Text.pack "Bot one", Text.pack "Bot two"])
      Spec.assertEqWith s "yours" (Lobby.mine shown) (Just deck)
      Spec.assertEqWith s "theirs" (Lobby.theirs shown) [Just (Text.pack "Bot one"), Just (Text.pack "Bot two")]
      Spec.assertEqWith s "invites" (Map.keys (Lobby.invites shown)) []

  Spec.describe s "afterHome" $ do
    Spec.it s "leads each choice to its screen, a replay from its start" $ do
      let decks :: NonEmpty.NonEmpty Text.Text
          decks = NonEmpty.fromList [deck, Text.pack "Bot"]
      Foldable.for_
        [ (Home.MkNewGame (Just deck), Navigate.MkToLobby (Just deck)),
          (Home.MkBuildDeck, Navigate.MkToBuilder Nothing Navigate.MkToHome),
          (Home.MkEditDeck deck, Navigate.MkToBuilder (Just deck) Navigate.MkToHome),
          (Home.MkBrowseDecks Nothing, Navigate.MkToDecks Nothing),
          (Home.MkBrowseCards, Navigate.MkToCards Nothing),
          (Home.MkReplays, Navigate.MkToReplays Nothing),
          (Home.MkWatch cast, Navigate.MkToReplay cast 0),
          (Home.MkPlayAgain decks, Navigate.MkToMatchup Nothing decks)
        ]
        $ \(choice, next) -> Spec.assertEqWith s (show choice) (Navigate.afterHome (Home.MkGo choice)) next

    Spec.it s "leads home when the screen goes nowhere" $ do
      Spec.assertEq s (Navigate.afterHome Home.MkBack) Navigate.MkToHome

  Spec.describe s "sectionNext" $ do
    Spec.it s "leads each section of the top bar to its screen, nothing chosen" $ do
      Spec.assertEq s (fmap Navigate.sectionNext [minBound .. maxBound]) [Navigate.MkToHome, Navigate.MkToLobby Nothing, Navigate.MkToDecks Nothing, Navigate.MkToCards Nothing, Navigate.MkToReplays Nothing]
      Spec.assertEq s (fmap (Navigate.routeOf . Navigate.sectionNext) [Bar.MkHome, Bar.MkPlay, Bar.MkDecks, Bar.MkCards, Bar.MkReplays]) [Route.MkHome, Route.MkPlay, Route.MkDecks Nothing, Route.MkCards Nothing, Route.MkReplays]

  Spec.describe s "returnTo" $ do
    let built = (Builder.new []) {Builder.savedAs = Just deck}
    Spec.it s "selects the deck the builder saved on the Decks screen" $ do
      Spec.assertEqWith s "saved" (Navigate.returnTo built (Navigate.MkToDecks (Just (Text.pack "other")))) (Navigate.MkToDecks (Just deck))
      Spec.assertEqWith s "unsaved" (Navigate.returnTo (Builder.new []) (Navigate.MkToDecks (Just (Text.pack "other")))) (Navigate.MkToDecks (Just (Text.pack "other")))

    Spec.it s "leaves anywhere else as it leads" $ do
      Spec.assertEq s (Navigate.returnTo built (Navigate.MkToLobby Nothing)) (Navigate.MkToLobby Nothing)

  Spec.describe s "replayOf" $ do
    Spec.it s "watches the game kept by the key from its start" $ do
      Spec.assertEq s (Navigate.replayOf (Text.pack "17")) (Navigate.MkToReplay (Replay.MkPlayed (Text.pack "17")) 0)
