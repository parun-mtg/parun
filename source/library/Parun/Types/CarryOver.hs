{-# LANGUAGE Safe #-}

module Parun.Types.CarryOver where

-- | CR 400.7a / CR 400.7c: whether the object arriving from this zone change is
-- the permanent a permanent SPELL became, and so keeps the effects that changed
-- that spell or watched it as a source of damage. CR 400.7's default is the
-- opposite.
--
-- Carried is Parun.Engine.Stack's two permanent-spell branches and nothing
-- else. Alchemy's "perpetually" and CR 400.7g's carriers do not come through
-- here.
--
-- CR 400.7b rides Carried, its granted abilities stored by permissionRiders and
-- castForGrant (Parun.Engine.Event.Leave) and Parun.Engine.Stack.carryGrants.
data CarryOver
  = Carried
  | -- | CR 400.7i / 614.1d: a land play, carrying only the entry rows naming the land.
    Played
  | -- | CR 707.2: Played, of a card played as a copy of a land, whose stamp goes with it.
    PlayedAsCopy
  | NotCarried
  deriving (Eq, Ord, Show)
