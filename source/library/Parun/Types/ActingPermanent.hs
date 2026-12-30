{-# LANGUAGE Safe #-}

module Parun.Types.ActingPermanent where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | Which object a Parun.Types.TriggerCondition watches: PermanentActs' actor,
-- the object a damage condition's damage was dealt by or to (a permanent, or a
-- spell as the source, CR 120.2), or a card a zone-change condition watches
-- move.
data ActingPermanent
  = -- | CR 603.2: the bearer itself, by id, so one that has since left is still answered about.
    Self
  | -- | CR 603.2: an object the Filter matches as it stood at the event or last was.
    Matching (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)
