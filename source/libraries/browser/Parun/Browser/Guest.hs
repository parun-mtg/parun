{-# LANGUAGE Safe #-}

-- | A seat of another browser's game, played on this page (#9185): no engine
-- runs here, only the requests the host sends the seat, each answered on the
-- page as the hotseat answers its own (Hotseat.exchange), the page naming
-- the seat the host says decides meanwhile and showing the clocks it sends,
-- until the host says how the game ended.
module Parun.Browser.Guest where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Browser as Browser
import qualified Parun.Browser.Hotseat as Hotseat
import qualified Parun.Exceptions.Abandoned as Abandoned
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Play.Series as Series
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Request as Request
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Web.Clock as Web.Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Screen as Screen
import qualified Parun.Web.Seat as Seat
import qualified Parun.Web.Stops as Stops

-- | The game as seat `seat`, over `channel`, data channel `link`, to the
-- host of this `build`, each seat called as `called` names the match-up's: each request
-- answered on the page at the auto-pass level kept in `levelRef`, given up
-- should the host say anything first but a change (the game ended as the
-- seat's time ran out, say), a card tapped showing its text through
-- `lookUp`, the home screen through `leave`, a concession sent to the host
-- at once, whether the seat is asked or not, the log starting from what the
-- host says the seat has `seen`, the clocks running as the host last said,
-- each change of who plays a seat logged and kept in `placesRef`, the match-up,
-- the match the game is one of kept in `matchRef`, as the host counts it;
-- how it came out. Once the channel closes, `rejoin` connects it anew, and
-- the game goes on as the host asks again; it stops where `rejoin` does not
-- connect.
play :: (Stack.HasCallStack) => Browser.Page Screen.Event -> (CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)) -> IORef.IORef Stops.Stops -> Text.Text -> Link.Channel IO -> Int -> IO Bool -> ([Link.Place] -> Naming.Naming) -> PlayerId.PlayerId -> Ending.Seen -> IORef.IORef [Link.Place] -> IORef.IORef (Maybe Series.Series) -> (Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Hotseat.Leave) -> IO Ending.Played
play page lookUp levelRef build channel link rejoin called seat seen placesRef matchRef leave = do
  naming <- called <$> IORef.readIORef placesRef
  match <- IORef.readIORef matchRef
  seatRef <- IORef.newIORef . (\s -> s {Seat.series = match}) . Seat.newSeat naming (Just seat) seen =<< IORef.readIORef levelRef
  Hotseat.keepingLevel levelRef seatRef . Exception.handle (\Abandoned.MkAbandonedGame -> pure Ending.MkAbandoned) $ do
    -- The seat the host last said decides, until the guest's own is asked.
    decidingRef <- IORef.newIORef Nothing
    let -- A concession is the host's to take the seat out with, at once
        -- where the game it hosts can (Command.rewinding).
        concede _ = Link.send channel Link.MkConcede
        -- One the guest's own question asks passes too, which the host
        -- reads where the seat cannot leave yet.
        conceded asked = False <$ concede asked
        -- The clocks as the host says they read, the seat's own running
        -- until it answers.
        clocked deciding banks = Clock.getMonotonicTime >>= \at -> IORef.modifyIORef' seatRef (\s -> s {Seat.clocks = Web.Clock.heard at deciding banks})
        -- A change logged, on a question's screen at once, the question going
        -- on (Link.newsIn).
        news line = case Link.newsIn build line of
          Nothing -> pure False
          Just change -> True <$ (noted [change] >> Browser.tapping page (Screen.MkQuestion Web.Question.MkPrintedTexts))
        local banks request = do
          IORef.writeIORef decidingRef Nothing
          clocked seat banks
          answered <- Browser.heeding page link news (Hotseat.exchange lookUp page seatRef leave conceded request)
          at <- Clock.getMonotonicTime
          IORef.modifyIORef' seatRef (\s -> s {Seat.clocks = Web.Clock.stop at (Seat.clocks s)})
          pure (Monad.join answered)
        -- While the host's game goes on, the page stays live, waiting on
        -- that seat, or every other before the host names one.
        others state = do
          request <- Maybe.maybeToList (Seat.current state)
          shown <- Maybe.maybeToList (Request.view request)
          s <- PlayerView.seats shown
          Monad.guard (SeatView.player s /= seat)
          pure (SeatView.player s)
        noted changes = Foldable.for_ changes $ \change -> do
          IORef.modifyIORef' placesRef (Link.changedBy change)
          now <- called <$> IORef.readIORef placesRef
          IORef.modifyIORef' seatRef ((\s -> s {Seat.names = now}) . Seat.note change seat)
        loop = do
          deciding <- IORef.readIORef decidingRef
          heard <- Hotseat.awaiting page (Hotseat.watcher lookUp page seatRef leave concede (\state -> maybe (others state) pure deciding)) (Link.receive channel)
          case heard of
            Nothing -> do
              back <- rejoin
              -- With no way back to the host, no next game either.
              if back then loop else IORef.writeIORef matchRef Nothing >> Ending.endingOf Ending.MkStopped [Text.pack "The game stopped: the connection to the host closed."] Text.empty (Just seat) False . Seat.sighted <$> IORef.readIORef seatRef
            Just message -> do
              answered <- Link.guest local message
              case answered of
                Link.MkReply reply -> Link.send channel reply >> loop
                Link.MkWaitingOn other shown depth banks -> IORef.writeIORef decidingRef (Just other) >> clocked other banks >> IORef.modifyIORef' seatRef (Seat.stand seat shown depth) >> loop
                -- The host's, which holds what this page did not see: the
                -- killing blow, and the game before a reload.
                Link.MkEnded ending after -> ending <$ IORef.writeIORef matchRef after
                Link.MkNoted change -> noted [change] >> loop
                Link.MkSeating places -> IORef.readIORef placesRef >>= noted . Link.changesTo places >> loop
                -- A spectator's.
                Link.MkShown _ _ -> loop
                Link.MkOffered _ -> loop
                Link.MkIgnored -> loop
    Ending.MkFinished <$> loop
