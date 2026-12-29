{-# LANGUAGE Safe #-}

module Parun.Types.LifeLossCause where

-- | CR 120.4c / 119.3: how a life loss came about, the one grain a replacement
-- effect that watches a life total narrows by: Worship's "DAMAGE that would
-- reduce your life total" lets other loss of life through (its ruling).
--
-- Carried on Parun.Types.ProposedEvent's WouldLoseLife rather than derived from
-- it: nothing about a proposed loss says where it came from.
data LifeLossCause
  = -- | CR 120.3a: the life a damage event causes its player to lose, proposed by
    -- Parun.Engine.Damage.applyDamage at CR 120.4c's result-processing step. The
    -- DAMAGE itself is settled by then and is not what this rewrites -- which is
    -- why a lifelink source still gains its controller the whole amount dealt.
    ByDamage
  | -- | CR 119.3: the life an effect causes a player to lose -- every printing's
    -- Effect.LoseLife through Parun.Engine.Resolve, and every arm of its that arrives
    -- at a lower TOTAL (a set, CR 701.12c's exchange, CR 119.7's redistribution),
    -- rule 119.5 spelling that as the player losing "the necessary amount of
    -- life".
    ByEffect
  | -- | CR 119.4: the life a PAYMENT costs its payer
    -- (Parun.Engine.Event.Core.payLife). Apart from ByEffect because a
    -- printed clause narrows by that grain: Ashiok, Wicked Manipulator's "if
    -- you would pay life", which Parun.ReplacementSpec's Ashiok group proves.
    ByPayment
  | -- | CR 729.1a: the life rule 729.1's inherent triggered ability costs a
    -- player, "from radiation" (Parun.Engine.Rad.ability). Apart from
    -- ByEffect because a printed clause narrows by that grain, which
    -- Parun.RadSpec's Strong group proves.
    ByRadiation
  deriving (Bounded, Enum, Eq, Ord, Show)
