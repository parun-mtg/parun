{-# LANGUAGE Safe #-}

module Parun.Types.AttachedToBound where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

-- | CR 303.4b / 301.5a / 608.2h: the permanents attached to the object `slot`
-- holds -- or, once it has left, those attached as it left -- that `filter`
-- admits.
data AttachedToBound = MkAttachedToBound
  { slot :: SlotName.SlotName,
    filter :: Filter.Filter Keyword.Keyword,
    -- | Where they are: the battlefield, or CR 400.7f's graveyard for Auras whose host departed.
    --
    -- Parun.Codec.AttachedToBound refuses any other zone.
    zone :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
