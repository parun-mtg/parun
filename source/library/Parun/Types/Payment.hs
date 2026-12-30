{-# LANGUAGE Safe #-}

module Parun.Types.Payment where

import qualified Data.Map.Strict as Strict
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.SlotName as SlotName

-- | CR 601.2h: whether a cost was paid, partial payments being impossible.
-- Runtime-only: never card data and never serialized.
--
-- Unpaid unwinds the whole ACTION: Parun.Engine.Cost.pay puts back the state
-- the caller says the action began in, so a caller never unwinds a partial
-- payment or its own announcement. The payer keeps the mana abilities they
-- activated in the CR 605.3a window (CR 734.1, Cost.reverseIllegal).
--
-- Paid carries the slots the payment BOUND (Parun.Engine.Binding.setPaid),
-- CR 608.2h's "the sacrificed creature" or an amount. Empty when no component
-- binds.
data Payment
  = Paid (Strict.Map SlotName.SlotName Binding.Binding)
  | Unpaid
  deriving (Eq, Ord, Show)
