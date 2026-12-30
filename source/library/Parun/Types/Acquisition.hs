{-# LANGUAGE Safe #-}

module Parun.Types.Acquisition where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 607.5: which acquisition of an object's abilities an ability came with.
-- What a linked ability notes is keyed by this, and the other of its pair reads
-- only what was noted under its own.
data Acquisition
  = -- | CR 607.1: its own, printed or in the copiable values it entered with (CR 707.5).
    Own
  | -- | CR 607.5: given after it entered by a copy effect or CR 612.5's exchange, by its timestamp.
    Copied Timestamp.Timestamp
  | -- | CR 607.5: lent by other objects, named by each lender, the last first.
    Lent (NonEmpty.NonEmpty ObjectId.ObjectId)
  deriving (Eq, Ord, Show)
