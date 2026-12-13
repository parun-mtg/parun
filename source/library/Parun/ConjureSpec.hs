{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Alchemy's conjure keyword action -- Parun.Types.Conjure,
-- Parun.Types.ConjureDestination and Parun.Types.CardSelection,
-- Parun.Engine.Resolve's Effect.Conjure arm, and Parun.Engine.Event's conjure and
-- mintCard (the mint CR 400.11c's wish shares, which Parun.OutsideTheGameSpec
-- drives from the other side).
--
-- Gameplay-level throughout: the cases left here put a printed Kari Zev, Crew of
-- Two on the battlefield and attack, and enter a printed Fear of Change, whose
-- conjure picks from the Oracle card reference an interpreter holds. Every other
-- conjure behaviour is a scenario under data/scenarios/conjure/ (the Thopterist,
-- Shellfish Scholar, Foundry Groundbreaker, Gyox, Calim and Mine Security cases,
-- and the duplicates of a Clone).
--
module Parun.ConjureSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Interpreter as Interpreter
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Parun.CounterspellSpec's bitterblossomChain, which is the shape both cases
-- want: record the step's beginning, settle the trigger onto the stack, then run
-- the priority loop so it resolves.
upkeepOf :: GameState.GameState -> GameState.GameState
upkeepOf gs =
  let upkeep = Phase.Beginning BeginningStep.Upkeep
      begun =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.alice))
          ( gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = upkeep,
                      TurnRegisters.activePlayer = S.alice
                    }
              }
          )
   in settleTriggers begun

-- upkeepOf's tail on its own: settle whatever is pending onto the stack (CR
-- 603.3b) and run the priority loop until it has all resolved. The two cases
-- below need it without a step beginning, their triggers firing off an entry and
-- off a cast.
settleTriggers :: GameState.GameState -> GameState.GameState
settleTriggers gs =
  let onStack = S.runPure S.identityAnswer gs Engine.settleForPriority
   in S.runPure S.identityAnswer onStack Engine.priorityLoop

lightningBolt :: CardName.CardName
lightningBolt = CardName.MkCardName (Text.pack "Lightning Bolt")

namesIn :: (Stack.HasCallStack) => Zone.Zone -> GameState.GameState -> [CardName.CardName]
namesIn zone gs = fmap (\oid -> S.soleFaceName oid gs) (Game.zoneMembers zone S.alice gs)

namedIn :: (Stack.HasCallStack) => CardName.CardName -> Zone.Zone -> GameState.GameState -> [ObjectId.ObjectId]
namedIn name zone gs = filter (\oid -> S.soleFaceName oid gs == name) (Game.zoneMembers zone S.alice gs)

