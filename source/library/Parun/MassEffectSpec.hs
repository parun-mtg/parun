{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Resolve over the effects with no target that sweep a whole zone:
-- mass destruction and return, reanimation, and the exile-and-play effects.
-- The machinery is Parun.ResolveSpec.
module Parun.MassEffectSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Status as Status
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Whether a seat is still playing, and if not why it left (CR 800.4a). Nothing
-- for a PlayerId no roster holds.
statusOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe Status.Status
statusOf pid gs = fmap Player.status (Map.lookup pid (GameState.players gs))

-- The names of the cards in one player's copy of a zone, in that zone's order.
-- Named rather than compared by id because CR 400.7 mints a new object on every
-- move, so an id taken before a zone change never matches the one after it.
namesIn :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [Maybe CardName.CardName]
namesIn zone pid gs = fmap (\oid -> fmap S.nameOf (Game.cardOf oid gs)) (Game.zoneMembers zone pid gs)

-- ObjectRef.ChosenCardInGraveyard's COUNT: one gather taking more than one card
-- out of each named graveyard, where the Port of Karfell and Grasping Tentacles
-- scenarios (data/scenarios/mass-effect/) take one. The Ancestral Memories scenarios in data/scenarios/mass-effect
-- are the same count over a bound group rather than a zone.
--
-- Fall of the Thran {5}{W} Enchantment - Saga, "I -- Destroy all lands. II, III
-- -- Each player returns two land cards from their graveyard to the
-- battlefield." (name, cost, type line and Oracle text checked against
-- api.scryfall.com, 2026-09-14). The whole card is transcribed; CR 715.2c's "II,
-- III --" shorthand is written as the two abilities that rule says it means, and
-- "to the battlefield" with no controller named goes to the player the effect
-- instructed (CR 110.2a) -- here each player over their own graveyard, which is
-- the card's owner (CR 400.3) and what the `under` rider's Owner states.
--
-- THREE SEATS, each with THREE land cards and a creature card buried: the count
-- is two, so every seat has a real choice (an offer equal to the count would
-- elide the second ask and the case would pass whatever the engine did), and the
-- creature card is the filter's witness in the very graveyard the choice reads.
--
-- Driven through the turn-based action rather than a cast, which is what
-- data/scenarios/saga/cr-715-3c-the-active-player-puts-a-lore-counter-on-each.json does: the Saga enters with one lore counter
-- already on it, CR 715.3c adds the second, and the chapter II trigger that
-- crossing fires is what resolves. The asks are pinned by INDEX through a
-- State-threaded answerer, since a pure one cannot tell a seat's second ask from
-- its first.
fallOfTheThranSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
fallOfTheThranSpec s registry =
  let -- Fall of the Thran on alice's battlefield with chapter I already behind
      -- it, and `buried` into the named graveyards in the order given. The
      -- precombat main phase is alice's, so CR 715.3c's action is hers to take.
      board thran buried =
        let (oid, base) = S.addPermanent thran S.alice S.threePlayerGame
            withGraves = Foldable.foldl' (\g (printing, pid) -> snd (S.addGraveyardCard printing pid g)) base buried
         in ( oid,
              Game.overTurn
                ( \registers ->
                    registers
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                )
                (S.addCounter CounterKind.Lore 1 oid withGraves)
            )
      named = Just . CardName.MkCardName . Text.pack
      nth n offered = Maybe.fromMaybe (NonEmpty.head offered) (Maybe.listToMaybe (drop n (NonEmpty.toList offered)))
      -- One index per ask, taken in order, and the SIZE of each offer recorded
      -- beside it -- so a second ask that never happened and a second ask over
      -- the wrong candidates are both visible.
      taking :: Prompt.Prompt r -> State.State ([Int], [Int]) r
      taking p = case p of
        Prompt.ChooseCardInGraveyard _ _ _ offered _ -> do
          (indices, sizes) <- State.get
          State.put (drop 1 indices, sizes <> [Foldable.length (NonEmpty.toList offered)])
          pure (nth (Maybe.fromMaybe 0 (Maybe.listToMaybe indices)) offered)
        _ -> pure (S.identityAnswer p)
      -- CR 715.3c's counter, then the priority round that resolves the chapter
      -- ability it fired.
      advance :: [Int] -> (ObjectId.ObjectId, GameState.GameState) -> (GameState.GameState, [Int])
      advance script (_, gs) =
        let ((_, advanced), afterTba) = State.runState (Engine.runGame taking gs (Engine.runTurnBasedActions Phase.PrecombatMain)) (script, [])
            ((_, after), afterLoop) = State.runState (Engine.runGame taking advanced Engine.priorityLoop) afterTba
         in (after, snd afterLoop)
      -- Every permanent on the battlefield by NAME and CONTROLLER (CR 110.2a),
      -- which is what a return "to the battlefield" has to be read by: CR 400.7
      -- mints a fresh id at the destination.
      onBattlefield gs =
        List.sort
          ( fmap
              (\oid -> (fmap S.nameOf (Game.cardOf oid gs), Projection.controllerOf oid gs))
              (Set.toList (GameState.battlefield gs))
          )
      setup = do
        thran <- S.printingOf s registry "Fall of the Thran"
        plains <- S.printingOf s registry "Plains"
        island <- S.printingOf s registry "Island"
        swamp <- S.printingOf s registry "Swamp"
        mountain <- S.printingOf s registry "Mountain"
        forest <- S.printingOf s registry "Forest"
        hero <- S.printingOf s registry "Benalish Hero"
        pure
          ( board
              thran
              [ (plains, S.alice),
                (island, S.alice),
                (swamp, S.alice),
                (hero, S.alice),
                (forest, S.bob),
                (mountain, S.bob),
                (plains, S.bob),
                (hero, S.bob),
                (island, S.carol),
                (swamp, S.carol),
                (forest, S.carol),
                (hero, S.carol)
              ]
          )
   in Spec.describe s "FallOfTheThran" $ do
        -- The headline: TWO cards come back per seat, and they are DIFFERENT
        -- cards. Every ask takes index 0, so an implementation whose second ask
        -- re-offered the card the first took would name one card twice and return
        -- one land per seat (CR 400.7 retiring the id the first move minted).
        Spec.it s "CR 608.2d each player returns two DISTINCT land cards from their own graveyard" $ do
          gs <- setup
          let (after, sizes) = advance [0, 0, 0, 0, 0, 0] gs
          Spec.assertEqWith
            s
            "two lands each, under their own owners, beside the Saga"
            (onBattlefield after)
            ( List.sort
                [ (named "Fall of the Thran", Just S.alice),
                  (named "Plains", Just S.alice),
                  (named "Island", Just S.alice),
                  (named "Forest", Just S.bob),
                  (named "Mountain", Just S.bob),
                  (named "Island", Just S.carol),
                  (named "Swamp", Just S.carol)
                ]
            )
          Spec.assertEqWith
            s
            "each graveyard keeps its third land and its creature card"
            (namesIn Zone.Graveyard S.alice after, namesIn Zone.Graveyard S.bob after, namesIn Zone.Graveyard S.carol after)
            ([named "Swamp", named "Benalish Hero"], [named "Plains", named "Benalish Hero"], [named "Forest", named "Benalish Hero"])
          Spec.assertEqWith s "six asks in APNAP order, each seat's second over one fewer candidate" sizes [3, 2, 3, 2, 3, 2]
        -- The paired control, on the same board: other answers take other cards,
        -- so the engine is not picking. Index 2 of alice's untouched three is the
        -- Swamp, and index 1 of what its removal leaves is the Island.
        Spec.it s "CR 608.2d the engine does not pick: other answers return the other lands" $ do
          gs <- setup
          let (after, _) = advance [2, 1, 2, 1, 2, 1] gs
          Spec.assertEqWith
            s
            "each seat's third and second land came back instead"
            (onBattlefield after)
            ( List.sort
                [ (named "Fall of the Thran", Just S.alice),
                  (named "Swamp", Just S.alice),
                  (named "Island", Just S.alice),
                  (named "Plains", Just S.bob),
                  (named "Mountain", Just S.bob),
                  (named "Forest", Just S.carol),
                  (named "Swamp", Just S.carol)
                ]
            )

