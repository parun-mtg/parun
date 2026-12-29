{-# LANGUAGE Safe #-}

module Parun.Types.Payment where

import qualified Data.Map.Strict as Strict
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.SlotName as SlotName

-- | Whether a cost was paid. CR 601.2h allows no partial payments, so the
-- answer is two-valued. Runtime-only: a Payment is never card data and never
-- serialized.
--
-- Unpaid unwinds the whole ACTION: Parun.Engine.Cost.pay puts back the state
-- the caller says the action began in, so a caller never has to unwind a
-- partial payment or its own announcement. It is not a complete no-op: CR 734.1
-- leaves the payer the mana abilities they activated in the CR 605.3a window
-- (Cost.reverseIllegal).
--
-- Paid carries the slots the payment BOUND (Parun.Engine.Binding.setPaid): CR
-- 608.2h's "the sacrificed creature" (Jarad, Golgari Lich Lord), or an amount
-- (Ooze Flux). Empty for every component that binds nothing.
data Payment
  = Paid (Strict.Map SlotName.SlotName Binding.Binding)
  | Unpaid
  deriving (Eq, Ord, Show)
