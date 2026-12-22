{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Departure: who is still in the game, and the CR 104.2a/104.3
-- consequences of leaving it.
module Parun.DepartureSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Sba as Sba
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Int as Int
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.Result as Result
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

statusOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe Status.Status
statusOf pid gs = fmap Player.status (Map.lookup pid (GameState.players gs))

-- The players CR 726.1's event says were crowned, in order -- so a CR 726.4 case
-- can assert both who took the crown and that nothing else was recorded.
crownings :: GameState.GameState -> [PlayerId.PlayerId]
crownings gs = Maybe.mapMaybe crownedIn (S.eventsOf gs)

crownedIn :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
crownedIn event = case event of
  GameEvent.BecameMonarch (Crowned.MkCrowned Crown.Monarch pid) -> Just pid
  _ -> Nothing

-- CR 603.6a: one permanent already on the battlefield having its entry gathered
-- and its trigger resolved. What the CR 726.4 eligibility case below builds
-- its board out of, Jared Carthalion's ETB being the only way to get a
-- restricted player.
entersResolved :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
entersResolved oid gs =
  let entered = ZoneChange.MkZoneChange oid oid Zone.Stack Zone.Battlefield
      withEvent = S.withEvents [GameEvent.Moved (Moved.moved entered (Projection.project oid gs))] gs
   in S.runPure S.identityAnswer (S.runPure S.identityAnswer withEvent Engine.settleForPriority) Engine.priorityLoop

-- CR 117.5 then CR 608.2: settle the board so any ability that triggered is
-- gathered onto the stack, then run priority out so it resolves.
-- `entersResolved` above is the same pair; this one takes a board that has
-- already had its event recorded rather than stamping one.
resolveTriggers :: GameState.GameState -> GameState.GameState
resolveTriggers gs = S.runPure S.identityAnswer (S.runPure S.identityAnswer gs Engine.settleForPriority) Engine.priorityLoop

-- The one object in the game made from this printing, with its id -- which CR
-- 400.7 changes at every zone change, so the id the fixture handed out is gone
-- by the time the Towershell has been exiled and returned. Both cards the
-- fixture puts into play are one-of-a-kind, so the printing names them
-- unambiguously.
soleObjectOf :: Printing.Printing -> GameState.GameState -> Maybe (ObjectId.ObjectId, Object.Object)
soleObjectOf printing gs =
  let isIt obj = case Object.source obj of
        Source.OfCard printingId -> Game.printingOf printingId gs == Just printing
        _ -> False
   in Foldable.find (\(_, obj) -> isIt obj) (Map.toList (GameState.objects gs))

-- Hand `holder` control of a permanent by CR 110.2a alone, whoever owns it --
-- the state the Towershell case reaches through the engine, written directly.
underControlOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
underControlOf holder oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.enteredUnder = Just holder}) oid (GameState.objects gs)}