-- CR 701.20e's look, CR 701.20a's reveal of ONE card chosen from among what it
-- showed, and CR 401.4's arrangement handed to randomness -- the three halves
-- the Commune with the Gods and Endurance scenarios (data/scenarios/mass-effect/)
-- each carry one of, on the printing that carries all three at once.
--
-- Carth the Lion {2}{B}{G} Legendary Creature -- Human Warrior 3/5, "Whenever
-- Carth enters or a planeswalker you control dies, look at the top seven cards
-- of your library. You may reveal a planeswalker card from among them and put it
-- into your hand. Put the rest on the bottom of your library in a random order. /
-- Planeswalkers' loyalty abilities you activate cost an additional [+1] to
-- activate." (name, cost, type line, power, toughness and Oracle text checked
-- against api.scryfall.com, 2026-08-20). The second sentence is
-- Parun.PlaneswalkerSpec's, and data/scenarios/planeswalker is what proves CR
-- 606.2's "loyalty" narrows it.
--
-- ONE CHOICE, revealed AND moved: the reveal names ObjectRef.ChosenCardFromAmong
-- and binds what it showed to a slot, and the move reads that slot. A second
-- ChosenCardFromAmong under the move would be a second, independent choice, which
-- the printed "and" forbids -- so the reveal event and the card in hand must name
-- the SAME object, which is what the second assertion of each case below checks.
--
-- The look logs a GameEvent.Looked shown to its controller alone (CR 701.20e),
-- and exactly one GameEvent.Revealed is the whole of what the trigger shows --
-- the six cards left over stay unrevealed however public the bottoming makes
-- their destination.
--
-- THE RANDOMNESS IS THE ANSWERER'S, as it is for the Endurance scenario: the fixture
-- names a permutation built from the OBJECT IDS, so the resulting library is
-- neither the batch's order nor its reverse.
carthTheLionSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
carthTheLionSpec s registry =
  let -- alice's library, BOTTOM FIRST -- S.addLibraryCard puts each new card on
      -- top -- so the top seven, top first, are Island, Jace Beleren, Murder,
      -- Goblin Piker, Chandra, Forest, Bird Maiden, and the Swamp beneath them is
      -- never looked at.
      stock printings gs = Traversable.mapAccumL (\g p -> let (oid, g2) = S.addLibraryCard p S.alice g in (g2, oid)) gs printings
      nth n offered = Maybe.fromMaybe (NonEmpty.head offered) (Maybe.listToMaybe (drop n (NonEmpty.toList offered)))
      -- Takes the printed "may" -- clause 1, the reveal and the move to hand;
      -- clause 0 is the look and clause 2 the rest -- answers the group choice
      -- with the nth card offered, and names `order` as the random order, deepest
      -- card first. A `Nothing` order leaves Parun.Engine.Game.honourShuffle the
      -- batch it offered.
      answering :: Maybe Int -> Maybe [ObjectId.ObjectId] -> Prompt.Prompt r -> r
      answering mTake order p = case p of
        Prompt.ChooseOptional _ _ _ _ clause _
          | clause == ClauseIndex.MkClauseIndex 1 && Maybe.isJust mTake -> OptionalDecision.Exercises
        Prompt.ChooseCardFromAmong _ _ _ offered -> nth (Maybe.fromMaybe 0 mTake) offered
        Prompt.Shuffle offered -> Maybe.fromMaybe offered order
        _ -> S.identityAnswer p
      -- Which objects a CR 701.20a reveal has shown so far. A look is not a
      -- reveal, so this counts the Revealed events alone.
      revealed gs =
        Maybe.mapMaybe
          ( \event -> case event of
              GameEvent.Revealed (Revealed.MkRevealed _ oid _ _) -> Just oid
              _ -> Nothing
          )
          (S.eventsOf gs)
   in Spec.describe s "CarthTheLion" $ do
        -- The same board under a test-local Carth whose put-into-hand is a
        -- GainControl of the revealed card, which no printing states: the
        -- dependent instruction carries a PlayerRef ("you", unslotted), which
        -- names nothing an earlier choice could have left empty, so it is still
        -- the reveal's fate and the "may" is still not put.
        Spec.it s "CR 608.2d a GainControl to you of a slot the reveal defines is dependent on it" $ do
          carth <- S.cardOf s registry "Carth the Lion"
          printings <- traverse (S.printingOf s registry) ["Swamp", "Bird Maiden", "Forest", "Murder", "Goblin Piker", "Murder", "Island", "Island"]
          let control effect = case effect of
                Effect.MoveToZone move
                  | MoveToZone.zone move == Zone.Hand ->
                      Effect.GainControl (GainControl.MkGainControl Duration.Indefinite (MoveToZone.ref move) Nothing (PlayerRef.Relative PlayerRelation.You))
                other -> other
              overClause c = c {Clause.effects = fmap control (Clause.effects c)}
              overModal m = m {Modal.Type.modes = fmap (\mode -> mode {Mode.clauses = fmap overClause (Mode.clauses mode)}) (Modal.Type.modes m)}
              overAbility a = a {TriggeredAbility.modal = overModal (TriggeredAbility.modal a)}
              variant = carth {Card.Type.faces = fmap (\face -> face {Face.triggeredAbilities = fmap overAbility (Face.triggeredAbilities face)}) (Card.Type.faces carth)}
              (stocked, _) = stock printings (Setup.emptyGame S.bothPlayers)
              (_, entered) = S.entersWithTrigger (Printing.ofCard variant) S.alice stocked
              answer :: Prompt.Prompt r -> r
              answer = answering (Just 0) Nothing
              placed = S.runPure answer entered (Engine.placePendingTriggers [])
              ((_, after), asked) = Replay.record answer placed Stack.resolveTop
          Spec.assertEqWith
            s
            "CR 608.2d the may was never put"
            ( do
                Response.ChoseOptional d <- asked
                pure d
            )
            []
          Spec.assertEqWith s "and nothing was revealed" (revealed after) []

