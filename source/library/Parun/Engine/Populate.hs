{-# LANGUAGE Safe #-}

-- | CR 701.36, populate. A keyword action, so its procedure lives in the
-- engine; nothing here learns which effect called it. No card watches a
-- populate (Scryfall, 2026-09-18), so none is recorded as an event.
module Parun.Engine.Populate where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.Event.Copy as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TapState as TapState

-- | CR 701.36a's candidate set: every creature token this player controls, the
-- creature half read off the PROJECTION (CR 613). ASCENDING, so the
-- single-candidate shortcut below and a transcript are deterministic.
candidates :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
candidates pid gs =
  List.sort (filter (\oid -> Game.isToken oid gs && Projection.isCreatureOf oid gs) (Projection.controls pid gs))

-- | CR 701.36a: choose a creature token this player controls and create a token
-- that's a copy of it, answering the tokens created (Determined Iteration). A
-- player controlling none creates nothing (CR 701.36b). The ObjectId is the
-- object the prompt names.
--
-- CHOOSE, not target, so there is no CR 608.2b legality to re-check.
--
-- Minted through Event.createTokens with the chosen token's COPIABLE values (CR
-- 707.2), so the copy enters untapped and with no counters.
populate :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
populate settle pid resolving = do
  gs <- State.get
  chosen <- Game.chooseAmong (\decider asked pool -> Prompt.ChoosePermanent decider asked resolving pool Seq.empty Nothing) pid (candidates pid gs)
  fmap Foldable.concat . Traversable.for chosen $ \token -> do
    -- Against the LIVE state and not `gs`, Parun.Engine.Event.Outside.bringInto's care:
    -- the choice above wrote the answer into the transcript, and minting off
    -- the state from before the prompt would drop that.
    minting <- State.get
    fmap Foldable.concat . Traversable.for (Event.copiedTokenCard token minting) $ \card ->
      Event.createTokens settle pid (NonEmpty.singleton (card, Just (Event.copiedToken token minting), 1)) Nothing TapState.Untapped Map.empty Nothing Set.empty
