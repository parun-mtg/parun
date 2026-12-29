{-# LANGUAGE Safe #-}

module Parun.Types.BlockCost where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature

-- | CR 509.1b / CR 509.1d: one printed COST TO BLOCK (Oppressive Rays), which
-- CR 509.1b classifies as a RESTRICTION and CR 509.1c makes optional to pay.
-- Parun.Types.AttackCost's blocking twin, whose header argues the choice of
-- carrier.
--
-- The "YOU" is the BLOCKER's controller and not the source's: Oppressive Rays
-- says "its controller pays", and CR 509.1a makes every chosen creature one the
-- defending player controls.
--
-- No `scope` field: CR 509.1d totals over the CHOSEN CREATURES. What a blocker
-- is assigned to block can still decide whether its cost is owed at all
-- (Hipparion), which is `attackers` below.
--
-- A resolution installs one for a duration through Parun.Types.PlayerEffect's
-- CostToBlock (War Cadence), over the player whose creatures it taxes; its
-- "you" is then the row's controller.
--
-- Gathered LIVE from the battlefield on every read, except that
-- Parun.Engine.Combat computes the total once from the finished declaration (CR
-- 509.1d's "locked in").
data BlockCost = MkBlockCost
  { -- | Which creatures the cost is on -- Oppressive Rays' "enchanted creature".
    -- An Affected, and not a bare Filter, for the reason
    -- Parun.Types.AttackCost's field is one: the set is re-derived every time it
    -- is asked, so a creature the Aura stops enchanting stops being taxed.
    subject :: Affected.Affected,
    -- | CR 509.1d: what ONE taxed blocker costs (Oppressive Rays' {3}), charged
    -- once per taxed creature CHOSEN as a blocker, however many attackers it
    -- was assigned to. A whole cost and not only mana. CR 509.1e's window and
    -- CR 509.1f's payment are Parun.Engine.Cost.payToll.
    perBlocker :: PerCreature.PerCreature,
    -- | Which attackers blocking costs this -- Hipparion's "creatures with power
    -- 3 or greater" (CR 509.1b); Nothing taxes every block. Owed once, by
    -- `perBlocker`'s unit, when any attacker the creature is chosen to block
    -- matches.
    attackers :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 109.5: the object `attackers` is read from -- the blocker
    -- (Counterpart, Hipparion) or the stating permanent (Source, Heat Wave's
    -- "creatures you control").
    frame :: PairwiseFrame.PairwiseFrame,
    -- | CR 611.3a's "as long as" -- Archangel of Tithes' "as long as this
    -- creature is attacking". Parun.Types.AttackCost's `while`.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
