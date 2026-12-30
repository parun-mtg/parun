{-# LANGUAGE Safe #-}

module Parun.Types.Clash where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Clash arm (CR 701.30b): where the
-- outcome is bound, where the other player is, and who that is.
data Clash = MkClash
  { -- | Bound to 1 where the resolving controller won (CR 701.30d) and 0 where
    -- they did not: Pulling Teeth's "if you win" and its "otherwise".
    slot :: SlotName.SlotName,
    -- | Where the player clashed with is bound, for "that player" (Captivating
    -- Glance, Pollen Lullaby). Nothing for the cards that read only the outcome.
    opponent :: Maybe SlotName.SlotName,
    -- | Where the player who won, whoever they are, is bound (Clash Me
    -- Outside's "the winner"); a clash nobody wins binds nobody.
    winner :: Maybe SlotName.SlotName,
    -- | Where the card that player revealed is bound.
    winningCard :: Maybe SlotName.SlotName,
    -- | Who the controller clashes with: Marvo, Deep Operative's "defending
    -- player" (CR 508.5). Nothing is CR 701.30b's opponent of their choice.
    with :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
