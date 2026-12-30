{-# LANGUAGE Safe #-}

module Parun.Types.Commitment where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Claim as Claim
import qualified Parun.Types.CounterClaim as CounterClaim
import qualified Parun.Types.Keyword as Keyword

-- | CR 118.3: what the rest of a cost already spends besides mana, which its
-- mana has to be payable alongside.
data Commitment = MkCommitment
  { -- | CR 119.4: the life.
    life :: Natural.Natural,
    -- | CR 107.14: the energy.
    energy :: Natural.Natural,
    -- | The counters removed from objects.
    counters :: [CounterClaim.CounterClaim Keyword.Keyword],
    -- | The objects spent, whether by taking them out of a zone or by tapping
    -- them (Parun.Types.ClaimAxis).
    claims :: [Claim.Claim]
  }
  deriving (Eq, Ord, Show)

-- | Both at once: every resource adds up.
instance Semigroup Commitment where
  x <> y =
    MkCommitment
      { life = life x + life y,
        energy = energy x + energy y,
        counters = counters x <> counters y,
        claims = claims x <> claims y
      }

instance Monoid Commitment where
  mempty = MkCommitment {life = 0, energy = 0, counters = [], claims = []}
