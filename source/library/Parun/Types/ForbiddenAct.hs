{-# LANGUAGE Safe #-}

module Parun.Types.ForbiddenAct where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ForbiddenCausing as ForbiddenCausing
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LimitedAct as LimitedAct

-- | What Parun.Types.PlayerEffect's Cant arm says a player can't do (CR 101.2):
-- the restrictions that name an act, and at most who may not cause it, each
-- asked of the player ahead of the act by Parun.Engine.PlayerEffect.
data ForbiddenAct
  = -- | CR 119.7 / Giant Cindermaw, Platinum Emperion.
    --
    -- A STATIC restriction rather than a replacement, which is why
    -- Parun.Engine.Event.Propose.resolveLifeGain consults it AHEAD of the proposal;
    -- the scenario cr-119-7-bob-s-giant-cindermaw-stops-alice-gaining-anything
    -- proves it.
    GainLife
  | -- | CR 119.8 / Platinum Emperion; CR 120.3a / Archon of Coronation: losing
    -- life for this cause, or for any where Nothing.
    --
    -- Damage is still DEALT to such a player -- CR 120.3a's RESULT is what does
    -- not happen -- and CR 119.8's last sentence makes a pay-life cost
    -- unpayable. The scenarios
    -- cr-119-8-alice-s-platinum-emperion-takes-the-3-damage-without-the-3-life and
    -- cr-119-8-alice-s-platinum-emperion-makes-greed-s-cost-unpayable prove the
    -- two, and data\/scenarios\/archon-of-coronation-* prove one cause's.
    LoseLife (Maybe LifeLossCause.LifeLossCause)
  | -- | CR 101.2 / Spirit of the Labyrinth, Keen-Eared Sentry: doing the act
    -- more than this many times each turn; Draw at 0 is Mornsong Aria's "can't
    -- draw cards" (CR 121.3).
    --
    -- data\/scenarios\/cant-draw proves the draw step's draw, an effect's, a
    -- replaced one, an offered one and the limit's; data\/scenarios\/dungeon's
    -- Keen-Eared Sentry scenarios prove Venture's.
    MoreThanEachTurn LimitedAct.LimitedAct Natural.Natural
  | -- | CR 601.2h / 602.2b / Karn's Sylex, Yasharn, Implacable Earth: making
    -- this payment toward the cost of a spell, or of an activated ability of
    -- this kind (every kind where Nothing).
    --
    -- The scenarios under data\/scenarios\/cant-pay-life prove Karn's Sylex's;
    -- data\/scenarios\/yasharn-implacable-earth prove Yasharn's.
    PayToCastOrActivate ForbiddenPayment.ForbiddenPayment (Maybe AbilityKind.AbilityKind)
  | -- | CR 726.1 / 101.2 / Jared Carthalion, True Heir.
    BecomeMonarch
  | -- | CR 609.1 / 101.2 / Tamiyo, Collector of Tales; The Master, Multiplied:
    -- being caused to perform the act by a spell or ability the payload names.
    CausedTo ForbiddenCausing.ForbiddenCausing
  | -- | CR 509.1b / Mirri, Weatherlight Duelist: blocking with more than this
    -- many creatures in one declaration (Parun.Engine.CombatRestriction.playerBlockLimit).
    BlockWithMoreThan Natural.Natural
  deriving (Eq, Ord, Show)
