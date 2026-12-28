{-# LANGUAGE Safe #-}

module Parun.Types.OrElse where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 608.2d's "or": the sibling clauses this one is exclusive with, and WHO
-- announces which of the group happens. Parun.Types.Clause.orElse is where it
-- rides; that field's haddock says why the group is named by CR 608.2e's ordinal
-- rather than by nesting one clause inside the other.
--
-- The chooser rides the rider for Parun.Types.Optionality's reason: a clause
-- printing no either-or has nobody to name, and a Clause field would admit that
-- pairing.
data OrElse = MkOrElse
  { -- | The other members of the group, each of which must name the rest
    -- back; Parun.CardSpec's cardBranchesAreAsymmetric holds the corpus to it.
    -- One for Twiddle's pair, two for Shifting Ceratops's "your choice of reach,
    -- trample, or haste".
    siblings :: Set.Set ClauseIndex.ClauseIndex,
    -- | CR 608.2d: WHO announces the branch -- the resolving controller for
    -- Twiddle (CR 405.4), the whole table in CR 101.4's order for Worms of the
    -- Earth's "any player". Relative You is the value the codec elides.
    --
    -- The players who announced THIS branch are the only ones its clause's own
    -- CR 603.5 "may" and CR 118.12 gate are offered to
    -- (Parun.Engine.Resolve.chosenBranch); Binding.facingPlayers binds them for
    -- the branch's instructions (The Pit).
    --
    -- Where every branch carries a decline of its own put to this same
    -- reference, the announcement offers "neither" too and commits the seats
    -- that took a branch, so the rider is not asked again (CR 101.4, 608.2d);
    -- Parun.ResolveSpec's "CR 608.2d a seat that announced the damage is held
    -- to it" proves it.
    --
    -- Every member of a group must name the SAME chooser, the announcement
    -- being made once at whichever branch the resolution reaches first;
    -- Parun.CardSpec holds the corpus to that.
    chooser :: PlayerRef.PlayerRef,
    -- | CR 701.55a: this pair is a VILLAINOUS CHOICE, whose chooser may choose
    -- an impossible option (CR 701.55b's exception to CR 608.2d), so neither
    -- branch is filtered through clauseIsImpossible. data/scenarios/resolve's
    -- "CR 701.55b Great Intelligence's Plan still offers the discard to an
    -- empty-handed opponent" proves it.
    --
    -- A pair carrying it is chosen AND performed one player at a time (CR
    -- 701.55d's exception to CR 608.2e) by Parun.Engine.Resolve.villainousPass,
    -- never by chosenBranch, and the seat whose option is running is bound
    -- under Binding.facingPlayers. Parun.ResolveSpec's "CR 701.55d two
    -- opponents each taking The Dalek Emperor's token limb make two tokens"
    -- proves it.
    --
    -- Every member of a group must agree on it.
    villainous :: Bool,
    -- | Whether the chooser announces the branch or randomness draws it, among
    -- the branches CR 608.2d leaves on offer (Master of the Wild Hunt Avatar's
    -- "a 2/2 Wolf, ... or a 4/4 Rhino with trample, chosen at random"). At
    -- random nobody chooses, and the drawn branches run for the chooser's seats
    -- as a forced branch does. Every member of a group must agree on it, for
    -- `siblings`' reason.
    selection :: CardSelection.CardSelection,
    -- | How many DISTINCT branches of the group happen: one for CR 608.2d's
    -- "or", two for Akroma, Angel of Wrath Avatar's "two abilities chosen at
    -- random from among". Every member of a group must agree on it.
    --
    -- Unprinted: more than one branch by choice, more than the group holds, a
    -- random villainous choice, or a random group naming a chooser;
    -- Parun.CardSpec's cardBranchesAreAsymmetric keeps all four out of card data.
    count :: Natural.Natural,
    -- | CR 608.2f: the whole choice made and performed once for each member of a
    -- slot, `chooser` read with that member bound; Nothing where it is made
    -- once. Every member of a group must agree on it. Proved by the scenario
    -- hunted-by-the-family-is-faced-once-for-each-creature.
    --
    -- Unprinted: a loop over a choice that isn't villainous;
    -- Parun.CardSpec's cardBranchesAreAsymmetric keeps it out of card data.
    forEach :: Maybe OrElseLoop.OrElseLoop
  }
  deriving (Eq, Ord, Show)
