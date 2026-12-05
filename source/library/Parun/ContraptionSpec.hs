{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Unstable's Contraptions, from the Unstable FAQ since CR 701.45a leaves
-- them out of the rules -- Parun.Engine.Contraption's assemble and crank,
-- Effect.Assemble, ReplacementEffect.PerformerR, the Contraption deck
-- (SideDeck.Contraption), the sprockets (Designation.Sprocket1..3) and the
-- scrapyard (Event.toJunkyard).
--
-- First Pick ("Assemble a Contraption") and Wrench-Rigger ("it assembles a
-- Contraption") are the assemblers, Arms Depot ("Whenever you crank this
-- Contraption, put two +1/+1 counters on target creature") the Contraption, and
-- Steamflogger Boss the black-bordered card that doubles a Rigger's assembly.
-- Clock of DOOOOOOOOOOOOM! cranks outside the upkeep (Effect.Crank). Cogmentor
-- ("Reassemble target Contraption you control") and Suspicious Nanny ("it
-- reassembles target Contraption that player controls") reassemble
-- (Effect.Reassemble).
module Parun.ContraptionSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Contraption as Contraption
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Sba as Sba
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Contraption" $ do
  assembleSpec s registry
  crankSpec s registry
  clockSpec s registry
  bossSpec s registry
  reassembleSpec s registry
  scrapyardSpec s registry
  newGameSpec s registry

armsDepot :: CardName.CardName
armsDepot = CardName.MkCardName (Text.pack "Arms Depot")

-- `pid` brings `n` Arms Depots as a Contraption deck, and nothing else.
withDepots :: Printing.Printing -> Natural.Natural -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
withDepots depot n pid gs =
  S.runPure S.identityAnswer gs (Setup.createDeck pid (Deck.fromCards Map.empty) {Deck.sideDecks = Map.singleton SideDeck.Contraption (Map.singleton depot n)})

-- What the answerer below was asked.
data Asked = MkAsked
  { sprocketsOffered :: [[Designation.Designation]],
    cranksOffered :: [[ObjectId.ObjectId]]
  }

-- Run `game`, answering each sprocket prompt from `sprockets` in turn (the
-- third once they run out), each crank prompt with `crank` applied to what was
-- offered, every target slot with what it offers of `targets`, the attackers
-- as S.aggressiveAnswer does, and everything else as S.identityAnswer does.
-- Answers the final board and what was asked.
driving :: [Designation.Designation] -> ([ObjectId.ObjectId] -> [ObjectId.ObjectId]) -> [ObjectId.ObjectId] -> GameState.GameState -> Game.Type.Game a -> (GameState.GameState, Asked)
driving sprockets crank targets gs game =
  let answering :: Prompt.Prompt r -> State.State ([Designation.Designation], Asked) r
      answering p = case p of
        Prompt.ChooseDesignation _ _ _ offered -> do
          (pending, asked) <- State.get
          let offeredList = foldr (:) [] offered
              recorded = asked {sprocketsOffered = sprocketsOffered asked <> [offeredList]}
          case pending of
            pick : rest -> State.put (rest, recorded) >> pure pick
            [] -> State.put ([], recorded) >> pure Designation.Sprocket3
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.ToCrank offered _ _ -> do
          State.modify' (\(pending, asked) -> (pending, asked {cranksOffered = cranksOffered asked <> [offered]}))
          pure (Set.fromList (crank offered))
        -- FILTERED, NOT BUILT: the offered recipients among `targets`.
        Prompt.ChooseTargets _ _ _ slots -> pure (fmap (Set.filter (maybe False (\x -> elem x targets) . Recipient.objectOf) . snd) slots)
        Prompt.DeclareAttackers {} -> pure (S.aggressiveAnswer p)
        _ -> pure (S.identityAnswer p)
      ((_, after), (_, asked')) = State.runState (Engine.runGame answering gs game) (sprockets, MkAsked [] [])
   in (after, asked')

-- The Arms Depots on the battlefield, each with the sprockets it is on.
depotsOn :: GameState.GameState -> [Set.Set Designation.Designation]
depotsOn gs =
  do
    oid <- Set.toList (GameState.battlefield gs)
    Monad.guard (Projection.namesOf oid gs == Set.singleton armsDepot)
    obj <- Maybe.maybeToList (Game.lookupObject oid gs)
    pure (Set.filter (\x -> elem x [Designation.Sprocket1, Designation.Sprocket2, Designation.Sprocket3]) (Object.designations obj))

plusCounters :: ObjectId.ObjectId -> GameState.GameState -> Integer
plusCounters oid gs = maybe 0 (toInteger . Map.findWithDefault 0 CounterKind.PlusOnePlusOne . Object.counters) (Game.lookupObject oid gs)

-- The Unstable FAQ's assemble, by a player.
assembleSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
assembleSpec s registry = Spec.describe s "Assemble" $ do
  Spec.it s "First Pick assembles Arms Depot onto the sprocket its caster chooses" $ do
    pick <- S.printingOf s registry "First Pick"
    depot <- S.printingOf s registry "Arms Depot"
    forest <- S.printingOf s registry "Forest"
    ornithopter <- S.printingOf s registry "Ornithopter"
    let (thopter, board) = S.addPermanent ornithopter S.bob (withDepots depot 2 S.alice (S.landsInPlay forest 4))
        (gs, spellId) = S.handOne pick board
        -- The second sprocket, which the prompt's default (its first) is not.
        (after, asked) = driving [Designation.Sprocket2] id [thopter] gs (S.cast S.alice spellId >> Engine.priorityLoop)
    -- THE GAMEPLAY ASSERTION: one Arms Depot is on the battlefield, on the
    -- sprocket alice chose.
    Spec.assertEqWith s "the Depot entered onto the second sprocket" (depotsOn after) [Set.singleton Designation.Sprocket2]
    Spec.assertEqWith s "under alice's control" (S.countOnBattlefieldByName armsDepot S.alice after) 1
    Spec.assertEqWith s "the three sprockets were offered, once" (sprocketsOffered asked) [[Designation.Sprocket1, Designation.Sprocket2, Designation.Sprocket3]]
    Spec.assertEqWith s "one card is left in the Contraption deck" (length (Game.sideDeckOf SideDeck.Contraption S.alice after)) 1
    Spec.assertBool s (not (Set.member thopter (GameState.battlefield after))) "and the Ornithopter was destroyed"
  -- #4118: a deck list's Contraption section is the deck First Pick draws on.
  Spec.it s "First Pick assembles the Arms Depot a deck list's Contraption section brings" $ do
    pick <- S.printingOf s registry "First Pick"
    forest <- S.printingOf s registry "Forest"
    ornithopter <- S.printingOf s registry "Ornithopter"
    listed <- DeckList.parse registry (Text.pack "Contraption Deck\n1 Arms Depot\n") >>= either (S.brokenCorpus s) pure
    let (thopter, lands) = S.addPermanent ornithopter S.bob (S.landsInPlay forest 4)
        board = S.runPure S.identityAnswer lands (Setup.createDeck S.alice (DeckList.deck listed))
        (gs, spellId) = S.handOne pick board
        (after, _) = driving [Designation.Sprocket2] id [thopter] gs (S.cast S.alice spellId >> Engine.priorityLoop)
    Spec.assertEqWith s "the Depot entered onto the second sprocket" (depotsOn after) [Set.singleton Designation.Sprocket2]
    Spec.assertEqWith s "and nothing else was listed" (DeckList.problems listed) []
  Spec.it s "a card in the Contraption deck is face down to every player, owner included" $ do
    depot <- S.printingOf s registry "Arms Depot"
    let gs = withDepots depot 2 S.alice (Setup.emptyGame S.bothPlayers)
        sight oid = fmap (\seat -> Visibility.sees seat oid gs) [S.alice, S.bob]
        obscured = [Visibility.Type.Obscured, Visibility.Type.Obscured]
    Spec.assertEqWith s "CR 708.5: the Contraption back hides both cards" (fmap sight (Game.sideDeckOf SideDeck.Contraption S.alice gs)) [obscured, obscured]
  Spec.it s "an empty Contraption deck assembles nothing and asks nothing" $ do
    pick <- S.printingOf s registry "First Pick"
    forest <- S.printingOf s registry "Forest"
    ornithopter <- S.printingOf s registry "Ornithopter"
    let (thopter, board) = S.addPermanent ornithopter S.bob (S.landsInPlay forest 4)
        (gs, spellId) = S.handOne pick board
        (after, asked) = driving [Designation.Sprocket2] id [thopter] gs (S.cast S.alice spellId >> Engine.priorityLoop)
    Spec.assertEqWith s "no Depot" (depotsOn after) []
    Spec.assertEqWith s "no sprocket asked" (sprocketsOffered asked) []
    Spec.assertBool s (not (Set.member thopter (GameState.battlefield after))) "though the rest of First Pick resolved"

-- alice controls an Arms Depot on `sprocket` and a Goblin Piker, and it is the
-- beginning of her upkeep. Answers the Depot and the Piker.
crankBoard :: Printing.Printing -> Printing.Printing -> Designation.Designation -> (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId)
crankBoard depot piker sprocket =
  let (pikerId, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
      (depotId, g2) = S.addPermanent depot S.alice g1
      assembled = onSprocket sprocket depotId g2
   in ( assembled
          { GameState.turn =
              (GameState.turn assembled)
                { TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          },
        depotId,
        pikerId
      )

-- The upkeep's crank, then everything it triggered resolved.
upkeep :: Game.Type.Game ()
upkeep = Engine.runTurnBasedActions (Phase.Beginning BeginningStep.Upkeep) >> Engine.priorityLoop

-- The Gatherer rulings' crank at the beginning of the upkeep.
crankSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
crankSpec s registry = Spec.describe s "Crank" $ do
  Spec.it s "the CRANK! counter moves from the third sprocket to the first, cranking Arms Depot there" $ do
    depot <- S.printingOf s registry "Arms Depot"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, depotId, pikerId) = crankBoard depot piker Designation.Sprocket1
        (after, asked) = driving [] id [pikerId] gs upkeep
    -- THE GAMEPLAY ASSERTION: the Depot's ability resolved onto the Piker.
    Spec.assertEqWith s "two +1/+1 counters on the Piker" (plusCounters pikerId after) 2
    Spec.assertEqWith s "the Depot was offered to crank" (cranksOffered asked) [[depotId]]
    Spec.assertEqWith s "the counter is on the first sprocket" (Contraption.crankCounterOf S.alice after) Designation.Sprocket1
  Spec.it s "a Contraption on another sprocket is not cranked" $ do
    depot <- S.printingOf s registry "Arms Depot"
    piker <- S.printingOf s registry "Goblin Piker"
    -- The board above, differing only in the Depot's sprocket.
    let (gs, _, pikerId) = crankBoard depot piker Designation.Sprocket2
        (after, asked) = driving [] id [pikerId] gs upkeep
    Spec.assertEqWith s "no counters on the Piker" (plusCounters pikerId after) 0
    Spec.assertEqWith s "nothing offered" (cranksOffered asked) []
    Spec.assertEqWith s "but the counter still moved" (Contraption.crankCounterOf S.alice after) Designation.Sprocket1
  Spec.it s "cranking is optional" $ do
    depot <- S.printingOf s registry "Arms Depot"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, depotId, pikerId) = crankBoard depot piker Designation.Sprocket1
        (after, asked) = driving [] (const []) [pikerId] gs upkeep
    Spec.assertEqWith s "declined, so no counters" (plusCounters pikerId after) 0
    Spec.assertEqWith s "though the Depot was offered" (cranksOffered asked) [[depotId]]
  Spec.it s "a player who controls no Contraption keeps the counter where it is" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (_, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        gs =
          g1
            { GameState.turn =
                (GameState.turn g1)
                  { TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep,
                    TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.priority = Just S.alice
                  }
            }
        (after, _) = driving [] id [] gs upkeep
    Spec.assertEqWith s "still the third sprocket" (Contraption.crankCounterOf S.alice after) Designation.Sprocket3
  Spec.it s "the turn machinery itself cranks as the upkeep begins" $ do
    depot <- S.printingOf s registry "Arms Depot"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, depotId, pikerId) = crankBoard depot piker Designation.Sprocket1
        (after, asked) = driving [] id [pikerId] gs Engine.runStep
    Spec.assertEqWith s "the Depot was offered to crank" (cranksOffered asked) [[depotId]]
    Spec.assertEqWith s "and its ability resolved in the upkeep" (plusCounters pikerId after) 2

-- alice controls Clock of DOOOOOOOOOOOOM!, four Mountains and a Goblin Piker,
-- in her precombat main phase, and an Arms Depot on `sprocket` if given.
-- Answers the board, the Clock and the Piker.
clockBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Maybe (Printing.Printing, Designation.Designation) -> (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId)
clockBoard clock mountain piker depot =
  let (clockId, g1) = S.addPermanent clock S.alice (S.landsInPlay mountain 4)
      (pikerId, g2) = S.addPermanent piker S.alice g1
      withDepot = case depot of
        Nothing -> g2
        Just (printing, sprocket) ->
          let (depotId, g3) = S.addPermanent printing S.alice g2
           in onSprocket sprocket depotId g3
   in ( withDepot
          { GameState.turn =
              (GameState.turn withDepot)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          },
        clockId,
        pikerId
      )

-- Activate the Clock's one ability, then resolve everything.
activateClock :: Printing.Printing -> ObjectId.ObjectId -> Game.Type.Game ()
activateClock clock clockId = case Face.activatedAbilities (S.combinedFace clock) of
  ability : _ -> Activate.activateAbility S.alice clockId ability >> Engine.priorityLoop
  [] -> pure ()

-- Clock of DOOOOOOOOOOOOM!: the crank as an activated ability, per its
-- 2018-01-19 rulings.
clockSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
clockSpec s registry = Spec.describe s "Clock of DOOOOOOOOOOOOM!" $ do
  Spec.it s "the Clock moves the CRANK! counter and cranks Arms Depot in the main phase" $ do
    clock <- S.printingOf s registry "Clock of DOOOOOOOOOOOOM!"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    depot <- S.printingOf s registry "Arms Depot"
    let (gs, clockId, pikerId) = clockBoard clock mountain piker (Just (depot, Designation.Sprocket1))
        (after, asked) = driving [] id [pikerId] gs (activateClock clock clockId)
    -- THE GAMEPLAY ASSERTION: the Depot's ability resolved onto the Piker.
    Spec.assertEqWith s "two +1/+1 counters on the Piker" (plusCounters pikerId after) 2
    Spec.assertEqWith s "one Depot offered to crank" (fmap length (cranksOffered asked)) [1]
    Spec.assertEqWith s "the counter is on the first sprocket" (Contraption.crankCounterOf S.alice after) Designation.Sprocket1
  Spec.it s "with no Contraption, the Clock still moves the CRANK! counter" $ do
    clock <- S.printingOf s registry "Clock of DOOOOOOOOOOOOM!"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, clockId, pikerId) = clockBoard clock mountain piker Nothing
        (after, asked) = driving [] id [pikerId] gs (activateClock clock clockId)
    Spec.assertEqWith s "the counter moved to the first sprocket" (Contraption.crankCounterOf S.alice after) Designation.Sprocket1
    Spec.assertEqWith s "nothing offered" (cranksOffered asked) []
    Spec.assertEqWith s "and the Clock was tapped for it" (fmap Object.tapped (Game.lookupObject clockId after)) (Just TapState.Tapped)

-- Steamflogger Boss: its lord half and its replacement.
bossSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
bossSpec s registry = Spec.describe s "Steamflogger Boss" $ do
  Spec.it s "a Rigger alice controls assembles two Contraptions under the Boss, one without it" $ do
    boss <- S.printingOf s registry "Steamflogger Boss"
    rigger <- S.printingOf s registry "Wrench-Rigger"
    depot <- S.printingOf s registry "Arms Depot"
    mountain <- S.printingOf s registry "Mountain"
    let base = withDepots depot 3 S.alice (S.landsInPlay mountain 1)
        bossed = snd (S.addPermanent boss S.alice base)
        run board =
          let (gs, spellId) = S.handOne rigger board
           in driving [Designation.Sprocket2, Designation.Sprocket1] id [] gs (S.cast S.alice spellId >> Engine.priorityLoop)
        (withBoss, askedWith) = run bossed
        (without, askedWithout) = run base
    -- THE GAMEPLAY ASSERTION: two Depots under the Boss, each on its own
    -- sprocket as chosen; one without it.
    Spec.assertEqWith s "two Depots, on the sprockets chosen for each" (Set.fromList (depotsOn withBoss)) (Set.fromList [Set.singleton Designation.Sprocket2, Set.singleton Designation.Sprocket1])
    Spec.assertEqWith s "one Depot without the Boss" (depotsOn without) [Set.singleton Designation.Sprocket2]
    Spec.assertEqWith s "a sprocket asked for each" (fmap length (sprocketsOffered askedWith), fmap length (sprocketsOffered askedWithout)) ([3, 3], [3])
    Spec.assertEqWith s "one card left in the deck under the Boss" (length (Game.sideDeckOf SideDeck.Contraption S.alice withBoss)) 1
  Spec.it s "CR 608.2h a Rigger that left before its trigger resolved still assembles as a Rigger alice controlled" $ do
    boss <- S.printingOf s registry "Steamflogger Boss"
    rigger <- S.printingOf s registry "Wrench-Rigger"
    depot <- S.printingOf s registry "Arms Depot"
    mountain <- S.printingOf s registry "Mountain"
    let base = withDepots depot 3 S.alice (S.landsInPlay mountain 1)
        run board =
          let (gs, spellId) = S.handOne rigger board
              riggerGone = do
                S.cast S.alice spellId
                Monad.void Stack.resolveTop
                Monad.void (Engine.placePendingTriggers [])
                g <- State.get
                Monad.forM_ (filter (\oid -> Projection.namesOf oid g == Set.singleton (CardName.MkCardName (Text.pack "Wrench-Rigger"))) (Set.toList (GameState.battlefield g))) $ \oid ->
                  Event.changeZone Settle.none oid Zone.Graveyard
                Engine.priorityLoop
           in driving [Designation.Sprocket2, Designation.Sprocket1] id [] gs riggerGone
        (withBoss, _) = run (snd (S.addPermanent boss S.alice base))
        (without, _) = run base
    -- THE GAMEPLAY ASSERTION: the Boss reads the departed Rigger's last known
    -- information, so two Depots; without the Boss, one.
    Spec.assertEqWith s "two Depots under the Boss" (length (depotsOn withBoss)) 2
    Spec.assertEqWith s "one without it" (length (depotsOn without)) 1
    Spec.assertEqWith s "and the Rigger is in the graveyard" (length (Game.zoneMembers Zone.Graveyard S.alice withBoss)) 1
  Spec.it s "an opponent's Boss does not double alice's Rigger" $ do
    boss <- S.printingOf s registry "Steamflogger Boss"
    rigger <- S.printingOf s registry "Wrench-Rigger"
    depot <- S.printingOf s registry "Arms Depot"
    mountain <- S.printingOf s registry "Mountain"
    -- The first case's Boss board, differing only in who controls the Boss.
    let board = snd (S.addPermanent boss S.bob (withDepots depot 3 S.alice (S.landsInPlay mountain 1)))
        (gs, spellId) = S.handOne rigger board
        (after, _) = driving [Designation.Sprocket2, Designation.Sprocket1] id [] gs (S.cast S.alice spellId >> Engine.priorityLoop)
    Spec.assertEqWith s "alice's Rigger, out of reach of bob's Boss: one Depot" (depotsOn after) [Set.singleton Designation.Sprocket2]
  Spec.it s "the Boss does not double a player's assembly" $ do
    boss <- S.printingOf s registry "Steamflogger Boss"
    pick <- S.printingOf s registry "First Pick"
    depot <- S.printingOf s registry "Arms Depot"
    forest <- S.printingOf s registry "Forest"
    ornithopter <- S.printingOf s registry "Ornithopter"
    let (thopter, board) = S.addPermanent ornithopter S.bob (withDepots depot 3 S.alice (S.landsInPlay forest 4))
        bossed = snd (S.addPermanent boss S.alice board)
        (gs, spellId) = S.handOne pick bossed
        (after, _) = driving [] id [thopter] gs (S.cast S.alice spellId >> Engine.priorityLoop)
    Spec.assertEqWith s "First Pick's controller, not a Rigger, assembles: one Depot" (length (depotsOn after)) 1
  Spec.it s "other Riggers alice controls get +1/+0 and haste, and the Boss does not" $ do
    boss <- S.printingOf s registry "Steamflogger Boss"
    rigger <- S.printingOf s registry "Wrench-Rigger"
    let (riggerId, g1) = S.addPermanent rigger S.alice (Setup.emptyGame S.bothPlayers)
        (bossId, g2) = S.addPermanent boss S.alice g1
        (bobsRigger, gs) = S.addPermanent rigger S.bob g2
    Spec.assertEqWith s "the Wrench-Rigger is 2/1" (Projection.powerOf riggerId gs, Projection.toughnessOf riggerId gs) (Just 2, Just 1)
    Spec.assertBool s (Projection.hasKeyword Keyword.Haste riggerId gs) "and has haste"
    Spec.assertEqWith s "the Boss itself is 3/3" (Projection.powerOf bossId gs, Projection.toughnessOf bossId gs) (Just 3, Just 3)
    Spec.assertBool s (not (Projection.hasKeyword Keyword.Haste bossId gs)) "without haste"
    Spec.assertEqWith s "bob's Rigger is 1/1" (Projection.powerOf bobsRigger gs) (Just 1)

-- Put this permanent on this sprocket, as an assemble would have.
onSprocket :: Designation.Designation -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
onSprocket sprocket oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.insert sprocket (Object.designations o)}) oid (GameState.objects gs)}

-- The Unstable FAQ's reassemble.
reassembleSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
reassembleSpec s registry = Spec.describe s "Reassemble" $ do
  Spec.it s "Cogmentor moves alice's Arms Depot onto another of her sprockets, where her next crank finds it" $ do
    cogmentor <- S.printingOf s registry "Cogmentor"
    depot <- S.printingOf s registry "Arms Depot"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (cogId, g1) = S.addPermanent cogmentor S.alice (S.landsInPlay mountain 4)
        (pikerId, g2) = S.addPermanent piker S.alice g1
        (depotId, g3) = S.addPermanent depot S.alice g2
        board = onSprocket Designation.Sprocket2 depotId g3
        gs = board {GameState.turn = (GameState.turn board) {TurnRegisters.phase = Phase.PrecombatMain, TurnRegisters.activePlayer = S.alice, TurnRegisters.priority = Just S.alice}}
        toUpkeep g = g {GameState.turn = (GameState.turn g) {TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep}}
        game = do
          Monad.forM_ (take 1 (Face.activatedAbilities (S.combinedFace cogmentor))) $ \ability ->
            Activate.activateAbility S.alice cogId ability >> Engine.priorityLoop
          State.modify' toUpkeep
          upkeep
        (after, asked) = driving [Designation.Sprocket1] id [depotId, pikerId] gs game
    -- THE GAMEPLAY ASSERTION: the CRANK! counter moves from the third sprocket
    -- to the first, where the reassembled Depot now is, and cranks it.
    Spec.assertEqWith s "two +1/+1 counters on the Piker" (plusCounters pikerId after) 2
    Spec.assertEqWith s "the Depot is on the first sprocket alone" (depotsOn after) [Set.singleton Designation.Sprocket1]
    Spec.assertEqWith s "offered alice's two other sprockets" (sprocketsOffered asked) [[Designation.Sprocket1, Designation.Sprocket3]]
    Spec.assertEqWith s "the same Depot, never having left the battlefield" (Game.zoneOf depotId after) (Just Zone.Battlefield)
  Spec.it s "Suspicious Nanny's combat damage takes bob's Arms Depot onto any of alice's sprockets" $ do
    nanny <- S.printingOf s registry "Suspicious Nanny"
    depot <- S.printingOf s registry "Arms Depot"
    let (board, _, _) = S.combatBoardOf [nanny] []
        (depotId, g1) = S.addPermanent depot S.bob board
        gs = onSprocket Designation.Sprocket2 depotId g1
        (after, asked) = driving [Designation.Sprocket2] id [depotId] gs S.combatGame
    -- THE GAMEPLAY ASSERTION: alice controls the Depot, on the sprocket she
    -- chose, the one it was on included.
    Spec.assertEqWith s "alice controls the Depot" (Projection.controllerOf depotId after) (Just S.alice)
    Spec.assertEqWith s "on her second sprocket" (depotsOn after) [Set.singleton Designation.Sprocket2]
    Spec.assertEqWith s "offered all three of her sprockets" (sprocketsOffered asked) [[Designation.Sprocket1, Designation.Sprocket2, Designation.Sprocket3]]
    Spec.assertEqWith s "after the Nanny dealt bob 3 combat damage" (S.lifeOf S.bob after) (Just 17)

-- The Unstable FAQ's scrapyard.
scrapyardSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
scrapyardSpec s registry = Spec.describe s "Scrapyard" $ do
  Spec.it s "a Contraption leaving the battlefield for the graveyard goes to the scrapyard" $ do
    depot <- S.printingOf s registry "Arms Depot"
    let (depotId, gs) = S.addPermanent depot S.alice (Setup.emptyGame S.bothPlayers)
        binned = S.runPure S.identityAnswer gs (Event.changeZone Settle.none depotId Zone.Graveyard)
        exiled = S.runPure S.identityAnswer gs (Event.changeZone Settle.none depotId Zone.Exile)
    Spec.assertEqWith s "nothing in the graveyard" (Game.zoneMembers Zone.Graveyard S.alice binned) []
    Spec.assertEqWith s "one card in the command zone" (Set.size (GameState.command binned)) 1
    Spec.assertEqWith s "but exile is exile" (Set.size (GameState.exile exiled)) 1
  Spec.it s "a Contraption on no sprocket heads to the scrapyard as state is next checked" $ do
    depot <- S.printingOf s registry "Arms Depot"
    let (unassembledId, g1) = S.addPermanent depot S.alice (Setup.emptyGame S.bothPlayers)
        (assembledId, gs) = S.addPermanent depot S.alice g1
        onOne = gs {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.insert Designation.Sprocket1 (Object.designations o)}) assembledId (GameState.objects gs)}
        checked = S.runPure S.identityAnswer onOne (Sba.checkStateBasedActions S.insteadOfLoss)
    Spec.assertBool s (not (Set.member unassembledId (GameState.battlefield checked))) "the Depot on no sprocket left the battlefield"
    Spec.assertEqWith s "for the scrapyard" (Set.size (GameState.command checked)) 1
    Spec.assertBool s (Set.member assembledId (GameState.battlefield checked)) "and the one on a sprocket stayed"
  Spec.it s "a copy of a Contraption was not assembled, and its card goes to the graveyard" $ do
    depot <- S.printingOf s registry "Arms Depot"
    metamorph <- S.printingOf s registry "Phyrexian Metamorph"
    let (original, board) = S.addPermanent depot S.alice (Setup.emptyGame S.bothPlayers)
        assembled = board {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.insert Designation.Sprocket1 (Object.designations o)}) original (GameState.objects board)}
        copyAnswer :: Prompt.Prompt r -> r
        copyAnswer p = case p of
          Prompt.ChooseCopyTarget {} -> Just original
          _ -> S.identityAnswer p
        (_, staged) = S.spellOnStack metamorph S.alice assembled
        entered = S.runPure copyAnswer staged (Stack.resolveTop >> Sba.checkStateBasedActions S.insteadOfLoss)
    Spec.assertEqWith s "the Metamorph card is in alice's graveyard" (length (Game.zoneMembers Zone.Graveyard S.alice entered)) 1
    Spec.assertEqWith s "nothing went to the scrapyard" (GameState.command entered) Set.empty
    Spec.assertBool s (Set.member original (GameState.battlefield entered)) "and the assembled Depot stayed"

