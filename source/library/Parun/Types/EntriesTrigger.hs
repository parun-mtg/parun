{-# LANGUAGE Safe #-}

module Parun.Types.EntriesTrigger where

import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TriggeringMove as TriggeringMove

-- | A rule over the abilities one kind of move causes to trigger, read for the
-- player whose abilities they are (Parun.Types.PlayerEffect.EntriesTrigger).
data EntriesTrigger = MkEntriesTrigger
  { -- | Which permanents or spells, read as the move left them, or a leaver as it last existed.
    entrants :: Filter.Filter Keyword.Keyword,
    -- | CR 603.2d / 113.7: whose triggered abilities; "you" is the row's player (CR 109.5).
    bearers :: Filter.Filter Keyword.Keyword,
    move :: TriggeringMove.TriggeringMove,
    triggering :: EntryTriggering.EntryTriggering,
    -- | CR 603.2d: one additional time for each of these its player taps as it triggers.
    --
    -- Nothing adds the one time. Read for TriggeringMove.Entering alone.
    --
    -- Unprinted: another move's row with it; Parun.CardSpec's "no card taps for
    -- additional triggers but for an entry" keeps one out of card data.
    tapping :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
