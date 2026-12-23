{-# LANGUAGE Safe #-}

-- | CR 701.48, learn: "you may discard a card. If you do, draw a card. If you
-- didn't discard a card, you may reveal a Lesson card you own from outside the
-- game and put it into your hand", and the whole of the keyword action.
--
-- Parun.Engine.Forage's sibling, and standing on the same ground: rule 701 is a
-- keyword-action rule exactly as rule 702 is a keyword rule, so the procedure
-- lives in the engine rather than in card data. The closed\/open invariant
-- forbids the rules core casing on an EFFECT's identity, and nothing here does
-- -- Parun.Engine.Resolve.Arms.Counters's Effect.Learn arm calls in without saying which
-- effect it is.
--
-- Rule 701.48 has no "whenever a player learns", so there is no GameEvent here.
-- Scryfall @o:"learns"@, 2026-09-18, returns no card; a
-- printing worded that way is what would need it.
--
-- A learn IS replaceable (CR 614.1a): Retriever Phoenix's "if you would learn,
-- you may instead" is a replacement and not a trigger, so `learn` proposes the
-- instruction before carrying it out.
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
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LearnMode as LearnMode
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

-- | CR 701.48a's third sentence, as the instruction Parun.Engine.Event.Outside.bringInto
-- already performs: a Lesson card this player owns from outside the game,
-- revealed and put into their hand.
--
-- CR 205.3: Lesson is a subtype, so the quality is HasSubtype and not a card
-- type -- an Instant -- Lesson (Airbending Lesson) and a Sorcery -- Lesson are
-- each as much a Lesson as the other.
--
-- The reveal rides along because rule 701.48a prints it, which is the axis
-- Parun.Types.FromOutsideTheGame carries for Burning Wish's sentence against
-- Death Wish's.
lessonFromOutside :: FromOutsideTheGame.FromOutsideTheGame
lessonFromOutside =
  FromOutsideTheGame.MkFromOutsideTheGame
    { FromOutsideTheGame.count = 1,
      FromOutsideTheGame.upTo = False,
      FromOutsideTheGame.destination = OutsideDestination.Hand,
      FromOutsideTheGame.filter = Filter.HasSubtype Subtype.Lesson :: Filter.Filter Keyword.Keyword,
      FromOutsideTheGame.reveal = True,
      FromOutsideTheGame.differentIn = Set.empty,
      FromOutsideTheGame.pick = Nothing
    }

-- | CR 701.48a / 614.1a: the instruction to learn, proposed through CR 614's
-- loop and then carried out as the loop left it, once per time it names. A
-- replaced learn does not happen (CR 614.6), so with two Retriever Phoenixes in
-- the graveyard only one returns.
--
-- `settle` is Event.drawSeries', for a sequence a replacement makes in the
-- draw's place (CR 614.11a).
learn :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
learn settle pid resolving source = do
  outcome <- Event.applyReplacementsIn settle Nothing Set.empty Set.empty (ProposedEvent.WouldPerform PlayerInstruction.Learn Nothing pid 1)
  Foldable.for_ (outcome >>= Replacement.asPerformed PlayerInstruction.Learn) $ \(learner, times) ->
    Monad.replicateM_ (Natural.toIntSaturating times) (learnOnce settle learner resolving source)

-- | CR 701.48a: the learner takes one of the rule's two branches, or neither.
--
-- The first ObjectId is the object the prompts name -- the spell or ability
-- resolving. The second is what the Filter is matched against as
-- Parun.Engine.Event.Outside.bringInto scans the pool.
--
-- THREE PROMPTS at most, each raised only where the rules leave something to
-- ask. Which branch, wherever either can be carried out -- declining is an
-- outcome rule 701.48a states, so a lone branch is still a question. Which card
-- to discard, where the hand holds more than one. Which Lesson, which
-- Parun.Engine.Event.Outside.bringInto asks for itself.
--
-- A branch that cannot be carried out is not offered: a player holding no card
-- cannot discard one, and a player owning no Lesson out there has nothing to
-- reveal. That is CR 608.2d's "the player can't choose an option that's illegal
-- or impossible" rather than anything rule 701.48 states.
--
-- The branch is FILTERED, NOT TRUSTED, but falls back to DECLINING rather than
-- to the offered set's front, because rule 701.48a's "you may" makes declining
-- a legal answer on every board this reaches -- which is why it is not asked
-- through Game.chooseAmong. The discard, mandatory once that branch is taken,
-- is.
--
-- CR 701.48a's "if you do, draw a card" is sequenced rather than conditional
-- here: the discard below cannot fail once the card was chosen off the hand, so
-- the draw always follows it.
--
-- `settle` is `learn`'s.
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
    Just LearnMode.TakeLesson -> Event.bringInto lessonFromOutside source pid
    Just LearnMode.DiscardAndDraw -> do
      picked <- Game.chooseAmong (\decider asked -> Prompt.ChooseCardInHand decider asked resolving) pid hand
      Foldable.for_ picked $ \discarded -> do
        -- CR 701.9a, through the one funnel a discard goes through, so anything
        -- watching for a discard sees it. Ordinary rather than ByEffect: rule
        -- 701.48a's "you may discard a card. If you do, draw" makes the discard a
        -- CR 118.12 cost paid on resolution, and a cost is not an effect.
        Event.discard settle DiscardCause.Ordinary pid discarded
        -- CR 603.4 / 603.8: the board the discard left, before the draw.
        -- data/scenarios/between-instructions' Igneous Inspiration scenario proves
        -- it for a state trigger.
        State.modify' Trigger.fileBoards
        -- CR 121.2a: an instruction to draw a card, through the draw funnel, so
        -- CR 121.4's empty library and CR 614's draw replacements, the
        -- instruction's own included, all get their opportunity.
        Event.drawInstruction settle DrawKind.Other Set.empty pid 1
