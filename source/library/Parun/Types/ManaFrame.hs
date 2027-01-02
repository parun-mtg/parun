{-# LANGUAGE Safe #-}

module Parun.Types.ManaFrame where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 106.3 / 119.3: what one spell or ability has done so far that
-- ProductionTag.CostLife asks about. Parun.Engine.Mana.producing opens and
-- closes it.
data ManaFrame = MkManaFrame
  { -- | The players who have lost life to it, its cost included.
    lostLife :: !(Set.Set PlayerId.PlayerId),
    -- | The mana it has added, by whose pool.
    added :: !(Seq.Seq (PlayerId.PlayerId, ManaUnit.ManaUnit))
  }
  deriving (Eq, Ord, Show)

empty :: ManaFrame
empty = MkManaFrame Set.empty Seq.empty