-- Run `action`, answering each CR 616.1 prompt with the row whose source
-- `wanted` names for the seat asked -- pinned by source rather than by index --
-- and keeping the seats asked in order.
replacementRace :: (PlayerId.PlayerId -> ObjectId.ObjectId) -> GameState.GameState -> Game.Type.Game a -> ([PlayerId.PlayerId], GameState.GameState)
replacementRace wanted board action =
  let pick pid entries = maybe 0 Int.toNaturalSaturating (List.findIndex (\entry -> ReplacementEntry.source entry == wanted pid) entries)
      step :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
      step p = case p of
        Prompt.ChooseReplacement _ pid entries -> do
          State.modify' (<> [pid])
          pure (pick pid entries)
        _ -> pure (S.identityAnswer p)
      ((_, after), asked) = State.runState (Engine.runGame step board action) []
   in (asked, after)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Departure" $ do
  Spec.it s "CR 104.3a a conceding player leaves immediately, with Conceded as the reason" $ do
    let gs = Setup.emptyGame S.bothPlayers
        after = S.runPure S.identityAnswer gs (Departure.leaveGame Departure.Type.Conceded S.alice)
    Spec.assertEq s (statusOf S.alice after) . Just $ Status.Departed Departure.Type.Conceded

  Spec.it s "an already-decided result is not overwritten" $ do
    let gs = (Setup.emptyGame S.bothPlayers) {GameState.result = Just Result.Drawn}
        after = S.runPure S.identityAnswer gs (Departure.leaveGame Departure.Type.Conceded S.alice)
    Spec.assertEq s (GameState.result after) $ Just Result.Drawn

  -- #142: the SAME precedence, through the OTHER door. Parun.Engine.Sba settles its
  -- own outcome at the end of a state-based-action pass; before this it used
  -- the opposite order from leaveGame, so a pass could replace a result the
  -- game had already reached. Set up a decided draw alongside a player who
  -- would lose to CR 704.5a, so the pass computes a DIFFERENT outcome
  -- (Won bob) and the two orderings disagree about which survives.
  Spec.it s "CR 104.1 a state-based-action pass does not overwrite a decided result" $ do
    let dying player = player {Player.life = 0}
        gs =
          (Setup.emptyGame S.bothPlayers)
            { GameState.result = Just Result.Drawn,
              GameState.players = Map.adjust dying S.alice (GameState.players (Setup.emptyGame S.bothPlayers))
            }
        after = S.runPure S.identityAnswer gs (Sba.performStateBasedActions S.insteadOfLoss [])
    Spec.assertEqWith s "the decided draw stands" (GameState.result after) (Just Result.Drawn)
    Spec.assertEqWith s "alice still left the game (CR 704.5a is unaffected)" (statusOf S.alice after) (Just (Status.Departed Departure.Type.Lost))

  Spec.it s "stillPlaying omits a departed player" $ do
    let gs = Setup.emptyGame S.bothPlayers
        after = S.runPure S.identityAnswer gs (Departure.leaveGame Departure.Type.Conceded S.alice)
    Spec.assertEq s (Game.stillPlaying after) [S.bob]

  Spec.it s "CR 800.4a/800.4m seating is the SEATING roster: a departure does not shorten it" $ do
    -- The whole of M5.6a rests on this. CR 800.4m needs the departed seat to
    -- know when their turn WOULD have begun, and CR 800.4a's last sentence
    -- needs their position to find their successor. Pruning seating makes
    -- both impossible; every read filters through stillPlaying instead.
    let after = S.runPure S.identityAnswer S.threePlayerGame (Departure.leaveGame Departure.Type.Conceded S.bob)
    Spec.assertEqWith s "bob keeps his seat" (GameState.seating after) [S.alice, S.bob, S.carol]
    Spec.assertEqWith s "but is no longer playing" (Game.stillPlaying after) [S.alice, S.carol]

  Spec.it s "CR 726.4 the walk past the active player's seat skips a seat that has already departed" $ do
    -- alice is the active player and has already left, so there is no active
    -- player to crown; carol is the monarch and leaves too. This pins that a
    -- departed active player falls through to the walk at all (the first
    -- assertion) and that the result on THIS three-seat board is bob (the
    -- second). It does NOT pin which seat the walk is anchored on: with only
    -- one still-playing seat left (bob), any starting point in a circular
    -- scan finds it first -- a walk anchored on the DEPARTING MONARCH's seat
    -- instead of the active player's would also land on bob. The four-seat
    -- case below is what actually discriminates the two anchor readings.
    let board = S.withMonarch S.carol (S.departs Departure.Type.Conceded S.alice S.threePlayerGame)
        gone = S.departs Departure.Type.Conceded S.carol board
    Spec.assertEqWith s "alice is still the active player's seat (CR 800.4j)" (TurnRegisters.activePlayer (GameState.turn gone)) S.alice
    Spec.assertEqWith s "bob takes the crown" (S.monarchOf gone) (Just S.bob)

  -- CR 726.4: the anchor-discriminating case. Four seats, not three: once the
  -- active player and the monarch have both departed, three seats leave only
  -- one still-playing candidate (see the previous case's comment), so any
  -- anchor lands on it. Here, after alice (active) and carol (monarch) both
  -- leave, TWO seats are still playing (bob, dave), and the two readings
  -- disagree: anchored on the ACTIVE player's seat (alice's), the walk is
  -- [bob, carol, dave] and bob is first still playing; anchored on the
  -- DEPARTING MONARCH's seat (carol's) instead, the walk is [dave, alice, bob]
  -- and dave is first still playing. Swapping this module's
  -- `List.break (== active)` for `List.break (== leaving)` makes this fail
  -- with "expected: Just bob, got: Just dave".
  Spec.it s "CR 726.4 four seats: the walk is anchored on the active player's seat, not the departing monarch's" $ do
    let aliceGone = S.departs Departure.Type.Conceded S.alice S.fourPlayerGame
        board = S.withMonarch S.carol aliceGone
        gone = S.departs Departure.Type.Conceded S.carol board
    Spec.assertEqWith s "bob, the seat after alice's -- dave would be the seat after carol's" (S.monarchOf gone) (Just S.bob)

  -- The same clause, discriminating for the WALK rather than for the active
  -- player's own branch. Four seats and TWO Jareds, one apiece for alice and bob:
  -- the case above cannot tell the walk's gate from an ungated walk, because the
  -- only ineligible seat on that board is the one the active-player branch already
  -- turned away. Here alice (active) and bob (the very next seat in turn order)
  -- are both restricted and both still in the game, so the two readings disagree
  -- -- a gated walk reaches dave, an ungated one stops at bob.
  --
  -- The board is also where PlayerScope.Related You is observable on this axis: each
  -- Jared restricts its OWN controller, so carol and dave are untouched by either.
  Spec.it s "CR 726.4 the walk itself skips a still-playing seat that can't become the monarch" $ do
    jared <- S.printingOf s registry "Jared Carthalion, True Heir"
    let (alicesJared, gs1) = S.addPermanent jared S.alice S.fourPlayerGame
        (bobsJared, gs2) = S.addPermanent jared S.bob gs1
        board = entersResolved bobsJared (entersResolved alicesJared gs2)
        gone = S.departs Departure.Type.Conceded S.carol (S.withMonarch S.carol board)
    Spec.assertEqWith s "alice is the active player" (TurnRegisters.activePlayer (GameState.turn board)) S.alice
    -- Bob's Jared targeted the first opponent his slot offered, which is alice --
    -- already restricted by her own Jared, so that crowning did nothing and bob
    -- keeps the crown his own opponent handed him.
    Spec.assertEqWith s "bob still holds the crown alice's Jared gave him" (S.monarchOf board) (Just S.bob)
    Spec.assertEqWith s "dave takes the crown: alice and bob are both restricted, and carol is leaving" (S.monarchOf gone) (Just S.dave)

  -- CR 726.4: "If no player still in the game can become the monarch, the
  -- game continues with no monarch."
  Spec.it s "CR 726.4 the last player standing is the monarch and leaves: no monarch, and no partial head" $ do
    let twoGone =
          S.departs
            Departure.Type.Conceded
            S.bob
            (S.departs Departure.Type.Conceded S.alice S.threePlayerGame)
        board = S.withMonarch S.carol twoGone
        gone = S.departs Departure.Type.Conceded S.carol board
    Spec.assertEqWith s "nobody is left to become the monarch" (S.monarchOf gone) Nothing
    Spec.assertEqWith s "and the roster is untouched" (GameState.seating gone) [S.alice, S.bob, S.carol]
    -- The third sentence records NOTHING: a crown that went nowhere is not a
    -- player becoming the monarch. The two earlier departures record none
    -- either -- there was no monarch to reassign yet -- so this list is exactly
    -- what the departure under test added.
    Spec.assertEqWith s "and no crowning was recorded" (crownings gone) []

  Spec.it s "CR 800.4a a departing player's objects leave the game, from every zone that can hold one" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    mountain <- S.printingOf s registry "Mountain"
    let (onField, g1) = S.addPermanent piker S.bob S.threePlayerGame
        (inHand, g2) = S.addHandCard mountain S.bob g1
        (inLibrary, g3) = S.addLibraryCard mountain S.bob g2
        (inGraveyard, g4) = S.addGraveyardCard mountain S.bob g3
        (onStack, g5) = S.spellOnStack piker S.bob g4
        (aliceKeeps, g6) = S.addPermanent piker S.alice g5
        gone = S.departs Departure.Type.Conceded S.bob g6
    Spec.assertEqWith s "bob's battlefield permanent is gone" (Game.lookupObject onField gone) Nothing
    Spec.assertEqWith s "bob's hand card is gone" (Game.lookupObject inHand gone) Nothing
    Spec.assertEqWith s "bob's library card is gone" (Game.lookupObject inLibrary gone) Nothing
    Spec.assertEqWith s "bob's graveyard card is gone" (Game.lookupObject inGraveyard gone) Nothing
    Spec.assertEqWith s "bob's spell on the stack is gone" (Game.lookupObject onStack gone) Nothing
    Spec.assertEqWith s "the shared battlefield set no longer names it" (Set.member onField (GameState.battlefield gone)) False
    Spec.assertEqWith s "the stack list no longer names it" (filter (== onStack) (TurnRegisters.stack (GameState.turn gone))) []
    -- Only the zones this fixture actually PUT something in: Exile and
    -- Command hold nothing here, so including them would pass vacuously --
    -- Game.zoneMembers filters through ownedBy, which is False for a
    -- deleted id regardless of whether it was ever a member.
    Spec.assertEqWith s "nothing of bob's is left in any zone that received an object" (Foldable.concatMap (\z -> Game.zoneMembers z S.bob gone) [Zone.Library, Zone.Hand, Zone.Graveyard, Zone.Battlefield, Zone.Stack]) []
    Spec.assertEqWith s "and alice's permanent is untouched -- the sweep is keyed to the OWNER" (fmap Object.owner (Game.lookupObject aliceKeeps gone)) (Just S.alice)

  -- The gate's control, one card over and the same board otherwise: Humility
  -- ({2}{W}{W} Enchantment; name, cost, type line and Oracle text checked against
  -- api.scryfall.com) is "All creatures lose all abilities and have base power
  -- and toughness 1/1" -- the same layer-6 strip beside a layer-7b
  -- P/T set, with NO sentence about leaving the battlefield. So CR 604.2 is read
  -- straight and bob's departure ends it THIS INSTANT.
  --
  -- The pair differs in exactly one thing from the case above: which enchantment
  -- bob owns. Without it, handing every departing permanent's static abilities
  -- over would pass the case above and nothing here would notice.
  --
  -- Bird Maiden ({2}{R} Creature -- Human Bird, a 1/2 with flying) is alice's,
  -- so it survives bob's departure to be read: its printed toughness differs from
  -- Humility's 1, and its flying is what makes the layer-6 strip observable.
  Spec.it s "CR 604.2 an ordinary static ability does NOT linger past the departure that removed it" $ do
    humility <- S.printingOf s registry "Humility"
    birdMaiden <- S.printingOf s registry "Bird Maiden"
    let (birdId, g1) = S.addPermanent birdMaiden S.alice S.threePlayerGame
        (humilityId, before) = S.addPermanent humility S.bob g1
        gone = S.departs Departure.Type.Conceded S.bob before
    Spec.assertEqWith s "CR 613 Humility makes the Maiden a 1/1" (S.powerToughnessOf birdId before) (Just (1, 1))
    Spec.assertBool s (not (Projection.hasKeyword Keyword.Flying birdId before)) "with no flying"
    Spec.assertEqWith s "CR 604.2 and it is a 1/2 again the moment bob leaves" (S.powerToughnessOf birdId gone) (Just (1, 2))
    Spec.assertBool s (Projection.hasKeyword Keyword.Flying birdId gone) "with its flying back"
    Spec.assertEqWith s "nothing was handed over" (StoredEffects.continuousEffects (GameState.stored gone)) []
    Spec.assertEqWith s "and bob's Humility really left the game" (Game.lookupObject humilityId gone) Nothing

  Spec.it s "CR 510.4 a departing player's id is dropped from the struckFirst snapshot" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (onField, g1) = S.addPermanent piker S.bob S.threePlayerGame
        snapshotted =
          g1
            { GameState.turn =
                (GameState.turn g1)
                  { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g1)) {Combat.Type.struckFirst = Just (Set.singleton onField)}
                  }
            }
        gone = S.departs Departure.Type.Conceded S.bob snapshotted
    Spec.assertEqWith s "bob's id is pruned from the CR 510.4 first-strike snapshot" (Combat.Type.struckFirst (TurnRegisters.combat (GameState.turn gone))) (Just Set.empty)

  Spec.it s "CR 726 a crowning watch KEYED on the departing player's own object is dropped" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (onField, g1) = S.addPermanent piker S.bob S.threePlayerGame
        exiled = g1 {GameState.movedUntil = Map.singleton onField (ReturnWatch.MkReturnWatch (ReturnEnding.OpponentCrowned MonarchWatch.MkMonarchWatch {MonarchWatch.controller = S.alice, MonarchWatch.due = Nothing}) Zone.Battlefield (EntryLink.MkEntryLink (ObjectId.MkObjectId 0) Acquisition.Own (ObjectId.MkObjectId 0)) S.alice)}
        gone = S.departs Departure.Type.Conceded S.bob exiled
    Spec.assertEqWith s "the entry keyed on bob's own (now-gone) object is dropped" (GameState.movedUntil gone) Map.empty

  -- CR 509.1h's last sentence: "A creature remains blocked even if all the
  -- creatures blocking it are removed from combat." The blocker here is
  -- removed from the game entirely, not merely from combat, but the same
  -- rule applies -- the attacker's KEY in Combat.blockers is the record of
  -- blocked-ness (Combat.isBlocked), and CR 506.4 prunes the gone id from the
  -- set behind it (Game.ceaseCombat).
  Spec.it s "CR 509.1h a blocked attacker stays blocked when its blocker's OWNER departs" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (attacker, g1) = S.addPermanent piker S.alice S.threePlayerGame
        (blocker, g2) = S.addPermanent piker S.bob g1
        combat =
          (TurnRegisters.combat (GameState.turn g2))
            { Combat.Type.attackers = Map.singleton attacker (AttackTarget.OfPlayer S.bob),
              Combat.Type.blockers = Map.singleton attacker (Set.singleton blocker)
            }
        blocked =
          g2
            { GameState.turn =
                (GameState.turn g2)
                  { TurnRegisters.combat = combat
                  }
            }
        gone = S.departs Departure.Type.Conceded S.bob blocked
    Spec.assertEqWith s "the blocker's object is gone (it was bob's)" (Game.lookupObject blocker gone) Nothing
    Spec.assertEqWith s "CR 506.4: it is no longer blocking the attacker" (Combat.blockersOf attacker gone) Set.empty
    Spec.assertBool s (Combat.isBlocked attacker gone) "but the attacker is still blocked"

  Spec.it s "CR 800.1 a two-player game is not a multiplayer game, so CR 800.4a's object removal does not apply" $ do
    -- CR 800.1: "A multiplayer game is a game that begins with more than two
    -- players." CR 104.2a ends a two-player game the moment a player leaves,
    -- so nothing INSIDE that game can see the difference -- but a two-player
    -- SUBGAME is read after it ends. CR 730.5 has each player take the cards
    -- they own in the subgame into their main-game library, and
    -- Setup.funnelBack does that from the finished subgame's object pool. If
    -- the loser's cards left the game, funnelBack would have nothing to
    -- return and they would be destroyed.
    piker <- S.printingOf s registry "Goblin Piker"
    let (onField, twoSeats) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        (alsoOnField, threeSeats) = S.addPermanent piker S.bob (Setup.emptyGame S.threePlayers)
        twoGone = S.departs Departure.Type.Conceded S.bob twoSeats
        threeGone = S.departs Departure.Type.Conceded S.bob threeSeats
    Spec.assertEqWith s "two seats: bob's Piker stays in the game" (fmap Object.owner (Game.lookupObject onField twoGone)) (Just S.bob)
    Spec.assertEqWith s "three seats: it does not" (Game.lookupObject alsoOnField threeGone) Nothing
    Spec.assertEqWith s "and the seam agrees" (fmap Departure.continuesAfterDeparture [twoSeats, threeSeats]) [False, True]

  -- CR 800.4a: "any effects which give that player control of any objects or
  -- players end." Mindslaver's opcode is Effect.ControlPlayerNext, whose
  -- effect lives in GameState.pendingControl until the controlled player's
  -- turn begins (CR 724.1b) and in GameState.control during it
  -- (CR 724.1/724.3). Both are effects giving the departing player control of
  -- a PLAYER, so both end.
  Spec.it s "CR 800.4a a Mindslaver controller departing releases their victim, pending and active alike" $ do
    let pending = S.threePlayerGame {GameState.pendingControl = Map.singleton S.carol (pure (S.turnControlRow S.bob))}
        duringTurn =
          S.threePlayerGame
            { GameState.turn =
                (GameState.turn S.threePlayerGame)
                  { TurnRegisters.activePlayer = S.carol
                  },
              GameState.control = S.turnControl S.bob S.carol
            }
        pendingGone = S.departs Departure.Type.Conceded S.bob pending
        activeGone = S.departs Departure.Type.Conceded S.bob duringTurn
    Spec.assertEqWith s "the scheduled control is gone" (GameState.pendingControl pendingGone) Map.empty
    Spec.assertEqWith s "the live control is gone" (GameState.control activeGone) Map.empty
    Spec.assertEqWith s "and a control held by someone still playing is untouched" (GameState.control (S.departs Departure.Type.Conceded S.bob (duringTurn {GameState.control = S.turnControl S.alice S.carol}))) (S.turnControl S.alice S.carol)

  Spec.it s "CR 800.4a nothing in the game is owned or controlled by a player who has left it" $ do
    -- The postcondition CR 800.4a's four clauses exist to guarantee, on a
    -- board that reaches all of them: bob owns two permanents (a Goblin
    -- Piker and a Mindslaver, both added via S.addPermanent) and a spell on
    -- the stack; he has also stolen control of alice's Darksteel Myr, a
    -- permanent she still owns, with a stored SetController.
    piker <- S.printingOf s registry "Goblin Piker"
    darksteelMyr <- S.printingOf s registry "Darksteel Myr"
    mindslaver <- S.printingOf s registry "Mindslaver"
    let (bobsPiker, g1) = S.addPermanent piker S.bob S.threePlayerGame
        (aliceMyr, g2) = S.addPermanent darksteelMyr S.alice g1
        (bobsSpell, g3) = S.spellOnStack piker S.bob g2
        (bobsSlaver, g4) = S.addPermanent mindslaver S.bob g3
        g5 = S.giveControl aliceMyr S.bob g4
        gone = S.departs Departure.Type.Conceded S.bob g5
        ownedBy who = Map.keys (Map.filter (\obj -> Object.owner obj == who) (GameState.objects gone))
        controlledBy who = filter (\oid -> Projection.controllerOf oid gone == Just who) (Map.keys (GameState.objects gone))
    Spec.assertBool s (Foldable.all (\oid -> Map.member oid (GameState.objects g5)) [bobsPiker, bobsSpell, bobsSlaver]) "the fixture put bob's permanent, spell, and Mindslaver into play before he left"
    Spec.assertEqWith s "bob really controlled alice's Myr before he left" (Projection.controllerOf aliceMyr g5) (Just S.bob)
    Spec.assertEqWith s "bob owns nothing" (ownedBy S.bob) []
    Spec.assertEqWith s "bob controls nothing" (controlledBy S.bob) []
    Spec.assertEqWith s "nothing of his is left on the stack -- his spell IS a card, so clause 1 is what removed it" (TurnRegisters.stack (GameState.turn gone)) []
    Spec.assertEqWith s "alice's Myr survived and reverted to her" (Projection.controllerOf aliceMyr gone) (Just S.alice)
    Spec.assertEqWith s "CR 104.2a: two survivors, so the game continues" (GameState.result gone) Nothing

  -- CR 608.2h on the departure path: the record is what the object WAS as it
  -- left, and the two fields asserted here each differ from the answer a reader
  -- would get any other way. The +1/+1 counter makes the power 6 where the
  -- printed box says 5 (CR 613.4c), and the controller is carol where CR 108.4a
  -- would hand back its owner, bob.
  Spec.it s "CR 608.2h a departure files last known information under the id the object had" $ do
    thragtusk <- S.printingOf s registry "Thragtusk"
    let (tusk, g1) = S.addPermanent thragtusk S.bob S.threePlayerGame
        board = S.giveControl tusk S.carol (S.addCounter CounterKind.PlusOnePlusOne 1 tusk g1)
        gone = S.runPure S.identityAnswer board (Departure.leaveGame Departure.Type.Conceded S.bob)
    Spec.assertEqWith s "nothing is filed while it is still in the game" (Map.lookup tusk (Snapshots.lastKnown (GameState.snapshots board))) Nothing
    Spec.assertEqWith s "it was a 6/4 as it left" (Projection.powerOf tusk board) (Just 6)
    Spec.assertEqWith
      s
      "and the record says 6, not the printed 5"
      (fmap (PC.power . LastKnown.characteristics) (Map.lookup tusk (Snapshots.lastKnown (GameState.snapshots gone))))
      (Just (Just 6))
    Spec.assertEqWith
      s
      "with carol as its controller, not bob its owner"
      (fmap LastKnown.controller (Map.lookup tusk (Snapshots.lastKnown (GameState.snapshots gone))))
      (Just S.carol)
    Spec.assertEqWith
      s
      "and its counters, which CR 122.2 makes this the last moment to record"
      (fmap LastKnown.counters (Map.lookup tusk (Snapshots.lastKnown (GameState.snapshots gone))))
      (Just (Map.singleton CounterKind.PlusOnePlusOne 1))

  -- The control for the case above, differing from it in exactly one line: carol
  -- keeps her own Soul Warden, so CR 603.3a makes the trigger HERS and CR 800.4d
  -- has nothing to say. Without this the 20 above is unfalsifiable -- an entrant
  -- the scan could not see at all would produce the same number.
  --
  -- It is also what proves the departing player's Faerie is visible to the scan:
  -- the token leaves the game with bob before the CR 117.5 scan reaches it, so
  -- the only reading of it left is the CR 608.2h last known information
  -- Departure.objectsLeaveWith files as it goes.
  Spec.it s "CR 603.3a a Soul Warden its own controller kept sees the departing player's token enter" $ do
    (wardenId, board) <- blossomDepartureBoard s registry False
    let onStack = S.runPure S.identityAnswer board Engine.settleForPriority
        resolved = S.runPure S.identityAnswer onStack Stack.resolveTop
        settled = S.runPure S.identityAnswer resolved Engine.settleForPriority
        after = S.runPure S.identityAnswer settled Engine.priorityLoop
    Spec.assertEqWith s "carol both owns and controls the Soul Warden" (fmap Object.owner (Game.lookupObject wardenId board), Projection.controllerOf wardenId board) (Just S.carol, Just S.carol)
    Spec.assertEqWith s "carol gains 1 life: the trigger was hers all along" (S.lifeOf S.carol after) (Just 21)
    Spec.assertEqWith s "the same settle that took bob out of the game put her trigger on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn settled)), statusOf S.bob settled) (1, Just (Status.Departed Departure.Type.Lost))

  -- CR 800.4h inside CR 800.4a's own exile: the fourth clause happens after the
  -- player has left, so a CR 616.1 race over a permanent they control goes to
  -- the next player in turn order.
  --
  -- Synthetic Exile Diversion ({1}{B} Enchantment, "If a card or token would be
  -- put into exile, put it into its owner's graveyard instead") and Synthetic
  -- Exile Reclamation ({1}{U}, the same with "library") are the producers.
  -- MTGJSON 2026-08-23, text matching "would be put into exile" or "would be
  -- exiled": no hit, so no printing replaces an exile with another destination.
  -- A printing that did would replace one of these.
  --
  -- carol owns the Island and alice controls it by CR 110.2a alone, as the
  -- Towershell case above arranges through the engine, so clause 1 passes it
  -- over and clause 4 exiles it. Each seat's answer names a different row, so
  -- the Island's destination says who chose.
  Spec.it s "CR 800.4a/800.4h a replacement choice inside the departure's exile goes to the next player" $ do
    island <- S.printingOf s registry "Island"
    diversion <- S.printingOf s registry "Synthetic Exile Diversion"
    reclamation <- S.printingOf s registry "Synthetic Exile Reclamation"
    let (islandId, g1) = S.addPermanent island S.carol S.threePlayerGame
        (diversionId, g2) = S.addPermanent diversion S.bob g1
        (reclamationId, g3) = S.addPermanent reclamation S.carol g2
        board = underControlOf S.alice islandId g3
        -- bob takes Reclamation's library row, anyone else Diversion's.
        wanted pid = if pid == S.bob then reclamationId else diversionId
        (asked, after) = replacementRace wanted board (Departure.leaveGame Departure.Type.Conceded S.alice)
    Spec.assertEqWith s "alice controls carol's Island by CR 110.2a alone" (Projection.controllerOf islandId board) (Just S.alice)
    Spec.assertEqWith s "CR 800.4h bob, the next seat, chose Reclamation's row: the Island is in carol's library" (fmap (Object.zone . snd) (soleObjectOf island after)) (Just Zone.Library)
    Spec.assertEqWith s "and bob was the only seat asked" asked [S.bob]

  -- Lich's Mirror's ruling asks each contested permanent's controller, and two
  -- controllers choosing at once choose in APNAP order (CR 616.1, 101.4). The
  -- Mirror's own sweep already reaches the battlefield in APNAP order
  -- (Resolve.Slots.battlefieldMatching), but a batch need not: here one moves
  -- bob's lent Bears BEFORE alice's, with both contested as a check would leave
  -- them, and alice is active, so only the ordering asks her first.
  Spec.it s "CR 616.1 / 101.4 the players whose permanents Lich's Mirror's reset contests choose in APNAP order" $ do
    mirror <- S.printingOf s registry "Lich's Mirror"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (lentId, g1) = S.addPermanent bears S.alice S.threePlayerGame
        (keptId, g2) = S.addPermanent bears S.alice g1
        (mirrorId, g3) = S.addPermanent mirror S.alice g2
        lent = underControlOf S.bob lentId g3
        board =
          lent
            { GameState.turn =
                (GameState.turn lent)
                  { TurnRegisters.activePlayer = S.alice
                  },
              GameState.scratch =
                (GameState.scratch lent)
                  { Scratch.contested = Map.fromList [(lentId, Just mirrorId), (keptId, Just mirrorId)]
                  }
            }
        step :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
        step p = case p of
          Prompt.ChooseRedirect _ pid _ _ -> do
            State.modify' (<> [pid])
            pure OptionalDecision.Exercises
          _ -> pure (S.identityAnswer p)
        asked = State.execState (Engine.runGame step board (Event.changeZonesTogether Settle.none [(lentId, Zone.Library), (keptId, Zone.Library)])) []
    Spec.assertEqWith s "bob controls the lent Bears" (Projection.controllerOf lentId board) (Just S.bob)
    Spec.assertEqWith s "CR 101.4 alice, the active player, chooses before bob" asked [S.alice, S.bob]

  -- The same race when two players lose in ONE state-based action check (CR
  -- 704.3, CR 104.3b): dave and alice are at 0 life, dave leaves first (the
  -- check's order), and the seat after dave is alice -- who is leaving in the
  -- same event, so CR 800.4h skips her too and bob chooses.
  Spec.it s "CR 704.3/800.4h a replacement choice inside the departure's exile skips a seat leaving in the same event" $ do
    island <- S.printingOf s registry "Island"
    diversion <- S.printingOf s registry "Synthetic Exile Diversion"
    reclamation <- S.printingOf s registry "Synthetic Exile Reclamation"
    let (islandId, g1) = S.addPermanent island S.bob S.fourPlayerGame
        (diversionId, g2) = S.addPermanent diversion S.bob g1
        (reclamationId, g3) = S.addPermanent reclamation S.carol g2
        dying player = player {Player.life = 0}
        controlled = underControlOf S.dave islandId g3
        board = controlled {GameState.players = Map.adjust dying S.alice (Map.adjust dying S.dave (GameState.players controlled))}
        -- bob takes Reclamation's library row, anyone else Diversion's.
        wanted pid = if pid == S.bob then reclamationId else diversionId
        (asked, after) = replacementRace wanted board (Sba.performStateBasedActions S.insteadOfLoss [])
    Spec.assertEqWith s "dave controls bob's Island by CR 110.2a alone" (Projection.controllerOf islandId board) (Just S.dave)
    Spec.assertEqWith s "CR 800.4h bob, past alice, chose Reclamation's row: the Island is in bob's library" (fmap (Object.zone . snd) (soleObjectOf island after)) (Just Zone.Library)
    Spec.assertEqWith s "and bob was the only seat asked" asked [S.bob]

  -- CR 801.2c fixes the seats in range as each turn begins, so a permanent whose
  -- controller has just left is still in range of the rows that reached that
  -- seat (CR 801.2d, 801.13a). Four seats at range 1: bob sits beside alice,
  -- carol two seats away. The PAIR differs only in who controls the Diversion.
  Spec.it s "CR 801.2c a survivor's exile replacement still reaches a departing neighbour's permanent" $ do
    island <- S.printingOf s registry "Island"
    diversion <- S.printingOf s registry "Synthetic Exile Diversion"
    let ranged gs =
          let ranges = RangeOfInfluence.MkRangeOfInfluence (Map.fromList (fmap (\pid -> (pid, 1)) (GameState.seating gs)))
           in gs {GameState.match = (GameState.match gs) {MatchScope.settings = (MatchScope.settings (GameState.match gs)) {GameSettings.rangeOfInfluence = ranges}}}
        boardWith holder =
          let (islandId, g1) = S.addPermanent island S.carol (ranged S.fourPlayerGame)
              (_, g2) = S.addPermanent diversion holder g1
           in underControlOf S.alice islandId g2
        landing holder = fmap (Object.zone . snd) (soleObjectOf island (S.runPure S.identityAnswer (boardWith holder) (Departure.leaveGame Departure.Type.Conceded S.alice)))
    Spec.assertEqWith s "bob, in alice's range as the turn began, diverts the Island to carol's graveyard" (landing S.bob) (Just Zone.Graveyard)
    Spec.assertEqWith s "carol, two seats from alice, does not reach it, so it is exiled" (landing S.carol) (Just Zone.Exile)

  -- CR 603.9 on Elbrus, the Binding Blade's back face, written onto Object.face
  -- directly, as a scenario's `face` placement does, so the case is about the trigger
  -- alone. Three seats, so bob leaving does not end the game. The concession
  -- half is data/scenarios/departure/cr-603-9-*.json; a scenario has no move
  -- that makes a game a draw for one player, so this half stays here.
  Spec.it s "CR 603.9 Withengar Unbound does not grow when the game is a draw for a player" $ do
    elbrus <- S.printingOf s registry "Elbrus, the Binding Blade"
    let (withengarId, placed) = S.addPermanent elbrus S.alice S.threePlayerGame
        board = placed {GameState.objects = Map.adjust (\o -> o {Object.face = Just withengar}) withengarId (GameState.objects placed)}
        countersAfter reason = S.counterOf CounterKind.PlusOnePlusOne withengarId (resolveTriggers (S.runPure S.identityAnswer board (Departure.leaveGame reason S.bob)))
    Spec.assertEqWith s "CR 603.9 a draw is not a loss, so none" (countersAfter Departure.Type.Drew) 0

-- Elbrus, the Binding Blade's back face.
withengar :: CardName.CardName
withengar = CardName.MkCardName (Text.pack "Withengar Unbound")

-- bob at 1 life, active, with a Bitterblossom of his own and carol's Soul Warden
-- either lent to him or not. Returns the Warden's id and the board with bob's
-- upkeep already stamped into the log, ready for Engine.settleForPriority to
-- gather the Bitterblossom trigger off it.
blossomDepartureBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m (ObjectId.ObjectId, GameState.GameState)
blossomDepartureBoard s registry lent = do
  bitterblossom <- S.printingOf s registry "Bitterblossom"
  soulWarden <- S.printingOf s registry "Soul Warden"
  let (_, g1) = S.addPermanent bitterblossom S.bob S.threePlayerGame
      (wardenId, g2) = S.addPermanent soulWarden S.carol g1
      borrowed = if lent then S.giveControl wardenId S.bob g2 else g2
      upkeep = Phase.Beginning BeginningStep.Upkeep
      dying =
        borrowed
          { GameState.turn =
              (GameState.turn borrowed)
                { TurnRegisters.phase = upkeep,
                  TurnRegisters.activePlayer = S.bob,
                  TurnRegisters.priority = Just S.bob
                },
            GameState.players = Map.adjust (\pl -> pl {Player.life = 1}) S.bob (GameState.players borrowed)
          }
  pure (wardenId, Event.recordEvent (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.bob)) dying)
