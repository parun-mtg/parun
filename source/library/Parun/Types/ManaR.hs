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

-- | The payload of Parun.Types.ReplacementEffect's ManaR arm: the producing
-- object (CR 106.12b's permanent "tapped for mana"), the type it produces "instead of any other
-- type" (Naked Singularity's "Plains produce {R}", Pulse of Llanowar's "mana
-- of a color of your choice"; Nothing keeps it, Mana Reflection's "that
-- mana"), and the amount (Contamination's "{B} instead of any other type and
-- amount", Mana Reflection's "twice as much"). Ritual of Subdual's ruling
-- states that nothing keeps the amount there. `atLeast` is the least amount
-- the row applies to (Damping Sphere's "tapped for two or more mana");
-- Nothing applies whatever the amount. `producer` is which production the row
-- watches, `player` the controller of the ability or spell producing (CR
-- 109.5, 113.8; Mana Reflection's "if you tap", False Dawn's "you control"),
-- and `which` the units `produces` retypes (False Dawn's "colored mana").
data ManaR = MkManaR
  { matching :: Filter.Filter Keyword.Keyword,
    produces :: Maybe ManaInstead.ManaInstead,
    amount :: ManaScale.ManaScale,
    atLeast :: Maybe Natural.Natural,
    producer :: ManaProducer.ManaProducer,
    player :: PlayerRelation.PlayerRelation,
    which :: ManaFilter.ManaFilter
  }
  deriving (Eq, Ord, Show)
