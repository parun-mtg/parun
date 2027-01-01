{-# LANGUAGE Safe #-}

-- | CR 701.61, forage, as an activation cost (CR 602.1a) or outright by an
-- effect.
module Parun.Engine.Forage where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.ForageMode as ForageMode
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

-- | CR 701.61a's first candidate set. In the graveyard's own order (CR 404.2),
-- so the forced-choice shortcut below and a transcript are deterministic.
exileCandidates :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
exileCandidates = Game.cardsIn Zone.Graveyard

-- | CR 701.61a's second candidate set, read off the PROJECTION (CR 613). Subtype
-- and not card type: a creature carrying it is a Food too. Ascending, so that
-- the single-Food shortcut below and a transcript are deterministic.
foodCandidates :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
foodCandidates pid gs =
  List.sort (filter (\oid -> Set.member (Subtype.Listed ListedSubtype.Food) (Projection.subtypesOf oid gs)) (Projection.controls pid gs))

-- | CR 608.2d: can this player forage at all?
--
-- `admitted` says which Foods the sacrifice half may take, those CR 101.2
-- leaves sacrificeable: for an effect's forage
-- Parun.Engine.Resolve.Common.sacrificeable, for a cost's
-- Parun.Engine.Cost.admitsFood, over the filter
-- Parun.Engine.Cost.withoutForbiddenPayments narrows.
canForage :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> Bool
canForage admitted pid gs = Foldable.length (exileCandidates pid gs) >= 3 || Foldable.any admitted (foodCandidates pid gs)

-- | CR 701.61a. Answers Nothing where it was not carried out (CR 101.3), else
-- the Food sacrificed, if one was.
--
-- `resolving` is the object the prompts name: the spell or ability resolving,
-- or the one whose activation cost is being paid. `admitted` is canForage's.
--
-- Filtered, not trusted: an answer naming something never offered falls back to
-- the offered set's own front. For the COST caller too, against
-- Parun.Engine.Cost's reject-not-repair: rule 701.61a states no way to fail
-- once canForage holds.
forage :: Settle.Settle -> (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe (Maybe ObjectId.ObjectId))
forage settle admitted pid resolving = do
  gs <- State.get
  let cards = exileCandidates pid gs
      foods = filter admitted (foodCandidates pid gs)
      canExile = Foldable.length cards >= 3
      decider = Decide.deciderFor pid gs
  mode <- case (canExile, foods) of
    (False, []) -> pure Nothing
    (True, []) -> pure (Just ForageMode.ExileCards)
    (False, _) -> pure (Just ForageMode.SacrificeFood)
    (True, _) -> fmap Just (Game.choose (Prompt.ChooseForage decider pid resolving))
  did <- case mode of
    Nothing -> pure Nothing
    Just ForageMode.ExileCards -> do
      chosen <-
        if Foldable.length cards == 3
          then pure (Set.fromList cards)
          else do
            answer <- Game.choose (Prompt.ChooseExilesFromGraveyard decider pid resolving cards 3)
            let kept = Set.intersection answer (Set.fromList cards)
            pure (if Set.size kept == 3 then kept else Set.fromList (take 3 cards))
      -- CR 701.61a's "exile three cards" is ONE event (CR 608.2f), so a "one or
      -- more cards" trigger fires once (CR 603.2c;
      -- data/scenarios/forage/cr-701-61a-willow-geist-sees-treetop-sentries-forage-exile-three-cards-once.json).
      Monad.void (Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Exile)) (Set.toAscList chosen)))
      pure (Just Nothing)
    Just ForageMode.SacrificeFood -> do
      food <- Game.chooseAmong (\chooser asked pool -> Prompt.ChoosePermanent chooser asked resolving pool Seq.empty Nothing) pid foods
      -- CR 701.21a.
      Foldable.for_ food (Event.sacrifice settle pid)
      pure (fmap Just food)
  -- Here and not at a caller, so an effect's forage and a cost's write the same
  -- event. Only where the action was carried out: rule 701.61 has no counterpart
  -- to CR 701.54d's "even if some or all of those actions were impossible".
  Monad.when (Maybe.isJust did) (State.modify' (Event.recordAct PlayerAction.Forage pid))
  pure did
