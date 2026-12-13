{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Unstable's Contraptions, from the Unstable FAQ since CR 701.45a leaves
-- them out of the rules -- Parun.Engine.Contraption's assemble and crank,
-- Effect.Assemble, ReplacementEffect.PerformerR, the Contraption deck
-- (SideDeck.Contraption), the sprockets (Designation.Sprocket1..3) and the
-- scrapyard (Event.toJunkyard).
--
-- The gameplay of Contraptions is in data/scenarios/contraption/. What stays
-- here is a unit call on a type, not a game: a deck list's Contraption section
-- parsed by Parun.DeckList and handed to Setup.createDeck (#4118), which no
-- scenario input spells (a scenario's board places cards, never a deck list).
module Parun.ContraptionSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SideDeck as SideDeck

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Contraption" $ do
  -- #4118: a deck list's Contraption section is the deck First Pick draws on.
  Spec.it s "First Pick assembles the Arms Depot a deck list's Contraption section brings" $ do
    pick <- S.printingOf s registry "First Pick"
    forest <- S.printingOf s registry "Forest"
    ornithopter <- S.printingOf s registry "Ornithopter"
    listed <- DeckList.parse registry (Text.pack "Contraption Deck\n1 Arms Depot\n") >>= either (S.brokenCorpus s) pure
    let (thopter, lands) = S.addPermanent ornithopter S.bob (S.landsInPlay forest 4)
        board = S.runPure S.identityAnswer lands (Setup.createDeck S.alice (DeckList.deck listed))
        (gs, spellId) = S.handOne pick board
        after = driving thopter gs (S.cast S.alice spellId >> Engine.priorityLoop)
        onSprockets = do
          oid <- Set.toList (GameState.battlefield after)
          obj <- Maybe.maybeToList (Game.lookupObject oid after)
          Set.toList (Set.filter (\x -> elem x [Designation.Sprocket1, Designation.Sprocket2, Designation.Sprocket3]) (Object.designations obj))
    Spec.assertEqWith s "the Depot entered onto the second sprocket" onSprockets [Designation.Sprocket2]
    Spec.assertEqWith s "from the one card the list brought" (length (Game.sideDeckOf SideDeck.Contraption S.alice after)) 0
    Spec.assertEqWith s "and nothing else was listed" (DeckList.problems listed) []

-- Run `game`, answering the sprocket prompt with the second sprocket, every
-- crank prompt with nothing, the one target slot with `target`, and everything
-- else as S.identityAnswer does. Answers the final board.
driving :: ObjectId.ObjectId -> GameState.GameState -> Game.Type.Game a -> GameState.GameState
driving target gs game =
  let answering :: Prompt.Prompt r -> State.State () r
      answering p = case p of
        Prompt.ChooseDesignation {} -> pure Designation.Sprocket2
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.ToCrank _ _ _ -> pure Set.empty
        Prompt.ChooseTargets _ _ _ slots -> pure (fmap (Set.filter ((Just target ==) . Recipient.objectOf) . snd) slots)
        _ -> pure (S.identityAnswer p)
   in snd (State.evalState (Engine.runGame answering gs game) ())
