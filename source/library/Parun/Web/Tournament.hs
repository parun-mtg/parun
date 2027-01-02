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
import qualified Data.Ord as Ord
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
import qualified Parun.Web.Drafting as Drafting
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
    leaving :: Bool,
    -- | Where the decks of an event to start come from.
    source :: Source,
    -- | The sets whose boosters may be opened, newest first, once listed, or
    -- why they are not.
    sets :: Maybe (Either Text.Text [Set]),
    -- | What the sets are searched by.
    typed :: Text.Text,
    -- | The code of the set chosen for an event.
    chosen :: Maybe Text.Text,
    -- | The cards of the event in progress that this build has none of, once
    -- looked for: with any, it can only be dropped.
    missing :: Maybe [Text.Text]
  }
  deriving (Eq, Show)

-- | Where the decks of an event to start come from (Tournament.Kind).
data Source
  = MkConstructed
  | MkSealed
  | MkDraft
  deriving (Bounded, Enum, Eq, Show)

-- | A set whose boosters may be opened.
data Set = MkSet
  { code :: Text.Text,
    setName :: Text.Text,
    -- | Its release date, as YYYY-MM-DD.
    released :: Text.Text
  }
  deriving (Eq, Show)

data Event
  = -- | Starts an event with the deck chosen; the shell does it.
    MkEnter
  | -- | Plays the event's next game, or goes back to the one set aside; the
    -- shell does it.
    MkPlay
  | -- | Goes on to the event's draft, or its packs, and the deck built of
    -- them; the shell does it.
    MkBuild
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
  | -- | Has the decks of an event to start come from there.
    MkSource Source
  | -- | Searches the sets by what is typed.
    MkSearch
  | -- | Chooses the set with this code.
    MkChoose Text.Text
  deriving (Eq, Show)

-- | No event, no deck chosen for one.
new :: Screen
new =
  MkScreen
    { running = Nothing,
      underway = False,
      entering = Nothing,
      bots = BotSettings.defaultBot,
      leaving = False,
      source = MkConstructed,
      sets = Nothing,
      typed = Text.empty,
      chosen = Nothing,
      missing = Nothing
    }

update :: Event -> Text.Text -> Screen -> Screen
update event value screen = case event of
  MkEnter -> screen
  MkPlay -> screen
  MkBuild -> screen
  MkLeave -> screen {leaving = True}
  MkStay -> screen {leaving = False}
  MkDropOut -> screen
  MkAnother -> screen
  MkDifficulty -> screen {bots = BotSettings.levelled value (bots screen)}
  MkPersona -> screen {bots = BotSettings.styled value (bots screen)}
  MkSource from -> screen {source = from}
  MkSearch -> screen {typed = value}
  MkChoose which -> screen {chosen = Just which}

-- | Whether the sets are being chosen from.
listing :: Screen -> Bool
listing screen = Maybe.isNothing (running screen) && source screen /= MkConstructed

-- | The set chosen, of those listed.
chosenSet :: Screen -> Maybe Set
chosenSet screen = do
  Right among <- sets screen
  which <- chosen screen
  Foldable.find ((== which) . code) among

-- | What keeps an event of packs from starting, if anything.
unready :: Screen -> Maybe String
unready screen = case sets screen of
  Nothing -> Just "Reading the sets\x2026"
  Just (Left _) -> Just "The sets did not load."
  Just (Right _) -> if Maybe.isNothing (chosenSet screen) then Just "Choose a set to start." else Nothing

-- | The sets whose names or codes hold what is typed.
found :: Screen -> [Set] -> [Set]
found screen = filter (\set -> Foldable.any (DeckBrowser.holds (typed screen)) [setName set, code set])

-- | The sets of these codes, newest first, each named by `releases`, or else
-- as `named`.
setsOf :: Map.Map Text.Text DeckBrowser.Release -> Map.Map Text.Text Set -> [Text.Text] -> [Set]
setsOf releases named codes =
  let set which = Map.findWithDefault (MkSet which which Text.empty) which (Map.union (Map.mapWithKey (\k r -> MkSet k (DeckBrowser.setName r) (DeckBrowser.released r)) releases) named)
   in List.sortOn (\s -> (Ord.Down (released s), setName s)) (fmap set codes)

-- | What a player calls an event of a set's packs, and their deck in it.
called :: Source -> Text.Text -> Text.Text
called from set = Text.unwords [set, Text.toLower (Text.pack (sourceName from))]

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
  [mine, theirs] <- Tournament.lists yours <$ Monad.guard (Maybe.isNothing (Tournament.unbuilt event))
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

