{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Initiative (CR 727, the initiative), the GameState field it
-- writes, Parun.Engine.Resolve's Effect.TakeTheInitiative arm and the CR 727.4
-- clause Parun.Engine.Departure runs.
--
-- The cases a real combat or concession reaches are scenarios under
-- data/scenarios/initiative. These stay in Haskell: each hand-writes a combat
-- damage event from a creature whose controller is not the active player, and
-- no scenario move deals combat damage from a non-attacking player's creature
-- (CR 508.1a: only the active player's creatures attack).
--
-- Gameplay-level throughout: the designation is taken by resolving Aarakocra
-- Sneak's entry trigger, and every venture CR 727.2 causes is read off the
-- dungeon card in the command zone and its venture marker (CR 309.4a) rather than
-- by calling Parun.Engine.Dungeon directly.
module Parun.InitiativeSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Dungeon as Dungeon
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- The dungeon cards a player owns in the command zone, by name (CR 309.3). What
-- "did this player venture?" is read through, since entering a dungeon is the
-- first thing a venture does for a player who owns none.
dungeonNamesOf :: PlayerId.PlayerId -> GameState.GameState -> [String]
dungeonNamesOf pid gs =
  List.sort
    ( Maybe.mapMaybe
        (\oid -> fmap (show . CardName.unwrap . Face.name) (Game.faceOf oid gs))
        (filter (\x -> Dungeon.isDungeon x gs) (Game.zoneMembers Zone.Command pid gs))
    )

-- The room this player's venture marker is on (CR 309.4), or Nothing when they
-- own no dungeon in the command zone. What "did this player venture AGAIN?" is
-- read through.
markerOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe RoomIndex.RoomIndex
markerOf pid gs = Dungeon.inDungeon pid gs >>= \oid -> Game.lookupObject oid gs >>= Object.ventureRoom

-- The players CR 727.1's event says took the initiative, in order -- so a case
-- can assert both who took it and that nothing else was recorded. CR 727.5's
-- re-take is exactly a second entry here with one designation on the board.
takings :: GameState.GameState -> [PlayerId.PlayerId]
takings gs =
  let took event = case event of
        GameEvent.TookInitiative pid -> Just pid
        _ -> Nothing
   in Maybe.mapMaybe took (S.eventsOf gs)

-- Answers everything an entry trigger, a venture and Undercity's rooms raise:
-- take every target offered, and run Secret Entrance's search to completion so
-- the topmost room's printed effect is observable in a hand. Prompt.ChooseRoom
-- falls through to S.identityAnswer, which takes the FIRST arrow.
answering :: Prompt.Prompt r -> r
answering p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(n, cands) -> Set.fromList (take (Natural.toIntSaturating n) (Set.toList cands))) sets
  Prompt.ChooseSearchZones _ _ zones -> zones
  Prompt.Search _ _ candidates count -> take (Natural.toIntSaturating count) candidates
  _ -> S.identityAnswer p

-- Settle, then resolve the whole stack, settling between each resolution so an
-- ability that triggered on the resolution before it is placed and resolved too
-- -- which is the whole of CR 727.2's chain: the take, then the venture it
-- causes. Bounded, so a bug that kept the stack full fails the case rather than
-- hanging it.
resolveAll :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
resolveAll answer gs0 =
  let go n gs
        | n <= 0 = gs
        | Foldable.null (TurnRegisters.stack (GameState.turn gs)) = gs
        | otherwise = go (n - 1) (S.runPure answer gs (Stack.resolveTop >> Engine.settleForPriority))
   in go (20 :: Int) (S.runPure answer gs0 Engine.settleForPriority)

-- Every named player owns Undercity outside the game (CR 309.2), which is what
-- CR 701.49d's "venture into Undercity" needs to find. Interned ONCE, so every
-- owner names the same printing.
owningUndercity :: Printing.Printing -> [PlayerId.PlayerId] -> GameState.GameState -> GameState.GameState
owningUndercity undercity owners gs =
  let (dungeonId, g1) = Game.intern undercity gs
      own p = p {Player.dungeons = Set.singleton dungeonId}
   in g1 {GameState.players = Foldable.foldl' (flip (Map.adjust own)) (GameState.players g1) owners}

-- Three seats, every one of them owning Undercity, alice's library stocked with
-- Islands for Secret Entrance to search, and a Goblin Piker apiece for bob and
-- carol -- carol being the control seat no case should ever touch.
board :: Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
board island piker undercity =
  let stocked = Foldable.foldl' (\g _ -> snd (S.addLibraryCard island S.alice g)) (Setup.emptyGame S.threePlayers) [1 .. (3 :: Int)]
      (bobs, g1) = S.addPermanent piker S.bob stocked
      (carols, g2) = S.addPermanent piker S.carol g1
   in (bobs, carols, owningUndercity undercity [S.alice, S.bob, S.carol] g2)

-- CR 727.2: one creature's combat damage to the player who has the initiative.
-- Driven by the damage EVENT rather than by a full combat, Parun.EventTriggerSpec's
-- monarch group's posture one rule over.
combatDamageTo :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameEvent.GameEvent
combatDamageTo holder damager =
  GameEvent.DamageDealt (DamageEvent.MkDamageEvent damager (Recipient.ToPlayer holder) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Combat False)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Initiative" $ do
  -- CR 727.2 makes the hand-off "controlled by the player who had the initiative
  -- at the time the abilities triggered", so when the damage that triggers it
  -- also kills the holder, CR 800.4d keeps it off the stack and CR 727.4 alone
  -- moves the initiative -- to the ACTIVE player, not the damager's controller.
  -- The Court of Grace ruling says the same of the monarch's twin; #3148 claimed
  -- the opposite.
  --
  -- Three seats with the damager's controller NOT the active player is the only
  -- board where the two readings differ, and no real combat reaches it (CR
  -- 508.1a: only the active player's creatures attack; CR 506.4: a controller
  -- change removes a creature from combat), so the damage is `combatDamageTo`'s
  -- hand-written event and bob's life total is written down by hand at what the
  -- 2 it records would have left him with.
  Spec.it s "CR 727.4/800.4d lethal combat damage to the holder hands the initiative to the active player, not the damager's controller" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    undercity <- S.printingOf s registry "Undercity"
    let (_, carols, base) = board island piker undercity
        held = S.withInitiative S.bob base
        dying = held {GameState.players = Map.adjust (\p -> p {Player.life = -1}) S.bob (GameState.players held)}
        after = resolveAll answering (S.withEvents [combatDamageTo S.bob carols] dying)
    Spec.assertEqWith s "bob held the initiative going in" (GameState.initiative held) (Just S.bob)
    Spec.assertEqWith s "alice is the active player, and carol's Piker dealt the damage" (TurnRegisters.activePlayer (GameState.turn held), Projection.controllerOf carols held) (S.alice, Just S.carol)
    -- The rule: CR 727.4's hand-off is the only take.
    Spec.assertEqWith s "CR 727.4 alice, the active player, has the initiative" (GameState.initiative after) (Just S.alice)
    Spec.assertEqWith s "CR 800.4d exactly one take was recorded, the hand-off's, naming her" (takings after) [S.alice]
    -- CR 727.4 says alice TAKES the initiative, so CR 727.2's third ability
    -- ventures her; the departed bob and the untouched carol venture nowhere.
    Spec.assertEqWith s "CR 727.2/701.49d and, having taken it, she entered Undercity" (dungeonNamesOf S.alice after) ["\"Undercity\""]
    Spec.assertEqWith s "carol, whose Piker dealt the damage, ventured into nothing" (dungeonNamesOf S.carol after) []
    Spec.assertEqWith s "CR 704.5a bob lost the game" (Game.stillPlaying after) [S.alice, S.carol]
    Spec.assertEqWith s "the stack is empty, so nothing is still pending" (TurnRegisters.stack (GameState.turn after)) []

  -- CR 727.2's grouping is by CONTROLLER, so two players' creatures connecting in
  -- ONE damage step are TWO triggers, both controlled by the holder (CR 727.2's
  -- "the player who had the initiative at the time the abilities triggered"). CR
  -- 603.3b lets her order her own two, and the stack resolves them last-first, so
  -- the take recorded LAST is the one that stands.
  --
  -- The case above the previous one -- two of ONE player's creatures -- is the
  -- paired control: same shape, one controller, one trigger.
  Spec.it s "CR 727.2 two players' creatures connecting in one step are two takes, and the last one stands" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    undercity <- S.printingOf s registry "Undercity"
    sneak <- S.printingOf s registry "Aarakocra Sneak"
    let (bobs, carols, base) = board island piker undercity
        (_, entering) = S.entersWithTrigger sneak S.alice base
        hers = resolveAll answering entering
        after = resolveAll answering (S.withGroupedEvents [[combatDamageTo S.alice bobs, combatDamageTo S.alice carols]] hers)
    -- The rule, read at gameplay level: BOTH opponents ventured, so both triggers
    -- resolved. A grouping that collapsed the two controllers into one leaves
    -- whichever of them lost the race in no dungeon at all.
    Spec.assertEqWith s "CR 701.49d bob and carol each entered Undercity" (dungeonNamesOf S.bob after, dungeonNamesOf S.carol after) (["\"Undercity\""], ["\"Undercity\""])
    Spec.assertEqWith s "CR 727.2 two takes were recorded, one per controller" (List.sort (takings after)) [S.bob, S.carol]
    -- CR 727.3: one designation, and it is the LAST take's -- the two abilities
    -- resolve one after the other and the second hand-off moves it again.
    Spec.assertEqWith s "CR 727.3 the designation is the last take's" (GameState.initiative after) (Maybe.listToMaybe (reverse (takings after)))
    Spec.assertEqWith s "alice's own marker did not move" (markerOf S.alice after) (Just RoomIndex.topmost)

  -- CR 510.4 / CR 727.2: a first-strike damage step and the regular one are TWO
  -- batches, and each ends in a settle -- so the hand-off from the first has
  -- already resolved when the second is scanned, and the second is asked about the
  -- NEW holder. Two batches, two takes.
  --
  -- The paired control is the same two damage events delivered in ONE batch, where
  -- carol's creature hits a bob who does not yet have the initiative and triggers
  -- nothing. The boards differ in nothing but the batching.
  Spec.it s "CR 727.2 two damage batches are two takes, where the same two hits in one batch are one" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    undercity <- S.printingOf s registry "Undercity"
    sneak <- S.printingOf s registry "Aarakocra Sneak"
    let (bobs, carols, base) = board island piker undercity
        (_, entering) = S.entersWithTrigger sneak S.alice base
        hers = resolveAll answering entering
        firstStrike = resolveAll answering (S.withEvents [combatDamageTo S.alice bobs] hers)
        regular = resolveAll answering (S.withEvents [combatDamageTo S.bob carols] firstStrike)
        fused = resolveAll answering (S.withGroupedEvents [[combatDamageTo S.alice bobs, combatDamageTo S.bob carols]] hers)
    Spec.assertEqWith s "the first batch handed it to bob" (GameState.initiative firstStrike) (Just S.bob)
    Spec.assertEqWith s "CR 727.2 the second batch, asked about the new holder, handed it to carol" (GameState.initiative regular) (Just S.carol)
    Spec.assertEqWith s "CR 701.49d so carol ventured too" (dungeonNamesOf S.carol regular) ["\"Undercity\""]
    Spec.assertEqWith s "and the second batch recorded her take" (takings regular) [S.carol]
    -- The control: in ONE batch carol's hit lands on a bob who is still not the
    -- holder, so only bob's take is recorded and carol ventures into nothing.
    Spec.assertEqWith s "CR 727.2 fused into one batch it is bob's take alone" (takings fused) [S.bob]
    Spec.assertEqWith s "and carol, who hit a bob without the initiative, ventured into nothing" (dungeonNamesOf S.carol fused) []
