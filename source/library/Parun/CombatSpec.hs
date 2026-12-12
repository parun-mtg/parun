{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Combat up to the end of the declare blockers step: what may
-- be declared as an attacker or a blocker, and what the evasion keywords
-- (flying, reach, defender, landwalk, menace, fear) and the requirement and
-- restriction effects do to those declarations. The rest of the step order --
-- damage assignment, removal from combat, and the continuous effects that reach
-- combat -- is Parun.CombatEffectSpec, which describes under the same name.
-- Also Parun.Engine.BlockRequirement, whose only consumer is Parun.Engine.Combat's CR 509.1c
-- check, Parun.Engine.AttackRequirement, whose only consumer is its CR 508.1d
-- check, Parun.Engine.CombatRestriction, whose only consumer is that module's CR
-- 508.1c and CR 509.1b checks, and Parun.Engine.BlockPermission, whose only
-- consumer is its CR 509.1a arity.
module Parun.CombatSpec where

import qualified Control.Monad.Trans.State.Strict as State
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
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Existence as Existence
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

declaredAttackers :: GameState.GameState -> [ObjectId.ObjectId]
declaredAttackers gs = Map.keys (Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs)))

declareSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
declareSpec s registry = Spec.describe s "Declare" $ do
  Spec.it s "an illegal attacker in the answer is dropped" $ do
    -- The interpreter names bob's creature. It is not alice's to attack with.
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = S.combatBoard piker 1 1
        liar :: Prompt.Prompt r -> r
        liar p = case p of
          Prompt.DeclareAttackers {} -> theirs
          _ -> S.aggressiveAnswer p
        after = snd (Engine.runGamePure liar gs (Combat.declareAttackers S.manaPerformer S.alice))
    Spec.assertEqWith s "nothing attacks" (declaredAttackers after) []

defenderSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
defenderSpec s registry = Spec.describe s "Defender" $ do
  Spec.it s "CR 702.3b a creature with defender can't attack" $ do
    ogreSentry <- S.printingOf s registry "Ogre Sentry"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [ogreSentry] [piker]
    case mine of
      [] -> Spec.assertFailure s "fixture should have one creature"
      oid : _ -> Spec.assertBool s (not (Combat.canAttack S.alice oid gs)) "can't attack"
  Spec.it s "CR 702.3b a creature with defender is not offered as a legal attacker" $ do
    ogreSentry <- S.printingOf s registry "Ogre Sentry"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = S.combatBoardOf [ogreSentry] [piker]
    Spec.assertEqWith s "none" (Combat.legalAttackers S.alice gs) []
  Spec.it s "CR 702.3b defender does not stop it blocking" $ do
    -- 702.3b says "can't attack" and nothing else. A defender that could not
    -- block would be a Wall in the pre-2004 sense, and that is not the rule.
    piker <- S.printingOf s registry "Goblin Piker"
    ogreSentry <- S.printingOf s registry "Ogre Sentry"
    let (gs, _, theirs) = S.combatBoardOf [piker] [ogreSentry]
    case theirs of
      [] -> Spec.assertFailure s "fixture should have one blocker"
      oid : _ -> Spec.assertBool s (Combat.canBlock S.bob oid gs) "may block"
  Spec.it s "a creature without defender is still offered" $ do
    -- The control. If defender were implemented as "nothing may attack", the
    -- test above would pass and this one would fail.
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [piker] [piker]
    Spec.assertEqWith s "one" (Combat.legalAttackers S.alice gs) mine
  Spec.it s "CR 702.3b a defender is skipped but its neighbor still attacks" $ do
    ogreSentry <- S.printingOf s registry "Ogre Sentry"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [ogreSentry, piker] [piker]
    case mine of
      [_, p] -> Spec.assertEqWith s "only the piker" (Combat.legalAttackers S.alice gs) [p]
      _ -> Spec.assertFailure s "fixture should have two creatures"

-- Answers Prompt.ChooseDefender with a named player and records that it was
-- asked; everything else delegates, so the wildcard keeps this out of the
-- -Werror exhaustiveness net.
choosesDefender :: PlayerId.PlayerId -> Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
choosesDefender who p = case p of
  Prompt.ChooseDefender _ asker _ -> do
    State.modify' (\seen -> seen <> [asker])
    pure who
  _ -> pure (S.identityAnswer p)

-- CR 802: the attack multiple players option, which every game parun starts uses
-- (Parun.Types.GameSettings.attackOption). THREE SEATS throughout, since
-- at two the option and CR 506.2's base rule coincide exactly and nothing here
-- can differ.
--
-- One board carries the whole rule, because CR 802's five clauses are five
-- questions about one combat: who defends (802.2), whom each creature attacks
-- (802.3), who is asked to block and about what (802.4, 802.4a/b), and in what
-- order damage is announced (802.5).
--
-- carol's Palace Guard is created BEFORE bob's, so her id is the LOWER one. That
-- is the discriminator for the two ordering assertions: the implementations this
-- replaces walked Combat.blockers in ascending ObjectId order, which on this
-- board answers carol first, where CR 802.4 and CR 802.5 both answer bob.
--
-- Palace Guard (1/4, "can block any number of creatures") and not a plain
-- blocker, for the damage assertion alone: CR 510.1d asks nothing of a creature
-- blocking ONE attacker, so a one-block board raises no AssignCombatDamage prompt
-- to put in an order. Two attackers apiece is what makes each guard's division a
-- real choice.
attackMultiplePlayersSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
attackMultiplePlayersSpec s registry = Spec.describe s "AttackMultiplePlayers" $ do
  Spec.it s "CR 802.2/802.3/802.4/802.5 alice attacks both opponents, each blocks in turn order, and damage is announced in turn order" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    guard <- S.printingOf s registry "Palace Guard"
    let (board, mine, _, hers) = S.threePlayerCombat [piker, piker, piker, piker] [] [guard]
        (bobsGuard, staged) = S.addPermanent guard S.bob board
    case (mine, hers) of
      ([atBob1, atBob2, atCarol1, atCarol2], [carolsGuard]) -> do
        let -- CR 508.1b / CR 802.3: each creature announces whom it attacks, by
            -- id rather than by prompt order, so the declaration is pinned even
            -- if the engine asks in a different sequence.
            aimed oid = if List.elem oid [atBob1, atBob2] then S.bob else S.carol
            declaring :: Prompt.Prompt r -> r
            declaring p = case p of
              Prompt.ChooseAttackTarget _ _ oid options ->
                Maybe.fromMaybe (NonEmpty.head options) (List.find (== AttackTarget.OfPlayer (aimed oid)) (NonEmpty.toList options))
              _ -> S.aggressiveAnswer p
            settled = S.runPure S.identityAnswer staged (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat))
            declared = S.runPure declaring settled (Combat.declareAttackers S.manaPerformer S.alice)
        -- CR 802.2: nobody was chosen and BOTH opponents defend, in APNAP order.
        Spec.assertEqWith s "CR 802.2 both opponents are defending players" (Combat.Type.defenders (TurnRegisters.combat (GameState.turn declared))) [S.bob, S.carol]
        -- CR 802.3: one declaration, two victims.
        Spec.assertEqWith
          s
          "CR 802.3 two creatures attack bob and two attack carol"
          (Map.elems (Combat.Type.attackers (TurnRegisters.combat (GameState.turn declared))))
          [AttackTarget.OfPlayer S.bob, AttackTarget.OfPlayer S.bob, AttackTarget.OfPlayer S.carol, AttackTarget.OfPlayer S.carol]
        -- CR 802.4 / 802.4a: each defending player is asked, in APNAP order, and
        -- offered only the creatures attacking them. Recorded as (who was asked,
        -- what they were offered) so the two clauses cannot be confused.
        let blocking :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, [ObjectId.ObjectId])] r
            blocking p = case p of
              Prompt.DeclareBlockers _ pid candidates attackers -> do
                State.modify' (<> [(pid, attackers)])
                pure (Map.fromList (fmap (\(b, _) -> (b, Set.fromList attackers)) candidates))
              _ -> pure (S.identityAnswer p)
            (blocked, asked) =
              State.runState
                (fmap snd (Engine.runGame blocking declared (Combat.declareBlockers S.manaPerformer)))
                []
        Spec.assertEqWith
          s
          "CR 802.4 bob declares before carol, whose Guard has the lower id"
          asked
          [(S.bob, [atBob1, atBob2]), (S.carol, [atCarol1, atCarol2])]
        -- CR 802.4a / 802.4b as a LEGALITY question rather than an offer, since
        -- an interpreter can propose a block that was never offered. The pair
        -- differs in one thing -- which attacker carol's Guard is declared
        -- against -- so the negative cannot pass for want of a legal blocker.
        Spec.assertBool
          s
          (not (Combat.legalBlockDeclaration S.carol (Map.singleton carolsGuard (Set.singleton atBob1)) declared))
          "CR 802.4a carol may not block a creature attacking bob"
        Spec.assertBool
          s
          (Combat.legalBlockDeclaration S.carol (Map.singleton carolsGuard (Set.fromList [atCarol1, atCarol2])) declared)
          "CR 802.4b and the same Guard may block both creatures attacking her"
        -- CR 802.5 / CR 703.4k: each player in APNAP order announces how their
        -- creatures assign. alice's four attackers are each blocked by one
        -- creature and so are forced (CR 510.1c), leaving the two Guards as the
        -- only creatures with a division to announce.
        let assigning :: Prompt.Prompt r -> State.State [ObjectId.ObjectId] r
            assigning p = case p of
              Prompt.AssignCombatDamage _ _ source thresholds _ _ power -> do
                State.modify' (<> [source])
                pure
                  ( case Map.keys thresholds of
                      recipient : _ -> Map.singleton recipient power
                      [] -> Map.empty
                  )
              _ -> pure (S.identityAnswer p)
            announced =
              State.execState
                (Engine.runGame assigning blocked (Damage.gatherCombatDamage (const True)))
                []
        Spec.assertEqWith
          s
          "CR 802.5 bob's Guard announces before carol's, whose id is lower"
          announced
          [bobsGuard, carolsGuard]
      _ -> Spec.assertFailure s "fixture should give alice four Pikers and carol one Palace Guard"
  Spec.it s "CR 802.4b a requirement on a creature attacking bob does not reach carol's blocker" $ do
    -- CR 802.4b's other half: not which blocks are ALLOWED, but which
    -- requirements CR 509.1c makes carol maximize. Lure ("All creatures able to
    -- block enchanted creature do so") on a creature attacking BOB is the
    -- producer -- carol's Guard is not able to block it at all, so no instance
    -- is minted for her, and her own declaration stays legal.
    --
    -- Its own case rather than another assertion on the board above, because
    -- the Lure changes what BOB may legally declare and that board asserts the
    -- offer he was given.
    piker <- S.printingOf s registry "Goblin Piker"
    guard <- S.printingOf s registry "Palace Guard"
    lure <- S.printingOf s registry "Lure"
    let (board, mine, _, hers) = S.threePlayerCombat [piker, piker, piker, piker] [] [guard]
        (bobsGuard, staged) = S.addPermanent guard S.bob board
    case (mine, hers) of
      ([atBob1, atBob2, atCarol1, atCarol2], [carolsGuard]) -> do
        let aimed oid = if List.elem oid [atBob1, atBob2] then S.bob else S.carol
            declaring :: Prompt.Prompt r -> r
            declaring p = case p of
              Prompt.ChooseAttackTarget _ _ oid options ->
                Maybe.fromMaybe (NonEmpty.head options) (List.find (== AttackTarget.OfPlayer (aimed oid)) (NonEmpty.toList options))
              _ -> S.aggressiveAnswer p
            settled = S.runPure S.identityAnswer staged (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat))
            declared = S.runPure declaring settled (Combat.declareAttackers S.manaPerformer S.alice)
            (aura, withAura) = S.addPermanent lure S.alice declared
            lured = S.attach aura atBob1 withAura
        -- THE GAMEPLAY ASSERTION, and first so nothing ahead of it can absorb a
        -- mutation: the Lured creature is attacking bob, so CR 802.4b has carol
        -- judge her blocks as though it were not there.
        Spec.assertBool
          s
          (Combat.legalBlockDeclaration S.carol (Map.singleton carolsGuard (Set.fromList [atCarol1, atCarol2])) lured)
          "CR 802.4b carol's own blocks are legal though a Lured creature goes unblocked"
        -- The control, and the anti-vacuity check: the same Lure DOES bind bob,
        -- whose Guard is able to block it, so a board where the Lure never took
        -- effect fails here rather than passing the assertion above for free.
        Spec.assertBool
          s
          (not (Combat.legalBlockDeclaration S.bob (Map.singleton bobsGuard (Set.singleton atBob2)) lured))
          "CR 509.1c bob, who can block it, may not leave the Lured creature unblocked"
      _ -> Spec.assertFailure s "fixture should give alice four Pikers and carol one Palace Guard"

