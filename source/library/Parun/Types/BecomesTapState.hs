{-# LANGUAGE Safe #-}

module Parun.Types.BecomesTapState where

import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState

-- | CR 701.26a / 701.26b: which permanent's transition into which tapped status
-- fires the ability, and per permanent or per tapping (CR 603.2c).
data BecomesTapState = MkBecomesTapState
  { status :: TapState.TapState,
    actor :: ActingPermanent.ActingPermanent,
    batching :: Batching.Batching,
    -- | CR 601.2h: the keyword whose cost the tap paid; Nothing for any tap. Read only with Tapped.
    paying :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 701.26a: how the tapper stands to the bearer's controller; Nothing for anyone.
    --
    -- Unprinted: a tapper beside TapState.Untapped or `paying`.
    -- Parun.Codec.BecomesTapState refuses either.
    tapper :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 508.1f: why it was tapped; Nothing for any cause.
    --
    -- Unprinted: a cause beside TapState.Untapped, `paying` or `tapper`, or
    -- Just DeclaredAsAttacker.
    -- Parun.Codec.BecomesTapState refuses each.
    cause :: Maybe TapCause.TapCause,
    -- | CR 603.2: a state of the game the transition left, never re-checked; Nothing for any time.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
