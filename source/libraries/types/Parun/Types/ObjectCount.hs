{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ObjectCount where

import qualified Data.Data as Data
import qualified Parun.Types.CostAmount as CostAmount

-- | How many matching objects a cost takes: Parun.Types.Sacrifice's
-- permanents, Parun.Types.DiscardCards' cards, or
-- Parun.Types.CountersFromPermanents' counters.
data ObjectCount
  = -- | This many: Cathartic Reunion's "Discard two cards".
    Exactly CostAmount.CostAmount
  | -- | Every matching object, so nothing is chosen and none is needed: Slate of
    -- Ancestry's "Discard your hand" (CR 701.9a), Soulblast's "sacrifice all
    -- creatures you control" (CR 701.21a).
    Every
  deriving (Data.Data, Eq, Ord, Show)