-- CR 506.2/506.2a/507.1/703.4h: WHO is being attacked. Distinct from
-- defenderSpec, which is the Defender KEYWORD (CR 702.3b).
defendingPlayerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
defendingPlayerSpec s registry = Spec.describe s "DefendingPlayer" $ do
  Spec.it s "CR 507.1 with no opponents left the action does not happen at all" $ do
    -- Not reachable in a running game (CR 104.2a ends it), but the branch has
    -- to be total and NonEmpty is why. Discriminating against an
    -- implementation that built the prompt from an empty list.
    let alone = S.departs Departure.Type.Conceded S.carol (S.departs Departure.Type.Conceded S.bob S.threePlayerGame)
        (after, asked) =
          State.runState
            (fmap snd (Engine.runGame (choosesDefender S.bob) alone (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat))))
            []
    Spec.assertEqWith s "nobody defends" (Combat.Type.defenders (TurnRegisters.combat (GameState.turn after))) []
    Spec.assertEqWith s "nobody was asked" asked []
  Spec.it s "CR 800.4h designateDefenders called directly reassigns the same way" $ do
    -- CR 800.4h reached WITHOUT Engine.runTurnBasedActions, so that only
    -- designateDefenders's own Game.ruleChooser call can be responsible. The
    -- turn-based road is data/scenarios/departed-active-player-choice-passes-on.json.
    let gone = S.departs Departure.Type.Conceded S.alice (S.oneDefendingPlayer S.threePlayerGame)
        (after, asked) =
          State.runState
            (fmap snd (Engine.runGame (choosesDefender S.carol) gone Combat.designateDefenders))
            []
    Spec.assertEqWith s "bob, the next player in turn order, is who was asked" asked [S.bob]
    Spec.assertEqWith s "and carol, his answer, is the defending player" (Combat.Type.defenders (TurnRegisters.combat (GameState.turn after))) [S.carol]
  Spec.it s "CR 507.1 an answer that is not one of the candidates falls back to the first" $ do
    -- A broken interpreter, not a game state: it names the ACTIVE player.
    -- Discriminating against `defender = Just answer` unchecked, which would
    -- let alice attack herself and, once Task 4 lands, deal combat damage to
    -- the attacking player.
    let (after, _) =
          State.runState
            (fmap snd (Engine.runGame (choosesDefender S.alice) (S.oneDefendingPlayer S.threePlayerGame) (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat))))
            []
    Spec.assertEqWith s "the first candidate, never the active player" (Combat.Type.defenders (TurnRegisters.combat (GameState.turn after))) [S.bob]
  Spec.it s "CR 506.2a the candidates are every other player still in the game" $
    -- Three seats, because two cannot tell "the chosen opponent" from "the
    -- only opponent". Discriminating: an implementation that forgot to drop
    -- the active player would answer [alice, bob, carol].
    Spec.assertEqWith s "bob and carol" (Combat.attackableOpponents S.threePlayerGame) [S.bob, S.carol]
  Spec.it s "CR 101.4 the candidates come back in APNAP order, not seating or player-id order" $ do
    -- Seated carol-alice-bob with alice attacking, so all three readings
    -- disagree: APNAP gives [bob, carol], the raw seating roster gives
    -- [carol, bob], and the players map gives [bob, carol] by id rather than
    -- by seat. Every other fixture in the suite is seated ascending, so this
    -- is the only place they come apart.
    --
    -- APNAP and not the roster, because designateDefenders hands this list
    -- straight to Combat.defenders under CR 802.2 and CR 802.4 and CR 802.5
    -- both read it in that order. Discriminating: the roster reading answers
    -- carol first, and the players-map reading answers bob first for the wrong
    -- reason -- which the case below separates by leaving carol out.
    let rotated =
          Game.overTurn
            ( \registers ->
                registers
                  { TurnRegisters.activePlayer = S.alice
                  }
            )
            (Setup.emptyGame (S.carol :| [S.alice, S.bob]))

    Spec.assertEqWith s "bob, the seat after alice, comes first" (Combat.attackableOpponents rotated) [S.bob, S.carol]
    let rotatedFour =
          Game.overTurn
            ( \registers ->
                registers
                  { TurnRegisters.activePlayer = S.alice
                  }
            )
            (Setup.emptyGame (S.carol :| [S.dave, S.alice, S.bob]))

    Spec.assertEqWith s "and the wrap-around follows the seating, not the ids" (Combat.attackableOpponents rotatedFour) [S.bob, S.carol, S.dave]
  Spec.it s "CR 506.2 the designation does not outlive the combat phase" $ do
    -- CR 506.2's sentences are all scoped "During the combat phase", and
    -- CR 703.4h makes the choice per beginning-of-combat step, so a second
    -- combat phase in one turn chooses again. Discriminating: a clearCombat
    -- that reset only attackers and blockers would leave Just carol here, and
    -- the next combat phase would inherit a stale defender.
    let busy =
          S.threePlayerGame
            { GameState.turn =
                (GameState.turn S.threePlayerGame)
                  { TurnRegisters.combat = ((TurnRegisters.combat . GameState.turn) S.threePlayerGame) {Combat.Type.defenders = [S.carol]}
                  }
            }
    Spec.assertEqWith s "cleared at end of combat" (Combat.Type.defenders (TurnRegisters.combat (GameState.turn (Combat.clearCombat busy)))) []
  Spec.it s "CR 508.1 with no defending player chosen, nothing attacks" $ do
    -- Discriminating against a declareAttackers that fell back to computing a
    -- defender when the field is Nothing -- which is the head-of-list
    -- behaviour wearing a different hat. The answerer is maximal (it attacks
    -- with everything offered), so an empty attacker map can only come from
    -- the prompt never being issued.
    piker <- S.printingOf s registry "Goblin Piker"
    let (board, mine, _, _) = S.threePlayerCombat [piker] [piker] [piker]
        ready =
          board
            { GameState.turn =
                (GameState.turn board)
                  { TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers
                  }
            }
        after = S.runPure S.aggressiveAnswer ready (Combat.declareAttackers S.manaPerformer S.alice)
    Spec.assertEqWith s "alice really had a legal attacker" (fmap (\oid -> Combat.canAttack S.alice oid ready) mine) [True]
    Spec.assertEqWith s "nobody attacked" (Combat.Type.attackers (TurnRegisters.combat (GameState.turn after))) Map.empty
    Spec.assertEqWith s "and nothing was tapped" (S.tappedCount S.alice after) 0

controlChangeSicknessSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
controlChangeSicknessSpec s registry = Spec.describe s "ControlChangeSickness" $ do
  -- CR 302.6 asks for control held CONTINUOUSLY. bob's Control Magic takes
  -- alice's settled Piker; alice later removes the Aura and gets the Piker
  -- back (CR 604.2). Control is hers again and was hers when her turn began,
  -- but not for the whole span between, so she still may not attack with it.
  --
  -- Reachable with the pool as it stands: Control Magic is a sorcery-speed
  -- Aura, so bob can only cast it on his own turn, and alice can only answer
  -- it on hers -- after her untap step has already passed.
  Spec.it s "CR 302.6 control that leaves and returns is not continuous" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    controlMagic <- S.printingOf s registry "Control Magic"
    let base = Setup.emptyGame S.bothPlayers
        (creature, withCreature) = S.addPermanent piker S.alice base
        settled = S.runPure S.identityAnswer withCreature (Engine.settleAll S.alice)
        (aura, withAura) = S.addPermanent controlMagic S.bob settled
        -- The steal is observed the next time the board settles -- the CR
        -- 117.5 sweep, which runs wherever the board can change.
        stolen = S.runPure S.identityAnswer (S.attach aura creature withAura) Engine.settleForPriority
        returned = S.runPure S.identityAnswer stolen (Event.changeZone Settle.none aura Zone.Graveyard)
    Spec.assertEqWith s "bob held it" (Projection.controllerOf creature stolen) (Just S.bob)
    Spec.assertEqWith s "alice has it back" (Projection.controllerOf creature returned) (Just S.alice)
    Spec.assertBool s (not (Combat.canAttack S.alice creature returned)) "but not continuously, so it cannot attack"

-- Declare attackers with everything, then hand back the state and the ids.
attacking :: [Printing.Printing] -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
attacking mine theirs =
  let (gs, ours, yours) = S.combatBoardOf mine theirs
      after = snd (Engine.runGamePure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice))
   in (after, ours, yours)

-- Any printings at all onto `who`'s battlefield, on a board that already exists.
-- S.addPermanent is any-printing rather than creature-only.
withPermanents :: PlayerId.PlayerId -> [Printing.Printing] -> GameState.GameState -> GameState.GameState
withPermanents who ps gs = List.foldl' (\g p -> snd (S.addPermanent p who g)) gs ps

-- Prison Barricade {1}{W} Creature -- Wall 1/3, whole text: "Defender / Kicker
-- {1}{W} / If this creature was kicked, it enters with a +1/+1 counter on it and
-- with 'This creature can attack as though it didn't have defender.'" (Oracle
-- checked on Scryfall). Cast off four Plains with `kicks` as the kicker answer,
-- then settled (CR 302.6, a fixture precondition both boards share) and run
-- through a combat aimed at bob. Returns the board after combat and the Wall.
barricadeCombat :: (Stack.HasCallStack) => Printing.Printing -> Printing.Printing -> Natural.Natural -> (GameState.GameState, Maybe ObjectId.ObjectId)
barricadeCombat plains barricade kicks =
  let (board, cardId) = S.handOne barricade (S.landsInPlay plains 4)
      cast :: GameState.GameState
      cast = S.runPure (kickWith kicks) board (S.cast S.alice cardId >> Stack.resolveTop >> Engine.settleForPriority)
      wall = List.find (\o -> Projection.hasName (CardName.MkCardName (Text.pack "Prison Barricade")) o cast) (Set.toList (GameState.battlefield cast))
      settle o = o {Object.sickness = Sickness.Settled S.alice}
      ready =
        cast
          { GameState.objects = maybe id (Map.adjust settle) wall (GameState.objects cast),
            GameState.turn =
              (GameState.turn cast)
                { TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
                  TurnRegisters.combat = Combat.emptyCombat {Combat.Type.defenders = [S.bob]},
                  TurnRegisters.remaining = S.phasesAfter (Phase.Combat CombatStep.DeclareAttackers)
                }
          }
   in (S.runCombat (S.attackTo S.bob) ready, wall)

-- CR 702.33a's answer, and S.identityAnswer's to everything else.
kickWith :: Natural.Natural -> Prompt.Prompt r -> r
kickWith kicks p = case p of
  Prompt.ChooseKicker {} -> KickerDecision.Pays kicks
  _ -> S.identityAnswer p

evasionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
evasionSpec s registry = Spec.describe s "Evasion" $ do
  -- The same Aura's other half, so the card is proved whole rather than in the
  -- clause this unit needed: CR 702.3b's defender stops the host attacking. On
  -- ALICE's creatures, since CR 508.1a asks the active player, and again as a
  -- pair on one board.
  Spec.it s "CR 702.3b Sky Tether's other half gives the host defender" $ do
    birdMaiden <- S.printingOf s registry "Bird Maiden"
    skyTether <- S.printingOf s registry "Sky Tether"
    let (gs, mine, _) = S.combatBoardOf [birdMaiden, birdMaiden] []
    case mine of
      [tethered, other] -> do
        let (aura, withAura) = S.addPermanent skyTether S.alice gs
            board = S.attach aura tethered withAura
        Spec.assertBool s (not (Combat.canAttack S.alice tethered board)) "the tethered creature cannot attack"
        Spec.assertBool s (Combat.canAttack S.alice other board) "the one beside it can"
        Spec.assertBool s (Projection.hasKeyword Keyword.Defender tethered board) "defender is what stops it"
      _ -> Spec.assertFailure s "fixture should have two creatures"
  -- CR 702.3b lifted: the pair of boards differs only in the kicker answer, so
  -- the kicked entry's quoted ability is what lets the Wall attack. Declared
  -- through the turn-based action, not asked of Combat.canAttack.
  Spec.it s "CR 702.3b a kicked Prison Barricade attacks as though it didn't have defender" $ do
    plains <- S.printingOf s registry "Plains"
    barricade <- S.printingOf s registry "Prison Barricade"
    case (barricadeCombat plains barricade 1, barricadeCombat plains barricade 0) of
      ((kicked, Just wall), (unkicked, Just _)) -> do
        Spec.assertEqWith s "CR 702.3b kicked, the Wall is declared as an attacker" (S.attackerDeclarationsOf kicked) [wall]
        Spec.assertBool s (Projection.hasKeyword Keyword.Defender wall kicked) "and it still has defender"
        Spec.assertEqWith s "CR 702.3b unkicked, defender keeps it home" (S.attackerDeclarationsOf unkicked) []
      _ -> Spec.assertFailure s "the Barricade should be on the battlefield after each cast"
  -- CR 509.1b's "unless" gate read against CR 205.3m: Graxiplon "can't be blocked
  -- unless defending player controls three or more creatures that share a
  -- creature type". Every board declares the same Hill Giant of bob's blocking;
  -- they differ only in bob's third creature, and the last in alice's.
  Spec.it s "CR 205.3m Graxiplon can be blocked only when bob controls three creatures sharing a creature type" $ do
    graxiplon <- S.printingOf s registry "Graxiplon"
    giant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    changeling <- S.printingOf s registry "Woodland Changeling"
    let blockable mine third = case attacking (graxiplon : mine) [giant, giant, third] of
          (gs, a : _, b : _) -> Just (Combat.legalBlockDeclaration S.bob (Map.singleton b (Set.singleton a)) gs)
          _ -> Nothing
    Spec.assertEqWith s "three Giants: the block is legal" (blockable [] giant) (Just True)
    Spec.assertEqWith s "two Giants and a Goblin share no type three ways: illegal" (blockable [] piker) (Just False)
    Spec.assertEqWith s "CR 702.73a two Giants and a changeling: legal" (blockable [] changeling) (Just True)
    Spec.assertEqWith s "alice's Goblin is not the defending player's: still illegal" (blockable [piker] piker) (Just False)
    -- Forest is a land type, not a creature type: a Dryad Arbor beside two
    -- Forests made creatures (layer 4, a stored continuous effect) holds Forest
    -- three ways and a creature type only once.
    arbor <- S.printingOf s registry "Dryad Arbor"
    forest <- S.printingOf s registry "Forest"
    let animate oid gs =
          let (ts, gs1) = Game.freshTimestamp gs
              eff = ContinuousEffect.MkContinuousEffect oid ts Expiry.AtCleanup (Modification.CardType ChangeMode.InAddition CardType.Creature) (Affected.TheseObjects (Set.singleton oid))
           in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs1)}}
    case attacking [graxiplon] [arbor, forest, forest] of
      (gs, a : _, [b, f1, f2]) ->
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton b (Set.singleton a)) (animate f2 (animate f1 gs)))) "CR 205.3m three creatures sharing only Forest: illegal"
      _ -> Spec.assertFailure s "fixture should give bob a Dryad Arbor and two Forests"
  Spec.it s "CR 702.118b a skulker may block an attacker of any power" $ do
    -- THE ASYMMETRY, 702.9b's for skulk: 702.118b restricts being BLOCKED and
    -- says nothing about blocking. The SMALLER attacker is the falsifier -- an
    -- implementation that reads skulk off the blocker bars the 2/1 skulker from
    -- the 1/1 Elves, and a blocker-read cannot be told from an attacker-read on
    -- the 3/3 Giant, where 2 <= 3 either way.
    hillGiant <- S.printingOf s registry "Hill Giant"
    elves <- S.printingOf s registry "Llanowar Elves"
    homunculus <- S.printingOf s registry "Furtive Homunculus"
    let blocks attacker =
          let (gs, mine, theirs) = attacking [attacker] [homunculus]
           in case (mine, theirs) of
                (a : _, b : _) -> Just (Combat.legalBlockDeclaration S.bob (Map.singleton b (Set.singleton a)) gs)
                _ -> Nothing
    Spec.assertEqWith
      s
      "the skulker blocks a 3/3 and a 1/1 alike"
      (blocks hillGiant, blocks elves)
      (Just True, Just True)

