{-# LANGUAGE Safe #-}

module Parun.Types.WhenSpent where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 106.6: a delayed triggered ability (CR 603.7a) that triggers when the
-- mana is spent to cast a spell or to activate an ability.
--
-- `ability` names one of Parun.Types.Face.delayedAbilities, whose effects read
-- "that spell" as Parun.Engine.Binding.castSpell and "that ability" as
-- thatAbility.
data WhenSpent = MkWhenSpent
  { -- | Which spells spending the mana to cast fires it, matched as one becomes cast (CR 601.2i).
    casts :: Filter.Filter Keyword.Keyword,
    -- | CR 602.2b: whether spending the mana to activate an ability, of any source, fires it too.
    activations :: Bool,
    -- | CR 109.5: who has to spend the mana, relative to the ability's controller.
    spender :: PlayerRelation.PlayerRelation,
    ability :: AbilityName.AbilityName,
    -- | CR 603.7b: the stated duration, from the mana's production; Nothing is as long as the mana.
    duration :: Maybe Duration.Duration
  }
  deriving (Eq, Ord, Show)
