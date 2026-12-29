{-# LANGUAGE Safe #-}

module Parun.Types.Mode where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot

-- | CR 700.2: one mode of a modal spell or ability; a non-modal payload is a
-- single Mode. `clauses` is a Seq: CR 608.2c resolves in written order, and
-- duplicates are allowed. `targetSlots` is per-mode: CR 601.2c/700.2c fill
-- only the CHOSEN mode's slots. Parametric in `card` like Effect (a concrete
-- Effect Card would cycle with Card).
--
-- The MODE is the unit fixed as the spell is CAST (CR 601.2b, 601.2c) and the
-- CLAUSE the unit decided as the effect is APPLIED (CR 608.2d), so CR 603.5's
-- printed "may" and CR 118.12a's "unless [a player] pays" live on the clause.
data Mode card ability = MkMode
  { clauses :: Seq.Seq (Clause.Clause card ability),
    targetSlots :: Map.Map SlotName.SlotName TargetSlot.TargetSlot
  }
  deriving (Eq, Ord, Show)

-- Every effect this mode holds, in printed order (CR 608.2c), with the clause
-- boundaries dropped. For the readers that legitimately want the flat list: the
-- static analyses (the slot lints, CR 612's text rewriting) ask what the mode
-- SAYS, and a clause boundary is a resolution-time question they never pose.
allEffects :: Mode card ability -> Seq.Seq (Effect.Effect card ability)
allEffects = foldMap Clause.effects . clauses
