{-# LANGUAGE Safe #-}

module Parun.Types.LoopOrder where

import qualified Parun.Types.PlayerRef as PlayerRef

-- | The order a CR 608.2f loop takes its members in (Parun.Types.ForEach).
data LoopOrder
  = -- | CR 101.4's APNAP order, the resolving controller ordering one seat's
    -- members (CR 608.2f).
    Apnap
  | -- | Turn order from this player -- Thieves' Auction's "starting with you".
    -- Proved by the scenario "Thieves' Auction's \"starting with you\""
    -- (thieves-auction-cast-by-a-nonactive-player-starts-with-its-caster).
    StartingWith PlayerRef.PlayerRef
  | -- | Any order the resolving controller chooses, across seats: a loop putting
    -- one copy per member onto the stack (CR 405.3), Zevlor, Elturel Exile's.
    ByController
  deriving (Eq, Ord, Show)
