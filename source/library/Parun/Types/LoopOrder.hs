{-# LANGUAGE Safe #-}

module Parun.Types.LoopOrder where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SeatSide as SeatSide

-- | The order a CR 608.2f loop takes its members in (Parun.Types.ForEach).
data LoopOrder
  = -- | CR 101.4's APNAP order, the resolving controller ordering one seat's
    -- members (CR 608.2f).
    Apnap
  | -- | From this player on: in turn order -- Thieves' Auction's "starting with
    -- you" -- or seat by seat toward the side named (CR 103.1), Order of
    -- Succession's "proceeding in the chosen direction".
    -- Proved by the scenario "Thieves' Auction's \"starting with you\""
    -- (thieves-auction-cast-by-a-nonactive-player-starts-with-its-caster),
    -- and the side by order-of-succession-to-the-right-asks-each-player-rightward.
    StartingWith PlayerRef.PlayerRef (Maybe SeatSide.SeatSide)
  | -- | Any order the resolving controller chooses, across seats: a loop putting
    -- one copy per member onto the stack (CR 405.3), Zevlor, Elturel Exile's.
    ByController
  deriving (Eq, Ord, Show)
