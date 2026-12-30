{-# LANGUAGE Safe #-}

module Parun.Types.Fight where

import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.14a: the payload of Parun.Types.Effect's Fight arm. `first` and
-- `second` name the card's two clauses, not a sequence: the damage is
-- simultaneous. A slot need not be a target slot: one may be CR 113.7's
-- reserved `self`, which is also how the two can name one permanent
-- (CR 701.14c).
--
-- One slot named as both is that slot's two creatures fighting each other; with
-- either gone, neither fights (CR 701.14b;
-- data/scenarios/rivals-duel-fights-an-elf-and-a-goblin.json,
-- data/scenarios/rivals-duel-deals-no-damage-to-or-by-a-lone-survivor.json).
-- Parun.EffectLintSpec's "no card fights one slot" keeps the shape on a target
-- slot.
data Fight = MkFight
  { first :: SlotName.SlotName,
    second :: SlotName.SlotName,
    -- | CR 301.5a / 303.4b: the object `first` names, or what it is attached to as they fight.
    hop :: Hop.Hop,
    -- | Where to record the excess damage (CR 120.10) dealt to `second`'s creature.
    --
    -- (data/scenarios/the-last-agni-kai-adds-red-mana-for-the-excess-and-keeps-it.json)
    excessTally :: Maybe SlotName.SlotName,
    -- | CR 701.14a / 608.2d: each slot is a group; the controller pairs them to fight at once.
    --
    -- (data/scenarios/ezuris-predation-pairs-each-beast-with-a-different-opponents-creature.json)
    --
    -- (data/scenarios/ezuris-predation-under-doubling-season-leaves-the-extra-beasts-unfought.json)
    paired :: Bool
  }
  deriving (Eq, Ord, Show)
