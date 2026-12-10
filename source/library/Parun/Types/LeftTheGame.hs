{-# LANGUAGE Safe #-}

module Parun.Types.LeftTheGame where

import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Zone as Zone

-- | An object that left the game rather than moving to a zone: the id it had,
-- and the zone it was in when it went (CR 730.4a, CR 800.4a).
data LeftTheGame = MkLeftTheGame
  { -- | The id it had while it existed, the key its CR 608.2h last known
    -- information is filed under.
    object :: ObjectId.ObjectId,
    -- | The zone it left (CR 400.7).
    from :: Zone.Zone,
    -- | Why it left (CR 730.4a, CR 800.4a).
    cause :: GameExit.GameExit,
    -- | CR 400.2: all players could see the object as it left, as
    -- Parun.Types.Moved's `revealed` reads it. False for a card in a hand or
    -- library no one else sees. Parun.PlayerViewSpec's "CR 400.2 a conceding
    -- player's hidden cards leave unseen" is the proof.
    revealed :: Bool
  }
  deriving (Eq, Ord, Show)
