{-# LANGUAGE Safe #-}

module Parun.Types.ForbiddenAct where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.ForbiddenCausing as ForbiddenCausing
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind

-- | What Parun.Types.PlayerEffect's Cant arm says a player can't do (CR 101.2),
-- asked of the player ahead of the act by Parun.Engine.PlayerEffect.
data ForbiddenAct
  = -- | CR 119.7: gaining life, asked AHEAD of the proposal and so no replacement.
    --
    -- (cr-119-7-bob-s-giant-cindermaw-stops-alice-gaining-anything)
    GainLife
  | -- | CR 119.8 / CR 120.3a: losing life for this cause, or for any where Nothing.
    --
    -- Damage is still DEALT to such a player, and a pay-life cost is unpayable
    -- (cr-119-8-alice-s-platinum-emperion-*,
    -- data\/scenarios\/archon-of-coronation-*).
    LoseLife (Maybe LifeLossCause.LifeLossCause)
  | -- | CR 101.2: doing it more than this many times each turn; Draw at 0 bars drawing (CR 121.3).
    --
    -- (data\/scenarios\/cant-draw, data\/scenarios\/dungeon)
    MoreThanEachTurn LimitedAct.LimitedAct Natural.Natural
  | -- | CR 601.2h / 602.2b: paying this toward a spell, or this kind of ability (any if Nothing).
    --
    -- (data\/scenarios\/cant-pay-life,
    -- data\/scenarios\/yasharn-implacable-earth)
    PayToCastOrActivate ForbiddenPayment.ForbiddenPayment (Maybe AbilityKind.AbilityKind)
  | -- | CR 726.1 / 101.2: becoming the monarch.
    BecomeMonarch
  | -- | CR 122.1 / 101.2: removing counters of this kind from a player, themselves or another.
    --
    -- (docs/decisions/who-quest-compleated-beast-keeps-from-removing-poison-counters.md)
    RemovePlayerCounters PlayerCounterKind.PlayerCounterKind
  | -- | CR 732.1 / 101.2: the game becoming this, whichever player the effect reaches.
    BecomeDaytime Daytime.Daytime
  | -- | CR 700.13 / 101.2: choosing, on the way onto the stack, a target that would make it a crime.
    CommitCrime
  | -- | CR 118.9 / 601.2b: casting a spell for an alternative cost, no mana at all being one.
    CastForAlternativeCost
  | -- | CR 609.1 / 101.2: performing the act because a spell or ability the payload names says to.
    CausedTo ForbiddenCausing.ForbiddenCausing
  | -- | CR 509.1b: blocking with more than this many creatures in one declaration.
    BlockWithMoreThan Natural.Natural
  deriving (Eq, Ord, Show)
