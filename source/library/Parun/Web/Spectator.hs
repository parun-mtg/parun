{-# LANGUAGE Safe #-}

-- | The screen of a game watched live from no seat: the table as its host
-- lets a spectator see it, the log so far, the clocks, whose decision the
-- game waits on, and the seat at the foot of the table to choose. It asks
-- nothing and knows of no channel: Parun.Browser.Spectator feeds it what the
-- host says.
module Parun.Web.Spectator where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Request as Request
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Board as Board
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Level as Level
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Seat as Seat

data Spectator = MkSpectator
  { -- | What the page calls each seat (Web.Name.naming).
    names :: Naming.Naming,
    -- | The table as the host last sent it; Nothing before it first does.
    board :: Maybe PlayerView.PlayerView,
    -- | CR 730.1a: how many games the board's game is nested inside.
    depth :: Natural.Natural,
    -- | The seat whose decision the game waits on.
    deciding :: Maybe PlayerId.PlayerId,
    -- | What it has watched happen, the log its ending keeps.
    seen :: !Ending.Seen,
    clocks :: !Clock.Clocks,
    -- | The seat at the foot of the table: the lowest numbered until one is
    -- chosen, since the board's first changes with the turn.
    footed :: Maybe PlayerId.PlayerId,
    -- | The card read.
    reading :: Maybe Reading,
    -- | What the host shows this page (Level.levels), as the host says.
    level :: Viewpoint.Viewpoint,
    -- | Whether this is the host's own page, watching its game from no seat
    -- (#13303), which chooses what it is shown.
    hosting :: Bool,
    -- | The seat the host offers this page, if any, and whether it said yes.
    offered :: Maybe (PlayerId.PlayerId, Bool),
    -- | The match the game is one of, if this is the host's page and it is
    -- (Web.Question.series).
    series :: Maybe Series.Series
  }

-- | A card read: one of a library, by its name alone, or an object.
type Reading = Card.Reading (Either CardName.CardName ObjectId.ObjectId)

data Event
  = -- | Puts this seat at the foot of the table.
    MkFoot PlayerId.PlayerId
  | -- | Reads the card of this name, listed in a library.
    MkNamed CardName.CardName
  | -- | Shows the host's own page this level.
    MkLevel Viewpoint.Viewpoint
  | -- | Takes the seat offered, or not: Parun.Browser.Spectator tells the
    -- host.
    MkAnswers Bool
  | -- | Something tapped on the table, its sheet or the menu.
    MkTable Web.Question.Event
  deriving (Eq, Show)

-- | A game about to be watched, shown at `level'`, having `seen'` this much
-- of it, by the host itself where `hosts`.
new :: Naming.Naming -> Viewpoint.Viewpoint -> Bool -> Ending.Seen -> Spectator
new called level' hosts seen' = MkSpectator called Nothing 0 Nothing seen' Clock.none Nothing Nothing level' hosts Nothing Nothing

-- | The host's own page once a bot plays this seat, its until then: watching
-- at everything, the table still from there, its log going on.
unseated :: PlayerId.PlayerId -> Seat.Seat -> Spectator
unseated seat state =
  let read' = Seat.sighted (maybe id Seat.witness (Seat.current state >>= Request.view) state)
   in (new (Seat.names state) Viewpoint.Everything True (Ending.moved (Just seat) Nothing read')) {footed = Just seat, series = Seat.series state}

-- | The text of a card the table shows, `pinned` if tapped rather than
-- previewed (Seat.readingIn), or of one a library or a supplementary deck
-- lists; Nothing where the table shows neither.
readingOf :: Printed.Texts -> (CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Type.Card)) -> PlayerView.PlayerView -> Either CardName.CardName ObjectId.ObjectId -> Bool -> Maybe Reading
readingOf texts lookUp shown card pinned = case card of
  Right object -> (\r -> r {Card.object = card}) <$> Seat.readingIn texts lookUp shown object pinned
  Left name ->
    let listed s = Foldable.elem name (SeatView.libraryNames s <> Foldable.concat (SeatView.sideDeckNames s))
     in Card.MkReading card (either (Card.unprinted . pure . Text.pack . Exception.displayException) id (Card.namedSides lookUp name)) pinned Nothing <$ Monad.guard (Foldable.any listed (PlayerView.seats shown))

-- | The game come to `seat`'s decision, the table as the host shows it then,
-- at this depth, with these clocks, its new entries logged.
moved :: PlayerId.PlayerId -> PlayerView.PlayerView -> Natural.Natural -> Clock.Clocks -> Spectator -> Spectator
moved seat shown depth' clocks' state =
  state
    { board = Just shown,
      depth = depth',
      deciding = Just seat,
      seen = Ending.see (names state) shown (seen state),
      clocks = clocks',
      footed = Foldable.asum [footed state, Maybe.listToMaybe (List.sort (fmap SeatView.player (PlayerView.seats shown)))]
    }

-- | Shown `level'` from now on, having seen this.
shownFrom :: Viewpoint.Viewpoint -> Ending.Seen -> Spectator -> Spectator
shownFrom level' seen' state = state {level = level', seen = seen'}

-- | Offered this seat from now on, or none.
offering :: Maybe PlayerId.PlayerId -> Spectator -> Spectator
offering seat state = state {offered = fmap (\s -> (s, False)) seat}

-- | The seat this answers the offer of, one not answered yet.
answering :: Spectator -> Maybe PlayerId.PlayerId
answering state = fst <$> Monad.mfilter (not . snd) (offered state)

-- | This change of who plays a seat logged, the seats called as until then.
noted :: Change.Change -> Spectator -> Spectator
noted change state = state {seen = Ending.note (names state) change Nothing (seen state)}

-- | The table with the seat chosen at its foot (Board.turned).
table :: Spectator -> Maybe PlayerView.PlayerView
table state = fmap (maybe id Board.turned (footed state)) (board state)

-- | The state after an event, `read'` giving a card's text ('readingOf').
update :: (PlayerView.PlayerView -> Either CardName.CardName ObjectId.ObjectId -> Bool -> Maybe Reading) -> Event -> Spectator -> Spectator
update read' event state =
  let open card pinned = state {reading = Foldable.asum [board state >>= \shown -> read' shown card pinned, reading state]}
      pinnedOpen = maybe False Card.pinned (reading state)
   in case event of
        MkFoot seat -> state {footed = Just seat}
        MkLevel level'
          | hosting state -> state {level = level'}
          | otherwise -> state
        MkAnswers yes -> state {offered = Monad.guard yes *> fmap (True <$) (offered state)}
        MkNamed card -> open (Left card) True
        MkTable (Web.Question.MkRead object) -> open (Right object) True
        MkTable (Web.Question.MkPeek object) | not pinnedOpen -> open (Right object) False
        MkTable Web.Question.MkUnpeek | not pinnedOpen -> state {reading = Nothing}
        MkTable (Web.Question.MkSwitch v) -> state {reading = fmap (\r -> r {Card.choice = Just v}) (reading state)}
        MkTable Web.Question.MkClose -> state {reading = Nothing}
        _ -> state

-- | The card read as the table now shows it, in the view picked, or none
-- once the table no longer shows it.
reread :: (PlayerView.PlayerView -> Either CardName.CardName ObjectId.ObjectId -> Bool -> Maybe Reading) -> Spectator -> Spectator
reread read' state =
  state
    { reading = do
        r <- reading state
        shown <- board state
        again <- read' shown (Card.object r) (Card.pinned r)
        pure again {Card.choice = Card.choice r}
    }

-- | The seat the host offers, and the way to take it or not; once taken, what
-- it waits on.
offerView :: Naming.Naming -> (PlayerId.PlayerId, Bool) -> Html.Html Event
offerView naming (seat, yes) =
  let theirs = Element.el "strong" [] [] [Element.text (Wording.player naming seat <> Text.pack "'s seat")]
   in Element.el "div" ["seat-offer"] [Element.attr "role" (Text.pack "alert")] $
        if yes
          then [Element.el "p" [] [] [Element.string "You take ", theirs, Element.string " as soon as its bot has decided what it was asked."]]
          else
            [ Element.el "p" [] [] [Element.string "The host offers you ", theirs, Element.string ". A bot plays it until you take it."],
              Element.el "div" ["choices"] [] [Element.button ["primary", "take-seat"] (MkAnswers True) [Element.string "Take it"], Element.button ["refuse-seat"] (MkAnswers False) [Element.string "No thanks"]]
            ]

-- | The page: the turn bar, whose menu leaves for the home screen and never
-- concedes; the table and the foot seat's hand, opening sheets only, each
-- spell's text as `texts` holds it (Card.written); and beside them what the
-- game waits on, the seat the host offers it, what the host shows this page, which the host's own chooses,
-- the seat to put at the foot,
-- the card read and the log.
view :: Map.Map ObjectId.ObjectId [Text.Text] -> [Clock.Face] -> Spectator -> Html.Html Event
view texts faces state =
  let naming = names state
      shown = table state
      marks = (Web.Question.readOnly MkTable) {Board.named = Just . MkNamed}
      linked = case (shown, reading state >>= either (const Nothing) Just . Card.object) of
        (Just b, Just object) -> Board.linking b object marks
        _ -> marks
      sheet r = do
        b <- shown
        o <- either (const (Just Nothing)) (fmap Just . Wording.recalled b) (Card.object r)
        pure (Card.sheet naming texts b o r [] (MkTable . Web.Question.MkSwitch) (MkTable Web.Question.MkClose))
      seats = List.sort (foldMap (fmap SeatView.player . PlayerView.seats) shown)
      status = maybe "The game is starting\x2026" (Web.Question.waitingOn naming . List.singleton) (deciding state)
      logged = Web.Question.blank {Web.Question.logged = Ending.loggedFor Nothing (seen state)}
   in Element.el "main" (["game", "spectating"] <> (Monad.guard (hosting state) *> ["hosting"])) [] $
        foldMap (\b -> [Board.turnBar naming (fmap (fmap MkTable) (Web.Question.logPanel naming shown Nothing logged)) (Web.Question.seriesChip naming Nothing (series state) <> Web.Question.subgameChip (depth state) <> Clock.view naming Nothing False faces <> fmap (fmap MkTable) (Web.Question.barControls (hosting state) Nothing)) b]) shown
          <> [Element.el "div" ["play-area"] [] (foldMap (\b -> [Board.view naming linked texts b]) shown)]
          <> foldMap (Board.hand naming linked) shown
          <> Web.Question.side
            (Text.pack "Watching")
            ( foldMap (pure . offerView naming) (offered state)
                <> foldMap (pure . Web.Question.eyebrow naming) shown
                <> [Element.el "p" ["waiting"] [] [Icon.loading ["small"], Element.string status]]
                <> ( if hosting state
                       then
                         [ Element.el "p" ["subhead"] [] [Element.string "You see"],
                           Element.el
                             "div"
                             ["segmented", "seats"]
                             [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "What you see")]
                             ( do
                                 (level', (_, label)) <- Level.levels
                                 let on = level' == level state
                                 pure (Element.el "button" (Monad.guard on *> ["on"]) [Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false")), Element.on "click" (MkLevel level')] [Element.string label])
                             ),
                           Element.el "p" ["level-seen", "muted"] [] [Element.text (Level.note (level state)), Element.string " Every player is told."]
                         ]
                       else [Element.el "p" ["level-seen"] [] [Element.string "You see: ", Element.el "strong" [] [] [Element.text (Level.name (level state))], Element.string ". ", Element.el "span" ["muted"] [] [Element.text (Level.note (level state))]]]
                   )
                <> ( Monad.guard (Foldable.length seats > 1)
                       *> [ Element.el "p" ["subhead"] [] [Element.string "Seat at the foot of the table"],
                            Board.seatPicker "Seat at the foot of the table" MkFoot (shown >>= Board.foot) (fmap (\pid -> (pid, Wording.player naming pid)) seats)
                          ]
                   )
            )
            (reading state)
            sheet
            (fmap (fmap MkTable) (Web.Question.logNews naming Nothing logged))
