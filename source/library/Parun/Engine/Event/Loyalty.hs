{-# LANGUAGE Safe #-}

-- The permanents a loyalty that counts them gains or loses
-- (Parun.Types.CountedLoyalty). Above Parun.Engine.Event.Create, which makes the
-- tokens.
module Parun.Engine.Event.Loyalty where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Create as Create
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CountedLoyalty as CountedLoyalty
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OwedLoyalty as OwedLoyalty
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TapState as TapState

-- | Create or sacrifice the permanents of each change Counters.oweLoyalty
-- recorded, in order (docs/decisions/what-a-loyalty-that-counts-permanents-does.md).
-- Run after each payment, batch of damage and instruction, so none is owed when
-- state-based actions are checked.
settleLoyalty :: Settle.Settle -> Game.Type.Game ()
settleLoyalty settle = do
  owing <- State.gets (Scratch.owedLoyalty . GameState.scratch)
  case owing of
    Seq.Empty -> pure ()
    owed Seq.:<| _ -> do
      -- Chosen while the loss is still owed, so the board shown has the loyalty
      -- it left, and then struck off as the permanents make it good.
      victims <- if OwedLoyalty.change owed < 0 then chooseVictims owed else pure []
      State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.owedLoyalty = Seq.drop 1 (Scratch.owedLoyalty (GameState.scratch gs))}})
      if OwedLoyalty.change owed < 0
        then Core.sacrificeAll settle (fmap ((,) (OwedLoyalty.controller owed)) victims)
        else
          Monad.void . Record.simultaneously $
            Create.createTokens
              settle
              (OwedLoyalty.controller owed)
              (NonEmpty.singleton (Keyword.vanillaCreatureToken (CountedLoyalty.token (OwedLoyalty.counted owed)), Nothing, Integer.toNaturalSaturating (OwedLoyalty.change owed)))
              Nothing
              TapState.Untapped
              Map.empty
              []
              Nothing
              Set.empty
              False
      settleLoyalty settle

-- CR 701.21a: which permanents the controller sacrifices for lost loyalty, all of
-- them where there are too few. An answer short of the count is completed.
chooseVictims :: OwedLoyalty.OwedLoyalty -> Game.Type.Game [ObjectId.ObjectId]
chooseVictims owed = do
  gs <- State.get
  let pid = OwedLoyalty.controller owed
      source = OwedLoyalty.planeswalker owed
      candidates = Replacement.sacrificeCandidates (Just pid) Map.empty pid (Just source) (CountedLoyalty.permanents (OwedLoyalty.counted owed)) gs
      count = Integer.toNaturalSaturating (negate (OwedLoyalty.change owed))
  if Natural.length candidates <= count
    then pure candidates
    else do
      picked <- Game.choose (Prompt.ChooseSacrifices (Decide.deciderFor pid gs) pid source candidates count Seq.empty)
      let (valid, filler) = List.partition (\oid -> Set.member oid picked) candidates
      pure (List.genericTake count (valid <> filler))
