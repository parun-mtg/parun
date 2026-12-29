{-# LANGUAGE Safe #-}

module Parun.Types.ModeSelection where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Quantity as Quantity

-- | CR 700.2: the instruction preceding the bulleted list ("Choose one --"),
-- carrying both halves of CR 700.2d: the WithRepeats arms are its printed
-- exception, "You may choose the same mode more than once".
--
-- 'ChooseExactly' is n modes, n = 1 for a charm AND for every non-modal card.
-- 'ChooseExactlyWithRepeats' takes a number computed as the modes are chosen
-- (Doomsday Confluence's "Choose X."), settled to a literal where 'ChooseUpTo'
-- is and until then read as fixing no size.
--
-- 'ChooseBetween' names a RANGE, `least` then `most`, both inclusive: "Choose
-- one or both --", or CR 702.120a's escalate up to the printed mode count.
--
-- 'ChooseInstead' is one instruction replaced by another while a condition
-- holds (Parun.Types.ChooseInstead). Parun.Engine.Modal reads it as either
-- until something settles the condition: a cast's or an activation's announced
-- costs (CR 601.4, 602.2b), or a triggered ability being put on the stack (CR
-- 603.3c).
--
-- 'ChooseUpTo' is zero through a number computed as the modes are chosen (The
-- Ruinous Wrecking Crew), settled to a 'ChooseBetween' where 'ChooseInstead'
-- is. Until then it has no ceiling of its own.
--
-- 'ChooseOptionally' is "you may choose two": no mode at all or a selection the
-- wrapped instruction allows, never anything between (Shadrix Silverquill's
-- ruling), which a range would admit.
--
-- 'ChooseExactlyAtRandom' is "choose one at random", drawn from the legal modes
-- when they would be chosen (CR 700.2b). Not implemented: on a spell, whose
-- caster would be asked (#14011). Parun.AbilitySlotLintSpec's "no spell or
-- activated ability picks its modes at random" keeps it off both.
--
-- 'ChoosePawprintsWithRepeats' bounds a WEIGHTED total rather than a number of
-- modes (CR 700.2i, Parun.Types.ChoosePawprints).
--
-- `least <= most` is an invariant nothing here maintains:
-- Parun.Codec.ChooseBetween rejects a range that breaks it, and an impossible
-- one makes the spell uncastable.
--
-- CR 702.42a's entwine is NOT one of these: this type is what the card PRINTS,
-- and Parun.Engine.Cast substitutes Modal.modeCount for the one cast that
-- entwines.
data ModeSelection
  = ChooseExactly Natural.Natural
  | ChooseExactlyWithRepeats Quantity.Quantity
  | ChooseBetween ChooseBetween.ChooseBetween
  | ChooseBetweenWithRepeats ChooseBetween.ChooseBetween
  | ChooseInstead (ChooseInstead.ChooseInstead ModeSelection)
  | ChooseUpTo Quantity.Quantity
  | ChooseOptionally ModeSelection
  | ChooseExactlyAtRandom Natural.Natural
  | ChoosePawprintsWithRepeats ChoosePawprints.ChoosePawprints
  deriving (Eq, Ord, Show)
