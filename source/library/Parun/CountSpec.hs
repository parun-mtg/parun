{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Count, Parun.Types.Count, Parun.Types.Scope, Parun.Types.PlayerRef,
-- Parun.Types.EventShape and Parun.Types.Aggregation. Unit-level: the fold is driven
-- against a stubbed ViewOf so the evaluator is tested apart from the projection
-- that supplies it (Parun.PowerToughnessSpec covers the wiring). Two exceptions,
-- each of which says so where it sits: the Aggregation.Greatest case that folds
-- a PROJECTED power, since a stub has no power to read; and the groups at the
-- foot of the module, which are gameplay level because what they prove is that
-- a count folds what the engine actually recorded.
module Parun.CountSpec where

import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

swampsYouControl :: Count.Type.Count Quantity.Type.Quantity
swampsYouControl =
  Count.Type.MkCount
    (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
    (Filter.Type.And [Filter.Type.HasSubtype Subtype.Swamp, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
    Aggregation.Members

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Count" $ do
  Spec.it s "Members counts the matching members of a zone" $ do
    -- Two Swamps Alice controls, one Bob controls; HeldBy Controller You keeps
    -- Alice's two.
    swampPrinting <- S.printingOf s registry "Swamp"
    let gs0 = Setup.emptyGame S.bothPlayers
        (a1, gs1) = S.addPermanent swampPrinting S.alice gs0
        (a2, gs2) = S.addPermanent swampPrinting S.alice gs1
        (b1, gs) = S.addPermanent swampPrinting S.bob gs2
        swamp = Set.singleton Subtype.Swamp
        land = Set.singleton CardType.Land
        viewOf =
          S.stubView
            [ (a1, land, swamp, Just S.alice),
              (a2, land, swamp, Just S.alice),
              (b1, land, swamp, Just S.bob)
            ]
    Spec.assertEq s (S.countOf viewOf (Filter.contextFor Teams.none (Just S.alice) Nothing) gs swampsYouControl) $ Just 2

  Spec.it s "CR 208.2a Distinct card types counts the union, not the objects" $ do
    -- Three graveyard cards, two of them Creatures: the answer is 2 types,
    -- not 3 objects.
    piker <- S.printingOf s registry "Goblin Piker"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let gs0 = Setup.emptyGame S.bothPlayers
        (g1, gs1) = S.addGraveyardCard piker S.alice gs0
        (g2, gs2) = S.addGraveyardCard piker S.alice gs1
        (g3, gs) = S.addGraveyardCard lightningBolt S.alice gs2
        viewOf =
          S.stubView
            [ (g1, Set.singleton CardType.Creature, Set.empty, Nothing),
              (g2, Set.singleton CardType.Creature, Set.empty, Nothing),
              (g3, Set.singleton CardType.Instant, Set.empty, Nothing)
            ]
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.AnyPlayer)))
            (Filter.Type.And [])
            (Aggregation.Distinct DistinctOf.CardTypes)
    Spec.assertEqWith s "two types" (S.countOf viewOf (Filter.contextFor Teams.none Nothing Nothing) gs count) $ Just 2

  -- Embodiment of Agonies' and Atemsis, All-Seeing's rulings: two costs of mana
  -- value 3 differ, a repeated cost counts once, {0} counts, and a card with no
  -- mana cost adds no cost but does add mana value 0.
  Spec.describe s "CR 202.1 / 202.3 Distinct mana costs and mana values" $ do
    let graveyard names = do
          printings <- traverse (S.printingOf s registry) names
          let step g printing = snd (S.addGraveyardCard printing S.alice g)
          pure (List.foldl' step (Setup.emptyGame S.bothPlayers) printings)
        distinct of_ gs =
          S.countOf
            (\oid -> Just (Projection.viewOfObject oid gs))
            (Filter.contextFor Teams.none (Just S.alice) Nothing)
            gs
            ( Count.Type.MkCount
                (Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You)))
                (Filter.Type.And [])
                (Aggregation.Distinct of_)
            )
        pile = ["Vampire Nighthawk", "Afflict", "Vampire Nighthawk", "Ornithopter", "Asmoranomardicadaistinaculdacar"]
    Spec.it s "counts {1}{B}{B}, {2}{B} and {0}, not the costless card" $ do
      gs <- graveyard pile
      Spec.assertEqWith s "three costs" (distinct DistinctOf.ManaCosts gs) $ Just 3
      gs' <- graveyard ["Vampire Nighthawk", "Asmoranomardicadaistinaculdacar"]
      Spec.assertEqWith s "costless adds none" (distinct DistinctOf.ManaCosts gs') $ Just 1
    Spec.it s "counts 3 and 0, the costless card's 0 included" $ do
      gs <- graveyard (pile <> ["Lightning Bolt"])
      Spec.assertEqWith s "three values" (distinct DistinctOf.ManaValues gs) $ Just 3
      gs' <- graveyard ["Vampire Nighthawk", "Asmoranomardicadaistinaculdacar"]
      Spec.assertEqWith s "costless is 0" (distinct DistinctOf.ManaValues gs') $ Just 2
    Spec.it s "CR 709.4b a split card's combined {1}{R}{1}{U} is {2}{U}{R}" $
      Spec.assertEq
        s
        (Filter.manaCostKey (cost [ManaSymbol.Generic 1, red, ManaSymbol.Generic 1, blue]))
        (Filter.manaCostKey (cost [ManaSymbol.Generic 2, blue, red]))
    Spec.it s "no symbols is {0}" $
      Spec.assertEq
        s
        (Filter.manaCostKey (cost []))
        (Filter.manaCostKey (cost [ManaSymbol.Generic 0]))
    Spec.it s "{X} is not {0}" $
      Spec.assertNe
        s
        (Filter.manaCostKey (cost [ManaSymbol.Variable]))
        (Filter.manaCostKey (cost [ManaSymbol.Generic 0]))

  -- A GRAVEYARD rather than the battlefield, here and in the three-seat case
  -- below, and CR 400.1 is why: a graveyard is one player's, so "whose copy" is
  -- a question it has an answer to, while the battlefield is shared and
  -- Parun.Codec.InZone refuses to decode a scope dividing it (see #161). These
  -- two cases are about the REFERENCE rather than about the zone, so they are
  -- written over a zone a card may pair one with.
  Spec.it s "CR 102.2 Relative Opponent excludes the perspective" $ do
    -- Read from Bob's perspective: his opponent Alice has one Swamp in her
    -- graveyard, and his own does not count.
    swampPrinting <- S.printingOf s registry "Swamp"
    let gs0 = Setup.emptyGame S.bothPlayers
        (a1, gs1) = S.addGraveyardCard swampPrinting S.alice gs0
        (b1, gs) = S.addGraveyardCard swampPrinting S.bob gs1
        swamp = Set.singleton Subtype.Swamp
        land = Set.singleton CardType.Land
        -- CR 108.4: a card in a graveyard has no controller, so the stub answers
        -- Nothing for one. The filter below asks about a subtype, not about a
        -- player, so the fold is the reference's work alone.
        viewOf = S.stubView [(a1, land, swamp, Nothing), (b1, land, swamp, Nothing)]
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.Opponent)))
            (Filter.Type.HasSubtype Subtype.Swamp)
            Aggregation.Members
    Spec.assertEqWith s "Alice's one" (S.countOf viewOf (Filter.contextFor Teams.none (Just S.bob) Nothing) gs count) $ Just 1

  Spec.it s "CR 806.1 at three seats Relative Opponent folds BOTH opponents' zones" $ do
    -- From alice's perspective, a count of Swamps in an opponent's graveyard
    -- must fold bob's zone and carol's. DISCRIMINATING: the answer is 3, and
    -- every wrong reading gives a different number -- one opponent gives 1 or
    -- 2, and including the perspective gives 4. A two-seat board cannot
    -- separate those, which is why the sibling case above tops out at 1.
    swampPrinting <- S.printingOf s registry "Swamp"
    let gs0 = Setup.emptyGame S.threePlayers
        (a1, gs1) = S.addGraveyardCard swampPrinting S.alice gs0
        (b1, gs2) = S.addGraveyardCard swampPrinting S.bob gs1
        (c1, gs3) = S.addGraveyardCard swampPrinting S.carol gs2
        (c2, gs) = S.addGraveyardCard swampPrinting S.carol gs3
        swamp = Set.singleton Subtype.Swamp
        land = Set.singleton CardType.Land
        viewOf =
          S.stubView
            [ (a1, land, swamp, Nothing),
              (b1, land, swamp, Nothing),
              (c1, land, swamp, Nothing),
              (c2, land, swamp, Nothing)
            ]
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.Opponent)))
            (Filter.Type.HasSubtype Subtype.Swamp)
            Aggregation.Members
    Spec.assertEqWith s "bob's one plus carol's two, and none of alice's" (S.countOf viewOf (Filter.contextFor Teams.none (Just S.alice) Nothing) gs count) $ Just 3

  -- CR 102.1 / CR 800.4a (#279). Asserted against playersFor directly AND
  -- through a Scope.OverPlayers count: through Scope.InZone the two cannot
  -- disagree observably, since a departing player's objects leave the game
  -- with them (CR 800.4a) and Game.zoneMembers already answered [] for every
  -- zone of theirs, but a scope that folds the PLAYERS charges one apiece.
  Spec.it s "CR 800.4a neither AnyPlayer nor Opponent names a player who has left the game" $ do
    let gs = S.departs Departure.Type.Conceded S.carol S.threePlayerGame
        countOver ref = S.countOf (S.stubView []) (Filter.contextFor Teams.none (Just S.alice) Nothing) gs (Count.Type.MkCount (Scope.OverPlayers ref) (Filter.Type.And []) Aggregation.Members)
    Spec.assertEqWith
      s
      "AnyPlayer, asked with no perspective, names the two still in the game"
      (Count.playersFor (S.stubView []) (Filter.contextFor Teams.none Nothing Nothing) gs (PlayerRef.Relative PlayerRelation.AnyPlayer))
      (Just [S.alice, S.bob])
    Spec.assertEqWith
      s
      "and from alice, carol is not an opponent either"
      (Count.playersFor (S.stubView []) (Filter.contextFor Teams.none (Just S.alice) Nothing) gs (PlayerRef.Relative PlayerRelation.Opponent))
      (Just [S.bob])
    -- The seating roster still has three (CR 800.5), so a count off it would
    -- say 3 and 2. These are the numbers only the still-playing reading gives.
    Spec.assertEqWith s "a count of the players in the game is 2" (countOver (PlayerRef.Relative PlayerRelation.AnyPlayer)) (Just 2)
    Spec.assertEqWith s "and of alice's opponents, 1" (countOver (PlayerRef.Relative PlayerRelation.Opponent)) (Just 1)

  Spec.it s "CR 102.1 OverPlayers folds the players themselves, not their objects" $ do
    -- The same three seats with NOBODY departed, which is what makes the case
    -- above a departure test rather than an arithmetic one: 3 and 2 here, 2
    -- and 1 there. The board is deckless and empty, so an OverPlayers arm that
    -- had folded a zone would answer 0 for every reference.
    let gs = S.threePlayerGame
        countOver ref = S.countOf (S.stubView []) (Filter.contextFor Teams.none (Just S.alice) Nothing) gs (Count.Type.MkCount (Scope.OverPlayers ref) (Filter.Type.And []) Aggregation.Members)
    Spec.assertEqWith s "three players in the game" (countOver (PlayerRef.Relative PlayerRelation.AnyPlayer)) (Just 3)
    Spec.assertEqWith s "CR 806.1 two of them are alice's opponents" (countOver (PlayerRef.Relative PlayerRelation.Opponent)) (Just 2)
    Spec.assertEqWith s "CR 109.5 and one of them is alice" (countOver (PlayerRef.Relative PlayerRelation.You)) (Just 1)
    -- Nothing rather than 0, the posture the InZone arm takes for the same
    -- unresolvable reference: who "you" are is unanswered, not answered empty.
    Spec.assertEqWith
      s
      "CR 109.5 with no perspective the reference is undeterminable"
      (S.countOf (S.stubView []) (Filter.contextFor Teams.none Nothing Nothing) gs (Count.Type.MkCount (Scope.OverPlayers (PlayerRef.Relative PlayerRelation.You)) (Filter.Type.And []) Aggregation.Members))
      Nothing

  Spec.it s "CR 109.5 Relative with no perspective is undeterminable" $ do
    let gs = Setup.emptyGame S.bothPlayers
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Hand (PlayerRef.Relative PlayerRelation.You)))
            (Filter.Type.And [])
            Aggregation.Members
    Spec.assertEq s (S.countOf (S.stubView []) (Filter.contextFor Teams.none Nothing Nothing) gs count) Nothing

  Spec.it s "CR 700.4 InHistory counts deaths from the event snapshot" $ do
    -- A battlefield -> graveyard move whose SNAPSHOT is a creature counts,
    -- and a graveyard -> exile move does not, whatever its snapshot says.
    let gs0 = Setup.emptyGame S.bothPlayers
        creatureSnapshot = S.emptyCharacteristics {PC.cardTypes = Set.singleton CardType.Creature}
        died = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange S.noSource S.noSource Zone.Battlefield Zone.Graveyard) creatureSnapshot)
        exiled = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange S.noSource S.noSource Zone.Graveyard Zone.Exile) creatureSnapshot)
        gs = S.withEvents [died, exiled] gs0
        count =
          Count.Type.MkCount
            (Scope.InHistory (EventShape.MovedBetween (MovedBetween.MkMovedBetween Zone.Battlefield Zone.Graveyard)))
            (Filter.Type.HasCardType CardType.Creature)
            Aggregation.Members
    Spec.assertEqWith s "one death" (S.countOf (S.stubView []) (Filter.contextFor Teams.none Nothing Nothing) gs count) $ Just 1

  Spec.it s "CR 508.1a / 511.3 AttackWindow.ThisCombat folds this combat's declarations" $ do
    -- An earlier combat phase (CR 500.8) declared x as a Vehicle and y; this one
    -- declares x again, no longer a Vehicle. Only this combat's x counts, as it
    -- was declared now, and y belongs to the turn alone.
    bearsPrinting <- S.printingOf s registry "Grizzly Bears"
    let gs0 = Setup.emptyGame S.bothPlayers
        (x, gs1) = S.addPermanent bearsPrinting S.alice gs0
        (y, gs2) = S.addPermanent bearsPrinting S.alice gs1
        declared oid subtypes = GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared oid S.bob (AttackTarget.OfPlayer S.bob) 1 S.alice ((S.permanentSnapshot oid S.alice 2) {ObjectSnapshot.characteristics = S.emptyCharacteristics {PC.subtypes = subtypes}}))
        logged = S.withEvents [declared x (Set.singleton Subtype.Vehicle), declared y Set.empty, declared x Set.empty] gs2
        turn = GameState.turn logged
        gs = logged {GameState.turn = turn {TurnRegisters.combat = (TurnRegisters.combat turn) {Combat.declaredAttackers = Set.singleton x}}}
        viewOf = S.stubView [(x, Set.empty, Set.empty, Just S.alice), (y, Set.empty, Set.empty, Just S.alice)]
        countOver window filter' = S.countOf viewOf (Filter.contextFor Teams.none (Just S.alice) Nothing) gs (Count.Type.MkCount (Scope.InHistory (EventShape.AttackerDeclared window)) filter' Aggregation.Members)
    Spec.assertEqWith s "this combat declared one attacker" (countOver AttackWindow.ThisCombat (Filter.Type.And [])) (Just 1)
    Spec.assertEqWith s "and not as a Vehicle" (countOver AttackWindow.ThisCombat (Filter.Type.HasSubtype Subtype.Vehicle)) (Just 0)
    Spec.assertEqWith s "this turn declared three" (countOver AttackWindow.ThisTurn (Filter.Type.And [])) (Just 3)

  Spec.it s "Relative AnyPlayer folds every player's copy" $ do
    -- The first case's board with the HeldBy Controller conjunct dropped: all
    -- three Swamps across both players count.
    swampPrinting <- S.printingOf s registry "Swamp"
    let gs0 = Setup.emptyGame S.bothPlayers
        (a1, gs1) = S.addPermanent swampPrinting S.alice gs0
        (a2, gs2) = S.addPermanent swampPrinting S.alice gs1
        (b1, gs) = S.addPermanent swampPrinting S.bob gs2
        swamp = Set.singleton Subtype.Swamp
        land = Set.singleton CardType.Land
        viewOf =
          S.stubView
            [ (a1, land, swamp, Just S.alice),
              (a2, land, swamp, Just S.alice),
              (b1, land, swamp, Just S.bob)
            ]
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
            (Filter.Type.HasSubtype Subtype.Swamp)
            Aggregation.Members
    Spec.assertEqWith s "three" (S.countOf viewOf (Filter.contextFor Teams.none (Just S.alice) Nothing) gs count) $ Just 3

  Spec.it s "Relative You resolves against the perspective" $ do
    -- The first case's board, read from Bob's perspective: Bob's own one
    -- Swamp.
    swampPrinting <- S.printingOf s registry "Swamp"
    let gs0 = Setup.emptyGame S.bothPlayers
        (a1, gs1) = S.addPermanent swampPrinting S.alice gs0
        (a2, gs2) = S.addPermanent swampPrinting S.alice gs1
        (b1, gs) = S.addPermanent swampPrinting S.bob gs2
        swamp = Set.singleton Subtype.Swamp
        land = Set.singleton CardType.Land
        viewOf =
          S.stubView
            [ (a1, land, swamp, Just S.alice),
              (a2, land, swamp, Just S.alice),
              (b1, land, swamp, Just S.bob)
            ]
    Spec.assertEqWith s "one" (S.countOf viewOf (Filter.contextFor Teams.none (Just S.bob) Nothing) gs swampsYouControl) $ Just 1

  Spec.it s "InSlot reads the bound player" $ do
    -- A source object binds Bob under the "target" slot (Sudden Impact's
    -- "that player's hand"); the count reads Bob's hand through the slot.
    piker <- S.printingOf s registry "Goblin Piker"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let gs0 = Setup.emptyGame S.bothPlayers
        (srcId, gs1) = S.addPermanent piker S.alice gs0
        slot = SlotName.MkSlotName (Text.pack "target")
        bind obj = obj {Object.bindings = Map.insert slot (Binding.toPlayer S.bob) (Object.bindings obj)}
        gs2 = gs1 {GameState.objects = Map.adjust bind srcId (GameState.objects gs1)}
        (h1, gs) = S.addHandCard lightningBolt S.bob gs2
        viewOf = S.stubView [(h1, Set.singleton CardType.Instant, Set.empty, Just S.bob)]
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Hand (PlayerRef.InSlot slot)))
            (Filter.Type.And [])
            Aggregation.Members
    Spec.assertEqWith s "one card" (S.countOf viewOf (Filter.contextFor Teams.none Nothing (Just srcId)) gs count) $ Just 1

  -- The three cases below are Aggregation.Greatest at the fold.
  Spec.it s "CR 107.2 Greatest over an EMPTY matched set is 0" $ do
    -- Arni Brokenbrow's ruling of 2021-02-05.
    swampPrinting <- S.printingOf s registry "Swamp"
    let gs0 = Setup.emptyGame S.bothPlayers
        (b1, gs) = S.addPermanent swampPrinting S.bob gs0
        land = Set.singleton CardType.Land
        viewOf = S.stubView [(b1, land, Set.singleton Subtype.Swamp, Just S.bob)]
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
            (Filter.Type.And [Filter.Type.HasSubtype Subtype.Swamp, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
            (Aggregation.Greatest (Quantity.Type.Measure Measure.ManaValue))
    -- Alice keeps none of Bob's one Swamp, so the fold has no members.
    Spec.assertEqWith s "the maximum of nothing" (S.countOf viewOf (Filter.contextFor Teams.none (Just S.alice) Nothing) gs count) (Just 0)

  Spec.it s "CR 208.1 Greatest reads the PROJECTED power, not the printed one" $ do
    -- The one case here driven against a real projection rather than
    -- S.stubView, because the quantity being FOLDED is one only the
    -- projection supplies. Alice's board is a 1/1 Llanowar Elves, a 2/1
    -- Goblin Piker and a 3/3 War Mammoth: printed, the greatest power is 3.
    -- Two +1/+1 counters on the Piker (CR 122.1a / 613.4c) make it a 4/3,
    -- and the answer moves to 4 -- which no reading of the printed boxes
    -- gives.
    elves <- S.printingOf s registry "Llanowar Elves"
    piker <- S.printingOf s registry "Goblin Piker"
    mammoth <- S.printingOf s registry "War Mammoth"
    let gs0 = Setup.emptyGame S.bothPlayers
        (_, gs1) = S.addPermanent elves S.alice gs0
        (pikerId, gs2) = S.addPermanent piker S.alice gs1
        (_, printed) = S.addPermanent mammoth S.alice gs2
        pumped = S.addCounter CounterKind.PlusOnePlusOne 2 pikerId printed
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
            (Filter.Type.And [Filter.Type.HasCardType CardType.Creature, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
            (Aggregation.Greatest (Quantity.Type.Measure Measure.Power))
        greatestPower g =
          S.countOf (\oid -> Just (Projection.viewOfObject oid g)) (Filter.contextFor Teams.none (Just S.alice) Nothing) g count
    Spec.assertEqWith s "the Mammoth's 3" (greatestPower printed) $ Just 3
    Spec.assertEqWith s "and the pumped Piker's 4" (greatestPower pumped) $ Just 4

  Spec.it s "CR 107.2 a member whose quantity cannot be determined counts 0" $ do
    -- A power read off a Swamp (CR 208.3: a noncreature permanent has no
    -- power).
    swampPrinting <- S.printingOf s registry "Swamp"
    let gs0 = Setup.emptyGame S.bothPlayers
        (a1, gs) = S.addPermanent swampPrinting S.alice gs0
        count =
          Count.Type.MkCount
            (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
            (Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))
            (Aggregation.Greatest (Quantity.Type.Measure Measure.Power))
        viewOf = S.stubView [(a1, Set.singleton CardType.Land, Set.singleton Subtype.Swamp, Just S.alice)]
    Spec.assertEqWith s "the Swamp's 0" (S.countOf viewOf (Filter.contextFor Teams.none (Just S.alice) Nothing) gs count) (Just 0)

  tobiasSpec s registry
  charnelTallySpec s registry
  surveyorsScopeSpec s registry
  keeningStoneSpec s registry
  priceOfKnowledgeSpec s registry
  ebonyOwlNetsukeSpec s registry
  leftBattlefieldSpec s registry

-- CR 608.2i read over CR 608.2h's record of a ZONE CHANGE: "for each nontoken
-- creature you controlled that died this turn". GAMEPLAY LEVEL, because what it
-- proves is that the count reads what the move funnel filed as each permanent
-- ceased, so a stubbed ViewOf would prove nothing about the wiring.
--
-- Tobias, Doomed Conqueror, {2}{W}{U} Legendary Creature -- Human Soldier 3/2
-- with Flash: "When Tobias dies, for each nontoken creature you controlled that
-- died this turn, create a 2/2 black Zombie creature token."
--
-- BOTH halves of the filter are what this unit built: `HeldBy Controller You` needs
-- the controller CR 109.3 keeps out of the characteristics, and `Not IsToken`
-- needs the tokenhood CR 111.6 likewise does. Neither rides the snapshot; both
-- come off the CR 608.2h record filed under the departing id.
--
-- TOBIAS COUNTS ITSELF. Its own death is recorded before the ability it
-- triggers is put on the stack, let alone resolved, so "died this turn"
-- includes it -- which is why every expected count below is one more than the
-- deaths the case sets up.
--
-- THREE seats, so "you controlled" and "anyone controlled" are different
-- sentences, and alice's deaths outnumber bob's so the two readings cannot
-- coincide: 3 against 4 in the first case, 2 against 1 in the third.
tobiasSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
tobiasSpec s registry =
  let zombie = CardName.MkCardName (Text.pack "Zombie Token")
      board tobias =
        let (tid, gs) = S.addPermanent tobias S.alice S.threePlayerGame
         in ( tid,
              gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            )
      -- Lethal damage and a run of the priority loop, which settles CR 704.5g
      -- first and then resolves whatever the death triggered. One helper for
      -- every death here, so the Zombie-making death takes the same route as
      -- the deaths it counts.
      kill oid gs = S.runPure S.identityAnswer (S.markDamage oid 9 gs) Engine.priorityLoop
      zombies = S.countOnBattlefieldByName zombie S.alice
   in Spec.describe s "Tobias, Doomed Conqueror" $ do
        Spec.it s "CR 608.2h a look-back count reads who CONTROLLED each creature that died" $ do
          tobias <- S.printingOf s registry "Tobias, Doomed Conqueror"
          piker <- S.printingOf s registry "Goblin Piker"
          giant <- S.printingOf s registry "Hill Giant"
          let (tid, gs0) = board tobias
              (a1, gs1) = S.addPermanent piker S.alice gs0
              (a2, gs2) = S.addPermanent piker S.alice gs1
              (b1, gs3) = S.addPermanent giant S.bob gs2
              dead = kill b1 (kill a2 (kill a1 gs3))
              after = kill tid dead
          Spec.assertEqWith s "no Zombie before Tobias dies" (zombies dead) 0
          Spec.assertEqWith s "alice's two Pikers plus Tobias, and NOT bob's Giant" (zombies after) 3
          Spec.assertEqWith s "and bob gets none" (S.countOnBattlefieldByName zombie S.bob after) 0
          -- CR 111.4: the tokens are what the ability names, not just
          -- permanents. The length assertion keeps the two traversals from
          -- passing over an empty list.
          Spec.assertEqWith s "three tokens and nothing else" (length (S.tokensOf after)) 3
          mapM_ (\oid -> Spec.assertEqWith s "2/2" (S.powerToughnessOf oid after) (Just (2, 2))) (S.tokensOf after)
          mapM_ (\oid -> Spec.assertEqWith s "black" (Projection.colorsOf oid after) (Set.singleton Color.Black)) (S.tokensOf after)
        -- CR 111.6: "A token isn't a card." Doomed Traveler dies, its Spirit
        -- token is created and dies too, so alice has three deaths of which
        -- only two are nontoken -- 3 Zombies, not 4.
        Spec.it s "CR 111.6 a TOKEN that died is not counted" $ do
          tobias <- S.printingOf s registry "Tobias, Doomed Conqueror"
          piker <- S.printingOf s registry "Goblin Piker"
          traveler <- S.printingOf s registry "Doomed Traveler"
          let (tid, gs0) = board tobias
              (a1, gs1) = S.addPermanent piker S.alice gs0
              (a2, gs2) = S.addPermanent traveler S.alice gs1
              travelerDead = kill a2 (kill a1 gs2)
              spirit = S.tokensOf travelerDead
              dead = List.foldl' (flip kill) travelerDead spirit
              after = kill tid dead
          Spec.assertEqWith s "Doomed Traveler left exactly one Spirit token" (length spirit) 1
          Spec.assertEqWith s "no Spirit survives" (S.tokensOf dead) []
          Spec.assertEqWith s "Piker, Doomed Traveler and Tobias -- the Spirit is not counted" (zombies after) 3
        -- CR 110.2 / 613.1b: the PROJECTED controller as the object left, which
        -- is not its owner. bob's Giant dies under alice's control and counts
        -- for her; reading the owner instead gives 1.
        Spec.it s "CR 613.1b a creature STOLEN from bob counts for alice, who controlled it as it died" $ do
          tobias <- S.printingOf s registry "Tobias, Doomed Conqueror"
          giant <- S.printingOf s registry "Hill Giant"
          let (tid, gs0) = board tobias
              (b1, gs1) = S.addPermanent giant S.bob gs0
              stolen = S.giveControl b1 S.alice gs1
              after = kill tid (kill b1 stolen)
          Spec.assertEqWith s "bob's Giant and Tobias" (zombies after) 2

-- CR 122.1 / CR 608.2i: the counters an object HAD, read off a look-back count's
-- snapshot. CR 122.2 destroyed them as it left the battlefield and CR 613.4c had
-- already consumed them into the projected power the snapshot records, so the
-- only surviving record is CR 608.2h's, which Count.snapshotView's Moved arm
-- reads. GAMEPLAY LEVEL, since a stub has no CR 608.2h record to read.
--
-- Synthetic. Scryfall on 2026-08-27 finds no printing that counts the counters
-- on things that died: o:"died this turn" o:"counters on" returns eight cards,
-- every one of which PUTS counters, and o:"greatest number of counters" returns
-- none. Felisa, Fang of Silverquill and Angelic Sleuth read "the number of
-- counters it had on it" off the TRIGGER's own object, which reaches
-- Projection.viewWithLastKnownAnywhere through Binding.departedPermanent
-- instead -- a different question from this fold over the whole turn's deaths.
--
-- Synthetic Charnel Tally, {2}{B} Creature -- Zombie 2/2: "When this creature
-- dies, you gain X life, where X is the greatest number of counters among
-- creatures that died this turn."
--
-- THREE seats, and the biggest tally is on BOB's creature, so "creatures" and
-- "creatures you control" are different sentences. Every reading of the fold is
-- a different number: greatest 4, greatest among alice's 1, sum 5, members 3.
charnelTallySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
charnelTallySpec s registry =
  let withCounters n oid gs =
        gs
          { GameState.objects =
              Map.adjust
                (\obj -> obj {Object.counters = Map.insert CounterKind.PlusOnePlusOne n (Object.counters obj)})
                oid
                (GameState.objects gs)
          }
      board tally piker =
        let (tid, gs0) = S.addPermanent tally S.alice S.threePlayerGame
            (a1, gs1) = S.addPermanent piker S.alice gs0
            (b1, gs2) = S.addPermanent piker S.bob gs1
         in ( tid,
              a1,
              b1,
              gs2
                { GameState.turn =
                    (GameState.turn gs2)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            )
      -- Tobias' helper, and for its reason: one route to every death here, so
      -- the tallying death takes the same road as the deaths it counts.
      kill oid gs = S.runPure S.identityAnswer (S.markDamage oid 9 gs) Engine.priorityLoop
   in Spec.describe s "Synthetic Charnel Tally" $ do
        Spec.it s "CR 608.2h X is the GREATEST counter tally among the creatures that died" $ do
          tally <- S.printingOf s registry "Synthetic Charnel Tally"
          piker <- S.printingOf s registry "Goblin Piker"
          let (tid, a1, b1, gs0) = board tally piker
              counted = withCounters 4 b1 (withCounters 1 a1 gs0)
              dead = kill b1 (kill a1 counted)
              after = kill tid dead
          -- CR 613.4c on the board, which is what makes the counters real rather
          -- than a field the fixture wrote and nothing reads: a 2/1 Piker under
          -- four +1/+1 counters is a 6/5.
          Spec.assertEqWith s "bob's Piker is a 6/5 under its four counters" (S.powerToughnessOf b1 counted) (Just (6, 5))
          Spec.assertEqWith s "no life gained before the Tally dies" (S.lifeOf S.alice dead) (Just 20)
          Spec.assertEqWith s "4, not 1, 3 or 5 -- bob's four counters, the greatest tally" (S.lifeOf S.alice after) (Just 24)
          Spec.assertEqWith s "the Tally's death triggered once" (length (filter isAbilityTriggered (S.eventsOf after))) 1
          Spec.assertEqWith s "three creatures died, so a member count would read 3" (length (filter isDeath (S.zoneChangesOf after))) 3
        -- The control the case above cannot be read without: a fold that answered
        -- some fixed nonzero tally would pass there and fail here. Same board,
        -- same three deaths, same trigger -- the counters are the one difference.
        Spec.it s "CR 122.1 creatures that died with NO counters tally 0" $ do
          tally <- S.printingOf s registry "Synthetic Charnel Tally"
          piker <- S.printingOf s registry "Goblin Piker"
          let (tid, a1, b1, gs0) = board tally piker
              dead = kill b1 (kill a1 gs0)
              after = kill tid dead
          Spec.assertEqWith s "no life at all, not the 4 the counted board gains" (S.lifeOf S.alice after) (Just 20)
          Spec.assertEqWith s "and the trigger did fire, so the 0 is the fold's answer" (length (filter isAbilityTriggered (S.eventsOf after))) 1
          Spec.assertEqWith s "the same three deaths" (length (filter isDeath (S.zoneChangesOf after))) 3

isDeath :: ZoneChange.ZoneChange -> Bool
isDeath zc = ZoneChange.from zc == Zone.Battlefield && ZoneChange.to zc == Zone.Graveyard

isAbilityTriggered :: GameEvent.GameEvent -> Bool
isAbilityTriggered event = case event of
  GameEvent.AbilityTriggered {} -> True
  _ -> False

-- Finds as many matching cards as the search allows, off the head of the offered
-- list. It reads the engine's own cap, which is the number under test, rather
-- than searching for a card by name -- an answerer that picked by name would find
-- the same Plains again after a mutation and repair the assertion.
findsWhatItCan :: Prompt.Prompt r -> r
findsWhatItCan p = case p of
  Prompt.Search _ _ matches cap -> List.genericTake cap matches
  _ -> S.identityAnswer p

-- CR 110.2 with a MARGIN: Oreskos Explorer's atom (data/scenarios/count/cr-110-2-*)
-- asked for "at least two more" rather than "more". GAMEPLAY LEVEL because the
-- atom is answered by a rewrite inside Parun.Engine.Count.bakePerspective rather
-- than by Parun.Engine.Filter.matches, so a unit-level match would read the
-- vacuous False and prove nothing.
--
-- Surveyor's Scope, {2} Artifact: "{T}, Exile this artifact: Search your library
-- for up to X basic land cards, where X is the number of players who control at
-- least two more lands than you. Put those cards onto the battlefield, then
-- shuffle."
--
-- THREE SEATS: alice 2 lands, bob 4, carol 3 or 4, the pair of boards differing
-- in carol's fourth land alone:
--
--                              margin 2 (>=+2)   margin ignored (>)   nobody
--   alice 2, bob 4, carol 3          1                  2               0
--   alice 2, bob 4, carol 4          2                  2               0
--
-- Carol one ahead is the row that tells the margin from Oreskos's strict "more".
-- X is OBSERVED as the Forests alice controls afterwards: her library holds three
-- Forests and an Evolving Wilds, so the cap is never the library's, and the
-- nonbasic Wilds staying behind proves the basic filter still ran.
surveyorsScopeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
surveyorsScopeSpec s registry =
  let forestName = CardName.MkCardName (Text.pack "Forest")
      board carolLands = do
        scope <- S.printingOf s registry "Surveyor's Scope"
        plains <- S.printingOf s registry "Plains"
        forest <- S.printingOf s registry "Forest"
        island <- S.printingOf s registry "Island"
        swamp <- S.printingOf s registry "Swamp"
        wilds <- S.printingOf s registry "Evolving Wilds"
        let withLands = S.landsFor swamp S.carol carolLands (S.landsFor island S.bob 4 (S.landsFor plains S.alice 2 S.threePlayerGame))
            withLibrary = List.foldl' (\g p -> snd (S.addLibraryCard p S.alice g)) withLands [forest, forest, forest, wilds]
            (scopeId, withScope) = S.addPermanent scope S.alice withLibrary
        pure
          ( scopeId,
            withScope
              { GameState.turn =
                  (GameState.turn withScope)
                    { TurnRegisters.priority = Just S.alice
                    }
              },
            Face.activatedAbilities (S.combinedFace scope)
          )
      fire scopeId ability gs = S.runPure findsWhatItCan gs (do Activate.activateAbility S.alice scopeId ability; Stack.resolveTop)
      forests = S.countOnBattlefieldByName forestName S.alice
      inLibrary gs = length (Game.zoneMembers Zone.Library S.alice gs)
   in Spec.describe s "Surveyor's Scope" $ do
        -- The discriminating case: carol is ahead by one, which Oreskos's strict
        -- "more" would count and "at least two more" does not.
        Spec.it s "CR 110.2 a seat ONE land ahead is not two more; the seat two ahead is" $ do
          (scopeId, ready, abilities) <- board 3
          case abilities of
            [] -> Spec.assertFailure s "Surveyor's Scope should declare one activated ability"
            ability : _ -> do
              let after = fire scopeId ability ready
              Spec.assertEqWith s "only bob is two ahead, so one Forest found" (forests after) 1
              Spec.assertEqWith s "the Wilds and two Forests stayed behind" (inLibrary after) 3
              Spec.assertEqWith s "everything resolved" (TurnRegisters.stack (GameState.turn after)) []
        Spec.it s "CR 110.2 two seats each two lands ahead fetch two" $ do
          (scopeId, ready, abilities) <- board 4
          case abilities of
            [] -> Spec.assertFailure s "Surveyor's Scope should declare one activated ability"
            ability : _ -> do
              let after = fire scopeId ability ready
              Spec.assertEqWith s "bob and carol are both two ahead, so two Forests found" (forests after) 2
              Spec.assertEqWith s "the Wilds and one Forest stayed behind" (inLibrary after) 2

-- CR 113.7 / CR 608.2c: a count whose SCOPE names the player an ABILITY's slot
-- bound. Parun.Engine.Resolve.Slots.effectContext frames the resolution on the
-- ability's SOURCE, while its target is stamped on the ability object on the
-- stack, so Count.playersFor reading the source's own bindings found nothing
-- and the count came back unanswered -- a mill of nothing. A SPELL cannot show
-- it: its source and its stack object are one object. GAMEPLAY LEVEL, because
-- what is on trial is which object the resolution's slots are read off, which a
-- hand-built context would decide for the engine.
--
-- Keening Stone, {6} Artifact: "{5}, {T}: Target player mills X cards, where X is
-- the number of cards in that player's graveyard." Nothing else on the card, so
-- the target's graveyard is the only thing a case can be reading.
--
-- THREE SEATS with THREE DIFFERENT graveyards, because "that player", "you" and
-- "each player" are three sentences a two-seat board or an equal graveyard
-- collapses onto one. alice activates and holds 2 cards in her graveyard, bob --
-- the target -- 3 and carol 1, so the mill reads:
--
--   bob, the target       X = 3   graveyard 3 -> 6, library 10 -> 7
--   alice, the activator  X = 2
--   carol                 X = 1
--   every player at once  X = 6
--   unanswered            X = 0   graveyard 3,      library 10
--
-- Both milled libraries are stocked past the deepest of those readings, so the
-- library assertion measures the mill rather than CR 701.17b's floor at "as many
-- as possible".
keeningStoneSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
keeningStoneSpec s registry =
  let inZone zone pid gs = length (Game.zoneMembers zone pid gs)
      stock add printing pid n gs = List.foldl' (\g _ -> snd (add printing pid g)) gs [1 .. (n :: Int)]
      board = do
        stone <- S.printingOf s registry "Keening Stone"
        swamp <- S.printingOf s registry "Swamp"
        piker <- S.printingOf s registry "Goblin Piker"
        let (stoneId, withStone) = S.addPermanent stone S.alice (S.landsFor swamp S.alice 5 S.threePlayerGame)
            staged =
              stock S.addGraveyardCard piker S.carol 1
                . stock S.addGraveyardCard piker S.bob 3
                . stock S.addGraveyardCard piker S.alice 2
                . stock S.addLibraryCard piker S.alice 10
                $ stock S.addLibraryCard piker S.bob 10 withStone
        pure
          ( stoneId,
            staged
              { GameState.turn =
                  (GameState.turn staged)
                    { TurnRegisters.priority = Just S.alice
                    }
              },
            Face.activatedAbilities (S.combinedFace stone)
          )
      fire stoneId ability target gs = S.runPure (aimedAtPlayer target) gs (do Activate.activateAbility S.alice stoneId ability; Stack.resolveTop)
   in Spec.describe s "Keening Stone" $ do
        Spec.it s "CR 113.7 X counts the graveyard of the ABILITY's target, not of its source's bindings" $ do
          (stoneId, ready, abilities) <- board
          case abilities of
            [] -> Spec.assertFailure s "Keening Stone should declare one activated ability"
            ability : _ -> do
              let after = fire stoneId ability S.bob ready
              Spec.assertEqWith s "bob's graveyard took the three cards the count read" (inZone Zone.Graveyard S.bob after) 6
              Spec.assertEqWith s "and his library is three shallower" (inZone Zone.Library S.bob after) 7
              Spec.assertEqWith s "alice's two-card graveyard was not the one counted" (inZone Zone.Graveyard S.alice after) 2
              Spec.assertEqWith s "nor carol's one" (inZone Zone.Graveyard S.carol after) 1
        -- The TARGET axis, on a board differing from the one above in the target
        -- alone: aimed at alice the same ability mills two, her graveyard's depth
        -- and not bob's. A count read off the source would answer the same number
        -- on both boards.
        Spec.it s "CR 113.7 the same ability aimed at alice mills TWO, her own graveyard's depth" $ do
          (stoneId, ready, abilities) <- board
          case abilities of
            [] -> Spec.assertFailure s "Keening Stone should declare one activated ability"
            ability : _ -> do
              let after = fire stoneId ability S.alice ready
              Spec.assertEqWith s "alice's graveyard took two" (inZone Zone.Graveyard S.alice after) 4
              Spec.assertEqWith s "and her library is two shallower" (inZone Zone.Library S.alice after) 8
              Spec.assertEqWith s "bob, untargeted, milled nothing" (inZone Zone.Graveyard S.bob after) 3

-- CR 601.2c: fill every target slot with the candidate naming `pid`. The offered
-- set is FILTERED rather than answered with a hand-built recipient, so CR 608.2b's
-- re-read at resolution still finds the target.
aimedAtPlayer :: PlayerId.PlayerId -> Prompt.Prompt r -> r
aimedAtPlayer pid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> S.preferring (== Recipient.ToPlayer pid) sets
  _ -> S.identityAnswer p

-- CR 603.2b / CR 113.7: the TRIGGERED half of the Keening Stone group above --
-- a count whose scope names the player the trigger's own event bound. The
-- binding is stamped on the ability object on the stack (Binding.triggerPlayer),
-- never on the enchantment CR 113.7 makes the source, so a read off the source
-- answered nothing here exactly as it did for an activated ability.
--
-- Price of Knowledge, {6}{B} Enchantment: "Players have no maximum hand size. /
-- At the beginning of each opponent's upkeep, this enchantment deals damage to
-- that player equal to the number of cards in that player's hand." The first
-- clause is a PlayerEffect and nothing here reads it.
--
-- THREE SEATS with THREE DIFFERENT hands, the Keening Stone group's reason:
-- alice controls the enchantment and holds 2 cards, bob takes the upkeep and
-- holds 3, carol holds 1. bob takes 3 and every other reading is a different
-- number -- 2 for the controller's hand, 1 for carol's, 6 for the whole table, 0
-- for a count that never answered.
--
-- Every library is stocked, since the upkeep runs through the priority loop and a
-- CR 104.3c decking would end the game before the assertion.
priceOfKnowledgeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
priceOfKnowledgeSpec s registry =
  let stock printing pid n gs = List.foldl' (\g _ -> snd (S.addHandCard printing pid g)) gs [1 .. (n :: Int)]
      library printing pid n gs = List.foldl' (\g _ -> snd (S.addLibraryCard printing pid g)) gs [1 .. (n :: Int)]
      board = do
        price <- S.printingOf s registry "Price of Knowledge"
        piker <- S.printingOf s registry "Goblin Piker"
        let (_, withPrice) = S.addPermanent price S.alice S.threePlayerGame
        pure
          ( library piker S.carol 10
              . library piker S.bob 10
              . library piker S.alice 10
              . stock piker S.carol 1
              . stock piker S.bob 3
              $ stock piker S.alice 2 withPrice
          )
      upkeepOf pid gs =
        let upkeep = Phase.Beginning BeginningStep.Upkeep
            began =
              Event.recordEvent
                (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep pid))
                ( gs
                    { GameState.turn =
                        (GameState.turn gs)
                          { TurnRegisters.phase = upkeep,
                            TurnRegisters.activePlayer = pid
                          }
                    }
                )
            settled = S.runPure S.identityAnswer began Engine.settleForPriority
         in S.runPure S.identityAnswer settled Engine.priorityLoop
      lives gs = (S.lifeOf S.alice gs, S.lifeOf S.bob gs, S.lifeOf S.carol gs)
   in Spec.describe s "Price of Knowledge" $ do
        Spec.it s "CR 603.2b the damage counts the hand of the player the TRIGGER bound" $ do
          gs <- board
          let after = upkeepOf S.bob gs
          Spec.assertEqWith s "bob took 3: his own three cards, not alice's two" (lives after) (Just 20, Just 17, Just 20)
          Spec.assertEqWith s "bob still holds the three the count read" (S.handSize S.bob after) 3
          Spec.assertEqWith s "alice's two are nobody's business here" (S.handSize S.alice after) 2
          Spec.assertEqWith s "nor carol's one" (S.handSize S.carol after) 1

-- CR 603.4 with CR 113.7: priceOfKnowledgeSpec's question asked of the
-- INTERVENING "if" rather than of the resolution -- a condition whose count
-- scopes over the hand of the player the trigger's own event bound. Both checks
-- of the clause read it, CR 603.4's at trigger time
-- (Parun.Engine.Event.Trigger.interveningHolds) and CR 608.2a's re-check as the
-- ability resolves (Parun.Engine.Stack.interveningStillHolds), so a board that
-- reaches resolution drives both.
--
-- Ebony Owl Netsuke, {2} Artifact: "At the beginning of each opponent's upkeep,
-- if that player has seven or more cards in hand, this artifact deals 4 damage
-- to that player."
--
-- THREE SEATS and TWO BOARDS differing only in the hands, because the reading
-- this exists to exclude is the SOURCE's controller: the artifact is alice's,
-- and on each board alice's hand and bob's answer the clause differently. The
-- first holds bob over the threshold while alice is under it, the second the
-- other way round, and the 4 damage lands on bob in the first and on nobody in
-- the second. A read that never answered at all is a third reading, and it is
-- the first board that excludes it.
--
-- Every library is stocked, priceOfKnowledgeSpec's CR 104.3c reason.
ebonyOwlNetsukeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
ebonyOwlNetsukeSpec s registry =
  let stock printing pid n gs = List.foldl' (\g _ -> snd (S.addHandCard printing pid g)) gs [1 .. (n :: Int)]
      library printing pid n gs = List.foldl' (\g _ -> snd (S.addLibraryCard printing pid g)) gs [1 .. (n :: Int)]
      boardWith aliceHand bobHand = do
        netsuke <- S.printingOf s registry "Ebony Owl Netsuke"
        piker <- S.printingOf s registry "Goblin Piker"
        let (_, withNetsuke) = S.addPermanent netsuke S.alice S.threePlayerGame
        pure
          ( library piker S.carol 12
              . library piker S.bob 12
              . library piker S.alice 12
              . stock piker S.carol 2
              . stock piker S.bob bobHand
              $ stock piker S.alice aliceHand withNetsuke
          )
      upkeepOf pid gs =
        let upkeep = Phase.Beginning BeginningStep.Upkeep
            began =
              Event.recordEvent
                (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep pid))
                ( gs
                    { GameState.turn =
                        (GameState.turn gs)
                          { TurnRegisters.phase = upkeep,
                            TurnRegisters.activePlayer = pid
                          }
                    }
                )
            settled = S.runPure S.identityAnswer began Engine.settleForPriority
         in S.runPure S.identityAnswer settled Engine.priorityLoop
      lives gs = (S.lifeOf S.alice gs, S.lifeOf S.bob gs, S.lifeOf S.carol gs)
   in Spec.describe s "Ebony Owl Netsuke" $ do
        Spec.it s "CR 603.4 the intervening if reads the hand of the player the TRIGGER bound" $ do
          gs <- boardWith 3 9
          let after = upkeepOf S.bob gs
          Spec.assertEqWith s "bob took 4: his own nine cards cleared the threshold, though alice's three do not" (lives after) (Just 20, Just 16, Just 20)
          Spec.assertEqWith s "bob still holds the nine the count read" (S.handSize S.bob after) 9
          Spec.assertEqWith s "and alice the three that would have answered the other way" (S.handSize S.alice after) 3

-- CR 603.6c's origin with no destination: "left the battlefield this turn", read
-- over EventShape.MovedFrom. Every victim here goes to its owner's HAND, so a
-- shape that still named a graveyard destination would see none of them.
--
-- Insatiable Skittermaw {2}{B} Creature -- Insect Horror 2/2 (Oracle text checked
-- on Scryfall, 2026-09-25): "Void -- At the beginning of your end step, if a
-- nonland permanent left the battlefield this turn or a spell was warped this
-- turn, put a +1/+1 counter on this creature." Parun.CastSpec's Warp group drives
-- the second disjunct. Its boards differ in which permanent leaves: bob's Hill
-- Giant or his Mountain, bounced, or carol's Hill Giant as carol concedes (CR
-- 800.4a, which is CR 603.6c's other road off the battlefield).
--
-- Minthara, Merciless Soul (Oracle text checked on Scryfall, 2026-09-25): "At the
-- beginning of your end step, if a permanent you controlled left the battlefield
-- this turn, you get an experience counter." Its pair differs in who CONTROLS
-- bob's Hill Giant as it is bounced, so an owner read answers neither case.
leftBattlefieldSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
leftBattlefieldSpec s registry =
  let endStep = Phase.Ending EndingStep.EndStep
      library printing pid n gs = List.foldl' (\g _ -> snd (S.addLibraryCard printing pid g)) gs [1 .. (n :: Int)]
      -- As Raphael's (data/scenarios/count): the step's event recorded beside
      -- the phase.
      endStepOf gs =
        let began =
              Event.recordEvent
                (GameEvent.StepBegan (StepBegan.MkStepBegan endStep S.alice))
                ( gs
                    { GameState.turn =
                        (GameState.turn gs)
                          { TurnRegisters.phase = endStep,
                            TurnRegisters.activePlayer = S.alice
                          }
                    }
                )
            settled = S.runPure S.identityAnswer began Engine.settleForPriority
         in S.runPure S.identityAnswer settled Engine.priorityLoop
      bounce oid gs = S.runPure S.identityAnswer gs (Event.changeZone Settle.none oid Zone.Hand)
      board producer = do
        watcher <- S.printingOf s registry producer
        hillGiant <- S.printingOf s registry "Hill Giant"
        mountain <- S.printingOf s registry "Mountain"
        let (watcherId, withWatcher) = S.addPermanent watcher S.alice S.threePlayerGame
            (theirGiant, withTheirs) = S.addPermanent hillGiant S.bob withWatcher
            (theirMountain, withMountain) = S.addPermanent mountain S.bob withTheirs
            (_, withCarols) = S.addPermanent hillGiant S.carol withMountain
            stocked = library mountain S.carol 5 (library mountain S.bob 5 (library mountain S.alice 5 withCarols))
            ready =
              stocked
                { GameState.turn =
                    (GameState.turn stocked)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
        pure (watcherId, theirGiant, theirMountain, ready)
   in Spec.describe s "left the battlefield this turn" $ do
        Spec.it s "CR 603.6c Insatiable Skittermaw counts a nonland permanent bounced or leaving the game with its owner, and not a land" $ do
          (skittermawId, theirGiant, theirMountain, ready) <- board "Insatiable Skittermaw"
          let counters = S.counterOf CounterKind.PlusOnePlusOne skittermawId . endStepOf
              concede gs = S.runPure S.identityAnswer gs (Departure.leaveGame Departure.Type.Conceded S.carol)
          Spec.assertEqWith
            s
            "CR 603.6c bob's Hill Giant bounced and carol's leaving the game each make the counter; bob's Mountain bounced does not"
            (counters (bounce theirGiant ready), counters (concede ready), counters (bounce theirMountain ready))
            (1, 1, 0)
          Spec.assertEqWith s "setup: both went to bob's hand" (length (Game.zoneMembers Zone.Hand S.bob (bounce theirMountain (bounce theirGiant ready)))) 2
        -- CR 111.3 / 603.6c: a token ENTERING is logged as a Battlefield to
        -- Battlefield move (Event.recordMintedArrival), and nothing left.
        Spec.it s "CR 603.6c a nonland token entering is no permanent leaving, so Insatiable Skittermaw gets no counter" $ do
          (skittermawId, _, _, ready) <- board "Insatiable Skittermaw"
          hillGiant <- S.printingOf s registry "Hill Giant"
          let minted = S.runPure S.identityAnswer ready (Event.createTokens Settle.none S.bob (NonEmpty.singleton (Printing.card hillGiant, Nothing)) Nothing 1 TapState.Untapped Map.empty Nothing Set.empty)
          Spec.assertEqWith s "CR 603.6c a Hill Giant token entered and nothing left, so no counter" (S.counterOf CounterKind.PlusOnePlusOne skittermawId (endStepOf minted)) 0
          Spec.assertEqWith s "setup: the token is on the battlefield beside bob's Hill Giant" (length (Game.zoneMembers Zone.Battlefield S.bob minted)) 3
        Spec.it s "CR 603.6c Minthara counts a permanent alice controlled leaving, not the same one while bob controlled it" $ do
          (_, theirGiant, _, ready) <- board "Minthara, Merciless Soul"
          let experience = S.playerCounterOf PlayerCounterKind.Experience S.alice . endStepOf
              stolen = S.giveControl theirGiant S.alice ready
          Spec.assertEqWith
            s
            "CR 603.6c bob's Hill Giant under alice's control gets her an experience counter as it leaves; under bob's it does not"
            (experience (bounce theirGiant stolen), experience (bounce theirGiant ready))
            (1, 0)
        -- CR 730.4a's crossing records the zone the card left, and only a
        -- battlefield one is a permanent leaving the battlefield. The pair differs
        -- in where bob's Hill Giant sits as a subgame bob plays takes it.
        Spec.it s "CR 603.6c/730.4a Insatiable Skittermaw counts a Hill Giant a subgame takes from the battlefield, and not one it takes from a graveyard" $ do
          (skittermawId, theirGiant, _, ready) <- board "Insatiable Skittermaw"
          hillGiant <- S.printingOf s registry "Hill Giant"
          let (buriedGiant, withBuried) = S.addGraveyardCard hillGiant S.bob ready
              cross oid gs = Setup.applyCrossings (snd (Event.bringInFrom (Event.arrivalOf OutsideDestination.Hand) S.bob oid (Setup.subgameStateFrom S.bob gs))) gs
              counters = S.counterOf CounterKind.PlusOnePlusOne skittermawId . endStepOf
          Spec.assertEqWith
            s
            "CR 603.6c the battlefield Hill Giant leaving makes the counter; the graveyard one does not"
            (counters (cross theirGiant withBuried), counters (cross buriedGiant withBuried))
            (1, 0)
          Spec.assertEqWith s "setup: each crossing took its card out of the main game" (Map.member theirGiant (GameState.objects (cross theirGiant withBuried)), Map.member buriedGiant (GameState.objects (cross buriedGiant withBuried))) (False, False)

cost :: [ManaSymbol.ManaSymbol] -> ManaCost.ManaCost
cost = ManaCost.MkManaCost

red, blue :: ManaSymbol.ManaSymbol
red = ManaSymbol.OfType (ManaType.Colored Color.Red)
blue = ManaSymbol.OfType (ManaType.Colored Color.Blue)
