{-# LANGUAGE Safe #-}

module Parun.Types.ChooseCastSpell where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d: choose a player who cast a spell the filter admits this turn,
-- then one of those spells.
data ChooseCastSpell = MkChooseCastSpell
  { -- | What a spell must have been as it became cast (CR 608.2i), read as the ability (CR 109.5).
    filter :: Filter.Filter Keyword.Keyword,
    -- | Where the chosen player is bound; unbound when nobody cast a matching spell.
    player :: SlotName.SlotName,
    -- | Where the chosen spell is bound, as the object it was on the stack (CR 400.7).
    spell :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
