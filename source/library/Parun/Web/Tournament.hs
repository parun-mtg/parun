{-# LANGUAGE Safe #-}

-- | The web client's event (Parun.Play.Tournament), as the lobby shows it
-- (Parun.Web.Lobby): starting one, its standings and pairings between
-- matches, and how it ended.
module Parun.Web.Tournament where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Name as Name

-- | The lobby's side for events.
data Screen = MkScreen
  { -- | The event in progress, or just finished.
    running :: Maybe Tournament.Tournament,
    -- | Whether the game set aside for the lobby is one of the event's.
    underway :: Bool,
    -- | The deck to start an event with, once chosen.
    entering :: Maybe Text.Text,
    -- | How every bot in it is to play.
    bots :: (Difficulty.Difficulty, Persona.Persona),
    -- | Whether dropping out is being asked about.
    leaving :: Bool
  }
  deriving (Eq, Show)

data Event
  = -- | Starts an event with the deck chosen; the shell does it.
    MkEnter
  | -- | Plays the event's next game, or goes back to the one set aside; the
    -- shell does it.
    MkPlay
  | -- | Asks whether to drop out.
    MkLeave
  | -- | Stays in after all.
    MkStay
  | -- | Drops out, which forgets the event; the shell does it.
    MkDropOut
  | -- | Puts a finished event away for a new one; the shell does it.
    MkAnother
  | -- | Sets every bot's difficulty to the one whose name is chosen.
    MkDifficulty
  | -- | Sets every bot's persona to the one whose name is chosen.
    MkPersona
  deriving (Eq, Show)

-- | No event, no deck chosen for one.
new :: Screen
new = MkScreen Nothing False Nothing BotSettings.defaultBot False

update :: Event -> Text.Text -> Screen -> Screen
update event typed screen = case event of
  MkEnter -> screen
  MkPlay -> screen
  MkLeave -> screen {leaving = True}
  MkStay -> screen {leaving = False}
  MkDropOut -> screen
  MkAnother -> screen
  MkDifficulty -> screen {bots = BotSettings.levelled typed (bots screen)}
  MkPersona -> screen {bots = BotSettings.styled typed (bots screen)}

-- | Whether there is an event with matches still to play.
inProgress :: Screen -> Bool
inProgress = maybe False (not . Tournament.finished) . running

-- | The event as the page keeps it: one line.
encode :: Tournament.Tournament -> Text.Text
encode = Common.render . Codec.encode Tournament.codec

-- | A kept event, or why it does not read.
decode :: Text.Text -> Either Text.Text Tournament.Tournament
decode kept = Common.parse kept >>= Codec.decode Tournament.codec

-- | The next game of the player's match, dealt as the event has it: this
-- player at the first seat, untimed, under no option.
dealt :: Tournament.Tournament -> Maybe Link.Dealt
dealt event = do
  (round', yours) <- Tournament.current event
  you <- Tournament.entrantAt event (Tournament.one yours)
  bot <- Tournament.entrantAt event (Tournament.two yours)
  [mine, theirs] <- Just (Tournament.lists yours)
  pure
    Link.MkDealt
      { Link.seats = (Tournament.deck you, mine) :| [(Tournament.deck bot, theirs)],
        Link.watching = Nothing,
        Link.names = fmap (Tournament.called Monad.>=> Name.chosen) [you, bot],
        Link.invited = [],
        Link.locals = Map.empty,
        Link.settings = GameSettings.plain,
        Link.clock = Nothing,
        Link.series = Just (Tournament.series yours),
        Link.inRound = Just round'
      }

-- | The event once this game of it came out so (Tournament.report); as it
-- was after any other game.
reported :: Link.Dealt -> Maybe PlayerId.PlayerId -> Series.Outcome -> Tournament.Tournament -> Tournament.Tournament
reported game picked outcome event = Maybe.fromMaybe event $ do
  round' <- Link.inRound game
  number <- Series.number <$> Link.series game
  pure (Tournament.report round' number picked outcome (fmap snd (Foldable.toList (Link.seats game))) event)

-- | Whether a kept game is over and done with: an event's, but not the one
-- the event kept waits on.
stale :: Maybe Tournament.Tournament -> Link.Saved -> Bool
stale event kept = case Link.origin kept of
  Link.MkReplayed _ -> False
  Link.MkLobby game -> case (Link.inRound game, Link.series game) of
    (Just round', Just games) -> not (maybe False (Tournament.awaits round' (Series.number games)) event)
    _ -> False

-- | How an entrant is called on this page.
nameOf :: Tournament.Tournament -> Int -> Text.Text
nameOf event i
  | i == 0 = Text.pack "You"
  | otherwise = Maybe.fromMaybe (Text.pack ("Player " <> show (i + 1))) (Tournament.entrantAt event i >>= Tournament.called)

-- | A place as it is said: "2nd".
ordinal :: Natural.Natural -> String
ordinal n =
  let ending
        | mod (div n 10) 10 == 1 = "th"
        | otherwise = case mod n 10 of
            1 -> "st"
            2 -> "nd"
            3 -> "rd"
            _ -> "th"
   in show n <> ending

-- | The button that starts the next game: a round not begun yet, or the
-- match to go on with, `aside` its game set aside.
playLabel :: Bool -> Natural.Natural -> Tournament.Pairing -> String
playLabel aside round' yours =
  let game = Series.number (Tournament.series yours)
   in if game == 1 && not aside then "Play round " <> show round' else "Continue round " <> show round' <> ", game " <> show game

-- | The left column of the lobby while no event runs: the player's deck for
-- one, how the bots play, and Start, with what stops it, if anything, and
-- why their deck breaks its format.
entry :: Screen -> Html.Html Event -> Maybe String -> [Text.Text] -> [Html.Html Event]
entry screen held blocking problems =
  [ Element.el "h1" [] [] [Element.string "New event"],
    Element.el "p" ["muted"] [] [Element.string ("You and " <> show (Tournament.size - 1) <> " bots play " <> show Tournament.length' <> " Swiss rounds, each a best-of-three match.")],
    Element.el "span" ["eyebrow"] [] [Element.string "Your deck"],
    held,
    Element.el "span" ["eyebrow"] [] [Element.string "The bots"],
    BotSettings.botView "event" MkDifficulty MkPersona (bots screen),
    Element.el "div" ["lobby-start"] [] $
      [ Element.el
          "button"
          ["primary", "start"]
          ([Element.attr "type" (Text.pack "button"), Element.on "click" MkEnter, Element.attr "aria-describedby" (Text.pack "start-note")] <> (Monad.guard (Maybe.isJust blocking) *> [Element.attr "disabled" Text.empty]))
          [Element.string "Start event"],
        Element.el "p" ["start-note", "muted"] [Element.attr "id" (Text.pack "start-note"), Element.attr "aria-live" (Text.pack "polite")] [Element.string (Maybe.fromMaybe "The event keeps a copy of your deck as it is now." blocking)]
      ]
        <> (Monad.guard (not (Foldable.null problems)) *> [Element.el "ul" ["problems", "refusal"] [] (fmap (\p -> Element.el "li" [] [] [Element.text p]) problems)])
  ]

-- | An event in progress or finished: where the player stands and what they
-- may do, the standings, the round under way, those played, and their deck,
-- whose cards `sections` reads from its list.
view :: (Text.Text -> [(String, [(Natural.Natural, Text.Text)])]) -> Screen -> Tournament.Tournament -> [Html.Html Event]
view sections screen event =
  let standings = Tournament.standings event
      place' = maybe "" (ordinal . Tournament.place) (Foldable.find ((== 0) . Tournament.entrant) standings)
      over = Tournament.finished event
      (title, doing) = case Tournament.current event of
        Just (round', yours) ->
          ( "Round " <> show round' <> " of " <> show Tournament.length',
            [ Element.button ["primary", "start"] MkPlay [Element.string (playLabel (underway screen) round' yours)],
              Element.button ["quiet", "drop-out"] MkLeave [Element.string "Drop out"]
            ]
          )
        Nothing -> ("You finished " <> place', [Element.button ["primary", "start"] MkAnother [Element.string "New event"]])
      played = filter (not . Foldable.any (Series.undecided . Tournament.series) . snd) (zip [1 :: Int ..] (Tournament.rounds event))
   in [ Element.el "section" ["event-head"] [Element.attr "aria-label" (Text.pack "Event")] $
          [ Element.el "span" ["eyebrow"] [] [Element.string "Constructed event"],
            Element.el "h1" [] [] [Element.string title]
          ]
            <> [if leaving screen && not over then droppingOut else Element.el "div" ["choices"] [] doing],
        Element.el
          "section"
          ["panel", "event-standings"]
          [Element.attr "aria-labelledby" (Text.pack "standings")]
          [ Element.el "h2" [] [Element.attr "id" (Text.pack "standings")] [Element.string (if over then "Final standings" else "Standings")],
            standingsTable event standings,
            Element.el "p" ["muted"] [] [Element.string "Results between bots are simulated."]
          ],
        Element.el
          "div"
          ["event-rounds"]
          []
          ( foldMap (\(round', _) -> [roundView event ("Round " <> show round' <> " pairings") (foldMap snd (List.unsnoc (Tournament.rounds event)))]) (Tournament.current event)
              <> fmap (\(n, pairings) -> roundView event ("Round " <> show n <> " results") pairings) (reverse played)
              <> foldMap (pure . deckView sections) (Tournament.entrantAt event 0)
          )
      ]

-- | Whether to drop out, asked.
droppingOut :: Html.Html Event
droppingOut =
  Element.el
    "section"
    ["panel", "confirm"]
    [Element.attr "role" (Text.pack "alertdialog"), Element.attr "aria-label" (Text.pack "Drop out of the event?")]
    [ Element.el "p" [] [] [Element.string "Dropping out ends the event, and it can't be picked up again. The games you finished stay in Replays."],
      Element.el "div" ["choices"] [] [Element.button ["primary"] MkStay [Element.string "Stay in"], Element.button [] MkDropOut [Element.string "Drop out"]]
    ]

standingsTable :: Tournament.Tournament -> [Tournament.Standing] -> Html.Html Event
standingsTable event standings =
  let heading classes = Element.el "th" classes [Element.attr "scope" (Text.pack "col")] . pure . Element.string
      row s =
        Element.el
          "tr"
          (Monad.guard (Tournament.entrant s == 0) *> ["you"])
          []
          [ Element.el "td" ["number"] [] [Element.string (show (Tournament.place s))],
            Element.el "td" ["entrant"] [] [Element.text (nameOf event (Tournament.entrant s))],
            Element.el "td" ["number"] [] [Element.string (show (Tournament.won s) <> "-" <> show (Tournament.lost s))],
            Element.el "td" ["number"] [] [Element.string (show (Tournament.points s))]
          ]
   in Element.el
        "table"
        ["standings"]
        []
        [ Element.el "thead" [] [] [Element.el "tr" [] [] [heading ["number"] "Place", heading ["entrant"] "Name", heading ["number"] "Matches", heading ["number"] "Points"]],
          Element.el "tbody" [] [] (fmap row standings)
        ]

-- | A round's matches under this heading, each with its result, or the
-- player's with its score so far.
roundView :: Tournament.Tournament -> String -> [Tournament.Pairing] -> Html.Html Event
roundView event title pairings =
  let naming pairing = Naming.MkNaming (Map.fromList (zip Series.players (fmap (nameOf event) [Tournament.one pairing, Tournament.two pairing])))
      line pairing =
        let games = Tournament.series pairing
            yours = Tournament.one pairing == 0
            versus = nameOf event (Tournament.one pairing) <> Text.pack " vs " <> nameOf event (Tournament.two pairing)
            said
              | Foldable.null (Series.winners games) = []
              | otherwise = [Element.el "span" ["muted"] [] [Element.text (Offer.capitalised (Series.standing (naming pairing) (PlayerId.MkPlayerId 0 <$ Monad.guard yours) games))]]
         in Element.el "li" (Monad.guard yours *> ["you"]) [] (Element.el "strong" [] [] [Element.text versus] : said)
   in Element.el "section" ["panel", "event-round"] [] [Element.el "h2" [] [] [Element.string title], Element.el "ul" [] [] (fmap line pairings)]

-- | The deck the player entered with, its cards folded away.
deckView :: (Text.Text -> [(String, [(Natural.Natural, Text.Text)])]) -> Tournament.Entrant -> Html.Html Event
deckView sections you =
  let held = sections (Tournament.list you)
      count cards = Foldable.sum (fmap fst cards)
      part (title, cards) =
        [ Element.el "h3" [] [] [Element.string (title <> " (" <> show (count cards) <> ")")],
          Element.el "ul" [] [] (fmap (\(n, card) -> Element.el "li" [] [] [Element.text (Text.pack (show n <> " ") <> card)]) cards)
        ]
   in Element.el
        "section"
        ["panel", "event-deck"]
        []
        [ Element.el "h2" [] [] [Element.string "Your deck"],
          Element.el
            "details"
            []
            []
            (Element.el "summary" [] [] [Element.text (DeckBrowser.label (DeckBrowser.titleIn (Tournament.deck you, Tournament.list you)) (Tournament.deck you))] : Foldable.concatMap part held)
        ]