-- Uncovered Clues {2}{U} Sorcery, "Look at the top four cards of your library.
-- You may reveal up to two instant and/or sorcery cards from among them and put
-- the revealed cards into your hand. Put the rest on the bottom of your library
-- in any order." (Oracle text checked against api.scryfall.com.) The reveal names
-- SEVERAL cards of the group, and "the revealed cards" reads every one of them.
--
-- The top four, top first, are Murder, Divination, Lightning Bolt and Forest, so
-- three cards match and the count of two leaves the chooser a real choice; the
-- Island beneath them is never looked at.
uncoveredCluesSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
uncoveredCluesSpec s registry =
  let named = Just . CardName.MkCardName . Text.pack
      -- Bottom first, S.addLibraryCard putting each new card on top.
      stockNames = ["Island", "Forest", "Lightning Bolt", "Divination", "Murder"]
      -- Casts and resolves the spell with `wanted`, by name, as the answer to
      -- the one pick, and names the cards the reveal showed.
      run wanted = do
        clues <- S.printingOf s registry "Uncovered Clues"
        island <- S.printingOf s registry "Island"
        printings <- traverse (S.printingOf s registry) stockNames
        let stocked = Foldable.foldl' (\g p -> snd (S.addLibraryCard p S.alice g)) (S.landsFor island S.alice 3 (Setup.emptyGame S.bothPlayers)) printings
            (withSpell, spell) = S.handOne clues stocked
            nameOfId gs oid = fmap S.nameOf (Game.cardOf oid gs)
            answer :: Prompt.Prompt r -> r
            answer p = case p of
              Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.CardsFromAmong offered _ _ -> Set.fromList (filter (\oid -> Foldable.elem (nameOfId withSpell oid) (fmap named wanted)) offered)
              _ -> S.identityAnswer p
            after = S.runPure answer withSpell (S.cast S.alice spell >> Stack.resolveTop)
            revealed =
              Maybe.mapMaybe
                ( \event -> case event of
                    GameEvent.Revealed (Revealed.MkRevealed _ oid _ _) -> nameOfId withSpell oid
                    _ -> Nothing
                )
                (S.eventsOf after)
        pure (after, revealed)
   in Spec.describe s "UncoveredClues" $ do
        -- The headline: two cards picked, the first and the third match, so
        -- neither the offer's head nor its first two could stand in for them.
        Spec.it s "CR 701.20a both revealed cards are put into the hand, not only the last" $ do
          (after, revealed) <- run ["Murder", "Lightning Bolt"]
          Spec.assertEqWith s "alice's hand holds both revealed cards" (List.sort (namesIn Zone.Hand S.alice after)) [named "Lightning Bolt", named "Murder"]
          Spec.assertEqWith s "and those two were the cards revealed" (List.sort revealed) (List.sort (Maybe.catMaybes [named "Lightning Bolt", named "Murder"]))
          Spec.assertEqWith s "the other two go beneath the Island" (List.sort (drop 1 (namesIn Zone.Library S.alice after))) [named "Divination", named "Forest"]
        -- CR 608.2d: "up to two" is a ceiling, so one card is a legal answer --
        -- the per-card ask would have forced a second.
        Spec.it s "CR 608.2d up to two admits one: the other matches go to the bottom" $ do
          (after, _) <- run ["Divination"]
          Spec.assertEqWith s "alice's hand holds the one card she chose" (namesIn Zone.Hand S.alice after) [named "Divination"]
          Spec.assertEqWith s "and the two other matches reach the bottom with the Forest" (List.sort (drop 1 (namesIn Zone.Library S.alice after))) [named "Forest", named "Lightning Bolt", named "Murder"]
        -- The printed "may": none is an answer too, and "the revealed cards" then
        -- names nothing rather than failing on a slot never bound.
        Spec.it s "CR 608.2d revealing none puts all four on the bottom" $ do
          (after, revealed) <- run []
          Spec.assertEqWith s "alice's hand is empty" (namesIn Zone.Hand S.alice after) []
          Spec.assertEqWith s "nothing was revealed" revealed []
          Spec.assertEqWith s "all four are beneath the Island" (List.sort (drop 1 (namesIn Zone.Library S.alice after))) [named "Divination", named "Forest", named "Lightning Bolt", named "Murder"]

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Resolve" $ do
  fallOfTheThranSpec s registry
  carthTheLionSpec s registry
  uncoveredCluesSpec s registry
