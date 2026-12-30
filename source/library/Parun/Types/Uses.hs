{-# LANGUAGE Safe #-}

module Parun.Types.Uses where

-- | CR 614.3: how often a floating replacement or prevention effect applies
-- before it is used up. Once is "the next time" (CR 701.19a, CR 615.8).
--
-- CR 615.7's prevent-the-next-N shield is Unlimited: its remaining amount is
-- damage, which Parun.Types.DamageRewrite.PreventNext carries.
data Uses
  = Unlimited
  | Once
  deriving (Bounded, Enum, Eq, Ord, Show)
