{-# LANGUAGE Safe #-}

module Parun.Types.SourceAbilities where

import qualified Data.Set as Set
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 702.165a: which backup grant a Parun.Types.Modification's
-- GainAbilitiesOfSource makes.
data SourceAbilities
  = -- | Its own source's non-backup abilities, less these keywords, printed above the backup line.
    Below (Set.Set Keyword.Keyword)
  | -- | The abilities the ability this slot binds grants its target (Huge Truck).
    SharedBy SlotName.SlotName
  deriving (Eq, Ord, Show)