-- CR 612.1's word swap, cast for real: alice pays {U} out of her own Island and
-- resolves a Magical Hack aimed at `target`, replacing `from` with `to`.
--
-- Her OWN Island, deliberately. CR 702.14c reads the DEFENDING player's lands,
-- so mana on alice's side of the board cannot satisfy the landwalk this Hack is
-- about to rewrite, and every land bob controls in these cases is there to be
-- read rather than tapped.
castHackAt :: (Stack.HasCallStack) => ObjectId.ObjectId -> ObjectId.ObjectId -> Subtype.Subtype -> Subtype.Subtype -> GameState.GameState -> GameState.GameState
castHackAt hackId target from to gs =
  let answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToObject target))) sets
        Prompt.ChooseWordSwap {} -> (TextWord.SubtypeWord from, TextWord.SubtypeWord to)
        _ -> S.identityAnswer p
   in S.runPure
        answer
        ( gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        )
        (do S.cast S.alice hackId; Stack.resolveTop)

-- The board both landwalk text-change groups attack from: alice attacks with
-- everything she has, bob defends with a Goblin Piker and one land of
-- `landName`, and alice holds a Magical Hack plus the Island that pays for it.
-- With `hacked`, she casts it at `hackTarget` (chosen from her permanents by the
-- caller) before attackers are declared.
--
-- Returns the post-declaration state, the attacker of interest and the blocker.
hackedLandwalkBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  [Printing.Printing] ->
  ([ObjectId.ObjectId] -> Maybe ObjectId.ObjectId) ->
  Bool ->
  Subtype.Subtype ->
  Subtype.Subtype ->
  Printing.Printing ->
  m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId)
hackedLandwalkBoard s registry mine hackTarget hacked from to defendersLand = do
  piker <- S.printingOf s registry "Goblin Piker"
  island <- S.printingOf s registry "Island"
  magicalHack <- S.printingOf s registry "Magical Hack"
  let (gs0, ours, theirs) = S.combatBoardOf mine [piker]
      (_, gs1) = S.addPermanent island S.alice gs0
      (_, gs2) = S.addPermanent defendersLand S.bob gs1
      (hackId, gs3) = S.addHandCard magicalHack S.alice gs2
      board = case (hacked, hackTarget ours) of
        (True, Just t) -> castHackAt hackId t from to gs3
        _ -> gs3
      attacked = snd (Engine.runGamePure S.aggressiveAnswer board (Combat.declareAttackers S.manaPerformer S.alice))
  case (ours, theirs) of
    (a : _, b : _) -> pure (attacked, a, b)
    _ -> Spec.assertFailure s "fixture should have an attacker and a blocker"

-- CR 612.1 reaching a keyword's own land type, end to end through the real
-- engine, in both of the two ways a creature can have one.
--
-- CR 702.14a: landwalk "appears within an object's rules
-- text as '[type]walk'". CR 612.1: a text change reaches
-- "any words or symbols printed on that object". So the land type in swampwalk
-- is a word a Magical Hack swaps -- which is the example Magical Hack's own
-- reminder text gives, "you may change 'swampwalk' to 'plainswalk'".
--
-- Each half is a 2x2: hacked or not, crossed with the OLD land and the NEW one
-- on bob's side. The diagonal is what discriminates -- "the Merfolk was blocked"
-- is equally true of a landwalk that never applied for some unrelated reason, so
-- the unhacked pair is asserted alongside as the paired control.
textChangedLandwalkSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
textChangedLandwalkSpec s registry = Spec.describe s "TextChangedLandwalk" $ do
  -- The GRANTED half. Lord of Atlantis {U}{U} Creature -- Merfolk 2/2, "Other
  -- Merfolk get +1/+1 and have islandwalk." (checked against Scryfall,
  -- 2026-08-05) and Tidal Warrior, the pool's other Merfolk, are the whole
  -- board.
  --
  -- Which creature the Hack NAMES is the whole of CR 612.3: "any abilities that
  -- are granted to an object can't be modified by text-changing effects that
  -- affect that object". Naming the Lord rewrites the grant; naming the Warrior
  -- that RECEIVED islandwalk must not, and the case below asserts exactly that.
  --
  -- Two mechanisms give it, and the first is the one that scopes the rewrite:
  -- gatherStatic is called with the SOURCE's own changes, so a Hack on the
  -- Warrior never reaches the Lord's GainKeyword at all. The layer order (the
  -- swap at 3, the grant at 6) is the second and weaker one.
  let -- combatBoardOf returns the ids in printing order, so the Lord is the
      -- second.
      theLord = Maybe.listToMaybe . drop 1
      lordBoardAt hackTarget hacked land = do
        lord <- S.printingOf s registry "Lord of Atlantis"
        tidalWarrior <- S.printingOf s registry "Tidal Warrior"
        landP <- S.printingOf s registry land
        hackedLandwalkBoard s registry [tidalWarrior, lord] hackTarget hacked Subtype.Island Subtype.Swamp landP
      lordBoard = lordBoardAt theLord
  Spec.it s "CR 702.14c an unhacked Lord of Atlantis grants ISLANDwalk" $ do
    -- The premise, and the control the two hacked cases are read against: with
    -- the Lord's text as printed, bob's Island stops the block and his Swamp
    -- does not.
    (onIsland, warrior, blocker) <- lordBoard False "Island"
    Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton blocker (Set.singleton warrior)) onIsland)) "an Island stops the block"
    -- The Lord's OTHER modification, which the swap must leave alone: a Tidal
    -- Warrior is a printed 1/1, so a 2/2 is the +1/+1 half still applying.
    Spec.assertEqWith s "and the Warrior is a 2/2" (Projection.powerOf warrior onIsland) (Just 2)
    (onSwamp, warrior2, blocker2) <- lordBoard False "Swamp"
    Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton blocker2 (Set.singleton warrior2)) onSwamp) "a Swamp does not"
  -- The PRINTED half, one carrier over: Bog Wraith ("Creature -- Wraith 3/3,
  -- Swampwalk" and nothing else) has the keyword on its own type line rather
  -- than from a grant, so the swap has to reach the projection's keyword map at
  -- CR 613.1c layer 3 instead of a static ability's modification. Same rule,
  -- different site -- and the pair below is what tells the two apart.
  let wraithBoard hacked land = do
        bogWraith <- S.printingOf s registry "Bog Wraith"
        landP <- S.printingOf s registry land
        hackedLandwalkBoard s registry [bogWraith] Maybe.listToMaybe hacked Subtype.Swamp Subtype.Island landP
  Spec.it s "CR 702.14c an unhacked Bog Wraith walks on SWAMPS" $ do
    (onSwamp, wraith, blocker) <- wraithBoard False "Swamp"
    Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton blocker (Set.singleton wraith)) onSwamp)) "a Swamp stops the block"
    (onIsland, wraith2, blocker2) <- wraithBoard False "Island"
    Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton blocker2 (Set.singleton wraith2)) onIsland) "an Island does not"

-- CR 702.111: grant menace to `oid` with a stored continuous effect. Used only
-- by the CR 509.1b "after a legal block has been declared" case below, which
-- needs menace to ARRIVE mid-combat; every other case here reads Boggart
-- Brute's printed keyword.
withMenace :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withMenace oid gs =
  let (ts, gs1) = Game.freshTimestamp gs
      eff =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = oid,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = Expiry.AtCleanup,
            ContinuousEffect.modification = Modification.GainKeyword Keyword.Menace,
            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
          }
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs1)}}

-- CR 509.1a: the defending player chooses ONE creature for each blocker to
-- block, and an effect can raise that number. Foriysian Brigade {3}{W} 2/4,
-- "This creature can block an additional creature each combat", is the pool's
-- plainest printing -- it says nothing else at all, so these cases read the
-- arity and nothing beside it. High Ground {W} says the same sentence about a
-- whole team.
--
-- Every case here blocks with BOB's creatures, CR 509.1 giving the declaration
-- to the defending player.
blockPermissionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
blockPermissionSpec s registry = Spec.describe s "BlockPermission" $ do
  Spec.it s "CR 509.1h / 509.3e a real declare blockers step puts the Guard on all three attackers" $ do
    -- Not a claim about legalBlockDeclaration alone: the step runs, and CR
    -- 509.3e's count on the one BlocksDeclared event is three.
    palaceGuard <- S.printingOf s registry "Palace Guard"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = attacking [piker, piker, piker] [palaceGuard]
    case (mine, theirs) of
      ([first, second, third], [guard]) -> do
        let after = S.runPure (blockAll [first, second, third]) gs (Combat.declareBlockers S.manaPerformer)
        Spec.assertEqWith
          s
          "one blocker, three blocked attackers"
          ( Combat.blockersOf first after,
            Combat.blockersOf second after,
            Combat.blockersOf third after,
            Maybe.mapMaybe
              ( \event -> case event of
                  GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared b n) | b == guard -> Just (Natural.length n)
                  _ -> Nothing
              )
              (S.eventsOf after)
          )
          (Set.singleton guard, Set.singleton guard, Set.singleton guard, [3])
      _ -> Spec.assertFailure s "fixture should have three attackers and one blocker"
  Spec.it s "CR 509.1c the maximization enumerates an unbounded blocker's whole power set" $ do
    -- The only path that reads choicesUpTo's unbounded case: blockCeiling's
    -- search runs only with a requirement in force (#342). Three Lured attackers
    -- and one blocker, so the maximum is three -- which the Guard can attain and
    -- the Brigade, capped at two, cannot. Blocking two is legal for the Brigade
    -- for exactly that reason, and illegal for the Guard, which is what a search
    -- that stopped at two would get backwards.
    lure <- S.printingOf s registry "Lure"
    palaceGuard <- S.printingOf s registry "Palace Guard"
    brigade <- S.printingOf s registry "Foriysian Brigade"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = luringAll lure [piker, piker, piker] [palaceGuard]
        (control, ours, yours) = luringAll lure [piker, piker, piker] [brigade]
    case (mine, theirs, ours, yours) of
      ([first, second, third], [guard], [a, b, _], [c]) ->
        Spec.assertEqWith
          s
          "three is attainable for the Guard and not for the Brigade"
          ( Combat.legalBlockDeclaration S.bob (Map.singleton guard (Set.fromList [first, second, third])) gs,
            Combat.legalBlockDeclaration S.bob (Map.singleton guard (Set.fromList [first, second])) gs,
            Combat.legalBlockDeclaration S.bob (Map.singleton c (Set.fromList [a, b])) control
          )
          (True, False, True)
      _ -> Spec.assertFailure s "fixture should have three attackers and one blocker"

-- `luring`, but a Lure on EVERY attacker: one requirement instance per attacker,
-- which is what makes CR 509.1c's maximum bigger than one blocker's ordinary
-- arity.
luringAll :: Printing.Printing -> [Printing.Printing] -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
luringAll lure mine theirs =
  let (gs, ours, yours) = attacking mine theirs
      enchant g attacker = let (aura, withAura) = S.addPermanent lure S.alice g in S.attach aura attacker withAura
   in (List.foldl' enchant gs ours, ours, yours)

-- Blocks every attacker in `attackers` with every creature offered, which is
-- what aggressiveAnswer cannot do: it puts them all on the first attacker.
blockAll :: [ObjectId.ObjectId] -> Prompt.Prompt r -> r
blockAll attackers p = case p of
  Prompt.DeclareBlockers _ _ mine _ -> Map.fromList (fmap (\(b, _) -> (b, Set.fromList attackers)) mine)
  _ -> S.aggressiveAnswer p

-- CR 702.111b, proved by Boggart Brute ("Creature -- Goblin Warrior 3/2,
-- Menace") -- the blocking side's SET-SHAPED combat restriction, and the first
-- evasion ability that is not a question about a (blocker, attacker) pair. Its
-- attacking counterpart is Bonded Construct's "can't attack alone", in
-- Parun.CombatEffectSpec.
--
-- The whole group turns on the difference between "two or more creatures block
-- it" and "each creature blocking it passes some test". Flying, reach, fear and
-- landwalk are all the second kind, so they are checked in
-- Parun.Engine.Combat.pairAllowed; menace is the first of the first kind, and is
-- checked in blockDeclarationAllowed, which sees the whole map at once. The
-- zero-blockers case below is what separates 702.111b's "can't be blocked EXCEPT
-- BY two or more" from the naive "at least two creatures must block it".
menaceSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
menaceSpec s registry = Spec.describe s "Menace" $ do
  Spec.it s "CR 702.111b a declaration in which TWO creatures block a menace attacker is legal" $ do
    -- THE FALSIFIER for reading 702.111b as "can't be blocked": the same
    -- attacker, blocked by two of the very creature that could not block it
    -- alone. The block also survives a real declare blockers step, so this is
    -- not a claim about legalBlockDeclaration alone.
    boggartBrute <- S.printingOf s registry "Boggart Brute"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = attacking [boggartBrute] [piker, piker]
    case (mine, theirs) of
      (a : _, [b, c]) -> do
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.fromList [(b, Set.singleton a), (c, Set.singleton a)]) gs) "legal"
        let after = S.runPure S.aggressiveAnswer gs (Combat.declareBlockers S.manaPerformer)
        Spec.assertEqWith s "both block" (Combat.blockersOf a after) (Set.fromList [b, c])
      _ -> Spec.assertFailure s "fixture should have an attacker and two blockers"
  Spec.it s "CR 702.111b declining to block a menace attacker is legal, on the very board where one blocker is not" $ do
    -- 702.111b says "can't be blocked EXCEPT BY two or more creatures", not
    -- "must be blocked by two or more creatures". A naive "count the blockers
    -- of each attacker and demand two" rejects the empty declaration, which is
    -- always legal under restrictions alone. Both halves are asserted on ONE
    -- board so neither can be satisfied by a different fixture.
    boggartBrute <- S.printingOf s registry "Boggart Brute"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = attacking [boggartBrute] [piker]
    case (mine, theirs) of
      (a : _, b : _) -> do
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob Map.empty gs) "declining is legal"
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton b (Set.singleton a)) gs)) "one blocker is not"
        -- And the engine reaches that legal answer for itself: S.aggressiveAnswer
        -- blocks with everything, which here is the illegal single block, so
        -- declareBlockers falls back to the forced declaration -- which is the
        -- empty one, not "block with two" and not a repaired partial block.
        let after = S.runPure S.aggressiveAnswer gs (Combat.declareBlockers S.manaPerformer)
        Spec.assertEqWith s "nobody blocks" (Combat.blockersOf a after) Set.empty
      _ -> Spec.assertFailure s "fixture should have an attacker and a blocker"
  Spec.it s "CR 702.111b menace restricts being blocked, never attacking or blocking" $ do
    -- The asymmetry every evasion gate here has (see evasionAllows), stated for
    -- menace on both sides at once: the Brute attacks alone, and the Brute
    -- blocks alone.
    boggartBrute <- S.printingOf s registry "Boggart Brute"
    piker <- S.printingOf s registry "Goblin Piker"
    -- canAttack is asked BEFORE the declaration, since attacking taps the
    -- attacker (CR 508.1f) and a tapped creature fails CR 508.1a for a reason
    -- that has nothing to do with menace.
    let (before, mine, theirs) = S.combatBoardOf [boggartBrute] [boggartBrute]
        gs = snd (Engine.runGamePure S.aggressiveAnswer before (Combat.declareAttackers S.manaPerformer S.alice))
    case (mine, theirs) of
      (a : _, b : _) -> do
        Spec.assertBool s (Combat.canAttack S.alice a before) "a menace creature may attack"
        Spec.assertEqWith s "and it does" (Map.keys (Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs)))) [a]
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton b (Set.singleton a)) gs)) "but one creature may not block it"
      _ -> Spec.assertFailure s "fixture should have an attacker and a blocker"
    let (gs2, mine2, theirs2) = attacking [piker] [boggartBrute]
    case (mine2, theirs2) of
      (a : _, b : _) ->
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton b (Set.singleton a)) gs2) "a menace creature blocking alone is legal"
      _ -> Spec.assertFailure s "fixture should have an attacker and a blocker"
  Spec.it s "CR 509.1b gaining menace AFTER a legal block has been declared doesn't affect that block" $ do
    -- "If an attacking creature gains or loses an evasion ability after a legal
    -- block has been declared, it doesn't affect that block." One Piker blocks
    -- one Piker legally; the attacker then gains menace, which would have
    -- forbidden that block had it been there at declaration time. The block
    -- stands.
    --
    -- Both assertions are needed: the keyword one is what stops this passing
    -- vacuously against a board where menace never arrived at all.
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = attacking [piker] [piker]
    case (mine, theirs) of
      (a : _, b : _) -> do
        let blocked = S.runPure S.aggressiveAnswer gs (Combat.declareBlockers S.manaPerformer)
            after = withMenace a blocked
        Spec.assertBool s (Projection.hasKeyword Keyword.Menace a after) "the attacker now has menace"
        Spec.assertEqWith s "and is still blocked by the one creature" (Combat.blockersOf a after) (Set.singleton b)
      _ -> Spec.assertFailure s "fixture should have an attacker and a blocker"

