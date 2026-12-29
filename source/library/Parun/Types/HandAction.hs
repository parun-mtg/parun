{-# LANGUAGE Safe #-}

module Parun.Types.HandAction where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility

-- | CR 103.5b / CR 103.6: one action a card grants from its owner's HAND before
-- the game begins, or a vanguard's from the command zone (gameStartActions) --
-- what taking it does, and the clause that says when it may be taken at all.
--
-- ONE type for every such Parun.Types.Face field, because
-- Parun.Engine.Mulligan.actionsFor takes the field as a selector. Parametric in
-- @card@ for Parun.Types.Effect's reason.
data HandAction card = MkHandAction
  { -- | Gemstone Caverns' "you're not the starting player": the printed clause
    -- other than "if this card is in your opening hand". Nothing where there is
    -- none.
    --
    -- Read BEFORE THE OFFER (CR 103.6): a card whose clause is false allows the
    -- player no action. Parun.Engine.Mulligan.handWindowExcept re-reads it on
    -- every pass of the loop, so an earlier action of the same window that
    -- changed the board is seen. Evaluated against the CARD IN HAND with its
    -- owner as CR 109.5's "you".
    condition :: Maybe Condition.Condition,
    -- | What taking the action does, in written order. A list rather than a Seq
    -- for the reason the field it replaced was one: this is read straight off the
    -- face and folded once.
    effects :: [Effect.Effect card (GrantedAbility.GrantedAbility card)]
  }
  deriving (Eq, Ord, Show)
