{-# LANGUAGE Safe #-}

module Parun.Types.Uses where

-- | CR 614.3: floating replacement and prevention effects "last until they're
-- used up or their duration has expired". Once is CR 701.19a's and CR 615.8's
-- "the next time".
--
-- CR 615.7's prevent-the-next-N shield rides Unlimited and carries its
-- remaining amount on the rewrite (Parun.Types.DamageRewrite.PreventNext),
-- because it counts damage while this type counts applications.
data Uses
  = Unlimited
  | Once
  deriving (Bounded, Enum, Eq, Ord, Show)
