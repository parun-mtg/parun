{-# LANGUAGE Safe #-}

-- | What a tap on any of the web client's screens means: the page's one
-- event type, each screen's own wrapped.
module Parun.Web.Screen where

import qualified Parun.Web.Bar as Bar
import qualified Parun.Web.Builder as Builder
import qualified Parun.Web.Cards as Cards
import qualified Parun.Web.Decks as Decks
import qualified Parun.Web.Drafting as Drafting
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Home as Home
import qualified Parun.Web.Join as Join
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Packs as Packs
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Rejoin as Rejoin
import qualified Parun.Web.Replay as Web.Replay
import qualified Parun.Web.Sideboarding as Web.Sideboarding
import qualified Parun.Web.Spectator as Spectator
import qualified Parun.Web.Table as Table

data Event
  = MkHome Home.Event
  | MkLobby Lobby.Event
  | MkQuestion Web.Question.Event
  | MkReplay Web.Replay.Event
  | MkEnding Ending.Event
  | MkSideboarding Web.Sideboarding.Event
  | MkBuilder Builder.Event
  | MkPacks Packs.Event
  | MkDrafting Drafting.Event
  | MkDecks Decks.Event
  | MkCards Cards.Event
  | MkJoin Join.Event
  | MkRejoin Rejoin.Event
  | MkTable Table.Event
  | MkSpectator Spectator.Event
  | -- | A section tapped on the top bar (Parun.Web.Bar).
    MkNav Bar.Section
  deriving (Eq, Show)