-- Every Prompt.DeclareBlockers a declare blockers step raises on this board,
-- as the candidates it offered with the attackers each may block, each answered
-- by blocking every attacker with every candidate (an illegal answer is asked
-- again once, then degrades).
blockOffers :: GameState.GameState -> [[(ObjectId.ObjectId, [ObjectId.ObjectId])]]
blockOffers gs =
  let asking :: Prompt.Prompt r -> State.State [[(ObjectId.ObjectId, [ObjectId.ObjectId])]] r
      asking p = case p of
        Prompt.DeclareBlockers _ _ candidates attackers -> do
          State.modify' (<> [candidates])
          pure (Map.fromList (fmap (\(b, _) -> (b, Set.fromList attackers)) candidates))
        _ -> pure (S.identityAnswer p)
   in State.execState (Engine.runGame asking gs (Combat.declareBlockers S.manaPerformer)) []

-- CR 509.1a-c: the declare blockers prompt offers only creatures some legal
-- declaration contains, and is not raised when none is (Combat.declarableBlockers).
blockOfferSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
blockOfferSpec s registry = Spec.describe s "BlockOffer" $ do
  Spec.it s "CR 702.9b bob is not asked to block a Wind Drake with Balduvian Barbarians" $ do
    drake <- S.printingOf s registry "Wind Drake"
    barbarians <- S.printingOf s registry "Balduvian Barbarians"
    crow <- S.printingOf s registry "Storm Crow"
    let (alone, _, _) = attacking [drake] [barbarians]
    Spec.assertEqWith s "no creature can block the flier: no prompt" (blockOffers alone) []
    case attacking [drake] [barbarians, crow] of
      (gs, [drakeId], [_, crowId]) -> Spec.assertEqWith s "a Storm Crow beside them is offered alone" (blockOffers gs) [[(crowId, [drakeId])]]
      _ -> Spec.assertFailure s "fixture should give bob two creatures"
  Spec.it s "CR 702.9b Balduvian Barbarians is offered the Goblin Piker but not the Wind Drake" $ do
    drake <- S.printingOf s registry "Wind Drake"
    piker <- S.printingOf s registry "Goblin Piker"
    barbarians <- S.printingOf s registry "Balduvian Barbarians"
    crow <- S.printingOf s registry "Storm Crow"
    case attacking [drake, piker] [barbarians, crow] of
      (gs, [drakeId, pikerId], [barbariansId, crowId]) -> Spec.assertEqWith s "each blocker beside its own attackers" (take 1 (blockOffers gs)) [[(barbariansId, [pikerId]), (crowId, [drakeId, pikerId])]]
      _ -> Spec.assertFailure s "fixture should give alice two attackers and bob two creatures"
  Spec.it s "CR 702.111b one creature is not asked to block a menace attacker, two are" $ do
    brute <- S.printingOf s registry "Boggart Brute"
    piker <- S.printingOf s registry "Goblin Piker"
    let (one, _, _) = attacking [brute] [piker]
    Spec.assertEqWith s "a lone Piker: no prompt" (blockOffers one) []
    let (two, _, pikers) = attacking [brute] [piker, piker]
    Spec.assertEqWith s "two Pikers block it together: both offered" (fmap (fmap fst) (blockOffers two)) [pikers]
  Spec.it s "CR 506.5 Mogg Flunkies is not asked to block alone" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    flunkies <- S.printingOf s registry "Mogg Flunkies"
    let (lone, _, _) = attacking [piker] [flunkies]
    Spec.assertEqWith s "Flunkies alone: no prompt" (blockOffers lone) []
    let (paired, _, theirs) = attacking [piker] [flunkies, piker]
    Spec.assertEqWith s "beside a Piker: both offered" (fmap (fmap fst) (blockOffers paired)) [theirs]
  -- The Crow must block the Lured Drake (CR 509.1c), so it is never the
  -- Barbarians' company against the menace Brute: the Barbarians' one block
  -- is in no declaration obeying the maximum.
  Spec.it s "CR 509.1c a creature whose only block costs a Lure requirement is not offered" $ do
    lure <- S.printingOf s registry "Lure"
    drake <- S.printingOf s registry "Wind Drake"
    brute <- S.printingOf s registry "Boggart Brute"
    crow <- S.printingOf s registry "Storm Crow"
    barbarians <- S.printingOf s registry "Balduvian Barbarians"
    case luring lure [drake, brute] [crow, barbarians] of
      (gs, _, [crowId, _]) -> Spec.assertEqWith s "only the Crow is offered" (fmap (fmap fst) (take 1 (blockOffers gs))) [[crowId]]
      _ -> Spec.assertFailure s "fixture should give bob two creatures"
  Spec.it s "CR 509.1d a creature whose every block costs more than its controller can pay is not offered" $ do
    archangel <- S.printingOf s registry "Archangel of Tithes"
    bears <- S.printingOf s registry "Grizzly Bears"
    piker <- S.printingOf s registry "Goblin Piker"
    forest <- S.printingOf s registry "Forest"
    let (broke, _, _) = attacking [archangel, bears] [piker]
    Spec.assertEqWith s "no mana for the Archangel's {1}: no prompt" (blockOffers broke) []
    case attacking [archangel, bears] [piker] of
      (gs, _, pikers) -> Spec.assertEqWith s "with a Forest the Piker is offered" (fmap (fmap fst) (take 1 (blockOffers (withPermanents S.bob [forest] gs)))) [pikers]
  -- Boggart Brute's menace needs both Bears, each owing the Archangel's {1}
  -- (CR 509.1d): every legal declaration holding a Bears owes {2} together.
  Spec.it s "CR 509.1d a creature whose every declaration costs more together than its controller can pay is not offered" $ do
    archangel <- S.printingOf s registry "Archangel of Tithes"
    brute <- S.printingOf s registry "Boggart Brute"
    bears <- S.printingOf s registry "Grizzly Bears"
    forest <- S.printingOf s registry "Forest"
    let (gs, _, both) = attacking [archangel, brute] [bears, bears]
    Spec.assertEqWith s "one Forest pays one Bears' {1}, not both: no prompt" (blockOffers (withPermanents S.bob [forest] gs)) []
    Spec.assertEqWith s "two Forests pay both: both offered" (fmap (fmap fst) (take 1 (blockOffers (withPermanents S.bob [forest, forest] gs)))) [both]

-- Every Prompt.DeclareAttackers a declare attackers step raises on this board,
-- as the candidates it offered, each answered by attacking with every candidate
-- (an illegal answer is asked again once, then degrades).
attackOffers :: GameState.GameState -> [[ObjectId.ObjectId]]
attackOffers gs =
  let asking :: Prompt.Prompt r -> State.State [[ObjectId.ObjectId]] r
      asking p = case p of
        Prompt.DeclareAttackers _ _ candidates -> do
          State.modify' (<> [candidates])
          pure candidates
        _ -> pure (S.identityAnswer p)
   in State.execState (Engine.runGame asking gs (Combat.declareAttackers S.manaPerformer S.alice)) []

-- CR 508.1a-d: the declare attackers prompt offers only creatures some legal
-- declaration contains, and is not raised when none is (Combat.couldAttack).
attackOfferSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
attackOfferSpec s registry = Spec.describe s "AttackOffer" $ do
  Spec.it s "CR 506.5 Mogg Flunkies is not asked to attack alone" $ do
    flunkies <- S.printingOf s registry "Mogg Flunkies"
    piker <- S.printingOf s registry "Goblin Piker"
    let (lone, _, _) = S.combatBoardOf [flunkies] []
    Spec.assertEqWith s "Flunkies alone: no prompt" (attackOffers lone) []
    let (paired, ours, _) = S.combatBoardOf [flunkies, piker] []
    Spec.assertEqWith s "beside a Piker: both offered" (attackOffers paired) [ours]
  Spec.it s "CR 508.1c under Silent Arbiter Mogg Flunkies is not offered beside a Piker" $ do
    flunkies <- S.printingOf s registry "Mogg Flunkies"
    piker <- S.printingOf s registry "Goblin Piker"
    arbiter <- S.printingOf s registry "Silent Arbiter"
    case S.combatBoardOf [flunkies, piker] [arbiter] of
      (gs, [_, pikerId], _) -> Spec.assertEqWith s "only the Piker is offered" (attackOffers gs) [[pikerId]]
      _ -> Spec.assertFailure s "fixture should give alice two creatures"

-- Declare attackers with everything, then put a Lure on the first attacker.
-- Attaching directly is S.attach's state-fixture posture -- Parun.Engine.Cast can cast
-- the Aura, but a combat fixture cannot reach a sorcery-speed cast mid-step --
-- and the printing is the real Lure, never a synthetic.
luring :: Printing.Printing -> [Printing.Printing] -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
luring lure mine theirs =
  let (gs, ours, yours) = attacking mine theirs
   in case ours of
        -- Unreachable: every caller passes at least one attacking printing.
        [] -> (gs, ours, yours)
        attacker : _ ->
          let (aura, withAura) = S.addPermanent lure S.alice gs
           in (S.attach aura attacker withAura, ours, yours)

-- CR 509.1c, proved by Lure ("All creatures able to block enchanted creature do
-- so") -- the pool's first blocking REQUIREMENT, and the first board on which
-- declining to block is not a legal answer.
--
-- Prized Unicorn ("All creatures able to block this creature do so") is the second
-- carrier, and the one CR 604.2's layer-6 strip needs: it is a CREATURE, so
-- Humility's "each creature loses all abilities" reaches its requirement with no
-- animator in between.
blockRequirementSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
blockRequirementSpec s registry = Spec.describe s "BlockRequirements" $ do
  Spec.it s "CR 509.1a a TAPPED creature is not able to block, so a Lure does not require it" $ do
    -- The other half of "able": CR 509.1a's chosen creatures "must be
    -- untapped", so a tapped creature is never a candidate and carries no
    -- requirement.
    lure <- S.printingOf s registry "Lure"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = luring lure [piker] [piker]
    case theirs of
      b : _ -> Spec.assertBool s (Combat.legalBlockDeclaration S.bob Map.empty (S.tapObject b gs)) "no blocks is legal"
      _ -> Spec.assertFailure s "fixture should have a blocker"
  Spec.it s "CR 509.1c a Gaea's Protector is one requirement over three able blockers, not three" $ do
    -- THE DISCRIMINATOR between the two readings of a sentence naming several
    -- creatures. "This creature must be blocked if able" is ONE requirement,
    -- obeyed by any single blocker; Lure's is one PER creature, obeyed only by
    -- all of them. Three able blockers is what tells them apart -- with one
    -- able blocker both readings force the same declaration.
    --
    -- The one-blocker declaration's LEGALITY is the quantity that separates
    -- them: the Lure reading makes it illegal. Declining is illegal under both,
    -- so it proves only that a requirement exists.
    --
    -- The control is the same board with a plain Goblin Piker attacking, which
    -- is what keeps "declining is illegal" from passing for a reason other than
    -- the requirement.
    gaeasProtector <- S.printingOf s registry "Gaea's Protector"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = attacking [gaeasProtector] [piker, piker, piker]
        (control, _, _) = attacking [piker] [piker, piker, piker]
    case (mine, theirs) of
      (a : _, [first, second, third]) -> do
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton first (Set.singleton a)) gs) "ONE blocker attains CR 509.1c's maximum"
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob Map.empty gs)) "declining is illegal"
        Spec.assertBool
          s
          (Combat.legalBlockDeclaration S.bob (Map.fromList [(first, Set.singleton a), (second, Set.singleton a), (third, Set.singleton a)]) gs)
          "and blocking with all three is legal too, the maximum being one"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob Map.empty control) "without the requirement, declining is legal"
      _ -> Spec.assertFailure s "fixture should have an attacker and three blockers"
  Spec.it s "CR 509.1c a Gaea's Protector nobody is able to block requires nothing" $ do
    -- The "if able" of "must be blocked if able", on the clause CR 509.1a
    -- states first: a tapped creature is never a candidate, so the group has no
    -- member and raises the maximum by nothing. A REGRESSION FENCE rather than
    -- a proof -- the mechanism is the `candidates` list every requirement above
    -- is already narrowed by -- and the pair of boards is here because the
    -- group is a new reader of it.
    gaeasProtector <- S.printingOf s registry "Gaea's Protector"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = attacking [gaeasProtector] [piker]
    case theirs of
      b : _ -> do
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob Map.empty gs)) "untapped, declining is illegal"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob Map.empty (S.tapObject b gs)) "tapped, declining is legal"
      _ -> Spec.assertFailure s "fixture should have a blocker"
  Spec.it s "CR 303.4m a Lure that is not attached to anything requires nothing" $ do
    -- CR 303.4m reads the SOURCE's attachment, so an unattached Lure names no
    -- attacker and mints no requirement. The Aura stays ON the battlefield
    -- throughout, so this is not a test that removing it works -- CR 704.5m
    -- would bury it, and no state-based-action pass is run here.
    lure <- S.printingOf s registry "Lure"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = attacking [piker] [piker]
        withAura = snd (S.addPermanent lure S.alice gs)
    Spec.assertBool s (Combat.legalBlockDeclaration S.bob Map.empty withAura) "no blocks is legal"
  Spec.it s "CR 702.3b the Screen still can't attack" $ do
    -- The card's other line, and the control that keeps the new axis from being
    -- read as a permission to attack.
    screen <- S.printingOf s registry "Razorgrass Screen"
    let (gs, mine, _) = S.combatBoardOf [screen] []
    case mine of
      [wall] -> Spec.assertBool s (not (Combat.canAttack S.alice wall gs)) "defender forbids the attack"
      _ -> Spec.assertFailure s "fixture should have one creature"

