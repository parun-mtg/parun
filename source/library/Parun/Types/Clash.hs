{-# LANGUAGE Safe #-}

module Parun.Types.Clash where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Clash arm (CR 701.30b): where the
-- outcome is bound, where the other player is, and who that is.
data Clash = MkClash
  { -- | Bound to 1 where the resolving controller won (CR 701.30d) and 0 where they did not.
    slot :: SlotName.SlotName,
    -- | Where the player clashed with is bound; Nothing where only the outcome is read.
    opponent :: Maybe SlotName.SlotName,
    -- | Where the player who won, whoever they are, is bound; nobody on a tie (CR 701.30d).
    winner :: Maybe SlotName.SlotName,
    -- | Where the card that player revealed is bound.
    winningCard :: Maybe SlotName.SlotName,
    -- | Who the controller clashes with; Nothing is CR 701.30b's opponent of their choice.
    with :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
