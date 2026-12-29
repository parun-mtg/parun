{-# LANGUAGE Safe #-}

module Parun.Types.Pairing where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 702.95b: one creature's half of a soulbond pairing -- which creature it is
-- paired with, and under whose control the pairing was made.

-- Both halves are stored, one on each creature, because CR 702.95b lets an
-- ability ask the question from either side and Parun.Engine.Filter's View
-- reads the candidate. Parun.Engine.Soulbond, the only writer, keeps the two
-- rows in step.
--
-- `under` is the player and not a derived "both have the same controller": CR
-- 702.95e ends the pairing when "another player gains control of it or the
-- creature it's paired with", and an effect that takes both at once
-- (Insurrection) leaves the controllers equal.
data Pairing = MkPairing
  { partner :: ObjectId.ObjectId,
    under :: PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
