{-# LANGUAGE Safe #-}

module Parun.Types.OwedLoyalty where

import qualified Parun.Types.CountedLoyalty as CountedLoyalty
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | Loyalty a planeswalker whose loyalty is a count of permanents gained or
-- lost, whose permanents are still to be created or sacrificed
-- (Scratch.owedLoyalty).
data OwedLoyalty = MkOwedLoyalty
  { planeswalker :: !ObjectId.ObjectId,
    -- | Who creates or sacrifices them: the planeswalker's controller as it changed.
    controller :: !PlayerId.PlayerId,
    counted :: !CountedLoyalty.CountedLoyalty,
    -- | How much it changed by, negative for a loss.
    change :: !Integer
  }
  deriving (Eq, Ord, Show)
