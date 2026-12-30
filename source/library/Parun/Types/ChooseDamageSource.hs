{-# LANGUAGE Safe #-}

module Parun.Types.ChooseDamageSource where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 609.7a's "a source of your choice", made as its own instruction and
-- bound for a later one of the same resolution to name.
data ChooseDamageSource = MkChooseDamageSource
  { -- | What a candidate must be, read from the ability's perspective (CR 109.5).
    filter :: Filter.Filter Keyword.Keyword,
    -- | Where the chosen source is bound; unbound when CR 609.7a's pool held no candidate.
    slot :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