-- A combat board that has NOT yet declared attackers, with Curse of the Nightly
-- Hunt on the battlefield attached to `who`. The attacking twin of `luring`, and
-- the two differ exactly where the rules do: a blocking requirement is checked
-- after attackers exist, an attacking one before.
--
-- The Curse goes on the ACTIVE player, which is where it bites: "creatures
-- enchanted player controls attack each combat if able" says nothing until the
-- enchanted player has a declare attackers step of their own. Its controller is
-- alice in every case below and never matters -- CR 508.1d asks the active player
-- about their own creatures, not about whose ability is talking.
cursing :: Printing.Printing -> PlayerId.PlayerId -> [Printing.Printing] -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
cursing curse who mine theirs =
  let (gs, ours, yours) = S.combatBoardOf mine theirs
   in (cursingBoard curse who gs, ours, yours)

-- The same Curse, attached to a board that already exists. What `cursing` is
-- built from, and what a board `cursing` cannot build -- one whose planeswalker
-- needs its loyalty counters placed first -- reaches for instead.
cursingBoard :: Printing.Printing -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
cursingBoard curse who gs =
  let (aura, withAura) = S.addPermanent curse S.alice gs
   in S.attachTo aura (Recipient.ToPlayer who) withAura

-- CR 508.1d, proved by Curse of the Nightly Hunt ("Creatures enchanted player
-- controls attack each combat if able") -- the pool's first attacking REQUIREMENT,
-- and the first board on which declining to attack is not a legal answer.
--
-- The requirement sits ON TOP of CR 508.1a rather than beside it: "if able" is
-- Parun.Engine.Combat.legalAttackers, so a creature that could not have attacked anyway
-- carries no requirement and cannot make declining illegal. Half the group is
-- that half.
attackRequirementSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
attackRequirementSpec s registry = Spec.describe s "AttackRequirements" $ do
  Spec.it s "CR 508.1d declining to attack under a Curse of the Nightly Hunt is illegal" $ do
    -- THE FALSIFIER for a restrictions-only reading of CR 508.1: the empty
    -- declaration disobeys no restriction, which is exactly why 508.1d is a
    -- maximization and not a per-creature check.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = cursing curse S.alice [piker] []
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] gs)) "no attack is illegal"
  Spec.it s "CR 508.1 the same board WITHOUT the Curse lets the active player decline" $ do
    -- The control for the test above, and the reason it is not vacuous:
    -- attacking is optional by default (CR 508.1a chooses "which creatures,
    -- IF ANY"), so the Curse is what changed the answer.
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = S.combatBoardOf [piker] []
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] gs) "no attack is legal"
  Spec.it s "CR 508.1d attacking with the required creature is legal" $ do
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [piker] []
    case mine of
      a : _ -> Spec.assertBool s (Combat.legalAttackDeclaration S.alice [a] gs) "attacking is legal"
      _ -> Spec.assertFailure s "fixture should have a creature"
  Spec.it s "CR 303.4m the Curse requires the ENCHANTED player's creatures, not the active player's" $ do
    -- Affected.AttachedPlayerControls read for the wrong player is the bug
    -- this catches: with the Curse on bob, alice's creatures are outside its
    -- set entirely and she may still decline. bob's own creatures are not a
    -- second requirement either -- CR 508.1a's candidates are the ACTIVE
    -- player's, so a nonactive player's creature is never "able" to attack.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = cursing curse S.bob [piker] [piker]
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] gs) "no attack is legal"
  Spec.it s "CR 508.1a a TAPPED creature is not able to attack, so the Curse does not require it" $ do
    -- "If able" doing its work, on the clause CR 508.1a states first: the
    -- chosen creatures "must be untapped", so a tapped one is never a
    -- candidate and carries no requirement.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [piker] []
    case mine of
      a : _ -> Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] (S.tapObject a gs)) "no attack is legal"
      _ -> Spec.assertFailure s "fixture should have a creature"
  Spec.it s "CR 302.6 a summoning sick creature is not able to attack, so the Curse does not require it" $ do
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [piker] []
    case mine of
      a : _ ->
        let sick = gs {GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) a (GameState.objects gs)}
         in Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] sick) "no attack is legal"
      _ -> Spec.assertFailure s "fixture should have a creature"
  Spec.it s "CR 702.3b a Wall of Stone is not required to attack, but the Piker beside it is" $ do
    -- Defender is the one printed CR 508.1c restriction in the pool, and it
    -- reaches the requirement through the same candidate list. Both creatures
    -- on ONE board, so a blanket "nothing is required" bug cannot pass: the
    -- Piker alone attains the maximum, and the Wall neither adds to it nor is
    -- allowed to attack.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [wallOfStone, piker] []
    case mine of
      [wall, p] -> do
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] gs)) "no attack is illegal"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [p] gs) "the Piker alone is legal"
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [wall, p] gs)) "the Wall may not attack at all"
      _ -> Spec.assertFailure s "fixture should have a Wall and a Piker"
  Spec.it s "CR 508.1d with two able creatures BOTH are required to attack" $ do
    -- One Curse over two creatures is TWO requirements, not one -- CR 508.1d
    -- checks "each creature they control". Attacking with one obeys one of
    -- two and is illegal; attacking with both attains the maximum.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [piker, piker] []
    case mine of
      [first, second] -> do
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [first] gs)) "one attacker is not enough"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [first, second] gs) "both attackers is legal"
      _ -> Spec.assertFailure s "fixture should have two creatures"
  Spec.it s "CR 303.4m a Curse that is not attached to anything requires nothing" $ do
    -- CR 303.4m reads the SOURCE's attachment, so an unattached Curse names no
    -- player and mints no requirement. The Aura stays ON the battlefield
    -- throughout, so this is not a test that removing it works -- CR 704.5m
    -- would bury it, and no state-based-action pass is run here.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = S.combatBoardOf [piker] []
        withAura = snd (S.addPermanent curse S.alice gs)
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] withAura) "no attack is legal"
  Spec.it s "CR 508.1d a Seeker of Slaanesh requires ONE attacker from the opponent whose turn it is" $ do
    -- The attacking twin of the Gaea's Protector case: "each opponent must
    -- attack with at least one creature each combat if able" is ONE requirement
    -- over every creature that opponent controls, obeyed by attacking with any
    -- one of them, where Curse of the Nightly Hunt beside it is one per
    -- creature and obeyed only by attacking with all of them.
    --
    -- THREE SEATS, because "each opponent" collapses onto one in a two-player
    -- game. bob prints the Seeker; alice is the opponent declaring attackers,
    -- and carol is the second opponent, whose Piker matches the Seeker's
    -- subject clause and could attack on HER turn. CR 508.1a's candidates are
    -- the ACTIVE player's, so carol's creature is outside the group and cannot
    -- obey alice's requirement -- which is what the vacuous board below
    -- asserts, carol's Piker being untouched between the two.
    --
    -- TWO creatures for alice, and that is what tells the arities apart: the
    -- per-creature reading makes attacking with exactly one of them illegal,
    -- where this one makes it the maximum. Declining is illegal under both, so
    -- it proves only that a requirement exists.
    --
    -- The pair of boards differs in ONE thing: whether alice's two creatures
    -- are Goblin Pikers or Walls of Stone, whose CR 702.3b defender keeps them
    -- off the candidate list entirely. That is the "if able", and with no
    -- member the group raises CR 508.1d's maximum by nothing.
    seeker <- S.printingOf s registry "Seeker of Slaanesh"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let reach = S.runToStep (Phase.Combat CombatStep.DeclareAttackers) S.identityAnswer
        (bound, mine, _, _) = S.threePlayerCombat [piker, piker] [seeker] [piker]
        (vacuous, _, _, _) = S.threePlayerCombat [wallOfStone, wallOfStone] [seeker] [piker]
        boundAt = reach bound
        vacuousAt = reach vacuous
    case mine of
      [first, second] -> do
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [first] boundAt) "ONE attacker attains CR 508.1d's maximum"
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] boundAt)) "declining to attack is illegal"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [first, second] boundAt) "and attacking with both is legal too, the maximum being one"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] vacuousAt) "with nothing able to attack, declining is legal again"
        -- The other reader of the ceiling, and the one an interpreter that
        -- repeats a rewound declaration lands on: the witness declaration keeps
        -- the pinned announcement the group's maximum was measured through, so
        -- it names ONE of the two Pikers rather than both or neither.
        let offered = Combat.legalAttackers S.alice boundAt
        Spec.assertEqWith
          s
          "and the forced declaration names one of them"
          (length (Combat.forcedAttackDeclaration (Combat.attackCeiling offered boundAt) offered))
          1
      _ -> Spec.assertFailure s "fixture should have two creatures for alice"

-- Put a Pacifism onto the battlefield under alice's control and attach it to
-- `host`. Attaching directly is `luring`'s state-fixture posture, for the same
-- reason -- Parun.Engine.Cast can cast the Aura, but a combat fixture cannot reach a
-- sorcery-speed cast mid-step -- and the printing is the real Pacifism.
--
-- The Aura's id comes back alongside the board, which `luring` and `cursing` do
-- not need: one case below removes it to watch the restriction lift. alice
-- controls it in every case, even when it sits on bob's blocker, and that never
-- matters -- CR 508.1c and CR 509.1b ask the declaring player about their own
-- creatures, not about whose ability is talking.
pacifying :: Printing.Printing -> ObjectId.ObjectId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
pacifying pacifism host gs =
  let (aura, withAura) = S.addPermanent pacifism S.alice gs
   in (aura, S.attach aura host withAura)

