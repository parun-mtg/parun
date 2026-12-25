{-# LANGUAGE Safe #-}

module Parun.Types.WhenSpent where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 106.6's third shape as card data: a delayed triggered ability (CR 603.7a)
-- that triggers when the mana is spent to cast a spell -- Pyromancer's Goggles'
-- "When that mana is spent to cast a red instant or sorcery spell, copy that
-- spell" -- or to activate an ability (Sunken Palace). Rides
-- Parun.Types.ManaAddition beside the restriction and the rider.
--
-- The ability by NAME, Parun.Types.ArmDelayedTrigger's reason: Parun.Types.Effect
-- is first-order, so the payload lives in Parun.Types.Face.delayedAbilities and
-- this names it. Its effects read "that spell" as Parun.Engine.Binding.castSpell
-- and "that ability" as Parun.Engine.Binding.thatAbility.
data WhenSpent = MkWhenSpent
  { -- | Which spells spending the mana to cast fires it, matched against the spell
    -- as Parun.Types.ManaRider's condition is, but as it becomes cast (CR 601.2i).
    casts :: Filter.Filter Keyword.Keyword,
    -- | CR 602.2b: whether spending the mana to activate an ability, of any
    -- source, fires it too.
    activations :: Bool,
    -- | CR 109.5: who has to spend the mana, relative to the ability's
    -- controller: You for Sunken Palace's "when you spend this mana",
    -- AnyPlayer for Pyromancer's Goggles' "when that mana is spent".
    spender :: PlayerRelation.PlayerRelation,
    ability :: AbilityName.AbilityName,
    -- | CR 603.7b's stated duration, "this turn" (The Unluckiest Planeswalker),
    -- counted from the mana's production. Nothing waits as long as the mana does.
    duration :: Maybe Duration.Duration
  }
  deriving (Eq, Ord, Show)
