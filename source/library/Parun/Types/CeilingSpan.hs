{-# LANGUAGE Safe #-}

module Parun.Types.CeilingSpan where

-- | What one source's damage at one time shares a
-- Parun.Types.DamageRewrite.PreventUpTo ceiling across (CR 615.10, 702.64b). Not a Bool.
data CeilingSpan
  = -- | Each recipient its own ceiling: Hedron-Field Purists' "to you or a creature you control".
    EachRecipient
  | -- | One ceiling over every recipient, divided by the shielded side: Cover of Winter's "to you and/or one or more creatures you control" (its rulings).
    AcrossRecipients
  deriving (Bounded, Enum, Eq, Ord, Show)
