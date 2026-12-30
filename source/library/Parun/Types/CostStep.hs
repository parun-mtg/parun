{-# LANGUAGE Safe #-}

module Parun.Types.CostStep where

-- | Which step of the game a Prompt.ChooseCost is asked at: what a decline of
-- it would take back (Parun.Play.Protocol.withdrawalOf).
data CostStep
  = -- | CR 601.2b / 602.2b: the announcement of which cost a cast or activation is made for.
    Announcement
  | -- | Any other: within CR 601.2h's payment, CR 118.12's on resolution, a special action's.
    Elsewhere
  deriving (Eq, Ord, Show)
