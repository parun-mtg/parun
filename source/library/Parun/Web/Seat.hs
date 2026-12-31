{-# LANGUAGE Safe #-}

-- | What a game's page keeps between request lines (Parun.Browser.Hotseat):
-- the seat its screen faces, what each seat has seen and been asked, and
-- the clocks.
module Parun.Web.Seat where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Int as Int
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Web.Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Side as Side
import qualified Parun.Web.Stops as Stops
import qualified Parun.Web.Yields as Yields

-- | What the page keeps between request lines: the seat the screen last
-- showed, the seats one person plays, whether another plays here, the
-- seats that chose auto for the payment under way, what each seat has seen
-- happen, when it last answered, and the clocks. What each request changes is
-- strict: put off, a field no screen reads would hold every request so far.
data Seat = MkSeat
  { facing :: Maybe PlayerId.PlayerId,
    -- | The seats the person at the screen plays, never handed the screen
    -- between them (Web.Question.handsOver).
    yours :: Set.Set PlayerId.PlayerId,
    -- | Whether another person plays at this screen, handed it before each
    -- of their questions (Link.MkHandedOver).
    handed :: Bool,
    -- | The seats that chose auto for the payment under way, each with the
    -- source question auto last answered for it, whose source's mana auto
    -- then chooses (Web.Question.paying).
    paying :: !(Map.Map PlayerId.PlayerId Request.Request),
    -- | How much the page answers for every seat it plays (Parun.Web.Stops).
    level :: Stops.Stops,
    -- | How far each seat asked to pass (Web.Question.MkSkip).
    skipping :: !(Map.Map PlayerId.PlayerId Web.Question.Until),
    -- | The seats that conceded (Web.Question.MkConcede).
    conceding :: !(Set.Set PlayerId.PlayerId),
    -- | The view last drawn while watching, less whose priority it was.
    watched :: Maybe PlayerView.PlayerView,
    -- | What its seats have seen: the seat the page plays's log is the one
    -- the end shows.
    sighted :: !Ending.Seen,
    -- | How many entries each seat had logged when it last answered itself.
    decided :: !(Map.Map PlayerId.PlayerId Int),
    -- | The request each seat the page plays was last asked.
    latest :: !(Map.Map PlayerId.PlayerId Request.Request),
    -- | The game as each seat the page plays sees it at a decision another
    -- seat makes since, and its depth (stand).
    standing :: !(Map.Map PlayerId.PlayerId (PlayerView.PlayerView, Natural.Natural)),
    -- | Every timed seat's clock (Web.Clock): a guest's page keeps what the
    -- host last sent it (Web.Clock.heard).
    clocks :: !Web.Clock.Clocks,
    -- | The screen last drawn, asking or watching, with the request it
    -- asked while unanswered, which the next carries
    -- (Web.Question.replaced); none since a hand-off.
    onScreen :: Maybe (Maybe Request.Request, Web.Question.Screen),
    -- | What the page calls each seat (Web.Name.naming).
    names :: Naming.Naming,
    -- | Whether this page hosts the game (Web.Question.hosts).
    hosting :: Bool,
    -- | The puzzle's goal in words (Web.Question.goal).
    goal :: Text.Text,
    -- | The match the game is one of, if any (Web.Question.series).
    series :: Maybe Series.Series,
    -- | What each seat always passes for, this game alone
    -- (Web.Question.MkYielding).
    yielding :: !(Map.Map PlayerId.PlayerId Yields.Yields)
  }

-- | The page's state before its first request line, facing the seat, if any,
-- it plays and playing only that one, no one else at the screen, no seat
-- timed, at that auto-pass level, the seat having read what was `seen` already: a
-- rejoining guest's game before its page reloaded (Link.MkStart), hosted
-- elsewhere, calling
-- the seats as `called` names them.
newSeat :: Naming.Naming -> Maybe PlayerId.PlayerId -> Ending.Seen -> Stops.Stops -> Seat
newSeat called seat seen initial = MkSeat seat (foldMap Set.singleton seat) False Map.empty initial Map.empty Set.empty Nothing seen (foldMap (\one -> Map.singleton one (Seq.length (Ending.loggedFor seat seen))) seat) Map.empty Map.empty Web.Clock.none Nothing called False Text.empty Nothing Map.empty

-- | The entries a seat has read so far, oldest first.
loggedFor :: PlayerId.PlayerId -> Seat -> Seq.Seq Log.Entry
loggedFor seat = Ending.loggedFor (Just seat) . sighted

-- | How many entries a seat has logged since it last answered itself.
freshOf :: PlayerId.PlayerId -> Seat -> Natural.Natural
freshOf seat state = Int.toNaturalSaturating (Seq.length (loggedFor seat state) - Map.findWithDefault 0 seat (decided state))

-- | The page's state with the entries of the view its seat has not read yet
-- logged for that seat.
witness :: PlayerView.PlayerView -> Seat -> Seat
witness view state = state {sighted = Ending.see (names state) view (sighted state)}

-- | The page's state with this change logged for `seat`, the seats called as
-- until then; a shortcut's line after all the seat has yet to read of the
-- game it was proposed in.
note :: Change.Change -> PlayerId.PlayerId -> Seat -> Seat
note change seat state =
  let upTo = case change of
        Change.MkRepeated {} -> foldMap (pure . fst) (Map.lookup seat (standing state))
        _ -> []
      caught = Foldable.foldr witness state upTo
   in caught {sighted = Ending.note (names state) change (Just seat) (sighted caught)}

-- | The page's state with the request kept as the last its seat was asked,
-- newer than the board it saw stand before.
keepAsked :: Request.Request -> Seat -> Seat
keepAsked request state =
  let seat = Question.seat (Request.question request)
   in state {latest = Map.insert seat request (latest state), standing = Map.delete seat (standing state)}

-- | The page's state with the game as `seat` sees it at a decision another
-- seat makes, at this depth (Request.depth), read at once where the seat's log
-- sums up what led there (Ending.summed).
stand :: PlayerId.PlayerId -> PlayerView.PlayerView -> Natural.Natural -> Seat -> Seat
stand seat shown depth state =
  let now = if Set.member (Just seat) (Ending.summed (sighted state)) then witness shown state else state
   in now {standing = Map.insert seat (shown, depth) (standing now)}

-- | The page's state once a bot plays this seat, which its player had here
-- until then: nothing the seat had set for itself answers for it any more.
left :: PlayerId.PlayerId -> Seat -> Seat
left seat state =
  state
    { facing = Monad.mfilter (/= seat) (facing state),
      yours = Set.delete seat (yours state),
      paying = Map.delete seat (paying state),
      skipping = Map.delete seat (skipping state),
      yielding = Map.delete seat (yielding state),
      conceding = Set.delete seat (conceding state),
      watched = Nothing,
      latest = Map.delete seat (latest state),
      standing = Map.delete seat (standing state),
      onScreen = Nothing
    }

-- | What a seat always passes for.
yieldsOf :: PlayerId.PlayerId -> Seat -> Yields.Yields
yieldsOf seat = Map.findWithDefault Map.empty seat . yielding

-- | The page's state with these what a seat always passes for.
yields :: PlayerId.PlayerId -> Yields.Yields -> Seat -> Seat
yields seat kept state = state {yielding = Map.insert seat kept (yielding state)}

-- | A reply the seat asked is never asked for: at its level
-- (Web.Question.automatic), or for what it always passes for
-- (Web.Question.yielded).
automatic :: Request.Request -> Seat -> Maybe R.Reply
automatic request state =
  Monad.mplus (Web.Question.automatic (level state) request) (Web.Question.yielded (yieldsOf (Question.seat (Request.question request)) state) request)

-- | What the seat the screen faces is shown while another seat decides: the
-- game as it stands where it moved on since the seat was last asked, asking
-- nothing, else that request.
current :: Seat -> Maybe Request.Request
current state = do
  seat <- facing state
  case Map.lookup seat (standing state) of
    Just (shown, depth) -> Just (Request.MkRequest (Just shown) (Question.MkQuestion seat Text.empty R.Null Nothing Nothing) Nothing depth)
    Nothing -> Map.lookup seat (latest state)

-- | Whether the screen names the seat it shows (Web.Question.seatNamed): the
-- person at it plays that seat and another, or it is handed between people.
seatNamed :: PlayerId.PlayerId -> Seat -> Bool
seatNamed seat state = handed state || (Set.size (yours state) > 1 && Set.member seat (yours state))

-- | Card `object`'s text as the request's board shows it ('readingIn').
readingOf :: Printed.Texts -> Catalog.Catalog InvalidCorpus.InvalidCorpus -> Request.Request -> ObjectId.ObjectId -> Bool -> Maybe (Web.Card.Reading ObjectId.ObjectId)
readingOf texts catalog request object pinned = Request.view request >>= \shown -> readingIn texts catalog shown object pinned

-- | Card `object`'s text as this board shows it, `pinned` if tapped rather
-- than previewed, its printed text among `texts`.
readingIn :: Printed.Texts -> Catalog.Catalog InvalidCorpus.InvalidCorpus -> PlayerView.PlayerView -> ObjectId.ObjectId -> Bool -> Maybe (Web.Card.Reading ObjectId.ObjectId)
readingIn texts catalog shown object pinned = do
  o <- Wording.recalled shown object
  pure (Web.Card.MkReading object (either (Web.Card.unprinted . pure . Text.pack . Exception.displayException) id (Web.Card.sidesOf texts catalog o)) pinned Nothing)

-- | The card the screen last drawn read, as `request`'s board shows it,
-- while that board still shows it (Web.Question.replaced), in the view its
-- reader picked.
readOn :: Printed.Texts -> Catalog.Catalog InvalidCorpus.InvalidCorpus -> Request.Request -> Seat -> Maybe (Web.Card.Reading ObjectId.ObjectId)
readOn texts catalog request state = do
  (old, screen) <- onScreen state
  r <- Web.Question.reading (Web.Question.replaced old request screen)
  fmap (\again -> again {Web.Card.choice = Web.Card.choice r}) (readingOf texts catalog request (Web.Card.object r) (Web.Card.pinned r))

-- | The page's state with the screen last drawn reading `r` instead, or
-- with only that drawn where none was.
reread :: Maybe (Web.Card.Reading ObjectId.ObjectId) -> Seat -> Seat
reread r state = state {onScreen = Just (fmap (\screen -> screen {Web.Question.reading = r}) (Maybe.fromMaybe (Nothing, Web.Question.blank) (onScreen state)))}

-- | The page's state with the card the screen last drawn reads shown in this
-- view.
switched :: Side.View -> Seat -> Seat
switched v state = reread (fmap (\r -> r {Web.Card.choice = Just v}) (onScreen state >>= Web.Question.reading . snd)) state

-- | The screen a seat watches the board `shown` with: its log, the level
-- it plays at, what it always passes for, and these clocks.
watchedScreen :: (CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)) -> PlayerId.PlayerId -> Seat -> [Web.Clock.Face] -> PlayerView.PlayerView -> Web.Question.Screen
watchedScreen lookUp seat state shownClocks shown = Web.Question.blank {Web.Question.logged = loggedFor seat state, Web.Question.fresh = freshOf seat state, Web.Question.level = level state, Web.Question.written = Web.Card.written lookUp shown, Web.Question.seatNamed = seatNamed seat state, Web.Question.clocks = shownClocks, Web.Question.hosts = hosting state, Web.Question.goal = goal state, Web.Question.series = series state, Web.Question.alwaysPassed = yieldsOf seat state}

