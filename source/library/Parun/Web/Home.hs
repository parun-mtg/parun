{-# LANGUAGE Safe #-}

-- | The web client's first screen: what to do, drawn before any data has
-- loaded (#9075). A game left for here comes first, to resume; then the
-- way to start a game or build a deck; then the decks saved in this browser
-- and the games finished lately; then the legal notice.
module Parun.Web.Home where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Web.Bar as Bar
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Element as Element
import qualified Parun.Web.History as History
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Replay as Replay

data Home = MkHome
  { -- | The game left for here, to resume.
    paused :: Maybe Paused,
    -- | Why something the screen waits on did not load.
    problem :: Maybe Text.Text,
    -- | The decks saved in this browser, as read so far.
    saved :: [Deck],
    -- | The games finished in this browser, newest first (Parun.Web.History).
    finished :: [History.Game]
  }
  deriving (Eq, Show)

-- | Where a game left for the home screen stands, as the question waiting
-- showed it.
data Paused = MkPaused
  { -- | Nothing where the question showed no board.
    turn :: Maybe Natural.Natural,
    -- | Each seat's name, its deck where known, and its life, in turn order.
    lives :: [(Text.Text, Maybe Text.Text, Integer)]
  }
  deriving (Eq, Show)

-- | A saved deck as the home screen lists it.
data Deck = MkDeck
  { -- | Its name (Lobby.deckName).
    name :: Text.Text,
    -- | Its name as shown (DeckBrowser.describe).
    shownAs :: Text.Text,
    -- | Its colours, empty until read.
    colours :: Set.Set Color.Color,
    -- | How many cards its main deck holds, once read.
    size :: Maybe Natural.Natural
  }
  deriving (Eq, Show)

-- | Where the home screen leads.
data Choice
  = -- | The lobby, your seat alone, with this deck yours if any.
    MkNewGame (Maybe Text.Text)
  | -- | The deck builder, on a new deck.
    MkBuildDeck
  | -- | The Decks screen, with this deck selected if any.
    MkBrowseDecks (Maybe Text.Text)
  | -- | The Cards screen.
    MkBrowseCards
  | MkReplays
  | -- | This replay, from its start.
    MkWatch Replay.Source
  | -- | The lobby, on these decks: yours, then each bot's.
    MkPlayAgain (NonEmpty.NonEmpty Text.Text)
  deriving (Eq, Show)

-- | What a tap on the home screen does.
data Event
  = MkChoose Choice
  | MkResume
  | -- | Stays on the home screen.
    MkCancel
  deriving (Eq, Show)

-- | What the home screen does after an event.
data Outcome
  = -- | Shows this home screen.
    MkStay Home
  | -- | Leaves for this choice; a paused game is asked about where a new
    -- one starts (Lobby.abandons).
    MkGo Choice
  | -- | Returns to the paused game.
    MkBack
  deriving (Eq, Show)

-- | Nothing loaded, no game paused.
new :: Home
new = MkHome Nothing Nothing [] []

-- | A game between these decks, in seat order (DeckBrowser.label), paused
-- at the board the question waiting showed, if any.
pausedOn :: Naming.Naming -> [Text.Text] -> Maybe PlayerView.PlayerView -> Paused
pausedOn naming decks board = case board of
  Nothing -> MkPaused Nothing []
  Just b ->
    MkPaused
      (Just (PlayerView.turn b))
      ( do
          s <- PlayerView.seats b
          let p = SeatView.player s
          pure (if Just p == PlayerView.viewer b then Text.pack "You" else Wording.player naming p, Maybe.listToMaybe (List.genericDrop (PlayerId.unwrap p) decks), SeatView.life s)
      )

-- | What a tap on the top bar's section means here.
navigate :: Bar.Section -> Event
navigate section = case section of
  Bar.MkHome -> MkCancel
  Bar.MkPlay -> MkChoose (MkNewGame Nothing)
  Bar.MkDecks -> MkChoose (MkBrowseDecks Nothing)
  Bar.MkCards -> MkChoose MkBrowseCards
  Bar.MkReplays -> MkChoose MkReplays

update :: Event -> Home -> Outcome
update event home = case event of
  MkChoose choice -> MkGo choice
  MkResume -> MkBack
  MkCancel -> MkStay home

-- | The game in progress, to resume, else what Parun is; the ways to start
-- one; then the decks saved here and the games finished lately.
view :: Home -> Html.Html Event
view home =
  Element.el "main" ["home"] [] $
    fmap (\p -> Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] [Element.text p]) (Maybe.maybeToList (problem home))
      <> [maybe welcome pausedView (paused home)]
      <> ( do
             Monad.guard (Maybe.isJust (paused home))
             [starting []]
         )
      <> ( do
             Monad.guard (not (Foldable.null (saved home)))
             [decksView (History.lastPlayed (finished home)) (saved home)]
         )
      <> ( do
             Monad.guard (not (Foldable.null (finished home)))
             [recentView (take listed (finished home))]
         )
      <> [legal]

-- | What Parun is, and the ways to start.
welcome :: Html.Html Event
welcome =
  Element.el
    "section"
    ["panel", "welcome"]
    [Element.attr "aria-label" (Text.pack "Play")]
    [ Element.el "h1" [] [] [Element.string "Play Magic: The Gathering"],
      Element.el "p" ["muted"] [] [Element.string "Against a bot, with friends, or on your own."],
      starting ["primary"]
    ]

-- | The ways to start: a game, its button with these classes, or a deck.
starting :: [String] -> Html.Html Event
starting classes =
  Element.el
    "div"
    ["start-actions"]
    []
    [ Element.button ("new-game" : classes) (MkChoose (MkNewGame Nothing)) [Element.string "New game"],
      Element.button [] (MkChoose MkBuildDeck) [Element.string "Build a deck"]
    ]

-- | The game in progress: its turn, each seat's life total and deck, and
-- the way back to it.
pausedView :: Paused -> Html.Html Event
pausedView game =
  Element.el
    "section"
    ["panel", "in-progress"]
    [Element.attr "aria-label" (Text.pack "Game in progress")]
    [ Element.el
        "div"
        ["where"]
        []
        [ Element.el "span" ["eyebrow"] [] [Element.string "Game in progress"],
          Element.el "h1" [] [] [Element.string (maybe "Waiting for you" (\n -> "Turn " <> show n) (turn game))],
          Element.el "p" ["muted"] [] [Element.string "Starting another game abandons this one, which Replays won't keep."]
        ],
      Element.el
        "dl"
        ["lives"]
        []
        (fmap (\(who, deck, life) -> Element.el "div" ["seat-life"] [] $ [Element.el "dt" ["eyebrow"] [] [Element.text who], Element.el "dd" [] [] [Element.string (show life)]] <> fmap (\d -> Element.el "dd" ["seat-deck", "muted"] [] [Element.text d]) (Maybe.maybeToList deck)) (lives game)),
      Element.button ["primary", "resume"] MkResume [Element.string "Resume"]
    ]

-- | How many of the saved decks, and of the games finished lately, the home
-- screen lists.
listed :: Int
listed = 5

-- | The games finished lately, each to watch again, and the way to every one.
recentView :: [History.Game] -> Html.Html Event
recentView games =
  Element.el
    "section"
    ["panel", "recent-games"]
    []
    [ Element.el "div" ["panel-head"] [] [Element.el "h2" [] [] [Element.string "Recent games"], Element.button ["quiet"] (MkChoose MkReplays) [Element.string "All games"]],
      Element.el "ul" ["game-rows"] [] (fmap (\game -> History.row game [Element.button ["quiet"] (MkChoose (MkWatch (Replay.MkPlayed (History.key game)))) [Element.string "Watch"]]) games)
    ]

-- | The decks saved in this browser, those `played` most recently first,
-- each to play, its name opening the Decks screen on it, and the way to every
-- one.
decksView :: Map.Map Text.Text Integer -> [Deck] -> Html.Html Event
decksView played decks =
  let row deck =
        Element.el
          "li"
          []
          []
          [ Element.el "span" ["pips"] [] (fmap (Mana.symbol . Text.pack . Card.letterUpper) (Set.toList (colours deck))),
            Element.button ["quiet", "deck-row-name"] (MkChoose (MkBrowseDecks (Just (name deck)))) [Element.text (shownAs deck)],
            Element.el "span" ["muted"] [] [Element.string (maybe "" (\n -> show n <> " cards") (size deck))],
            Element.el "button" ["quiet"] [Element.attr "type" (Text.pack "button"), Element.attr "aria-label" (Text.pack "Play " <> shownAs deck), Element.on "click" (MkChoose (MkNewGame (Just (name deck))))] [Element.string "Play"]
          ]
   in Element.el
        "section"
        ["panel", "your-decks"]
        []
        [ Element.el "div" ["panel-head"] [] [Element.el "h2" [] [] [Element.string "Your decks"], Element.button ["quiet"] (MkChoose (MkBrowseDecks Nothing)) [Element.string "All decks"]],
          Element.el "ul" ["deck-rows"] [] (fmap row (take listed (List.sortOn (\deck -> Ord.Down (Map.lookup (name deck) played)) decks)))
        ]

-- | The Fan Content Policy's notice, and where Parun's source is.
legal :: Html.Html msg
legal =
  let link href said = Element.el "a" [] [Element.attr "href" (Text.pack href), Element.attr "target" (Text.pack "_blank"), Element.attr "rel" (Text.pack "noopener")] [Element.string said]
   in Element.el
        "footer"
        ["legal"]
        []
        [ Element.el
            "p"
            []
            []
            [ Element.string "Parun is unofficial Fan Content permitted under the ",
              link "https://company.wizards.com/en/legal/fancontentpolicy" "Fan Content Policy",
              Element.string ". Not approved/endorsed by Wizards. Portions of the materials used are property of Wizards of the Coast. \x00a9Wizards of the Coast LLC. Magic: The Gathering is a trademark of Wizards of the Coast LLC; Universes Beyond names belong to their respective owners."
            ],
          Element.el "p" [] [] [link "https://github.com/parun-mtg/parun" "Parun on GitHub"]
        ]
