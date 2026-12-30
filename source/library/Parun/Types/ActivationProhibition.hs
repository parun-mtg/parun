{-# LANGUAGE Safe #-}

module Parun.Types.ActivationProhibition where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Keyword as Keyword

-- | CR 602.5 / CR 101.2: one printed ACTIVATION PROHIBITION -- an effect
-- saying an object's "activated abilities can't be activated", of every one
-- of them (Arrest) or of some (Realmbreaker's Grasp).
--
-- NOT a Parun.Types.Modification: CR 613.11 puts it outside the layer system,
-- and losing the ability is observably different from being unable to activate
-- it (Tsabo's Web, Parun.Types.Filter's keyword reads).
--
-- The PLAYER-scoped sentence is Parun.Types.PlayerEffect's
-- CantActivateAbilities, and the STORED counterpart Parun.Types.Prohibit with
-- the Parun.Types.ActiveObjectProhibition rows it leaves.
--
-- Gathered LIVE from the battlefield on every activation window and never
-- captured, by Parun.Engine.ActivationProhibition, the only rules module that
-- may interpret this type.
data ActivationProhibition = MkActivationProhibition
  { -- | Whose activated abilities can't be activated. An Affected, not a bare
    -- ObjectId, so the set is re-derived at every window -- the field name every
    -- sibling restriction spells, and for its reason: it names the RESTRICTED
    -- objects, never something they act on.
    affected :: Affected.Affected,
    -- | Which of the object's activated abilities it reaches (CR 605.1a's kind,
    -- CR 107.5's {T}): Realmbreaker's Grasp's "unless they're mana abilities",
    -- Serra Bestiary's "with {T} in their costs". Every one for Arrest.
    criteria :: ActivationCriteria.ActivationCriteria Keyword.Keyword,
    -- | CR 116.2d: the name this face gives the ability stating the
    -- prohibition, so that face's own SpecialAction.IgnoreThisUntilEndOfTurn
    -- can say WHICH effect a payment ignores (Volrath's Curse). A CR 613.1f
    -- Modification.LoseNamedAbility reads it too.
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
