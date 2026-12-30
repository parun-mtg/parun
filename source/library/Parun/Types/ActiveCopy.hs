{-# LANGUAGE Safe #-}

module Parun.Types.ActiveCopy where

import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 613.1a / 611.2: a stored COPY EFFECT. A static ability's is stored too:
-- CR 707.2c fixes its copiable values as it first applies, and only what it
-- covers is read live (CopyCoverage.SourceHost, CR 611.3a). A resolved effect's
-- set is fixed as it resolves (CR 611.2c).
--
-- Parun.Engine.Projection.View.stampedSnapshotOf layers a live row over the
-- copy stamp underneath it, so once `expiry` ends the row the read falls back
-- to the stamp.
--
-- `snapshot` has the exceptions already folded in (CR 707.9a).
--
-- `timestamp` orders two live rows over one object (CR 613.7), the latest
-- winning; a SourceHost row's is its source's, restamped as it becomes attached
-- (CR 613.7e). A stamp made later has no timestamp to compare, so it takes its
-- object out of `covers` (Parun.Engine.Game.supersedeStoredCopies)
-- (data/scenarios/copy's "a copy effect made after Mirrorweave's outranks it").
data ActiveCopy = MkActiveCopy
  { source :: ObjectId.ObjectId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    -- | The objects that are copies: a fixed set, the source's host, or one attachment of it.
    covers :: CopyCoverage.CopyCoverage,
    -- | CR 707.2: the copiable values they took on, any later merge applied over them (CR 731.2a).
    snapshot :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 731.2i: `snapshot` with that merge's double-faced components turned over, if different.
    turned :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 731.2f: `snapshot` with that merge's face-down components face up, if different.
    up :: Maybe ProjectedCharacteristics.ProjectedCharacteristics
  }
  deriving (Eq, Ord, Show)
