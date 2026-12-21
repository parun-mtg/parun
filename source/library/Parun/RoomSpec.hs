{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 709.5's Room cards end to end: Parun.Types.Layout's Room arm and the
-- Parun.Engine.Card functions that read it (CR 709.4's combined view, CR 709.3's
-- castable halves, CR 709.5's roomFace subtraction, CR 709.5d's entering
-- designation), plus the modules those classifications reach --
-- Parun.Engine.Game.faceOf substitutes the subtracted view,
-- Parun.Engine.Event.Core.changeZoneAttaching writes the entering designation and
-- records CR 709.5h's event, Parun.Engine.Room offers and carries out CR
-- 116.2m/709.5e's special action, and Parun.Engine.Action/Parun.Engine.Engine put
-- it on the menu, and Parun.Engine.Resolve's SetHalfLocked arm carries out CR
-- 709.5f/g's instructions. Parun.Engine.Projection.namesOf gives the permanent one name
-- per UNLOCKED door (CR 709.4a), which makes a Room with both doors open the
-- pool's only permanent with two names at once. CR 709.5i's "fully unlocks" is
-- here too, which reaches
-- Event.fullyUnlockedAfter at both writers of an unlocked designation and
-- Event.matchesTrigger's RoomFullyUnlocked and AnyOf arms.
--
-- The cases the scenarios in data/scenarios/room/ do not carry: CR 709.4c's
-- ability count, and the unit-level reads of Parun.Engine.Room below. CR 709.3,
-- 709.4, 709.5b/c/g/i and 707.2a/9a over Roaring Furnace // Steaming Sauna,
-- Keys to the House, Balemurk Leech, Copy Enchantment, Spiked Corridor //
-- Torture Pit, Omni-Changeling, Mirrorweave and Unstable Shapeshifter are
-- scenarios there.
--
-- Roaring Furnace // Steaming Sauna, DSK 230, picked because its two doors
-- disagree about everything a reader can see -- {1}{R} against {3}{U}{U}, a
-- triggered ability that fires on the door opening against a persistent pair (a
-- static "you have no maximum hand size" and an end-step draw) -- so a permanent
-- whose wrong half was subtracted is visible in every assertion here rather than
-- in one narrow one.
--
-- THREE SEATS, so "target creature an opponent controls" cannot coincide with
-- "a creature you control": on `setUp`'s board bob holds the only legal target
-- and carol holds none.
module Parun.RoomSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Room as Room
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as A
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Result as Result
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- The two doors, by the names CR 709.4a gives them, plus the joined name CR
-- 709.4 gives the card off the battlefield.
furnaceName, saunaName, joinedName :: CardName.CardName
furnaceName = CardName.MkCardName (Text.pack "Roaring Furnace")
saunaName = CardName.MkCardName (Text.pack "Steaming Sauna")
joinedName = CardName.MkCardName (Text.pack "Roaring Furnace//Steaming Sauna")

-- The board every gameplay case starts from: three seats, alice active in her
-- precombat main phase with priority and the stack empty (CR 709.5e's window),
-- ten untapped lands of hers, three spare Mountains in her hand, one library
-- card to draw, and bob's Wall of Stone as the only creature any opponent
-- controls.
--
-- THREE cards in hand behind the Room, and a 0/8 wall to take the damage: CR
-- 709.5h's trigger deals damage equal to the cards in alice's hand, so the
-- three left after the Room is cast is a number no other quantity on the board
-- coincides with -- not the lands (ten), not the toughness (eight), not the
-- doors' costs (two and five).
--
-- Returns the Room's id in alice's hand.
setUp ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  m (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
setUp s registry = do
  room <- S.printingOf s registry "Roaring Furnace"
  mountain <- S.printingOf s registry "Mountain"
  island <- S.printingOf s registry "Island"
  wall <- S.printingOf s registry "Wall of Stone"
  let addAll printing pid n gs = Foldable.foldl' (\g _ -> snd (S.addPermanent printing pid g)) gs [1 .. n :: Int]
      handAll printing n gs = Foldable.foldl' (\g _ -> snd (S.addHandCard printing S.alice g)) gs [1 .. n :: Int]
      lands = addAll island S.alice 6 (addAll mountain S.alice 4 (Setup.emptyGame S.threePlayers))
      (wallId, withWall) = S.addPermanent wall S.bob lands
      (_, deck) = S.addLibraryCard mountain S.alice withWall
      (roomId, filled) = S.addHandCard room S.alice (handAll mountain 3 deck)
  pure
    ( roomId,
      wallId,
      filled
        { GameState.turn =
            (GameState.turn filled)
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.priority = Just S.alice
              }
        }
    )

-- Cast one door and let the resulting permanent settle, triggers and all.
castDoor :: CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
castDoor door oid gs =
  let cast = snd (Engine.runGamePure S.identityAnswer gs (Cast.castSpell S.manaPerformer S.alice oid door Facing.FaceUp))
      resolved = snd (Engine.runGamePure S.identityAnswer cast Stack.resolveTop)
   in resolveAll (settle resolved)

settle :: GameState.GameState -> GameState.GameState
settle gs = snd (Engine.runGamePure S.identityAnswer gs Engine.settleForPriority)

resolveAll :: GameState.GameState -> GameState.GameState
resolveAll gs = snd (Engine.runGamePure S.identityAnswer gs Engine.priorityLoop)

-- CR 603.2b's event for alice's end step, with the phase moved to match --
-- Parun.TriggerSpec's beginEndStep, which is how every step trigger in the suite
-- is fired.
beginEndStep :: GameState.GameState -> GameState.GameState
beginEndStep gs =
  Event.recordEvent
    (GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) S.alice))
    ( gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.phase = Phase.Ending EndingStep.EndStep
              }
        }
    )

