{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Copyability where

import qualified Data.Data as Data

-- | Whether a spell or an ability can be copied (CR 707.10), CR 113.6g's second
-- half beside Parun.Types.Counterability, and on the card (or on the activated
-- ability, Parun.Types.ActivatedAbility.copyability) for the reason that type
-- gives: SELF-referential, functioning on the stack, with no layer to fold
-- through.
--
-- A field of its own and not a parameter on Counterability: each of
-- Parun.Types.Face's prohibitions gates one act at that act's site
-- (objectRestrictions, untapRestrictions, keywordCostRestrictions), and the two
-- acts' carriers differ -- countering has a conditional form (Exquisite
-- Firecraft) and two foreign carriers (Parun.Types.PlayerEffect,
-- Parun.Types.ManaRider) that copying has no producer for.
--
-- Not a Bool, for Counterability's reason: CantBeCopied names the rule at the
-- site that reads it (Parun.Engine.Resolve.Arms.Objects.copyStackObject).
data Copyability
  = -- | CR 707.10: an effect may copy the spell or ability.
    Copyable
  | -- | CR 113.6g: an effect that would copy the spell or ability creates no copy.
    CantBeCopied
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
