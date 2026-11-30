{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.KeptDrawUnrevealed where

import qualified Data.Data as Data
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 121.8: a card the player drew face down left their hand before the
-- spell became cast or the ability activated, so the draw-time reveal of the
-- object `under` (PlayerEffect.RevealsDraw) never showed it.
data KeptDrawUnrevealed = MkKeptDrawUnrevealed
  { player :: PlayerId.PlayerId,
    under :: ObjectId.ObjectId
  }
  deriving (Data.Data, Eq, Ord, Show)
