{-# LANGUAGE Safe #-}

-- | Another browser's game watched on this page, from no seat: no engine
-- runs here and nothing is asked, the page only showing what the host sends
-- over the data channel (Parun.Web.Spectator) until the host says how the
-- game ended.
module Parun.Browser.Spectator where

import qualified Control.Exception as Exception
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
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
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Clock as Web.Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Screen as Screen
import qualified Parun.Web.Spectator as Spectator

-- | The game watched over `channel` to the host, each seat called as
-- `called` names the match-up's, shown at this level, a card tapped showing its text through `lookUp`, the
-- home screen through `leave`, the log starting from what the host says has
-- been `seen`, each change of who plays a seat logged and kept in
-- `placesRef`, the match-up, the match the game is one of in `matchRef`, as
-- the host counts it, and shown another level once the host says so;
-- how it came out, or the seat the host offered, taken, and what it has seen,
-- to play from there over the same channel (Parun.Browser.Guest). Once the
-- channel closes the game is over for this page: only a new link from the host
-- watches again.
play :: (Stack.HasCallStack) => Browser.Page Screen.Event -> (CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)) -> Link.Channel IO -> ([Link.Place] -> Naming.Naming) -> Viewpoint.Viewpoint -> Ending.Seen -> IORef.IORef [Link.Place] -> IORef.IORef (Maybe Series.Series) -> (Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Hotseat.Leave) -> IO (Either (PlayerId.PlayerId, Ending.Seen) Ending.Played)
play page lookUp channel called level seen placesRef matchRef leave = Exception.handle (\Abandoned.MkAbandonedGame -> pure (Right Ending.MkAbandoned)) $ do
  naming <- called <$> IORef.readIORef placesRef
  match <- IORef.readIORef matchRef
  stateRef <- IORef.newIORef (Spectator.new naming level False seen) {Spectator.series = match}
  let (draw, look) = Hotseat.onlooking lookUp page (IORef.modifyIORef' stateRef, Just <$> IORef.readIORef stateRef) (const (pure ())) leave
      tap event = do
        case fst event of
          Screen.MkSpectator (Spectator.MkAnswers yes) -> IORef.readIORef stateRef >>= Foldable.traverse_ (\seat -> Link.send channel (Link.MkTakes seat yes)) . Spectator.answering
          _ -> pure ()
        look event
      noted changes = Foldable.for_ changes $ \change -> do
        IORef.modifyIORef' placesRef (Link.changedBy change)
        now <- called <$> IORef.readIORef placesRef
        IORef.modifyIORef' stateRef ((\w -> w {Spectator.names = now}) . Spectator.noted change)
      loop = do
        draw
        heard <- Browser.meanwhile page (\event -> tap event >> draw) (Link.receive channel)
        case heard of
          Nothing -> IORef.writeIORef matchRef Nothing >> Right . Ending.MkFinished . Ending.endingOf Ending.MkStopped [Text.pack "The connection to the host closed: ask them for a new link."] Text.empty Nothing False . Spectator.seen <$> IORef.readIORef stateRef
          Just message -> do
            -- Asked nothing, so it answers nothing.
            answered <- Link.guest (\_ _ -> pure Nothing) message
            case answered of
              Link.MkWaitingOn seat shown depth banks -> do
                at <- Clock.getMonotonicTime
                IORef.modifyIORef' stateRef (Spectator.moved seat shown depth (Web.Clock.heard at seat banks))
                loop
              Link.MkEnded ending after -> Right (Ending.MkFinished ending) <$ IORef.writeIORef matchRef after
              Link.MkNoted change -> noted [change] >> loop
              -- Its own seat among them, once it took one.
              Link.MkSeating places -> IORef.readIORef placesRef >>= noted . Link.changesTo places >> IORef.writeIORef placesRef places >> loop
              Link.MkShown (Viewpoint.Seat seat) seen' -> pure (Left (seat, seen'))
              Link.MkShown level' seen' -> IORef.modifyIORef' stateRef (Spectator.shownFrom level' seen') >> loop
              Link.MkOffered seat -> IORef.modifyIORef' stateRef (Spectator.offering seat) >> loop
              Link.MkReply _ -> loop
              Link.MkIgnored -> loop
  loop
