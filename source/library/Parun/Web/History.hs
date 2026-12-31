{-# LANGUAGE Safe #-}

-- | The games this browser finished (#9431): each kept as the summary its
-- lists show and the scenario file it replays from (Command.rendered), the
-- newest 'cap' of them, as rows for the home screen and the replays.
module Parun.Web.History where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Color as Codec.Color
import qualified Parun.Codec.Scenario as Codec.Scenario
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Scenario as Scenario
import qualified Parun.Web.Card as Card
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Name as Name

-- | A finished game as its lists show it.
data Game = MkGame
  { -- | When it ended, in milliseconds since the Unix epoch: its key too.
    ended :: Integer,
    -- | How many minutes the page's clock ran ahead of UTC then.
    offset :: Integer,
    -- | The build that played it (Parun.Web.Link), whose rules replay it.
    build :: Text.Text,
    -- | How it ended for the player: won, lost or drawn, or who won a
    -- shared screen's game.
    verdict :: Ending.Verdict,
    -- | The turn it ended in.
    turns :: Natural.Type.Natural,
    -- | The result and how each player left (Ending.said).
    said :: [Text.Text],
    -- | Every seat, in seat order.
    seats :: [Seat],
    -- | The format its lists' headers name (Parun.DeckList.formatOf), if
    -- known.
    format :: Maybe Text.Text,
    -- | Whether it was imported from a scenario file rather than played
    -- here (#10658): it has no result, and each seat is a 'MkPerson'.
    imported :: Bool
  }
  deriving (Eq, Show)

-- | A seat of a finished game.
data Seat = MkSeat
  { who :: Who,
    -- | Its deck as the match-up names it (DeckBrowser.label); another
    -- browser's by its seat (Link.seatDeck).
    deck :: Text.Text,
    -- | Its deck's name (Lobby.deckName), where this browser held it, to
    -- play it again.
    deckName :: Maybe Text.Text,
    colours :: Set.Set Color.Color,
    -- | Its name (Parun.Web.Name): a listed one, or one typed here; none
    -- where this browser was told none.
    seatName :: Maybe Name.Name
  }
  deriving (Eq, Show)

-- | Who played a seat.
data Who
  = -- | The player this page plays.
    MkYou
  | MkBot
  | -- | A player invited from another browser, one the player also played
    -- on this screen, or the host who invited you.
    MkPerson
  | -- | Another player on this screen, handed it before each question
    -- (Link.MkHandedOver).
    MkHere
  deriving (Bounded, Enum, Eq, Show)

-- | The game's key: when it ended.
key :: Game -> Text.Text
key = Text.pack . show . ended

codec :: Codec.Codec Game
codec =
  Fields.object $
    MkGame
      <$> Fields.required "ended" Common.integer ended
      <*> Fields.required "offset" Common.integer offset
      <*> Fields.required "build" Common.text build
      <*> Fields.required "verdict" Ending.verdictCodec verdict
      <*> Fields.required "turns" Common.natural turns
      <*> Fields.required "said" (Common.list Common.text) said
      <*> Fields.required "seats" (Common.list seatCodec) seats
      <*> Fields.defaulted "format" Nothing (Common.maybe Common.text) format
      <*> Fields.defaulted "imported" False Common.boolean imported

seatCodec :: Codec.Codec Seat
seatCodec =
  Fields.object $
    ( \who' deck' name' colours' called ->
        MkSeat who' deck' name' colours' (called >>= Name.chosen)
    )
      <$> Fields.required "who" Arm.enum who
      <*> Fields.required "deck" Common.text deck
      <*> Fields.required "name" (Common.maybe Common.text) deckName
      <*> Fields.required "colours" (Common.set Codec.Color.codec) colours
      -- A summary kept before seats had names reads as one naming none.
      <*> Fields.defaulted "seatName" Nothing (Common.maybe Common.text) (fmap Name.text . seatName)

-- | A game's summary as the page keeps it: one line.
encode :: Game -> Text.Text
encode = Common.render . Codec.encode codec

-- | A kept summary, or why it does not read.
decode :: Text.Text -> Either Text.Text Game
decode kept = Common.parse kept >>= Codec.decode codec

-- | A kept game's scenario file, decoded, or why it does not.
scenarioOf :: Text.Text -> Either Text.Text Scenario.Scenario
scenarioOf file = Common.parse file >>= Codec.decode Codec.Scenario.codec

-- | How many games are kept: a new one past it drops the oldest.
cap :: Int
cap = 50

-- | The games kept once this one is added, newest first, and those it drops
-- past the 'cap'.
adding :: Game -> [Game] -> ([Game], [Game])
adding game games = splitAt cap (newestFirst (game : filter ((/= key game) . key) games))

-- | When the player last played each deck this browser holds, by its name
-- (deckName): when the newest game they played it in ended.
lastPlayed :: [Game] -> Map.Map Text.Text Integer
lastPlayed games =
  Map.fromListWith
    max
    ( do
        game <- games
        MkSeat MkYou _ (Just name) _ _ <- seats game
        pure (name, ended game)
    )

newestFirst :: [Game] -> [Game]
newestFirst = List.sortOn (Ord.Down . ended)

-- | The games kept, read back as keys and summaries: those that read,
-- newest first, up to the 'cap', and the keys of the rest, to forget: a
-- summary that does not read, and any game past the cap, which another tab
-- may have kept meanwhile.
loaded :: [(Text.Text, Text.Text)] -> ([Game], [Text.Text])
loaded kept =
  let (unread, games) = Either.partitionEithers (fmap (\(k, summary) -> either (const (Left k)) Right (decode summary)) kept)
      (keeping, past) = splitAt cap (newestFirst games)
   in (keeping, unread <> fmap key past)

-- | What to say of a game a build other than the one running played: its
-- answers may not replay the same game under rules or cards since changed.
-- Nothing for a game imported, whose build its file does not say.
drift :: Text.Text -> Game -> Maybe Text.Text
drift running game
  | imported game || build game == running = Nothing
  | otherwise = Just (Text.pack "Recorded on an older version; it may not replay exactly.")

-- | The game a play keeps, with its scenario file, ended `at` milliseconds
-- since the epoch, the clock `ahead` minutes ahead of UTC, on `build`,
-- between these seats, in the turn its trail last sampled (Ending.sampled),
-- under `format'`, if known: one with a result, which a concession gives;
-- none for one given up from the home screen or stopped short.
recordOf :: Integer -> Integer -> Text.Text -> [Seat] -> Maybe Text.Text -> Ending.Played -> Maybe (Game, Text.Text)
recordOf at ahead build' seats' format' played = case played of
  Ending.MkAbandoned -> Nothing
  Ending.MkFinished ending
    | Ending.verdict ending == Ending.MkStopped -> Nothing
    | otherwise ->
        -- A trail is empty only where no board was ever seen: no turn began.
        Just (MkGame at ahead build' (Ending.verdict ending) (maybe 0 fst (Maybe.listToMaybe (reverse (Ending.trail ending)))) (Ending.said ending) seats' format' False, Ending.scenario ending)

-- | The label the game's scenario gives the player's seat (Command.labels).
viewerLabel :: Game -> Maybe Text.Text
viewerLabel game = do
  at <- List.findIndex ((== MkYou) . who) (seats game)
  fmap Label.unwrap (Map.lookup (Command.idOf (Int.toNaturalSaturating at + 1)) (Command.labels (Natural.length (seats game))))

-- | What the game called each seat: each named one by its name, the rest
-- by their numbers.
naming :: Game -> Naming.Naming
naming = Name.naming . fmap seatName . seats

-- | What the replay calls each seat, by the label the game's scenario gives
-- it (Command.labels): what the game called it, "You" for the player's but
-- in a shared game, and any other by its name ('naming'), whoever played
-- it.
seatNames :: Game -> Map.Map Text.Text Text.Text
seatNames game =
  let count = Natural.length (seats game)
      named (n, seat) = (Label.unwrap <$> Map.lookup (Command.idOf n) (Command.labels count), if who seat == MkYou && not (shared game) then Text.pack "You" else Wording.player (naming game) (Command.idOf n))
   in Map.fromList
        ( do
            (Just label, name) <- fmap named (zip [1 :: Natural.Type.Natural ..] (seats game))
            pure (label, name)
        )

-- | Whether another player played on this screen, so the game takes no
-- seat's side.
shared :: Game -> Bool
shared = Foldable.any ((== MkHere) . who) . seats

-- | Whether the player played none of its seats, watching a game this page
-- hosted.
watched :: Game -> Bool
watched game = not (imported game) && Foldable.all ((/= MkYou) . who) (seats game)

-- | How the game ended for the player, as a word, or who won a shared
-- screen's game, by its name ('naming'); "Imported" for one imported.
outcome :: Game -> String
outcome game
  | imported game = "Imported"
  | otherwise = case verdict game of
      Ending.MkWon -> "Won"
      Ending.MkLost -> "Lost"
      Ending.MkDrawn -> "Draw"
      Ending.MkWonBy pids -> Text.unpack (Wording.listing (fmap (Wording.player (naming game)) (Foldable.toList pids))) <> " won"
      Ending.MkTeamWonBy team -> Text.unpack (Wording.team team) <> " won"
      Ending.MkStopped -> "Stopped"

-- | The game's title, by its format, if known, and its players' names
-- (Name.labels): "Commander game versus Lucas", "Game versus Lucas and
-- Yuki"; a game taking no seat's side, shared or imported, is "between"
-- them all.
title :: Game -> Text.Text
title game =
  let called = Name.labels (fmap (\(n, seat) -> (Wording.player Wording.unnamed (Command.idOf n), seatName seat)) (zip [1 ..] (seats game)))
      sided = not (shared game) && Foldable.any ((== MkYou) . who) (seats game)
      (word, named) =
        if sided
          then
            ( " versus ",
              fmap snd (filter (\(seat, _) -> who seat /= MkYou) (zip (seats game) called))
            )
          else (" between ", called)
   in maybe (Text.pack "Game") (\f -> DeckBrowser.formatTitle f <> Text.pack " game") (format game) <> Text.pack word <> Wording.listing named

-- | When the game ended on the page's clock then: "21 Nov 2026, 14:05".
date :: Game -> String
date game =
  let local = div (ended game) 60000 + offset game
      (days, minutes) = divMod local 1440
      (year, month, day) = civil days
      months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
      twoDigits n = (if n < 10 then "0" else "") <> show n
   in show day <> " " <> Maybe.fromMaybe "" (lookup month (zip [1 ..] months)) <> " " <> show year <> ", " <> twoDigits (div minutes 60) <> ":" <> twoDigits (mod minutes 60)

-- | The name a downloaded game is saved under, by when it ended on the
-- page's clock then, to the second: "parun-game-2026-11-21-140500.json".
fileName :: Game -> Text.Text
fileName game = fileNamed "game" (ended game) (offset game)

-- | The name a file of this kind is saved under, by when it was: milliseconds
-- since the Unix epoch and minutes ahead of UTC.
fileNamed :: String -> Integer -> Integer -> Text.Text
fileNamed kind at ahead =
  let (days, seconds) = divMod (div at 1000 + ahead * 60) 86400
      (year, month, day) = civil days
      twoDigits n = (if n < 10 then "0" else "") <> show n
   in Text.pack ("parun-" <> kind <> "-" <> show year <> "-" <> twoDigits month <> "-" <> twoDigits day <> "-" <> twoDigits (div seconds 3600) <> twoDigits (mod (div seconds 60) 60) <> twoDigits (mod seconds 60) <> ".json")

-- | The proleptic Gregorian year, month and day so many days after 1 January
-- 1970 (Howard Hinnant's civil_from_days).
civil :: Integer -> (Integer, Integer, Integer)
civil days =
  let z = days + 719468
      era = div z 146097
      doe = z - era * 146097
      yoe = div (doe - div doe 1460 + div doe 36524 - div doe 146096) 365
      doy = doe - (365 * yoe + div yoe 4 - div yoe 100)
      mp = div (5 * doy + 2) 153
      day = doy - div (153 * mp + 2) 5 + 1
      month = if mp < 10 then mp + 3 else mp - 9
   in (yoe + era * 400 + (if month <= 2 then 1 else 0), month, day)

-- | A game as a row of a list: how it ended, its 'title', the decks and
-- their colours, its last turn and its date, then `actions`.
row :: Game -> [Html.Html msg] -> Html.Html msg
row game actions =
  let tone = case verdict game of
        Ending.MkWon -> "won"
        Ending.MkLost -> "lost"
        _ -> "drawn"
      seatOf seat = Element.el "span" ["game-row-deck"] [] (Element.el "span" ["pips"] [] (fmap (Mana.symbol . Text.pack . Card.letterUpper) (Foldable.toList (colours seat))) : [Element.text (deck seat)])
   in Element.el
        "li"
        ["game-row"]
        []
        [ Element.el "span" ["result", tone] [] [Element.string (outcome game)],
          Element.el
            "div"
            ["game-row-text"]
            []
            [ Element.el "span" ["game-row-title"] [] [Element.text (title game)],
              Element.el "span" ["game-row-matchup"] [] (List.intersperse (Element.el "span" ["versus"] [] [Element.string " vs "]) (fmap seatOf (seats game))),
              Element.el "span" ["muted", "game-row-meta"] [] [Element.string ("Turn " <> show (turns game) <> " \x00b7 " <> date game)]
            ],
          Element.el "div" ["game-row-actions"] [] actions
        ]