-- The Room permanent on the battlefield: the one permanent that is not a land
-- and not bob's wall. Found by having a card name rather than followed by id,
-- since CR 400.7 mints a new one as the spell resolves.
roomPermanent :: GameState.GameState -> [ObjectId.ObjectId]
roomPermanent gs =
  filter
    ( \o ->
        let names = Projection.namesOf o gs
         in -- A door's name, or NO name at all -- which is what a Room with both
            -- doors shut has (CR 709.5).
            Set.null names || not (Set.disjoint names (Set.fromList [furnaceName, saunaName]))
    )
    (Set.toList (GameState.battlefield gs))

-- The riders an effect that merely puts a permanent onto the battlefield asks
-- for: CR 110.5b's untapped and face up, no CR 508.1 attacking entry, and CR
-- 712.11's untransformed default.
plainEntry :: EntryRiders.EntryRiders Natural.Natural ability
plainEntry = EntryRiders.defaultValue

-- The second Room's two doors, and the burn spell the CR 707.2a case below reads
-- Every unlock this player is offered right now, as CR 709.5e's pair.
unlocksOffered :: GameState.GameState -> [(ObjectId.ObjectId, CardName.CardName)]
unlocksOffered gs =
  Maybe.mapMaybe
    ( \action -> case action of
        A.Unlock o n -> Just (o, n)
        _ -> Nothing
    )
    (Action.legalActions S.alice gs)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Room" $ do
  -- CR 709.4c: a split card has "each ability in the text box of each half". The
  -- name and mana value of the combined card are the scenario
  -- data/scenarios/room/cr-709-4-in-a-hand-a-room-is-its-two-halves-combined.json's;
  -- the count of its abilities stays here, no check kind reading a card's
  -- abilities in a hand.
  Spec.it s "CR 709.4c in a hand a Room has both halves' triggered abilities" $ do
    room <- S.cardOf s registry "Roaring Furnace"
    let face = Card.combined room
    Spec.assertEqWith s "both names" (Face.name face) joinedName
    Spec.assertEqWith s "and both halves' triggered abilities" (Foldable.length (Face.triggeredAbilities face)) 2
  -- THE PROVING CASE, and both halves of what CR 709.5 asks for.
  --
  -- CR 709.5d: "A permanent with a shared type line is given the 'left half
  -- unlocked' designation as it enters the battlefield if its left half was cast
  -- as a spell." Cast Roaring Furnace and only that door is open.
  --
  -- CR 709.5: the shared type line "represents two static abilities" -- "As long
  -- as this permanent doesn't have the 'right half unlocked' designation, it
  -- doesn't have the name, mana cost, or rules text of this object's right
  -- half". So the permanent is named Roaring Furnace alone, is worth 2 rather
  -- than 7, and Steaming Sauna's two abilities are simply not there: alice keeps
  -- CR 402.2's maximum hand size and draws nothing at her end step.
  --
  -- CR 709.5h fires the open door's own trigger on the way in -- "regardless of
  -- whether it was given that designation while entering the battlefield" -- for
  -- three damage, the number of cards left in alice's hand.
  --
  -- Four different wrong answers fail this case: a combined view that never
  -- subtracts (the joined name, mana value 7, and a draw at end step); a
  -- subtraction that took the wrong door (named Steaming Sauna, no damage); a
  -- designation that was dropped on the way out of the stack (no name at all and
  -- no damage); and a trigger that does not fire on the entering designation (no
  -- damage).
  Spec.it s "CR 709.5/709.5d casting one door opens it and subtracts the other" $ do
    (roomId, wallId, gs) <- setUp s registry
    let after = castDoor furnaceName roomId gs
    case roomPermanent after of
      [permId] -> do
        Spec.assertEqWith
          s
          "CR 709.5d: the left door, and only the left door, is unlocked"
          (fmap Object.unlockedHalves (Game.lookupObject permId after))
          (Just (Set.singleton RoomHalf.LeftHalf))
        -- CR 709.5c gives a Room designations rather than a face that is up, so
        -- the field CR 712.10 would have written stays empty.
        Spec.assertEqWith
          s
          "and it shows no single face"
          (fmap Object.face (Game.lookupObject permId after))
          (Just Nothing)
        Spec.assertEqWith s "the locked door's NAME is subtracted" (Projection.namesOf permId after) (Set.singleton furnaceName)
        Spec.assertEqWith
          s
          "the locked door's MANA COST is subtracted"
          (Foldable.sum (fmap Quantity.manaValueOf (Game.manaCostFacesOf permId after)))
          2
        Spec.assertEqWith
          s
          "the locked door's RULES TEXT is subtracted"
          (Foldable.length (Projection.triggeredAbilitiesOf permId after))
          1
      other -> Spec.assertFailure s ("expected one Room permanent, got " <> show (Foldable.length other))
    -- The open door's own text DOES work: CR 709.5h fired as the Room entered.
    Spec.assertEqWith s "three cards in hand, so three damage" (S.damageOf wallId after) (Just 3)
    -- The locked door's text does not, and these are the two observations that
    -- separate a subtracted half from an unwired one -- both are positively
    -- controlled by the unlock case below.
    Spec.assertEqWith s "alice still has a maximum hand size" (PlayerEffect.maximumHandSize S.alice after) (Just 7)
    Spec.assertEqWith
      s
      "and draws nothing at her end step"
      (S.handSize S.alice (resolveAll (settle (beginEndStep after))))
      (S.handSize S.alice after)
  -- THE POSITIVE CONTROL, and CR 709.5e's special action: "A player who controls
  -- a permanent that has one or more locked halves may pay the mana cost of a
  -- locked half of that permanent to give that permanent the appropriate
  -- unlocked designation."
  --
  -- The same board as the case above, one action later. Every assertion that
  -- case makes about Steaming Sauna's text flips.
  Spec.it s "CR 709.5e paying the unlock cost opens the other door" $ do
    (roomId, wallId, gs) <- setUp s registry
    let after = castDoor furnaceName roomId gs
    case roomPermanent after of
      [permId] -> do
        Spec.assertEqWith
          s
          "the shut door is offered, at its own price"
          (unlocksOffered after)
          [(permId, saunaName)]
        let opened = resolveAll (settle (snd (Engine.runGamePure S.identityAnswer after (Room.unlock S.manaPerformer S.alice permId saunaName))))
        Spec.assertEqWith
          s
          "CR 709.5c: both designations now"
          (fmap Object.unlockedHalves (Game.lookupObject permId opened))
          (Just (Set.fromList [RoomHalf.LeftHalf, RoomHalf.RightHalf]))
        -- CR 709.4a, THE PLURAL CASE: with both doors open the permanent has
        -- TWO names, and "has this name" is a membership test rather than a
        -- comparison. Each half answers True on its own; the joined string the
        -- combined Face renders them as answers False, which is the reading a
        -- single CardName gets wrong -- it would match "Roaring
        -- Furnace//Steaming Sauna" and neither door.
        Spec.assertEqWith s "both names" (Projection.namesOf permId opened) (Set.fromList [furnaceName, saunaName])
        Spec.assertEqWith s "the left door's name is one of them" (Projection.hasName furnaceName permId opened) True
        Spec.assertEqWith s "the right door's name is one of them" (Projection.hasName saunaName permId opened) True
        Spec.assertEqWith s "and the two joined is NOT a name it has" (Projection.hasName joinedName permId opened) False
        Spec.assertEqWith
          s
          "both mana costs"
          (Foldable.sum (fmap Quantity.manaValueOf (Game.manaCostFacesOf permId opened)))
          7
        Spec.assertEqWith s "five more lands are tapped" (S.tappedCount S.alice opened - S.tappedCount S.alice after) 5
        Spec.assertEqWith s "the static ability works now" (PlayerEffect.maximumHandSize S.alice opened) Nothing
        Spec.assertEqWith
          s
          "and so does the end-step draw"
          (S.handSize S.alice (resolveAll (settle (beginEndStep opened))) - S.handSize S.alice opened)
          1
        Spec.assertEqWith s "nothing is left to unlock" (unlocksOffered opened) []
        -- CR 709.5h's "a PARTICULAR half": the BLUE door opening is not the red
        -- door's trigger, so the wall takes no second helping of damage.
        Spec.assertEqWith s "and the other door's trigger did not fire again" (S.damageOf wallId opened) (Just 3)
      other -> Spec.assertFailure s ("expected one Room permanent, got " <> show (Foldable.length other))
  -- CR 709.5h, on the door the special action opened rather than the one the
  -- cast did: "These abilities trigger when that permanent is given the
  -- appropriate unlocked designation, REGARDLESS of whether it was given that
  -- designation while entering the battlefield or after entering the
  -- battlefield."
  --
  -- Cast the blue door instead, so Roaring Furnace's trigger has no chance to
  -- fire on the way in -- and its damage is what proves it fired when the door
  -- was paid for. The other half of the assertion is CR 709.5h's "a PARTICULAR
  -- half": opening Steaming Sauna above dealt no damage, so an implementation
  -- that fired every unlock trigger on every designation would already have
  -- failed the case before this one.
  Spec.it s "CR 709.5h the trigger fires when the special action opens its door" $ do
    (roomId, wallId, gs) <- setUp s registry
    let after = castDoor saunaName roomId gs
    Spec.assertEqWith s "the blue door alone deals no damage" (S.damageOf wallId after) (Just 0)
    case roomPermanent after of
      [permId] -> do
        Spec.assertEqWith s "the RED door is what is shut" (unlocksOffered after) [(permId, furnaceName)]
        let opened = resolveAll (settle (snd (Engine.runGamePure S.identityAnswer after (Room.unlock S.manaPerformer S.alice permId furnaceName))))
        Spec.assertEqWith s "and opening it fires the trigger" (S.damageOf wallId opened) (Just 3)
      other -> Spec.assertFailure s ("expected one Room permanent, got " <> show (Foldable.length other))
  -- CR 116.2m / 709.5e's TIMING: "A player can take this action any time they
  -- have priority and the stack is empty during a main phase of their turn."
  --
  -- Three refusals, each against the same positively controlled board -- the
  -- offer the proving case already saw. Without the control each refusal would
  -- pass for an engine that never offers an unlock at all.
  Spec.it s "CR 116.2m the unlock is offered only at sorcery speed" $ do
    (roomId, _, gs) <- setUp s registry
    let after = castDoor furnaceName roomId gs
        onStack =
          after
            { GameState.turn =
                (GameState.turn after)
                  { TurnRegisters.stack = [roomId]
                  }
            }
        inCombat =
          after
            { GameState.turn =
                (GameState.turn after)
                  { TurnRegisters.phase = Phase.Combat CombatStep.BeginningOfCombat
                  }
            }
        bobsTurn =
          after
            { GameState.turn =
                (GameState.turn after)
                  { TurnRegisters.activePlayer = S.bob
                  }
            }
    Spec.assertBool s (not (Foldable.null (unlocksOffered after))) "the control: a main phase with an empty stack offers the unlock"
    Spec.assertEqWith s "not with a nonempty stack" (unlocksOffered onStack) []
    Spec.assertEqWith s "not outside a main phase" (unlocksOffered inCombat) []
    Spec.assertEqWith s "not on another player's turn" (unlocksOffered bobsTurn) []
  -- CR 709.5e's other gate, and the one that is not about timing: the unlock
  -- cost has to be payable. Tapping alice's lands leaves the door shut, and the
  -- untapped board above is the control.
  Spec.it s "CR 709.5e an unaffordable door is not offered" $ do
    (roomId, _, gs) <- setUp s registry
    let after = castDoor furnaceName roomId gs
        drained = Foldable.foldl' (flip S.tapObject) after (Set.toList (GameState.battlefield after))
    Spec.assertBool s (not (Foldable.null (unlocksOffered after))) "the control: ten untapped lands pay {3}{U}{U}"
    Spec.assertEqWith s "a tapped-out controller is offered nothing" (unlocksOffered drained) []
  -- CR 400.7: "an object that moves from one zone to another becomes a new object
  -- with no memory of, or relation to, its previous existence." An unlocked
  -- designation is per-incarnation state and goes back with the rest, which is
  -- what makes CR 709.5d the ONLY writer of it on an entry -- a Room that dies
  -- and is returned comes back with its doors shut unless a half was cast again.
  --
  -- Asserted on Object.newIncarnation directly rather than through a bounce,
  -- because Parun.Engine.Event.Core.changeZoneAttaching writes the field on every move
  -- as well (CR 709.5d) and would mask the forgetting on the funnel path. The
  -- three hand-written movers that call newIncarnation and not the funnel --
  -- Setup's CR 728.2 restart and CR 730.5 funnel-back, and Departure's CR 800.4a
  -- exile -- are what this covers.
  Spec.it s "CR 400.7 a new incarnation of a Room has neither designation" $ do
    (roomId, _, gs) <- setUp s registry
    let after = castDoor furnaceName roomId gs
    case roomPermanent after of
      [permId] -> case Game.lookupObject permId after of
        Nothing -> Spec.assertFailure s "expected to find the Room permanent"
        Just obj -> do
          Spec.assertEqWith s "the control: this incarnation has the red door open" (Object.unlockedHalves obj) (Set.singleton RoomHalf.LeftHalf)
          Spec.assertEqWith s "the next one has neither" (Object.unlockedHalves (Object.newIncarnation obj)) Set.empty
      other -> Spec.assertFailure s ("expected one Room permanent, got " <> show (Foldable.length other))
  -- CR 709.5d's last sentence: "If it's entering the battlefield and neither half
  -- was cast as a spell, it enters with neither unlocked designation." Put the
  -- card onto the battlefield from the hand and both doors are shut -- so CR
  -- 709.5 subtracts both halves and the permanent has no name and no text at
  -- all.
  Spec.it s "CR 709.5d a Room put onto the battlefield enters with both doors shut" $ do
    (roomId, _, gs) <- setUp s registry
    let put = snd (Engine.runGamePure S.identityAnswer gs (Event.changeZoneEntering Settle.none roomId Zone.Battlefield LibraryPosition.defaultValue plainEntry Nothing))
    case roomPermanent put of
      [permId] -> do
        Spec.assertEqWith
          s
          "no unlocked designation"
          (fmap Object.unlockedHalves (Game.lookupObject permId put))
          (Just Set.empty)
        Spec.assertEqWith s "and so no name" (Projection.namesOf permId put) Set.empty
        Spec.assertEqWith s "and no rules text" (Foldable.length (Projection.triggeredAbilitiesOf permId put)) 0
        -- CR 709.5a: "Each half of a split card with a shared type line shares
        -- the types and subtypes listed on that card's shared type line." CR
        -- 709.5 subtracts the name, the mana cost and the rules text -- and
        -- nothing else -- so a Room with both doors shut is still an
        -- Enchantment Room on the battlefield.
        Spec.assertEqWith s "though CR 709.5a leaves the card types" (Projection.cardTypesOf permId put) (Set.singleton CardType.Enchantment)
        Spec.assertEqWith s "and the shared subtype" (Projection.subtypesOf permId put) (Set.singleton Subtype.Room)
      other -> Spec.assertFailure s ("expected one Room permanent, got " <> show (Foldable.length other))
  -- Promising Stairs' win counts NAMES among unlocked doors, a fully unlocked
  -- Room adding two (CR 201.2b, 709.5; its ruling 2024-09-20). Four Rooms with
  -- both doors open show eight names, where a count of Rooms or of Rooms with
  -- different names reads 4. Each negative differs from it in one Room: a shut
  -- door leaves seven names, and a second Central Elevator // Promising Stairs in
  -- place of Spiked Corridor // Torture Pit keeps eight doors but six names.
  Spec.describe s "CR 201.2b Promising Stairs" $ do
    let stairsWins rooms = do
          printings <- traverse (S.printingOf s registry . fst) rooms
          island <- S.printingOf s registry "Island"
          let open g (printing, doors) =
                let (oid, g') = S.addPermanent printing S.alice g
                 in g' {GameState.objects = Map.adjust (\o -> o {Object.unlockedHalves = Set.fromList doors}) oid (GameState.objects g')}
              stocked = Foldable.foldl' (\g _ -> snd (S.addLibraryCard island S.alice g)) (Setup.emptyGame S.threePlayers) [1 .. 3 :: Int]
              placed = Foldable.foldl' open stocked (zip printings (fmap snd rooms))
              board =
                placed
                  { GameState.turn =
                      (GameState.turn placed)
                        { TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep,
                          TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.priority = Just S.alice
                        }
                  }
          pure (GameState.result (S.runPure S.identityAnswer board Engine.runStep))
        both = [RoomHalf.LeftHalf, RoomHalf.RightHalf]
        eight = [("Central Elevator", both), ("Roaring Furnace", both), ("Spiked Corridor", both), ("Dazzling Theater", both)]
    Spec.it s "eight names among four fully unlocked Rooms win the game at alice's upkeep" $ do
      result <- stairsWins eight
      Spec.assertEqWith s "alice won" result (Just (Result.Won S.alice))
    Spec.it s "seven names do not" $ do
      result <- stairsWins (take 3 eight <> [("Dazzling Theater", [RoomHalf.LeftHalf])])
      Spec.assertEqWith s "nobody won" result Nothing
    Spec.it s "eight doors sharing names do not" $ do
      result <- stairsWins [("Central Elevator", both), ("Roaring Furnace", both), ("Central Elevator", both), ("Dazzling Theater", both)]
      Spec.assertEqWith s "nobody won" result Nothing
