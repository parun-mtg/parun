{-# LANGUAGE Safe #-}

module Parun.Types.Crowned where

import qualified Parun.Types.Crown as Crown

-- | A player paired with a crown: who becomes it (Effect.BecomeMonarch, a
-- Parun.Types.MonarchTarget), who is asked whether they hold it
-- (Quantity.IsMonarch, a Parun.Types.PlayerRef) and who became it
-- (GameEvent.BecameMonarch, a Parun.Types.PlayerId).
data Crowned player = MkCrowned
  { crown :: Crown.Crown,
    player :: player
  }
  deriving (Eq, Ord, Show)
