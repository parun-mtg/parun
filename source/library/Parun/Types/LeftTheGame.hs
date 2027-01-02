{-# LANGUAGE Safe #-}

module Parun.Types.LeftTheGame where

import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Zone as Zone

-- | An object that left the game, or became part of a permanent (CR 731.2b),
-- rather than moving to a zone: the id it had, and the zone it was in when it
-- went (CR 730.4a, CR 800.4a).
data LeftTheGame = MkLeftTheGame
  { -- | The id it had while it existed, which its CR 608.2h last known information is under.
    object :: ObjectId.ObjectId,
    -- | The zone it left (CR 400.7).
    from :: Zone.Zone,
    -- | Why it left (CR 730.4a, CR 731.2b, CR 800.4a).
    cause :: GameExit.GameExit,
    -- | CR 400.2: all players could see the object as it left.
    --
    -- (Parun.PlayerViewSpec's "a conceding player's hidden cards")
    revealed :: Bool
  }
  deriving (Eq, Ord, Show)
