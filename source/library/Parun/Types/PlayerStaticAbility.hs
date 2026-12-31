{-# LANGUAGE Safe #-}

module Parun.Types.PlayerStaticAbility where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Zone as Zone

-- | CR 604.1/604.2: a card's printed player/rules-modifying static ability, the
-- player-axis sibling of Parun.Types.StaticAbility. Gathered LIVE from every
-- battlefield permanent by Parun.Engine.PlayerEffect.applying on every read,
-- never captured.
data PlayerStaticAbility = MkPlayerStaticAbility
  { scope :: PlayerScope.PlayerScope,
    -- | The ability's "as long as" clause, re-asked on every read; Nothing is unconditional.
    --
    -- Evaluated against the SOURCE permanent, from its controller's perspective
    -- (CR 109.5). The affected player is PlayerRef.Candidate, asked once per
    -- player in scope. The rows are gathered after the seven layers
    -- (CR 613.10/613.11), so it reads the finished projection.
    condition :: Maybe Condition.Condition,
    -- | CR 113.6b: the zones the ability says it functions from; empty is CR 113.6's default.
    --
    -- In a library only its top card's functions. Unprinted: any zone but the
    -- battlefield, the command zone, a library and the stack.
    -- Parun.Codec.PlayerStaticAbility refuses it.
    functionsFrom :: Set.Set Zone.Zone,
    -- | CR 116.2d: the name by which SpecialAction.IgnoreThisUntilEndOfTurn says WHICH effect.
    --
    -- Damping Engine's one sentence declares two rows, both under the SAME
    -- name, so that one payment covers both. A CR 613.1f
    -- Modification.LoseNamedAbility reads it too.
    name :: Maybe AbilityName.AbilityName,
    effect :: PlayerEffect.PlayerEffect
  }
  deriving (Eq, Ord, Show)
