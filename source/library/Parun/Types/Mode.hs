{-# LANGUAGE Safe #-}

module Parun.Types.Mode where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot

-- | CR 700.2: one mode of a modal spell or ability; a non-modal payload is a
-- single Mode. Only a chosen mode's `targetSlots` are filled
-- (CR 601.2c/700.2c).
--
-- The mode is fixed as the spell is cast (CR 601.2b) and the clause decided as
-- the effect is applied (CR 608.2d), so CR 603.5's "may" and CR 118.12a's
-- "unless" live on the clause.
data Mode card ability = MkMode
  { clauses :: Seq.Seq (Clause.Clause card ability),
    targetSlots :: Map.Map SlotName.SlotName TargetSlot.TargetSlot
  }
  deriving (Eq, Ord, Show)

-- Every effect this mode holds, in printed order, for static analyses alone: a
-- resolution needs the clause boundaries dropped here.
allEffects :: Mode card ability -> Seq.Seq (Effect.Effect card ability)
allEffects = foldMap Clause.effects . clauses
