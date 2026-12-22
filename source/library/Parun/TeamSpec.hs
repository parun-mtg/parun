{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: CR 102.3's teammates, CR 804's deploy creatures option
-- (Parun.Engine.Deploy) and CR 808's Team vs. Team variant --
-- Parun.Types.Teams, the Parun.Types.GameSettings field that carries them, and the
-- readers that answer "who are my opponents", one case each: Parun.Engine.Combat's
-- attackableOpponents (CR 506.2a), Parun.Engine.Resolve's playerRefPlayers
-- (PlayerRef.Relative Opponent), Parun.Engine.Target's slot filter (the
-- Filter.IsPlayer atom, which reads Parun.Engine.Filter's Context), Parun.Engine's
-- PlayerEffect.inScope (PlayerScope.Related Opponent), Parun.Engine.Replacement's
-- matchesZoneOwner (CR 400.3's owner, for a zone-change redirect) and
-- matchesController (CR 102.4's "your team", for a counter replacement), and
-- Parun.Engine.Count's playersFor (the same PlayerRef under a Count).
-- The card cases (Leyline of Sanctity, Leyline of the Void, Pir, Khabál Ghoul,
-- Norn's Decree, Curse of Vitality, Undercity) are scenarios in data/scenarios/team/.
-- Parun.BattleSpec holds the seventh, CR 310.12a's protector candidates, beside
-- its siblings.
--
-- FOUR SEATS IN TWO TEAMS throughout, which is the smallest board on which CR
-- 102.3 and CR 806.1 disagree: at three seats in two teams a player has one
-- teammate and one opponent, so "every other player" and "every player not on my
-- team" differ by one seat and a reading that answered the WRONG one seat looks
-- like a reading that answered none. Four seats leave alice two opponents and one
-- teammate, so the count, the poison counters and the attack all separate three
-- readings: CR 102.3's, CR 806.1's free-for-all, and one that names nobody.
-- CR 808.4's odd case is the exception, needing three seats a team.
--
-- The teams are CR 808.2's -- each team sits together, so turn order
-- [alice, bob, carol, dave] puts alice's teammate bob in the seat a free-for-all
-- reading reaches FIRST. That is deliberate: a defective reading takes bob before
-- it takes anybody else, so no case here can pass by stopping early.
--
-- CR 808.3a needs nothing from these boards: the attack multiple players option
-- is already the one in use by default (Parun.Types.GameSettings.attackOption),
-- which is why the combat case can read the whole defending group.
module Parun.TeamSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mulligan as Mulligan
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.TurnSpec as TurnSpec
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.Object as Object
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Source as Source
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 808.1 / CR 808.2: alice and bob against carol and dave, each team in
-- adjacent seats of the turn order [alice, bob, carol, dave].
twoTeams :: GameState.GameState -> GameState.GameState
twoTeams = S.inTeams [[S.alice, S.bob], [S.carol, S.dave]]

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Teams" $ do
  -- CR 506.2a with CR 102.3: the attacking player's opponents are the defending
  -- players, and a teammate is not one of them.
  --
  -- TWO DECLARATIONS on ONE board, differing only in whom the Piker is announced
  -- as attacking, so the negative cannot pass for want of a legal attacker: the
  -- positive proves the same creature, on the same board, may attack an opponent.
  Spec.it s "CR 102.3 a creature cannot attack its controller's teammate" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (mine, staged) = S.addPermanent piker S.alice (twoTeams S.fourPlayerGame)
        board =
          staged
            { GameState.turn =
                (GameState.turn staged)
                  { TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.Combat CombatStep.BeginningOfCombat,
                    TurnRegisters.remaining =
                      Seq.fromList
                        [ Phase.Combat CombatStep.DeclareAttackers,
                          Phase.Combat CombatStep.DeclareBlockers,
                          Phase.Combat CombatStep.CombatDamage,
                          Phase.Combat CombatStep.EndOfCombat,
                          Phase.PostcombatMain,
                          Phase.Ending EndingStep.EndStep,
                          Phase.Ending EndingStep.Cleanup
                        ]
                  }
            }
        settled = S.runPure S.identityAnswer board (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat))
    Spec.assertBool
      s
      (not (Combat.legalAttackDeclarationAs S.alice [(mine, AttackTarget.OfPlayer S.bob)] settled))
      "CR 102.3 alice's creature may not attack her teammate bob"
    Spec.assertBool
      s
      (Combat.legalAttackDeclarationAs S.alice [(mine, AttackTarget.OfPlayer S.carol)] settled)
      "CR 102.3 the same creature may attack her opponent carol"
    -- CR 802.2 as the proxy behind both: the defending players are exactly the
    -- other team, in APNAP order.
    Spec.assertEqWith
      s
      "CR 802.2 the defending players are the other team"
      (Combat.Type.defenders (TurnRegisters.combat (GameState.turn settled)))
      [S.carol, S.dave]
  -- CR 808.4 through the whole of Setup.newGame, every draw answered with its
  -- second candidate. Three a side: each team's center seat is offered.
  Spec.it s "CR 808.4 a randomly chosen team's center seat goes first" $ do
    forest <- S.printingOf s registry "Forest"
    let erin = PlayerId.MkPlayerId 4
        frank = PlayerId.MkPlayerId 5
        seats = S.alice :| [S.bob, S.carol, S.dave, erin, frank]
        board = S.inTeams [[S.alice, S.bob, S.carol], [S.dave, erin, frank]] (Setup.emptyGame seats)
        (started, drawnFrom) = startWith forest board
    Spec.assertEqWith s "CR 808.4 erin goes first, turn order to her left" (TurnRegisters.activePlayer (GameState.turn started), GameState.seating started) (erin, [erin, frank, S.alice, S.bob, S.carol, S.dave])
    Spec.assertEqWith s "the draw was among the center seats" drawnFrom [[S.bob, erin]]
  -- CR 808.4's even case, on a team that wraps the turn order: dave and alice
  -- sit together, alice on dave's left, so alice is left of their midpoint.
  Spec.it s "CR 808.4 an even team's player left of its midpoint goes first" $ do
    forest <- S.printingOf s registry "Forest"
    let (started, drawnFrom) = startWith forest (daveAliceTeams S.fourPlayerGame)
    Spec.assertEqWith s "CR 808.4 carol goes first, turn order to her left" (TurnRegisters.activePlayer (GameState.turn started), GameState.seating started) (S.carol, [S.carol, S.dave, S.alice, S.bob])
    Spec.assertEqWith s "the draw was among alice and carol" drawnFrom [[S.alice, S.carol]]
  -- CR 810 and CR 811 keep CR 103.1's determination. Each board is paired with
  -- the same teams without the variant, which CR 808.4 rotates.
  Spec.it s "CR 808.4 does not apply to Two-Headed Giant or Alternating Teams" $ do
    forest <- S.printingOf s registry "Forest"
    let giant gs = gs {GameState.match = (GameState.match gs) {MatchScope.settings = (MatchScope.settings (GameState.match gs)) {GameSettings.twoHeadedGiant = True}}}
        alternating gs = gs {GameState.match = (GameState.match gs) {MatchScope.settings = (MatchScope.settings (GameState.match gs)) {GameSettings.alternatingTeams = True}}}
        interleaved = S.inTeams [[S.alice, S.carol], [S.bob, S.dave]] S.fourPlayerGame
        orderOf = GameState.seating . fst . startWith forest
    Spec.assertEqWith s "CR 810 the caller's order stands" (orderOf (giant (twoTeams S.fourPlayerGame))) [S.alice, S.bob, S.carol, S.dave]
    Spec.assertEqWith s "without it dave's team's draw rotates" (orderOf (twoTeams S.fourPlayerGame)) [S.dave, S.alice, S.bob, S.carol]
    Spec.assertEqWith s "CR 811 the caller's order stands" (orderOf (alternating interleaved)) [S.alice, S.bob, S.carol, S.dave]
    Spec.assertEqWith s "without it the interleaved teams' draw rotates" (orderOf interleaved) [S.dave, S.alice, S.bob, S.carol]
  sharedTurnsSpec s registry

-- CR 805.1: twoTeams with the shared team turns option on.
sharedTurns :: GameState.GameState -> GameState.GameState
sharedTurns gs = gs {GameState.match = (GameState.match gs) {MatchScope.settings = (MatchScope.settings (GameState.match gs)) {GameSettings.sharedTeamTurns = True}}}

-- CR 805.4's shared team turns. Every case is a PAIR of boards differing only in
-- the option: twoTeams with it and twoTeams without, so a case cannot pass for
-- the teams alone.
sharedTurnsSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
sharedTurnsSpec s registry = Spec.describe s "SharedTeamTurns" $ do
  -- Each library holds cards enough for the turns run, so CR 704.5b ends nothing.
  let stockedWith island option =
        let teamed = option (twoTeams S.fourPlayerGame)
            stockOne gs pid = Foldable.foldl' (\g _ -> snd (S.addLibraryCard island pid g)) gs [1 :: Int .. 4]
         in Foldable.foldl' stockOne teamed [S.alice, S.bob, S.carol, S.dave]
      takers n gs =
        if n <= (0 :: Int)
          then []
          else
            let next = fst (TurnSpec.runTurn S.identityAnswer gs)
             in TurnRegisters.activePlayer (GameState.turn next) : takers (n - 1) next
  -- CR 805.4: the turn passes team to team, so bob's seat is passed over after
  -- alice's turn and dave's after carol's.
  Spec.it s "CR 805.4 each team takes turns rather than each player" $ do
    island <- S.printingOf s registry "Island"
    Spec.assertEqWith s "carol's team, then alice's, then carol's" (takers 3 (stockedWith island sharedTurns)) [S.carol, S.alice, S.carol]
    Spec.assertEqWith s "without the option every seat takes one" (takers 3 (stockedWith island id)) [S.bob, S.carol, S.dave]
  -- CR 805.7 / 805.2: the active team's triggers are one set, ordered by its
  -- primary player, interleaved; the nonactive team's go on after. Dave and alice
  -- are a team whose seats wrap the turn order [alice, bob, carol, dave], so dave
  -- is its rightmost seat and primary while alice is the active player, and a
  -- plain turn-order rotation from alice would put bob between them.
  --
  -- Soul Warden, {W} Creature: "Whenever another creature enters, you gain 1
  -- life." Two are alice's and one each is dave's and bob's; a Goblin Piker
  -- entering triggers all four.
  Spec.it s "CR 805.7 the primary player orders the whole team's triggers" $ do
    warden <- S.printingOf s registry "Soul Warden"
    piker <- S.printingOf s registry "Goblin Piker"
    let run option =
          let teamed = option (S.inTeams [[S.dave, S.alice], [S.bob, S.carol]] S.fourPlayerGame)
              (first, g1) = S.addPermanent warden S.alice teamed
              (second, g2) = S.addPermanent warden S.alice g1
              (daves, g3) = S.addPermanent warden S.dave g2
              (bobs, g4) = S.addPermanent warden S.bob g3
              (entrant, g5) = S.addPermanent piker S.carol g4
              entered = ZoneChange.MkZoneChange entrant entrant Zone.Stack Zone.Battlefield
              began = S.withEvents [GameEvent.Moved (Moved.moved entered (Projection.project entrant g5))] g5
              -- Dave's between alice's two, which only one choice over all
              -- three can reach.
              wanted = fmap TriggerSource.OfObject [first, daves, second]
              interleave :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
              interleave p = case p of
                Prompt.OrderTriggers _ pid entries -> do
                  State.modify' (<> [pid])
                  pure
                    ( do
                        source <- wanted
                        (i, entry) <- zip [0 ..] entries
                        Monad.guard (TriggerEntry.source entry == source)
                        pure i
                    )
                _ -> pure (S.identityAnswer p)
              ((_, placed), asked) = State.runState (Engine.runGame interleave began (Engine.placePendingTriggers [])) []
              sourceOf oid = case fmap Object.source (Game.lookupObject oid placed) of
                Just (Source.OfTrigger triggered) -> Just (TriggeredAbilitySource.source triggered)
                _ -> Nothing
           in (asked, fmap sourceOf (TurnRegisters.stack (GameState.turn placed)), (first, second, daves, bobs))
        (sharedAsked, sharedStack, (a1, a2, d, b)) = run sharedTurns
        (aloneAsked, aloneStack, _) = run id
    Spec.assertEqWith s "CR 805.7 dave's trigger sits between alice's, under bob's" sharedStack (fmap Just [b, a2, d, a1])
    Spec.assertEqWith s "CR 805.2 dave, the primary player, was asked" sharedAsked [S.dave]
    Spec.assertEqWith s "without the option alice orders her own two and dave's goes on last" aloneStack (fmap Just [d, b, a2, a1])
    Spec.assertEqWith s "and alice is the one asked" aloneAsked [S.alice]
  -- CR 805.3a: the starting team declares its mulligans first, then the other
  -- team. Alice starts, and her teammate dave's seat wraps the turn order, so a
  -- plain turn-order walk would ask bob and carol before him.
  Spec.it s "CR 805.3a the starting team declares its mulligans first" $ do
    island <- S.printingOf s registry "Island"
    let keeping :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
        keeping p = case p of
          Prompt.DeclareMulligan _ pid _ -> State.modify' (<> [pid]) >> pure MulliganDecision.Keep
          _ -> pure (S.identityAnswer p)
        seats = [S.alice, S.bob, S.carol, S.dave]
        run option =
          let teamed = option (S.inTeams [[S.dave, S.alice], [S.bob, S.carol]] S.fourPlayerGame)
              stockOne gs pid = Foldable.foldl' (\g _ -> snd (S.addLibraryCard island pid g)) gs [1 :: Int .. 8]
              board = Foldable.foldl' stockOne teamed seats
           in State.execState (Engine.runGame keeping board (Mulligan.openingHands S.performer seats)) []
    Spec.assertEqWith s "CR 805.3a alice and dave, then bob and carol" (run sharedTurns) [S.alice, S.dave, S.bob, S.carol]
    Spec.assertEqWith s "without the option each seat in turn order" (run id) seats
  -- CR 805.3b / 103.6c: the starting team takes its opening-hand actions in the
  -- order it likes, dave (the primary player, CR 805.2) naming it. A Synthetic
  -- Lone Leyline begins the game on the battlefield only while none is there,
  -- so the teammate named first is the one whose card does.
  Spec.it s "CR 805.3b the starting team names which teammate takes opening-hand actions first" $ do
    island <- S.printingOf s registry "Island"
    leyline <- S.printingOf s registry "Synthetic Lone Leyline"
    let seats = [S.alice, S.bob, S.carol, S.dave]
        run option first =
          let teamed = option (S.inTeams [[S.dave, S.alice], [S.bob, S.carol]] S.fourPlayerGame)
              stockOne gs pid =
                let cards = (if pid == S.alice || pid == S.dave then (leyline :) else (island :)) (replicate 6 island)
                 in Foldable.foldl' (\g card -> snd (S.addLibraryCard card pid g)) gs cards
              board = Foldable.foldl' stockOne teamed seats
              answer :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
              answer p = case p of
                Prompt.DeclareMulligan {} -> pure MulliganDecision.Keep
                Prompt.ChooseActivePlayer _ pid _ -> State.modify' (<> [pid]) >> pure first
                Prompt.OpeningHandAction _ _ candidates -> pure (Maybe.listToMaybe candidates)
                _ -> pure (S.identityAnswer p)
              ((_, after), asked) = State.runState (Engine.runGame answer board (Mulligan.openingHands S.performer seats)) []
              onBattlefield pid = Foldable.length (Game.zoneMembers Zone.Battlefield pid after)
           in (onBattlefield S.alice, onBattlefield S.dave, asked)
    Spec.assertEqWith s "CR 805.3b dave names himself, and his leyline begins on the battlefield" (run sharedTurns S.dave) (0, 1, [S.dave])
    Spec.assertEqWith s "naming alice puts hers there instead" (run sharedTurns S.alice) (1, 0, [S.dave])
    Spec.assertEqWith s "without the option alice acts first, unasked" (run id S.dave) (1, 0, [])
  -- CR 803.1a / 803.1b: left and right are SEATS, which CR 805.6's team-grouped
  -- APNAP order does not preserve. Dave and alice's team wraps the turn order
  -- [alice, bob, carol, dave], so alice's right-hand seat is her teammate dave
  -- and she may attack nobody, while her left is bob.
  Spec.it s "CR 803.1b attack right reads the seat, not the team order" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let run option =
          let teamed = sharedTurns (S.inTeams [[S.dave, S.alice], [S.bob, S.carol]] S.fourPlayerGame)
              (mine, staged) = S.addPermanent piker S.alice teamed {GameState.match = (GameState.match teamed) {MatchScope.settings = (MatchScope.settings (GameState.match teamed)) {GameSettings.attackOption = Just option}}}
              board =
                staged
                  { GameState.turn =
                      (GameState.turn staged)
                        { TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.phase = Phase.Combat CombatStep.BeginningOfCombat,
                          TurnRegisters.remaining = Seq.fromList (drop 5 Turn.allPhases)
                        }
                  }
              settled = S.runPure S.identityAnswer board (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat))
           in fmap (\pid -> Combat.legalAttackDeclarationAs S.alice [(mine, AttackTarget.OfPlayer pid)] settled) [S.bob, S.carol]
    Spec.assertEqWith s "CR 803.1b attacking right, neither bob nor carol" (run AttackOption.Rightward) [False, False]
    Spec.assertEqWith s "CR 803.1a attacking left, bob only" (run AttackOption.Leftward) [True, False]

-- Dave and alice against bob and carol, alice's turn. Their team wraps the turn
-- order, so dave is its primary player (CR 805.2) while alice is the turn's seat.
daveAliceTeams :: GameState.GameState -> GameState.GameState
daveAliceTeams = S.inTeams [[S.dave, S.alice], [S.bob, S.carol]]

-- Setup.newGame over `board`, twenty Forests a seat, answering every
-- Prompt.RandomFirstPlayer with its second candidate and recording each
-- candidate list; everything else is S.identityAnswer's.
startWith :: Printing.Printing -> GameState.GameState -> (GameState.GameState, [[PlayerId.PlayerId]])
startWith forest board =
  let deck = Deck.fromCards (Map.singleton forest 20)
      matchup = fmap (\pid -> (pid, deck)) (Maybe.fromMaybe (S.alice :| []) (NonEmpty.nonEmpty (GameState.seating board)))
      secondDrawn :: Prompt.Prompt r -> State.State [[PlayerId.PlayerId]] r
      secondDrawn p = case p of
        Prompt.RandomFirstPlayer candidates -> do
          State.modify' (<> [NonEmpty.toList candidates])
          pure (Maybe.fromMaybe (NonEmpty.head candidates) (Maybe.listToMaybe (NonEmpty.tail candidates)))
        _ -> pure (S.identityAnswer p)
      ((_, started), drawnFrom) = State.runState (Engine.runGame secondDrawn board (Setup.newGame S.performer matchup)) []
   in (started, drawnFrom)
