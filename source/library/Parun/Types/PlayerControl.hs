{-# LANGUAGE Safe #-}

module Parun.Types.PlayerControl where

import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 724: one player being controlled by another -- who decides for them, for
-- how long, and what CR 724.7's restriction says they may do. Keyed per
-- controlled player in GameState.control; the controlled player need not be the
-- active one (CR 724.3).
data PlayerControl = MkPlayerControl
  { decider :: Decider.Decider,
    duration :: ControlDuration.ControlDuration,
    -- | CR 724.7: mana abilities only of lands they control and only if the mana is spent.
    manaFromLandsOnly :: Bool,
    -- | CR 724.1a: when the controlling effect was CREATED, by which the last one works.
    --
    -- Not when its row took hold: a static ability's effect is as old as its
    -- permanent (CR 613.7a), so an Opposition Agent already out loses to a
    -- Mindslaver activated after it.
    timestamp :: Timestamp.Timestamp
  }
  deriving (Eq, Ord, Show)
