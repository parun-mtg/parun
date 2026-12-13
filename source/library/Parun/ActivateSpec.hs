{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Activate: activating an ability onto the stack, summoning-sickness
-- gating, and the CR 605 mana-ability exclusion from stack activations. Also the
-- differential that pins Action.legalActions' hoisted enumeration to the answer
-- its unhoisted wrappers give, at hoistDifferentialSpec.
module Parun.ActivateSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Either as Either
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Trigger as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Target as Target
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as A
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Board as Board
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Move as Move
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ScenarioFailure as ScenarioFailure
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- Finds as many matching library cards as the search allows, off the head of the
-- offered list, else fails to find.
findFirst :: Prompt.Prompt r -> r
findFirst p = case p of
  Prompt.Search _ _ matches cap -> List.genericTake cap matches
  _ -> S.identityAnswer p

-- Answers ChooseModes with the empty selection, which is an illegal answer to
-- any selection demanding one or more -- the reject-not-repair trigger.
chooseNoModes :: Prompt.Prompt r -> r
chooseNoModes p = case p of
  Prompt.ChooseModes {} -> Seq.empty
  _ -> S.identityAnswer p

-- The single ability of a printing (all M3e gates have exactly one). Total: the
-- empty-ability fallback is unreachable in these fixtures, and honors the
-- no-partial-functions rule (no `error`).
theAbility :: Printing.Printing -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
theAbility p = case Face.activatedAbilities (S.combinedFace p) of
  ab : _ -> ab
  [] -> ActivatedAbility.MkActivatedAbility (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []) [] [] Nothing (Mint.oneMode Seq.empty) [] (Activator.Related PlayerRelation.You) Nothing Nothing Nothing Copyability.Copyable Nothing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Activate" $ do
  hoistDifferentialSpec s registry
  printedActivationRestrictionSpec s registry
  printedActivationOnlyOnceEachTurnSpec s registry
  printedActivationThresholdReductionSpec s registry
  printedActivationCombatPointSpec s registry
  printedActivationTurnScopeSpec s registry
  variableActivationCostSpec s registry
  abilityCeilingSpec s registry
  textChangedTargetSpec s registry
  graveyardEffectZoneSpec s registry
  craftSpec s registry
  ownManaCostKeywordSpec s registry
  outlastSpec s registry
  kiliTheResourcefulSpec s registry
  anyPlayerActivationSpec s registry
  instantSpeedEquipSpec s registry
  silencedSentinelSpec s registry
  mutedCaptainSpec s registry
  groundedSentrySpec s registry
  hushedWardenSpec s registry
  tetheringCharmSpec s registry
  rememberedModesGateSpec s registry

  Spec.it s "CR 602.5/302.6 a summoning-sick creature's {T} ability is not offered" $ do
    prodigalSorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let (srcId, g0) = S.addPermanent prodigalSorcerer S.alice (Setup.emptyGame S.bothPlayers)
        sick =
          g0
            { GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) srcId (GameState.objects g0),
              GameState.turn =
                (GameState.turn g0)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
    Spec.assertBool s (not (any isActivate (Action.legalActions S.alice sick))) "no Activate offered"

  -- CR 702.6a: "Activate only as a sorcery." CR 307.5 says what that means,
  -- and says it narrowly: "the player must have priority, it must be during
  -- the main phase of their turn, and the stack must be empty."
  Spec.it s "CR 307.5 equip is offered in your own main phase with an empty stack" $ do
    mountain <- S.printingOf s registry "Mountain"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    piker <- S.printingOf s registry "Goblin Piker"
    -- Lands, so the {1} equip cost is payable and the ONLY thing under test
    -- is the timing rider.
    let (_, g0) = S.addPermanent piker S.alice (S.landsInPlay mountain 2)
        (_, g1) = S.addPermanent bonesplitter S.alice g0
        gs =
          g1
            { GameState.turn =
                (GameState.turn g1)
                  { TurnRegisters.priority = Just S.alice,
                    TurnRegisters.phase = Phase.PrecombatMain
                  }
            }
    Spec.assertBool s (any isActivate (Action.legalActions S.alice gs)) "equip offered"

  Spec.it s "CR 307.5 equip is NOT offered outside a main phase" $ do
    mountain <- S.printingOf s registry "Mountain"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    piker <- S.printingOf s registry "Goblin Piker"
    -- Lands, so the {1} equip cost is payable and the ONLY thing under test
    -- is the timing rider.
    let (_, g0) = S.addPermanent piker S.alice (S.landsInPlay mountain 2)
        (_, g1) = S.addPermanent bonesplitter S.alice g0
        gs =
          g1
            { GameState.turn =
                (GameState.turn g1)
                  { TurnRegisters.priority = Just S.alice,
                    TurnRegisters.phase = Phase.Combat CombatStep.DeclareBlockers
                  }
            }
    Spec.assertBool s (not (any isActivate (Action.legalActions S.alice gs))) "no equip during combat"

  Spec.it s "CR 307.5 equip is NOT offered on an opponent's turn" $ do
    mountain <- S.printingOf s registry "Mountain"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    piker <- S.printingOf s registry "Goblin Piker"
    -- Lands, so the {1} equip cost is payable and the ONLY thing under test
    -- is the timing rider.
    let (_, g0) = S.addPermanent piker S.alice (S.landsInPlay mountain 2)
        (_, g1) = S.addPermanent bonesplitter S.alice g0
        gs =
          g1
            { GameState.turn =
                (GameState.turn g1)
                  { TurnRegisters.priority = Just S.alice,
                    TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.activePlayer = S.bob
                  }
            }
    Spec.assertBool s (not (any isActivate (Action.legalActions S.alice gs))) "not on bob's turn"

  Spec.it s "CR 307.5 equip is NOT offered while the stack is not empty" $ do
    mountain <- S.printingOf s registry "Mountain"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    piker <- S.printingOf s registry "Goblin Piker"
    -- Lands, so the {1} equip cost is payable and the ONLY thing under test
    -- is the timing rider.
    let (_, g0) = S.addPermanent piker S.alice (S.landsInPlay mountain 2)
        (_, g1) = S.addPermanent bonesplitter S.alice g0
        (spellId, g2) = S.spellOnStack piker S.alice g1
        gs =
          g2
            { GameState.turn =
                (GameState.turn g2)
                  { TurnRegisters.priority = Just S.alice,
                    TurnRegisters.phase = Phase.PrecombatMain
                  }
            }
    Spec.assertBool s (elem spellId (TurnRegisters.stack (GameState.turn gs))) "the stack really is occupied"
    Spec.assertBool s (not (any isActivate (Action.legalActions S.alice gs))) "no equip with a spell on the stack"

  Spec.it s "CR 602 activating then resolving deals 1 damage and the ability ceases" $ do
    prodigalSorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let (srcId, g0) = S.addPermanent prodigalSorcerer S.alice (Setup.emptyGame S.bothPlayers)
        g1 =
          g0
            { GameState.turn =
                (GameState.turn g0)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        -- identityAnswer's ChooseTargets picks the lowest recipient; with no
        -- creatures but two players, it targets a player. Resolve the stack.
        activated = snd (Engine.runGamePure S.identityAnswer g1 (Activate.activateAbility S.alice srcId (theAbility prodigalSorcerer)))
        resolved = snd (Engine.runGamePure S.identityAnswer activated Stack.resolveTop)
    Spec.assertEqWith s "stack empty after resolution" (TurnRegisters.stack (GameState.turn resolved)) []

  Spec.it s "CR 605.3b a mana ability is not offered as a stack activation" $ do
    llanowarElves <- S.printingOf s registry "Llanowar Elves"
    let (_, g0) = S.addPermanent llanowarElves S.alice (Setup.emptyGame S.bothPlayers)
        g1 =
          g0
            { GameState.turn =
                (GameState.turn g0)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
    Spec.assertBool s (not (any isActivate (Action.legalActions S.alice g1))) "no Activate for the mana ability"

  Spec.it s "CR 602.1b: an activation with a mana cost needs the mana" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let gs = S.landsInPlay mountain 1
        (srcId, gs1) = S.addPermanent piker S.alice gs
        costlyAbility =
          ActivatedAbility.MkActivatedAbility
            { ActivatedAbility.costChoices = [],
              ActivatedAbility.cost =
                Cost.Type.MkCost
                  { Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2]),
                    Cost.Type.components = []
                  },
              ActivatedAbility.modal = Mint.oneMode Seq.empty,
              ActivatedAbility.maximumX = [],
              ActivatedAbility.definedX = Nothing,
              ActivatedAbility.restrictions = [],
              ActivatedAbility.activator = Activator.Related PlayerRelation.You,
              ActivatedAbility.condition = Nothing,
              ActivatedAbility.name = Nothing,
              ActivatedAbility.keyword = Nothing,
              ActivatedAbility.copyability = Copyability.Copyable,
              ActivatedAbility.chosenPlayer = Nothing
            }
    Spec.assertBool s (not (Activatable.activatable S.alice srcId costlyAbility gs1)) "one Mountain cannot pay {2}"

  cyclingSpec s registry
  equipSpec s registry
  ninjutsuSpec s registry

-- Answers every target slot with `who`, so a damage test reads a player's life
-- total rather than whichever recipient happens to sort lowest.
aimAt :: PlayerId.PlayerId -> Prompt.Prompt r -> r
aimAt who p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer who))) sets
  _ -> S.identityAnswer p

-- CR 702.29: cycling, the first activated ability in the pool that is activated
-- from a zone other than the battlefield. Barkhide Mauler is a {4}{G} 4/4 whose
-- only text is "Cycling {2}", so every test below isolates the keyword: the
-- creature half is never cast.
--
-- Alice holds it, two Forests pay the {2}, and her library has a card to draw --
-- otherwise CR 704.5b would end the game around the assertion rather than the
-- draw being observable.
cyclingBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, GameState.GameState)
cyclingBoard s registry = do
  mauler <- S.printingOf s registry "Barkhide Mauler"
  forest <- S.printingOf s registry "Forest"
  piker <- S.printingOf s registry "Goblin Piker"
  let (_, g0) = S.addLibraryCard piker S.alice (S.landsInPlay forest 2)
      (g1, oid) = S.handOne mauler g0
  pure
    ( oid,
      g1
        { GameState.turn =
            (GameState.turn g1)
              { TurnRegisters.priority = Just S.alice
              }
        }
    )

-- CR 509.1: the declare blockers step's turn-based action, under
-- aggressiveAnswer, which blocks the first attacker with every creature bob has;
-- then alice holds priority in that step (CR 509.2). Only now is an attacker
-- blocked or unblocked (CR 509.1h).
withBlockersDeclared :: GameState.GameState -> GameState.GameState
withBlockersDeclared gs =
  Game.overTurn
    ( \registers ->
        registers
          { TurnRegisters.priority = Just S.alice
          }
    )
    ( S.runPure
        S.aggressiveAnswer
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = Phase.Combat CombatStep.DeclareBlockers
                }
          }
        (Combat.declareBlockers S.manaPerformer)
    )

-- The ninjutsu board before the attack is declared: two Islands, the Ninja in
-- hand, a Goblin Piker, bob with nothing. The paired control for every
-- negative, so an offer that appears is CR 702.49a's return component finding a
-- payer and nothing else.
ninjutsuBeforeAttack :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
ninjutsuBeforeAttack s registry = do
  ninja <- S.printingOf s registry "Ninja of the Deep Hours"
  piker <- S.printingOf s registry "Goblin Piker"
  island <- S.printingOf s registry "Island"
  let (g0, ours, _) = S.combatBoardOf [piker] []
      (_, g1) = S.addPermanent island S.alice g0
      (_, g2) = S.addPermanent island S.alice g1
      (ninjaId, g3) = S.addHandCard ninja S.alice g2
      attackerId = case ours of
        oid : _ -> oid
        -- combatBoardOf returns one id per printing given, so this is
        -- unreachable; a bogus id fails the assertions rather than the suite.
        [] -> S.noSource
  pure
    ( ninjaId,
      attackerId,
      g3
        { GameState.turn =
            (GameState.turn g3)
              { TurnRegisters.priority = Just S.alice
              }
        }
    )

-- CR 702.49c's board: ninjutsuBeforeAttack's seats, mana and hand, plus bob's
-- Jace Beleren with three loyalty, so the Piker has two things to attack and the
-- one the Ninja lands on is a fact rather than the only option.
ninjutsuJaceBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
ninjutsuJaceBoard s registry = do
  ninja <- S.printingOf s registry "Ninja of the Deep Hours"
  piker <- S.printingOf s registry "Goblin Piker"
  island <- S.printingOf s registry "Island"
  jace <- S.printingOf s registry "Jace Beleren"
  let (g0, _, theirs) = S.combatBoardOf [piker] [jace]
      jaceId = case theirs of
        oid : _ -> oid
        -- Unreachable, for ninjutsuBeforeAttack's reason.
        [] -> S.noSource
      g1 = S.addCounter CounterKind.Loyalty 3 jaceId g0
      (_, g2) = S.addPermanent island S.alice g1
      (_, g3) = S.addPermanent island S.alice g2
      (ninjaId, g4) = S.addHandCard ninja S.alice g3
  pure
    ( ninjaId,
      jaceId,
      g4
        { GameState.turn =
            (GameState.turn g4)
              { TurnRegisters.priority = Just S.alice
              }
        }
    )

-- Aims every CR 508.1b and CR 508.4 announcement at `target` whenever it is
-- offered; aggressiveAnswer otherwise.
sendAt :: AttackTarget.AttackTarget -> Prompt.Prompt r -> r
sendAt target p = case p of
  Prompt.ChooseAttackTarget _ _ _ options -> if List.elem target (NonEmpty.toList options) then target else NonEmpty.head options
  _ -> S.aggressiveAnswer p

-- The battlefield ids the second state has and the first does not. The ninjutsu
-- effect moves a card out of a hand, so CR 400.7 gives the arriving permanent a
-- NEW id and the hand id cannot be asserted on; the Piker went home as the cost
-- was paid, so the difference across the resolution is exactly the Ninja.
arrivedOnBattlefield :: GameState.GameState -> GameState.GameState -> [ObjectId.ObjectId]
arrivedOnBattlefield before after = Set.toList (Set.difference (GameState.battlefield after) (GameState.battlefield before))

ninjutsuSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
ninjutsuSpec s registry = Spec.describe s "Ninjutsu" $ do
  -- CR 702.49c: the Ninja attacks what the returned creature was attacking. Two
  -- boards differing only in the Piker's declared target, each resolved by an
  -- answerer that would send the Ninja at the OTHER one if asked, so each lands
  -- only because the effect specified the target and nobody was asked.
  Spec.it s "CR 702.49c the Ninja attacks whatever the Piker it returned was attacking" $ do
    (ninjaId, jaceId, g0) <- ninjutsuJaceBoard s registry
    let atJace = AttackTarget.OfPlaneswalker jaceId
        atBob = AttackTarget.OfPlayer S.bob
        declared aimed = withBlockersDeclared (S.runPure (sendAt aimed) g0 (Combat.declareAttackers S.manaPerformer S.alice))
        ninjaTarget aimed asked =
          let gs = declared aimed
           in case Activatable.abilitiesFor ninjaId gs of
                [ability] ->
                  let activated = S.runPure (sendAt asked) gs (Activate.activateAbility S.alice ninjaId ability)
                      resolved = S.runPure (sendAt asked) activated Stack.resolveTop
                   in fmap (\oid -> Map.lookup oid (Combat.Type.attackers (TurnRegisters.combat (GameState.turn resolved)))) (arrivedOnBattlefield activated resolved)
                _ -> []
    Spec.assertEqWith s "CR 702.49c sent at Jace, the Ninja attacks Jace, where the answerer would pick bob" (ninjaTarget atJace atBob) [Just atJace]
    Spec.assertEqWith s "CR 702.49c sent at bob, the Ninja attacks bob, where the answerer would pick Jace" (ninjaTarget atBob atJace) [Just atBob]
    Spec.assertEqWith s "the Piker really was declared at each" (fmap (Map.elems . Combat.Type.attackers . (TurnRegisters.combat . GameState.turn) . declared) [atJace, atBob]) [[atJace], [atBob]]

  -- CR 508.4a: the specified target has left the battlefield by the time the
  -- ability resolves, so the Ninja enters and is never an attacking creature --
  -- rather than being offered bob, which the answerer would take.
  Spec.it s "CR 508.4a the Ninja is not attacking when the Piker's Jace has left" $ do
    (ninjaId, jaceId, g0) <- ninjutsuJaceBoard s registry
    let gs = withBlockersDeclared (S.runPure (sendAt (AttackTarget.OfPlaneswalker jaceId)) g0 (Combat.declareAttackers S.manaPerformer S.alice))
    case Activatable.abilitiesFor ninjaId gs of
      [ability] -> do
        let activated = S.runPure (sendAt (AttackTarget.OfPlayer S.bob)) gs (Activate.activateAbility S.alice ninjaId ability)
            jaceGone = S.runPure S.identityAnswer activated (Event.changeZone Settle.none jaceId Zone.Graveyard)
            resolved = S.runPure (sendAt (AttackTarget.OfPlayer S.bob)) jaceGone Stack.resolveTop
            arrived = arrivedOnBattlefield jaceGone resolved
        Spec.assertEqWith s "CR 508.4a the Ninja entered but is not an attacking creature" (fmap (\oid -> Map.lookup oid (Combat.Type.attackers (TurnRegisters.combat (GameState.turn resolved)))) arrived) [Nothing]
        Spec.assertBool s (not (S.onBattlefield jaceId jaceGone)) "Jace left before the ability resolved"
      _ -> Spec.assertFailure s "expected exactly one ninjutsu ability"

  -- The cost's own gate, against the board one turn-based action earlier. Same
  -- Islands, same hand, same seats: the only difference is whether alice has
  -- declared an attack, so nothing to return is the whole reason.
  Spec.it s "CR 702.49a ninjutsu is not offered with no unblocked attacker to return" $ do
    (ninjaId, _, gs) <- ninjutsuBeforeAttack s registry
    Spec.assertBool s (null (activationsOf ninjaId (Action.legalActions S.alice gs))) "no Activate offered before attackers are declared"

cyclingSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
cyclingSpec s registry = Spec.describe s "Cycling" $ do
  -- CR 702.29a: "Cycling is an activated ability that functions only while
  -- the card with cycling is in a player's hand."
  Spec.it s "CR 702.29a cycling is offered from the hand" $ do
    (_, gs) <- cyclingBoard s registry
    Spec.assertBool s (any isActivate (Action.legalActions S.alice gs)) "an Activate is offered"

  -- "In a PLAYER's hand" is that player's, and CR 108.4 is why this needs
  -- saying: a card in a hand has no controller at all, so an activation gate
  -- written against control would have offered it to nobody -- or, read
  -- loosely, to anybody.
  Spec.it s "CR 702.29a the other player cannot cycle a card in your hand" $ do
    (_, gs) <- cyclingBoard s registry
    Spec.assertBool
      s
      ( not
          ( any
              isActivate
              ( Action.legalActions
                  S.bob
                  gs
                    { GameState.turn =
                        (GameState.turn gs)
                          { TurnRegisters.priority = Just S.bob
                          }
                    }
              )
          )
      )
      "not offered to bob"

  -- The reveal and the move into the hand are read by scenarios/activate/
  -- cr-701-20a-whole-card-braidwood-sextant-fetches-a-forest-and-reveals-it.json;
  -- no check kind reads the order of the log.
  --
  -- CR 701.20b: "reveal that card, put it into your hand" is an ORDER, and the
  -- reveal happens while the card is still in the library, so it precedes the
  -- move in the log.
  Spec.it s "CR 701.20b Braidwood Sextant reveals the Forest before it moves to hand" $ do
    sextant <- S.printingOf s registry "Braidwood Sextant"
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    let (sextantId, g0) = S.addPermanent sextant S.alice (S.landsInPlay island 2)
        (_, g1) = S.addLibraryCard forest S.alice g0
        gs =
          g1
            { GameState.turn =
                (GameState.turn g1)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        activated = S.runPure findFirst gs (Activate.activateAbility S.alice sextantId (theAbility sextant))
        after = S.runPure findFirst activated Stack.resolveTop
    case (List.findIndex (Maybe.isJust . Event.revealOf) (S.eventsOf after), List.findIndex ((== Just Zone.Hand) . fmap ZoneChange.to . Event.movedOf) (S.eventsOf after)) of
      (Just revealed, Just moved) -> Spec.assertBool s (revealed < moved) "the reveal is logged before the move into the hand"
      indices -> Spec.assertFailure s ("expected both a reveal and a move into the hand, got " <> show indices)

  -- CR 602.2a: "The player announces that they are activating the ability.
  -- If an activated ability is being activated from a hidden zone, the card
  -- that has that ability is revealed." CR 400.2 names the hidden zones:
  -- "Library and hand are hidden zones."
  --
  -- The reveal is at ANNOUNCEMENT, which for cycling is before its own cost
  -- discards the card -- so the log shows the Mauler being revealed and only
  -- then moving to the graveyard. Both halves are asserted: an engine that
  -- revealed at the wrong moment would still show the right card.
  Spec.it s "CR 602.2a cycling from hand reveals the Mauler as the ability is announced" $ do
    (oid, gs) <- cyclingBoard s registry
    case Activatable.abilitiesFor oid gs of
      [ability] -> do
        let activated = S.runPure S.identityAnswer gs (Activate.activateAbility S.alice oid ability)
            events = S.eventsOf activated
        Spec.assertEqWith s "Alice revealed Barkhide Mauler" (S.revealsOf activated) [(S.alice, Set.singleton . CardName.MkCardName $ Text.pack "Barkhide Mauler")]
        Spec.assertEqWith s "and the draw has not resolved, so this is the announcement" (length (TurnRegisters.stack (GameState.turn activated))) 1
        case (List.findIndex (Maybe.isJust . Event.revealOf) events, List.findIndex ((== Just Zone.Graveyard) . fmap ZoneChange.to . Event.movedOf) events) of
          (Just revealed, Just discarded) -> Spec.assertBool s (revealed < discarded) "revealed before the cost discarded it"
          indices -> Spec.assertFailure s ("expected both a reveal and a discard, got " <> show indices)
      abilities -> Spec.assertFailure s ("expected one cycling ability, got " <> show (length abilities))

  -- The control, and the reason CR 602.2a needs a zone test rather than
  -- revealing unconditionally: CR 400.2 makes the battlefield a PUBLIC zone,
  -- where every player can already see the card. Prodigal Sorcerer's {T} is
  -- announced the same way and shows nobody anything.
  Spec.it s "CR 400.2 activating from the battlefield reveals nothing" $ do
    prodigalSorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let (srcId, g0) = S.addPermanent prodigalSorcerer S.alice (Setup.emptyGame S.bothPlayers)
        gs =
          g0
            { GameState.turn =
                (GameState.turn g0)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        activated = S.runPure S.identityAnswer gs (Activate.activateAbility S.alice srcId (theAbility prodigalSorcerer))
    Spec.assertEqWith s "the ability is on the stack" (length (TurnRegisters.stack (GameState.turn activated))) 1
    Spec.assertEqWith s "and the battlefield is public, so nothing was revealed" (S.revealsOf activated) []

  -- CR 602.2a's reveal belongs to an activation that HAPPENED. parun's
  -- reject-not-repair guard (an interpreter answering with an illegal mode
  -- set) makes the whole activation a no-op, and the reveal has to go back
  -- with it -- otherwise the log claims Alice showed her opponent a card
  -- over an activation the engine refused.
  --
  -- The ability is hand-built because no card in the pool prints a MODAL
  -- ability activatable from a hidden zone; the Mauler is a real card in a
  -- real hand, which is the part under test.
  Spec.it s "CR 602.2a a rejected activation reveals nothing" $ do
    mauler <- S.printingOf s registry "Barkhide Mauler"
    forest <- S.printingOf s registry "Forest"
    let (g0, oid) = S.handOne mauler (S.landsInPlay forest 2)
        gs =
          g0
            { GameState.turn =
                (GameState.turn g0)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        -- Two fillable modes, choose one: more legal than the count, so
        -- ChooseModes is really asked and a bad answer can really be given.
        -- The modes are empty because what they DO is not under test.
        twoModes =
          ActivatedAbility.MkActivatedAbility
            (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) [])
            []
            []
            Nothing
            ( Modal.MkModal
                (Seq.fromList [Mode.MkMode Seq.empty Map.empty, Mode.MkMode Seq.empty Map.empty])
                (ModeSelection.ChooseExactly 1)
                ModeMemory.NoMemory
                Seq.empty
            )
            []
            (Activator.Related PlayerRelation.You)
            Nothing
            Nothing
            Nothing
            Copyability.Copyable
            Nothing
        after = S.runPure chooseNoModes gs (Activate.activateAbility S.alice oid twoModes)
    Spec.assertEqWith s "the activation was rejected: nothing on the stack" (TurnRegisters.stack (GameState.turn after)) []
    Spec.assertEqWith s "so no reveal survives it either" (S.revealsOf after) []
    Spec.assertEqWith s "and the Mauler is still in her hand" (length (Game.zoneMembers Zone.Hand S.alice after)) 1

-- Answers a target slot with exactly the offered recipient for `oid`, rather
-- than building one: a Pool.Creatures slot tags its candidates ToCreature, and a
-- hand-built recipient of another tag is dropped by CR 608.2b's re-read at
-- resolution with no error. These boards offer several creatures, so
-- S.identityAnswer's head-of-candidates would not discriminate.
aimAtOffered :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtOffered oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) (Just oid) . Recipient.objectOf) . snd) sets
  _ -> S.identityAnswer p

-- CR 702.6 equip, and the cost reducer that is the only thing in the pool able
-- to tell it from an ordinary printed ability.
--
-- Bureau Headmaster ({R}{W} Creature -- Human Assassin 2/2, "Equipment spells
-- you cast cost {1} less to cast." / "Equip abilities you activate cost {1} less
-- to activate", checked against Scryfall on 2026-08-25) is the producer.
-- Fluctuator above is the same shape one keyword over; what this group adds is
-- the keyword itself, since an Equipment produces a byte-identical
-- ActivatedAbility whether the equip is printed or minted, and nothing else in
-- the pool asks which. Synthetic Duplicitous Warblade's case below is that collision built
-- on purpose.
--
-- alice's board: a Bonesplitter (equip {1}), a Goblin Piker to equip, a Withered
-- Wretch ("{1}: Exile target card from a graveyard"), a Goblin Piker in bob's
-- graveyard so the Wretch's slot is fillable, and NO MANA SOURCE OF ANY KIND.
-- Bureau Headmaster rides the Bool; the two boards differ in it and in nothing
-- else.
--
-- WHY THE WRETCH. Its printed {1} is the equip's printed cost exactly, so a
-- reduction that ignored `grantedBy` and reduced every activated ability offers
-- both permanents and one that honours it offers only the Equipment. With the
-- Bonesplitter alone the two readings produce the same board.
--
-- WHY NO MANA. With even one land in play both readings can equip, and what is
-- offered stops discriminating; on nothing at all the difference is offered
-- against not offered rather than two arithmetic answers that agree.
equipBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
equipBoard s registry withHeadmaster = do
  bonesplitter <- S.printingOf s registry "Bonesplitter"
  piker <- S.printingOf s registry "Goblin Piker"
  wretch <- S.printingOf s registry "Withered Wretch"
  headmaster <- S.printingOf s registry "Bureau Headmaster"
  let (pikerId, g0) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
      (splitterId, g1) = S.addPermanent bonesplitter S.alice g0
      (wretchId, g2) = S.addPermanent wretch S.alice g1
      g3 = if withHeadmaster then snd (S.addPermanent headmaster S.alice g2) else g2
      (_, g4) = S.addGraveyardCard piker S.bob g3
  -- The phase is set here rather than left to Setup.emptyGame's untap step,
  -- because CR 702.6a's "activate only as a sorcery" is a real gate (CR 307.5)
  -- and every case below reads what Action.legalActions offers.
  pure
    ( splitterId,
      wretchId,
      pikerId,
      g4
        { GameState.turn =
            (GameState.turn g4)
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.priority = Just S.alice
              }
        }
    )

equipSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
equipSpec s registry = Spec.describe s "Equip" $ do
  -- CR 702.6a: "Equip is an activated ability of Equipment cards. 'Equip [cost]'
  -- means '[Cost]: Attach this permanent to target creature you control.
  -- Activate only as a sorcery.'" The ability is MINTED from the keyword, so
  -- Bonesplitter's card file declares Keyword.Equip and prints no activated
  -- ability at all.
  --
  -- The single-ability match is the trap assertion: a conversion that added the
  -- keyword and left the printed ability behind gives the permanent two equips,
  -- and every gameplay case below passes anyway.
  Spec.it s "CR 702.6a the equip ability is minted from the keyword, not printed" $ do
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    (splitterId, _, _, gs) <- equipBoard s registry False
    Spec.assertEqWith s "the card itself prints no activated ability" (Face.activatedAbilities (S.combinedFace bonesplitter)) []
    case Projection.abilitiesOf splitterId gs of
      [ability] -> do
        Spec.assertEqWith
          s
          "the printed {1}, with nothing appended -- rule 702.6a states no tap symbol"
          (ActivatedAbility.cost ability)
          (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) [])
        Spec.assertEqWith s "and CR 702.6a's 'activate only as a sorcery'" (ActivatedAbility.restrictions ability) [ActivationRestriction.SorcerySpeed]
      abilities -> Spec.assertFailure s ("expected exactly one equip ability, got " <> show (length abilities))

  -- CR 702.6a's "target creature YOU CONTROL", which is the RULE's phrase and
  -- not the card's (CR 115.1e names equip by name for exactly this), and which
  -- is part of target legality rather than decoration. TWO runs on one board
  -- differing only
  -- in which creature the slot is aimed at: bob's War Mammoth is not in the
  -- offered set, so the activation finds no target and the Equipment never
  -- moves, while alice's own Piker on that same board takes the +2/+0. A 3/3
  -- Mammoth against a 2/1 Piker, so an equip that landed on the wrong one is
  -- visible in the power either way.
  Spec.it s "CR 702.6a equip cannot target a creature you do not control" $ do
    (splitterId, _, pikerId, gs) <- equipBoard s registry True
    mammoth <- S.printingOf s registry "War Mammoth"
    let (mammothId, board) = S.addPermanent mammoth S.bob gs
    case Projection.abilitiesOf splitterId board of
      [ability] -> do
        let run victim =
              let activated = S.runPure (aimAtOffered victim) board (Activate.activateAbility S.alice splitterId ability)
               in S.runPure (aimAtOffered victim) activated Stack.resolveTop
            ontoMammoth = run mammothId
            ontoPiker = run pikerId
        Spec.assertEqWith s "bob's Mammoth is still a plain 3/3" (S.powerToughnessOf mammothId ontoMammoth) (Just (3, 3))
        Spec.assertEqWith s "and the Bonesplitter never moved" (fmap Object.attachedTo (Game.lookupObject splitterId ontoMammoth)) (Just Nothing)
        Spec.assertEqWith s "while alice's own Piker, aimed at from the same board, is a 4/1" (S.powerToughnessOf pikerId ontoPiker) (Just (4, 1))
      abilities -> Spec.assertFailure s ("expected exactly one equip ability, got " <> show (length abilities))

  -- The criterion, from the other side, and the case that fails if `grantedBy`
  -- is ignored: Withered Wretch's "{1}: Exile target card from a graveyard" is a
  -- PRINTED activated ability, so rule 702.6a minted nothing and Bureau
  -- Headmaster's sentence does not name it. Same board, same printed cost, same
  -- empty mana -- a reducer that reduced every activated ability offers both.
  Spec.it s "CR 118.7 the reduction does not reach an ability rule 702.6a did not mint" $ do
    (splitterId, wretchId, _, gs) <- equipBoard s registry True
    Spec.assertEqWith s "the Wretch's printed {1} is not reduced away" (length (activationsOf wretchId (Action.legalActions S.alice gs))) 0
    Spec.assertEqWith s "while the equip on the same board is offered" (length (activationsOf splitterId (Action.legalActions S.alice gs))) 1
    Spec.assertBool s (not (null (Projection.abilitiesOf wretchId gs))) "and the Wretch has an ability to withhold"

  -- CR 702.6a's ability against a card that PRINTS the same words, which is the
  -- one pair value equality cannot tell apart. Synthetic Duplicitous Warblade
  -- ({2} Artifact -- Equipment, "Equipped creature gets +1/+0", equip {1}, and
  -- "{1}: Attach this permanent to target creature you control. Activate only as
  -- a sorcery" printed underneath) is that pair on one permanent, so the board
  -- differs in the ORIGIN of two abilities and in nothing else.
  --
  -- SYNTHETIC because no printing pairs a keyword with a twin of what that
  -- keyword mints. Scryfall o:"Attach this permanent to target creature you
  -- control", 2026-09-05, no hit -- an Equipment's reminder text writes "Attach
  -- to", so a real twin would be the one card matching rule 702.6a's own words.
  -- Nothing in rule 702.6 forbids one.
  --
  -- The Headmaster board again, and for its reason: with no mana at all, "was
  -- this classified as an equip ability" is offered against not offered. Rule
  -- 702.6a's ability is reduced to {0} and offered; the printed twin's {1} is
  -- not payable and is not. The second assertion is what keeps the first from
  -- being vacuous -- the two abilities really are equal but for the stamp
  -- Parun.Engine.Keyword.mintedBy puts on the minted one, so a classification by
  -- SHAPE reduces both and offers two.
  Spec.it s "CR 118.7 a printed twin of rule 702.6a's ability is not an equip ability" $ do
    (_, _, _, gs) <- equipBoard s registry True
    warblade <- S.printingOf s registry "Synthetic Duplicitous Warblade"
    let (twinId, board) = S.addPermanent warblade S.alice gs
        abilities = Projection.abilitiesOf twinId board
        unstamp ability = ability {ActivatedAbility.keyword = Nothing}
    Spec.assertEqWith s "only rule 702.6a's own ability is reduced to {0} and offered" (length (activationsOf twinId (Action.legalActions S.alice board))) 1
    Spec.assertEqWith
      s
      "and the printed twin is equal to it but for the stamp, so shape cannot tell them apart"
      (fmap unstamp (filter (Maybe.isJust . ActivatedAbility.keyword) abilities))
      (filter (Maybe.isNothing . ActivatedAbility.keyword) abilities)
    Spec.assertEqWith s "both abilities are there to be offered" (length abilities) 2

  -- The control for the case above, one Swamp apart: everything the Wretch's
  -- refusal could otherwise be about -- its target slot, its timing, its being
  -- summoning sick -- is unchanged, and the ability is offered. So what withheld
  -- it there was the cost.
  Spec.it s "CR 118.3 one land pays the Wretch's printed {1}" $ do
    (_, wretchId, _, gs) <- equipBoard s registry True
    swamp <- S.printingOf s registry "Swamp"
    Spec.assertEqWith s "the Wretch is offered once the mana exists" (length (activationsOf wretchId (Action.legalActions S.alice (S.landsFor swamp S.alice 1 gs)))) 1

isActivate :: A.Action -> Bool
isActivate a = case a of
  A.Activate _ _ -> True
  _ -> False

-- The activations offered for ONE source, so a board carrying two activatable
-- permanents can say which of them was offered. `any isActivate` cannot.
activationsOf :: ObjectId.ObjectId -> [A.Action] -> [A.Action]
activationsOf oid = filter (isActivationOf oid)

isActivationOf :: ObjectId.ObjectId -> A.Action -> Bool
isActivationOf oid a = case a of
  A.Activate o _ -> o == oid
  _ -> False

-- CR 307.5's phase-scoped rider, printed on a card about itself: Desert (Arabian
-- Nights) prints "{T}: This land deals 1 damage to target attacking creature.
-- Activate only during the end of combat step."
--
-- The mirror of Parun.CastSpec's printedCastingRestrictionSpec, and deliberately
-- not the same type -- see Parun.Types.ActivationRestriction for why the two gates
-- cannot share one, CR 307.5's last two sentences being the load-bearing part.
--
-- The fixture is alice attacking with one Goblin Piker (2/1) into a bob who
-- controls one Desert and nothing else. Every test declares the attack itself,
-- so the step each one then names is the only variable.
desertBoard :: Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
desertBoard piker desert =
  let (gs0, ours, _) = S.combatBoardOf [piker] []
      (desertId, gs1) = S.addPermanent desert S.bob gs0
   in case ours of
        attackerId : _ ->
          (desertId, attackerId, gs1)
        -- combatBoardOf returns one id per printing given, so this is
        -- unreachable; a bogus id fails the assertions rather than the suite.
        [] -> (desertId, S.noSource, gs1)

-- Declares alice's attack and hands priority to bob, the defending player (CR
-- 506.2). The board every timing assertion below starts from, and the ones that
-- name a later step do it by overwriting TurnRegisters.phase on this.
desertAttacked :: GameState.GameState -> GameState.GameState
desertAttacked gs =
  Game.overTurn
    ( \registers ->
        registers
          { TurnRegisters.priority = Just S.bob
          }
    )
    (S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice))

printedActivationRestrictionSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
printedActivationRestrictionSpec s registry = Spec.describe s "PrintedActivationRestriction" $ do
  -- The same board one step later, differing in nothing but the phase. The
  -- combat record still holds the attack -- asserted, so this cannot pass
  -- because the target pool emptied -- and the ability is gone all the same.
  Spec.it s "CR 307.5 the Desert's ping is NOT offered in the postcombat main phase" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    desert <- S.printingOf s registry "Desert"
    let (desertId, _, board) = desertBoard piker desert
        attacked = desertAttacked board
        later =
          attacked
            { GameState.turn =
                (GameState.turn attacked)
                  { TurnRegisters.phase = Phase.PostcombatMain
                  }
            }
    Spec.assertBool s (not (Set.null (Combat.Type.attacked (TurnRegisters.combat (GameState.turn later))))) "the attack is still on the record"
    Spec.assertEqWith
      s
      "still offered in the step it names"
      ( length
          ( activationsOf
              desertId
              ( Action.legalActions
                  S.bob
                  ( attacked
                      { GameState.turn =
                          (GameState.turn attacked)
                            { TurnRegisters.phase = Phase.Combat CombatStep.EndOfCombat
                            }
                      }
                  )
              )
          )
      )
      1
    Spec.assertEqWith s "and not one phase later" (activationsOf desertId (Action.legalActions S.bob later)) []

