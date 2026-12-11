{-# LANGUAGE Safe #-}

module Parun.Types.EachCardInLibrary where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 400.12 / 109.2a: every card in the named players' libraries that the
-- optional Filter matches -- Leveler's "all cards from your library", Caldera
-- Breaker's "all Mountain cards", Mindblaze's "target player reveals their
-- library".
--
-- Parun.Types.EachCardInHand's shape over the other hidden per-player zone, and
-- resolved the same way: the same scope, read by
-- Parun.Engine.Target.zoneScopePlayers, in
-- Parun.Engine.Resolve.Slots.objectRefObjects. Its hidden-zone question (CR
-- 400.2) is answered as that type's is: a producer reaching another player's
-- library prints the reveal that shows it, as Mindblaze does.
--
-- The Filter is OPTIONAL for EachCardInHand's reason: the whole library has no
-- other spelling.
data EachCardInLibrary = MkEachCardInLibrary
  { libraries :: ZoneScope.ZoneScope,
    filter :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