-- CR 508.1c and CR 509.1b, proved by Pacifism ("Enchanted creature can't attack
-- or block") -- the pool's first printed combat RESTRICTION that is not CR
-- 702.3b's defender keyword, and the first card that prints both sides of the
-- pair at once.
--
-- A restriction is not a requirement turned around. CR 508.1d and CR 509.1c
-- maximize over the requirements "that could be obeyed WITHOUT DISOBEYING ANY
-- RESTRICTIONS", so a restriction bounds the maximization rather than competing
-- with it; the two interaction cases below are what state that, and they are the
-- cases a "requirements win" implementation gets wrong.
combatRestrictionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
combatRestrictionSpec s registry = Spec.describe s "CombatRestrictions" $ do
  Spec.it s "CR 508.1c an enchanted creature can't attack, and the Piker beside it still can" $ do
    -- Both creatures on ONE board, so a blanket "nothing may attack" bug cannot
    -- pass: the restriction has to be narrow to the enchanted creature.
    pacifism <- S.printingOf s registry "Pacifism"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [piker, piker] []
    case mine of
      [pacified, other] -> do
        let board = snd (pacifying pacifism pacified gs)
        Spec.assertBool s (not (Combat.canAttack S.alice pacified board)) "the enchanted creature cannot attack"
        Spec.assertBool s (Combat.canAttack S.alice other board) "the one beside it can"
        Spec.assertEqWith s "and only that one is offered" (Combat.legalAttackers S.alice board) [other]
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [pacified] board)) "declaring the enchanted creature is illegal"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [other] board) "declaring the other one is legal"
      _ -> Spec.assertFailure s "fixture should have two creatures"
  Spec.it s "CR 604.2 the restriction lifts the moment the Aura leaves the battlefield" $ do
    -- A restriction is gathered LIVE from the battlefield and never captured, the
    -- posture Parun.Types.BlockRequirement's header argues for a requirement -- so an
    -- Aura leaving lifts it with nothing to unwind. Both worlds on ONE board, so
    -- the pair cannot drift.
    pacifism <- S.printingOf s registry "Pacifism"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [piker] []
    case mine of
      [creature] -> do
        let (aura, board) = pacifying pacifism creature gs
            gone = S.runPure S.identityAnswer board (Event.changeZone Settle.none aura Zone.Graveyard)
        Spec.assertBool s (not (Combat.canAttack S.alice creature board)) "under the Aura it cannot attack"
        Spec.assertBool s (Combat.canAttack S.alice creature gone) "with the Aura in the graveyard it can again"
        -- The block half lifts on the same board. Asked of alice, who controls
        -- the creature: CR 509.1a's chosen-from set is a controller question, not
        -- a defending-player one, so canBlock answers it for either seat.
        Spec.assertBool s (not (Combat.canBlock S.alice creature board)) "under the Aura it cannot block"
        Spec.assertBool s (Combat.canBlock S.alice creature gone) "with the Aura in the graveyard it can again"
      _ -> Spec.assertFailure s "fixture should have a creature"
  Spec.it s "CR 508.1d a creature under BOTH a Curse and a Pacifism is not forced to attack" $ do
    -- THE INTERACTION CASE. Curse of the Nightly Hunt requires the creature to
    -- attack and Pacifism says it can't, and CR 508.1d settles it: the maximum is
    -- over the requirements obeyable "without disobeying any restrictions", so a
    -- creature that cannot attack carries no requirement instance and declining
    -- becomes legal again. The third assertion is what discriminates that from
    -- "the requirement was satisfied somehow" -- attacking with the creature is
    -- still illegal, so it left the candidate list rather than obeying anything.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    pacifism <- S.printingOf s registry "Pacifism"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [piker] []
    case mine of
      [creature] -> do
        let board = snd (pacifying pacifism creature gs)
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] gs)) "without the Pacifism, declining is illegal"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] board) "with it, declining is legal"
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [creature] board)) "and attacking with it is illegal, requirement or no requirement"
      _ -> Spec.assertFailure s "fixture should have a creature"
  Spec.it s "CR 508.1d the same Curse still forces the creature the Pacifism does not touch" $ do
    -- The control for the case above, and the reason it is not "requirements
    -- stopped working": one Curse over two creatures is two requirements, the
    -- Pacifism removes exactly one of them, and the maximum drops from two to
    -- one rather than to zero.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    pacifism <- S.printingOf s registry "Pacifism"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [piker, piker] []
    case mine of
      [pacified, other] -> do
        let board = snd (pacifying pacifism pacified gs)
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] board)) "declining is still illegal"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [other] board) "the unenchanted creature alone attains the maximum"
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [pacified, other] board)) "and the enchanted one may not attack even to obey"
      _ -> Spec.assertFailure s "fixture should have two creatures"
  Spec.it s "CR 509.1c a Lure does not require a Pacifism'd creature to block" $ do
    -- The blocking-side twin of the interaction case, on CR 509.1c's identically
    -- worded maximization. Both worlds on ONE board.
    lure <- S.printingOf s registry "Lure"
    pacifism <- S.printingOf s registry "Pacifism"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = luring lure [piker] [piker]
    case theirs of
      [blocker] -> do
        let board = snd (pacifying pacifism blocker gs)
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob Map.empty gs)) "without the Pacifism, declining to block is illegal"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob Map.empty board) "with it, declining is legal"
      _ -> Spec.assertFailure s "fixture should have one blocker"
  Spec.it s "CR 303.4m a Pacifism that is not attached to anything restricts nothing" $ do
    -- CR 303.4m reads the SOURCE's attachment, so an unattached Pacifism names no
    -- creature and restricts none. The Aura stays ON the battlefield throughout,
    -- so this is not a test that removing it works -- CR 704.5m would bury it, and
    -- no state-based-action pass is run here.
    pacifism <- S.printingOf s registry "Pacifism"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [piker] []
        withAura = snd (S.addPermanent pacifism S.alice gs)
    case mine of
      [creature] -> Spec.assertBool s (Combat.canAttack S.alice creature withAura) "it may still attack"
      _ -> Spec.assertFailure s "fixture should have a creature"
  Spec.it s "CR 508.1c whole cards: a Pacifism'd creature sits out a real declare attackers step" $ do
    -- The gameplay-level case, run through Engine.runStep -- the priority loop and
    -- the CR 703.4i turn-based action, not a direct call -- with the interpreter
    -- that attacks with everything it is offered. Both worlds asserted: without
    -- the Aura both 2/1 Pikers connect for 4, with it only one connects for 2.
    pacifism <- S.printingOf s registry "Pacifism"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [piker, piker] []
    case mine of
      [pacified, other] -> do
        let board = snd (pacifying pacifism pacified gs)
            after = S.runCombat S.aggressiveAnswer board
            control = S.runCombat S.aggressiveAnswer gs
        Spec.assertEqWith s "without the Aura, bob takes four" (S.lifeOf S.bob control) (Just 16)
        Spec.assertEqWith s "with it, bob takes two" (S.lifeOf S.bob after) (Just 18)
        Spec.assertEqWith s "and only the unenchanted Piker was ever declared" (S.attackerDeclarationsOf after) [other]
      _ -> Spec.assertFailure s "fixture should have two creatures"
  -- CR 509.1b narrowed by a MANA VALUE rather than by an attachment, and pointed
  -- at the OTHER seat: Void Winnower's "your opponents can't block with creatures
  -- with even mana values". The two blockers differ in parity alone -- a Goblin
  -- Piker ({1}{R}, 2) and an Uthden Troll ({1}{R}{R}, 3) -- and the Winnower
  -- controller's own Goblin Piker is the possessive control: same card, same even
  -- mana value, other side of "your opponents", and it may still block.
  Spec.it s "CR 509.1b Void Winnower stops an opponent blocking with an even mana value creature" $ do
    winnower <- S.printingOf s registry "Void Winnower"
    piker <- S.printingOf s registry "Goblin Piker"
    troll <- S.printingOf s registry "Uthden Troll"
    let (gs, mine, theirs) = S.combatBoardOf [piker, winnower] [piker, troll]
    case (mine, theirs) of
      ([alicesPiker, winnowerId], [evenBlocker, oddBlocker]) -> do
        let bare = S.runPure S.identityAnswer gs (Event.changeZone Settle.none winnowerId Zone.Graveyard)
        Spec.assertBool s (not (Combat.canBlock S.bob evenBlocker gs)) "the mana value 2 creature cannot block"
        Spec.assertBool s (Combat.canBlock S.bob oddBlocker gs) "the mana value 3 creature beside it can"
        Spec.assertBool s (Combat.canBlock S.alice alicesPiker gs) "and the same card under the Winnower's own controller may block"
        Spec.assertBool s (Combat.canBlock S.bob evenBlocker bare) "the pair: with the Winnower gone the even creature may block again"
      _ -> Spec.assertFailure s "fixture should have two creatures a side"

-- CR 508.1c's and CR 509.1b's SECOND clause -- "or that it can't attack unless
-- some condition is met" -- proved by Blind-Spot Giant ("This creature can't
-- attack or block unless you control another Giant"), the pool's first printed
-- conditional restriction. Pacifism above prints the first clause of the same
-- parenthetical, and the two groups are deliberately separate: what is under test
-- here is only that the gate is read, and read afresh.
--
-- The card is the right prover on three counts. Its condition reads YOUR OWN
-- board rather than the defending player's, which is the other reading and is
-- defendingPlayerRestrictionSpec's below, and it gates on a FACT rather than on a
-- cost, which rides Parun.Types.AttackCost instead for the reason CR 508.1d's
-- third sentence gives. It prints BOTH arms from one line, as Pacifism does. And "ANOTHER
-- Giant" makes it self-excluding, which the two directions below are about: a
-- lone Blind-Spot Giant does not count itself, while a second one counts the
-- first.
conditionalCombatRestrictionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
conditionalCombatRestrictionSpec s registry = Spec.describe s "Conditional CombatRestrictions" $ do
  Spec.it s "CR 508.1c a lone Blind-Spot Giant can't attack: 'another Giant' does not count itself" $ do
    -- Direction one of the self-exclusion. The Goblin Piker beside it is the
    -- control on two axes at once: it is not a Giant, so it does not satisfy the
    -- condition, and it carries no restriction, so a blanket "nothing may attack"
    -- bug cannot pass.
    blindSpotGiant <- S.printingOf s registry "Blind-Spot Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [blindSpotGiant, piker] []
    case mine of
      [giant, other] -> do
        Spec.assertBool s (not (Combat.canAttack S.alice giant gs)) "the Giant cannot attack"
        Spec.assertBool s (Combat.canAttack S.alice other gs) "the Piker beside it can"
        Spec.assertEqWith s "and only the Piker is offered" (Combat.legalAttackers S.alice gs) [other]
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [giant] gs)) "declaring the Giant is illegal"
      _ -> Spec.assertFailure s "fixture should have two creatures"
  Spec.it s "CR 508.1c a Hill Giant beside it meets the condition and the restriction does not apply" $ do
    -- The other side of the same board. Hill Giant is a vanilla Giant, so the
    -- only thing that changed between this case and the one above is whether the
    -- condition holds.
    blindSpotGiant <- S.printingOf s registry "Blind-Spot Giant"
    hillGiant <- S.printingOf s registry "Hill Giant"
    let (gs, mine, _) = S.combatBoardOf [blindSpotGiant, hillGiant] []
    case mine of
      [giant, hill] -> do
        Spec.assertBool s (Combat.canAttack S.alice giant gs) "the Blind-Spot Giant may attack"
        Spec.assertEqWith s "and both are offered" (Combat.legalAttackers S.alice gs) [giant, hill]
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [giant, hill] gs) "declaring both is legal"
      _ -> Spec.assertFailure s "fixture should have two creatures"
  Spec.it s "CR 508.1c two Blind-Spot Giants each count as the other's 'another Giant'" $ do
    -- Direction two of the self-exclusion, and the case that discriminates
    -- "another" from "no Blind-Spot Giant counts". The condition is read once per
    -- SOURCE, so `Not IsSource` excludes a different creature for each of them and
    -- both are freed.
    blindSpotGiant <- S.printingOf s registry "Blind-Spot Giant"
    let (gs, mine, _) = S.combatBoardOf [blindSpotGiant, blindSpotGiant] []
        (lone, _, _) = S.combatBoardOf [blindSpotGiant] []
    case (mine, Combat.legalAttackers S.alice lone) of
      ([first, second], []) -> do
        Spec.assertBool s (Combat.canAttack S.alice first gs) "the first may attack"
        Spec.assertBool s (Combat.canAttack S.alice second gs) "so may the second"
        Spec.assertEqWith s "and both are offered" (Combat.legalAttackers S.alice gs) [first, second]
      (_, offered) -> Spec.assertFailure s ("fixture should have two Giants and a restricted lone one, got " <> show offered)
  Spec.it s "CR 508.1c the condition reads YOUR board: an opponent's Giant does not free it" $ do
    -- "you control another Giant" -- CR 109.5's "you" is the ability's
    -- controller, so bob's Hill Giant is not one of yours. Without this the
    -- condition would be a bare subtype count.
    blindSpotGiant <- S.printingOf s registry "Blind-Spot Giant"
    hillGiant <- S.printingOf s registry "Hill Giant"
    let (gs, mine, _) = S.combatBoardOf [blindSpotGiant] [hillGiant]
    case mine of
      [giant] -> Spec.assertBool s (not (Combat.canAttack S.alice giant gs)) "bob's Giant does not free alice's"
      _ -> Spec.assertFailure s "fixture should have one creature"
  Spec.it s "CR 509.1b the same condition gates the block half" $ do
    -- CR 509.1b's parenthetical is CR 508.1c's with "block" in place of
    -- "attack", and the card prints both from one line. Both worlds again, so a
    -- block half wired to the attack half's answer cannot pass.
    blindSpotGiant <- S.printingOf s registry "Blind-Spot Giant"
    hillGiant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    let (alone, _, theirs) = attacking [piker] [blindSpotGiant]
        (freed, _, pair) = attacking [piker] [blindSpotGiant, hillGiant]
    case (theirs, pair) of
      ([lone], [giant, _]) -> do
        Spec.assertBool s (not (Combat.canBlock S.bob lone alone)) "the lone Giant cannot block"
        Spec.assertEqWith s "and is not offered" (Combat.legalBlockers S.bob alone) []
        Spec.assertBool s (Combat.canBlock S.bob giant freed) "with a Hill Giant beside it, it can"
      _ -> Spec.assertFailure s "fixture should have the Giants on bob's side"
  Spec.it s "CR 508.1c the gate is re-read: the Hill Giant leaving re-imposes the restriction" $ do
    -- The gather is LIVE and re-derived on every read, the posture every carrier
    -- of a CR 613.11 effect takes, so a condition that stops holding re-imposes
    -- the restriction with nothing to unwind -- and one that starts holding lifts
    -- it. Both worlds on ONE board, so the pair cannot drift.
    blindSpotGiant <- S.printingOf s registry "Blind-Spot Giant"
    hillGiant <- S.printingOf s registry "Hill Giant"
    let (gs, mine, _) = S.combatBoardOf [blindSpotGiant, hillGiant] []
    case mine of
      [giant, hill] -> do
        let gone = S.runPure S.identityAnswer gs (Event.changeZone Settle.none hill Zone.Graveyard)
        Spec.assertBool s (Combat.canAttack S.alice giant gs) "with the Hill Giant it may attack"
        Spec.assertBool s (not (Combat.canAttack S.alice giant gone)) "with the Hill Giant in the graveyard it may not"
        Spec.assertBool s (not (Combat.canBlock S.alice giant gone)) "nor block"
      _ -> Spec.assertFailure s "fixture should have two creatures"

