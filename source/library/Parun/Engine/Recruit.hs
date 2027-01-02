{-# LANGUAGE Safe #-}

-- | CR 701.70, recruit, which lives here because CR 701 is rulebook.
--
-- The rule has no second clause, so nothing is recorded for a trigger to hang
-- on. A printing worded "whenever a player recruits" would need a GameEvent.
module Parun.Engine.Recruit where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone

-- | CR 701.70a: the draw first, so the card just drawn is among the cards the
-- discard may choose.
--
-- "Nonland" is asked of the card the discard funnel MINTED, through its CR 613
-- projection: a double-faced card in a graveyard has only its front face's
-- characteristics (CR 712.6a). One discarded unrevealed into a hidden zone has
-- no type to answer with (CR 701.9c;
-- docs/decisions/whether-a-hidden-discard-is-a-nonland-card.md).
--
-- CR 609.3 rather than CR 608.2d: an empty library or hand makes a step do as
-- much as possible, so Parun.Engine.Resolve.Common.effectIsImpossible never
-- refuses this arm. `settle` is Event.drawSeries' (CR 614.11a).
recruit :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
recruit settle pid = do
  -- CR 121.2a: the one-card draw is one replaceable instruction.
  Event.drawInstruction settle DrawKind.Other Set.empty pid 1
  drawn <- State.get
  let held = Game.cardsIn Zone.Hand pid drawn
  chosen <- case held of
    -- CR 609.3: an empty hand discards nothing. Neither it nor a one-card hand
    -- leaves a choice, so neither prompts.
    [] -> pure []
    [sole] -> pure [sole]
    first : second : more -> do
      -- CR 701.9b: the discarding player chooses which card. Filtered,
      -- completed and deduplicated.
      let offered = first : second : more
      answer <- Game.choose (Prompt.ChooseDiscard (Decide.deciderFor pid drawn) pid offered 1 Seq.empty)
      let valid = ListUtils.nubOrd (filter (\c -> Foldable.elem c offered) answer)
          filler = filter (\c -> Foldable.notElem c valid) offered
      pure (take 1 (valid <> filler))
  cause <- State.gets Event.resolvingDiscardCause
  moved <- fmap (Foldable.concatMap Foldable.toList) (traverse (Event.discardReturning settle cause Nothing pid) chosen)
  after <- State.get
  let nonland c = Count.findableAfterMove after c && not (Set.member CardType.Land (Filter.cardTypes (Projection.viewOfObject c after)))
  Monad.when (Foldable.any nonland moved) $ do
    -- CR 603.8: the card is discarded before the token is created.
    State.modify' Trigger.fileBoards
    Monad.void (Event.createTokens settle pid (NonEmpty.singleton (Keyword.soldierToken, Nothing, 1)) Nothing TapState.Untapped Map.empty [] Nothing Set.empty False)
