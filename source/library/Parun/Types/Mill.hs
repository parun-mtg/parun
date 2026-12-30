{-# LANGUAGE Safe #-}

module Parun.Types.Mill where

import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | `tally` remembers how many of the milled cards matched, asked of the ids
-- before the move; `slot` which cards were milled, by the ids they arrived at
-- (CR 400.7, CR 701.17c). One in a hidden zone answers a question but can't be
-- taken (docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md).
data Mill = MkMill
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    tally :: Maybe MillTally.MillTally,
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
