{-# LANGUAGE Safe #-}

module Parun.Types.DestroyedPermanents where

import qualified Parun.Types.SlotName as SlotName

-- | Which permanents a Parun.Types.Destroy's `permanents` slot names, and the slot.
data DestroyedPermanents
  = -- | Every permanent the destruction destroyed: "destroyed this way" (CR 701.8b).
    Destroyed SlotName.SlotName
  | -- | Only the destroyed permanents put into a graveyard: "died this way" (CR 700.4, 713.8e).
    Died SlotName.SlotName
  deriving (Eq, Ord, Show)
