{-# LANGUAGE Safe #-}

module Parun.Types.LoopOrder where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SeatSide as SeatSide

-- | The order a CR 608.2f loop takes its members in (Parun.Types.ForEach).
data LoopOrder
  = -- | CR 101.4: APNAP order, the resolving controller ordering one seat's members (CR 608.2f).
    Apnap
  | -- | From this player on: in turn order, or seat by seat toward the side named (CR 103.1).
    --
    -- (data/scenarios/thieves-auction-cast-by-a-nonactive-player-starts-with-its-caster.json,
    --  data/scenarios/order-of-succession-to-the-right-asks-each-player-rightward.json)
    StartingWith PlayerRef.PlayerRef (Maybe SeatSide.SeatSide)
  | -- | Any order the resolving controller chooses, across seats, for copies stacked (CR 405.3).
    ByController
  deriving (Eq, Ord, Show)