-- Whole steps until `phase` is current, bounded like Parun.Support's combatGame.
runStepsUntil :: Phase.Phase -> Game.Type.Game ()
runStepsUntil phase =
  let go n = do
        gs <- State.get
        Monad.unless (n <= (0 :: Int) || TurnRegisters.phase (GameState.turn gs) == phase || Maybe.isJust (GameState.result gs)) (Engine.runStep >> go (n - 1))
   in go 24

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Conjure" $ do
  -- Kari Zev's conjured Ragavan's own trigger: "Whenever Ragavan deals combat damage to
  -- a player, create a Treasure token and exile the top card of that player's
  -- library. Until end of turn, you may cast that card." CR 601.3 / 305.9: the
  -- permission's verb is Cast, so a nonland card is castable (the Treasure pays
  -- its {R}) and a land is not playable. The pair differs only in bob's top card.
  Spec.it s "CR 305.9 Ragavan's exiled card may be cast, and an exiled land may not be played" $ do
    bolt <- S.printingOf s registry "Lightning Bolt"
    mountain <- S.printingOf s registry "Mountain"
    let setup = S.duel S.beginningOfCombat [S.settled "kari" "Kari Zev, Crew of Two"] []
        script = S.turn 1 [S.on S.declareAttackers S.alice (S.attack [S.aliasRef "kari"])]
        exiledAfter top = do
          built <- S.buildBoardOrFail s registry setup
          let stocked = built {Staged.state = snd (S.addLibraryCard top S.bob (Staged.state built))}
          (_, gs) <- S.runScriptOrFail s script stocked (runStepsUntil S.postcombatMain)
          pure
            ( Game.zoneMembers Zone.Exile S.bob gs,
              gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.priority = Just S.alice
                      }
                }
            )
        playsLand oid gs = any (\action -> case action of Action.Play played _ -> played == oid; _ -> False) (Action.legalActions S.alice gs)
    (bolts, boltGame) <- exiledAfter bolt
    (mountains, mountainGame) <- exiledAfter mountain
    Spec.assertEqWith
      s
      "CR 601.3 the exiled Lightning Bolt is castable and the exiled Mountain is not playable"
      (fmap (\oid -> castOffered oid lightningBolt boltGame) bolts, fmap (\x -> playsLand x mountainGame) mountains)
      ([True], [False])
  -- Fear of Change ({G}{U} Enchantment Creature -- Nightmare, 2/3, "When this
  -- creature enters or dies, exile another creature you control. If you do,
  -- conjure a random creature card with mana value X onto the battlefield,
  -- where X is 2 plus the exiled creature's mana value."), Oracle text verified
  -- on Scryfall 2026-11-30. The REFERENCE pick (CR 108.1): no card
  -- is written out, and the candidates come off the interpreter's registry.
  --
  -- The reference is a fixture of four, so the filter has something to refuse
  -- on each axis: a Goblin Piker is a creature at the exiled Piker's own mana
  -- value, 2 rather than 2 plus 2, and Ancient Vendetta is mana value 4 but no
  -- creature. The answerer names the first of Goblin Piker, Ancient Vendetta and
  -- Giant Spider it is offered, so an offer the filter did not narrow conjures
  -- no Spider, and an engine that rolled the pick itself lands on the offer's
  -- head, Hill Giant.
  Spec.it s "a conjure from the reference offers the creature cards at 2 plus the exiled mana value, and conjures the one randomness named" $ do
    (final, offers) <- fearOfChangeRun s registry True False
    Spec.assertEqWith
      s
      "the Giant Spider randomness named entered the battlefield under alice"
      (length (namedIn giantSpider Zone.Battlefield final))
      1
    Spec.assertEqWith
      s
      "the other Goblin Piker is what the trigger exiled"
      (length (namedIn goblinPiker Zone.Exile final), length (namedIn goblinPiker Zone.Battlefield final))
      (1, 0)
    -- Supporting, and LAST: the offer, recorded off the prompt since the
    -- candidate list is not readable off the board.
    Spec.assertEqWith
      s
      "offered the mana value 4 creature cards of the reference, once"
      offers
      [[hillGiant, giantSpider]]
  -- The pair above with the one difference: no other creature to exile, so the
  -- "if you do" fails and nothing is conjured.
  Spec.it s "a conjure from the reference behind an exile that found nothing conjures nothing" $ do
    (final, _) <- fearOfChangeRun s registry False False
    Spec.assertEqWith
      s
      "nothing but Fear of Change is on alice's battlefield"
      (namesIn Zone.Battlefield final)
      [fearOfChange]
  -- The first case's board with a reference that LIES, offering all four cards;
  -- randomness names the Goblin Piker, which the filter does not admit. Filtered,
  -- not trusted: the conjure checks the card it is handed back and conjures
  -- nothing.
  Spec.it s "a conjure from the reference refuses a card the reference offered outside its filter" $ do
    (final, offers) <- fearOfChangeRun s registry True True
    Spec.assertEqWith
      s
      "the offered Goblin Piker did not enter, and nothing else did"
      (namesIn Zone.Battlefield final)
      [fearOfChange]
    Spec.assertEqWith
      s
      "the lying reference was what offered it"
      offers
      [[goblinPiker, hillGiant, ancientVendetta, giantSpider]]

fearOfChange :: CardName.CardName
fearOfChange = CardName.MkCardName (Text.pack "Fear of Change")

giantSpider :: CardName.CardName
giantSpider = CardName.MkCardName (Text.pack "Giant Spider")

ancientVendetta :: CardName.CardName
ancientVendetta = CardName.MkCardName (Text.pack "Ancient Vendetta")

-- Fear of Change enters under alice, beside a Goblin Piker of hers where
-- `withPiker` says so, and its trigger resolves through
-- Parun.Interpreter.lookingUpCards over a FIXTURE reference: Goblin Piker, Hill
-- Giant, Ancient Vendetta and Giant Spider, in that order. Where `lying` says
-- so, Prompt.ReferenceCards is answered with all four instead. Randomness is
-- answered with the first of Goblin Piker, Ancient Vendetta and Giant Spider
-- offered, FILTERED out of the offer, and the head otherwise; every offer is
-- logged.
fearOfChangeRun :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> Bool -> m (GameState.GameState, [[CardName.CardName]])
fearOfChangeRun s registry withPiker lying = do
  fear <- S.printingOf s registry "Fear of Change"
  piker <- S.printingOf s registry "Goblin Piker"
  reference <- mapM (S.cardOf s registry) ["Goblin Piker", "Hill Giant", "Ancient Vendetta", "Giant Spider"]
  let board0 = if withPiker then snd (S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)) else Setup.emptyGame S.bothPlayers
      (_, entered) = S.entersWithTrigger fear S.alice board0
      fixture = S.fixtureRegistry reference
      answer :: Asked.Asked GameState.GameState r -> State.State [[CardName.CardName]] r
      answer asked = case Asked.prompt asked of
        Prompt.RandomCard offered -> do
          State.modify' (NonEmpty.toList offered :)
          pure (Maybe.fromMaybe (NonEmpty.head offered) (List.find (\x -> elem x (NonEmpty.toList offered)) [goblinPiker, ancientVendetta, giantSpider]))
        p -> pure (S.identityAnswer p)
      asking :: (Stack.HasCallStack) => Asked.Asked GameState.GameState r -> State.State [[CardName.CardName]] r
      asking asked = case Asked.prompt asked of
        Prompt.ReferenceCards {}
          | lying -> pure (fmap S.nameOf reference)
        _ -> Interpreter.lookingUpCards fixture S.unreachableCorpus answer asked
      run = do
        (_, settled) <- Engine.runGameAsked asking entered Engine.settleForPriority
        Engine.runGameAsked asking settled Engine.priorityLoop
      ((_, final), logged) = State.runState run []
  pure (final, reverse logged)

goblinPiker :: CardName.CardName
goblinPiker = CardName.MkCardName (Text.pack "Goblin Piker")

hillGiant :: CardName.CardName
hillGiant = CardName.MkCardName (Text.pack "Hill Giant")

-- Is casting this card as the named half among alice's legal actions, with
-- priority hers? The offer, which Cast.castable asked of a name does not check.
castOffered :: ObjectId.ObjectId -> CardName.CardName -> GameState.GameState -> Bool
castOffered oid name gs =
  elem
    (Action.Cast oid name Facing.FaceUp)
    ( Action.legalActions
        S.alice
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.priority = Just S.alice
                }
          }
    )
