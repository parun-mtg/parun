{-# LANGUAGE Safe #-}

module Parun.Types.ActiveCopy where

import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 613.1a / 611.2: a stored COPY EFFECT with a stated duration, held in
-- StoredEffects.copyEffects (Mirrorweave). A static ability's copy effect is
-- stored too (Metamorphic Alteration): CR 707.2c fixes its copiable values as
-- it first applies, and only what it covers is read live
-- (CopyCoverage.SourceHost, CR 611.3a).
--
-- Read at Parun.Engine.Projection.View.stampedSnapshotOf, which layers a live
-- row over the copy stamp underneath it, so every reader of that accessor sees
-- the copy (CR 707.3). What the row does that a stamp cannot is END: `expiry`
-- decides when a Parun.Engine.Expiry sweep drops it (CR 514.2, 611.2a, 611.2b),
-- and the read falls back to the stamp, nothing being explicitly undone.
--
-- Its own carrier rather than a StoredEffects.continuousEffects row: the
-- payload is a ProjectedCharacteristics, which Parun.Types.Modification cannot
-- name without a module cycle.
--
-- A resolved effect covers a bare id SET, swept ONCE as the ability resolves
-- (CR 611.2c).
--
-- `snapshot` is the copiable values CR 707.2 read off the original, exceptions
-- already folded in (CR 707.9a) -- the same value the no-duration road stamps
-- into Binding.copyOf.
--
-- `timestamp` orders two live rows over one object (CR 613.7): the latest one
-- is what layer 1a leaves, since a copy effect REPLACES copiable values; a
-- SourceHost row's is its source's, restamped as it becomes attached (CR
-- 613.7e, Parun.Engine.Game.copyRowTimestamp). A stamp made later takes its
-- object out of `covers` (Parun.Engine.Game.supersedeStoredCopies), which is
-- how a row is ordered against a stamp that carries no timestamp -- proved by
-- data/scenarios/copy's "CR 613.7 a copy effect made after Mirrorweave's
-- outranks it (Dimir Doppelganger)".
data ActiveCopy = MkActiveCopy
  { source :: ObjectId.ObjectId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    -- | The objects that are copies: a fixed set, the source's host, or one
    -- attachment of it.
    covers :: CopyCoverage.CopyCoverage,
    -- | CR 707.2: the copiable values they took on, with any later merge
    -- applied over them (CR 731.2a).
    snapshot :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 731.2i: `snapshot` with that merge's double-faced components turned
    -- over, which Parun.Engine.Game.turnFaceOver swaps in; Nothing where turning
    -- changes nothing.
    turned :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 731.2f: `snapshot` with that merge's face-down components turned
    -- face up, which Parun.Engine.Game.turnFacing swaps in; Nothing where it
    -- changes nothing.
    up :: Maybe ProjectedCharacteristics.ProjectedCharacteristics
  }
  deriving (Eq, Ord, Show)
