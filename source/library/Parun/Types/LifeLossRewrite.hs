{-# LANGUAGE Safe #-}

module Parun.Types.LifeLossRewrite where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Scaling as Scaling

-- | CR 614.1a: how a replacement rewrites a would-lose-life event.
data LifeLossRewrite effect
  = -- | The loss is cut to leave this total; a player already below it loses it all (Worship).
    LeaveAtLeast Natural.Natural
  | -- | The loss is resized, and may grow (Bloodletter of Aclazotz).
    Scaled Scaling.Scaling
  | -- | CR 614.6: you exile that many cards from the top of your library instead of losing life.
    --
    -- The library-size gate is in Parun.Engine.Replacement.breaches: no
    -- condition can see the proposed amount.
    ExileFromTopOfYourLibrary
  | -- | CR 614.6: the player gains that much instead, which a Parun.Types.LifeGainR row resizes.
    GainInstead
  | -- | CR 701.27a / 119.5: turn the source, set its controller's life to this, losing if unturned.
    TransformSourceOrLose Natural.Natural
  | -- | CR 614.6: these effects run instead, or the second where the first can't be (CR 118.12).
    --
    -- As Parun.Types.DamageRewrite's RunEffects.
    RunEffects (Seq.Seq effect) (Seq.Seq effect)
  deriving (Eq, Ord, Show)
