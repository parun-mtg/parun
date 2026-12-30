{-# LANGUAGE Safe #-}

module Parun.Types.ManaPayment where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough

-- | CR 601.2h: what paid a cost's mana, and the terms it was spent under, which
-- paying the cost's other parts can change on the board.
--
-- No codec: a payment in flight is never serialised.
data ManaPayment = MkManaPayment
  { -- | The mana the payer's pool gave up.
    units :: [ManaUnit.ManaUnit],
    -- | What it paid, less another player's mana (CR 702.132a), substitutes (CR 702.51a) and life.
    cost :: ManaCost.ManaCost,
    -- | The payment's own permission (CR 118.14), over `cost`.
    spending :: ManaSpending.ManaSpending,
    -- | The payer's CR 609.4b clauses.
    clauses :: [SpendManaAsThough.SpendManaAsThough]
  }
