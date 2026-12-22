{-# LANGUAGE Safe #-}

module Parun.Types.ForbiddenCausing where

import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 609.1 / 101.2: an act a spell or ability can't cause the affected
-- player to perform -- Tamiyo, Collector of Tales' "spells and abilities your
-- opponents control can't cause you to discard cards", The Master, Multiplied's
-- "triggered abilities you control can't cause you to sacrifice or exile
-- creature tokens you control".
data ForbiddenCausing = MkForbiddenCausing
  { act :: CausedAct.CausedAct,
    -- | CR 609.1: whose spells and abilities, anchored to the prohibited player
    -- (Parun.Types.CantSearchLibraries' cause).
    cause :: PlayerScope.PlayerScope,
    -- | CR 112.1 / 113.3: Just narrows to a spell or an ability of this kind;
    -- Nothing admits any. Parun.Types.CausedBy's field.
    sourceKind :: Maybe StackObjectKind.StackObjectKind,
    -- | CR 109.2: the objects the act can't be performed on, read with the
    -- prohibited player as "you".
    matching :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
