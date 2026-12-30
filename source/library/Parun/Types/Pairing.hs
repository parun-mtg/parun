{-# LANGUAGE Safe #-}

module Parun.Types.Pairing where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 702.95b: one creature's half of a soulbond pairing -- which creature it is
-- paired with, and under whose control the pairing was made.

-- Stored on both creatures. Parun.Engine.Soulbond, the only writer, keeps the
-- two rows in step.
--
-- `under` is no derived "both have the same controller": another player taking
-- both at once leaves the controllers equal, and CR 702.95e still ends the
-- pairing.
data Pairing = MkPairing
  { partner :: ObjectId.ObjectId,
    under :: PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
