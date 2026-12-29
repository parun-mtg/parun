{-# LANGUAGE Safe #-}

module Parun.Types.Fight where

import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.14a: the payload of Parun.Types.Effect's Fight arm. `first` and
-- `second` name the card's two clauses, not a sequence: the damage is
-- simultaneous. A slot need not be a TARGET slot: Nightfall Predator names CR
-- 113.7's reserved `self` in one, which is also how the two can name ONE
-- permanent (CR 701.14c).
--
-- One slot named as both is that slot's two creatures fighting each other
-- (Rivals' Duel); with either gone, neither fights (CR 701.14b). Proved by
-- data/scenarios/rivals-duel-fights-an-elf-and-a-goblin.json and
-- data/scenarios/rivals-duel-deals-no-damage-to-or-by-a-lone-survivor.json.
-- Parun.EffectLintSpec's "no card fights one slot as both creatures but a
-- plural target slot" keeps the shape on a target slot.
data Fight = MkFight
  { first :: SlotName.SlotName,
    second :: SlotName.SlotName,
    -- | CR 301.5a / 303.4b / 608.2h: which object `first` names, its slot's own
    -- or the permanent that one is attached to as the fight happens (Novel
    -- Nunchaku's "equipped creature fights"). The codec omits
    -- Hop.Itself.
    hop :: Hop.Hop,
    -- | Where to record the excess damage (CR 120.10) dealt to `second`'s
    -- creature: Parun.Types.DealDamage's `excessTally`, for a fight.
    -- data/scenarios/the-last-agni-kai-adds-red-mana-for-the-excess-and-keeps-it.json
    -- proves it.
    excessTally :: Maybe SlotName.SlotName,
    -- | CR 701.14a / 608.2d: each slot names a group, and the resolving
    -- controller pairs each member of the smaller with a different member of
    -- the other, every pair fighting at once (Ezuri's Predation's "each of
    -- those tokens fights a different one of those creatures"). The codec
    -- omits False. data/scenarios/ezuris-predation-pairs-each-beast-with-a-different-opponents-creature.json
    -- proves it, and the Doubling Season scenario beside it the extras.
    paired :: Bool
  }
  deriving (Eq, Ord, Show)
