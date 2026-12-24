{-# LANGUAGE Safe #-}

module Parun.Types.Activations where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Claim as Claim
import qualified Parun.Types.CounterClaim as CounterClaim
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.NeededAt as NeededAt
import qualified Parun.Types.ObjectId as ObjectId

-- | What a payment could get out of ONE mana ability: how many times over it
-- could activate it right now, and what each of those activations spends.
-- Parun.Engine.Cost.manaActivations is the answer; Parun.Engine.Mana's supply
-- model is the reader.
--
-- CR 118.3 and CR 118.10 are why the resources ride along rather than the count going
-- alone. A count is a fact about one source asked by itself, and the supply model
-- has to add several of them up: two sources whose costs each sacrifice a
-- creature both answer 1 beside one creature, and two whose costs each pay 3 life
-- both answer 2 at 6 life. What stops either pair being counted twice over is
-- the claims, the life, the energy and the counters.
--
-- The claims, the life, the energy and the counters taken are ONE activation's,
-- unscaled, whatever the count -- the reader multiplies by however many it takes.
data Activations = MkActivations
  { -- | CR 118.3: how many times in a row this player could pay the cost.
    times :: Natural.Natural,
    -- | What one activation spends out of a pool of objects, on whichever axis it
    -- spends it (Parun.Types.ClaimAxis): CR 701.21a's sacrifice, a discard, an
    -- exile from a graveyard, or the untapped-ness a tapping cost takes.
    claims :: [Claim.Claim],
    -- | CR 119.4: the life one activation pays.
    life :: Natural.Natural,
    -- | CR 119.3: the life the ability's own effects take from its player as one
    -- activation resolves (Ancient Tomb), which the supply model reads only
    -- where a payment spends life (Parun.Engine.Mana.sourceTold).
    harms :: Natural.Natural,
    -- | CR 107.14: the energy one activation pays.
    energy :: Natural.Natural,
    -- | CR 118.3: the counters one activation removes.
    takes :: [CounterClaim.CounterClaim Keyword.Keyword],
    -- | CR 601.2f / 602.2b: every total one activation's mana part could come
    -- to, the payer choosing among them (CR 118.7e).
    charges :: [ManaCost.ManaCost],
    -- | CR 601.2f: the same where this is the activation a reduction of only the
    -- nth in a turn reaches (Tezzeret, Betrayer of Flesh), which one activation
    -- of a payment can be; empty where no such reduction changes the total.
    chargesNext :: [ManaCost.ManaCost],
    -- | CR 107.3a: the counters this activation, at the X it announces, takes
    -- off its source; 0 for a cost fixing its own number, which `times` counts.
    counters :: Natural.Natural,
    -- | CR 118.3: the counters the source carries for every activation taking
    -- `counters` to share; 0 where that is 0.
    carried :: Natural.Natural,
    -- | CR 118.3: whether a part of the cost can't be paid once the source has
    -- left its zone; False where the cost itself moves the source, which
    -- `claims` holds.
    rooted :: Bool,
    -- | CR 107.6: whether the cost untaps the source.
    untaps :: Bool,
    -- | CR 118.3: `times`, were every permanent its cost taps or untaps turned
    -- back after each activation.
    turned :: Natural.Natural,
    -- | The permanents whose cost change these totals count, or whose triggered
    -- mana ability or replacement this yield does, each with when it has to be
    -- there still; empty but where another mana ability could take one.
    needs :: Set.Set (ObjectId.ObjectId, NeededAt.NeededAt)
  }
  deriving (Eq, Ord, Show)