-- The Contraption deck across CR 728's restart and CR 730's subgames, read as
-- CR 728.2 and CR 730.2a / 730.5a read the Attraction deck.
newGameSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
newGameSpec s registry = Spec.describe s "A new game" $ do
  Spec.it s "CR 728.2 a restart puts every Contraption card back in its owner's Contraption deck" $ do
    depot <- S.printingOf s registry "Arms Depot"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, pikerId) = crankBoard depot piker Designation.Sprocket1
        -- One upkeep first, so the counter has left the third sprocket.
        (cranked, _) = driving [] id [pikerId] gs upkeep
        board = withDepots depot 1 S.alice cranked
        restarted = S.runPure S.identityAnswer board (Setup.restartGame (Resolve.performHandAction Resolve.noSubgame) Set.empty S.alice)
    Spec.assertEqWith s "the counter had moved to the first sprocket" (Contraption.crankCounterOf S.alice board) Designation.Sprocket1
    Spec.assertEqWith s "both Depots are in alice's Contraption deck" (length (Game.sideDeckOf SideDeck.Contraption S.alice restarted)) 2
    Spec.assertEqWith s "and neither is on the battlefield" (S.countOnBattlefieldByName armsDepot S.alice restarted) 0
    Spec.assertEqWith s "the CRANK! counter is back on the third sprocket" (Contraption.crankCounterOf S.alice restarted) Designation.Sprocket3
  Spec.it s "CR 730.2a a subgame takes the Contraption deck, and CR 730.5a gives it back" $ do
    depot <- S.printingOf s registry "Arms Depot"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, assembled, pikerId) = crankBoard depot piker Designation.Sprocket1
        (cranked, _) = driving [] id [pikerId] gs upkeep
        parent = withDepots depot 1 S.alice cranked
        sub = S.runPure S.identityAnswer (Setup.subgameStateFrom S.alice parent) (Setup.startGameFromCards (Resolve.performHandAction Resolve.noSubgame) Set.empty)
        back = Setup.funnelBack sub parent
    Spec.assertEqWith s "CR 730.2a: the deck is in the subgame" (length (Game.sideDeckOf SideDeck.Contraption S.alice sub)) 1
    Spec.assertBool s (Maybe.isNothing (Game.lookupObject assembled sub)) "and the assembled one stayed behind"
    Spec.assertEqWith s "CR 730.5a: the deck is back" (length (Game.sideDeckOf SideDeck.Contraption S.alice back)) 1
    Spec.assertEqWith s "and the assembled one never moved" (Game.zoneOf assembled back) (Just Zone.Battlefield)
    Spec.assertEqWith s "the subgame's CRANK! counter starts on the third sprocket" (Contraption.crankCounterOf S.alice sub) Designation.Sprocket3
    Spec.assertEqWith s "and the main game's is where it was" (Contraption.crankCounterOf S.alice back) Designation.Sprocket1
