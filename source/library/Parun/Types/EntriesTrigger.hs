{-# LANGUAGE Safe #-}

module Parun.Types.EntriesTrigger where

import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TriggeringMove as TriggeringMove

-- | A rule over the abilities a permanent entering, leaving, dying, attacking,
-- being turned face up, dealing combat damage to a player or being dealt damage, the player gaining life or casting or copying a spell,
-- or any player drawing a card, causes to trigger, read for the player whose abilities they are
-- (Parun.Types.PlayerEffect.EntriesTrigger).
data EntriesTrigger = MkEntriesTrigger
  { -- | Which permanents it applies to: an entrant read as it exists on the
    -- battlefield, a leaving or dying one as it last existed there, an attacker after
    -- the declaration, one turned face up after it has turned, a damager
    -- or a damaged one after the damage; or which spells, read on the stack after the cast or copy.
    entrants :: Filter.Filter Keyword.Keyword,
    -- | CR 603.2d / 113.7: whose triggered abilities it applies to, the bearer
    -- read off the board its ability reads, CR 109.5's "you" being the player
    -- the row applies to: a permanent (Teysa Karlov's "of a permanent you
    -- control", Windcrag Siege's), or the row's source and an emblem (The Masamune's "of this
    -- creature or an emblem you own").
    bearers :: Filter.Filter Keyword.Keyword,
    move :: TriggeringMove.TriggeringMove,
    triggering :: EntryTriggering.EntryTriggering
  }
  deriving (Eq, Ord, Show)
