{-# LANGUAGE Safe #-}

-- | The screen a link from a host opens (#9185): the guest picks a name
-- (Parun.Web.Name) and their own deck in the browser the lobby shares
-- (Parun.Web.DeckBrowser), sends back the reply code it makes, and once
-- connected sees the whole match-up and the game's options and says when
-- they are ready. A link to a game under way, or to one whose decks are fixed
-- (Route.MkSeated), skips the deck; a spectator's (Route.MkSpectating) skips
-- being ready too.
module Parun.Web.Join where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Extra.Int as Int
import qualified Parun.Play.Series as Series
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Route as Route

data Join = MkJoin
  { -- | The decks, what is read of them, and what they are filtered by, as
    -- the lobby's are (Parun.Web.Lobby.browser).
    browser :: DeckBrowser.DeckBrowser,
    -- | The deck chosen.
    picked :: Maybe Text.Text,
    -- | The code to send the host, once made.
    reply :: Maybe Text.Text,
    -- | Whether the host's page is connected.
    connected :: Bool,
    -- | The match-up as the host last sent it.
    places :: [Link.Place],
    -- | The game's options as the host last sent them (Lobby.told), each a
    -- label and its value; none for a game under way.
    options :: [(Text.Text, Text.Text)],
    -- | Why the connection failed or ended.
    problem :: Maybe Text.Text,
    -- | Whether the game joined has started, as the host's link says.
    stage :: Route.Stage,
    -- | Your name, which the host is told only if it is on the list
    -- (Link.MkHello).
    yourName :: Maybe Name.Name,
    -- | The match the game is one of, if any, as the host last told it.
    series :: Maybe Series.Series
  }
  deriving (Eq, Show)

data Event
  = -- | Makes this deck yours.
    MkPick Text.Text
  | -- | Something done in the deck browser.
    MkBrowse DeckBrowser.Event
  | -- | Makes the reply code; the shell does it.
    MkMakeReply
  | -- | Toggles whether you are ready; the shell tells the host.
    MkReady
  | -- | Names you as the value typed or picked gives it
    -- (Parun.Web.Name.chosen), or unnames you; the shell tells the host.
    MkName
  deriving (Eq, Show)

-- | A join screen for a game at this stage, its decks still to read, you
-- unnamed.
new :: Route.Stage -> Join
new stage' = MkJoin DeckBrowser.new Nothing Nothing False [] [] Nothing stage' Nothing Nothing

-- | Whether the guest brings no deck: the game is under way, its decks are
-- fixed, or the guest watches ('watches').
decksSet :: Join -> Bool
decksSet screen = stage screen /= Route.MkGathering

-- | Whether the page joins to watch, in no seat.
watches :: Join -> Bool
watches screen = stage screen == Route.MkSpectating

-- | Whether the reply code may be made: once a deck is chosen, or at once
-- where the guest brings none ('decksSet').
canReply :: Join -> Bool
canReply screen = decksSet screen || Maybe.isJust (picked screen)

-- | The screen after an event, the value typed being `typed`.
update :: Event -> Text.Text -> Join -> Join
update event typed screen = case event of
  MkPick name | Foldable.elem name (DeckBrowser.decks (browser screen)) -> screen {picked = Just name}
  MkBrowse browsing -> screen {browser = DeckBrowser.update browsing typed (browser screen)}
  MkName -> screen {yourName = Name.chosen typed}
  _ -> screen

-- | The decks a guest may play: every one to play (Lobby.playable).
offered :: Join -> Seq.Seq Text.Text
offered = Seq.filter Lobby.playable . DeckBrowser.decks . browser

-- | Your deck as the host holds it: the one chosen here, by its name, else
-- one the host last said you have chosen, as after a Rematch of a game
-- rejoined, which the host never names.
yourDeck :: Join -> Maybe Text.Text
yourDeck screen = case picked screen of
  Just name -> Just (DeckBrowser.label (DeckBrowser.titles (browser screen)) name)
  Nothing -> Text.pack "The deck you played" <$ Foldable.find (\p -> Link.yours p && Link.deck p /= Link.MkChoosing) (places screen)

-- | Each place's deck as this screen names it, in seat order: yours by its
-- name here ('yourDeck'), every other by its seat as 'seatNames' names it
-- (Link.deckLabel), since the host sends no deck's name.
labels :: Join -> [Text.Text]
labels screen =
  let called = Name.naming (seatNames screen)
   in do
        (n, p) <- zip [0 :: Int ..] (places screen)
        let pid = PlayerId.MkPlayerId (Int.toNaturalSaturating n)
        pure (if Link.yours p then Maybe.fromMaybe (Link.deckLabel called pid Link.MkChoosing) (yourDeck screen) else Link.deckLabel called pid (Link.deck p))

-- | Each place's name, in seat order: yours as this screen gives it
-- ('yourName'), and where it gives none, as every other's, as the host tells it
-- (Link.who).
seatNames :: Join -> [Maybe Name.Name]
seatNames screen = fmap (\p -> Foldable.asum [Monad.guard (Link.yours p) *> yourName screen, Link.who p >>= Name.listed]) (places screen)

-- | The screen a Rematch returns to, still connected: the match-up just
-- played, nobody ready, until the host tells it afresh, in the lobby; a
-- spectator still one.
rematched :: Join -> Join
rematched screen = screen {connected = True, problem = Nothing, places = fmap (\p -> p {Link.ready = False <$ Link.ready p}) (places screen), stage = if watches screen then Route.MkSpectating else Route.MkGathering}

-- | Whether the host last said you are ready.
isReady :: Join -> Bool
isReady screen = Maybe.fromMaybe False (Foldable.find Link.yours (places screen) >>= Link.ready)

-- | Whether the host should be told your name again: you are in the host's
-- lobby, of a new game or one played on, and your seat there carries another
-- name than the one you would send, as after a Rematch or a game played on
-- again, whose lobby the host builds anew.
retell :: Join -> Bool
retell screen = Foldable.elem (stage screen) [Route.MkGathering, Route.MkSeated] && Foldable.any (\p -> Link.yours p && Link.who p /= (yourName screen >>= Name.onWire)) (places screen)

view :: Join -> Html.Html Event
view screen =
  let browsing = browser screen
      prompt stage' = case stage' of
        Route.MkGathering -> "Choose your deck and make the code to send back to the host."
        Route.MkSeated -> "This game plays on from a replay's position, each seat's deck set: make the code to send back to the host."
        Route.MkSpectating -> "You'll watch this game, seeing as much of it as the host chooses, which this page says once you connect: make the code to send back to the host."
        Route.MkUnderWay -> "This game is under way: make the code to send back to the host, and you play from where it stands, with the deck your seat has."
      picker
        | decksSet screen = []
        | otherwise =
            [ ( Text.pack "picker",
                Element.el
                  "section"
                  ["browser"]
                  [Element.attr "aria-label" (Text.pack "Decks")]
                  [ Element.el "h2" [] [] [Element.string (maybe "Choose your deck" (\name -> "Your deck: " <> Text.unpack name) (yourDeck screen))],
                    fmap MkBrowse (DeckBrowser.shelvesView browsing),
                    DeckBrowser.filtersView MkBrowse [] browsing,
                    DeckBrowser.resultsView MkBrowse MkPick ((== picked screen) . Just) [Element.el "p" ["empty"] [] [Element.string "No saved decks in this browser."]] (offered screen) browsing
                  ]
              ),
              ( Text.pack "detail",
                Element.el "aside" ["detail"] [Element.attr "aria-label" (Text.pack "Deck chosen")] $
                  Element.el "span" ["eyebrow"] [] [Element.string "Your deck"]
                    : maybe [Element.el "p" ["muted"] [] [Element.string "Pick one of the decks to see it here."]] (\name -> DeckBrowser.detailHead browsing name <> DeckBrowser.detailBody browsing name) (picked screen)
              )
            ]
   in let place (p, (label, deck)) =
            Element.el
              "li"
              ["place"]
              []
              ( [Element.el "span" ["slot-title"] [] [Element.text label]]
                  <> ( do
                         Monad.guard (Link.bot p)
                         [Element.el "span" ["chip", "bot"] [] [Element.string "Bot"]]
                     )
                  <> [Element.el "span" ["slot-deck"] [] [Element.text deck]]
                  <> fmap (\on -> Element.el "span" ["slot-ready"] [] [Element.string (if on then "Ready" else "Not ready")]) (Maybe.maybeToList (Link.ready p))
              )
          option (label, value) = Element.el "li" ["place"] [] [Element.el "span" ["slot-title"] [] [Element.text label], Element.el "span" ["slot-deck"] [] [Element.text value]]
          optionsList = Monad.guard (not (Foldable.null (options screen))) *> [Element.el "ul" ["places", "told-options"] [Element.attr "aria-label" (Text.pack "Game options")] (fmap option (options screen))]
          readyButton =
            Element.el
              "button"
              (["primary", "start", "ready"] <> (Monad.guard (isReady screen) *> ["is-ready"]))
              ([Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if isReady screen then "true" else "false")), Element.on "click" MkReady] <> (Monad.guard (not (connected screen) || Maybe.isNothing (yourDeck screen) || Foldable.null (places screen)) *> [Element.attr "disabled" Text.empty]))
              [Element.string (if isReady screen then "Ready \x2713 \x00b7 waiting for every player" else "Ready")]
       in Element.keyed
            "main"
            ["lobby", "join"]
            []
            $ [ (Text.pack "top", Element.el "div" ["lobby-top"] [] [Element.el "h1" [] [] [Element.string (if watches screen then "Watch a game" else "Join a game")]]),
                ( Text.pack "name",
                  Element.el
                    "section"
                    ["join-name"]
                    [Element.attr "aria-label" (Text.pack "Your name")]
                    [ Lobby.seatNameField "join-name" MkName (yourName screen),
                      Element.el "p" ["muted"] [] [Element.string ((if watches screen then "The host sees" else "Other players see") <> " a name you pick from the menu; one you type shows only here.")]
                    ]
                ),
                ( Text.pack "status",
                  Element.el "section" ["join-status"] [Element.attr "aria-label" (Text.pack "Connection")] $
                    if connected screen
                      then [Element.el "p" [] [] [Element.string "Connected to the host."], Element.el "ul" ["places"] [] (fmap place (zip (places screen) (zip (Link.placeLabels (places screen)) (labels screen))))] <> optionsList <> (case stage screen of Route.MkSpectating -> [Element.el "p" ["muted"] [] [Element.string "The game starts once the players are ready."]]; Route.MkUnderWay -> [Element.el "p" ["muted"] [] [Element.string "You play from your seat's next question."]]; _ -> [readyButton])
                      else case reply screen of
                        Nothing ->
                          [ Element.el "p" [] [] [Element.string (prompt (stage screen))],
                            Element.el
                              "button"
                              ["primary", "make-reply"]
                              ([Element.attr "type" (Text.pack "button"), Element.on "click" MkMakeReply] <> (Monad.guard (not (canReply screen)) *> [Element.attr "disabled" Text.empty]))
                              [Element.string "Make my reply code"]
                          ]
                        Just code ->
                          [ Element.el "label" [] [Element.attr "for" (Text.pack "join-reply")] [Element.string "Send this code back to the host, who pastes it in:"],
                            Element.copyable "join-reply" code,
                            Element.el "p" [] [] [Element.string "Waiting for the host to connect\x2026"]
                          ]
                )
              ]
              <> fmap (\p -> (Text.pack "problem", Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] [Element.text p])) (Maybe.maybeToList (problem screen))
              <> picker