-- | The event once this game of it came out so (Tournament.report), its lists
-- those the match goes on with (Intermission.without); as it was after any
-- other game.
reported :: Link.Dealt -> Maybe PlayerId.PlayerId -> Series.Outcome -> Tournament.Tournament -> Tournament.Tournament
reported game picked outcome event = Maybe.fromMaybe event $ do
  round' <- Link.inRound game
  match <- Link.series game
  pure (Tournament.report round' (Series.number match) picked outcome (Series.started match) (fmap snd (Foldable.toList (Link.seats game))) event)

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
-- one, or the set to open, how the bots play, and Start, with what stops it,
-- if anything, and why their deck breaks its format.
entry :: Screen -> Html.Html Event -> Maybe String -> [Text.Text] -> [Html.Html Event]
entry screen held blocking problems =
  [ Element.el "h1" [] [] [Element.string "New event"],
    Element.el "div" ["segmented", "sources"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "Kind of event")] (fmap (\from -> pressing (source screen == from) (MkSource from) [Element.string (sourceName from)]) [minBound .. maxBound]),
    Element.el "p" ["muted"] [] [Element.string ((case source screen of MkConstructed -> "Bring a deck. "; MkSealed -> "Everyone opens six packs of one set and builds a deck of 40 or more cards. "; MkDraft -> "Everyone opens three packs of one set, picks a card at a time and passes the rest, and builds a deck of 40 or more cards. ") <> "You and " <> show (Tournament.size - 1) <> " bots play " <> show Tournament.length' <> " Swiss rounds, each a best-of-three match.")],
    Element.el "span" ["eyebrow"] [] [Element.string (case source screen of MkConstructed -> "Your deck"; _ -> "The set")],
    held,
    Element.el "span" ["eyebrow"] [] [Element.string "The bots"],
    BotSettings.botView "event" MkDifficulty MkPersona (bots screen),
    Element.el "div" ["lobby-start"] [] $
      [ Element.el
          "button"
          ["primary", "start"]
          ([Element.attr "type" (Text.pack "button"), Element.on "click" MkEnter, Element.attr "aria-describedby" (Text.pack "start-note")] <> (Monad.guard (Maybe.isJust blocking) *> [Element.attr "disabled" Text.empty]))
          [Element.string "Start event"],
        Element.el "p" ["start-note", "muted"] [Element.attr "id" (Text.pack "start-note"), Element.attr "aria-live" (Text.pack "polite")] [Element.string (Maybe.fromMaybe (case source screen of MkConstructed -> "The event keeps a copy of your deck as it is now."; MkSealed -> "Your packs are opened once, and stay with the event."; MkDraft -> "The bots pick at once and wait for you. A pick is final.") blocking)]
      ]
        <> (Monad.guard (not (Foldable.null problems)) *> [Element.el "ul" ["problems", "refusal"] [] (fmap (\p -> Element.el "li" [] [] [Element.text p]) problems)])
  ]

-- | What a kind of event is called.
sourceName :: Source -> String
sourceName from = case from of
  MkConstructed -> "Constructed"
  MkSealed -> "Sealed"
  MkDraft -> "Draft"

-- | A button marked as pressed or not.
pressing :: Bool -> Event -> [Html.Html Event] -> Html.Html Event
pressing on event = Element.el "button" (Monad.guard on *> ["on"]) [Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false")), Element.on "click" event]

-- | The set chosen, as the left column holds it.
setView :: Screen -> [Html.Html Event]
setView screen = case chosenSet screen of
  Just set -> [Element.el "span" ["seat-deck"] [] [Element.el "span" ["seat-deck-name"] [] [Element.text (setName set)]], Element.el "span" ["seat-note", "muted"] [] [Element.text (Text.take 4 (released set))]]
  Nothing -> [Element.el "span" ["seat-deck"] [] [Element.el "span" ["seat-deck-name"] [] [Element.string "No set yet"]], Element.el "span" ["seat-note", "muted"] [] [Element.string "Choose one to start"]]

-- | The sets to choose from, searched by name.
setsView :: Screen -> [(Text.Text, Html.Html Event)]
setsView screen =
  let row set = pressing (chosen screen == Just (code set)) (MkChoose (code set)) [Element.el "span" ["set-title"] [] [Element.text (setName set)], Element.el "span" ["set-year", "muted"] [] [Element.text (Text.take 4 (released set))]]
      listed = case sets screen of
        Nothing -> Element.el "p" ["empty"] [] [Element.string "Reading the sets\x2026"]
        Just (Left problem) -> Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] [Element.text problem]
        Just (Right among) -> case found screen among of
          [] -> Element.el "p" ["empty"] [] [Element.string "No set matches."]
          some -> Element.el "div" ["set-list"] [] (fmap row some)
   in [ (Text.pack "head", Element.el "div" ["browser-head"] [] [Element.el "h2" [] [] [Element.string "Choose a set"]]),
        ( Text.pack "search",
          Element.el
            "div"
            ["search-row"]
            []
            [ Element.el "label" ["sr-only"] [Element.attr "for" (Text.pack "set-search")] [Element.string "Search sets"],
              Element.el "input" ["search"] [Element.attr "id" (Text.pack "set-search"), Element.attr "type" (Text.pack "search"), Element.attr "placeholder" (Text.pack "Search sets"), Element.attr "autocomplete" (Text.pack "off"), Element.on "input" MkSearch] []
            ]
        ),
        (Text.pack "sets", listed)
      ]

-- | An event in progress or finished: where the player stands and what they
-- may do, the standings, the round under way, those played, and their deck,
-- whose cards `sections` reads from its list.
view :: (Text.Text -> [(String, [(Natural.Natural, Text.Text)])]) -> Screen -> Tournament.Tournament -> [Html.Html Event]
view sections screen event =
  let building = Tournament.building event
      drafting = Tournament.draft event
      -- Every card of a sealed pool is seen first, pack by pack.
      unseen = case Tournament.kind event of
        Tournament.MkSealed _ -> Foldable.all (Text.null . Tournament.list) (Tournament.entrantAt event 0)
        _ -> False
      standings = Tournament.standings event
      place' = maybe "" (ordinal . Tournament.place) (Foldable.find ((== 0) . Tournament.entrant) standings)
      over = Tournament.finished event
      dropOut = Element.button ["quiet", "drop-out"] MkLeave [Element.string "Drop out"]
      (heading, doing) = case Tournament.current event of
        _ | not (Foldable.null (lost screen)) -> ("This event can't go on", [dropOut])
        _
          | Just now <- drafting ->
              ( Text.unpack (Drafting.place now),
                [Element.button ["primary", "start"] MkBuild [Element.string "Continue drafting"], dropOut]
              )
          | building ->
              ( "Build your deck",
                [ Element.button ["primary", "start"] MkBuild [Element.string (if unseen then "See your packs" else "Continue building")],
                  dropOut
                ]
              )
        Just (round', yours) ->
          ( "Round " <> show round' <> " of " <> show Tournament.length',
            [ Element.button ["primary", "start"] MkPlay [Element.string (playLabel (underway screen) round' yours)],
              dropOut
            ]
          )
        Nothing -> ("You finished " <> place', [Element.button ["primary", "start"] MkAnother [Element.string "New event"]])
      played = filter (not . Foldable.any (Series.undecided . Tournament.series) . snd) (zip [1 :: Int ..] (Tournament.rounds event))
      why
        | not (Foldable.null (lost screen)) = [Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] [Element.text (Text.pack "This version of Parun has no card for these of the event's, so it can only be dropped: " <> Text.intercalate (Text.pack ", ") (lost screen) <> Text.singleton '.')]]
        | Maybe.isJust drafting = [Element.el "p" ["muted"] [] [Element.string "The draft waits for your pick, and your picks so far are kept here."]]
        | building = [Element.el "p" ["muted"] [] [Element.string "Your pool is ready. Round 1 is paired once you enter with a deck of 40 or more cards; the pool and the deck so far are kept here until you do."]]
        | otherwise = []
      head' =
        Element.el "section" ["event-head"] [Element.attr "aria-label" (Text.pack "Event")] $
          [ Element.el "span" ["eyebrow"] [] [Element.text (kindOf event)],
            Element.el "h1" [] [] [Element.string heading]
          ]
            <> why
            <> [if leaving screen && not over then droppingOut else Element.el "div" ["choices"] [] doing]
   in if building || Maybe.isJust drafting
        then [head']
        else
          [ head',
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

-- | The cards the event in progress can't go on without.
lost :: Screen -> [Text.Text]
lost = Foldable.concat . missing

-- | What an event is called: the set it opened, as its player's deck is named
-- for it.
kindOf :: Tournament.Tournament -> Text.Text
kindOf event = case Tournament.kind event of
  Tournament.MkConstructed -> Text.pack "Constructed event"
  Tournament.MkSealed set -> maybe (called MkSealed set) Tournament.deck (Tournament.entrantAt event 0)
  Tournament.MkDraft set -> maybe (called MkDraft set) Tournament.deck (Tournament.entrantAt event 0)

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
