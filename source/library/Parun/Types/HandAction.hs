{-# LANGUAGE Safe #-}

module Parun.Types.HandAction where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility

-- | CR 103.5b / CR 103.6: one action a card grants from its owner's HAND before
-- the game begins, or from the command zone or their deck (gameStartActions).
data HandAction card = MkHandAction
  { -- | The clause other than "if this card is in your opening hand"; Nothing where there is none.
    --
    -- Read BEFORE THE OFFER (CR 103.6), again on every pass of
    -- Parun.Engine.Mulligan.handWindowExcept's loop, against the CARD OFFERED
    -- with its owner as CR 109.5's "you".
    condition :: Maybe Condition.Condition,
    -- | What taking the action does, in written order.
    effects :: [Effect.Effect card (GrantedAbility.GrantedAbility card)]
  }
  deriving (Eq, Ord, Show)
