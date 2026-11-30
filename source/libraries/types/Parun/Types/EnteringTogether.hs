{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.EnteringTogether where

import qualified Data.Data as Data
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 613.7m: the objects one CR 608.2f action has put onto the battlefield so
-- far, whose relative timestamps are ordered once the action ends
-- (Parun.Engine.Event.together).
data EnteringTogether = MkEnteringTogether
  { -- | The arrivals Parun.Engine.Restamp.settle was handed, in arrival order.
    arrivals :: Seq.Seq ObjectId.ObjectId,
    -- | The tokens (CR 111.2) and conjured cards among them, whose entry
    -- events wait for that order.
    minted :: Seq.Seq ObjectId.ObjectId,
    -- | CR 614.1a: what each token replacement's controller answered for this
    -- action's creations, the permanent a copying one copies, and the index of
    -- the token kind one offering several substitutes, so the one event is
    -- asked about once (Parun.Engine.Event.apply's TokenR arm).
    substitutions :: Map.Map CandidateId.CandidateId (OptionalDecision.OptionalDecision, Maybe ObjectId.ObjectId, Natural.Natural),
    -- | CR 616.1: the replacements each player has applied to this action's
    -- token creations, first applied first, so the one event keeps one order
    -- (Parun.Engine.Event.inCreationOrder). Keyed by every player the action
    -- would create a token for, a row applied or not
    -- (Parun.Engine.Event.noteWouldCreate).
    creationOrder :: Map.Map PlayerId.PlayerId (Seq.Seq CandidateId.CandidateId)
  }
  deriving (Data.Data, Eq, Ord, Show)

-- | Nothing has entered yet.
empty :: EnteringTogether
empty = MkEnteringTogether Seq.empty Seq.empty Map.empty Map.empty
