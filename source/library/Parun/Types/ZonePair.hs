{-# LANGUAGE Safe #-}

module Parun.Types.ZonePair where

import qualified Parun.Types.Zone as Zone

-- | CR 701.12f: the two zones of one player an exchange swaps, unordered and
-- never the same zone twice.
data ZonePair
  = -- | The player's hand and graveyard.
    HandAndGraveyard
  | -- | The player's graveyard and library.
    GraveyardAndLibrary
  | -- | The player's hand and library.
    HandAndLibrary
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The pair as two zones, in no meaningful order.
zones :: ZonePair -> (Zone.Zone, Zone.Zone)
zones pair = case pair of
  HandAndGraveyard -> (Zone.Hand, Zone.Graveyard)
  GraveyardAndLibrary -> (Zone.Graveyard, Zone.Library)
  HandAndLibrary -> (Zone.Hand, Zone.Library)
