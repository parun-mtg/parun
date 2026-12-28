{-# LANGUAGE Safe #-}

module Parun.Types.Clause where

import qualified Data.Sequence as Seq
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.PayGate as PayGate

-- | CR 608.2e's own unit: one of the "multiple steps or actions, denoted by
-- separate sentences or clauses" a spell or ability may have. `effects` is a Seq
-- because CR 608.2c resolves in written order and duplicates are allowed.
--
-- The clause is what a resolution-time rider covers, and the MODE is what a
-- cast-time choice covers. That split is the whole point of this type: CR
-- 601.2b/700.2b fix the modes and CR 601.2c the targets as the spell is cast and
-- never revisit them, while CR 608.2d announces the remaining choices "while
-- applying the effect". Parun.Types.Mode carried both jobs until a card needed
-- them apart (#335).
--
-- No `targetSlots` here, and that asymmetry is the design rather than an
-- omission: CR 601.2c fills a target slot as the spell is cast, which is the
-- mode's business, so a clause has no namespace of its own.
--
-- Parametric in `card` for Parun.Types.Effect's reason -- Card embeds the
-- payload, so a concrete `Effect Card` here would make the two modules mutually
-- importing.
data Clause card ability = MkClause
  { -- | CR 118.12's "If you do": the EARLIER clauses of this mode instance this
    -- one hangs off, by CR 608.2e's ordinal, satisfied by ANY of them; or
    -- IfTaken.NoneTaken for "if no one does". Nothing for a clause that hangs off
    -- none.
    --
    -- Keyed on whether the named clause's instructions ran, never on the board
    -- afterwards. A MANDATORY named clause has no answer, so the board decides:
    -- it counts only if its payment was started
    -- (Parun.Engine.Resolve.recordTaken). An option that could not be taken is
    -- not offered (CR 608.2d), which Parun.ResolveSpec's "CR 608.2d Tweeze's
    -- discard is not offered with an empty hand" proves.
    --
    -- NOT CR 603.12's reflexive "when you do" (TriggerCondition's Reflexive),
    -- which uses the stack.
    ifTaken :: Maybe IfTaken.IfTaken,
    -- | CR 701.46a's gate on THIS clause's effects, read as the clause is APPLIED
    -- (CR 608.2c), so an earlier clause can flip it. A printed "instead" or
    -- "otherwise" is therefore no pair of opposite conditions where the first can
    -- make the second's hold: bind the number first (Effect.BindAmount). Not
    -- Effect.Replace's own condition, which gates installing a row.
    condition :: Maybe Condition.Condition,
    -- | CR 608.2d's "or": the sibling clauses of this mode that this one is
    -- exclusive with, so exactly one of the group happens, or OrElse.count of
    -- it drawn at random (Twiddle's "you may tap or untap"). The payload also
    -- says WHO announces the branch (Worms of the Earth's "any player").
    --
    -- NOT modality (CR 700.2): Twiddle prints no list, and a Parun.Types.Modal
    -- payload would announce this choice as the spell is cast (CR 601.2b).
    --
    -- SYMMETRIC -- each member names all the others -- because the announcement
    -- happens at whichever of them the resolution reaches first.
    -- Parun.CardSpec's cardBranchesAreAsymmetric holds the corpus to it.
    --
    -- Independent of `optionality`: Twiddle's is one "may" wrapping an
    -- either-or, and Keys to the House's "lock or unlock" has no "may", proved
    -- at Parun.RoomSpec's CR 709.5g case.
    orElse :: Maybe OrElse.OrElse,
    -- | CR 603.5's printed "may", covering this clause's effects, and WHO it
    -- asks -- see Parun.Types.Optionality for why the rider rides a carrier
    -- rather than wrapping each effect and why the asker rides the rider, and
    -- Parun.Engine.Resolve.exercises for where the choice is asked.
    --
    -- A clause spanning two instructions is ONE question, which is one printed
    -- "may" read as English (CR 608.2c): "you may draw a card and lose 1
    -- life" is one clause and one prompt. Two adjacent printed "may"s are two
    -- clauses and two prompts. That grouping is structural, which is why the
    -- span is the carrier and an individual instruction is not -- nothing about
    -- one instruction distinguishes the two cases.
    optionality :: Optionality.Optionality,
    -- | CR 118.12's cost paid on resolution, with which of that rule's branches
    -- this clause's effects are: Mana Leak's "unless its controller pays {3}"
    -- (CR 118.12a) and Merfolk Seer's "you may pay {1}{U}. If you do" alike.
    -- The payment need not spend a resource (CR 701.63a's endure).
    --
    -- One offer may span several clauses (Don't Make a Sound); see
    -- Parun.Types.PayGate.offeredAt.
    --
    -- Parun.Engine.Resolve asks the riders in printed order: `ifTaken`, then
    -- `condition`, then `orElse`, then the "may", then this. A clause carrying
    -- both a "may" and this asks this first: the "may" is CR 118.12's
    -- "[effect]", Wandering Archaic's "If they don't, you may copy that spell"
    -- (Parun.Engine.Resolve.mayAndGate).
    payGate :: Maybe PayGate.PayGate,
    -- | CR 608.2f: the instructions are one action, "simultaneously sacrifices
    -- the artifact and returns the artifact card" (Goblin Welder), so each is
    -- judged on the board the first began on.
    simultaneous :: Bool,
    effects :: Seq.Seq (Effect.Effect card ability)
  }
  deriving (Eq, Ord, Show)
