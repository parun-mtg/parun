{-# LANGUAGE Safe #-}

module Parun.Types.ManaR where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaProducer as ManaProducer
import qualified Parun.Types.ManaScale as ManaScale
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The producing object a row watches (CR 106.12b), the type it produces
-- instead (Nothing keeps it), and the amount. `atLeast` is the least amount the
-- row applies to, `player` the controller of the ability or spell producing
-- (CR 109.5, 113.8), `which` the units `produces` retypes, and `everyone`
-- whether every player adds the mana instead of the one who would (CR 614.1a).
data ManaR = MkManaR
  { matching :: Filter.Filter Keyword.Keyword,
    produces :: Maybe ManaInstead.ManaInstead,
    amount :: ManaScale.ManaScale,
    atLeast :: Maybe Natural.Natural,
    producer :: ManaProducer.ManaProducer,
    player :: PlayerRelation.PlayerRelation,
    which :: ManaFilter.ManaFilter,
    everyone :: Bool
  }
  deriving (Eq, Ord, Show)
