{-# LANGUAGE Safe #-}

module Parun.Types.CounterDestination where

import qualified Parun.Types.CounteredEnd as CounteredEnd
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

-- | Where a countered spell goes instead of CR 701.6a's graveyard.
--
-- `only` narrows which countered spells it applies to, read off the spell on
-- the stack; absent, it applies to every countered spell, a copy included (CR
-- 707.10). Desertion's and Hinder's "that card" is Parun.Types.Filter.IsCard
-- here (CR 108.2).
--
-- `slot` binds the cards the countering put into `zone`, as a group, for a
-- later effect of the same resolution to name (Delay).
data CounterDestination = MkCounterDestination
  { zone :: Zone.Zone,
    position :: CounteredEnd.CounteredEnd,
    only :: Maybe (Filter.Filter Keyword.Keyword),
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
