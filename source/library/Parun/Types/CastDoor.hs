{-# LANGUAGE Safe #-}

module Parun.Types.CastDoor where

import qualified Parun.Types.OfferedCast as OfferedCast

-- | CR 601.3: what lets a player begin the cast Parun.Engine.Cast.castSpellWith
-- makes. Only @InWindow@ is timed: neither CR 601.3b's narrowing nor its CR
-- 601.2e re-check reaches the other two.
data CastDoor
  = -- | CR 117.1a: the caster has priority, in a window the spell may be cast in.
    InWindow
  | -- | CR 601.3: a permission to cast while searching a library (Panglacial Wurm).
    WhileSearching
  | -- | CR 608.2g: a resolving effect offers or instructs the cast.
    Offered OfferedCast.OfferedCast
