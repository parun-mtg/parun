{-# LANGUAGE Safe #-}

module Parun.Types.ModeSelection where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Quantity as Quantity

-- | CR 700.2: the instruction preceding the bulleted list. The WithRepeats arms
-- let one mode be chosen more than once (CR 700.2d), as 'ChoosePawprints' may.
--
-- 'ChooseExactly' 1 is every non-modal card's too. 'ChooseBetween' is inclusive
-- at both ends. 'ChooseExactlyWithRepeats' and 'ChooseUpTo' take a number
-- computed as the modes are chosen, and fix no size until then.
-- 'ChooseOptionally' is no mode at all or a selection the wrapped instruction
-- allows, never anything between (Shadrix Silverquill's ruling, 2021-04-16).
-- 'ChoosePawprints' bounds a weighted total (CR 700.2i).
--
-- 'ChooseInstead' is one instruction replaced by another while a condition
-- holds, read as either until announced costs (CR 601.4, 602.2b) or a trigger's
-- being put on the stack (CR 603.3c) settle it. With no condition it stays
-- either, the chooser's to follow (Parun.Engine.Modal.orOneOrMore).
--
-- 'ChooseExactlyAtRandom' is "choose one at random", drawn from the legal modes
-- when they would be chosen (CR 700.2a, 700.2b).
--
-- Unprinted: on an activated ability, whose player would be asked.
-- Parun.AbilitySlotLintSpec's "no activated ability picks its modes at random"
-- keeps it out of card data.
--
-- CR 702.42a's entwine is not here: Parun.Engine.Cast substitutes
-- Modal.modeCount for the one cast that entwines.
data ModeSelection
  = ChooseExactly Natural.Natural
  | ChooseExactlyWithRepeats Quantity.Quantity
  | ChooseBetween ChooseBetween.ChooseBetween
  | ChooseBetweenWithRepeats ChooseBetween.ChooseBetween
  | ChooseInstead (ChooseInstead.ChooseInstead ModeSelection)
  | ChooseUpTo Quantity.Quantity
  | ChooseOptionally ModeSelection
  | ChooseExactlyAtRandom Natural.Natural
  | ChoosePawprints ChoosePawprints.ChoosePawprints
  deriving (Eq, Ord, Show)