-- CR 307.5's rider narrowed by TURN as well as by step: Llanowar Augur
-- (Future Sight) prints "Sacrifice this creature: Target creature gets +3/+3 and
-- gains trample until end of turn. Activate only during your upkeep."
--
-- Desert above carries the same arm with no turn clause, so between them the two
-- groups pin both axes: CR 500.1 breaks a turn into phases and steps and says
-- nothing about whose turn it is, and CR 102.1 ("The active player is the player
-- whose turn it is") makes that a second, independent fact.
--
-- alice controls both permanents: the Piker is added FIRST so it holds the lower
-- ObjectId, which is what makes S.aggressiveAnswer's `Set.lookupMin` over the
-- target set pick it rather than the Augur (itself a legal target: CR 602.2b
-- routes an activation through CR 601.2b-i, and CR 601.2c chooses targets before
-- CR 601.2h pays the sacrifice).
augurBoard :: Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
augurBoard piker augur =
  let (pikerId, gs1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
      (augurId, gs2) = S.addPermanent augur S.alice gs1
   in (augurId, pikerId, gs2)

-- The upkeep step of `active`'s turn, with alice -- the Augur's controller --
-- holding priority either way. CR 117.3a gives the active player priority first,
-- but a nonactive player reaches an upkeep of someone else's turn all the same,
-- which is exactly the case the turn axis has to refuse.
--
-- The schedule loses its head because Setup.emptyGame's `remaining` still begins
-- with the upkeep step; dropping it leaves the draw step next, so a runStep-driven
-- test advances out of the upkeep instead of back into it.
augurUpkeep :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
augurUpkeep active gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = active,
            TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep,
            TurnRegisters.priority = Just S.alice,
            TurnRegisters.remaining = Seq.drop 1 (TurnRegisters.remaining (GameState.turn gs))
          }
    }

printedActivationTurnScopeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
printedActivationTurnScopeSpec s registry = Spec.describe s "PrintedActivationTurnScope" $ do
  -- The phase axis, still enforced: alice's own turn, one step later. CR 501.1 --
  -- "The beginning phase consists of three steps, in this order: untap, upkeep,
  -- and draw" -- and the draw step is not the one the card names.
  Spec.it s "CR 500.1 the Augur's pump is NOT offered during its controller's draw step" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    augur <- S.printingOf s registry "Llanowar Augur"
    let (augurId, _, board) = augurBoard piker augur
        mine = augurUpkeep S.alice board
        later =
          mine
            { GameState.turn =
                (GameState.turn mine)
                  { TurnRegisters.phase = Phase.Beginning BeginningStep.DrawStep
                  }
            }
    Spec.assertEqWith s "still offered in the step it names" (length (activationsOf augurId (Action.legalActions S.alice mine))) 1
    Spec.assertEqWith s "and not one step later" (activationsOf augurId (Action.legalActions S.alice later)) []

-- Alice with `n` untapped Mountains and a settled Cinder Elemental, holding
-- priority. `n` is the whole of what the {X} is measured against: the activation
-- cost is {X}{R}, so n Mountains pay every X up to n-1 and nothing above it.
cinderBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  Int ->
  m (Printing.Printing, ObjectId.ObjectId, GameState.GameState)
cinderBoard s registry n = do
  cinder <- S.printingOf s registry "Cinder Elemental"
  mountain <- S.printingOf s registry "Mountain"
  let (srcId, g0) = S.addPermanent cinder S.alice (S.landsInPlay mountain n)
  pure
    ( cinder,
      srcId,
      g0
        { GameState.turn =
            (GameState.turn g0)
              { TurnRegisters.priority = Just S.alice
              }
        }
    )

-- alice with a settled Sphinx of the Revelation, the Plains and two Islands its
-- ability's {W}{U}{U} takes, `energy` energy counters and a library to draw
-- from, holding priority. `energy` is the whole of what the "Pay X {E}" half is
-- measured against: the mana half is paid the same way at every X.
sphinxBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  Natural.Natural ->
  m (Printing.Printing, ObjectId.ObjectId, GameState.GameState)
sphinxBoard s registry energy = do
  sphinx <- S.printingOf s registry "Sphinx of the Revelation"
  plains <- S.printingOf s registry "Plains"
  island <- S.printingOf s registry "Island"
  mountain <- S.printingOf s registry "Mountain"
  let (srcId, g0) = S.addPermanent sphinx S.alice (S.landsFor island S.alice 2 (S.landsInPlay plains 1))
      g1 = List.foldl' (\gs _ -> snd (S.addLibraryCard mountain S.alice gs)) g0 [1 .. 6 :: Int]
      g2 = S.addPlayerCounter PlayerCounterKind.Energy energy S.alice g1
  pure
    ( sphinx,
      srcId,
      g2
        { GameState.turn =
            (GameState.turn g2)
              { TurnRegisters.priority = Just S.alice
              }
        }
    )

-- sphinxBoard with an Aether Hub in place of one of the Islands, so one {U} of
-- the {W}{U}{U} costs an energy counter.
sphinxHubBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  Natural.Natural ->
  m (Printing.Printing, ObjectId.ObjectId, GameState.GameState)
sphinxHubBoard s registry energy = do
  sphinx <- S.printingOf s registry "Sphinx of the Revelation"
  plains <- S.printingOf s registry "Plains"
  island <- S.printingOf s registry "Island"
  hub <- S.printingOf s registry "Aether Hub"
  mountain <- S.printingOf s registry "Mountain"
  let (srcId, g0) = S.addPermanent sphinx S.alice (S.landsFor island S.alice 1 (S.landsInPlay plains 1))
      (_, g1) = S.addPermanent hub S.alice g0
      g2 = List.foldl' (\gs _ -> snd (S.addLibraryCard mountain S.alice gs)) g1 [1 .. 6 :: Int]
      g3 = S.addPlayerCounter PlayerCounterKind.Energy energy S.alice g2
  pure
    ( sphinx,
      srcId,
      g3
        { GameState.turn =
            (GameState.turn g3)
              { TurnRegisters.priority = Just S.alice
              }
        }
    )

-- answerXAt, and a blue yield wherever a mana ability offers one: the
-- Conduit's one mana has to be the second {U}, where the first yield offered is
-- white.
answerXMakingBlue :: Natural.Natural -> PlayerId.PlayerId -> Prompt.Prompt r -> r
answerXMakingBlue x who p = case p of
  Prompt.ChooseManaYield _ _ _ candidates -> Maybe.fromMaybe (NonEmpty.head candidates) (List.find (any ((== ManaType.Colored Color.Blue) . ManaUnit.manaType) . Mana.yieldUnits) (NonEmpty.toList candidates))
  _ -> answerXAt x who p

-- Announces X and aims every target slot at `who`.
answerXAt :: Natural.Natural -> PlayerId.PlayerId -> Prompt.Prompt r -> r
answerXAt x who p = case p of
  Prompt.ChooseX {} -> XDecision.Announces x
  _ -> aimAt who p

-- Withdraws at X, aiming every target slot at bob.
withdrawsAtX :: Prompt.Prompt r -> r
withdrawsAtX p = case p of
  Prompt.ChooseX {} -> XDecision.Withdraws
  _ -> aimAt S.bob p

-- Answers Prompt.ChooseX with the affordability bound the prompt carries, and
-- records that bound in the State -- the CastSpec answerer, aimed at a player.
-- The log is how a test sees a payload nothing on the board records; answering
-- WITH it is what proves the bound is payable rather than merely reported.
answerAtBound :: PlayerId.PlayerId -> Prompt.Prompt r -> State.State [Natural.Natural] r
answerAtBound who p = case p of
  Prompt.ChooseX _ _ _ _ _ bound -> do
    State.modify' (\seen -> seen <> [bound])
    pure (XDecision.Announces bound)
  _ -> pure (aimAt who p)

-- Announces ONE MORE than the bound -- legal under CR 601.2b and unaffordable by
-- construction, whatever the board is.
answerAboveBound :: PlayerId.PlayerId -> Prompt.Prompt r -> r
answerAboveBound who p = case p of
  Prompt.ChooseX _ _ _ _ _ bound -> XDecision.Announces (bound + 1)
  _ -> aimAt who p

-- answerAtBound and answerAboveBound in one, COUNTING the CR 601.2c target
-- questions the activation asks: `offset` 0 announces the bound and 1 announces
-- one past it. The count is the only way a test can see a step the activation did
-- NOT take, since an activation reversed at CR 601.2h leaves a board identical to
-- one reversed earlier.
answerAtBoundOffsetCounting :: Natural.Natural -> PlayerId.PlayerId -> Prompt.Prompt r -> State.State Int r
answerAtBoundOffsetCounting offset who p = case p of
  Prompt.ChooseX _ _ _ _ _ bound -> pure (XDecision.Announces (bound + offset))
  Prompt.ChooseTargets {} -> do
    State.modify' (+ 1)
    pure (aimAt who p)
  _ -> pure (aimAt who p)

-- CR 602.2b: "The remainder of the process for activating an ability is identical
-- to the process for casting a spell listed in rules 601.2b-i. Those rules apply
-- to activating an ability just as they apply to casting a spell. An activated
-- ability's analog to a spell's mana cost (as referenced in rule 601.2f) is its
-- activation cost." So CR 601.2b's "If the spell has a variable cost that will be
-- paid as it's being cast (such as an {X} in its mana cost; see rule 107.3), the
-- player announces the value of that variable" reaches an ACTIVATION cost's {X}
-- exactly as it reaches a spell's.
--
-- Cinder Elemental -- "{X}{R}, {T}, Sacrifice this creature: It deals X damage to
-- any target" -- is the pool's first card with one (#544), and it exercises both
-- halves at once: the X is paid AND read, so an engine that dropped it would
-- both undercharge and underdeal.
--
-- THE FALSIFIER for the whole group is the engine answering 0 on the player's
-- behalf. An unannounced ManaSymbol.Variable demands nothing at payment
-- (Mana.waysOf's Variable arm is [(Nothing, 0, 0)]), so a missing announcement is
-- not a missing question but a free {X}: Cinder Elemental would cost {R} and deal
-- nothing, and every mana assertion below would read 1 instead of n.
variableActivationCostSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
variableActivationCostSpec s registry =
  let -- alice with a settled Synthetic Twin Capacitor, `energy` energy counters
      -- and a library to draw from, holding priority.
      capacitorBoard energy = do
        capacitor <- S.printingOf s registry "Synthetic Twin Capacitor"
        mountain <- S.printingOf s registry "Mountain"
        let (srcId, g0) = S.addPermanent capacitor S.alice (S.landsInPlay mountain 0)
            g1 = List.foldl' (\gs _ -> snd (S.addLibraryCard mountain S.alice gs)) g0 [1 .. 6 :: Int]
            g2 = S.addPlayerCounter PlayerCounterKind.Energy energy S.alice g1
        pure
          ( capacitor,
            srcId,
            g2
              { GameState.turn =
                  (GameState.turn g2)
                    { TurnRegisters.priority = Just S.alice
                    }
              }
          )
      -- sphinxBoard at two energy with an Aether Hub beside the lands, activated
      -- at X = 2 and resolved; `viaHub` is whether the window names the Hub
      -- wherever it is offered or never does.
      hubAtTwo viaHub = do
        (sphinx, srcId, g1) <- sphinxBoard s registry 2
        hub <- S.printingOf s registry "Aether Hub"
        let (hubId, g2) = S.addPermanent hub S.alice g1
            naming :: Prompt.Prompt r -> r
            naming p = case p of
              Prompt.ChooseManaSource _ _ _ candidates _ ->
                let wanted c = (c == hubId) == viaHub
                 in Just (Maybe.fromMaybe (NonEmpty.head candidates) (List.find wanted (NonEmpty.toList candidates)))
              _ -> answerXMakingBlue 2 S.bob p
            after = snd (Engine.runGamePure naming g2 (Activate.activateAbility S.alice srcId (theAbility sphinx) >> Stack.resolveTop))
        pure after
   in Spec.describe s "VariableActivationCost" $ do
        Spec.it s "CR 601.2b/602.2b whole card: Cinder Elemental at X=2 pays {2}{R} and deals 2" $ do
          (cinder, srcId, g1) <- cinderBoard s registry 3
          let after =
                snd
                  ( Engine.runGamePure
                      (answerXAt 2 S.bob)
                      g1
                      (do Activate.activateAbility S.alice srcId (theAbility cinder); Stack.resolveTop)
                  )
          Spec.assertEqWith s "bob took the announced 2, not 0" (S.lifeOf S.bob after) (Just 18)
          Spec.assertEqWith s "all three Mountains paid the {2}{R}" (S.tappedCount S.alice after) 3
          Spec.assertBool s (not (Set.member srcId (GameState.battlefield after))) "and the cost really sacrificed it"
          Spec.assertEqWith s "stack empty after resolution" (TurnRegisters.stack (GameState.turn after)) []

        -- CR 601.2b's announced value is STAMPED, and this is the read half of #544's
        -- gap: the value reaches the effect through the ABILITY object's bindings, and
        -- the source permanent it names is in a graveyard by then, sacrificed to pay.
        Spec.it s "CR 601.2b the announced X is stamped on the ability object, not the source" $ do
          (cinder, srcId, g1) <- cinderBoard s registry 4
          let after = snd (Engine.runGamePure (answerXAt 3 S.bob) g1 (Activate.activateAbility S.alice srcId (theAbility cinder)))
          Spec.assertBool s (Maybe.isNothing (Game.lookupObject srcId after)) "the source id names nothing"
          case TurnRegisters.stack (GameState.turn after) of
            [] -> Spec.assertFailure s "expected the ability on the stack"
            top : _ -> case Game.lookupObject top after of
              Nothing -> Spec.assertFailure s "stack id should resolve"
              Just obj -> Spec.assertEqWith s "amount bound" (Binding.amountOf Binding.variableX (Object.bindings obj)) (Just 3)

        Spec.it s "CR 734.1 a withdrawal at the ability's X rewinds the activation, its source unsacrificed and nothing tapped" $ do
          (cinder, srcId, g1) <- cinderBoard s registry 4
          let after = snd (Engine.runGamePure withdrawsAtX g1 (Activate.activateAbility S.alice srcId (theAbility cinder)))
          Spec.assertBool s (Set.member srcId (GameState.battlefield after)) "the source is still on the battlefield"
          Spec.assertEqWith s "no Mountain tapped" (S.tappedCount S.alice after) 0
          Spec.assertEqWith s "nothing on the stack" (TurnRegisters.stack (GameState.turn after)) []

        -- The bound is what the BOARD can pay, so it moves with the board: {X}{R} off
        -- four Mountains admits X=3, off six admits X=5, and off the one Mountain that
        -- only just makes the ability activatable admits nothing but CR 601.2b's floor.
        -- No constant, and nothing read off the printed cost, satisfies all three.
        Spec.it s "CR 601.2b the ChooseX bound is the greatest X the board can pay" $ do
          let boundsOff n = do
                (cinder, srcId, g1) <- cinderBoard s registry n
                pure (State.execState (Engine.runGame (answerAtBound S.bob) g1 (Activate.activateAbility S.alice srcId (theAbility cinder))) [])
          four <- boundsOff 4
          six <- boundsOff 6
          one <- boundsOff 1
          Spec.assertEqWith s "four Mountains bound X at 3" four [3]
          Spec.assertEqWith s "six Mountains bound X at 5" six [5]
          Spec.assertEqWith s "one Mountain bounds X at 0" one [0]

        -- The bound is PAYABLE and not merely reported: announcing exactly it activates
        -- the ability, taps every Mountain, and resolves. An off-by-one bound would
        -- reverse the activation here (CR 602.2) and leave bob at 20.
        Spec.it s "CR 601.2b announcing X at the bound activates the ability and resolves it" $ do
          (cinder, srcId, g1) <- cinderBoard s registry 4
          let act = do Activate.activateAbility S.alice srcId (theAbility cinder); Stack.resolveTop
              after = snd (State.evalState (Engine.runGame (answerAtBound S.bob) g1 act) [])
          Spec.assertEqWith s "bob at 17, so the bound of 3 was announced and paid" (S.lifeOf S.bob after) (Just 17)
          Spec.assertEqWith s "all four Mountains paid the {3}{R}" (S.tappedCount S.alice after) 4

        -- The assertion that keeps the bound honest. It is ADVISORY: CR 601.2b lets the
        -- player announce the value of the variable freely, so one more than the bound
        -- is announced, is unaffordable, and reverses the whole activation -- CR 602.2's
        -- "the activation is illegal; the game returns to the moment before that ability
        -- started to be activated". A bound quietly turned into a clamp would deal 3
        -- damage and tap four Mountains here.
        Spec.it s "CR 602.2 the bound does not clamp: X one above it is a no-op" $ do
          (cinder, srcId, g1) <- cinderBoard s registry 4
          let after = snd (Engine.runGamePure (answerAboveBound S.bob) g1 (Activate.activateAbility S.alice srcId (theAbility cinder)))
          Spec.assertBool s (Set.member srcId (GameState.battlefield after)) "the Elemental was not sacrificed"
          Spec.assertEqWith s "and not tapped" (fmap Object.tapped (Game.lookupObject srcId after)) (Just TapState.Untapped)
          Spec.assertEqWith s "no mana spent" (S.tappedCount S.alice after) 0
          Spec.assertEqWith s "bob unharmed" (S.lifeOf S.bob after) (Just 20)
          Spec.assertEqWith s "and nothing was left on the stack" (TurnRegisters.stack (GameState.turn after)) []

        -- WHERE the reversal happens, which the no-op above cannot see. CR 602.2 puts it
        -- at the step the player is unable to comply with, and the announced value of X
        -- is the first step that can be one -- activatability measured the cost at CR
        -- 601.2b's X=0 floor, the only value it can know before the announcement exists.
        -- So the activation ends there, and CR 601.2c's target question is never put to a
        -- player whose ability is already lost.
        Spec.it s "CR 602.2 an unaffordable X ends the activation before CR 601.2c's targets are asked for" $ do
          (cinder, srcId, g1) <- cinderBoard s registry 4
          let asked offset = State.execState (Engine.runGame (answerAtBoundOffsetCounting offset S.bob) g1 (Activate.activateAbility S.alice srcId (theAbility cinder))) 0
          Spec.assertEqWith s "at the bound the activation goes on and asks for its target" (asked 0) 1
          Spec.assertEqWith s "one above it, there is nothing left to target for" (asked 1) 0

        -- CR 601.2b's X=0 FLOOR, which is what activatability can measure before any
        -- value exists: one Mountain pays {X}{R} at X=0 and the ability is on offer,
        -- while no Mountain pays the {R} and it is not. A floor that demanded {X} > 0
        -- would refuse the first board; a cost that never demanded the {X} at all would
        -- still accept the second.
        Spec.it s "CR 601.2b activatability is measured at the X=0 floor" $ do
          (cinder, srcId, one) <- cinderBoard s registry 1
          (_, noneId, none) <- cinderBoard s registry 0
          Spec.assertBool s (Activatable.activatable S.alice srcId (theAbility cinder) one) "one Mountain admits X=0"
          Spec.assertBool s (not (Activatable.activatable S.alice noneId (theAbility cinder) none)) "no Mountain pays even the {R}"

        -- CR 118.3 across the cost's two halves: the X energy the component pays and
        -- the energy an Aether Hub spends making the second {U} are one count. The
        -- board is sphinxBoard at two energy with the Hub in place of one Island, so
        -- what moves the bound from 2 to 1 is the Hub's energy alone.
        Spec.it s "CR 118.3 the Sphinx's X and an Aether Hub's mana share one count of energy" $ do
          (sphinx, srcId, g1) <- sphinxHubBoard s registry 2
          let act = Activate.activateAbility S.alice srcId (theAbility sphinx)
              bounds = State.execState (Engine.runGame (answerAtBound S.bob) g1 act) []
              after = snd (Engine.runGamePure (answerXMakingBlue 1 S.bob) g1 (act >> Stack.resolveTop))
          Spec.assertEqWith s "one energy for the {U} leaves one for X, so the bound is 1" bounds [1]
          Spec.assertEqWith s "and X = 1 is payable: both counters spent" (S.playerCounterOf PlayerCounterKind.Energy S.alice after) 0
          Spec.assertEqWith s "and alice drew the one card" (S.handSize S.alice after) 1

        -- CR 601.2h at X = 2 with exactly two energy, on sphinxBoard plus an Aether
        -- Hub ("{T}, Pay {E}: Add one mana of any color"). The lands alone pay
        -- {W}{U}{U}, so the activation is rightly offered; CR 605.3a then lets alice
        -- pay a {U} through the Hub, spending one of the two counters the "Pay X {E}"
        -- half still needs. CR 118.3 makes that order unpayable and CR 734.1
        -- reverses the activation. A PAIR differing in the source named: the same
        -- answerer naming the lands pays both counters and draws two.
        Spec.it s "CR 601.2h energy an Aether Hub spends mid-payment is not there for Pay X {E}" $ do
          spent <- hubAtTwo True
          Spec.assertEqWith s "nothing was drawn" (S.handSize S.alice spent) 0
          Spec.assertEqWith s "CR 734.1 both counters are back" (S.playerCounterOf PlayerCounterKind.Energy S.alice spent) 2
          Spec.assertEqWith s "and nothing was left on the stack" (TurnRegisters.stack (GameState.turn spent)) []
        Spec.it s "CR 605.3a naming the lands instead pays X = 2 and draws two" $ do
          paid <- hubAtTwo False
          Spec.assertEqWith s "alice drew two" (S.handSize S.alice paid) 2
          Spec.assertEqWith s "spending both counters" (S.playerCounterOf PlayerCounterKind.Energy S.alice paid) 0

        -- CR 118.3 and CR 601.2h over TWO energy components in one cost: Synthetic
        -- Twin Capacitor's "{T}, Pay {E}, Pay X {E}" owes 1 + X counters, so three
        -- bound X at 2. Weighing each component alone against the whole total would
        -- admit X = 3, which the fixed {E} then leaves one short.
        Spec.it s "CR 118.3 two energy components in one cost bound X by their sum" $ do
          (capacitor, srcId, g1) <- capacitorBoard 3
          let act = Activate.activateAbility S.alice srcId (theAbility capacitor)
              bounds = State.execState (Engine.runGame (answerAtBound S.bob) g1 act) []
              paid = snd (Engine.runGamePure (answerXAt 2 S.bob) g1 (act >> Stack.resolveTop))
          Spec.assertEqWith s "three counters less the fixed {E} bound X at 2" bounds [2]
          Spec.assertEqWith s "and X = 2 draws two" (S.handSize S.alice paid) 2
          Spec.assertEqWith s "spending all three counters" (S.playerCounterOf PlayerCounterKind.Energy S.alice paid) 0
        Spec.it s "CR 601.2h an X the two energy components cannot both cover is a no-op" $ do
          (capacitor, srcId, g1) <- capacitorBoard 3
          let after = snd (Engine.runGamePure (answerXAt 3 S.bob) g1 (Activate.activateAbility S.alice srcId (theAbility capacitor)))
          Spec.assertEqWith s "CR 734.1 no counter spent" (S.playerCounterOf PlayerCounterKind.Energy S.alice after) 3
          Spec.assertEqWith s "the Capacitor is untapped" (S.tappedCount S.alice after) 0
          Spec.assertEqWith s "and nothing was left on the stack" (TurnRegisters.stack (GameState.turn after)) []

-- Aims every target slot at one CREATURE. aimAt's counterpart for a board whose
-- point is that no PLAYER was targeted: CR 115.4's "any target" pool offers a
-- creature as Recipient.ToCreature, so a life total left at 20 is proof the
-- targeted instruction went elsewhere.
aimAtCreature :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtCreature oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature oid))) sets
  _ -> S.identityAnswer p

