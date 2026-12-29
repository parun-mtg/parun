{-# LANGUAGE Safe #-}

module Parun.Types.BecomeCopy where

import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | An effect turning an object that already exists into a copy of another one
-- (CR 707.1, 707.4). Unstable Shapeshifter's "this creature becomes a copy of
-- that creature" is @original = OfObject (InSlot became)@, @subject =
-- EachMatching IsSource@.
--
-- NEITHER SIDE is confined to the battlefield (CR 707.1). A copied CARD's
-- effect FOLLOWS it onto the stack, by Bombardment's ruling (2019-11-12), which
-- data/scenarios/cast's "CR 707.2 a graveyard card that is a copy is priced at
-- the copy's mana cost" proves. A SPELL resolves the copied text with the
-- original's choices (CR 707.2, Parun.Engine.Resolve.Common.acquireChoices),
-- which data/scenarios/copy's "CR 707.2 a spell that becomes a copy of a Bolt"
-- proves; one whose original is a card NAME (Transcantation) acquires no
-- choices.
--
-- With no DURATION the copiable values are STAMPED onto the subject's copy
-- snapshot (Parun.Engine.Binding.setCopy), which has nowhere to record an
-- ending. A stated one (Mirrorweave) is stored as a Parun.Types.ActiveCopy row
-- instead, which Parun.Engine.Projection.View.stampedSnapshotOf layers over the
-- stamp, so CR 707.3 holds on both roads. A stamp made while a row stands takes
-- its subject out of the row (CR 613.7).
data BecomeCopy card ability = MkBecomeCopy
  { original :: CopyOriginal.CopyOriginal card,
    subject :: ObjectRef.ObjectRef,
    -- | CR 611.2a: how long the copy lasts, absent on a card that states no
    -- duration.
    duration :: Maybe Duration.Duration,
    -- | CR 707.9's "except ..." clause, empty for a copy effect that states none.
    -- The SAME list EntryRewrite.AsCopy carries, and applied by the same fold
    -- (Parun.Engine.Replacement.applyCopyExceptions) into the snapshot this opcode
    -- stamps, which is what CR 707.9a asks for: the gained ability "becomes part
    -- of the copiable values for the copy", so a token copy of the Shapeshifter
    -- taken afterwards has it too (CR 707.2).
    exceptions :: [CopyException.CopyException Quantity.Quantity ability],
    -- | CR 707.10c's "its controller may choose new targets for it"
    -- (Transcantation), asked of each subject on the stack.
    newTargets :: Bool
  }
  deriving (Eq, Ord, Show)
