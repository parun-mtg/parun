{-# LANGUAGE Safe #-}

module Parun.Types.EachCardInHiddenZone where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 400.1 / 109.2a: every card the optional Filter matches in the named
-- players' hands or libraries -- Amnesia's "target player reveals their hand
-- and discards all nonland cards", Leveler's "all cards from your library",
-- Mindblaze's "target player reveals their library".
--
-- Parun.Types.EachCardInGraveyard's shape over the hidden per-player zones,
-- read by the same Parun.Engine.Target.zoneScopePlayers in
-- Parun.Engine.Resolve.Slots.objectRefObjects.
--
-- THE HIDDEN-ZONE QUESTION (CR 400.2) IS THE CARD'S TO ANSWER, NOT THE
-- ENGINE'S. parun models CR 400.2 as a rules property -- which pools and slots
-- may name a hidden zone -- rather than as information hiding in
-- Parun.Types.GameState, so what makes this sweep legitimate is that its
-- producer PRINTS the reveal (CR 701.20a) that shows the zone first, or the
-- look (CR 701.20e) that shows it to the card's controller (The Raven's
-- Warning). A card sweeping another player's hand or library it neither
-- reveals nor looks at would leak, and none is written.
--
-- The Filter is OPTIONAL, Parun.Types.EachCardInExiledPile's reason: "reveals
-- their hand", the whole of it, is Amnesia's first instruction.
--
-- Not a target and never one (CR 115.10a), so CR 608.2b has nothing to fizzle,
-- and swept when the effect executes (CR 608.2h).
data EachCardInHiddenZone = MkEachCardInHiddenZone
  { zone :: HiddenZone.HiddenZone,
    scope :: ZoneScope.ZoneScope,
    filter :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