-- Answers the Hack: it targets `spellId` (rather than identityAnswer's
-- lowest-id land) and swaps `from` for `to`. Everything else falls through to
-- the identity, which aims the WARRIOR's own ability at the lowest-id land --
-- the Forest, added first for exactly that reason.
hackAt :: ObjectId.ObjectId -> Subtype.Subtype -> Subtype.Subtype -> Prompt.Prompt r -> r
hackAt spellId from to p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToObject spellId))) sets
  Prompt.ChooseWordSwap {} -> (TextWord.SubtypeWord from, TextWord.SubtypeWord to)
  _ -> S.identityAnswer p

-- The one activated ability the PROJECTION hands out for `oid` -- not
-- Face.activatedAbilities, which is the printed list a text change has not
-- reached. Projection.abilitiesGiven is the list Activate itself offers from, so
-- this is the same ability a player would be given.
soleProjectedAbility :: ObjectId.ObjectId -> GameState.GameState -> Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
soleProjectedAbility oid gs = case Projection.abilitiesOf oid gs of
  [only] -> Just only
  _ -> Nothing

-- Which incarnation of the Warrior the Hack is aimed at.

-- The board the CR 612.1 case below builds on: alice controls `subject`, one
-- Forest and one Island (both TAPPED), and a Seat of the Synod, and holds a
-- Magical Hack. Returns the subject's id, the Forest's, the Island's, the Hack's,
--
-- TWO distinct land types, and that is what makes either case discriminating: with
-- only a Forest on the board, "the Forest was hacked into an Island" and "the
-- filter was ignored" pick the same permanent.
--
-- Seat of the Synod ({T}: Add {U}, an Artifact Land with no land subtype at all,
-- checked against Scryfall) pays for the Hack rather than the Island. It is
-- neither a Forest nor an Island, so it can join neither the sacrifice candidates
-- nor the target set, and it leaves the two lands in the same state whether the
-- Hack was cast or not -- the hacked and unhacked runs are then a flip of one
-- fact rather than two different boards. It is also the ONLY untapped blue source,
-- so which permanent pays is not a coin toss.
textChangeBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
textChangeBoard subject forest island seat magicalHack =
  let (subjectId, g1) = S.addPermanent subject S.alice (Setup.emptyGame S.bothPlayers)
      (forestId, g2) = S.addPermanent forest S.alice g1
      (islandId, g3) = S.addPermanent island S.alice g2
      (_, g4) = S.addPermanent seat S.alice g3
      (hackId, g5) = S.addHandCard magicalHack S.alice g4
      g6 = S.tapObject islandId (S.tapObject forestId g5)
   in ( subjectId,
        forestId,
        islandId,
        hackId,
        g6
          { GameState.turn =
              (GameState.turn g6)
                { TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Cast the Hack at `subjectId`, swapping Forest for Island, and resolve it -- or,
-- unhacked, hand the board straight back.
withForestHackedToIsland :: (Stack.HasCallStack) => Bool -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withForestHackedToIsland hacked subjectId hackId gs =
  if hacked
    then S.runPure (hackAt subjectId Subtype.Forest Subtype.Island) gs (do S.cast S.alice hackId; Stack.resolveTop)
    else gs

-- alice activates `oid`'s one PROJECTED ability and the stack resolves. The
-- ability comes off Projection.abilitiesOf rather than Face.activatedAbilities,
-- so it is the text-changed one a player would be offered.
activateSole :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> ObjectId.ObjectId -> GameState.GameState -> m GameState.GameState
activateSole s oid gs = case soleProjectedAbility oid gs of
  Nothing -> Spec.assertFailure s "expected the permanent to carry exactly one activated ability"
  Just ability -> do
    Spec.assertBool s (Activatable.activatable S.alice oid ability gs) "the ability is activatable"
    pure (S.runPure S.identityAnswer gs (do Activate.activateAbility S.alice oid ability; Stack.resolveTop))

-- CR 612.1 reaching a mode's TARGET SLOT, end to end.
--
-- Arbor Elf {G} Creature -- Elf Druid 1/1, "{T}: Untap target Forest." (checked
-- against Scryfall). Magical Hack changes Forest to Island, and the ability must
-- then be able to target only the Island.
--
-- CR 601.2c, imported for an activated ability by CR 602.2b, is the step whose
-- candidate set the target slot defines, and CR 602.2a puts the projected text on
-- the ability object that does the untapping.
--
-- Arbor Elf IS a creature and its cost IS the tap symbol, so CR 302.6 gates it,
-- and `activateSole`'s Activatable.activatable assertion is what keeps that gate
-- honest here. Measured, not assumed: landing the Elf Sickness.Sick leaves BOTH
-- cases below green once that one assertion is dropped, because
-- Activate.activateAbility trusts its caller and re-checks nothing (the gate lives
-- on the enumeration path, with `activatable`). So the tap states alone would not
-- have noticed a creature that could not legally have been activated at all.
--
-- Both lands start TAPPED, so "the ability never resolved" and "it untapped the
-- other land" are distinguishable board states.
textChangedTargetSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
textChangedTargetSpec s registry =
  let untapped oid gs = fmap Object.tapped (Game.lookupObject oid gs) == Just TapState.Untapped
      -- The legal recipients of the projected ability's one mode, as CR 601.2c
      -- would offer them. A candidate-set assertion alone can pass off a list
      -- nothing consumed, so each case below pairs it with the tap states.
      candidates elfId gs = case soleProjectedAbility elfId gs of
        Nothing -> []
        Just ability -> case Seq.lookup 0 (Modal.modes (ActivatedAbility.modal ability)) of
          Nothing -> []
          Just mode -> fmap Set.toList (Map.elems (Target.legalSets StackObjectKind.ActivatedAbility Nothing (Just S.alice) False Map.empty elfId (Mode.targetSlots mode) gs))
      run hacked = do
        arborElf <- S.printingOf s registry "Arbor Elf"
        forest <- S.printingOf s registry "Forest"
        island <- S.printingOf s registry "Island"
        seat <- S.printingOf s registry "Seat of the Synod"
        magicalHack <- S.printingOf s registry "Magical Hack"
        let (elfId, forestId, islandId, hackId, g0) = textChangeBoard arborElf forest island seat magicalHack
            board = withForestHackedToIsland hacked elfId hackId g0
        after <- activateSole s elfId board
        pure (elfId, forestId, islandId, board, after)
   in Spec.describe s "TextChangedTargetSpec" $ do
        -- The control: unhacked, "target Forest" admits the Forest alone, and the
        -- Forest is what wakes up.
        Spec.it s "CR 601.2c whole card: an unhacked Arbor Elf may untap only the Forest" $ do
          (elfId, forestId, islandId, board, after) <- run False
          Spec.assertEqWith s "only the Forest is a legal target" (candidates elfId board) [[Recipient.ToObject forestId]]
          Spec.assertBool s (untapped forestId after) "the Forest is untapped"
          Spec.assertBool s (not (untapped islandId after)) "the Island is still tapped"

-- CR 113.6m's "or effect" half: "an ability whose cost OR EFFECT specifies that
-- it moves the object it's on out of a particular zone functions only in that
-- zone."
--
-- Reassembling Skeleton {1}{B} Creature -- Skeleton Warrior 1/1, "{1}{B}: Return
-- this card from your graveyard to the battlefield tapped." (checked against
-- Scryfall). Its cost is mana and nothing else, so AbilityZone.costZones -- the
-- whole of parun's CR 113.6m reading before this -- names no zone for it, and
-- the graveyard is named only by what the ability DOES. Loxodon Surveyor proves
-- the cost half in Parun.SpeedSpec; this is the other half of the same sentence,
-- and the two cards divide it cleanly.
graveyardEffectZoneSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
graveyardEffectZoneSpec s registry = Spec.describe s "GraveyardEffectZone" $ do
  -- The same rule when the move names the card BESIDE another object (CR
  -- 608.2f's one action on both). Sandman, Shifting Scoundrel {1}{G}{G}
  -- Legendary Creature -- Sand Elemental Villain */*, "Sandman's power and
  -- toughness are each equal to the number of lands you control. / Sandman
  -- can't be blocked by creatures with power 2 or less. / {3}{G}{G}: Return
  -- this card and target land card from your graveyard to the battlefield
  -- tapped." (checked against Scryfall 2026-10-16). The pair differs only in
  -- where Sandman is.
  let sandmanBoard inGraveyard = do
        sandman <- S.printingOf s registry "Sandman, Shifting Scoundrel"
        forest <- S.printingOf s registry "Forest"
        let (landId, g1) = S.addGraveyardCard forest S.alice (S.landsInPlay forest 5)
            (sandmanId, g2) = (if inGraveyard then S.addGraveyardCard else S.addPermanent) sandman S.alice g1
        pure
          ( sandmanId,
            landId,
            g2
              { GameState.turn =
                  (GameState.turn g2)
                    { TurnRegisters.priority = Just S.alice
                    }
              }
          )
  Spec.it s "CR 113.6m Sandman's ability is offered from the graveyard" $ do
    (sandmanId, landId, gs) <- sandmanBoard True
    Spec.assertBool s (any (isActivationOf sandmanId) (Action.legalActions S.alice gs)) "CR 113.6m the activation is a legal action"
    case Activatable.abilitiesFor sandmanId gs of
      [ability] -> do
        let aiming :: Prompt.Prompt r -> r
            aiming p = case p of
              Prompt.ChooseTargets _ _ _ asked -> fmap (\(_, legal) -> Set.filter ((== Just landId) . Recipient.objectOf) legal) asked
              _ -> S.identityAnswer p
            after = S.runPure aiming gs (Activate.activateAbility S.alice sandmanId ability >> Stack.resolveTop)
        Spec.assertEqWith s "CR 608.2f the graveyard is empty" (Game.zoneMembers Zone.Graveyard S.alice after) []
        Spec.assertEqWith s "and Sandman and the land card are on the battlefield" (length (Game.zoneMembers Zone.Battlefield S.alice after)) 7
      abilities -> Spec.assertEqWith s "exactly one ability from the graveyard" (length abilities) 1

-- CR 613.1f / 202.1a: a keyword granted at the RECEIVING card's own mana cost
-- (Modification.GainKeywordAtManaCost), one granter per keyword. Six Mountains
-- and three seats throughout; the card in the graveyard is priced differently
-- from its granter, so the lands tapped name which card priced the ability.
-- Returns the granter (if any), the graveyard card and the state.
ownManaCostBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Maybe String -> String -> m (Maybe ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
ownManaCostBoard s registry granterName cardName = do
  card <- S.printingOf s registry cardName
  mountain <- S.printingOf s registry "Mountain"
  granter <- traverse (S.printingOf s registry) granterName
  let (gyId, g0) = S.addGraveyardCard card S.alice (S.landsFor mountain S.alice 6 S.threePlayerGame)
      (granterId, g1) = case granter of
        Just printing -> let (oid, g) = S.addPermanent printing S.alice g0 in (Just oid, g)
        Nothing -> (Nothing, g0)
  pure
    ( granterId,
      gyId,
      g1
        { GameState.turn =
            (GameState.turn g1)
              { TurnRegisters.priority = Just S.alice,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.remaining = S.phasesAfter Phase.PrecombatMain
              }
        }
    )

-- The tokens on the battlefield named `name`, read off the projection: they are
-- copies (CR 707.2), so the printed card a token carries is not what they are.
tokensNamed :: String -> GameState.GameState -> [ObjectId.ObjectId]
tokensNamed name gs = filter (Set.member (CardName.MkCardName (Text.pack name)) . PC.names . (\x -> Projection.project x gs)) (S.tokensOf gs)

-- Activate `oid`'s one ability with `answer` and resolve it; a roster of any
-- other size leaves the state unchanged, which every assertion below then fails.
activateOnly :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
activateOnly answer oid gs = case Activatable.abilitiesFor oid gs of
  [ability] -> S.runPure answer gs (Activate.activateAbility S.alice oid ability >> Stack.resolveTop)
  _ -> gs

ownManaCostKeywordSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
ownManaCostKeywordSpec s registry = Spec.describe s "Keyword priced at the card's own mana cost (CR 202.1a)" $ do
  -- Varolz, the Scar-Striped {1}{B}{G} 2/2 grants scavenge to Hill Giant {3}{R}
  -- 3/3. Three counters on the 2/2 read 5/5, where a count taken off the target
  -- reads 4/4; four lands tapped is the Giant's {3}{R}, not Varolz's three.
  Spec.it s "CR 702.97a Varolz's scavenge is paid with the Giant's own {3}{R} and moves its power" $ do
    (varolz, gyId, gs) <- ownManaCostBoard s registry (Just "Varolz, the Scar-Striped") "Hill Giant"
    let varolzId = Maybe.fromMaybe gyId varolz
        after = activateOnly (aimAtCreature varolzId) gyId gs
    Spec.assertEqWith s "CR 702.97a the 2/2 Varolz takes the Giant's three counters and is a 5/5" (S.powerToughnessOf varolzId after) (Just (5, 5))
    Spec.assertEqWith s "CR 202.1a paid with the Giant's own {3}{R}: four Mountains tapped" (S.tappedCount S.alice after) 4
    (_, gyAlone, alone) <- ownManaCostBoard s registry Nothing "Hill Giant"
    Spec.assertBool s (null (Activatable.abilitiesFor gyAlone alone)) "and without Varolz the Giant has no scavenge"

  -- Cursecloth Wrappings {2}{B}{B} grants embalm until end of turn. The token is
  -- a white Zombie copy of the 3/3 Giant, so the Wrappings' own "Zombies you
  -- control get +1/+1" makes it 4/4.
  Spec.it s "CR 702.128a Cursecloth Wrappings' embalm is paid with the Giant's own {3}{R}" $ do
    (wrappings, gyId, gs) <- ownManaCostBoard s registry (Just "Cursecloth Wrappings") "Hill Giant"
    let aim :: Prompt.Prompt r -> r
        aim p = case p of
          Prompt.ChooseTargets _ _ _ sets -> S.preferring (const True) sets
          _ -> S.identityAnswer p
        granted = activateOnly aim (Maybe.fromMaybe gyId wrappings) gs
        after = activateOnly S.identityAnswer gyId granted
    case tokensNamed "Hill Giant" after of
      [token] -> do
        Spec.assertEqWith s "CR 702.128a the token is a Zombie copy of the Giant, a 4/4 under the Wrappings" (S.powerToughnessOf token after) (Just (4, 4))
        Spec.assertEqWith s "CR 202.1a paid with the Giant's own {3}{R}: the Wrappings and four Mountains tapped" (S.tappedCount S.alice after) 5
      tokens -> Spec.assertFailure s ("expected one embalmed Hill Giant, got " <> show (length tokens))

  -- Wire Surgeons {4}{B}{B} grants encore to Yotian Soldier {3}, an artifact
  -- creature card: one token per opponent, three lands tapped.
  Spec.it s "CR 702.141a Wire Surgeons' encore is paid with the Soldier's own {3}" $ do
    (_, gyId, gs) <- ownManaCostBoard s registry (Just "Wire Surgeons") "Yotian Soldier"
    let after = activateOnly S.identityAnswer gyId gs
    Spec.assertEqWith s "CR 702.141a one Yotian Soldier token per opponent" (length (tokensNamed "Yotian Soldier" after)) 2
    Spec.assertEqWith s "CR 202.1a paid with the Soldier's own {3}: three Mountains tapped" (S.tappedCount S.alice after) 3

-- CR 702.107: outlast, an activated ability rule 702 states in full and
-- Parun.Engine.Keyword.outlast mints. Disowned Ancestor is the fixture: a {B} 0/4
-- Spirit Warrior whose ENTIRE printed text is "Outlast {1}{B}", so nothing else
-- it prints can make a case pass, and whose 0/4 makes the counter observable as
-- 1/5 -- a pair of numbers no other reading of the board produces.
--
-- Three of the rule's clauses are the engine's rather than the card's, and each
-- has its own case below: the {T} in the cost (so CR 302.6 reaches it), the
-- counter, and CR 602.5d's sorcery-speed window.
outlastBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m (ObjectId.ObjectId, GameState.GameState)
outlastBoard s registry lands = do
  ancestor <- S.printingOf s registry "Disowned Ancestor"
  swamp <- S.printingOf s registry "Swamp"
  let (oid, g0) = S.addPermanent ancestor S.alice (S.landsInPlay swamp lands)
  pure
    ( oid,
      g0
        { GameState.turn =
            (GameState.turn g0)
              { TurnRegisters.priority = Just S.alice,
                TurnRegisters.phase = Phase.PrecombatMain
              }
        }
    )

outlastSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
outlastSpec s registry = Spec.describe s "Outlast" $ do
  -- CR 602.5d, through CR 307.5's three conjuncts. One board with the mana for
  -- the cost, varied in nothing but the window, so a negative cannot be the cost
  -- gate refusing instead.
  Spec.it s "CR 602.5d outlast is offered only in your own main phase with an empty stack" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    (oid, gs) <- outlastBoard s registry 2
    let (spellId, withSpell) = S.spellOnStack piker S.alice gs
    Spec.assertBool s (not (null (activationsOf oid (Action.legalActions S.alice gs)))) "offered in her precombat main phase"
    Spec.assertEqWith
      s
      "not during combat"
      ( activationsOf
          oid
          ( Action.legalActions
              S.alice
              gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.phase = Phase.Combat CombatStep.DeclareBlockers
                      }
                }
          )
      )
      []
    Spec.assertEqWith
      s
      "not on bob's turn"
      ( activationsOf
          oid
          ( Action.legalActions
              S.alice
              gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.activePlayer = S.bob
                      }
                }
          )
      )
      []
    Spec.assertBool s (elem spellId (TurnRegisters.stack (GameState.turn withSpell))) "the stack really is occupied"
    Spec.assertEqWith s "not with a spell on the stack" (activationsOf oid (Action.legalActions S.alice withSpell)) []

  -- CR 302.6 reaches this ability and not crew's, because rule 702.107a puts the
  -- tap symbol in the cost of the creature's OWN ability. The control is the same
  -- board with the same two Swamps, settled.
  Spec.it s "CR 302.6 an Ancestor that arrived this turn cannot outlast" $ do
    (oid, gs) <- outlastBoard s registry 2
    let sick = gs {GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) oid (GameState.objects gs)}
    Spec.assertEqWith s "the ability is minted all the same" (length (Activatable.abilitiesFor oid sick)) 1
    Spec.assertEqWith s "but not offered" (activationsOf oid (Action.legalActions S.alice sick)) []
    Spec.assertBool s (not (null (activationsOf oid (Action.legalActions S.alice gs)))) "and offered once it has settled"

  -- CR 118.3: the printed half of the cost still has to be payable. One Swamp is
  -- not {1}{B}.
  Spec.it s "CR 118.3 outlast is not offered without the mana" $ do
    (oneId, one) <- outlastBoard s registry 1
    (twoId, two) <- outlastBoard s registry 2
    Spec.assertEqWith s "one Swamp cannot pay {1}{B}" (activationsOf oneId (Action.legalActions S.alice one)) []
    Spec.assertBool s (not (null (activationsOf twoId (Action.legalActions S.alice two)))) "two can"

-- Answers CR 601.2b's ChooseCost with `pick` and aims every target at `victim`.
payingAt :: ([Cost.Type.Cost Keyword.Keyword] -> Cost.Type.Cost Keyword.Keyword) -> ObjectId.ObjectId -> Prompt.Prompt r -> r
payingAt pick victim p = case p of
  Prompt.ChooseCost _ _ _ costs _ _ -> Cost.untagged (pick (fmap CandidateCost.cost costs))
  _ -> aimAtOffered victim p

-- Kíli the Resourceful, checked against Scryfall on 2026-09-28: "As long as you
-- have an enduring story, you may pay {0} rather than pay the equip cost of the
-- first equip ability you activate each turn." CR 118.9's alternative cost,
-- reached through CR 602.2b, and announced at CR 601.2b by Prompt.ChooseCost.
--
-- WHY AEGIS OF THE LEGION AND BONESPLITTER. Equip {3} and equip {1}, so a {0}
-- paid, a {3} paid and a {1} paid are three different tapped counts. Four
-- Mountains pay both printed costs, so every leg is payable either way and what
-- discriminates is what was PAID. The enduring story is written onto alice
-- directly: storied's own check is data/scenarios/player-designation's, and
-- the pair here differs in the designation alone.
kiliTheResourcefulSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
kiliTheResourcefulSpec s registry = Spec.describe s "KiliTheResourceful" $ do
  let board storied = do
        kili <- S.printingOf s registry "Kíli the Resourceful"
        aegis <- S.printingOf s registry "Aegis of the Legion"
        splitter <- S.printingOf s registry "Bonesplitter"
        mammoth <- S.printingOf s registry "War Mammoth"
        mountain <- S.printingOf s registry "Mountain"
        let (kiliId, g0) = S.addPermanent kili S.alice (S.landsFor mountain S.alice 4 (Setup.emptyGame S.bothPlayers))
            (aegisId, g1) = S.addPermanent aegis S.alice g0
            (splitterId, g2) = S.addPermanent splitter S.alice g1
            (mammothId, g3) = S.addPermanent mammoth S.alice g2
            story = if storied then Set.insert PlayerDesignation.EnduringStory else id
            ready =
              g3
                { GameState.turn =
                    (GameState.turn g3)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      },
                  GameState.players = Map.adjust (\p -> p {Player.designations = story (Player.designations p)}) S.alice (GameState.players g3)
                }
        pure (aegisId, splitterId, mammothId, kiliId, ready)
      -- Equip one Equipment onto the Mammoth, answering the cost prompt with
      -- `pick`, and resolve it.
      equip pick equipmentId mammothId gs = case Projection.abilitiesOf equipmentId gs of
        [ability] -> S.runPure (payingAt pick mammothId) (S.runPure (payingAt pick mammothId) gs (Activate.activateAbility S.alice equipmentId ability)) Stack.resolveTop
        _ -> gs
      -- The {0}, by what the cost IS rather than by position.
      alternative :: [Cost.Type.Cost Keyword.Keyword] -> Cost.Type.Cost Keyword.Keyword
      alternative = const (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) [])
  -- "As long as you have an enduring story": the same board without one.
  Spec.it s "CR 118.9 without an enduring story there is no alternative" $ do
    (aegisId, _, mammothId, _, gs) <- board False
    let paid = equip alternative aegisId mammothId gs
    Spec.assertEqWith s "the Aegis's equip paid its printed {3}" (S.tappedCount S.alice paid) 3

-- CR 602.1b: an activation instruction "may state which players can activate
-- that ability", which is what CR 602.2's "unless the object specifically says
-- otherwise" defers to. The pool's two producers both print it as "Any player
-- may activate this ability": Glittering Lion ({2}{W} Creature -- Cat 2/2,
-- "{3}: Until end of turn, this creature loses 'Prevent all damage that would be
-- dealt to this creature.'") and Aether Storm ({3}{U} Enchantment, "Pay 4 life:
-- Destroy this enchantment. It can't be regenerated.").
--
-- The CONTROL is Withered Wretch ("{1}: Exile target card from a graveyard"),
-- which alice controls on the SAME board: same zone, same controller, a generic
-- activation cost bob's lands pay exactly as they pay the Lion's, and a target
-- that lives in a graveyard, so neither seat's offer turns on who could aim it.
-- The two abilities differ in the printed clause and in nothing else.
--
-- Both seats are asked about both permanents, and that is what makes the
-- negative discriminate: alice is offered the Wretch's ability on this very
-- board, so bob's not being offered it is CR 602.2's default rather than a
-- missing target or missing mana.
--
-- The Aether Storm case drives the offer rather than reading it -- the
-- activation is taken from the menu, so an ability the gate withheld is one no
-- board below can activate -- and its assertions are where CR 602.1a is read:
-- the life comes out of the ACTIVATING player, not the controller.
anyPlayerActivationSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
anyPlayerActivationSpec s registry = Spec.describe s "Any player may activate" $ do
  let offeredTo pid oid gs =
        any
          (\a -> case a of A.Activate o _ -> o == oid; _ -> False)
          ( Action.legalActions
              pid
              gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.priority = Just pid
                      }
                }
          )
      board = do
        plains <- S.printingOf s registry "Plains"
        lionPrinting <- S.printingOf s registry "Glittering Lion"
        wretchPrinting <- S.printingOf s registry "Withered Wretch"
        let lands = S.landsFor plains S.bob 3 (S.landsFor plains S.alice 3 (Setup.emptyGame S.bothPlayers))
            (lion, g1) = S.addPermanent lionPrinting S.alice lands
            (wretch, g2) = S.addPermanent wretchPrinting S.alice g1
            (_, g3) = S.addGraveyardCard plains S.alice g2
        pure
          ( lion,
            wretch,
            g3
              { GameState.turn =
                  (GameState.turn g3)
                    { TurnRegisters.phase = Phase.PrecombatMain
                    }
              }
          )

  Spec.it s "CR 602.1b the clause offers the ability to a player who controls neither the permanent nor its controller's seat" $ do
    (lion, wretch, gs) <- board
    Spec.assertBool s (offeredTo S.bob lion gs) "bob is offered the Lion's {3}"
    Spec.assertBool s (not (offeredTo S.bob wretch gs)) "CR 602.2 and the Wretch's {1}, printing no such clause, stays alice's"
    Spec.assertBool s (offeredTo S.alice wretch gs) "which alice is offered on this same board"
    Spec.assertBool s (offeredTo S.alice lion gs) "CR 602.1b widens rather than moves: the Lion's controller keeps it too"

-- Decline every block, and otherwise answer as the aggressive interpreter does.
-- Declining is what keeps the attacker unblocked, so the only route into CR
-- 509.1h's blocked status is the Trap Runner's ability.
noBlocks :: Prompt.Prompt r -> r
noBlocks p = case p of
  Prompt.DeclareBlockers {} -> Map.empty
  _ -> S.aggressiveAnswer p

-- noBlocks, plus taking every activation the engine offers and aiming it at
-- `victim` -- the interpreter the gameplay-level leg runs a whole combat phase
-- with. The target is PINNED rather than searched for, so a broken gate cannot
-- repair the assertion by finding some other legal creature.
noBlocksActivating :: ObjectId.ObjectId -> Prompt.Prompt r -> r
noBlocksActivating victim p = case p of
  Prompt.DeclareBlockers {} -> Map.empty
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature victim))) sets
  Prompt.ChooseAction _ _ options -> case filter isActivate options of
    a : _ -> a
    [] -> A.Pass
  _ -> S.aggressiveAnswer p

printedActivationCombatPointSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
printedActivationCombatPointSpec s registry = Spec.describe s "PrintedActivationCombatPoint" $ do
  -- The gameplay-level proof (design.md section 4), driven through the priority
  -- loop rather than by calling Activate.activateAbility. bob's life is the
  -- falsifier: the Piker is unblocked and declines to be blocked, so 2 damage is
  -- what reaches bob unless the ability makes it a blocked creature with nothing
  -- blocking it (CR 509.1h, then CR 510.1c assigning to no one).
  --
  -- Its own control is the same combat under the same declined blocks with no
  -- activation, so what saves bob is the ability and not the fixture.
  Spec.it s "CR 506.8b/g whole card: Trap Runner blocks the attacker in the declare blockers step" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    runner <- S.printingOf s registry "Trap Runner"
    let (gs0, ours, theirs) = S.combatBoardOf [piker] [runner]
    case (ours, theirs) of
      ([attackerId], [runnerId]) -> do
        -- Stopped at the end of combat step rather than run past it: CR 511.3
        -- empties Combat as that step ENDS, and the blocked status is what these
        -- assertions read. Combat damage (CR 510) has already been dealt by
        -- here, so bob's life is settled.
        let used = S.runToStep (Phase.Combat CombatStep.EndOfCombat) (noBlocksActivating attackerId) gs0
            idle = S.runToStep (Phase.Combat CombatStep.EndOfCombat) noBlocks gs0
        Spec.assertBool s (Combat.isBlocked attackerId used) "CR 509.1h: the ability made the attacker a blocked creature"
        Spec.assertEqWith s "with no creature blocking it" (Combat.blockersOf attackerId used) Set.empty
        Spec.assertEqWith s "so bob took nothing" (S.lifeOf S.bob used) (Just 20)
        Spec.assertEqWith s "and the Runner paid its {T}" (fmap Object.tapped (Game.lookupObject runnerId used)) (Just TapState.Tapped)
        Spec.assertBool s (not (Combat.isBlocked attackerId idle)) "control: without the activation the attacker is unblocked"
        Spec.assertEqWith s "control: so bob takes the Piker's 2" (S.lifeOf S.bob idle) (Just 18)
        Spec.assertEqWith s "control: and the Runner is untapped" (fmap Object.tapped (Game.lookupObject runnerId idle)) (Just TapState.Untapped)
      _ -> Spec.assertFailure s "fixture should have given alice an attacker and bob a Trap Runner"

  -- CR 506.8's other point, printed on the same kind of rider: Save Point (an
  -- Unknown Event playtest card, {1}{W} Enchantment) says "Activate only during
  -- combat before combat damage has been dealt". CR 510.1 and CR 510.2 deal
  -- combat damage as turn-based actions at the START of the combat damage step
  -- and CR 510.3 gives priority only afterwards, so the window closes as that
  -- step begins -- three steps open, two shut.
  --
  -- The FIVE readings are what make this more than a spot check, and they are
  -- what tell DuringCombatBefore apart from the two arms that already exist:
  -- ActivationRestriction.DuringPhase over PhaseSelector.CombatPhase would
  -- answer offered in all five (Turn.inWindow is containment), and
  -- AfterBlockersDeclared inverted would shut the declare blockers step.
  --
  -- bob's Prodigal Sorcerer is the anti-vacuity control this module's other
  -- rider groups use: an unrestricted {T} offered on every leg, so a leg with no
  -- Save Point activation is withholding that one ability rather than offering
  -- nothing at all. Save Point's own cost is a sacrifice with no mana and no
  -- target, so no leg can refuse it for a reason the rider has nothing to do
  -- with.
  Spec.it s "CR 506.8/510.2 the rider runs to the combat damage step and shuts as it begins" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    savePoint <- S.printingOf s registry "Save Point"
    prodigalSorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let (gs0, _, theirs) = S.combatBoardOf [piker] [savePoint, prodigalSorcerer]
        atAttackers =
          gs0
            { GameState.turn =
                (GameState.turn gs0)
                  { TurnRegisters.priority = Just S.bob
                  }
            }
        inStep step =
          atAttackers
            { GameState.turn =
                (GameState.turn atAttackers)
                  { TurnRegisters.phase = Phase.Combat step
                  }
            }
        outside =
          atAttackers
            { GameState.turn =
                (GameState.turn atAttackers)
                  { TurnRegisters.phase = Phase.PrecombatMain
                  }
            }
        offeredOn = Action.legalActions S.bob
    case theirs of
      [pointId, sorcererId] -> do
        Spec.assertBool s (not (any (null . activationsOf sorcererId . offeredOn) [inStep CombatStep.BeginningOfCombat, inStep CombatStep.DeclareAttackers, inStep CombatStep.DeclareBlockers, inStep CombatStep.CombatDamage, inStep CombatStep.EndOfCombat, outside])) "bob's unrestricted {T} is offered on every leg"
        Spec.assertEqWith s "offered in the beginning of combat step" (length (activationsOf pointId (offeredOn (inStep CombatStep.BeginningOfCombat)))) 1
        Spec.assertEqWith s "offered in the declare attackers step" (length (activationsOf pointId (offeredOn (inStep CombatStep.DeclareAttackers)))) 1
        Spec.assertEqWith s "offered in the declare blockers step" (length (activationsOf pointId (offeredOn (inStep CombatStep.DeclareBlockers)))) 1
        Spec.assertEqWith s "CR 510.2: not offered in the combat damage step, where damage has already been dealt" (activationsOf pointId (offeredOn (inStep CombatStep.CombatDamage))) []
        Spec.assertEqWith s "nor in the end of combat step" (activationsOf pointId (offeredOn (inStep CombatStep.EndOfCombat))) []
        Spec.assertEqWith s "and not outside combat at all" (activationsOf pointId (offeredOn outside)) []
      _ -> Spec.assertFailure s "fixture should have given bob a Save Point and a Prodigal Sorcerer"

-- `n` copies of a printing on the battlefield under alice, in her precombat
-- main phase.
--
-- Never a vanilla creature: the printing has to carry an activated ability, or
-- the loop reads an empty list of PROJECTED activated abilities
-- (Activatable.abilitiesForGiven) and the per-object gates never run at all.
-- Prodigal Sorcerer's "{T}: deals 1 damage to any target" is not a mana ability
-- (CR 605.1a: it requires a target), so its enumeration runs every conjunct,
-- including the two that ask about OTHER objects -- which is what makes it the
-- fixture worth differencing.
hoistBoardOf :: Printing.Printing -> Int -> GameState.GameState
hoistBoardOf printing n =
  let addOne gs _ = snd (S.addPermanent printing S.alice gs)
      board = List.foldl' addOne (Setup.emptyGame S.bothPlayers) [1 .. n]
   in board
        { GameState.turn =
            (GameState.turn board)
              { TurnRegisters.phase = Phase.PrecombatMain
              }
        }

-- `n` of EACH printing on the battlefield under alice. hoistBoardOf's mixed
-- twin: a board of ONE printing cannot tell "every permanent answered" from
-- "the first permanent's answer was reused".
hoistMixedBoard :: [Printing.Printing] -> Int -> GameState.GameState
hoistMixedBoard printings n =
  let addOne gs printing = snd (S.addPermanent printing S.alice gs)
      board = List.foldl' addOne (Setup.emptyGame S.bothPlayers) (concat (replicate n printings))
   in board
        { GameState.turn =
            (GameState.turn board)
              { TurnRegisters.phase = Phase.PrecombatMain
              }
        }

-- Activatable.activatableGiven fed everything Action.legalActions hoists for it.
-- One expression, so the spec below reads as a differential rather than as a
-- pile of arguments.
threadedGate :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState -> Bool
threadedGate pid oid ability gs =
  let board = Snapshot.whole gs
   in Activatable.activatableGiven (Target.poolsOf board gs) (Cost.supplyManaSourcesGiven (Cost.manaActivationsGiven (PlayerEffect.applying pid gs)) (Snapshot.grants board) (Snapshot.projected board) (Snapshot.offBoard board) pid gs) pid oid ability gs

-- Action.legalActions' two ACTIVATION lists rebuilt out of the plain per-call
-- wrappers, which hoist nothing: Activatable.activatable projects each object for
-- itself and builds a fresh base pool and a fresh mana-source sweep per ability,
-- and Mana.manaSources takes its own board. Same candidate objects in the same
-- order as the enumeration -- Activatable.activationSources, its plain half -- so
-- the two lists are comparable element for element and a hoist that reordered
-- the menu would show up here.
--
-- Only those two, because they are the only ones #716 and #1073 touched. The
-- other kinds of action in the menu are enumerated identically either way, so
-- the spec compares this against the enumeration's activation slice.
referenceActivations :: PlayerId.PlayerId -> GameState.GameState -> [A.Action]
referenceActivations pid gs =
  let forObject oid = fmap (A.Activate oid) (filter (\ab -> Activatable.activatable pid oid ab gs) (Activatable.abilitiesFor oid gs))
      zones = Activatable.activationSources pid gs
   in concatMap forObject zones <> fmap A.ActivateManaAbility (Mana.manaSources Cost.manaActivations pid gs)

-- The enumeration's activation slice. EXHAUSTIVE over Action, so a new kind of
-- action has to be classified here rather than silently dropping out of the
-- comparison above.
activationsIn :: [A.Action] -> [A.Action]
activationsIn =
  let isActivation action = case action of
        A.Activate _ _ -> True
        A.ActivateManaAbility _ -> True
        A.Pass -> False
        A.Play _ _ -> False
        A.Cast {} -> False
        A.TurnFaceUp {} -> False
        A.Unlock _ _ -> False
        A.DiscardFromHand _ -> False
        A.PerformAsASorcery _ -> False
        A.TurnConspiracyFaceUp _ -> False
        A.Plot {} -> False
        A.Foretell _ -> False
        A.Suspend _ -> False
        A.PutCompanionIntoHand -> False
        A.RollPlanarDie -> False
        A.RerollShownDie _ _ -> False
        A.Ignore _ _ -> False
        A.EndEffect {} -> False
        A.MakeLaterPayment {} -> False
        A.PayLifeForMana _ _ -> False
   in filter isActivation

-- Action.legalActions threads ONE control-grant walk and ONE whole-board
-- projection through both halves of its loop, and #1073 hoisted two more
-- whole-board structures out of the per-ability loop -- the base target pools
-- and the mana-source sweep. A hoist that drops or reorders a legal action is a
-- RULES bug rather than a slow one, so these two pin the ANSWER: each reruns
-- the same question through the unhoisted path and demands the same reply.
--
-- These arrived with the allocation guard #578 built and outlived it: that
-- guard measured what the enumeration COST and was removed as compiler-specific,
-- while these measure what it ANSWERS and are ordinary rules assertions.
hoistDifferentialSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
hoistDifferentialSpec s registry = do
  -- Activatable.activatable passes Snapshot.onDemand, so the plain
  -- side really does project each object for itself through
  -- Projection.projectGiven's per-object fallback while the threaded side reads
  -- the pre-projected board. It is still a REGRESSION FENCE and not a proof,
  -- since both sides read the same GameState -- the proof is the snapshot
  -- argument at Projection.projectGiven.
  Spec.it s "the threaded board answers what the unthreaded one answers" $ do
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let board = hoistBoardOf sorcerer 8
        oids = Set.toList (GameState.battlefield board)
        viaPlain oid = filter (\ab -> Activatable.activatable S.alice oid ab board) (Activatable.abilitiesFor oid board)
        viaThreaded oid = filter (\ab -> threadedGate S.alice oid ab board) (Activatable.abilitiesFor oid board)
    Spec.assertEqWith s "the plain gate offers something to differ about" (fmap (length . viaPlain) oids) (replicate 8 1)
    Spec.assertEqWith s "and the threaded gate agrees with it object for object" (fmap viaThreaded oids) (fmap viaPlain oids)

  -- THE WHOLE MENU, not one gate.
  --
  -- A MIXED board, and that is what makes it discriminate. These four differ in
  -- every conjunct the hoists reach -- a targeting activation (Prodigal
  -- Sorcerer), a mana ability with no target (Llanowar Elves), a land whose mana
  -- ability costs no {T} of a creature (Mountain), and a creature with no
  -- activated ability at all (Hill Giant) -- so the reference and the
  -- enumeration each answer a different action count per permanent.
  Spec.it s "the enumeration answers what the unhoisted wrappers answer" $ do
    printings <- traverse (S.printingOf s registry) ["Prodigal Sorcerer", "Llanowar Elves", "Mountain", "Hill Giant"]
    let board = hoistMixedBoard printings 6
        reference = referenceActivations S.alice board
    -- 6 Sorcerer activations + 6 Elf and 6 Mountain mana activations, and
    -- nothing from the Bears: three different answers on one board, so a hoist
    -- that reused one permanent's answer cannot pass this.
    Spec.assertEqWith s "the reference offers three different per-permanent answers to differ about" (length reference) 18
    Spec.assertEqWith s "and the hoisted enumeration answers it action for action" (activationsIn (Action.legalActions S.alice board)) reference

  -- The cost walks Snapshot hoists: Bloodthrone Vampire's sacrifice
  -- pool, and Consulate Dreadnought's crew pool under CR 702.122d. Blind-Spot
  -- Giant (4) and Hill Giant (3) reach crew 6 only while the Giant is not
  -- under Revoke Privileges.
  Spec.it s "the enumeration answers the sacrifice and crew gates the wrappers answer" $ do
    printings <- traverse (S.printingOf s registry) ["Bloodthrone Vampire", "Consulate Dreadnought", "Blind-Spot Giant", "Hill Giant"]
    revoke <- S.printingOf s registry "Revoke Privileges"
    let board = hoistMixedBoard printings 1
        offered gs = activationsIn (Action.legalActions S.alice gs)
        crews gs =
          length
            ( filter
                (== dreadnoughtId)
                ( do
                    A.Activate oid _ <- offered gs
                    pure oid
                )
            )
        -- hoistMixedBoard adds them in `printings`' order, ids ascending.
        (vampireId, dreadnoughtId, giantId) = (Set.elemAt 0 (GameState.battlefield board), Set.elemAt 1 (GameState.battlefield board), Set.elemAt 2 (GameState.battlefield board))
        (auraId, unattached) = S.addPermanent revoke S.alice board
        enchanted = S.attach auraId giantId unattached
    Spec.assertEqWith s "the Dreadnought's crew is offered with the Giant free" (crews board) 1
    Spec.assertEqWith s "and refused with the Giant under Revoke Privileges" (crews enchanted) 0
    Spec.assertEqWith
      s
      "the Vampire's sacrifice is offered"
      ( length
          ( do
              A.Activate oid _ <- offered enchanted
              Monad.guard (oid == vampireId)
              pure oid
          )
      )
      1
    Spec.assertEqWith s "and the hoisted enumeration answers the wrappers action for action" (offered enchanted) (referenceActivations S.alice enchanted)

  -- The off-battlefield arms Snapshot.offBoard serves (#6472): Reassembling
  -- Skeleton's return from a graveyard and Faerie Macabre's discard from a hand,
  -- beside a buried Mountain offering nothing.
  Spec.it s "the enumeration answers the graveyard and hand activations the wrappers answer" $ do
    swamp <- S.printingOf s registry "Swamp"
    skeleton <- S.printingOf s registry "Reassembling Skeleton"
    mountain <- S.printingOf s registry "Mountain"
    macabre <- S.printingOf s registry "Faerie Macabre"
    let (skeletonId, buried) = S.addGraveyardCard skeleton S.alice (hoistMixedBoard [swamp] 2)
        (_, withMountain) = S.addGraveyardCard mountain S.alice buried
        (macabreId, board) = S.addHandCard macabre S.alice withMountain
        offered = activationsIn (Action.legalActions S.alice board)
    Spec.assertEqWith
      s
      "the Skeleton and the Macabre each offer their ability"
      ( List.sort
          ( do
              A.Activate oid _ <- offered
              pure oid
          )
      )
      (List.sort [skeletonId, macabreId])
    Spec.assertEqWith s "and the hoisted enumeration answers the wrappers action for action" offered (referenceActivations S.alice board)

-- CR 101.1 / 602.2b / 601.2c, the two halves of an activation's announced X that
-- only a card printing both can prove: a ceiling the ABILITY's own words put on
-- the value, and a target slot whose CR 202.3 computed bound reads the value once
-- it is named.
--
-- Blighted Nightmare {2}{B} Enchantment (YECL, digital-only), Oracle text checked
-- against Scryfall 2026-09-03: "When this enchantment enters, creature cards in
-- your graveyard perpetually get +1/+1. / Blight X, Return this enchantment to
-- its owner's hand: Return target creature card with mana value X or less from
-- your graveyard to the battlefield. X can't be greater than the greatest
-- toughness among creatures you control. Activate only as a sorcery."
--
-- The enters trigger is not exercised here: every board below places the
-- Nightmare without an enters event. Parun.ExpirySpec's "Blighted Nightmare's
-- perpetual +1/+1 applies in the graveyard and follows the card out" proves it.
--
-- THE FALSIFIER for the whole group is an X that reaches neither the ceiling nor
-- the slot. A blight's demand never grows (Cost.demandGrowsWithX), so the
-- ability's own ceiling is the ONLY thing on this board that refuses a value; and
-- the slot's bound is the only thing keeping the mana value 4 card out. Drop
-- either and the board below still activates -- with the wrong card, or with no
-- refusal at all.
--
-- alice controls the Nightmare, a creature whose toughness is the ceiling, and a
-- Goblin Piker to take the blight; her graveyard holds a mana value 3 creature
-- card and a mana value 4 one. Every number on the board is distinct: two
-- creatures, toughnesses 3 (or 4) and 1, mana values 3 and 4.
blightedNightmareBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  String ->
  m (Printing.Printing, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
blightedNightmareBoard s registry tallest = do
  nightmare <- S.printingOf s registry "Blighted Nightmare"
  tall <- S.printingOf s registry tallest
  piker <- S.printingOf s registry "Goblin Piker"
  tyrant <- S.printingOf s registry "Kalakscion, Hunger Tyrant"
  giant <- S.printingOf s registry "Hill Giant"
  let (srcId, g0) = S.addPermanent nightmare S.alice (Setup.emptyGame S.bothPlayers)
      (_, g1) = S.addPermanent tall S.alice g0
      (pikerId, g2) = S.addPermanent piker S.alice g1
      (tyrantId, g3) = S.addGraveyardCard tyrant S.alice g2
      (giantId, g4) = S.addGraveyardCard giant S.alice g3
  pure
    ( nightmare,
      srcId,
      pikerId,
      tyrantId,
      giantId,
      g4
        { GameState.turn =
            (GameState.turn g4)
              { TurnRegisters.activePlayer = S.alice,
                TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.priority = Just S.alice
              }
        }
    )

-- The names in pid's graveyard. NAMES and not ids: a card that leaves the
-- graveyard for the battlefield is a new object (CR 400.7), so an id-keyed read
-- would answer the same however the activation went.
graveyardNames :: PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
graveyardNames pid gs = Maybe.mapMaybe (\oid -> fmap S.nameOf (Game.cardOf oid gs)) (Game.zoneMembers Zone.Graveyard pid gs)

-- Announces X, pins CR 701.68a's blight to one creature, and narrows the target
-- slot to one graveyard card by FILTERING the offered set: the pool decides which
-- flavour of Recipient a candidate arrives as, and a hand-built one of another
-- flavour is dropped by CR 608.2b's re-read.
answerBlightXTargeting :: Natural.Natural -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
answerBlightXTargeting x blighted wanted p = case p of
  Prompt.ChooseX {} -> XDecision.Announces x
  Prompt.ChooseBlight {} -> blighted
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((== Just wanted) . Recipient.objectOf) . snd) sets
  _ -> S.identityAnswer p

abilityCeilingSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
abilityCeilingSpec s registry = Spec.describe s "AbilityCeilingAndBoundSlot" $ do
  -- CR 101.2 for the direction, and reject-not-repair for the posture: the
  -- announcement is honoured and then loses the ability. The SAME board as the
  -- whole-card case above, differing in the announced value alone.
  Spec.it s "CR 101.1/602.2 an X above the ability's ceiling is a no-op" $ do
    (nightmare, srcId, pikerId, tyrantId, _, g1) <- blightedNightmareBoard s registry "Ogre Sentry"
    tyrant <- S.printingOf s registry "Kalakscion, Hunger Tyrant"
    let act = do Activate.activateAbility S.alice srcId (theAbility nightmare); Stack.resolveTop
        after = snd (Engine.runGamePure (answerBlightXTargeting 4 pikerId tyrantId) g1 act)
    Spec.assertEqWith s "nothing came back from the graveyard" (S.countOnBattlefieldByName (S.printingName tyrant) S.alice after) 0
    Spec.assertEqWith s "both cards are still in it" (length (graveyardNames S.alice after)) 2
    Spec.assertBool s (S.onBattlefield srcId after) "the Nightmare was not returned to hand"
    Spec.assertEqWith s "and no -1/-1 counter was paid" (S.counterOf CounterKind.MinusOneMinusOne pikerId after) 0
    Spec.assertEqWith s "with nothing left on the stack" (TurnRegisters.stack (GameState.turn after)) []

  -- The bound's other direction, on the same board and the same announcement: a
  -- card the announced X does not reach is not among the recipients the slot
  -- offers. The Tyrant is then the one legal target and is taken unasked, so the
  -- answer naming the Giant is never read.
  Spec.it s "CR 601.2c a graveyard card whose mana value exceeds the announced X is not offered" $ do
    (nightmare, srcId, pikerId, _, giantId, g1) <- blightedNightmareBoard s registry "Ogre Sentry"
    giant <- S.printingOf s registry "Hill Giant"
    tyrant <- S.printingOf s registry "Kalakscion, Hunger Tyrant"
    let act = do Activate.activateAbility S.alice srcId (theAbility nightmare); Stack.resolveTop
        after = snd (Engine.runGamePure (answerBlightXTargeting 3 pikerId giantId) g1 act)
    Spec.assertEqWith s "the mana value 4 card did not come back" (S.countOnBattlefieldByName (S.printingName giant) S.alice after) 0
    Spec.assertEqWith s "the mana value 3 card did" (S.countOnBattlefieldByName (S.printingName tyrant) S.alice after) 1
    Spec.assertEqWith s "leaving the Giant alone in the graveyard" (length (graveyardNames S.alice after)) 1

-- The pool's second producer of the same rider, and the one whose EFFECT the
-- rider gates rather than a ping: Shellfish Scholar (Alchemy: Bloomburrow,
-- digital) prints "Threshold -- {T}: Spells you cast from your graveyard this
-- turn cost {2} less to cast. Activate only if seven or more cards are in your
-- graveyard." Oracle text checked against Scryfall 2026-09-03.
--
-- alice controls the Scholar and ONE Island, and Think Twice ("Flashback
-- {2}{U}") lies in her graveyard. One Island cannot pay {2}{U}, so the flashback
-- is affordable only after the reduction, and the reduction is reachable only
-- through the rider -- which makes the pair of boards below differ in the count
-- alone and still differ in what alice ends the loop having done.
shellfishBoard :: (Stack.HasCallStack) => Printing.Printing -> Printing.Printing -> Printing.Printing -> Int -> (ObjectId.ObjectId, GameState.GameState)
shellfishBoard scholar island thinkTwice filler =
  let (scholarId, gs0) = S.addPermanent scholar S.alice (S.landsInPlay island 1)
      (_, gs1) = S.addGraveyardCard thinkTwice S.alice gs0
      gs2 :: GameState.GameState
      gs2 = iterate (snd . S.addGraveyardCard island S.alice) gs1 !! filler
      -- CR 104.3c would lose alice the game out from under the assertions when
      -- Think Twice draws.
      (_, gs3) = S.addLibraryCard island S.alice gs2
   in ( scholarId,
        gs3
          { GameState.turn =
              (GameState.turn gs3)
                { TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Activates whatever is offered, else casts, else passes -- so the Scholar's
-- ability is taken before the flashback it pays for becomes affordable.
scholarAnswer :: Prompt.Prompt r -> r
scholarAnswer p = case p of
  Prompt.ChooseAction _ _ options -> case filter isActivate options of
    a : _ -> a
    [] -> case filter isCast options of
      c : _ -> c
      [] -> A.Pass
  Prompt.ChooseManaSource _ _ _ candidates _ -> Just (NonEmpty.head candidates)
  _ -> S.identityAnswer p

isCast :: A.Action -> Bool
isCast a = case a of
  A.Cast {} -> True
  _ -> False

printedActivationThresholdReductionSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
printedActivationThresholdReductionSpec s registry = Spec.describe s "PrintedActivationThresholdReduction" $ do
  -- CR 702.34a: flashback casts the card from the graveyard and exiles it as it
  -- resolves, so the exile is what says the {U} was actually paid -- a cast that
  -- was rewound for want of mana (CR 601.2) leaves the card where it lay.
  Spec.it s "CR 602.5 whole card: with seven cards buried the Scholar's reduction pays for the flashback" $ do
    scholar <- S.printingOf s registry "Shellfish Scholar"
    island <- S.printingOf s registry "Island"
    thinkTwice <- S.printingOf s registry "Think Twice"
    let (_, board) = shellfishBoard scholar island thinkTwice 6
        after = S.runPure scholarAnswer board Engine.priorityLoop
    Spec.assertEqWith s "CR 702.34a exiled Think Twice as it resolved" (length (Game.zoneMembers Zone.Exile S.alice after)) 1
    Spec.assertEqWith s "and alice drew the card it promised" (S.handSize S.alice after) 1

-- CR 602.5b's own example of a "restriction on its use", printed on a card about
-- itself: Locust Swarm (Mirage) prints "{G}: Regenerate this creature." beside
-- "{G}: Untap this creature. Activate only once each turn." Oracle text checked
-- against Scryfall 2026-09-06.
--
-- THE RIDER IS ON ONE OF TWO ABILITIES of one permanent, which is the grain a
-- record keyed only by the source cannot express (CR 606.3's loyalty limit is
-- keyed that way and needs no more): the regenerate ability stays offered while
-- the untap one is spent.
--
-- FOUR Forests, which is four activations of {G}: the rider is the only thing
-- between alice and a second untap, so a board that ignored it would tap every
-- Forest. The Swarm starts TAPPED, so the activation that IS allowed has
-- something to do and the board can say it happened.
locustBoard :: Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, GameState.GameState)
locustBoard swarm forest =
  let (swarmId, gs) = S.addPermanent swarm S.alice (S.landsInPlay forest 4)
   in ( swarmId,
        (S.tapObject swarmId gs)
          { GameState.turn =
              (GameState.turn (S.tapObject swarmId gs))
                { TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.alice,
                  TurnRegisters.remaining = Seq.empty
                }
          }
      )

-- The offer carrying CR 602.5b's per-turn rider, told from the same permanent's
-- other ability by the rider the card printed rather than by an index into the
-- face.
isOnlyOnceEachTurn :: A.Action -> Bool
isOnlyOnceEachTurn a = case a of
  A.Activate _ ability -> elem (ActivationRestriction.TimesEachTurn 1) (ActivatedAbility.restrictions ability)
  _ -> False

-- Takes the once-each-turn activation whenever the engine offers it and passes
-- otherwise, so a second one is refused by the rules rather than declined by the
-- interpreter -- and the regenerate ability is never taken, which is what leaves
-- the tapped-Forest count reading the rider alone.
onlyOnceEachTurnAnswer :: Prompt.Prompt r -> r
onlyOnceEachTurnAnswer p = case p of
  Prompt.ChooseAction _ _ options -> case filter isOnlyOnceEachTurn options of
    a : _ -> a
    [] -> A.Pass
  Prompt.ChooseManaSource _ _ _ candidates _ -> Just (NonEmpty.head candidates)
  _ -> S.identityAnswer p

printedActivationOnlyOnceEachTurnSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
printedActivationOnlyOnceEachTurnSpec s registry = Spec.describe s "PrintedActivationOnlyOnceEachTurn" $ do
  -- CR 602.5b's grain: the restriction is about the ABILITY, not the permanent.
  -- The same board, once the untap ability is spent -- the {G} regenerate ability
  -- is still offered off the same object, and the untap one is not.
  Spec.it s "CR 602.5b the permanent's other ability is untouched" $ do
    swarm <- S.printingOf s registry "Locust Swarm"
    forest <- S.printingOf s registry "Forest"
    let (swarmId, board) = locustBoard swarm forest
        after = S.runPure onlyOnceEachTurnAnswer board Engine.priorityLoop
        offered = activationsOf swarmId (Action.legalActions S.alice after)
    Spec.assertEqWith s "the once-each-turn ability is not offered again this turn" (filter isOnlyOnceEachTurn offered) []
    Spec.assertEqWith s "but the Swarm's regenerate ability still is" (length (filter (not . isOnlyOnceEachTurn) offered)) 1

-- CR 702.167: craft, the one keyword whose ability exiles out of two zones at
-- once --- "[Cost], Exile this permanent, Exile [materials] from among
-- permanents you control and/or cards in your graveyard: Return this card to the
-- battlefield transformed under its owner's control. Activate only as a
-- sorcery."
--
-- Tithing Blade // Consuming Sepulcher {1}{B} Artifact, "Craft with creature
-- {4}{B}", whose back face is Consuming Sepulcher (Oracle text checked against
-- Scryfall, 2026-09-19). Its front face's entry trigger touches nothing below
-- --- no case here puts the Blade onto the battlefield by an entry.
--
-- The BATTLEFIELD material is a Goblin Piker and the GRAVEYARD one an Armored
-- Galleon, distinct printings, so a case that reads what was exiled names which
-- zone it came out of. Each zone holds exactly one, so a reading that offered
-- either zone alone would raise no prompt at all and the elision at one
-- candidate would settle the choice.
--
-- Five Swamps, which is exactly {4}{B}.
craftBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Printing.Printing -> Printing.Printing -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
craftBoard s registry onBattlefield inGraveyard = do
  blade <- S.printingOf s registry "Tithing Blade"
  swamp <- S.printingOf s registry "Swamp"
  let (bladeId, g0) = S.addPermanent blade S.alice (S.landsInPlay swamp 5)
      (thereId, g1) = S.addPermanent onBattlefield S.alice g0
      (gyId, g2) = S.addGraveyardCard inGraveyard S.alice g1
  pure
    ( bladeId,
      thereId,
      gyId,
      g2
        { GameState.turn =
            (GameState.turn g2)
              { TurnRegisters.priority = Just S.alice,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.phase = Phase.PostcombatMain
              }
        }
    )

-- The one object the payer exiles as rule 702.167a's [materials], picked out of
-- the offer BY FILTERING it rather than by building a set of its own, so an
-- answer naming something the engine never offered cannot repair the assertion.
craftExiling :: ObjectId.ObjectId -> Prompt.Prompt r -> r
craftExiling oid p = case p of
  Prompt.ChooseMaterials _ _ _ candidates _ _ -> Set.fromList (filter (== oid) candidates)
  _ -> S.identityAnswer p

-- The arm above with TWO objects, for rule 702.167a's "one or more": the answer
-- is still cut out of the offer rather than built, so an answer the engine never
-- offered cannot repair the assertion, and it is bigger than the minimum the
-- prompt carries.
craftExilingBoth :: ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
craftExilingBoth first second p = case p of
  Prompt.ChooseMaterials _ _ _ candidates _ _ -> Set.fromList (filter (\c -> c == first || c == second) candidates)
  _ -> S.identityAnswer p

-- CR 702.167c / 613.1f: The Enigma Jewel // Locus of Enlightenment, "Craft with
-- four or more nonlands with activated abilities {8}{U}", whose back face "has
-- each activated ability of the exiled cards used to craft it. You may activate
-- each of those abilities only once each turn." (Oracle text checked against
-- Scryfall, 2026-10-02). Each activation below resolves through Stack.resolveTop
-- with no settle, so the Locus's own "copy it" trigger is never placed and no
-- ping is doubled; data/scenarios/event-trigger's Locus case is that trigger.
--
-- The four materials sit in alice's graveyard, exactly the minimum, so the
-- prompt is elided: TWO Brothers of Fire, a Withered Wretch, and an Omen Hawker,
-- whose only ability is a mana ability, which "with activated abilities"
-- admits. Nine Islands pay the craft; ten Mountains added afterwards pay the
-- borrowed Wretch's {1}, both Brothers' {1}{R}{R}, and three more, so every
-- refusal below is a rule's and not the mana's.
--
-- Three readings the board tells apart. The borrowed Wretch exiles bob's Ashling
-- the Pilgrim, which the Locus's own ability links to it (CR 607.2a) but which
-- was not used to craft it, so the Locus must not gain Ashling's ability. The
-- two Brothers' abilities are identically worded, and CR 602.5c (the Jewel's
-- ruling says it outright) makes each its own once-each-turn: bob takes 2, where
-- one shared record would stop him at 1. And neither is offered a third time.
locusSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
locusSpec s registry =
  Spec.it s "CR 702.167c Locus of Enlightenment has each material's activated abilities, each once each turn" $ do
    jewel <- S.printingOf s registry "The Enigma Jewel"
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    brothers <- S.printingOf s registry "Brothers of Fire"
    wretch <- S.printingOf s registry "Withered Wretch"
    ashling <- S.printingOf s registry "Ashling the Pilgrim"
    materials <- mapM (S.printingOf s registry) ["Brothers of Fire", "Brothers of Fire", "Withered Wretch", "Omen Hawker"]
    let (jewelId, g0) = S.addPermanent jewel S.alice (S.landsInPlay island 9)
        g1 = List.foldl' (\g p -> snd (S.addGraveyardCard p S.alice g)) g0 materials
        (ashlingId, g2) = S.addGraveyardCard ashling S.bob g1
        board =
          g2
            { GameState.turn =
                (GameState.turn g2)
                  { TurnRegisters.priority = Just S.alice,
                    TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.PostcombatMain
                  }
            }
        modalsOf printing = let (o, g) = S.addPermanent printing S.bob board in fmap ActivatedAbility.modal (Activatable.abilitiesFor o g)
        crafted = case filter isCraftAbility (Activatable.abilitiesFor jewelId board) of
          [ability] -> S.runPure S.identityAnswer board (Activate.activateAbility S.alice jewelId ability >> Stack.resolveTop)
          _ -> board
        withMountains = List.foldl' (\g _ -> snd (S.addPermanent mountain S.alice g)) crafted [1 .. 10 :: Int]
        locusIds = filter (\o -> Set.member (CardName.MkCardName (Text.pack "Locus of Enlightenment")) (Projection.namesOf o withMountains)) (Game.zoneMembers Zone.Battlefield S.alice withMountains)
        offered printing g = do
          A.Activate o a <- Action.legalActions S.alice g
          Monad.guard (elem o locusIds)
          Monad.guard (elem (ActivatedAbility.modal a) (modalsOf printing))
          pure (o, a)
        activate g = case offered brothers g of
          (o, a) : _ -> S.runPure (aimAt S.bob) g (Activate.activateAbility S.alice o a >> Stack.resolveTop)
          [] -> g
        aimAtAshling :: Prompt.Prompt r -> r
        aimAtAshling p = case p of
          Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((== Just ashlingId) . Recipient.objectOf) . snd) sets
          _ -> S.identityAnswer p
        exiledAshling = case offered wretch withMountains of
          (o, a) : _ -> S.runPure aimAtAshling withMountains (Activate.activateAbility S.alice o a >> Stack.resolveTop)
          [] -> withMountains
        fired = activate (activate exiledAshling)
    Spec.assertEqWith s "CR 602.5c / 702.167c the Locus pings bob once with EACH exiled Brothers of Fire's ability" (S.lifeOf S.bob fired) (Just 18)
    Spec.assertEqWith s "CR 602.5b and neither is offered a third time this turn, three Mountains still untapped" (fmap fst (offered brothers fired)) []
    Spec.assertEqWith s "CR 607.2a / 702.167c the Ashling the borrowed Wretch exiled gave the Locus nothing" (fmap fst (offered ashling fired)) []

-- CR 613.1f's named removal aimed at a TRIGGERED ability. Synthetic Silenced
-- Sentinel {2}{W} 2/3: "Whenever this creature attacks, you gain 1 life. {W}:
-- This creature loses 'Whenever this creature attacks, you gain 1 life.'" No
-- printed card removes one of its own triggered abilities by name.
--
-- The same attack on two boards, one with the {W} resolved first. The trigger
-- is the gameplay difference; the surviving activated ability is what tells the
-- named removal from Humility's LoseAllAbilities.
silencedSentinelSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
silencedSentinelSpec s registry = Spec.describe s "Synthetic Silenced Sentinel (CR 613.1f)" $ do
  let sentinel = S.aliasRef "sentinel"
      board =
        S.board
          ( S.battlefield S.alice [S.settled "sentinel" "Synthetic Silenced Sentinel", S.settled "mana" "Plains"]
              :| [S.playerSetup S.bob]
          )
          S.alice
          S.beginningOfCombat
      silencing = S.on S.beginningOfCombat S.alice (S.activateAction sentinel Choices.none {Choices.manaSources = Seq.singleton (Just (S.aliasRef "mana"))})
      attacking = S.on S.declareAttackers S.alice (S.attack [sentinel])
      sentinelsOf gs = filter (\o -> Set.member (CardName.MkCardName (Text.pack "Synthetic Silenced Sentinel")) (Projection.namesOf o gs)) (Game.zoneMembers Zone.Battlefield S.alice gs)
  Spec.it s "CR 603.2 without the {W} the attack gains alice 1 life" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [attacking]) built S.combatGame
    Spec.assertEqWith s "the trigger resolved" (S.lifeOf S.alice after) (Just 21)
  Spec.it s "CR 613.1f after the {W} the attack gains nothing, and the {W} survives" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [silencing, attacking]) built S.combatGame
    Spec.assertEqWith s "CR 613.1f the trigger is gone, so alice gains no life" (S.lifeOf S.alice after) (Just 20)
    Spec.assertEqWith s "and the Plains paid for the removal, the attack tapping the Sentinel" (S.tappedCount S.alice after) 2
    Spec.assertEqWith s "CR 613.1f the activated ability, named by nothing, stays" (fmap (length . (\x -> Projection.abilitiesOf x after)) (sentinelsOf after)) [1]

-- CR 613.1f / 604.2: Synthetic Muted Captain's "{W}: Until end of turn, this
-- creature loses "Other creatures you control get +1/+0."" names its own STATIC
-- ability, so the Goblin Piker beside it loses the bonus while the Captain keeps
-- the {W} ability a wipe would take too. The bonus is a pure layer-7c effect, so
-- CR 613.6 has nothing already applying to keep.
mutedCaptainSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
mutedCaptainSpec s registry = Spec.describe s "Synthetic Muted Captain (CR 613.1f)" $ do
  let captain = S.aliasRef "captain"
      board =
        S.board
          ( S.battlefield S.alice [S.settled "captain" "Synthetic Muted Captain", S.settled "piker" "Goblin Piker", S.settled "mana" "Plains"]
              :| [S.playerSetup S.bob]
          )
          S.alice
          S.beginningOfCombat
      muting = S.on S.beginningOfCombat S.alice (S.activateAction captain Choices.none {Choices.manaSources = Seq.singleton (Just (S.aliasRef "mana"))})
      noAttack = S.on S.declareAttackers S.alice (S.attack [])
      named name gs = filter (\o -> Set.member (CardName.MkCardName (Text.pack name)) (Projection.namesOf o gs)) (Game.zoneMembers Zone.Battlefield S.alice gs)
      powers name gs = fmap (\x -> Projection.powerOf x gs) (named name gs)
  Spec.it s "CR 604.2 without the {W} the Piker gets +1/+0" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [noAttack]) built S.combatGame
    Spec.assertEqWith s "the bonus applies" (powers "Goblin Piker" after) [Just 3]
  Spec.it s "CR 613.1f after the {W} the Piker is back to 2, and the {W} survives" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [muting, noAttack]) built S.combatGame
    Spec.assertEqWith s "CR 613.1f the named static ability is gone, so the Piker loses +1/+0" (powers "Goblin Piker" after) [Just 2]
    Spec.assertEqWith s "and the Plains paid for the removal" (S.tappedCount S.alice after) 1
    Spec.assertEqWith s "CR 613.1f the activated ability, named by nothing, stays" (fmap (length . (\x -> Projection.abilitiesOf x after)) (named "Synthetic Muted Captain" after)) [1]

-- CR 613.1f / 509.1b: Synthetic Grounded Sentry's "{W}: Until end of turn, this
-- creature loses 'This creature can't block.'" names its own RULE ability, so
-- the paid Sentry blocks alice's Grizzly Bears and keeps the {W} ability a wipe
-- would take too. The negative is the same script without the {W}, where the
-- harness refuses the scheduled block because it was never offered.
groundedSentrySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
groundedSentrySpec s registry = Spec.describe s "Synthetic Grounded Sentry (CR 613.1f)" $ do
  let sentry = S.aliasRef "sentry"
      board =
        S.board
          ( S.battlefield S.alice [S.settled "bears" "Grizzly Bears"]
              :| [S.battlefield S.bob [S.settled "sentry" "Synthetic Grounded Sentry", S.settled "mana" "Plains"]]
          )
          S.alice
          S.beginningOfCombat
      freeing = S.on S.beginningOfCombat S.bob (S.activateAction sentry Choices.none {Choices.manaSources = Seq.singleton (Just (S.aliasRef "mana"))})
      attacking = S.on S.declareAttackers S.alice (S.attack [S.aliasRef "bears"])
      blocking = S.on S.declareBlockers S.bob (S.block [(sentry, S.aliasRef "bears")])
      sentriesOf gs = filter (\o -> Set.member (CardName.MkCardName (Text.pack "Synthetic Grounded Sentry")) (Projection.namesOf o gs)) (Game.zoneMembers Zone.Battlefield S.bob gs)
  Spec.it s "CR 509.1b without the {W} the Sentry can't block" $ do
    built <- S.buildBoardOrFail s registry board
    Spec.assertBool s (Either.isLeft (Scenario.rehearse (S.turn 1 [attacking, blocking]) built S.combatGame)) "the block is never offered"
  Spec.it s "CR 613.1f after the {W} the Sentry blocks, and the {W} survives" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [freeing, attacking, blocking]) built S.combatGame
    Spec.assertEqWith s "CR 613.1f the Sentry blocked, so bob took no damage" (S.lifeOf S.bob after) (Just 20)
    Spec.assertEqWith s "CR 613.1f the activated ability, named by nothing, stays" (fmap (length . (\x -> Projection.abilitiesOf x after)) (sentriesOf after)) [1]

-- CR 613.1f / 604.2: Synthetic Hushed Warden's "{W}: Until end of turn, this
-- creature loses 'Your opponents can't gain life.'" names its own PLAYER ability.
-- bob's Synthetic Silenced Sentinel gains him 1 life when it attacks, which the
-- Warden stops until alice pays the {W}.
hushedWardenSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
hushedWardenSpec s registry = Spec.describe s "Synthetic Hushed Warden (CR 613.1f)" $ do
  let warden = S.aliasRef "warden"
      board =
        S.board
          ( S.battlefield S.alice [S.settled "warden" "Synthetic Hushed Warden", S.settled "mana" "Plains"]
              :| [S.battlefield S.bob [S.settled "sentinel" "Synthetic Silenced Sentinel"]]
          )
          S.bob
          S.beginningOfCombat
      unhushing = S.on S.beginningOfCombat S.alice (S.activateAction warden Choices.none {Choices.manaSources = Seq.singleton (Just (S.aliasRef "mana"))})
      attacking = S.on S.declareAttackers S.bob (S.attack [S.aliasRef "sentinel"])
      noBlock = S.on S.declareBlockers S.alice (S.block [])
      wardensOf gs = filter (\o -> Set.member (CardName.MkCardName (Text.pack "Synthetic Hushed Warden")) (Projection.namesOf o gs)) (Game.zoneMembers Zone.Battlefield S.alice gs)
  Spec.it s "CR 604.2 without the {W} bob gains no life" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [attacking, noBlock]) built S.combatGame
    Spec.assertEqWith s "the Warden stops the gain" (S.lifeOf S.bob after) (Just 20)
  Spec.it s "CR 613.1f after the {W} bob gains 1 life, and the {W} survives" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [unhushing, attacking, noBlock]) built S.combatGame
    Spec.assertEqWith s "CR 613.1f the named player ability is gone, so bob gains 1 life" (S.lifeOf S.bob after) (Just 21)
    Spec.assertEqWith s "CR 613.1f the activated ability, named by nothing, stays" (fmap (length . (\x -> Projection.abilitiesOf x after)) (wardensOf after)) [1]

-- CR 613.1f / 613.7: Synthetic Tethering Charm GRANTS "This creature can't
-- block." and its "{W}: Until end of turn, enchanted creature loses 'This
-- creature can't block.'" removes that grant by name, the later timestamp
-- winning. bob's enchanted Hill Giant then blocks alice's Grizzly Bears, and the
-- Charm stays on it. The negative is the same script without the {W}, where the
-- harness refuses the block because it was never offered.
tetheringCharmSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
tetheringCharmSpec s registry = Spec.describe s "Synthetic Tethering Charm (CR 613.1f)" $ do
  let giant = S.aliasRef "giant"
      board =
        S.board
          ( S.battlefield S.alice [S.settled "bears" "Grizzly Bears"]
              :| [ S.battlefield
                     S.bob
                     [ S.settled "giant" "Hill Giant",
                       (S.settled "charm" "Synthetic Tethering Charm") {Placement.attached = Just (Label.MkLabel (Text.pack "giant"))},
                       S.settled "mana" "Plains"
                     ]
                 ]
          )
          S.alice
          S.beginningOfCombat
      untethering = S.on S.beginningOfCombat S.bob (S.activateAction (S.aliasRef "charm") Choices.none {Choices.manaSources = Seq.singleton (Just (S.aliasRef "mana"))})
      attacking = S.on S.declareAttackers S.alice (S.attack [S.aliasRef "bears"])
      blocking = S.on S.declareBlockers S.bob (S.block [(giant, S.aliasRef "bears")])
      charmsOf gs = filter (\o -> Set.member (CardName.MkCardName (Text.pack "Synthetic Tethering Charm")) (Projection.namesOf o gs)) (Game.zoneMembers Zone.Battlefield S.bob gs)
  Spec.it s "CR 509.1b without the {W} the enchanted Giant can't block" $ do
    built <- S.buildBoardOrFail s registry board
    Spec.assertBool s (Either.isLeft (Scenario.rehearse (S.turn 1 [attacking, blocking]) built S.combatGame)) "the block is never offered"
  Spec.it s "CR 613.1f after the {W} the Giant blocks, and the Charm stays" $ do
    built <- S.buildBoardOrFail s registry board
    (_, after) <- S.runScriptOrFail s (S.turn 1 [untethering, attacking, blocking]) built S.combatGame
    Spec.assertEqWith s "CR 613.1f the granted restriction is gone, so the Giant blocked and bob took no damage" (S.lifeOf S.bob after) (Just 20)
    Spec.assertEqWith s "the Charm is still on the battlefield" (length (charmsOf after)) 1

-- CR 700.2a: Three Bowls of Porridge's modes once remembered can't be chosen,
-- so the gate refuses the ability with none left. No board reaches that: its
-- last mode sacrifices it. The memory is stamped by hand here, keyed as
-- Activate keys it; data/scenarios/three-bowls-of-porridge-offers-only-modes-it-hasnt-chosen.json
-- proves the announcement.
rememberedModesGateSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
rememberedModesGateSpec s registry = Spec.describe s "Three Bowls of Porridge (CR 700.2a)" $ do
  Spec.it s "CR 700.2a an activated ability whose every mode is remembered is not offered" $ do
    porridge <- S.printingOf s registry "Three Bowls of Porridge"
    mountain <- S.printingOf s registry "Mountain"
    let ability = theAbility porridge
        (srcId, g0) = S.addPermanent porridge S.alice (S.landsInPlay mountain 2)
        remembering n =
          g0
            { GameState.objects = Map.adjust (\o -> o {Object.chosenModes = Map.singleton (StackedAbility.Activated ability) (Map.fromList (fmap (\i -> (ModeIndex.MkModeIndex i, 1)) (take n [0 ..])))}) srcId (GameState.objects g0),
              GameState.turn = (GameState.turn g0) {TurnRegisters.priority = Just S.alice}
            }
    Spec.assertEqWith s "offered with a mode left, and not with none" (fmap (Activatable.activatable S.alice srcId ability . remembering) [0, 2, 3]) [True, True, False]

-- CR 602.5c / 113.2c: Gliding Licid's "{U}, {T}: This creature loses this
-- ability and becomes an Aura enchantment with enchant creature. Attach it to
-- target creature. You may pay {U} to end this effect." (Oracle text checked
-- against Scryfall, 2026-10-02) is NAMED, for its own "loses this ability", so
-- two Licid materials give the Locus two identically worded abilities. Each is
-- its own to the Locus's once-each-turn rider, so with the first Licid ability
-- on the stack and the Locus untapped -- the board edit stands for an untap
-- effect such as Twiddle -- the second is still offered, and a third is not.
-- The negative is the same board with a Brothers of Fire for the second Licid,
-- so the Locus holds one copy and the offer goes after one spend. Once the
-- first resolves, attaching gives the Locus a new timestamp (CR 613.7e), so
-- its grant applies after the removal and both abilities stand: the grant and
-- the removal are independent (CR 613.9's first example). No material has a
-- mana ability, which the Locus would otherwise tap to pay the Licid's {U} and
-- so leave its {T} unpaid.
locusLicidSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
locusLicidSpec s registry =
  Spec.it s "CR 602.5c two Gliding Licids give the Locus two once-each-turn animate abilities" $ do
    jewel <- S.printingOf s registry "The Enigma Jewel"
    island <- S.printingOf s registry "Island"
    licid <- S.printingOf s registry "Gliding Licid"
    giant <- S.printingOf s registry "Hill Giant"
    twins <- mapM (S.printingOf s registry) ["Gliding Licid", "Gliding Licid", "Withered Wretch", "Brothers of Fire"]
    single <- mapM (S.printingOf s registry) ["Gliding Licid", "Brothers of Fire", "Withered Wretch", "Brothers of Fire"]
    let (giantId, g0) = S.addPermanent giant S.bob (S.landsInPlay island 9)
        (jewelId, g1) = S.addPermanent jewel S.alice g0
        licidModals = let (o, g) = S.addPermanent licid S.bob g1 in fmap ActivatedAbility.modal (Activatable.abilitiesFor o g)
        craftWith materials =
          let board =
                Game.overTurn
                  ( \registers ->
                      registers
                        { TurnRegisters.priority = Just S.alice,
                          TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.phase = Phase.PostcombatMain
                        }
                  )
                  (List.foldl' (\g p -> snd (S.addGraveyardCard p S.alice g)) g1 materials)

              crafted = case filter isCraftAbility (Activatable.abilitiesFor jewelId board) of
                [ability] -> S.runPure S.identityAnswer board (Activate.activateAbility S.alice jewelId ability >> Stack.resolveTop)
                _ -> board
           in List.foldl' (\g _ -> snd (S.addPermanent island S.alice g)) crafted [1 .. 3 :: Int]
        locusIn g = filter (\o -> Set.member (CardName.MkCardName (Text.pack "Locus of Enlightenment")) (Projection.namesOf o g)) (Game.zoneMembers Zone.Battlefield S.alice g)
        offered g = do
          A.Activate o a <- Action.legalActions S.alice g
          Monad.guard (elem o (locusIn g))
          Monad.guard (elem (ActivatedAbility.modal a) licidModals)
          pure (o, a)
        untapLocus g = g {GameState.objects = List.foldl' (flip (Map.adjust (\o -> o {Object.tapped = TapState.Untapped}))) (GameState.objects g) (locusIn g)}
        animate g = case offered g of
          (o, a) : _ -> untapLocus (S.runPure (aimAtOffered giantId) g (Activate.activateAbility S.alice o a))
          [] -> g
        once = animate (craftWith twins)
    Spec.assertEqWith s "CR 602.5c / 113.2c with one Licid ability spent, the Locus's other Licid ability is still offered" (null (offered once)) False
    Spec.assertEqWith s "CR 602.5b but neither is offered a third time this turn" (fmap fst (offered (animate once))) []
    Spec.assertEqWith s "CR 602.5b a Locus with one Licid ability is offered it, then not again" (fmap (null . offered) [craftWith single, animate (craftWith single)]) [False, True]
    let licidsOn g = do
          o <- locusIn g
          a <- Projection.abilitiesOf o g
          Monad.guard (elem (ActivatedAbility.modal a) licidModals)
          pure a
        resolved = S.runPure (aimAtOffered giantId) once Stack.resolveTop
    Spec.assertEqWith s "CR 613.7e / 613.9 the attached Locus's later grant gives back the ability the Licid's resolution removed" (length (licidsOn resolved)) 2
    Spec.assertEqWith s "the resolution attached the Locus" (length (filter (\o -> ((Object.attachedTo =<< Game.lookupObject o resolved) >>= Recipient.objectOf) == Just giantId) (locusIn resolved))) 1

-- CR 113.6 / 604.2: Villainous Ogre's "As long as you control a Demon, this
-- creature has '{B}: Regenerate this creature.'" is a static ability, so it
-- grants nothing off the battlefield (AbilityZone.grantFunctionsIn). Alice
-- controls a Renegade Demon on every board, so only the Ogre's ZONE differs.
--
-- The craft pair: three real materials in alice's graveyard, and as the fourth
-- either the Ogre card (no activated ability there, so craft is unpayable, CR
-- 118.3) or another Brothers of Fire. The Locus board: the Ogre on the
-- battlefield, where it has the ability, is the fourth material; once exiled it
-- has none, so the Locus gains the other three materials' abilities and not
-- regenerate (CR 702.167c).
craftGrantZoneSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
craftGrantZoneSpec s registry = Spec.describe s "CR 113.6 an as-long-as grant off the battlefield" $ do
  let setup = do
        jewel <- S.printingOf s registry "The Enigma Jewel"
        island <- S.printingOf s registry "Island"
        demon <- S.printingOf s registry "Renegade Demon"
        let (jewelId, g0) = S.addPermanent jewel S.alice (S.landsInPlay island 9)
        pure (jewelId, snd (S.addPermanent demon S.alice g0))
      ready g =
        g
          { GameState.turn =
              (GameState.turn g)
                { TurnRegisters.priority = Just S.alice,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.phase = Phase.PostcombatMain
                }
          }
      withGraveyard names g = do
        printings <- mapM (S.printingOf s registry) names
        pure (List.foldl' (\acc p -> snd (S.addGraveyardCard p S.alice acc)) g printings)
      craftOffers jewelId g = do
        A.Activate o a <- Action.legalActions S.alice g
        Monad.guard (o == jewelId)
        Monad.guard (isCraftAbility a)
        pure a
  Spec.it s "CR 118.3 / 702.167b a Villainous Ogre card in the graveyard is no material with activated abilities" $ do
    (jewelId, g1) <- setup
    withOgre <- withGraveyard ["Brothers of Fire", "Withered Wretch", "Omen Hawker", "Villainous Ogre"] g1
    withFourth <- withGraveyard ["Brothers of Fire", "Withered Wretch", "Omen Hawker", "Brothers of Fire"] g1
    Spec.assertEqWith s "CR 113.6 / 118.3 the Ogre card has no regenerate in the graveyard, so craft is not offered" (craftOffers jewelId (ready withOgre)) []
    Spec.assertEqWith s "and a fourth real material in its place makes craft payable" (length (craftOffers jewelId (ready withFourth))) 1
  Spec.it s "CR 702.167c the Locus gains no regenerate from the exiled Villainous Ogre" $ do
    (jewelId, g1) <- setup
    ogre <- S.printingOf s registry "Villainous Ogre"
    swamp <- S.printingOf s registry "Swamp"
    mountain <- S.printingOf s registry "Mountain"
    brothers <- S.printingOf s registry "Brothers of Fire"
    stocked <- withGraveyard ["Brothers of Fire", "Withered Wretch", "Omen Hawker"] g1
    let (ogreId, withOgre) = S.addPermanent ogre S.alice stocked
        board = ready withOgre
        ogreModals = fmap ActivatedAbility.modal (Activatable.abilitiesFor ogreId board)
        brothersModals = let (o, g) = S.addPermanent brothers S.bob board in fmap ActivatedAbility.modal (Activatable.abilitiesFor o g)
        crafted = case craftOffers jewelId board of
          [ability] -> S.runPure S.identityAnswer board (Activate.activateAbility S.alice jewelId ability >> Stack.resolveTop)
          _ -> board
        paid = List.foldl' (\g p -> snd (S.addPermanent p S.alice g)) crafted [swamp, mountain, mountain, mountain]
        locusIds = filter (\o -> Set.member (CardName.MkCardName (Text.pack "Locus of Enlightenment")) (Projection.namesOf o paid)) (Game.zoneMembers Zone.Battlefield S.alice paid)
        offered modals = do
          A.Activate o a <- Action.legalActions S.alice paid
          Monad.guard (elem o locusIds)
          Monad.guard (elem (ActivatedAbility.modal a) modals)
          pure o
    Spec.assertEqWith s "CR 604.2 the Ogre on the battlefield has regenerate with alice's Demon" (length ogreModals) 1
    Spec.assertEqWith s "CR 113.6 / 702.167c the Locus is not offered the exiled Ogre's regenerate" (offered ogreModals) []
    Spec.assertEqWith s "and the craft happened: the Ogre card is in exile" (length (filter (\o -> Set.member (CardName.MkCardName (Text.pack "Villainous Ogre")) (Projection.namesOf o paid)) (Game.zoneMembers Zone.Exile S.alice paid))) 1
    Spec.assertBool s (not (null (offered brothersModals))) "and the Locus is offered the exiled Brothers of Fire's ability"

-- Saheeli's Lattice on alice's battlefield with five Mountains, which is exactly
-- {4}{R}, and the named printings on her battlefield, in her graveyard and in
-- exile, their ids answered in that order.
latticeBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> [String] -> m (ObjectId.ObjectId, GameState.GameState, [ObjectId.ObjectId])
latticeBoard s registry there graveyard exiled = do
  lattice <- S.printingOf s registry "Saheeli's Lattice"
  mountain <- S.printingOf s registry "Mountain"
  thereP <- mapM (S.printingOf s registry) there
  graveyardP <- mapM (S.printingOf s registry) graveyard
  exiledP <- mapM (S.printingOf s registry) exiled
  let (latticeId, g0) = S.addPermanent lattice S.alice (S.landsInPlay mountain 5)
      place add (sofar, g) p = let (i, g') = add p S.alice g in (sofar <> [i], g')
      (ids, g1) = List.foldl' (place S.addExiledCard) (List.foldl' (place S.addGraveyardCard) (List.foldl' (place S.addPermanent) ([], g0) thereP) graveyardP) exiledP
  pure
    ( latticeId,
      g1
        { GameState.turn =
            (GameState.turn g1)
              { TurnRegisters.priority = Just S.alice,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.phase = Phase.PostcombatMain
              }
        },
      ids
    )

isCraftAbility :: ActivatedAbility.ActivatedAbility c g -> Bool
isCraftAbility ability = case ActivatedAbility.keyword ability of
  Just (Keyword.Craft _) -> True
  _ -> False

-- The projected power of every Mastercraft Raptor on alice's battlefield: the
-- crafted permanent is a new object (CR 400.7), so it is found by its name.
mastercraftPower :: GameState.GameState -> [Maybe Integer]
mastercraftPower gs = fmap (\o -> Projection.powerOf o gs) (filter (\o -> Set.member (CardName.MkCardName (Text.pack "Mastercraft Raptor")) (Projection.namesOf o gs)) (Game.zoneMembers Zone.Battlefield S.alice gs))

craftSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
craftSpec s registry = Spec.describe s "Craft (CR 702.167)" $ do
  -- CR 118.3 and CR 602.5d, on a board differing from the pair above in the two
  -- printings alone: the same Blade, the same five Swamps, one noncreature
  -- artifact where the Piker stood and one land card where the Galleon lay.
  Spec.it s "CR 118.3 / 602.5d no material in either zone is not offered, and neither is craft at instant speed" $ do
    bauble <- S.printingOf s registry "Conjurer's Bauble"
    swamp <- S.printingOf s registry "Swamp"
    piker <- S.printingOf s registry "Goblin Piker"
    galleon <- S.printingOf s registry "Armored Galleon"
    (bladeId, _, _, barren) <- craftBoard s registry bauble swamp
    (craftable, _, _, stocked) <- craftBoard s registry piker galleon
    Spec.assertEqWith s "CR 118.3 with no creature in either zone the craft ability is not offered" (filter (isActivationOf bladeId) (Action.legalActions S.alice barren)) []
    Spec.assertBool s (any (isActivationOf craftable) (Action.legalActions S.alice stocked)) "and it IS offered on the board that differs only in those two printings"
    Spec.assertEqWith
      s
      "CR 602.5d and not in the end step"
      ( filter
          (isActivationOf craftable)
          ( Action.legalActions
              S.alice
              ( stocked
                  { GameState.turn =
                      (GameState.turn stocked)
                        { TurnRegisters.phase = Phase.Ending EndingStep.EndStep
                        }
                  }
              )
          )
      )
      []

  -- CR 702.167c: Saheeli's Lattice // Mastercraft Raptor, "Craft with one or
  -- more Dinosaurs {4}{R}", whose back face's power "is equal to the total
  -- power of the exiled cards used to craft it" (Oracle text checked against
  -- Scryfall, 2026-10-02). A Ridgetop Raptor (2) off the battlefield and a
  -- Ripjaw Raptor (4) out of the graveyard are the materials; a Temple Altisaur
  -- already in exile, linked to nothing, is what a zone sweep would add in.
  Spec.it s "CR 702.167c Mastercraft Raptor's power totals the cards exiled to craft it, and only those" $ do
    (latticeId, board, extras) <- latticeBoard s registry ["Ridgetop Raptor"] ["Ripjaw Raptor"] ["Temple Altisaur"]
    case (filter isCraftAbility (Activatable.abilitiesFor latticeId board), extras) of
      ([ability], [ridgetopId, ripjawId, _]) -> do
        let after = S.runPure (craftExilingBoth ridgetopId ripjawId) board (Activate.activateAbility S.alice latticeId ability >> Stack.resolveTop)
        Spec.assertEqWith s "CR 702.167c the Raptor's power is 2 + 4, the Altisaur's 3 left out" (mastercraftPower after) [Just 6]
      _ -> Spec.assertFailure s "expected one craft ability and three extras"

  -- CR 604.3 / 613.4a: the material's own power is defined by a CDA that works
  -- in exile. Maskwood Nexus makes the Tarmogoyf a Dinosaur, so it can be the
  -- material; once exiled it is a */1+* counting the three card types among the
  -- graveyard's Mountain, Lightning Bolt and Thrilling Discovery.
  Spec.it s "CR 604.3 Mastercraft Raptor reads the power an exiled Tarmogoyf's CDA defines" $ do
    (latticeId, board, extras) <- latticeBoard s registry ["Maskwood Nexus", "Tarmogoyf"] ["Mountain", "Lightning Bolt", "Thrilling Discovery"] []
    case (filter isCraftAbility (Activatable.abilitiesFor latticeId board), extras) of
      ([ability], [_, goyfId, _, _, _]) -> do
        let after = S.runPure (craftExiling goyfId) board (Activate.activateAbility S.alice latticeId ability >> Stack.resolveTop)
        Spec.assertEqWith s "CR 604.3 / 702.167c the Raptor's power is the exiled Goyf's 3, not a blank read as 0" (mastercraftPower after) [Just 3]
      _ -> Spec.assertFailure s "expected one craft ability and five extras"

  locusSpec s registry
  locusLicidSpec s registry
  craftGrantZoneSpec s registry

-- Leonin Shikari {1}{W} Creature -- Cat Soldier 2/2: "You may activate equip
-- abilities any time you could cast an instant." Forge Anew {2}{W} Enchantment
-- prints the same sentence behind "During your turn". CR 702.6a's equip is
-- "Activate only as a sorcery" (CR 602.5d), which each card reads as CR 602.5e.
--
-- Every run is the same script on boards differing in one thing, and the
-- Bonesplitter's {1} is payable on all of them, so a refusal is the timing's.
instantSpeedEquipSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
instantSpeedEquipSpec s registry = Spec.describe s "InstantSpeedEquip" $ do
  let splitter = S.aliasRef "splitter"
      piker = S.aliasRef "piker"
      setup :: (Stack.HasCallStack) => PlayerId.PlayerId -> Phase.Phase -> [String] -> Board.Board
      setup active step extras =
        S.board
          ( S.battlefield S.alice ([S.settled "splitter" "Bonesplitter", S.settled "piker" "Goblin Piker", S.settled "mana" "Mountain"] <> fmap S.permanent extras)
              :| [S.playerSetup S.bob]
          )
          active
          step
      onPiker = Choices.none {Choices.targets = Just [piker]}
      paying = onPiker {Choices.manaSources = Seq.singleton (Just (S.aliasRef "mana"))}
      equipAt step choices = S.turn 1 [S.on step S.alice (S.activateAction splitter choices)]
      refused :: (Stack.HasCallStack) => Seq.Seq Timed.Timed -> Staged.Staged -> m ()
      refused script board = case Scenario.rehearse script board S.priorityGame of
        Left (ScenarioFailure.MkActionNotOffered _ (Move.Activate {}) _) -> pure ()
        Left failure -> Spec.assertFailure s (S.renderFailure failure)
        Right _ -> Spec.assertFailure s "the equip was offered anyway"
  Spec.it s "CR 602.5d without it the same equip is not offered" $ do
    bare <- S.buildBoardOrFail s registry (setup S.bob S.precombatMain [])
    refused (equipAt S.precombatMain paying) bare
  Spec.it s "CR 602.5d without Forge Anew it is not offered there" $ do
    bare <- S.buildBoardOrFail s registry (setup S.alice S.beginningOfCombat [])
    refused (equipAt S.beginningOfCombat paying) bare
  Spec.it s "CR 602.5d Forge Anew opens no window on bob's turn" $ do
    board <- S.buildBoardOrFail s registry (setup S.bob S.precombatMain ["Forge Anew"])
    refused (equipAt S.precombatMain paying) board