-- | What a tap made while the board was only watched asks of the page
-- beyond its state (heed).
data Heeded
  = -- | This seat conceding at once (Web.Question.MkConcede).
    MkConcedes PlayerId.PlayerId
  | -- | This screen (Web.Question.MkAway).
    MkGoes Web.Question.Away
  deriving (Eq, Show)

-- | The taps made while the board was only watched, handled in the order
-- made: a card tapped read as the board the screen faces shows it
-- (current), its sheet switched to another view or closed, an auto-pass level kept, what a
-- seat always passes for kept, the seat the screen
-- faces kept among those conceding, the menu leaving for another screen.
-- Every other tap is dropped, so none answers a question the seat has not
-- seen. Gives the page's state after, its watched board drawn afresh where
-- a tap was handled, and what the taps ask beyond it.
heed :: Printed.Texts -> Catalog.Catalog InvalidCorpus.InvalidCorpus -> [Web.Question.Event] -> Seat -> (Seat, [Heeded])
heed texts catalog events start =
  let step (state, asks) event =
        let handled after more = (after {watched = Nothing}, asks <> more)
         in case event of
              Web.Question.MkRead object -> handled (reread (current state >>= \request -> readingOf texts catalog request object True) state) []
              Web.Question.MkClose -> handled (reread Nothing state) []
              Web.Question.MkSwitch v -> handled (switched v state) []
              -- The board drawn afresh reads the texts come since (readOn).
              Web.Question.MkPrintedTexts -> handled state []
              Web.Question.MkLevel l -> handled state {level = l} []
              Web.Question.MkYielding seat kept -> handled (yields seat kept state) []
              Web.Question.MkConcede -> handled state {conceding = Foldable.foldr Set.insert (conceding state) (facing state)} (MkConcedes <$> Maybe.maybeToList (facing state))
              Web.Question.MkAway away -> handled state [MkGoes away]
              _ -> (state, asks)
   in Foldable.foldl' step (start, []) events
