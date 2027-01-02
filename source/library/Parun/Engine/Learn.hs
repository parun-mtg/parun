{-# LANGUAGE Safe #-}

-- | CR 701.48, learn, the whole of the keyword action.
--
-- The rule has no "whenever a player learns", so there is no GameEvent here; a
-- printing worded that way is what would need it.
module Parun.Engine.Learn where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LearnMode as LearnMode
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

-- | CR 701.48a's third sentence. CR 205.3: Lesson is a subtype, so the quality is
-- HasSubtype and not a card type.
lessonFromOutside :: FromOutsideTheGame.FromOutsideTheGame Keyword.Keyword
lessonFromOutside =
  FromOutsideTheGame.MkFromOutsideTheGame
    { FromOutsideTheGame.count = 1,
      FromOutsideTheGame.upTo = False,
      FromOutsideTheGame.destination = OutsideDestination.Hand,
      FromOutsideTheGame.filter = Filter.HasSubtype (Subtype.Listed ListedSubtype.Lesson) :: Filter.Filter Keyword.Keyword,
      FromOutsideTheGame.reveal = True,
      FromOutsideTheGame.differentIn = Set.empty,
      FromOutsideTheGame.pick = Nothing,
      FromOutsideTheGame.sample = Nothing,
      FromOutsideTheGame.exiledFaceDown = False,
      FromOutsideTheGame.selection = CardSelection.ByChoice,
      FromOutsideTheGame.sharing = Nothing,
      FromOutsideTheGame.intoCommanderGames = False,
      FromOutsideTheGame.slot = Nothing
    }

-- | CR 701.48a / 614.1a, once per time the proposal's outcome names. A replaced
-- learn does not happen (CR 614.6).
--
-- `settle` is Event.drawSeries', for a sequence a replacement makes in the
-- draw's place (CR 614.11a).
learn :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
learn settle pid resolving source = do
  outcome <- Event.applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPerform PlayerInstruction.Learn Nothing pid 1)
  Foldable.for_ (outcome >>= Replacement.asPerformed PlayerInstruction.Learn) $ \(learner, times) ->
    Monad.replicateM_ (Natural.toIntSaturating times) (learnOnce settle learner resolving source)

-- | CR 701.48a. `resolving` is the object the prompts name; `source` is what the
-- Filter is matched against as Parun.Engine.Event.Outside.bringInto scans the
-- pool.
--
-- Declining is an outcome the rule states, so a lone branch is still a
-- question. A branch that cannot be carried out is not offered (CR 608.2d).
--
-- The branch is FILTERED, NOT TRUSTED, and falls back to DECLINING rather than
-- to the offered set's front, which is why it is not asked through
-- Game.chooseAmong. The discard, mandatory once that branch is taken, is. It
-- cannot fail once the card was chosen off the hand, so the draw always follows.
learnOnce :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
learnOnce settle pid resolving source = do
  gs <- State.get
  let hand = Game.cardsIn Zone.Hand pid gs
      lessons = Event.eligible (FromOutsideTheGame.filter lessonFromOutside) source pid gs
      offered =
        (Monad.guard (not (Foldable.null hand)) *> [LearnMode.DiscardAndDraw])
          <> (Monad.guard (not (Foldable.null lessons)) *> [LearnMode.TakeLesson])
  mode <- Game.mayChooseAmong (\decider who -> Prompt.ChooseLearn decider who resolving) pid offered
  case mode of
    Nothing -> pure ()
    Just LearnMode.TakeLesson -> Monad.void (Event.bringInto lessonFromOutside source pid)
    Just LearnMode.DiscardAndDraw -> do
      picked <- Game.chooseAmong (\decider asked -> Prompt.ChooseCardInHand decider asked resolving) pid hand
      Foldable.for_ picked $ \discarded -> do
        -- CR 701.9a. Ordinary rather than ByEffect: rule 701.48a's "you may
        -- discard a card. If you do, draw" makes the discard a CR 118.12 cost
        -- paid on resolution, and a cost is not an effect.
        Event.discard settle DiscardCause.Ordinary pid discarded
        -- CR 603.4 / 603.8: the board the discard left, before the draw
        -- (data/scenarios/between-instructions/cr-603-8-igneous-inspiration-empties-a-hand-and-wakes-veiled-crocodile.json).
        State.modify' Trigger.fileBoards
        -- CR 121.2a, through the draw funnel for CR 121.4's empty library and CR
        -- 614's draw replacements.
        Event.drawInstruction settle DrawKind.Other Set.empty pid 1
