{-# LANGUAGE Safe #-}

module Parun.Types.CarryOver where

-- | CR 400.7a / CR 400.7c: whether the object arriving from this zone change
-- is the permanent a permanent SPELL became, and so keeps the effects that
-- changed the spell's characteristics or controller and the prevention
-- effects that watched it as a source of damage. CR 400.7's default is the
-- opposite.
--
-- Carried is Parun.Engine.Stack's two permanent-spell branches and nothing
-- else. Alchemy's "perpetually" does not come through here
-- (Parun.Engine.Event.Carry.perpetuate).
--
-- CR 400.7b rides Carried where a permission's rider granted the ability,
-- stored as the spell is cast (Parun.Engine.Event.Leave.permissionRiders), and
-- where another object's static ability granted it, stored just before the
-- move (Parun.Engine.Stack.carryGrants) or as the spell is cast
-- (Parun.Engine.Event.Leave.castForGrant, CR 611.3d).
--
-- CR 400.7g's carriers are Parun.Engine.Cast.keywordsBefore and
-- Parun.Types.Object.castGrants; neither comes through here.
data CarryOver
  = Carried
  | -- | CR 400.7i / 614.1d: a land play, carrying only the entry rows naming the land.
    Played
  | NotCarried
  deriving (Eq, Ord, Show)