-- CR 508.1c's gate naming the DEFENDING PLAYER (CR 508.5). Armored Galleon
-- ({4}{U} Creature -- Human Pirate 5/4, "This creature can't attack unless
-- defending player controls an Island." -- checked against Scryfall, 2026-08-16)
-- is the pool's first card whose "unless" clause is about the player being
-- attacked rather than about the source's controller;
-- conditionalCombatRestrictionSpec's Blind-Spot Giant is the other reading.
--
-- Three seats in the last case but two in the rest, and the split is deliberate:
-- a two-player board cannot tell "the defending player" from "an opponent", so
-- the discriminator lives on the three-seat board while the cheaper cases prove
-- the gate is read at all.
defendingPlayerRestrictionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
defendingPlayerRestrictionSpec s registry = Spec.describe s "DefendingPlayerCombatRestriction" $ do
  Spec.it s "CR 508.1c the Galleon can't attack a defender with no Island" $ do
    -- The NEGATIVE, paired with the positive below on a board differing only in
    -- who controls the Island. The Piker beside it is the control on the other
    -- axis: it carries no restriction, so a blanket "nothing may attack" bug
    -- cannot pass here.
    galleon <- S.printingOf s registry "Armored Galleon"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [galleon, piker] []
    case mine of
      [ship, other] -> do
        Spec.assertBool s (not (Combat.canAttack S.alice ship gs)) "the Galleon cannot attack"
        Spec.assertBool s (Combat.canAttack S.alice other gs) "the Piker beside it can"
        Spec.assertEqWith s "and only the Piker is offered" (Combat.legalAttackers S.alice gs) [other]
      _ -> Spec.assertFailure s "fixture should have two creatures"
  Spec.it s "CR 508.1c an Island the DEFENDER controls lifts it" $ do
    -- THE POSITIVE. Without it the negative above passes on any board at all --
    -- a combat restriction assertion is false for summoning sickness, for
    -- tapped-ness and for five other conjuncts of canAttackGiven.
    galleon <- S.printingOf s registry "Armored Galleon"
    island <- S.printingOf s registry "Island"
    let (gs, mine, _) = S.combatBoardOf [galleon] []
        defended = withPermanents S.bob [island] gs
    case mine of
      [ship] -> do
        Spec.assertBool s (not (Combat.canAttack S.alice ship gs)) "without an Island it may not"
        Spec.assertBool s (Combat.canAttack S.alice ship defended) "with bob's Island it may"
        Spec.assertEqWith s "and it is offered" (Combat.legalAttackers S.alice defended) [ship]
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [ship] defended) "declaring it is legal"
      _ -> Spec.assertFailure s "fixture should have one creature"
  Spec.it s "CR 508.5 the Island must be the DEFENDING player's, not the attacker's" $ do
    -- Discriminates ControlledByRole Defending from a bare "an Island is on the
    -- battlefield" (Glacial Crasher's actual shape, already in the pool) and from
    -- CR 109.5's "you". Same card count as the positive above.
    galleon <- S.printingOf s registry "Armored Galleon"
    island <- S.printingOf s registry "Island"
    let (gs, mine, _) = S.combatBoardOf [galleon] []
        mineOnly = withPermanents S.alice [island] gs
    case mine of
      [ship] -> Spec.assertBool s (not (Combat.canAttack S.alice ship mineOnly)) "alice's own Island does not free it"
      _ -> Spec.assertFailure s "fixture should have one creature"
  Spec.it s "CR 508.5a three seats: a NON-defending opponent's Island does not free it" $ do
    -- CR 508.5a names ONE defending player, so "an opponent controls an Island"
    -- is the wrong reading, and a two-player board cannot tell the two apart.
    -- threePlayerCombat sits at the beginning of combat with no defender, so the
    -- step is stated here rather than derived: one board, two seats defending in
    -- turn, and carol holds the only Island.
    galleon <- S.printingOf s registry "Armored Galleon"
    island <- S.printingOf s registry "Island"
    let (gs, mine, _, _) = S.threePlayerCombat [galleon] [] [island]
        defendedBy who =
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
                    TurnRegisters.combat = (TurnRegisters.combat (GameState.turn gs)) {Combat.Type.defenders = [who]}
                  }
            }
    case mine of
      [ship] -> do
        Spec.assertBool s (not (Combat.canAttack S.alice ship (defendedBy S.bob))) "carol's Island does not free an attack on bob"
        Spec.assertBool s (Combat.canAttack S.alice ship (defendedBy S.carol)) "but it does free an attack on carol"
      _ -> Spec.assertFailure s "fixture should have one creature"

-- CR 508.1c's PAIRWISE attacking restriction: one naming WHAT the attack is aimed
-- at rather than which creatures may attack. Blazing Archon ({6}{W}{W}{W}
-- Creature -- Archon 5/6, "Flying / Creatures can't attack you." -- checked
-- against Scryfall, 2026-09-01) is one, and CR 802.3a is the rule
-- that says such a restriction reaches only the creatures attacking that player.
-- Vow of Flight, at the foot of the group, names two of CR 506.3's three
-- attackable things where the Archon names one.
--
-- Two seats throughout, deliberately: this is not a multiplayer rule. CR 508.1b
-- makes a planeswalker its controller controls a SECOND announcement at two
-- seats, so "can't attack you" and a blanket "can't attack" already come apart
-- there, and the Jace case below is what tells them apart.
--
-- Every pair of boards differs in exactly one thing -- who controls the Archon,
-- or whether it is on the board at all -- because "the Piker did not attack" is
-- equally true of summoning sickness and of six other conjuncts of
-- canAttackGiven.
aimedAttackRestrictionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
aimedAttackRestrictionSpec s registry = Spec.describe s "AimedAttackRestriction" $ do
  Spec.it s "CR 508.1c the Archon's controller can't be attacked, and CR 109.5 fixes who that is" $ do
    archon <- S.printingOf s registry "Blazing Archon"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = S.combatBoardOf [piker] [archon]
    case (mine, theirs) of
      ([pikerId], [archonId]) -> do
        -- The PAIRED positive, on the same permanents: the Archon under alice's
        -- control protects alice, who is not being attacked, so bob is fair game
        -- again. Discriminates PlayerScope.Related You from AnyPlayer, which would bar
        -- the attack on either board.
        let freed = S.giveControl archonId S.alice gs
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [pikerId] gs)) "CR 802.3a: the Piker may not be declared attacking bob"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [pikerId] freed) "and may once the Archon is alice's instead"
        -- CR 508.1a is untouched: the restriction is about the ANNOUNCEMENT, so
        -- the Piker stays a candidate on both boards and it is the declaration
        -- that is refused.
        Spec.assertBool s (Combat.canAttack S.alice pikerId gs) "the Piker is still a CR 508.1a candidate"
        Spec.assertEqWith s "and still offered" (Combat.legalAttackers S.alice gs) [pikerId]
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] gs) "declining stays legal"
      _ -> Spec.assertFailure s "fixture should give alice a Piker and bob an Archon"
  Spec.it s "CR 508.1b a planeswalker that player controls is a different announcement" $ do
    -- THE DISCRIMINATOR against a blanket CantAttack, which would refuse both
    -- announcements below. One board, two declarations of the same creature.
    archon <- S.printingOf s registry "Blazing Archon"
    jace <- S.printingOf s registry "Jace Beleren"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = S.combatBoardOf [piker] [archon, jace]
    case (mine, theirs) of
      ([pikerId], [_, jaceId]) -> do
        let board = S.addCounter CounterKind.Loyalty 3 jaceId gs
        Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(pikerId, AttackTarget.OfPlaneswalker jaceId)] board) "CR 508.1b: attacking bob's planeswalker is legal"
        Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(pikerId, AttackTarget.OfPlayer S.bob)] board)) "attacking bob himself is not"
        -- The fixture pin: without the loyalty the planeswalker is a CR 704.5i
        -- casualty and the case above would be about a board that cannot exist.
        Spec.assertEqWith s "and Jace really is on the board with loyalty" (S.counterOf CounterKind.Loyalty jaceId board) 3
      _ -> Spec.assertFailure s "fixture should give alice a Piker and bob an Archon and a Jace"
  Spec.it s "CR 508.1d a creature with nobody it may attack is not able, so the Curse excuses it" $ do
    -- CR 508.1d counts the requirements obeyable "without disobeying any
    -- restrictions", so an announcement this restriction forbids is worth
    -- nothing to the maximization. Without that, the Curse would demand an
    -- attack the restriction refuses and no declaration at all would be legal.
    archon <- S.printingOf s registry "Blazing Archon"
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = cursing curse S.alice [piker] [archon]
    case mine of
      [pikerId] -> do
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] gs) "CR 508.1d: declining is legal, the Curse having nothing it can require"
        -- The PIN, and the reason the assertion above is not vacuous: on the
        -- same board without the Archon the Curse does forbid declining, so it
        -- really is in force and really does reach this creature.
        let (uncursed, _, _) = cursing curse S.alice [piker] []
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] uncursed)) "and it does forbid declining with no Archon on the board"
        Spec.assertEqWith s "the Piker is a candidate on both boards, so the Curse reaches it" (Combat.legalAttackers S.alice gs) [pikerId]
      _ -> Spec.assertFailure s "fixture should give alice a Piker"

  -- CR 506.3's OTHER attackable things. Vow of Flight ({2}{U} Enchantment --
  -- Aura, "Enchant creature / Enchanted creature gets +2/+2, has flying, and
  -- can't attack you or planeswalkers you control." -- checked against Scryfall,
  -- 2026-09-01) names two of the three where Blazing Archon names one, so the
  -- pair of cards is what tells the `kinds` field from a hardcoded OfPlayer.
  --
  -- Both boards carry a Jace with loyalty on them, since a planeswalker at zero
  -- is a CR 704.5i casualty and the announcement would be about a board that
  -- cannot exist.
  Spec.it s "CR 506.3 the Vow bars bob's planeswalker too, where the Archon leaves it attackable" $ do
    vow <- S.printingOf s registry "Vow of Flight"
    archon <- S.printingOf s registry "Blazing Archon"
    jace <- S.printingOf s registry "Jace Beleren"
    piker <- S.printingOf s registry "Goblin Piker"
    let (vowed, mine, theirs) = S.combatBoardOf [piker] [vow, jace]
        (guarded, mineGuarded, theirsGuarded) = S.combatBoardOf [piker] [archon, jace]
    case (mine, theirs, mineGuarded, theirsGuarded) of
      ([pikerId], [vowId, jaceId], [otherPiker], [_, otherJace]) -> do
        let board = S.attach vowId pikerId (S.addCounter CounterKind.Loyalty 3 jaceId vowed)
            control = S.addCounter CounterKind.Loyalty 3 otherJace guarded
        Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(pikerId, AttackTarget.OfPlaneswalker jaceId)] board)) "CR 506.3: bob's planeswalker is off limits under the Vow"
        Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(otherPiker, AttackTarget.OfPlaneswalker otherJace)] control) "and attackable under the Archon, whose sentence names only the seat"
        Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(pikerId, AttackTarget.OfPlayer S.bob)] board)) "CR 508.1b: bob himself is off limits under the Vow"
        Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(otherPiker, AttackTarget.OfPlayer S.bob)] control)) "and under the Archon, which is the half the two cards share"
        -- The fixture pin: the Aura has to be ON the Piker for its affected set
        -- to reach it, and its +2/+2 is the only thing on either board that says
        -- so.
        Spec.assertEqWith s "the Vow really is attached, so the 2/1 Piker is a 4/3" (S.powerToughnessOf pikerId board) (Just (4, 3))
      _ -> Spec.assertFailure s "fixture should give alice a Piker and bob a Vow and a Jace on one board, an Archon and a Jace on the other"

-- CR 508.5a / 802.3a: a restriction judged against the WHOLE declaration --
-- "can't attack alone", and an unscoped "no more than N creatures can attack" --
-- whose gate names the defending player. The restriction applies to attacking
-- creatures, so the gate is read per creature, at the seat THAT creature is
-- announced against. Scryfall o:"attack alone unless" and o:"can attack each
-- combat unless", 2026-10-08, find only Pipsqueak, Rebel Strongarm, gated on
-- itself, so the producers are Synthetic Tidal Palisade ({3} Artifact,
-- "No more than one creature can attack each combat unless defending player
-- controls an Island.") and Synthetic Tidal Sentry ({1} Artifact Creature --
-- Construct 2/1, "This creature can't attack alone unless defending player
-- controls an Island.").
--
-- bob, the FIRST defending player in turn order, holds the only Island, so the
-- old reading -- the gate judged at that one seat -- lifted both restrictions for
-- every announcement.
perDefenderWholeRestrictionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
perDefenderWholeRestrictionSpec s registry = Spec.describe s "PerDefenderWholeRestriction" $ do
  let declaring g =
        g
          { GameState.turn =
              (GameState.turn g)
                { TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
                  TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.Type.defenders = [S.bob, S.carol]}
                }
          }
  Spec.it s "CR 508.5a the bound counts only the creatures attacking a defender without an Island" $ do
    palisade <- S.printingOf s registry "Synthetic Tidal Palisade"
    bears <- S.printingOf s registry "Grizzly Bears"
    island <- S.printingOf s registry "Island"
    let (gs, mine, _, _) = S.threePlayerCombat [palisade, bears, bears] [island] []
        board = declaring gs
    case mine of
      [_, first, second] -> do
        Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(first, AttackTarget.OfPlayer S.carol), (second, AttackTarget.OfPlayer S.carol)] board)) "two attacking carol, who controls no Island, is over the bound"
        Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(first, AttackTarget.OfPlayer S.bob), (second, AttackTarget.OfPlayer S.bob)] board) "two attacking bob, who controls the Island, is not bound at all"
        Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(first, AttackTarget.OfPlayer S.bob), (second, AttackTarget.OfPlayer S.carol)] board) "one at each seat counts one against the bound"
      _ -> Spec.assertFailure s "fixture should give alice a Palisade and two Bears"
  Spec.it s "CR 508.5a can't attack alone binds only a creature announced at a defender without an Island" $ do
    sentry <- S.printingOf s registry "Synthetic Tidal Sentry"
    bears <- S.printingOf s registry "Grizzly Bears"
    island <- S.printingOf s registry "Island"
    let (gs, mine, _, _) = S.threePlayerCombat [sentry, bears] [island] []
        board = declaring gs
    case mine of
      [sentryId, bearsId] -> do
        Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(sentryId, AttackTarget.OfPlayer S.carol)] board)) "the Sentry alone may not attack carol, who controls no Island"
        Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(sentryId, AttackTarget.OfPlayer S.bob)] board) "and alone may attack bob, who does"
        Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(sentryId, AttackTarget.OfPlayer S.carol), (bearsId, AttackTarget.OfPlayer S.carol)] board) "with a companion it may attack carol"
      _ -> Spec.assertFailure s "fixture should give alice a Sentry and a Bears"
  Spec.it s "CR 508.1d the maximum sends both Berserkers at the defender the bound does not count" $ do
    -- Berserkers of Blood Ridge attacks each combat if able. Both may attack,
    -- at bob, so the maximum is two and one Berserker alone falls short of it --
    -- which a search treating the gated bound as a bound on every seat would
    -- call the maximum.
    palisade <- S.printingOf s registry "Synthetic Tidal Palisade"
    berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
    island <- S.printingOf s registry "Island"
    let (gs, mine, _, _) = S.threePlayerCombat [palisade, berserkers, berserkers] [island] []
        board = declaring gs
    case mine of
      [_, first, second] -> do
        Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(first, AttackTarget.OfPlayer S.bob)] board)) "one Berserker alone obeys fewer requirements than the maximum"
        Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(first, AttackTarget.OfPlayer S.bob), (second, AttackTarget.OfPlayer S.carol)] board) "both attacking, one at each seat, obeys it"
      _ -> Spec.assertFailure s "fixture should give alice a Palisade and two Berserkers"

