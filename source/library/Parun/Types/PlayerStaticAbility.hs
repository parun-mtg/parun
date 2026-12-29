{-# LANGUAGE Safe #-}

module Parun.Types.PlayerStaticAbility where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Zone as Zone

-- | A card's printed player/rules-modifying static ability (CR 604.1/604.2),
-- the player-axis sibling of Parun.Types.StaticAbility. Gathered LIVE from
-- every battlefield permanent by Parun.Engine.PlayerEffect.applying on every
-- read, never captured. Null Chamber states two, because CR 305.1 makes
-- playing a land a special action.
data PlayerStaticAbility = MkPlayerStaticAbility
  { scope :: PlayerScope.PlayerScope,
    -- | The ability's "as long as" clause -- Paladin Class' "during your turn"
    -- -- or Nothing for an ability that functions unconditionally. Re-asked
    -- on every read rather than latched.
    --
    -- Evaluated against the SOURCE permanent and from its controller's
    -- perspective (CR 109.5). The affected player is PlayerRef.Candidate,
    -- asked once per player in scope (Angelic Arbiter).
    -- Parun.Engine.PlayerEffect gathers these rows AFTER the seven layers (CR
    -- 613.10/613.11), so the clause reads the finished projection.
    condition :: Maybe Condition.Condition,
    -- | CR 113.6b: the zones the ability's own text says it functions from
    -- (The Ur-Sphinx's eminence): empty leaves CR 113.6's default standing,
    -- and a stated set replaces it.
    --
    -- Unprinted: any zone but the battlefield, the command zone and the stack.
    -- Parun.Codec.PlayerStaticAbility refuses it.
    functionsFrom :: Set.Set Zone.Zone,
    -- | CR 116.2d: the name this face gives the ability, so its own
    -- SpecialAction.IgnoreThisUntilEndOfTurn can say WHICH effect a payment
    -- ignores, joined to the grant by a dataflow lint in
    -- Parun.AbilitySlotLintSpec.
    --
    -- Damping Engine's one sentence declares two of these rows and both carry
    -- the SAME name, which makes one payment cover both. A CR 613.1f
    -- Modification.LoseNamedAbility reads it too (Synthetic Hushed Warden).
    name :: Maybe AbilityName.AbilityName,
    effect :: PlayerEffect.PlayerEffect
  }
  deriving (Eq, Ord, Show)
