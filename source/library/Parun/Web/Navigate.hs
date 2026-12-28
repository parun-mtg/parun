{-# LANGUAGE Safe #-}

-- | Where the page's screens lead (Parun.Browser.Shell): the routing
-- table between the screens and the routes in the address bar
-- (Parun.Web.Route).
module Parun.Web.Navigate where

import qualified Control.Monad as Monad
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Scenario.Puzzle as Puzzle
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Bar as Bar
import qualified Parun.Web.Builder as Builder
import qualified Parun.Web.Decks as Decks
import qualified Parun.Web.History as History
import qualified Parun.Web.Home as Home
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Replay as Replay
import qualified Parun.Web.Route as Route

-- | Where a screen leads when it ends.
data Next
  = MkToHome
  | -- | The lobby, this deck yours if any.
    MkToLobby (Maybe Text.Text)
  | -- | The lobby on its side for events.
    MkToEvents
  | -- | The next game of the event in progress.
    MkToRound
  | -- | The deck of the event in progress, still to build: its packs, then
    -- the builder; the lobby on its side for events where none is.
    MkToBuilding
  | -- | The Decks screen, this deck selected if any.
    MkToDecks (Maybe Text.Text)
  | -- | The Cards screen, on the card of this name if any.
    MkToCards (Maybe Text.Text)
  | -- | The lobby on these decks: yours, then each bot's, or each a bot's
    -- where the host watches, at this level.
    MkToMatchup (Maybe Viewpoint.Viewpoint) (NonEmpty.NonEmpty Text.Text)
  | -- | The builder, on this deck if any, its Back leading here.
    MkToBuilder (Maybe Text.Text) Next
  | -- | The replays screen, on this list if any, else the one it opens on.
    MkToReplays (Maybe Replay.Shelf)
  | -- | This replay, at this position.
    MkToReplay Replay.Source Natural.Natural
  | -- | The lobby of a game played on from a replay's position, seated so
    -- (Lobby.PlayOn).
    MkToPlayOn Link.PlayedOn
  | -- | That game, as its lobby seated it.
    MkToPlayedOn Link.PlayedOn
  | -- | Another browser's game at this stage, joined with the code its link
    -- carries.
    MkToJoin Route.Stage Text.Text
  | -- | The game the page kept, picked up where it stopped.
    MkToRestore Link.Saved
  | -- | The lobby as left when the game in progress was abandoned for this
    -- event of it and its value typed, done next.
    MkToAbandoned Lobby.Lobby (Lobby.Event, Text.Text)
  | -- | The game in progress, resumed; the home screen where none is.
    MkToPaused
  deriving (Eq, Show)

-- | The position a replay is played on from, `at` asked for: a puzzle's is
-- always its start.
playedFrom :: Replay.Source -> Natural.Natural -> Natural.Natural
playedFrom source at = case source of
  Replay.MkPuzzle _ -> 0
  _ -> at

-- | Whether a kept game is played on from this position of this replay.
playsOn :: Replay.Source -> Natural.Natural -> Link.Origin -> Bool
playsOn source at begun = case begun of
  Link.MkReplayed game -> Link.replayed game == source && Link.position game == playedFrom source at
  Link.MkLobby _ -> False

-- | Where a route leads: a replay played on, to its lobby, the host at the
-- first seat; a puzzle played, straight to its game (solving).
nextOf :: Route.Route -> Next
nextOf route = case route of
  Route.MkHome -> MkToHome
  Route.MkPlay -> MkToLobby Nothing
  -- The offer is the fragment, so a query naming the join screen without
  -- one has nothing to join.
  Route.MkJoin _ -> MkToHome
  Route.MkDecks deck -> MkToDecks deck
  Route.MkCards card -> MkToCards card
  Route.MkBuild deck -> MkToBuilder deck MkToHome
  Route.MkEvent -> MkToBuilding
  Route.MkReplays -> MkToReplays Nothing
  Route.MkReplay Route.MkWatching source at -> MkToReplay source at
  Route.MkReplay Route.MkPlayingOn (Replay.MkPuzzle name) _ -> solving name
  Route.MkReplay Route.MkPlayingOn source at -> MkToPlayOn (Link.playedOn source at (PlayerId.MkPlayerId 0))

-- | A puzzle played from its start, its solver the host, every other seat
-- the default bot's (Link.defaultFilling).
solving :: Text.Text -> Next
solving name = MkToPlayedOn (Link.playedOn (Replay.MkPuzzle name) 0 Puzzle.solver)

-- | Where leaving a replay for its list leads.
listOf :: Replay.Source -> Next
listOf source = case source of
  Replay.MkPuzzle _ -> MkToReplays (Just Replay.MkPuzzles)
  _ -> MkToReplays Nothing

-- | The route naming where a screen leads: a game's, the screen it is
-- reloaded into (the lobby, else the home screen, which picks up a game
-- the page kept); the join screen's, its own, so page.js keeps
-- the host's offer in the fragment until the guest leaves it.
routeOf :: Next -> Route.Route
routeOf next = case next of
  MkToHome -> Route.MkHome
  MkToLobby _ -> Route.MkPlay
  MkToEvents -> Route.MkPlay
  MkToRound -> Route.MkPlay
  MkToBuilding -> Route.MkEvent
  MkToDecks deck -> Route.MkDecks deck
  MkToCards card -> Route.MkCards card
  MkToMatchup _ _ -> Route.MkPlay
  MkToBuilder deck _ -> Route.MkBuild deck
  MkToReplays _ -> Route.MkReplays
  MkToReplay source at -> Route.MkReplay Route.MkWatching source at
  MkToPlayOn game -> playingOnRoute game
  MkToPlayedOn game -> playingOnRoute game
  MkToJoin stage _ -> Route.MkJoin stage
  MkToRestore kept -> case Link.origin kept of
    Link.MkLobby _ -> Route.MkHome
    Link.MkReplayed game -> playingOnRoute game
  MkToAbandoned shown _ -> maybe Route.MkPlay playingOnRoute (Lobby.playedOn shown)
  MkToPaused -> Route.MkHome

-- | The route of a game played on, and of its lobby.
playingOnRoute :: Link.PlayedOn -> Route.Route
playingOnRoute game = Route.MkReplay Route.MkPlayingOn (Link.replayed game) (Link.position game)

-- | A new lobby on these decks: yours, then each bot's, or each a bot's
-- where the host watches at `level`. Only an invited slot reads its
-- deck's list (Lobby.rematch), and none is.
matchup :: Maybe Viewpoint.Viewpoint -> NonEmpty.NonEmpty Text.Text -> Lobby.Lobby
matchup level decks = Lobby.rematch level (fmap (\name -> (name, Text.empty)) decks) Map.empty Set.empty Set.empty Map.empty (0, Map.empty)

-- | Playing a finished game again: its decks' lobby, if this browser holds
-- them all, the host watching at everything again where it played no seat.
playAgain :: History.Game -> Maybe Next
playAgain game = MkToMatchup (Viewpoint.Everything <$ Monad.guard (History.watched game)) <$> (traverse History.deckName (History.seats game) >>= NonEmpty.nonEmpty)

-- | Where the home screen leads.
afterHome :: Home.Outcome -> Next
afterHome outcome = case outcome of
  Home.MkGo (Home.MkNewGame deck) -> MkToLobby deck
  Home.MkGo Home.MkBuildDeck -> MkToBuilder Nothing MkToHome
  Home.MkGo (Home.MkEditDeck name) -> MkToBuilder (Just name) MkToHome
  Home.MkGo (Home.MkBrowseDecks deck) -> MkToDecks deck
  Home.MkGo Home.MkBrowseCards -> MkToCards Nothing
  Home.MkGo Home.MkReplays -> MkToReplays Nothing
  Home.MkGo (Home.MkWatch source) -> MkToReplay source 0
  Home.MkGo (Home.MkPlayAgain decks) -> MkToMatchup Nothing decks
  _ -> MkToHome

-- | Where a section of the top bar leads.
sectionNext :: Bar.Section -> Next
sectionNext section = case section of
  Bar.MkHome -> MkToHome
  Bar.MkPlay -> MkToLobby Nothing
  Bar.MkDecks -> MkToDecks Nothing
  Bar.MkCards -> MkToCards Nothing
  Bar.MkReplays -> MkToReplays Nothing

-- | Where leaving the builder for `next` leads: the Decks screen on the
-- deck it saved, where it leads there at all.
returnTo :: Builder.Builder -> Next -> Next
returnTo built next = case next of
  MkToDecks selection -> MkToDecks (Decks.returning selection built)
  _ -> next

-- | The replay of the game kept by this key (History.key), from its start.
replayOf :: Text.Text -> Next
replayOf k = MkToReplay (Replay.MkPlayed k) 0
