{-# LANGUAGE Safe #-}

module Parun.Types.ModeSelection where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Quantity as Quantity

-- | CR 700.2: the instruction preceding the bulleted list ("Choose one --"),
-- carrying both halves of CR 700.2d. That rule states a default and an exception:
-- "If a player is allowed to choose more than one mode for a modal spell or
-- ability, that player normally can't choose the same mode more than once.
-- However, some modal spells include the instruction 'You may choose the same
-- mode more than once.'" The first two constructors are those two sentences --
-- 'ChooseExactly' is the default, 'ChooseExactlyWithRepeats' the printed
-- exception (Mystic Confluence, Fiery Confluence). Both carry n = how many
-- modes are chosen, with
-- n = 1 for a charm AND for every non-modal card (one mode, forced). The
-- exception's n is a number computed as the modes are chosen ("Choose X.",
-- Doomsday Confluence), settled to a literal where 'ChooseUpTo' is settled and
-- until then read as fixing no size.
--
-- 'ChooseBetween' is the third printed shape: an instruction naming a RANGE
-- rather than a number, `least` then `most`, both inclusive. "Choose one or
-- both --" over two modes (Vandalize) is 1 to 2, and CR 702.120a's escalate
-- ("Choose one or more --") is 1 to the printed mode count.
-- 'ChooseBetweenWithRepeats' is the same range under CR 700.2d's exception
-- (Moment of Reckoning's "Choose up to four. You may choose the same mode more
-- than once.").
--
-- 'ChooseInstead' is the next: one instruction replaced by another while a
-- condition holds (CR 700.2; Parun.Types.ChooseInstead). Parun.Engine.Modal reads
-- it as either instruction until something settles the condition, which
-- Parun.Engine.Cast does once the costs are announced (CR 601.4),
-- Parun.Engine.Activate once an activation's are (CR 602.2b), and
-- Parun.Engine.Engine as a triggered ability is put on the stack (CR 603.3c).
--
-- 'ChooseUpTo' is next: zero through a number computed as the modes are
-- chosen ("choose up to X --", The Ruinous Wrecking Crew), settled to a
-- 'ChooseBetween' where 'ChooseInstead' is. Until then Parun.Engine.Modal reads it
-- as having no ceiling of its own.
--
-- 'ChooseOptionally' is next: "you may choose two", either no mode at all or a
-- selection the wrapped instruction allows, never anything between (Shadrix
-- Silverquill's ruling: zero or two, never one). A wrapper rather than a range,
-- which would admit the sizes between.
--
-- 'ChooseExactlyAtRandom' is next: "choose one at random" (Typhoid Mary,
-- Fractured), 'ChooseExactly' with the modes drawn from the legal ones rather
-- than asked for, when they would be chosen (CR 700.2b). Not implemented: on a
-- spell, whose caster would be asked (#14011). Parun.AbilitySlotLintSpec's "no
-- spell or activated ability picks its modes at random" keeps it off both.
--
-- 'ChoosePawprintsWithRepeats' is the last: CR 700.2i bounds a WEIGHTED total
-- rather than a number of modes (Parun.Types.ChoosePawprints), under CR
-- 700.2d's exception, which every pawprint printing carries.
--
-- Constructors rather than a count plus a flag plus a bound, because that is what
-- keeps the card data untouched: a repeat-free exact selection still encodes as it
-- always did, so neither the exception nor the range rewrote a card file.
--
-- `least <= most` is an invariant nothing here maintains: a selection is card
-- DATA, so Parun.Codec.ChooseBetween rejects a range that breaks it. Not a safety
-- property -- an impossible range makes the spell uncastable rather than making
-- anything crash.
--
-- CR 702.42a's entwine is NOT one of these, and the distinction is the point:
-- this type is what the card PRINTS, while entwine is a decision made as one
-- particular cast is announced. Parun.Engine.Cast substitutes Modal.modeCount for
-- that cast alone; nothing rewrites the card.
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
