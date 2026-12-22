{-# LANGUAGE Safe #-}

module Parun.Types.ManaPayment where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough

-- | CR 601.2h: what paid a cost's mana, and the terms it was spent under. The
-- cost's other parts can change the board those terms were read off, so a later
-- reader takes them from here.
--
-- Deliberately no codec: a payment in flight is never serialised.
data ManaPayment = MkManaPayment
  { -- | The mana the payer's pool gave up.
    units :: [ManaUnit.ManaUnit],
    -- | The part of the total cost that mana paid: what another player's mana
    -- (CR 702.132a), a substitute (CR 702.51a) and life paid is off it.
    cost :: ManaCost.ManaCost,
    -- | The payment's own permission (CR 118.14), over `cost`.
    spending :: ManaSpending.ManaSpending,
    -- | The payer's CR 609.4b clauses.
    clauses :: [SpendManaAsThough.SpendManaAsThough]
  }