-- CR 508.1d under two CROSSING gated bounds (CR 508.5a / 802.3a). Synthetic Tidal
-- Palisade counts the attackers at a seat without an Island, Synthetic Ridge
-- Palisade ("No more than one creature can attack each combat unless defending
-- player controls a Mountain.") those at a seat without a Mountain. bob holds an
-- Island, carol a Mountain, dave neither, so Tidal counts {carol, dave} and Ridge
-- {bob, dave}: overlapping, neither inside the other.
--
-- Alluring Siren's resolved "attacks you if able" is stamped onto the store, one
-- per Siren: carol's names alice's first Piker, dave's her second. Obeying both
-- puts two announcements in Tidal's count, so the maximum is ONE. A search that
-- nests one bound inside the other overstates it as two, which no declaration
-- attains, and its witness then lets declining through.
crossingAttackBoundsSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
crossingAttackBoundsSpec s registry = Spec.describe s "CrossingAttackBounds" $ do
  Spec.it s "CR 508.1d one requirement is the maximum when the two bounds cross at dave" $ do
    tidal <- S.printingOf s registry "Synthetic Tidal Palisade"
    ridge <- S.printingOf s registry "Synthetic Ridge Palisade"
    piker <- S.printingOf s registry "Goblin Piker"
    siren <- S.printingOf s registry "Alluring Siren"
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    let g0 = withPermanents S.alice [tidal, ridge] S.fourPlayerGame
        (toCarol, g1) = S.addPermanent piker S.alice g0
        (toDave, g2) = S.addPermanent piker S.alice g1
        (carolSiren, g3) = S.addPermanent siren S.carol (withPermanents S.carol [mountain] (withPermanents S.bob [island] g2))
        (daveSiren, g4) = S.addPermanent siren S.dave g3
        lure sirenId pid lured g =
          let (ts, g') = Game.freshTimestamp g
              stored = ActiveAttackRequirement.MkActiveAttackRequirement sirenId pid ts Expiry.AtCleanup (RestrictedCreatures.Named lured) (Just (AttackTarget.OfPlayer pid))
           in g' {GameState.stored = (GameState.stored g') {StoredEffects.attackRequirements = stored : StoredEffects.attackRequirements (GameState.stored g')}}
        g5 = lure daveSiren S.dave toDave (lure carolSiren S.carol toCarol g4)
        board =
          g5
            { GameState.turn =
                (GameState.turn g5)
                  { TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
                    TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g5)) {Combat.Type.defenders = [S.bob, S.carol, S.dave]}
                  }
            }
    Spec.assertBool s (Combat.legalAttackDeclarationAs S.alice [(toDave, AttackTarget.OfPlayer S.dave)] board) "CR 508.1d: obeying dave's Siren alone obeys the maximum"
    Spec.assertBool s (not (Combat.legalAttackDeclarationAs S.alice [(toDave, AttackTarget.OfPlayer S.dave), (toCarol, AttackTarget.OfPlayer S.carol)] board)) "CR 508.1c: obeying both puts two under Tidal's bound"
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] board)) "and declining obeys fewer than the maximum"

-- Aim Netter en-Dal's one target slot at this permanent, PINNED by filtering
-- the offered set rather than built from the id: CR 115.1's pool of creatures
-- offers Recipient.ToCreature, and a hand-built Recipient.ToObject of the same permanent
-- is a different recipient that CR 608.2b's re-read drops silently. Filtering also
-- stops the answerer repairing a mutation by finding whatever is still legal.
namingTarget :: ObjectId.ObjectId -> Prompt.Prompt r -> r
namingTarget oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, offered) -> Set.filter ((== Just oid) . Recipient.objectOf) offered) sets
  _ -> S.identityAnswer p

-- CR 508.1c / 611.1 / 613.11: a stored ATTACKING restriction, which no printed
-- row can state for a creature whose source has left. Netter en-Dal's "{W}, {T}, Discard a card: Target creature
-- can't attack this turn" (checked against Scryfall) is the pool's printing; the
-- row lands in StoredEffects.attackProhibitions and
-- Parun.Engine.CombatRestriction.attackProhibited is what reads it.
--
-- THE PAIR: the same activation is made on every board here, for the same {W},
-- the same tap and the same discard, and the boards differ only in which creature
-- the one target slot named -- one of alice's two identical Pikers, or bob's,
-- whose attack the restriction has nothing to reach. A green control leg
-- therefore cannot come from an unpaid cost, an empty hand, or a board on which
-- nobody could have attacked.
storedAttackRestrictionSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
storedAttackRestrictionSpec s registry = Spec.describe s "StoredAttackRestriction" $ do
  -- CR 514.2 / 611.2a: "this turn" arms Expiry.AtCleanup, so the cleanup sweep
  -- drops the row and the creature attacks again. Through the sweep directly,
  -- which is the narrowest path that shows it.
  Spec.it s "CR 514.2 the restriction ends at cleanup" $ do
    (victim, _, _, resolved) <- netterResolved s registry (\v _ _ -> v)
    let swept = Expiry.dropAtCleanup resolved
    Spec.assertBool s (not (Combat.canAttack S.alice victim resolved)) "restricted on the turn it resolved"
    Spec.assertBool s (Combat.canAttack S.alice victim swept) "and attacking again once the turn's cleanup has run"
    Spec.assertEqWith s "with nothing left stored" (StoredEffects.attackProhibitions (GameState.stored swept)) []

-- Alice's Netter en-Dal, activated once and resolved, over a board of her two
-- identical Pikers and one of bob's. `pick` chooses which of the three the one
-- target slot names, and is the only thing the boards above differ in. The single
-- card in alice's hand is the discard the cost takes, and the one Plains is its
-- {W}.
netterResolved ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  (ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId) ->
  m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
netterResolved s registry pick = do
  netter <- S.printingOf s registry "Netter en-Dal"
  plains <- S.printingOf s registry "Plains"
  piker <- S.printingOf s registry "Goblin Piker"
  let (netterId, withNetter) = S.addPermanent netter S.alice (S.landsInPlay plains 1)
      (_, withCard) = S.addHandCard plains S.alice withNetter
      (victim, withVictim) = S.addPermanent piker S.alice withCard
      (twin, withTwin) = S.addPermanent piker S.alice withVictim
      (elsewhere, placed) = S.addPermanent piker S.bob withTwin
      board = mainPhaseFor placed
      abilities = Activatable.abilitiesFor netterId board
      resolved = activatingNetter netterId (pick victim twin elsewhere) board
  Spec.assertEqWith s "Netter en-Dal states exactly one activated ability" (length abilities) 1
  pure (victim, twin, elsewhere, resolved)

mainPhaseFor :: GameState.GameState -> GameState.GameState
mainPhaseFor gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = S.alice,
            TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.priority = Just S.alice
          }
    }

-- Netter en-Dal's one ability, activated and resolved with its target slot aimed
-- at `named`.
activatingNetter :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
activatingNetter netterId named board = case Activatable.abilitiesFor netterId board of
  [ability] -> S.runPure (namingTarget named) board (Activate.activateAbility S.alice netterId ability >> Stack.resolveTop)
  _ -> board

-- CR 508.1a's "they can't also be battles", the one clause of that rule no
-- printing could reach: nothing makes a permanent a creature and a battle at
-- once. Scryfall o:/battle in addition/ and o:/becomes a battle/ were both empty
-- and t:battle t:creature returned only Sieges matching on their creature BACK
-- face (2026-09-08), so synthetic producers state it. The declaration pair,
-- through data/cards/synthetic-besiege-the-front.json, is
-- data/scenarios/combat/cr-508-1a-a-creature-that-is-also-a-battle-is-not-offered-as-an-attacker.json
-- and its CR 509.1a blocking twin.
creatureBattleDeclarationSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
creatureBattleDeclarationSpec s registry = Spec.describe s "CreatureBattleDeclaration" $ do
  -- CR 506.3f, the put-onto-the-battlefield roads, which no printing reaches
  -- for the reason above: data/cards/synthetic-siege-muster.json is the
  -- producer. Its first two modes
  -- make the same tapped and attacking Soldier and differ only in its battle
  -- type. alice declares nothing, so CR 508.8's second clause alone keeps the
  -- declare blockers step: the plain Soldier keeps it and the creature-battle
  -- must not. The skip is the only observable, since CR 506.4 would pull an
  -- attacking creature-battle back out before it dealt any damage.
  Spec.it s "CR 506.3f a creature-battle put onto the battlefield attacking never attacks, so CR 508.8 skips blocks and damage" $ do
    let muster mode = do
          let mine =
                (S.battlefield S.alice [S.settled "first" "Plains", S.settled "second" "Plains"])
                  { Seat.hand = Seq.singleton (S.aliased "spell" (S.cardSetup "Synthetic Siege Muster"))
                  }
              setup = S.board (mine :| [S.playerSetup S.bob]) S.alice S.declareAttackers
              choices =
                Choices.none
                  { Choices.modes = Just (Seq.singleton (ModeIndex.MkModeIndex mode)),
                    Choices.manaSources = Seq.fromList [Just (S.aliasRef "first"), Just (S.aliasRef "second")]
                  }
              script = S.turn 1 [S.on S.declareAttackers S.alice (S.castAction (S.aliasRef "spell") choices)]
          S.play s registry setup script Engine.runStep
    plain <- muster 0
    battle <- muster 1
    let soldiers = Scenario.namedObjects Existence.Live (CardName.MkCardName (Text.pack "Soldier Token"))
    Spec.assertEqWith s "CR 508.8 the creature-battle attacked nothing, so the step after declare attackers is end of combat" (TurnRegisters.phase (GameState.turn battle)) S.endOfCombat
    Spec.assertEqWith s "CR 508.8 while the plain Soldier keeps the declare blockers step" (TurnRegisters.phase (GameState.turn plain)) S.declareBlockers
    Spec.assertEqWith s "and each mode really made one tapped Soldier, the second a creature that is a battle" (fmap (\gs -> fmap (\oid -> (fmap Object.tapped (Game.lookupObject oid gs), Projection.isCreatureOf oid gs, Projection.isBattleOf oid gs)) (soldiers gs)) [plain, battle]) [[(Just TapState.Tapped, True, False)], [(Just TapState.Tapped, True, True)]]

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Combat" $ do
  declareSpec s registry
  creatureBattleDeclarationSpec s registry
  defenderSpec s registry
  defendingPlayerSpec s registry
  attackMultiplePlayersSpec s registry
  evasionSpec s registry
  textChangedLandwalkSpec s registry
  menaceSpec s registry
  blockOfferSpec s registry
  attackOfferSpec s registry
  blockPermissionSpec s registry
  blockRequirementSpec s registry
  attackRequirementSpec s registry
  combatRestrictionSpec s registry
  storedAttackRestrictionSpec s registry
  conditionalCombatRestrictionSpec s registry
  defendingPlayerRestrictionSpec s registry
  aimedAttackRestrictionSpec s registry
  perDefenderWholeRestrictionSpec s registry
  crossingAttackBoundsSpec s registry
  controlChangeSicknessSpec s registry
  camouflageDivisionOrderSpec s registry
  ragingRiverPromptSpec s registry

-- Raging River {R}{R} Enchantment (Oracle text checked against
-- api.scryfall.com 2026-11-05): "Then, for each attacking creature you control,
-- choose "left" or "right."" Effect.ChooseGroup's `about`: each Prompt.ChoosePile
-- names the attacker it is asked for, not Raging River.
ragingRiverPromptSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
ragingRiverPromptSpec s registry =
  let told :: Prompt.Prompt r -> State.State [ObjectId.ObjectId] r
      told p = case p of
        Prompt.DeclareAttackers _ _ candidates -> pure candidates
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.IntoPile candidates _ _ -> pure (Set.fromList (take 1 candidates))
        Prompt.ChoosePile _ _ subject piles _ -> do
          State.modify' (<> [subject])
          pure (NonEmpty.head piles)
        _ -> pure (S.identityAnswer p)
   in Spec.describe s "RagingRiver"
        . Spec.it s "CR 700.3 each label is asked naming the attacker it is for"
        $ do
          river <- S.printingOf s registry "Raging River"
          bears <- S.printingOf s registry "Grizzly Bears"
          giant <- S.printingOf s registry "Hill Giant"
          ogre <- S.printingOf s registry "Gray Ogre"
          elves <- S.printingOf s registry "Llanowar Elves"
          let (board, ours, _) = S.combatBoardOf [bears, giant] [ogre, elves]
              (_, gs) = S.addPermanent river S.alice board
              asked = State.execState (Engine.runGame told gs (Combat.declareAttackers S.manaPerformer S.alice >> Engine.priorityLoop)) []
          Spec.assertEqWith s "one pile prompt per attacker, each naming it" (List.sort asked) (List.sort ours)

-- CR 101.4 / 802.4 / Camouflage: at three seats, every defending player's
-- creatures are divided, in APNAP order, before any pile is assigned at random
-- or any blocker declared. Recorded by prompt rather than by outcome: a
-- scenario keys its answers by prompt kind, so it cannot see this order.
camouflageDivisionOrderSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
camouflageDivisionOrderSpec s registry =
  Spec.it s "CR 101.4 Camouflage asks every defending player to divide before any pile is assigned" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    giant <- S.printingOf s registry "Hill Giant"
    elves <- S.printingOf s registry "Llanowar Elves"
    let (gs0, mine, _, _) = S.threePlayerCombat [bears, bears, bears] [giant] [elves]
        -- Two attackers on bob, so his piles' assignment draws at random; one
        -- on carol.
        target :: ObjectId.ObjectId -> PlayerId.PlayerId
        target oid = if List.elem oid (take 2 mine) then S.bob else S.carol
        plan :: Prompt.Prompt r -> r
        plan p = case p of
          Prompt.ChooseAttackTarget _ _ attacker options -> Maybe.fromMaybe (NonEmpty.head options) (List.find (== AttackTarget.OfPlayer (target attacker)) (NonEmpty.toList options))
          Prompt.DividePiles _ _ creatures _ -> [Set.fromList creatures]
          _ -> S.aggressiveAnswer p
        atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) plan gs0
        piled = S.addPlayerEffect Expiry.AtCleanup (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)) PlayerEffect.BlocksFromPiles S.alice atBlockers
        recording :: Prompt.Prompt r -> State.State [Text.Text] r
        recording p = do
          State.modify' (<> [Scenario.Prompt.kindOf p <> foldMap (Text.pack . (' ' :) . show) (dividing p)])
          pure (plan p)
        dividing :: Prompt.Prompt r -> Maybe PlayerId.PlayerId
        dividing p = case p of
          Prompt.DividePiles _ who _ _ -> Just who
          _ -> Nothing
        asked = State.execState (Engine.runGame recording piled (Combat.declareBlockers S.manaPerformer)) []
    Spec.assertEqWith
      s
      "bob and carol divide, in APNAP order, before bob's piles are drawn"
      (filter (\kind -> List.any (\x -> Text.isPrefixOf x kind) [Text.pack "DividePiles", Text.pack "RandomObject", Text.pack "DeclareBlockers"]) asked)
      [Text.pack ("DividePiles " <> show S.bob), Text.pack ("DividePiles " <> show S.carol), Text.pack "RandomObject"]
