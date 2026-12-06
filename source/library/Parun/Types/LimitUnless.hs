{-# LANGUAGE Safe #-}

module Parun.Types.LimitUnless where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Quantity as Quantity

-- | A SIZE BOUND on how many creatures may be declared as blockers, the
-- attackers it is counted against, and CR 509.1b's "unless" gate. The bound
-- names no blocker, which is why the key is @limit@ rather than @affected@.

-- CombatRestriction's CantBlockMoreThan alone. It was shared with
-- CantAttackMoreThan until that one grew Parun.Types.AttackLimitUnless's
-- `defenders`, which is the field this record's own note said would split them.
data LimitUnless = MkLimitUnless
  { -- | The bound, read live for the source with the declaring player as CR
    -- 509.1a's defending player: a printed number (Charging Rhino), or
    -- Tromokratis' "all creatures defending player controls", which is "except
    -- by that many or more of them" counted over `counting`. A negative or
    -- unanswerable bound reads as 0.
    limit :: Quantity.Quantity,
    -- | How a nonzero count of blockers must compare to the limit: AtMost is
    -- Charging Rhino's "can't be blocked by more than one creature", AtLeast
    -- Phyrexian Colossus' "can't be blocked except by three or more creatures".
    -- Blocking with none is never refused (CR 509.1c's Example). Elided at AtMost.
    comparison :: Comparison.Comparison,
    -- | Nothing is the bound on the WHOLE declaration (Silent Arbiter), Just the
    -- bound on the creatures blocking EACH attacker it names, counted per
    -- attacker (Charging Rhino's "can't be blocked by more than one
    -- creature"). Parun.Types.AttackLimitUnless's `defenders` on this side.
    -- Elided rather than written null.
    attackers :: Maybe Affected.Affected,
    -- | Nothing counts every creature blocking, Just only the blockers it
    -- matches, read like `limit` (Tromokratis' "creatures defending player
    -- controls", since CR 805.10d lets a teammate's creatures block too).
    -- Blocking with none is still never refused. Elided rather than written null.
    counting :: Maybe Affected.Affected,
    -- | Nothing is the unconditional restriction. Elided rather than written
    -- null.
    unless :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
