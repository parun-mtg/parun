{-# LANGUAGE Safe #-}

module Parun.Types.ChooseDamageSource where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 609.7a's "a source of your choice", made as its own instruction and bound
-- for a later one of the same resolution to name: Desperate Gambit's "choose a
-- source you control and flip a coin", whose shields read the slot.
data ChooseDamageSource = MkChooseDamageSource
  { -- | The properties a candidate must have, read from the ability's
    -- perspective (CR 109.5).
    filter :: Filter.Filter Keyword.Keyword,
    -- | Where the chosen source is bound; nothing is bound when CR 609.7a's
    -- pool held no candidate.
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
