{-# LANGUAGE Safe #-}

-- | The screen of a game watched live from no seat: the table as its host
-- lets a spectator see it, the log so far, the clocks, whose decision the
-- game waits on, and the seat at the foot of the table to choose. It asks
-- nothing and knows of no channel: Parun.Browser.Spectator feeds it what the
-- host says.
module Parun.Web.Spectator where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Web.Board as Board
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Question as Web.Question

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
    seen :: Ending.Seen,
    clocks :: Clock.Clocks,
    -- | The seat at the foot of the table: the lowest numbered until one is
    -- chosen, since the board's first changes with the turn.
    footed :: Maybe PlayerId.PlayerId,
    -- | The card read.
    reading :: Maybe Card.Reading
  }

data Event
  = -- | Puts this seat at the foot of the table.
    MkFoot PlayerId.PlayerId
  | -- | Something tapped on the table, its sheet or the menu.
    MkTable Web.Question.Event
  deriving (Eq, Show)

-- | A game about to be watched, having `seen'` this much of it.
new :: Naming.Naming -> Ending.Seen -> Spectator
new called seen' = MkSpectator called Nothing 0 Nothing seen' Clock.none Nothing Nothing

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

-- | This change of who plays a seat logged.
noted :: Change.Change -> Spectator -> Spectator
noted change state = state {seen = Ending.note change Nothing (seen state)}

-- | The table with the seat chosen at its foot (Board.turned).
table :: Spectator -> Maybe PlayerView.PlayerView
table state = fmap (maybe id Board.turned (footed state)) (board state)

-- | The state after an event, `readingOf` giving the text of a card the
-- table shows, `pinned` if tapped rather than previewed.
update :: (PlayerView.PlayerView -> ObjectId.ObjectId -> Bool -> Maybe Card.Reading) -> Event -> Spectator -> Spectator
update readingOf event state =
  let open object pinned = state {reading = Foldable.asum [board state >>= \shown -> readingOf shown object pinned, reading state]}
      pinnedOpen = maybe False Card.pinned (reading state)
   in case event of
        MkFoot seat -> state {footed = Just seat}
        MkTable (Web.Question.MkRead object) -> open object True
        MkTable (Web.Question.MkPeek object) | not pinnedOpen -> open object False
        MkTable Web.Question.MkUnpeek | not pinnedOpen -> state {reading = Nothing}
        MkTable (Web.Question.MkSwitch v) -> state {reading = fmap (\r -> r {Card.choice = Just v}) (reading state)}
        MkTable Web.Question.MkClose -> state {reading = Nothing}
        _ -> state

-- | The card read as the table now shows it, in the view picked, or none
-- once the table no longer shows it.
reread :: (PlayerView.PlayerView -> ObjectId.ObjectId -> Bool -> Maybe Card.Reading) -> Spectator -> Spectator
reread readingOf state =
  state
    { reading = do
        r <- reading state
        shown <- board state
        again <- readingOf shown (Card.object r) (Card.pinned r)
        pure again {Card.choice = Card.choice r}
    }

-- | The page: the turn bar, whose menu leaves for the home screen and never
-- concedes; the table and the foot seat's hand, opening sheets only, each
-- spell's text as `texts` holds it (Card.written); and beside them what the
-- game waits on, the seat to put at the foot, the card read and the log.
view :: Map.Map ObjectId.ObjectId [Text.Text] -> [Clock.Face] -> Spectator -> Html.Html Event
view texts faces state =
  let naming = names state
      shown = table state
      marks = Web.Question.readOnly MkTable
      linked = case (shown, reading state) of
        (Just b, Just r) -> Board.linking b (Card.object r) marks
        _ -> marks
      sheet r = do
        b <- shown
        o <- Wording.recalled b (Card.object r)
        pure (Card.sheet naming texts b o r [] (MkTable . Web.Question.MkSwitch) (MkTable Web.Question.MkClose))
      seats = List.sort (foldMap (fmap SeatView.player . PlayerView.seats) shown)
      status = maybe "The game is starting\x2026" (Web.Question.waitingOn naming . List.singleton) (deciding state)
   in Element.el "main" ["game", "spectating"] [] $
        foldMap (\b -> [Board.turnBar naming [] (Web.Question.subgameChip (depth state) <> Clock.view naming Nothing False faces <> fmap (fmap MkTable) (Web.Question.barControls Nothing)) b]) shown
          <> [Element.el "div" ["play-area"] [] (foldMap (\b -> [Board.view naming linked texts b]) shown)]
          <> foldMap (Board.hand naming linked) shown
          <> Web.Question.side
            (Text.pack "Watching")
            ( foldMap (pure . Web.Question.eyebrow naming) shown
                <> [Element.el "p" ["waiting"] [] [Icon.loading ["small"], Element.string status]]
                <> ( Monad.guard (Foldable.length seats > 1)
                       *> [ Element.el "p" ["subhead"] [] [Element.string "Seat at the foot of the table"],
                            Board.seatPicker "Seat at the foot of the table" MkFoot (shown >>= Board.foot) (fmap (\pid -> (pid, Wording.player naming pid)) seats)
                          ]
                   )
            )
            (reading state)
            sheet
            (fmap (fmap MkTable) (Web.Question.logView naming shown Nothing Web.Question.blank {Web.Question.logged = Ending.loggedFor Nothing (seen state)}))
