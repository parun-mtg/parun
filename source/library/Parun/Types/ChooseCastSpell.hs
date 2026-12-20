{-# LANGUAGE Safe #-}

module Parun.Types.ChooseCastSpell where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d: the payload of Parun.Types.Effect's ChooseCastSpell arm -- a
-- player who cast a spell the filter admits this turn, then one of those
-- spells (Backdraft's "choose a player who cast one or more sorcery spells
-- this turn ... one of those sorcery spells").
data ChooseCastSpell = MkChooseCastSpell
  { -- | The properties a spell must have had as it became cast, read from the
    -- ability's perspective (CR 109.5, 608.2i).
    filter :: Filter.Filter Keyword.Keyword,
    -- | Where the chosen player is bound; nothing is bound when nobody cast a
    -- matching spell.
    player :: SlotName.SlotName,
    -- | Where the chosen spell is bound, as the object it was on the stack (CR
    -- 400.7), so a damage read finds what it dealt.
    spell :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
