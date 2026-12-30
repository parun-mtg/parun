{-# LANGUAGE Safe #-}

module Parun.Types.ManaActivation where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ObjectId as ObjectId

-- | One mana ability a payer activated in a CR 605.3a mana window, as CR 734.1 offers it back.
--
-- No codec: a payment in flight is never serialised.
data ManaActivation = MkManaActivation
  { -- | Its source, or every source of re-based activations that could not be told apart.
    sources :: NonEmpty.NonEmpty ObjectId.ObjectId,
    -- | What its cost took from the payer's pool (CR 602.2b); a group's, only from outside it.
    spent :: [ManaUnit.ManaUnit],
    -- | What it and its triggers added to the pool (CR 106.4); a group's, less its members' costs.
    added :: [ManaUnit.ManaUnit],
    -- | Whether CR 734.1 offers it back: False for a CR 116.2c special action, no mana ability.
    reversible :: Bool
  }
