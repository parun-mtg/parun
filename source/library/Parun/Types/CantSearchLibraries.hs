{-# LANGUAGE Safe #-}

module Parun.Types.CantSearchLibraries where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PlayerScope as PlayerScope

-- | The payload of Parun.Types.PlayerEffect's CantSearchLibraries arm
-- (CR 701.23). Both scopes are anchored to the PROHIBITED player rather than to
-- CR 109.5's "you": for Ashiok, Dream Render, You here is the opponent.
data CantSearchLibraries = MkCantSearchLibraries
  { -- | CR 701.23: whose library may not be searched.
    library :: PlayerScope.PlayerScope,
    -- | CR 405.4: who must control the spell or ability causing the search; AnyPlayer is any cause.
    cause :: PlayerScope.PlayerScope,
    -- | The mana a player may pay as they would begin to search one library, to search it anyway.
    price :: Maybe ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
