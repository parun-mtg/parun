{-# LANGUAGE Safe #-}

-- | Another browser's game watched on this page, from no seat: no engine
-- runs here and nothing is asked, the page only showing what the host sends
-- over the data channel (Parun.Web.Spectator) until the host says how the
-- game ended.
module Parun.Browser.Spectator where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Browser as Browser
import qualified Parun.Browser.Hotseat as Hotseat
import qualified Parun.Exceptions.Abandoned as Abandoned
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Clock as Web.Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Screen as Screen
import qualified Parun.Web.Spectator as Spectator

-- | The game watched over `channel` to the host, each seat called as
-- `called` names it, shown at this level, a card tapped showing its text through `lookUp`, the
-- home screen through `leave`, the log starting from what the host says has
-- been `seen`, each change of who plays a seat logged and kept in
-- `placesRef`, the match-up; how it came out. Once the channel closes the
-- game is over for this page: only a new link from the host watches again.
play :: (Stack.HasCallStack) => Browser.Page Screen.Event -> (CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)) -> Link.Channel IO -> Naming.Naming -> Viewpoint.Viewpoint -> Ending.Seen -> IORef.IORef [Link.Place] -> (Maybe PlayerView.PlayerView -> IO Hotseat.Leave) -> IO Ending.Played
play page lookUp channel called level seen placesRef leave = Exception.handle (\Abandoned.MkAbandonedGame -> pure Ending.MkAbandoned) $ do
  stateRef <- IORef.newIORef (Spectator.new called level seen)
  let readingOf = (\held -> Spectator.readingOf held lookUp) <$> Browser.printed page
      draw = do
        -- The printed texts may have come since the card was read.
        reading <- readingOf
        state <- Spectator.reread reading <$> IORef.readIORef stateRef
        IORef.writeIORef stateRef state
        at <- Clock.getMonotonicTime
        (epoch, _) <- Browser.clock
        Browser.display page (fmap Screen.MkSpectator (Spectator.view (foldMap (Web.Card.written lookUp) (Spectator.board state)) (Web.Clock.faces at epoch (Spectator.clocks state)) state))
      tap (tapped, _) = do
        Foldable.for_ (event tapped) $ \e -> case e of
          Spectator.MkTable Web.Question.MkHome -> do
            left <- IORef.readIORef stateRef >>= leave . Spectator.board
            Monad.when (left == Hotseat.MkAbandon) (Exception.Extra.throw Abandoned.MkAbandonedGame)
          _ -> do
            Hotseat.askingPrinted page (Screen.MkSpectator . Spectator.MkTable) (tables e)
            reading <- readingOf
            IORef.modifyIORef' stateRef (Spectator.update reading e)
        draw
      event tapped = case tapped of
        Screen.MkSpectator e -> Just e
        _ -> Nothing
      tables e = case e of
        Spectator.MkTable t -> [t]
        Spectator.MkFoot _ -> []
        Spectator.MkNamed _ -> []
      noted changes = Foldable.for_ changes $ \change -> do
        IORef.modifyIORef' placesRef (Link.changedBy change)
        IORef.modifyIORef' stateRef (Spectator.noted change)
      loop = do
        draw
        heard <- Browser.meanwhile page tap (Link.receive channel)
        case heard of
          Nothing -> Ending.endingOf Ending.MkStopped [Text.pack "The connection to the host closed: ask them for a new link."] Text.empty Nothing False . Spectator.seen <$> IORef.readIORef stateRef
          Just message -> do
            -- Asked nothing, so it answers nothing.
            answered <- Link.guest (\_ _ -> pure Nothing) message
            case answered of
              Link.MkWaitingOn seat shown depth banks -> do
                at <- Clock.getMonotonicTime
                IORef.modifyIORef' stateRef (Spectator.moved seat shown depth (Web.Clock.heard at seat banks))
                loop
              Link.MkEnded ending -> pure ending
              Link.MkNoted change -> noted [change] >> loop
              Link.MkSeating places -> IORef.readIORef placesRef >>= noted . Link.changesTo places >> loop
              Link.MkReply _ -> loop
              Link.MkIgnored -> loop
  Ending.MkFinished <$> loop
