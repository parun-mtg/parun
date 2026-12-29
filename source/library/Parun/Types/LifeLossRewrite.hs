{-# LANGUAGE Safe #-}

module Parun.Types.LifeLossRewrite where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Scaling as Scaling

-- | CR 614.1a: how a replacement rewrites a would-lose-life event.
--
-- A type rather than a bare payload-free arm on Parun.Types.ReplacementEffect for
-- Parun.Types.UntapRewrite's reason: a replacement effect is classified by the
-- event class it intercepts AND the rewrite shape it applies.
data LifeLossRewrite
  = -- | Worship's "reduces it to 1 instead": the loss is cut back to whatever
    -- leaves the player at this total, the number the card prints. A player
    -- below it before the event is left to lose it all
    -- (Parun.Engine.Replacement.breaches).
    LeaveAtLeast Natural.Natural
  | -- | Bloodletter of Aclazotz' "they lose twice that much life instead".
    -- Unlike LeaveAtLeast, this can GROW the loss, so no caller may assume a
    -- rewrite only shrinks one.
    Scaled Scaling.Scaling
  | -- | Ashiok, Wicked Manipulator's "exile that many cards from the top of
    -- your library instead": CR 614.6's other shape, where the loss does not
    -- happen at all and a different action takes its place, for the proposed
    -- amount.
    --
    -- Its "while your library has at least that many cards in it" lives in
    -- Parun.Engine.Replacement.breaches, because no Parun.Types.Condition on
    -- the printed ability can see the PROPOSED AMOUNT.
    ExileFromTopOfYourLibrary
  | -- | Strong, the Brutish Thespian's "you gain life rather than lose life
    -- from radiation": CR 614.6's substituted action, a life GAIN of the
    -- proposed size. It goes through
    -- Parun.Engine.Event.Propose.resolveLifeGain, so a Parun.Types.LifeGainR
    -- row resizes it.
    GainInstead
  | -- | CR 614.1a / 701.27a / 119.5: transform the row's source and set its
    -- controller's life total to this, and they lose if it did not turn (Enduring Angel).
    TransformSourceOrLose Natural.Natural
  deriving (Eq, Ord, Show)
