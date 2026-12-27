{-# LANGUAGE Safe #-}

-- | A scenario as its replay shows it (Parun.Browser.Replay): its seats,
-- the decks they play, and what the page shows of each position.
module Parun.Web.Scenario where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Scenario as Scenario
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Entrant as Entrant
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.ScenarioFailure as ScenarioFailure
import qualified Parun.Types.Start as Start
import qualified Parun.Types.Stop as Stop
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.When as When
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.History as History
import qualified Parun.Web.Replay as Web.Replay

-- | A path's name beneath the root, less its extension.
nameOf :: FilePath -> FilePath -> Text.Text
nameOf root path =
  let beneath = Text.pack (drop (Foldable.length root + 1) path)
   in Maybe.fromMaybe beneath (Text.stripSuffix (Text.pack ".json") beneath)

-- | Each seat's deck as a replay names it, in seating order: a game
-- finished here's as its match-up did (History.deck), a scenario's by the
-- name its list gives it (DeckList.nameOf), else by the seat's label.
placesOf :: Maybe History.Game -> Scenario.Type.Scenario -> [Text.Text]
placesOf played scenario =
  let labels = Scenario.seatsOf scenario
   in case (played, Scenario.Type.start scenario) of
        (Just game, _) | Foldable.length (History.seats game) == Foldable.length labels -> fmap History.deck (History.seats game)
        (_, Start.FromDecks _ entrants _ _) -> fmap (\entrant -> Maybe.fromMaybe (Label.unwrap (Entrant.name entrant)) (DeckList.nameOf (Text.unlines (Entrant.deck entrant)))) (Foldable.toList entrants)
        _ -> fmap (\label -> Label.unwrap label <> Text.pack ", as the board stands") labels

-- | The game kept for a scenario file imported (#10658) `at` milliseconds
-- since the epoch, the clock `ahead` minutes ahead of UTC, on `build`:
-- each seat a person's, its deck as a replay names it (placesOf), in the
-- turn of its timeline's last entry, with no result.
importedOf :: Integer -> Integer -> Text.Text -> Scenario.Type.Scenario -> History.Game
importedOf at ahead build scenario =
  let lastTurn = maybe 0 (When.turn . Timed.when) (Seq.lookup (Seq.length timeline - 1) timeline)
      timeline = Scenario.Type.timeline scenario
   in History.MkGame at ahead build Ending.MkStopped lastTurn [] (fmap (\deck -> History.MkSeat History.MkPerson deck Nothing Set.empty Nothing) (placesOf Nothing scenario)) Nothing True

-- | Each seat and the name the scenario gives it, in seating order.
seatsOf :: Scenario.Type.Scenario -> [(PlayerId.PlayerId, Text.Text)]
seatsOf = zip (fmap PlayerId.MkPlayerId [0 ..]) . fmap Label.unwrap . Scenario.seatsOf

-- | What the page shows of a stop, each seat named in its entry's line as
-- `names` names it by its label, stepping on by itself where `playing`.
frameOf :: (CardName.CardName -> Either e (Maybe Card.Card)) -> Map.Map Text.Text Text.Text -> Text.Text -> Scenario.Type.Scenario -> [(PlayerId.PlayerId, Text.Text)] -> Natural.Natural -> Bool -> Natural.Natural -> Either ScenarioFailure.ScenarioFailure Stop.Stop -> PlayerId.PlayerId -> Maybe (Web.Card.Reading ObjectId.ObjectId) -> Web.Replay.Frame
frameOf lookUp names name scenario seats count playing at stop seen reading =
  let base = Web.Replay.MkFrame name (Scenario.Type.description scenario) seats seen at count (Web.Replay.turnStarts (Foldable.toList (Scenario.Type.timeline scenario))) playing Nothing Web.Replay.unread Text.empty 0 Nothing Nothing Nothing reading Map.empty Nothing False
      shown board = base {Web.Replay.board = Just board, Web.Replay.written = Web.Card.written lookUp board}
   in case stop of
        Left failure -> base {Web.Replay.failure = Just (Scenario.render failure)}
        Right reached@(Stop.MkBefore _ timed asked) ->
          let board = PlayerView.Engine.viewFor (Viewpoint.Seat seen) (Stop.state reached)
           in (shown board)
                { Web.Replay.depth = Protocol.depthOf asked,
                  Web.Replay.entryLine = Just (Web.Replay.lineOf names (PlayerView.begun board) (Protocol.requestFor asked) timed),
                  Web.Replay.question = Protocol.requestFor asked
                }
        Right reached@(Stop.MkEnded _) -> shown (PlayerView.Engine.viewFor (Viewpoint.Seat seen) (Stop.state reached))
