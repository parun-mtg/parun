{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.BecomesTapState where

import qualified Data.Data as Data
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState

-- | CR 701.26a / 701.26b: which permanent's transition into which tapped status
-- fires the ability, and per permanent or per tapping (CR 603.2c) -- City of
-- Brass's "whenever this land becomes tapped", Mesmeric Orb's "whenever a
-- permanent becomes untapped", Deeproot Pilgrimage's "whenever one or more
-- nontoken Merfolk you control become tapped".
data BecomesTapState = MkBecomesTapState
  { status :: TapState.TapState,
    actor :: ActingPermanent.ActingPermanent,
    batching :: Batching.Batching,
    -- | CR 601.2h: Just the keyword whose cost the tap paid, Agent Maria Hill's
    -- "becomes tapped to pay a teamwork cost"; Nothing for any tap. Read only
    -- with TapState.Tapped, an untap paying no cost.
    paying :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 701.26a: Just the relation the player who tapped it bears to the
    -- bearer's controller, Hylda of the Icy Crown's "whenever YOU tap";
    -- Nothing for a tap by anyone.
    --
    -- Unprinted: a tapper beside TapState.Untapped or `paying`.
    -- Parun.Codec.BecomesTapState refuses either.
    tapper :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 508.1f: Just OtherTap for Verity Circle's "if it isn't being
    -- declared as an attacker"; Nothing for a tap by any cause.
    --
    -- Unprinted: a cause beside TapState.Untapped, `paying` or `tapper`, or
    -- Just DeclaredAsAttacker.
    -- Parun.Codec.BecomesTapState refuses each.
    cause :: Maybe TapCause.TapCause,
    -- | The Ninth Doctor's "DURING YOUR UNTAP STEP": a state asked of the game
    -- the transition left (CR 603.2) and never re-checked, as
    -- Parun.Types.SpellCast.while is. Nothing for a transition at any time.
    while :: Maybe Condition.Condition
  }
  deriving (Data.Data, Eq, Ord, Show)
