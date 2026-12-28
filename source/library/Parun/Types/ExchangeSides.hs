{-# LANGUAGE Safe #-}

module Parun.Types.ExchangeSides where

import qualified Parun.Types.SlotName as SlotName

-- | Which two players an exchange runs between (CR 701.12a, CR 701.12c). Read
-- by Parun.Types.LifeExchange.
--
-- Its own sum rather than a pair of PlayerRefs: a PlayerRef may name every
-- player at once, and the two sides of "two target players" come out of ONE
-- instance of the word "target" (CR 601.2c).
--
-- Which shape is DATA rather than inferred from how many recipients the slot
-- holds: a Mirror Universe whose one target had gone illegal would otherwise
-- read as an unfillable Soul Conduit instead of as CR 701.12a's incomplete
-- exchange.
data ExchangeSides
  = -- | Mirror Universe's "exchange life totals with target opponent": the
    -- unstated "you" of CR 109.5 and the one player the slot names.
    WithController SlotName.SlotName
  | -- | Soul Conduit's "two target players exchange life totals": both sides come
    -- out of the one slot, whose count is exactly two (CR 601.2c, which also
    -- makes them distinct -- the same target cannot be chosen twice for one
    -- instance of the word). The controller is a side only if named as one.
    BetweenTargets SlotName.SlotName
  deriving (Eq, Ord, Show)
