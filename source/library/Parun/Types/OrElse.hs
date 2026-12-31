{-# LANGUAGE Safe #-}

module Parun.Types.OrElse where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 608.2d's "or": the sibling clauses this one is exclusive with, and who
-- announces which of the group happens. The members must agree on every field
-- but `siblings`, as Parun.CardSpec's cardBranchesAreAsymmetric holds.
data OrElse = MkOrElse
  { -- | The other members of the group, each of which must name the rest back.
    siblings :: Set.Set ClauseIndex.ClauseIndex,
    -- | CR 608.2d: who announces the branch, and is alone offered its clause's "may" and cost.
    --
    -- Where every branch can be declined, "neither" is offered too, and the
    -- "may" is not asked again (Parun.ResolveSpec's "a seat that announced the
    -- damage is held").
    --
    -- Every member of a group must name the same chooser (Parun.CardSpec).
    chooser :: PlayerRef.PlayerRef,
    -- | CR 701.55a: a villainous choice, which offers an impossible option too (CR 701.55b).
    --
    -- Chosen and performed one player at a time (CR 701.55d), by
    -- Parun.Engine.Resolve.villainousPass.
    --
    -- (data/scenarios/resolve/cr-701-55b-great-intelligence-s-plan-still-offers-the-discard-to-an-empty-handed.json,
    -- Parun.ResolveSpec's "two opponents each taking The Dalek Emperor's")
    villainous :: Bool,
    -- | Whether the chooser announces the branch or randomness draws it.
    selection :: CardSelection.CardSelection,
    -- | How many distinct branches of the group happen: one for CR 608.2d's "or".
    --
    -- Unprinted: more than one branch by choice, more than the group holds, a
    -- random villainous choice, or a random group naming a chooser;
    -- Parun.CardSpec's cardBranchesAreAsymmetric keeps all four out of card data.
    count :: Natural.Natural,
    -- | Whether that choice is over three distinct random branches, as Conjure.drafted's is.
    --
    -- Unprinted: a drafted group randomness picks from, or a villainous one;
    -- Parun.CardSpec's cardBranchesAreAsymmetric keeps both out of card data.
    drafted :: Bool,
    -- | CR 608.2f: the slot for each member of which the whole choice is made; Nothing for once.
    --
    -- Unprinted: a loop over a choice that isn't villainous;
    -- Parun.CardSpec's cardBranchesAreAsymmetric keeps it out of card data.
    --
    -- (data/scenarios/hunted-by-the-family-is-faced-once-for-each-creature.json)
    forEach :: Maybe OrElseLoop.OrElseLoop
  }
  deriving (Eq, Ord, Show)
