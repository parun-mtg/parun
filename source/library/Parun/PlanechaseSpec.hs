{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- | CR 901, the Planechase variant: Parun.Engine.Planechase and Parun.Engine.Plane,
-- with Parun.Types.Action's RollPlanarDie, Parun.Types.TriggerCondition's
-- ChaosEnsues, Parun.Types.Effect's Planeswalk and ChaosEnsues, and
-- Parun.Types.ReplacementEffect's PlaneswalkR.
module Parun.PlanechaseSpec where

import qualified Control.Monad as Monad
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
import qualified Parun.CastProhibitionSpec as CastProhibitionSpec
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.CombatRestriction as CombatRestriction
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Turn as Turn
import qualified Parun.GrandMeleeSpec as Melee
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway
import qualified Parun.Types.PlaneswalkCause as PlaneswalkCause
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Planechase" $ do
  -- CR 103.7 through the whole of Setup.newGame: after the opening hands, the
  -- starting player's top planar card is face up and the rest stay in the deck.
  Spec.it s "CR 103.7 a new game begins with the starting player's top plane face up" $ do
    forest <- S.printingOf s registry "Forest"
    academy <- S.printingOf s registry "Academy at Tolaria West"
    tazeem <- S.printingOf s registry "Tazeem"
    let alices = (Deck.fromCards (Map.singleton forest 20)) {Deck.sideDecks = Map.singleton SideDeck.Planar (Map.fromSet (const 1) (Set.fromList [academy, tazeem]))}
        bobs = Deck.fromCards (Map.singleton forest 20)
        started = S.runPure S.identityAnswer (Setup.emptyGame S.bothPlayers) (Setup.newGame (Resolve.performHandAction Resolve.noSubgame) ((S.alice, alices) :| [(S.bob, bobs)]))
    Spec.assertEqWith s "one plane is face up" (length (Planechase.faceUp started)) 1
    Spec.assertEqWith s "and the other is still alice's planar deck" (length (Planechase.deckOf S.alice started)) 1
    Spec.assertEqWith s "and neither is in her library" (length (Game.zoneMembers Zone.Library S.alice started)) 13

  -- CR 311.4 / 901.7 and CR 901.6: Academy at Tolaria West ("At the beginning of
  -- your end step, if you have no cards in hand, draw seven cards.") is alice's,
  -- but its controller is the planar controller -- the active player -- so on
  -- bob's turn it is bob who draws.
  Spec.it s "CR 901.6 the face-up plane's end-step trigger is the active player's" $ do
    board <- planarBoard s registry ["Academy at Tolaria West"]
    let alicesEnd = endStep S.alice board
        bobsEnd = endStep S.bob board
    Spec.assertEqWith s "CR 311.4 at alice's end step alice draws seven" (S.handSize S.alice alicesEnd, S.handSize S.bob alicesEnd) (7, 0)
    Spec.assertEqWith s "CR 901.6 at bob's end step bob draws seven, though alice owns the plane" (S.handSize S.alice bobsEnd, S.handSize S.bob bobsEnd) (0, 7)

  -- CR 311.4: a face-up plane's static abilities affect the game. Tazeem's
  -- "Creatures can't block" reaches bob's creature; in the planar deck it does
  -- not.
  Spec.it s "CR 311.4 a face-up Tazeem stops creatures from blocking" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- planarBoard s registry ["Tazeem", "Academy at Tolaria West"]
    buried <- planarBoard s registry ["Academy at Tolaria West", "Tazeem"]
    let (pikerId, withPiker) = S.addPermanent piker S.bob board
        (buriedPiker, withBuried) = S.addPermanent piker S.bob buried
    Spec.assertBool s (Set.member pikerId (CombatRestriction.cantBlock (Just S.bob) [pikerId] withPiker)) "CR 311.4 with Tazeem face up bob's creature can't block"
    Spec.assertBool s (not (Set.member buriedPiker (CombatRestriction.cantBlock (Just S.bob) [buriedPiker] withBuried))) "with Tazeem in the planar deck it can"

  -- CR 801.18 / 901.13: a plane is exempt from the limited range of influence
  -- option. Four seats at range 1, alice the planar controller with Tazeem
  -- ("Creatures can't block") face up, and carol two seats from her. The pair
  -- has Academy at Tolaria West face up instead and alice's Bedlam, printing
  -- the same words on an enchantment, which CR 801.10 keeps from carol's
  -- creature.
  Spec.it s "CR 801.18 a face-up Tazeem stops a creature outside the planar controller's range from blocking" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    bedlam <- S.printingOf s registry "Bedlam"
    planar <- seatedPlanarBoard s registry S.alice [(S.alice, ["Tazeem"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    unplanar <- seatedPlanarBoard s registry S.alice [(S.alice, ["Academy at Tolaria West"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (carols, withTazeem) = S.addPermanent piker S.carol planar
        (_, enchanted) = S.addPermanent bedlam S.alice unplanar
        (carolsToo, withBedlam) = S.addPermanent piker S.carol enchanted
    Spec.assertBool s (Set.member carols (CombatRestriction.cantBlock (Just S.carol) [carols] (S.withRange 1 withTazeem))) "CR 801.18 at range 1 carol's creature can't block under Tazeem"
    Spec.assertBool s (not (Set.member carolsToo (CombatRestriction.cantBlock (Just S.carol) [carolsToo] (S.withRange 1 withBedlam)))) "CR 801.10 at range 1 alice's Bedlam does not reach it"
    Spec.assertBool s (Set.member carolsToo (CombatRestriction.cantBlock (Just S.carol) [carolsToo] withBedlam)) "at an unlimited range Bedlam does"
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol (S.withRange 1 withTazeem))) "carol is outside alice's range"

  -- CR 805.10b / 901.12c: alice and dave, the planar team of a Two-Headed
  -- Giant game, attack together under City of the Daleks ("Whenever you
  -- attack, target opponent loses X life, where X is the number of artifacts
  -- you control."). The team's one combined attack triggers it once, X the
  -- team's two Ornithopters, so the opponents lose 2 in all; a trigger per
  -- attacking member would cost them 4. Every prompt answered, which a
  -- scenario's unscheduled second trigger cannot be.
  Spec.it s "CR 805.10b City of the Daleks triggers once for the planar team's combined attack" $ do
    thopter <- S.printingOf s registry "Ornithopter"
    planar <- seatedPlanarBoard s registry S.alice [(S.alice, ["City of the Daleks"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let giant gs = gs {GameState.match = (GameState.match gs) {MatchScope.settings = (MatchScope.settings (GameState.match gs)) {GameSettings.sharedTeamTurns = True, GameSettings.twoHeadedGiant = True}}}
        teamed = giant (S.inTeams [[S.alice, S.dave], [S.bob, S.carol]] planar)
        (_, withAlice) = S.addPermanent thopter S.alice teamed
        (_, staged) = S.addPermanent thopter S.dave withAlice
        board =
          staged
            { GameState.turn =
                (GameState.turn staged)
                  { TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.Combat CombatStep.BeginningOfCombat,
                    TurnRegisters.priority = Just S.alice,
                    TurnRegisters.remaining = S.phasesAfter (Phase.Combat CombatStep.BeginningOfCombat)
                  }
            }
        after = S.runCombat (S.attackTo S.bob) board
        lost = sum (Maybe.mapMaybe (\pid -> fmap (20 -) (S.lifeOf pid after)) [S.bob, S.carol])
    Spec.assertEqWith s "alice and dave each attacked" (fmap (Game.attackersDeclaredThisTurn after) [S.alice, S.dave]) [1, 1]
    Spec.assertEqWith s "the opponents lost 2, once" lost 2

  -- CR 801.18 / 901.13 for a plane's triggered ability. Four seats at range 1,
  -- alice the planar controller with Fields of Summer ("Whenever a player casts
  -- a spell, that player may gain 2 life.") face up. carol, two seats from her,
  -- casts Ancestral Recall on alice's turn: CR 801.11 would hide the cast from
  -- alice's ability and CR 801.10 keep carol from gaining, but the plane is
  -- exempt from both.
  Spec.it s "CR 801.18 Fields of Summer sees and reaches a caster outside the planar controller's range" $ do
    island <- S.printingOf s registry "Island"
    recall <- S.printingOf s registry "Ancestral Recall"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Fields of Summer"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (recallId, held) = S.addHandCard recall S.carol (S.landsFor island S.carol 1 board)
        ranged =
          S.withRange
            1
            ( (inMain S.alice held)
                { GameState.turn =
                    (GameState.turn (inMain S.alice held))
                      { TurnRegisters.priority = Just S.carol
                      }
                }
            )
        carolGains p = case p of
          Prompt.ChooseOptional _ pid _ _ _ _ -> if pid == S.carol then OptionalDecision.Exercises else OptionalDecision.Declines
          _ -> S.identityAnswer p
        gained = S.runPure carolGains ranged (S.cast S.carol recallId >> Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
    Spec.assertEqWith s "CR 801.18 carol gained 2 life off alice's plane, and alice none" (S.lifeOf S.carol gained, S.lifeOf S.alice gained) (Just 22, Just 20)
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- CR 801.18 for what a phenomenon's ability affects: the same four seats at
  -- range 1, and alice encounters Mutual Epiphany ("each player draws four
  -- cards"). carol, outside her range, draws four with everyone else.
  Spec.it s "CR 801.18 Mutual Epiphany draws four for a player outside the planar controller's range" $ do
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Academy at Tolaria West", "Mutual Epiphany", "Tazeem"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let walked = rollAndResolve 6 (S.withRange 1 (inMain S.alice board))
    Spec.assertEqWith s "CR 801.18 every seat drew four, carol included" (fmap (\x -> S.handSize x walked) [S.alice, S.bob, S.carol, S.dave]) [4, 4, 4, 4]

  -- CR 801.18 for a plane's sweep: the same four seats at range 1, Astral Arena
  -- ("Whenever chaos ensues, Astral Arena deals 2 damage to each creature.")
  -- face up, and a Goblin Piker each for bob, in alice's range, and carol, out
  -- of it. alice rolls chaos and both die.
  Spec.it s "CR 801.18 Astral Arena's chaos damages a creature outside the planar controller's range" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Astral Arena"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (_, withBobs) = S.addPermanent piker S.bob board
        (_, withCarols) = S.addPermanent piker S.carol withBobs
        chaos = rollAndResolve 5 (S.withRange 1 (inMain S.alice withCarols))
    Spec.assertEqWith s "CR 801.18 carol's Piker died with bob's" (fmap (\pid -> length (Game.zoneMembers Zone.Graveyard pid chaos)) [S.bob, S.carol]) [1, 1]

  -- CR 311.7's last case: Pools of Becoming's chaos ability reveals the top
  -- three cards of alice's planar deck -- Tazeem ("draw a card for each land
  -- you control"), The Dining Car and Agyrem -- and each one's chaos ability
  -- triggers; Panopticon ("draw a card"), fourth, is not revealed and does not.
  -- With one Forest, alice draws exactly one card: Pools' own chaos ability
  -- does not trigger again on the chaos ensuing for each revealed card. She
  -- puts the three on the bottom in the order she states.
  Spec.it s "CR 311.7 Pools of Becoming triggers each revealed plane's chaos ability" $ do
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Pools of Becoming", "Tazeem", "The Dining Car", "Agyrem", "Panopticon"]
    let (_, forested) = S.addPermanent forest S.alice board
        answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ArrangeLibraryArrivals {} -> [2, 1, 0]
          _ -> S.identityAnswer p
        chaos = S.runPure answer (inMain S.alice forested) (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 311.7 Tazeem's chaos drew one card and Panopticon's none" (S.handSize S.alice chaos) 1
    Spec.assertEqWith s "the revealed three are on the bottom in the stated order" (fmap (\oid -> fmap Face.name (Game.faceOf oid chaos)) (Planechase.deckOf S.alice chaos)) (fmap cardName ["Panopticon", "Agyrem", "The Dining Car", "Tazeem"])

  -- CR 311.7's last case and The Fertile Lands of Saulvinia's ruling: its chaos
  -- ability reveals Mutual Epiphany, a phenomenon, and then Panopticon ("draw a
  -- card"), and chaos ensues on Panopticon alone. alice draws exactly one card:
  -- the face-up Fertile Lands' own chaos ability does not trigger again, and
  -- Tazeem, unrevealed beneath, does not trigger. Both revealed cards go to the
  -- bottom.
  Spec.it s "CR 311.7 The Fertile Lands of Saulvinia makes chaos ensue on the revealed plane alone" $ do
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["The Fertile Lands of Saulvinia", "Mutual Epiphany", "Panopticon", "Tazeem"]
    let (_, forested) = S.addPermanent forest S.alice board
        chaos = rollAndResolve 5 (inMain S.alice forested)
    Spec.assertEqWith s "CR 311.7 Panopticon's chaos drew one card" (S.handSize S.alice chaos) 1
    Spec.assertEqWith s "the revealed two are on the bottom" (fmap (\oid -> fmap Face.name (Game.faceOf oid chaos)) (Planechase.deckOf S.alice chaos)) (fmap cardName ["Tazeem", "Mutual Epiphany", "Panopticon"])

  -- Norn's Seedcore's chaos ability ("Put the rest of the revealed cards on the
  -- bottom of your planar deck"): it reveals Spatial Merging, Mutual Epiphany, then Academy at
  -- Tolaria West, and alice planeswalks to Academy keeping Seedcore face up.
  -- The two phenomena go under Quicksilver Sea, unrevealed, in the order she
  -- states.
  Spec.it s "CR 401.4 Norn's Seedcore puts the revealed phenomena on the bottom in the stated order" $ do
    board <- planarBoard s registry ["Norn's Seedcore", "Spatial Merging", "Mutual Epiphany", "Academy at Tolaria West", "Quicksilver Sea"]
    let answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ArrangeLibraryArrivals {} -> [1, 0]
          _ -> S.identityAnswer p
        chaos = S.runPure answer (inMain S.alice board) (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "Seedcore and Academy are face up" (List.sort (faceUpNames chaos)) (fmap cardName ["Academy at Tolaria West", "Norn's Seedcore"])
    Spec.assertEqWith s "the revealed two are under Quicksilver Sea in the stated order" (deckNames S.alice chaos) (fmap cardName ["Quicksilver Sea", "Mutual Epiphany", "Spatial Merging"])

  -- CR 801.18 for a plane's target: the same four seats at range 1, Akoum
  -- ("Whenever chaos ensues, destroy target creature that isn't enchanted.")
  -- face up, and a Goblin Piker each for bob and carol. CR 801.4 and 801.5a
  -- would keep carol's out of alice's targets; the plane is exempt, so alice
  -- aims at it.
  Spec.it s "CR 801.18 Akoum's chaos targets a creature outside the planar controller's range" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Akoum"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (bobs, withBobs) = S.addPermanent piker S.bob board
        (carols, withCarols) = S.addPermanent piker S.carol withBobs
        ranged = S.withRange 1 (inMain S.alice withCarols)
        aimAtCarols :: Prompt.Prompt r -> r
        aimAtCarols p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((== Just carols) . Recipient.objectOf) . snd) sets
          _ -> S.identityAnswer p
        chaos = S.runPure aimAtCarols ranged (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 801.18 carol's Piker was destroyed and bob's was not" (fmap (\pid -> length (Game.zoneMembers Zone.Graveyard pid chaos)) [S.bob, S.carol]) [0, 1]
    Spec.assertBool s (List.elem bobs (Game.zoneMembers Zone.Battlefield S.bob chaos)) "bob's Piker is still on the battlefield"
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- CR 801.18 / 901.13 with CR 601.2c-d: the same four seats at range 1, alice's
  -- Grand Ossuary ("Whenever a creature dies, its controller distributes a
  -- number of +1/+1 counters equal to its power among any number of target
  -- creatures they control.") face up, and carol's Hill Giant dying beside two
  -- of her Goblin Pikers, bob holding a third. carol, outside alice's range,
  -- names her two Pikers and divides the three counters, two to the first; a
  -- division asked of alice would split them the other way.
  Spec.it s "CR 801.18 Grand Ossuary's dying creature's controller outside the planar controller's range chooses and divides" $ do
    giant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Grand Ossuary"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (dying, withGiant) = S.addPermanent giant S.carol board
        (first, withFirst) = S.addPermanent piker S.carol withGiant
        (second, withSecond) = S.addPermanent piker S.carol withFirst
        (bobs, withBobs) = S.addPermanent piker S.bob withSecond
        ranged = S.withRange 1 (inMain S.alice (S.markDamage dying 3 withBobs))
        share :: PlayerId.PlayerId -> Recipient.Recipient -> Natural.Natural
        share pid r = if (pid == S.carol) == (Recipient.objectOf r == Just first) then 2 else 1
        answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.AnnounceTargets _ _ _ offers -> fmap (const 2) offers
          Prompt.ChooseTargets _ _ _ sets -> fmap snd sets
          Prompt.ChooseDivision _ pid _ _ targets -> Map.fromList (fmap (\r -> (r, share pid r)) (NonEmpty.toList targets))
          _ -> S.identityAnswer p
        grown = S.runPure answer ranged (Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"
    Spec.assertEqWith s "CR 601.2d carol's division stands: two counters on her first Piker, one on her second, none on bob's" (fmap (\oid -> S.counterOf CounterKind.PlusOnePlusOne oid grown) [first, second, bobs]) [2, 1, 0]

  -- CR 311.7 with Grand Ossuary's chaos ability and its ruling: alice's Hill
  -- Giant carries a +1/+1 counter and bob holds a Goblin Piker. Each exiles
  -- their own, and the Saprolings count each player's own creatures' last known
  -- power: four for alice, two for bob. Then alice planeswalks to Academy at
  -- Tolaria West.
  Spec.it s "CR 311.7 Grand Ossuary's chaos makes each player Saprolings for the power they exiled, then planeswalks" $ do
    giant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    board <- planarBoard s registry ["Grand Ossuary", "Academy at Tolaria West"]
    let (alices, withGiant) = S.addPermanent giant S.alice board
        (bobs, withPiker) = S.addPermanent piker S.bob (S.addCounter CounterKind.PlusOnePlusOne 1 alices withGiant)
        chaos = rollAndResolve 5 (inMain S.alice withPiker)
        saprolings pid = length (filter (\x -> elem x (S.tokensOf chaos)) (Game.zoneMembers Zone.Battlefield pid chaos))
    Spec.assertEqWith s "both creatures are in exile" (fmap (\x -> S.onBattlefield x chaos) [alices, bobs], fmap (\pid -> length (Game.zoneMembers Zone.Exile pid chaos)) [S.alice, S.bob]) ([False, False], [1, 1])
    Spec.assertEqWith s "alice made four Saprolings and bob two" (fmap saprolings [S.alice, S.bob]) [4, 2]
    Spec.assertEqWith s "CR 701.31 then alice planeswalked" (faceUpNames chaos) [cardName "Academy at Tolaria West"]

  -- CR 801.18 for an ability whose plane has left: on bob's turn alice's Akoum
  -- is face up, and bob rolls chaos and aims at dave's Goblin Piker, two seats
  -- from him at range 1. alice then concedes with the ability on the stack:
  -- Akoum leaves the game with her and bob turns up his Academy at Tolaria West
  -- (CR 901.10). CR 608.2b's re-check reads Akoum's last known information, so
  -- the ability is still a plane's: dave's Piker is not cut by bob's range, and
  -- it is destroyed.
  Spec.it s "CR 801.18 Akoum's chaos still reaches outside the range after Akoum leaves the game" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Akoum"]), (S.bob, ["Academy at Tolaria West"]), (S.carol, []), (S.dave, [])]
    let (daves, withDaves) = S.addPermanent piker S.dave board
        ranged = S.withRange 1 (inMain S.bob withDaves)
        answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((== Just daves) . Recipient.objectOf) . snd) sets
          _ -> conceding S.alice p
        gone = S.runPure answer ranged (Planechase.roll S.manaPerformer S.bob >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 801.18 dave's Piker was destroyed" (Set.member daves (GameState.battlefield gone), length (Game.zoneMembers Zone.Graveyard S.dave gone)) (False, 1)
    Spec.assertBool s (notElem S.alice (Game.stillPlaying gone)) "alice has left the game"
    Spec.assertEqWith s "CR 901.10 bob's Academy replaced Akoum" (faceUpNames gone) [cardName "Academy at Tolaria West"]
    Spec.assertBool s (not (Game.inRangeOf S.bob S.dave gone)) "dave is still outside bob's range (CR 801.2c)"

  -- CR 801.18 for a per-opponent target slot: the same four seats at range 1,
  -- The Moonbase ("Whenever chaos ensues, for each opponent, choose up to one
  -- target creature card in that player's graveyard. Put those cards onto the
  -- battlefield face down under your control. They're 2/2 Cyberman artifact
  -- creatures.") face up, and a Goblin Piker in bob's graveyard and in carol's.
  -- CR 801.5a would give carol, outside alice's range, no slot and her
  -- graveyard no card to offer; the plane is exempt, so both enter under alice.
  Spec.it s "CR 801.18 The Moonbase's chaos takes a card from the graveyard of an opponent outside the planar controller's range" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["The Moonbase"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (_, withBobs) = S.addGraveyardCard piker S.bob board
        (_, withCarols) = S.addGraveyardCard piker S.carol withBobs
        ranged = S.withRange 1 (inMain S.alice withCarols)
        takeEverything :: Prompt.Prompt r -> r
        takeEverything p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ChooseTargets _ _ _ sets -> fmap snd sets
          _ -> S.identityAnswer p
        chaos = S.runPure takeEverything ranged (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        cybermen = filter (\oid -> (Projection.controllerOf oid chaos == Just S.alice) && maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid chaos)) (Set.toList (GameState.battlefield chaos))
    Spec.assertEqWith s "CR 801.18 carol's Piker left her graveyard with bob's" (fmap (\pid -> length (Game.zoneMembers Zone.Graveyard pid chaos)) [S.bob, S.carol]) [0, 0]
    Spec.assertEqWith s "both entered face down under alice" (length cybermen) 2
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- CR 801.18 for a plane's "from a graveyard": the same four seats at range 1,
  -- Strixhaven ("Whenever chaos ensues, return up to one target instant or
  -- sorcery card from a graveyard to its owner's hand.") face up, and Ancestral
  -- Recall in carol's graveyard. CR 801.4 would keep carol's graveyard out of
  -- alice's pool; the plane is exempt, so the card goes back to carol's hand.
  Spec.it s "CR 801.18 Strixhaven's chaos returns a card from the graveyard of a player outside the planar controller's range" $ do
    recall <- S.printingOf s registry "Ancestral Recall"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Strixhaven"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (_, withRecall) = S.addGraveyardCard recall S.carol board
        ranged = S.withRange 1 (inMain S.alice withRecall)
        takeEverything :: Prompt.Prompt r -> r
        takeEverything p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ChooseTargets _ _ _ sets -> fmap snd sets
          _ -> S.identityAnswer p
        chaos = S.runPure takeEverything ranged (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 801.18 Ancestral Recall went from carol's graveyard to her hand" (length (Game.zoneMembers Zone.Graveyard S.carol chaos), S.handSize S.carol chaos) (0, 1)
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- CR 801.18 / 701.38a for a plane's vote: the same four seats at range 1,
  -- Prime Minister's Cabinet Room ("Will of the council -- Whenever chaos
  -- ensues, starting with you, each player votes for a creature you don't
  -- control. Exile each creature with the most votes or tied for most votes.")
  -- face up, and a creature each for bob, carol and dave. alice votes for bob's
  -- Goblin Piker, bob for carol's Llanowar Elves, carol for bob's Piker and dave
  -- for his own Hill Giant. carol, outside alice's range, votes too: the Piker
  -- has two votes and is exiled alone, where without her ballot all three tie.
  Spec.it s "CR 801.18 Prime Minister's Cabinet Room's vote is cast by a player outside the planar controller's range" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    elves <- S.printingOf s registry "Llanowar Elves"
    giant <- S.printingOf s registry "Hill Giant"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Prime Minister's Cabinet Room"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (bobs, withBobs) = S.addPermanent piker S.bob board
        (carols, withCarols) = S.addPermanent elves S.carol withBobs
        (daves, withDaves) = S.addPermanent giant S.dave withCarols
        ranged = S.withRange 1 (inMain S.alice withDaves)
        ballots = Map.fromList [(S.alice, bobs), (S.bob, carols), (S.carol, bobs), (S.dave, daves)]
        voting :: Prompt.Prompt r -> r
        voting p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ChooseVote _ pid _ offered _ -> Just (Maybe.fromMaybe (NonEmpty.head offered) (List.find (\choice -> fmap BallotChoice.ForObject (Map.lookup pid ballots) == Just choice) (NonEmpty.toList offered)))
          _ -> S.identityAnswer p
        chaos = S.runPure voting ranged (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 801.18 carol's ballot left bob's Piker the one creature exiled" (fmap (\x -> Set.member x (GameState.battlefield chaos)) [bobs, carols, daves]) [False, True, True]
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- CR 614.1a / 614.6 with CR 801.18: four seats at range 1 and alice's The
  -- Doctor's Tomb ("If a creature would die, instead exile it and that
  -- creature's controller loses 2 life.") face up. carol's Goblin Piker, outside
  -- alice's range, and bob's, under dave's control, are destroyed: both are
  -- exiled, and carol and dave, their controllers, each lose 2.
  Spec.it s "CR 614.6 The Doctor's Tomb exiles a dying creature and its controller loses 2, outside the planar controller's range too" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["The Doctor's Tomb"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (carols, withCarols) = S.addPermanent piker S.carol board
        (bobs, withBobs) = S.addPermanent piker S.bob withCarols
        ranged = S.withRange 1 (inMain S.alice (S.giveControl bobs S.dave withBobs))
        died = S.runPure S.identityAnswer ranged (Event.destroy Settle.none Regenerability.Regenerable [carols, bobs] >> Engine.settleForPriority)
    Spec.assertEqWith s "both Pikers were exiled and neither reached a graveyard" (fmap (\pid -> (length (Game.zoneMembers Zone.Exile pid died), length (Game.zoneMembers Zone.Graveyard pid died))) [S.bob, S.carol]) [(1, 0), (1, 0)]
    Spec.assertEqWith s "CR 614.6 carol and dave, the controllers, lost 2 each" (fmap (\x -> S.lifeOf x died) [S.alice, S.bob, S.carol, S.dave]) (fmap Just [20, 20, 18, 18])
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- CR 801.18 / 901.13 for a plane's redistribution: the same four seats at
  -- range 1, The Doctor's Tomb face up, and carol at 7. alice rolls chaos and
  -- swaps her total with carol's, two seats away.
  Spec.it s "CR 801.18 The Doctor's Tomb's chaos redistributes the life total of a player outside the planar controller's range" $ do
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["The Doctor's Tomb"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let ranged = S.withRange 1 (inMain S.alice board {GameState.players = Map.adjust (\p -> p {Player.life = 7}) S.carol (GameState.players board)})
        swapping :: Prompt.Prompt r -> r
        swapping p = case p of
          Prompt.RollDie _ -> 5
          Prompt.ChooseRedistribution {} -> Map.fromList [(S.alice, S.carol), (S.carol, S.alice)]
          _ -> S.identityAnswer p
        chaos = S.runPure swapping ranged (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 801.18 alice and carol swapped totals" (fmap (\x -> S.lifeOf x chaos) [S.alice, S.bob, S.carol, S.dave]) (fmap Just [7, 20, 20, 20])
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- CR 113.6p / 901.7: a face-up plane's player ability functions from the
  -- command zone. The Lux Foundation Library's "Players have no maximum hand
  -- size" reaches bob; in the planar deck it does not.
  Spec.it s "CR 901.7 a face-up plane's player ability affects the game" $ do
    board <- planarBoard s registry ["The Lux Foundation Library", "Academy at Tolaria West"]
    buried <- planarBoard s registry ["Academy at Tolaria West", "The Lux Foundation Library"]
    Spec.assertEqWith s "CR 901.7 with the Library face up bob has no maximum hand size" (PlayerEffect.maximumHandSize S.bob board) Nothing
    Spec.assertEqWith s "with it in the planar deck his is seven" (PlayerEffect.maximumHandSize S.bob buried) (Just 7)

  -- CR 305.2 / 901.7: Naya's "You may play any number of lands on each of your
  -- turns", face up, lets alice play all five Mountains in her hand; with Naya
  -- in the planar deck CR 305.2's one stands.
  Spec.it s "CR 305.2 a face-up Naya lets the planar controller play any number of lands" $ do
    mountain <- S.printingOf s registry "Mountain"
    board <- planarBoard s registry ["Naya", "Academy at Tolaria West"]
    buried <- planarBoard s registry ["Academy at Tolaria West", "Naya"]
    let withHand gs = inMain S.alice (List.foldl' (\g _ -> snd (S.addHandCard mountain S.alice g)) gs [1 .. 5 :: Int])
        played = CastProhibitionSpec.playEveryLand (withHand board)
        held = CastProhibitionSpec.playEveryLand (withHand buried)
    Spec.assertEqWith s "CR 305.2 under Naya all five Mountains landed" (S.countOnBattlefieldByName (S.printingName mountain) S.alice played) 5
    Spec.assertEqWith s "with Naya in the planar deck only one did" (S.countOnBattlefieldByName (S.printingName mountain) S.alice held) 1
    Spec.assertEqWith s "and four are still in her hand" (S.handSize S.alice held) 4

  -- CR 801.18 for a player ability: four seats at range 1, alice the planar
  -- controller with The Lux Foundation Library face up, and carol two seats
  -- from her. The pair has Academy at Tolaria West face up instead and alice's
  -- Price of Knowledge, printing the same words on an enchantment, which CR
  -- 801.10 keeps from carol.
  Spec.it s "CR 801.18 a face-up plane's player ability reaches a player outside the planar controller's range" $ do
    price <- S.printingOf s registry "Price of Knowledge"
    planar <- seatedPlanarBoard s registry S.alice [(S.alice, ["The Lux Foundation Library"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    unplanar <- seatedPlanarBoard s registry S.alice [(S.alice, ["Academy at Tolaria West"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (_, enchanted) = S.addPermanent price S.alice unplanar
    Spec.assertEqWith s "CR 801.18 at range 1 carol has no maximum hand size under the Library" (PlayerEffect.maximumHandSize S.carol (S.withRange 1 planar)) Nothing
    Spec.assertEqWith s "CR 801.10 at range 1 alice's Price of Knowledge leaves carol's at seven" (PlayerEffect.maximumHandSize S.carol (S.withRange 1 enchanted)) (Just 7)
    Spec.assertEqWith s "at an unlimited range it reaches her" (PlayerEffect.maximumHandSize S.carol enchanted) Nothing

  -- CR 116.2i / 901.9: the active player, in a main phase with an empty stack,
  -- may roll the planar die; the first roll of the turn is free and the second
  -- costs {1}.
  Spec.it s "CR 901.9 the planar die is the active player's special action, and each roll costs one more" $ do
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Academy at Tolaria West"]
    let main = inMain S.alice board
        rolledOnce = S.runPure (rolling 1) main (Planechase.roll S.manaPerformer S.alice)
        (_, withForest) = S.addPermanent forest S.alice rolledOnce
    Spec.assertBool s (elem Action.Type.RollPlanarDie (Action.legalActions S.alice main)) "CR 116.2i the active player may roll"
    Spec.assertBool
      s
      ( notElem
          Action.Type.RollPlanarDie
          ( Action.legalActions
              S.bob
              ( main
                  { GameState.turn =
                      (GameState.turn main)
                        { TurnRegisters.priority = Just S.bob
                        }
                  }
              )
          )
      )
      "and a player whose turn it isn't may not"
    Spec.assertBool s (elem (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.RollDice S.alice)) (S.eventsOf rolledOnce)) "CR 901.9d the roll is a die roll"
    Spec.assertBool s (notElem Action.Type.RollPlanarDie (Action.legalActions S.alice rolledOnce)) "CR 901.9 with no mana the second roll is not offered"
    Spec.assertBool s (elem Action.Type.RollPlanarDie (Action.legalActions S.alice withForest)) "and with a Forest to pay {1} it is"

  -- CR 901.9b / 311.7: the chaos symbol sets off Academy at Tolaria West's
  -- "Whenever chaos ensues, discard your hand." A blank face does nothing.
  Spec.it s "CR 311.7 rolling the chaos symbol triggers the plane's chaos ability" $ do
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Academy at Tolaria West"]
    let (_, one) = S.addHandCard forest S.alice (inMain S.alice board)
        (_, stocked) = S.addHandCard forest S.alice one
        chaos = rollAndResolve 5 stocked
        blank = rollAndResolve 1 stocked
    Spec.assertEqWith s "CR 311.7 chaos: alice discards her hand" (S.handSize S.alice chaos) 0
    Spec.assertEqWith s "CR 901.9a a blank face: she keeps it" (S.handSize S.alice blank) 2

  -- CR 901.8 / 701.31b: the Planeswalker symbol triggers the planeswalking
  -- ability, which puts Academy on the bottom as a new object (CR 311.6) and
  -- turns Tazeem face up.
  Spec.it s "CR 901.8 rolling the Planeswalker symbol planeswalks to the next plane" $ do
    board <- planarBoard s registry ["Academy at Tolaria West", "Tazeem"]
    let main = inMain S.alice board
        walked = rollAndResolve 6 main
        blank = rollAndResolve 1 main
        names gs = fmap (\oid -> fmap Face.name (Game.faceOf oid gs)) (Planechase.faceUp gs)
        academyBefore = Planechase.faceUp main
    Spec.assertEqWith s "CR 701.31b Tazeem is the face-up plane" (names walked) [Just (CardName.MkCardName (Text.pack "Tazeem"))]
    Spec.assertEqWith s "and Academy is on the bottom of the planar deck" (fmap (\oid -> fmap Face.name (Game.faceOf oid walked)) (Planechase.deckOf S.alice walked)) [Just (CardName.MkCardName (Text.pack "Academy at Tolaria West"))]
    Spec.assertBool s (all (\oid -> Maybe.isNothing (Game.lookupObject oid walked)) academyBefore) "CR 311.6 as a new object"
    Spec.assertEqWith s "a blank face leaves Academy face up" (names blank) [Just (CardName.MkCardName (Text.pack "Academy at Tolaria West"))]

  -- CR 901.8: "controlled by the player whose planar die roll caused it to
  -- trigger", and with no source. Three seats, bob active and rolling, so a
  -- gather that gave every player the trigger, or gave it to the first seat,
  -- answers differently.
  Spec.it s "CR 901.8 the planeswalking ability is the roller's alone, with no source" $ do
    board <- seatedPlanarBoard s registry S.bob [(S.alice, ["Academy at Tolaria West"]), (S.bob, ["Tazeem", "Academy at Tolaria West"]), (S.carol, ["Tazeem"])]
    let placed = S.runPure (rolling 6) (inMain S.bob board) (Planechase.roll S.manaPerformer S.bob >> Engine.placePendingTriggers [])
        walker oid = case fmap Object.source (Game.lookupObject oid placed) of
          Just (Source.OfInherentTrigger inherent) -> Just (InherentTriggerSource.controller inherent)
          _ -> Nothing
    Spec.assertEqWith s "one sourceless planeswalking ability, bob's" (fmap walker (TurnRegisters.stack (GameState.turn placed))) [Just S.bob]

  -- CR 901.15a / 901.15c: under the single planar deck option alice's two
  -- planes and bob's Caldaia make one deck. bob, who brought only the Caldaia,
  -- turned up alice's Academy as the starting plane and planeswalks from it to
  -- her Tazeem; his own deck would have turned up the Caldaia. The Academy goes
  -- to the bottom of the communal deck, not to a deck of bob's.
  Spec.it s "CR 901.15c a player's planar deck is the communal one" $ do
    board <- communalBoard s registry S.bob ["Academy at Tolaria West", "Tazeem", "The Caldaia"] [(S.alice, ["Academy at Tolaria West", "Tazeem"]), (S.bob, ["The Caldaia"])]
    let walked = S.runPure (rolling 6) (inMain S.bob board) (Planechase.roll S.manaPerformer S.bob >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 901.15a one deck under both seats" (deckNames S.alice board, deckNames S.bob board) ([cardName "Tazeem", cardName "The Caldaia"], [cardName "Tazeem", cardName "The Caldaia"])
    Spec.assertEqWith s "CR 701.31b bob planeswalks to alice's Tazeem" (faceUpNames walked) [cardName "Tazeem"]
    Spec.assertEqWith s "CR 901.15c and Academy goes to the bottom of the communal deck" (deckNames S.bob walked) [cardName "The Caldaia", cardName "Academy at Tolaria West"]

  -- CR 901.15b / 800.4p: alice brought the whole communal deck and concedes as
  -- the active player. The designation passes to bob first, so alice owns no
  -- card in the deck as she leaves; her face-up Academy leaves with her (CR
  -- 901.10) and bob turns up Tazeem.
  Spec.it s "CR 901.15b the communal planar deck stays when the player who brought it leaves" $ do
    board <- communalBoard s registry S.alice ["Academy at Tolaria West", "Tazeem", "The Caldaia"] [(S.alice, ["Academy at Tolaria West", "Tazeem", "The Caldaia"]), (S.bob, []), (S.carol, [])]
    let gone = S.runPure (conceding S.alice) (inMain S.alice board) Engine.priorityLoop
    Spec.assertBool s (notElem S.alice (Game.stillPlaying gone)) "alice has left the game"
    Spec.assertEqWith s "CR 901.10 bob turns up Tazeem in place of alice's Academy" (faceUpNames gone) [cardName "Tazeem"]
    Spec.assertEqWith s "CR 901.15b and the Caldaia is still in the deck" (deckNames S.bob gone) [cardName "The Caldaia"]

  -- docs/decisions/who-owns-a-face-up-card-off-the-communal-planar-deck.md:
  -- bob turned up the starting Academy from alice's cards, so it is his, and
  -- leaves with him when he concedes on carol's turn. carol turns up Tazeem.
  Spec.it s "CR 901.15b a face-up card is owned by the planar controller who turned it up" $ do
    board <- communalBoard s registry S.bob ["Academy at Tolaria West", "Tazeem", "The Caldaia"] [(S.alice, ["Academy at Tolaria West", "Tazeem", "The Caldaia"]), (S.bob, []), (S.carol, [])]
    let gone = S.runPure (conceding S.bob) (inMain S.carol board) Engine.priorityLoop
        owners gs = fmap (\oid -> fmap Object.owner (Game.lookupObject oid gs)) (Planechase.faceUp gs)
    Spec.assertEqWith s "bob owns the starting Academy" (owners board) [Just S.bob]
    Spec.assertBool s (notElem S.bob (Game.stillPlaying gone)) "bob has left the game"
    Spec.assertEqWith s "CR 901.10 carol turns up Tazeem in place of bob's Academy" (fmap (\oid -> (fmap Face.name (Game.faceOf oid gone), fmap Object.owner (Game.lookupObject oid gone))) (Planechase.faceUp gone)) [(cardName "Tazeem", Just S.carol)]
    Spec.assertEqWith s "and the Caldaia is still in the deck" (deckNames S.carol gone) [cardName "The Caldaia"]

  -- CR 312.5 / 704.6f: alice rolls the Planeswalker symbol and planeswalks
  -- from Academy at Tolaria West to Mutual Epiphany ("When you encounter Mutual
  -- Epiphany, each player draws four cards."). Its ability resolves, and the
  -- state-based action then planeswalks her on to Tazeem.
  Spec.it s "CR 312.5 encountering Mutual Epiphany draws each player four, then CR 704.6f planeswalks away" $ do
    board <- planarBoard s registry ["Academy at Tolaria West", "Mutual Epiphany", "Tazeem"]
    let walked = rollAndResolve 6 (inMain S.alice board)
    Spec.assertEqWith s "CR 312.5 alice and bob each drew four" (S.handSize S.alice walked, S.handSize S.bob walked) (4, 4)
    Spec.assertEqWith s "CR 704.6f Tazeem is the face-up plane" (faceUpNames walked) [cardName "Tazeem"]
    Spec.assertEqWith s "and Academy then Mutual Epiphany are on the bottom of the planar deck" (deckNames S.alice walked) [cardName "Academy at Tolaria West", cardName "Mutual Epiphany"]

  -- CR 312.7 / 704.6f: "isn't the source of a triggered ability that has
  -- triggered but not yet left the stack". Once the planeswalking ability has
  -- resolved, the settle that follows checks state-based actions before it
  -- puts the encounter ability on the stack; Mutual Epiphany stays face up
  -- through both.
  Spec.it s "CR 704.6f a phenomenon stays face up while its encounter ability has triggered" $ do
    board <- planarBoard s registry ["Academy at Tolaria West", "Mutual Epiphany", "Tazeem"]
    let pending = S.runPure (rolling 6) (inMain S.alice board) (Planechase.roll S.manaPerformer S.alice >> Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
    Spec.assertEqWith s "CR 704.6f Mutual Epiphany is still face up" (faceUpNames pending) [cardName "Mutual Epiphany"]
    Spec.assertEqWith s "with its ability on the stack and nobody's hand drawn" (length (TurnRegisters.stack (GameState.turn pending)), S.handSize S.alice pending, S.handSize S.bob pending) (1, 0, 0)

  -- CR 901.5: the starting player puts a phenomenon on the bottom while
  -- finding the starting plane, and no ability of it triggers. A regression
  -- fence: CR 312.6 makes the bottomed card a new object, which no ability
  -- triggered on the old one could reach anyway.
  Spec.it s "CR 901.5 a phenomenon passed over for the starting plane does not trigger" $ do
    board <- planarBoard s registry ["Mutual Epiphany", "Academy at Tolaria West"]
    let settled = S.runPure S.identityAnswer (inMain S.alice board) Engine.settleForPriority
    Spec.assertEqWith s "CR 901.5 nobody drew" (S.handSize S.alice settled, S.handSize S.bob settled) (0, 0)
    Spec.assertEqWith s "and Academy is the starting plane" (faceUpNames settled) [cardName "Academy at Tolaria West"]

  -- CR 901.10 / 312.5: bob, the active player, concedes while his Academy is
  -- face up. carol, the new planar controller, turns up her Mutual Epiphany,
  -- which is encountering it: alice and carol draw four, and carol then
  -- planeswalks on to her Tazeem.
  Spec.it s "CR 901.10 a phenomenon turned up when a plane's owner leaves is encountered" $ do
    board <- seatedPlanarBoard s registry S.bob [(S.alice, ["Tazeem"]), (S.bob, ["Academy at Tolaria West"]), (S.carol, ["Mutual Epiphany", "Tazeem"])]
    let gone = S.runPure (conceding S.bob) (inMain S.bob board) Engine.priorityLoop
    Spec.assertEqWith s "CR 312.5 alice and carol each drew four" (S.handSize S.alice gone, S.handSize S.carol gone) (4, 4)
    Spec.assertEqWith s "CR 704.6f carol's Tazeem is face up" (fmap (\oid -> (fmap Face.name (Game.faceOf oid gone), fmap Object.owner (Game.lookupObject oid gone))) (Planechase.faceUp gone)) [(cardName "Tazeem", Just S.carol)]

  -- CR 901.10b: alice's Mutual Epiphany ability is on the stack when she
  -- concedes. The card leaves with her and bob, the next planar controller,
  -- turns up his Tazeem (CR 901.10), but the ability stays, now bob's, and bob
  -- and carol each draw four.
  Spec.it s "CR 901.10b a phenomenon's ability stays on the stack when its owner leaves" $ do
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Academy at Tolaria West", "Mutual Epiphany"]), (S.bob, ["Tazeem"]), (S.carol, [])]
    let pending = S.runPure (rolling 6) (inMain S.alice board) (Planechase.roll S.manaPerformer S.alice >> Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
        controllers = fmap (\x -> Projection.controllerOf x pending) (TurnRegisters.stack (GameState.turn pending))
        gone = S.runPure (conceding S.alice) pending Engine.priorityLoop
    Spec.assertEqWith s "CR 901.10b bob and carol each drew four" (S.handSize S.bob gone, S.handSize S.carol gone) (4, 4)
    Spec.assertBool s (notElem S.alice (Game.stillPlaying gone)) "alice has left the game"
    Spec.assertEqWith s "CR 901.10 bob's Tazeem is face up" (fmap (\oid -> (fmap Face.name (Game.faceOf oid gone), fmap Object.owner (Game.lookupObject oid gone))) (Planechase.faceUp gone)) [(cardName "Tazeem", Just S.bob)]
    Spec.assertEqWith s "the ability was alice's while she played" controllers [Just S.alice]

  -- CR 707.10 against CR 901.10b: alice encounters Mutual Epiphany and bob
  -- copies its ability with Return the Favor's first mode. alice is still
  -- playing, so the copy is bob's rather than the planar controller's.
  Spec.it s "CR 707.10 a copy of a phenomenon's ability is its copier's while the phenomenon's owner plays" $ do
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Academy at Tolaria West", "Mutual Epiphany"]), (S.bob, ["Tazeem"])]
    favor <- S.printingOf s registry "Return the Favor"
    mountain <- S.printingOf s registry "Mountain"
    let pending = S.runPure (rolling 6) (inMain S.alice board) (Planechase.roll S.manaPerformer S.alice >> Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
        (favorId, withFavor) =
          S.addHandCard
            favor
            S.bob
            ( (S.landsFor mountain S.bob 3 pending)
                { GameState.turn =
                    (GameState.turn (S.landsFor mountain S.bob 3 pending))
                      { TurnRegisters.priority = Just S.bob
                      }
                }
            )
        copying :: Prompt.Prompt r -> r
        copying p = case p of
          Prompt.ChooseModes {} -> Seq.singleton (ModeIndex.MkModeIndex 0)
          _ -> S.identityAnswer p
        copied = S.runPure copying withFavor (S.cast S.bob favorId >> Stack.resolveTop)
    Spec.assertEqWith s "CR 707.10 the copy is bob's, above alice's original" (fmap (\x -> Projection.controllerOf x copied) (TurnRegisters.stack (GameState.turn copied))) [Just S.bob, Just S.alice]

  -- CR 311.7: Path of the Enigma ("Target player draws four cards. Will of the
  -- Planeswalkers -- ... If planeswalk gets more votes, planeswalk. If chaos
  -- gets more votes or the vote is tied, chaos ensues.") cast by alice under
  -- Academy at Tolaria West ("Whenever chaos ensues, discard your hand."),
  -- targeting bob, with two Forests in her hand. A tied vote makes chaos
  -- ensue; two votes for planeswalk planeswalk her to Tazeem instead.
  Spec.it s "CR 311.7 Path of the Enigma's tied vote makes chaos ensue, and a planeswalk vote planeswalks" $ do
    board <- planarBoard s registry ["Academy at Tolaria West", "Tazeem"]
    (enigmaCard, enigma) <- enigmaBoard s registry board
    let tied = S.runPure (enigmaAnswer "planeswalk" "chaos") enigma (S.cast S.alice enigmaCard >> Engine.priorityLoop)
        walked = S.runPure (enigmaAnswer "planeswalk" "planeswalk") enigma (S.cast S.alice enigmaCard >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 311.7 on the tie Academy's chaos ability discarded alice's two Forests" (S.handSize S.alice tied) 0
    Spec.assertEqWith s "and Academy is still the face-up plane" (faceUpNames tied) [cardName "Academy at Tolaria West"]
    Spec.assertEqWith s "bob drew four" (S.handSize S.bob tied) 4
    Spec.assertEqWith s "CR 701.31 on planeswalk votes alice planeswalked to Tazeem" (faceUpNames walked) [cardName "Tazeem"]
    Spec.assertEqWith s "and kept her two Forests" (S.handSize S.alice walked) 2

  -- CR 614.1a on CR 701.31b: alice controls Susan Foreman ("If you would
  -- planeswalk, instead look at the top two cards of your planar deck, put one
  -- on the bottom of your planar deck and the other on top, then planeswalk.")
  -- and rolls the Planeswalker symbol under Academy at Tolaria West with Tazeem
  -- then Naya below it. She puts Naya on top, the second card she is offered,
  -- so she planeswalks to Naya and Tazeem goes to the bottom. Without Susan the
  -- same answers planeswalk her to Tazeem.
  Spec.it s "CR 614.1a Susan Foreman rearranges the top two planar cards before a planeswalk" $ do
    susan <- S.printingOf s registry "Susan Foreman"
    board <- planarBoard s registry ["Academy at Tolaria West", "Tazeem", "Naya"]
    let (_, withSusan) = S.addPermanent susan S.alice (inMain S.alice board)
        walked = S.runPure (rollingKeepingLast 6) withSusan (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        without = S.runPure (rollingKeepingLast 6) (inMain S.alice board) (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 614.1a alice planeswalked to Naya" (faceUpNames walked) [cardName "Naya"]
    Spec.assertEqWith s "with Tazeem then Academy below" (deckNames S.alice walked) [cardName "Tazeem", cardName "Academy at Tolaria West"]
    Spec.assertEqWith s "without Susan she planeswalks to Tazeem" (faceUpNames without) [cardName "Tazeem"]

  -- CR 901.15c on Susan Foreman: bob, who brought no planar cards, controls
  -- Susan and rolls the Planeswalker symbol on his turn. "Your planar deck" is
  -- the communal one, so he puts Naya above Tazeem and planeswalks to it.
  Spec.it s "CR 901.15c Susan Foreman arranges the communal planar deck" $ do
    susan <- S.printingOf s registry "Susan Foreman"
    board <- communalBoard s registry S.alice ["Academy at Tolaria West", "Tazeem", "Naya"] [(S.alice, ["Academy at Tolaria West", "Tazeem", "Naya"]), (S.bob, [])]
    let (_, withSusan) = S.addPermanent susan S.bob (inMain S.bob board)
        walked = S.runPure (rollingKeepingLast 6) withSusan (Planechase.roll S.manaPerformer S.bob >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 614.1a bob planeswalked to Naya" (faceUpNames walked) [cardName "Naya"]
    Spec.assertEqWith s "with Tazeem then Academy below" (deckNames S.bob walked) [cardName "Tazeem", cardName "Academy at Tolaria West"]

  -- CR 701.31c / 901.10: on bob's turn alice, whose Academy at Tolaria West is
  -- the face-up plane, concedes. bob, the planar controller, controls Susan
  -- Foreman, so the turn-up is a planeswalk she replaces: he puts Naya, the
  -- second card offered, above Tazeem and turns it up. Without Susan the same
  -- answers turn up Tazeem.
  Spec.it s "CR 701.31c Susan Foreman arranges the planeswalk a plane's departing owner causes" $ do
    susan <- S.printingOf s registry "Susan Foreman"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Academy at Tolaria West"]), (S.bob, ["Tazeem", "Naya"]), (S.carol, [])]
    let main = inMain S.bob board
        (_, withSusan) = S.addPermanent susan S.bob main
        walked = S.runPure (concedingKeepingLast S.alice) withSusan Engine.priorityLoop
        without = S.runPure (concedingKeepingLast S.alice) main Engine.priorityLoop
    Spec.assertEqWith s "CR 701.31c bob planeswalked to Naya" (faceUpNames walked) [cardName "Naya"]
    Spec.assertEqWith s "with Tazeem still in his planar deck" (deckNames S.bob walked) [cardName "Tazeem"]
    Spec.assertEqWith s "without Susan he turns up Tazeem" (faceUpNames without) [cardName "Tazeem"]
    Spec.assertBool s (notElem S.alice (Game.stillPlaying walked)) "alice has left the game"

  -- CR 312.5 / 614.1a / 701.31c: alice planeswalks to Fixed Point in Time ("When
  -- you encounter Fixed Point in Time, until your next turn, if a player would
  -- planeswalk as a result of rolling the planar die, chaos ensues instead.").
  -- Its CR 704.6f planeswalk away is not the planar die's, so she reaches
  -- Tazeem ("Whenever chaos ensues, draw a card for each land you control.").
  -- She rolls the Planeswalker symbol again, paying {1} with her one Forest:
  -- chaos ensues instead, so she draws one and Naya stays in the deck.
  Spec.it s "CR 614.1a Fixed Point in Time turns a planar die planeswalk into chaos" $ do
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Academy at Tolaria West", "Fixed Point in Time", "Tazeem", "Naya"]
    let (_, withForest) = S.addPermanent forest S.alice (inMain S.alice board)
        first = S.runPure (rolling 6) withForest (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        second = S.runPure (rolling 6) first (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 704.6f the walk away from Fixed Point in Time reached Tazeem" (faceUpNames first) [cardName "Tazeem"]
    Spec.assertEqWith s "CR 614.1a the second Planeswalker symbol left Tazeem face up" (faceUpNames second) [cardName "Tazeem"]
    Spec.assertEqWith s "CR 311.7 and chaos ensued: alice drew one for her Forest" (S.handSize S.alice second) 1
  carrySpec s registry
  planeswalkSpec s registry
  raidersSpec s registry
  grandMeleeSpec s registry

-- CR 901.14, Grand Melee Planechase: eight seats unless said, range 1 and two
-- turn markers, at seats 0 and 4 (CR 807.2a, 807.4b), seat 0's turn worked.
grandMeleeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
grandMeleeSpec s registry =
  let seat = PlayerId.MkPlayerId
      passed gs = maybe gs (\x -> GrandMelee.passLeft x gs) (GrandMelee.markerNumbered 2 gs)
   in Spec.describe s "CR 901.14" $ do
        -- CR 901.14a through the whole of Setup.newGame, seated at random (CR
        -- 807.3): each marker holder's top plane is face up, theirs to control.
        Spec.it s "CR 901.14a each player with a turn marker sets a starting plane" $ do
          forest <- S.printingOf s registry "Forest"
          planes <- traverse (S.printingOf s registry) ["Tazeem", "Academy at Tolaria West", "Naya"]
          let deck = (Deck.fromCards (Map.singleton forest 20)) {Deck.sideDecks = Map.singleton SideDeck.Planar (Map.fromSet (const 1) (Set.fromList planes))}
              pids = fmap PlayerId.MkPlayerId [0 .. 7]
              start = GrandMelee.setUp (Setup.emptyGame (PlayerId.MkPlayerId 0 :| drop 1 pids))
              started = S.runPure S.identityAnswer start (Setup.newGame (Resolve.performHandAction Resolve.noSubgame) (fmap (\pid -> (pid, deck)) (PlayerId.MkPlayerId 0 :| drop 1 pids)))
              faceUps = List.sort (fmap (\oid -> (Projection.controllerOf oid started, fmap Object.owner (Game.lookupObject oid started))) (Planechase.faceUp started))
              holders = List.sort (fmap ((\pid -> (Just pid, Just pid)) . TurnMarker.holder) (GameState.turnMarkers started))
          Spec.assertEqWith s "the premise: two markers" (length (GameState.turnMarkers started)) 2
          Spec.assertEqWith s "CR 901.14a each holder's own plane is face up, under their control" faceUps holders

        -- CR 901.6 / 901.14a: seat 4's Academy at Tolaria West ("At the beginning
        -- of your end step, if you have no cards in hand, draw seven cards.") is
        -- seat 4's, not the worked turn's active player's.
        Spec.it s "CR 901.6 a Grand Melee plane is its own marker holder's" $ do
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem"]), (seat 4, ["Academy at Tolaria West"])]
          let zeros = endStep (seat 0) board
              fours = endStep (seat 4) board
          Spec.assertEqWith s "CR 901.6 seat 0's end step draws nobody seven" (S.handSize (seat 0) zeros, S.handSize (seat 4) zeros) (0, 0)
          Spec.assertEqWith s "CR 901.6 seat 4's draws seat 4 seven" (S.handSize (seat 0) fours, S.handSize (seat 4) fours) (0, 7)

        -- CR 901.13: seat 0's Tazeem ("Creatures can't block") reaches seat 1, in
        -- its range, and not seat 2.
        Spec.it s "CR 901.13 a Grand Melee Tazeem reaches only its controller's range" $ do
          piker <- S.printingOf s registry "Goblin Piker"
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem"]), (seat 4, ["Academy at Tolaria West"])]
          let (ones, withOne) = S.addPermanent piker (seat 1) board
              (twos, staged) = S.addPermanent piker (seat 2) withOne
          Spec.assertBool s (Set.member ones (CombatRestriction.cantBlock (Just (seat 1)) [ones] staged)) "seat 1's creature can't block"
          Spec.assertBool s (not (Set.member twos (CombatRestriction.cantBlock (Just (seat 2)) [twos] staged))) "CR 901.13 seat 2's, outside seat 0's range, can"

        -- CR 701.31b / 901.11c: seat 0 rolls the Planeswalker symbol and walks away
        -- from seat 4's Academy as well as its own Tazeem. Seat 4 is a planar
        -- controller too, so may planeswalk on seat 0's turn, its plane coming
        -- under its own marker; seat 1 is none.
        Spec.it s "CR 901.11c a Grand Melee planeswalk walks away from every face-up plane" $ do
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem", "Naya"]), (seat 4, ["Academy at Tolaria West", "Panopticon"])]
          let walked = S.runPure (rolling 6) (inMain (seat 0) board) (Planechase.roll S.manaPerformer (seat 0) >> Engine.priorityLoop)
              walking pid = S.runPure S.identityAnswer board (Planechase.planeswalk PlaneswalkCause.Instruction PlaneswalkAway.FromEveryCard Nothing pid)
          Spec.assertEqWith s "the premise" (List.sort (faceUpNames board)) [cardName "Academy at Tolaria West", cardName "Tazeem"]
          Spec.assertEqWith s "CR 901.11c only seat 0's Naya is face up" (faceUpNames walked) [cardName "Naya"]
          Spec.assertEqWith s "and seat 4's Academy is on the bottom" (deckNames (seat 4) walked) (fmap cardName ["Panopticon", "Academy at Tolaria West"])
          Spec.assertEqWith s "CR 901.14a seat 4 planeswalks to Panopticon" (faceUpNames (walking (seat 4))) [cardName "Panopticon"]
          Spec.assertEqWith s "under its own control" (faceUpControllers "Panopticon" (walking (seat 4))) [Just (seat 4)]
          Spec.assertEqWith s "CR 701.31a seat 1 does not planeswalk" (List.sort (faceUpNames (walking (seat 1)))) [cardName "Academy at Tolaria West", cardName "Tazeem"]
          Spec.assertEqWith s "CR 901.6 passed to seat 5 with the marker (CR 807.4c)" (faceUpControllers "Panopticon" (passed (walking (seat 4)))) [Just (seat 5)]

        -- CR 704.6f / 901.14a: seat 4 planeswalks on seat 0's turn to Mutual
        -- Epiphany ("When you encounter Mutual Epiphany, each player draws four
        -- cards."), and as its ability leaves the stack seat 4, its controller,
        -- planeswalks on to Panopticon ("When you planeswalk to Panopticon, draw a
        -- card.").
        Spec.it s "CR 704.6f a Grand Melee phenomenon's own planar controller planeswalks away" $ do
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem", "Naya"]), (seat 4, ["Academy at Tolaria West", "Mutual Epiphany", "Panopticon"])]
          let walked = S.runPure S.identityAnswer board (Planechase.planeswalk PlaneswalkCause.Instruction PlaneswalkAway.FromEveryCard Nothing (seat 4) >> Engine.priorityLoop)
          Spec.assertEqWith s "CR 704.6f seat 4 walked on to Panopticon" (faceUpNames walked, faceUpControllers "Panopticon" walked) ([cardName "Panopticon"], [Just (seat 4)])
          Spec.assertEqWith s "CR 312.5 seat 4 drew four for Mutual Epiphany and one for Panopticon" (S.handSize (seat 4) walked) 5

        -- CR 901.9 / 807.4b: each marker holder rolls in their own turn's main phase
        -- with its stack empty, and not in another's.
        Spec.it s "CR 901.9 each Grand Melee marker holder rolls the planar die in their own turn" $ do
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem"]), (seat 4, ["Academy at Tolaria West"])]
          let zeros = Melee.untilPhase Phase.PrecombatMain board
              fours = Melee.untilPhase Phase.PrecombatMain (Engine.workOn 2 zeros)
          Spec.assertEqWith s "seat 0's turn is worked" (TurnRegisters.activePlayer (GameState.turn zeros)) (seat 0)
          Spec.assertEqWith s "CR 901.9 seat 0 may roll, seat 4 not" (Planechase.canRoll (seat 0) zeros, Planechase.canRoll (seat 4) zeros) (True, False)
          Spec.assertEqWith s "seat 4's turn is worked" (TurnRegisters.activePlayer (GameState.turn fours)) (seat 4)
          Spec.assertEqWith s "CR 901.9 seat 4 may roll, seat 0 not" (Planechase.canRoll (seat 0) fours, Planechase.canRoll (seat 4) fours) (False, True)

        -- CR 901.10: at nine seats seat 4 concedes without costing a marker, its
        -- marker going to seat 5 at once (CR 807.4c), and seat 5 turns up its top
        -- plane in place of seat 4's.
        Spec.it s "CR 901.10 a departing Grand Melee holder's plane is replaced by its marker's next planar controller" $ do
          board <- meleePlanarBoard s registry 9 [(seat 0, ["Tazeem"]), (seat 4, ["Academy at Tolaria West"]), (seat 5, ["Panopticon"])]
          let conceded = S.departs Departure.Type.Conceded (seat 4) board
          Spec.assertEqWith s "CR 901.10 Panopticon replaces Academy" (List.sort (faceUpNames conceded)) [cardName "Panopticon", cardName "Tazeem"]
          Spec.assertEqWith s "under seat 5's control" (faceUpControllers "Panopticon" conceded) [Just (seat 5)]

        -- CR 901.14b: at eight seats seat 4's departure costs a marker (CR 807.4e).
        -- Seat 4 controls its own Academy and seat 0's Naya, turned up under seat
        -- 4's marker. The Academy leaves the game with seat 4, the Naya goes to the
        -- bottom of seat 0's planar deck, and nobody turns up a plane. With seat 4's
        -- turn under way the marker stays at its seat (CR 807.4c), and seat 5, CR
        -- 901.6's heir, does not become a planar controller.
        Spec.it s "CR 901.14b a departing marker holder's planes go to the bottom and nobody planeswalks" $ do
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem", "Naya", "Orzhova"]), (seat 4, ["Academy at Tolaria West"]), (seat 5, ["Panopticon"])]
          let lent = S.runPure S.identityAnswer board (Monad.void (Planechase.turnUpTop (Just 2) (seat 0)))
              underWay = GrandMelee.overMarker 2 (\m -> m {TurnMarker.underWay = True}) lent
              conceded = S.departs Departure.Type.Conceded (seat 4) lent
              concededUnderWay = S.departs Departure.Type.Conceded (seat 4) underWay
          Spec.assertEqWith s "the premise: seat 4 controls Naya" (faceUpControllers "Naya" lent) [Just (seat 4)]
          Spec.assertEqWith s "CR 901.14b only Tazeem stays face up" (faceUpNames conceded) [cardName "Tazeem"]
          Spec.assertEqWith s "CR 901.14b Naya is on the bottom of seat 0's planar deck" (deckNames (seat 0) conceded) (fmap cardName ["Orzhova", "Naya"])
          Spec.assertEqWith s "CR 901.14b nobody planeswalked" (deckNames (seat 5) conceded) [cardName "Panopticon"]
          Spec.assertEqWith s "the same with seat 4's turn under way" (faceUpNames concededUnderWay, deckNames (seat 5) concededUnderWay) ([cardName "Tazeem"], [cardName "Panopticon"])
          Spec.assertEqWith s "CR 901.14b and seat 5 is no planar controller" (Planechase.canPlaneswalk (seat 5) concededUnderWay) False
          Spec.assertEqWith s "while seat 0 still is" (Planechase.canPlaneswalk (seat 0) concededUnderWay) True

        -- CR 807.4g: seat 4's departure designates seat 0's marker for removal (CR
        -- 807.4e), so as seat 0's turn ends its Tazeem goes to the bottom
        -- (docs/decisions/where-a-removed-turn-markers-planes-go.md), before
        -- seat 5 begins its turn.
        Spec.it s "CR 807.4g a removed turn marker's plane goes to the bottom" $ do
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem", "Naya"]), (seat 4, ["Academy at Tolaria West"])]
          let conceded = S.departs Departure.Type.Conceded (seat 4) board
              next = fmap snd (Melee.turnStates 1 conceded)
          Spec.assertEqWith s "the premise: Tazeem is face up, seat 0's marker designated" (faceUpNames conceded, fmap TurnMarker.removals (GameState.turnMarkers conceded)) ([cardName "Tazeem"], [1, 0])
          Spec.assertEqWith s "seat 5's turn begins next" (fmap (TurnRegisters.activePlayer . GameState.turn) next) [seat 5]
          Spec.assertEqWith s "CR 807.4g Tazeem is on the bottom" (fmap (\gs -> (faceUpNames gs, deckNames (seat 0) gs)) next) [([], fmap cardName ["Naya", "Tazeem"])]

        -- CR 506.1 / 807.4b on Glen Elendra, "At end of combat, you may exchange
        -- control of target creature you control that dealt combat damage to a
        -- player this combat and target creature that player controls." Seat 0's
        -- Grizzly Bears hits seat 1, then seat 4's beginning of combat begins, then
        -- seat 0's end of combat: "this combat" is still seat 0's own, so the
        -- trigger is offered the Bears.
        Spec.it s "CR 807.4b Glen Elendra's this combat is its own turn's, not another running turn's" $ do
          bears <- S.printingOf s registry "Grizzly Bears"
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Glen Elendra"]), (seat 4, ["Academy at Tolaria West"])]
          let (zeros, withZeros) = S.addPermanent bears (seat 0) (Melee.untilPhase Phase.PrecombatMain board)
              (ones, staged) = S.addPermanent bears (seat 1) withZeros
              attack :: Prompt.Prompt r -> r
              attack p = case p of
                Prompt.DeclareAttackers _ _ ids -> filter (== zeros) ids
                Prompt.DeclareBlockers {} -> Map.empty
                Prompt.ChooseAttackTarget {} -> S.attackTo (seat 1) p
                Prompt.ChooseTargets {} -> Map.fromList [(yours, Set.singleton (Recipient.ToCreature zeros)), (theirs, Set.singleton (Recipient.ToCreature ones))]
                _ -> S.identityAnswer p
              (hit, _) = unitsOf attack 1 (Phase.Combat CombatStep.EndOfCombat) (staged, [])
              (fourBegan, _) = unitsOf attack 2 (Phase.Combat CombatStep.DeclareAttackers) (hit, [])
              (_, offers) = unitsOf attack 1 Phase.PostcombatMain (fourBegan, [])
              yours = SlotName.MkSlotName (Text.pack "yours")
              theirs = SlotName.MkSlotName (Text.pack "theirs")
          Spec.assertEqWith s "the premise: the Bears hit seat 1" (S.lifeOf (seat 1) hit) (Just 18)
          Spec.assertBool s (notElem (fmap TurnRegisters.phase (registersOf 2 hit)) (fmap (Just . Phase.Combat) [minBound .. maxBound])) "the premise: seat 4's combat had not begun"
          Spec.assertEqWith s "the premise: seat 4's combat began after it" (fmap TurnRegisters.phase (registersOf 2 fourBegan)) (Just (Phase.Combat CombatStep.DeclareAttackers))
          Spec.assertEqWith s "CR 506.1 Glen Elendra's first target is the Bears" (fmap (Map.lookup yours) offers) [Just (Set.singleton (Recipient.ToCreature zeros))]

        -- CR 807.4b / 901.14a: seat 4's starting Two Streams Facility triggers
        -- at the first upkeep of marker 2's opening turn
        -- (docs/decisions/which-upkeep-is-the-first-of-a-grand-melee-game.md),
        -- and only seats 3 to 5, in seat 4's range, choose (CR 801.10, 901.13).
        Spec.it s "CR 807.4b a later Grand Melee starting plane has the first upkeep of the game" $ do
          board <- meleePlanarBoard s registry 8 [(seat 0, ["Tazeem"]), (seat 4, ["Two Streams Facility"])]
          let zeros = Melee.untilPhase Phase.PrecombatMain board
              fours = Melee.untilPhase Phase.PrecombatMain (Engine.workOn 2 zeros)
              choosers gs = do
                oid <- Planechase.faceUp gs
                Monad.guard (fmap Face.name (Game.faceOf oid gs) == cardName "Two Streams Facility")
                obj <- Maybe.maybeToList (Game.lookupObject oid gs)
                pure (Map.keys (Map.unions (Map.elems (Object.chosenNumberBy obj))))
          Spec.assertEqWith s "seat 4's turn is worked" (TurnRegisters.activePlayer (GameState.turn fours)) (seat 4)
          Spec.assertEqWith s "CR 807.4b / 801.10 seats 3 to 5 chose" (choosers fours) [[seat 3, seat 4, seat 5]]

-- Run marker `n`'s Grand Melee units alone, each answered by `answer`, until
-- `phase` is the one its turn runs next; each target menu offered meanwhile,
-- by slot, appended to the list. Bounded at 400 units.
unitsOf :: (forall r. Prompt.Prompt r -> r) -> Natural.Natural -> Phase.Phase -> (GameState.GameState, [Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)]) -> (GameState.GameState, [Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)])
unitsOf answer n phase =
  let go budget (gs, offers)
        | budget <= 0 || fmap TurnRegisters.phase (registersOf n gs) == Just phase = (gs, offers)
        | otherwise =
            let -- runMarkedUnit works the marker after the one worked last.
                other = if n == 1 then 2 else 1
                ((_, next), offered) = State.runState (Engine.runGame recording (Engine.workOn other gs) Engine.runStep) offers
             in go (budget - 1) (next, offered)
      recording :: Prompt.Prompt r -> State.State [Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)] r
      recording p = case p of
        Prompt.ChooseTargets _ _ _ slots -> answer p <$ State.modify' (<> [fmap snd slots])
        _ -> pure (answer p)
   in go (400 :: Int)

-- Marker `n`'s turn's registers, worked or parked.
registersOf :: Natural.Natural -> GameState.GameState -> Maybe TurnRegisters.TurnRegisters
registersOf n gs
  | Turn.workedMarker gs == Just n = Just (GameState.turn gs)
  | otherwise = Map.lookup n (GameState.parkedTurns gs)

-- A Grand Melee board of `n` seats, seat 0 starting (CR 807.2, 807.4b), each
-- seat named bringing a planar deck stacked in the order named, top first,
-- twenty Forests in every library, and each marker holder's starting plane face
-- up under their marker (CR 901.14a). No opening hands.
meleePlanarBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Natural.Natural -> [(PlayerId.PlayerId, [String])] -> m GameState.GameState
meleePlanarBoard s registry n seats = do
  forest <- S.printingOf s registry "Forest"
  planar <- traverse (\(pid, order) -> (\planes -> (pid, Map.fromSet (const 1) (Set.fromList planes))) <$> traverse (S.printingOf s registry) order) seats
  let pids = fmap PlayerId.MkPlayerId [0 .. n - 1]
      deck pid = (Deck.fromCards (Map.singleton forest 20)) {Deck.sideDecks = maybe Map.empty (Map.singleton SideDeck.Planar) (List.lookup pid planar)}
      start = GrandMelee.setUp (Setup.emptyGame (PlayerId.MkPlayerId 0 :| drop 1 pids))
      built = S.runPure S.identityAnswer start (mapM_ (\pid -> Setup.createDeck pid (deck pid)) pids)
      rank order oid = maybe (length order) (\face -> Maybe.fromMaybe (length order) (List.elemIndex (Face.name face) (fmap (CardName.MkCardName . Text.pack) order))) (Game.faceOf oid built)
      stacked = Game.overSideDecks SideDeck.Planar (Map.mapWithKey (\pid d -> maybe d (\order -> Seq.sortOn (rank order) d) (List.lookup pid seats))) built
  pure (S.runPure S.identityAnswer stacked Planechase.setStartingPlanes)

-- CR 400.7b / 611.3d on The Caldaia, Plane -- Capenna, "Creature spells you cast
-- from your hand have blitz {3}." (Oracle text checked on Scryfall,
-- 2026-10-12). The plane grants blitz to the SPELL; CR 400.7b keeps the grant on
-- the permanent, where CR 702.152a's haste and draw function. Hunting
-- Velociraptor's prowl, which functions only on the stack (CR 702.76a), is the
-- grant that stays behind; Sabin, Master Monk is the creature holding a blitz
-- of its own beside the plane's (CR 702.152b).
--
-- Every board has The Caldaia face up, six Mountains and the creature in
-- alice's hand, so a negative cannot be a shortage.
carrySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
carrySpec s registry = Spec.describe s "CR 400.7b" $ do
  Spec.it s "CR 400.7b a Hill Giant cast for The Caldaia's blitz has haste, is sacrificed at the end step and draws; hard-cast it does neither" $ do
    (giantId, board) <- caldaiaBoard s registry "Hill Giant" []
    let blitzed = throughEndStep 8 (castPaying [ManaSymbol.Generic 3] giantId board)
        hardCast = throughEndStep 8 (castPaying [ManaSymbol.Generic 3, theRed] giantId board)
    Spec.assertEqWith s "CR 400.7b / 702.152a the blitzed Giant attacked bob for 3" (S.lifeOf S.bob blitzed) (Just 17)
    Spec.assertEqWith s "CR 702.152a it was sacrificed at the end step and drew a card as it died" (named "Hill Giant" blitzed, drawn blitzed) ([], 1)
    Spec.assertEqWith s "hard-cast, it neither attacked nor was sacrificed" (S.lifeOf S.bob hardCast, length (named "Hill Giant" hardCast), drawn hardCast) (Just 20, 1, 0)
  Spec.it s "CR 400.7b a Ridgetop Raptor keeps The Caldaia's blitz and not Hunting Velociraptor's prowl" $ do
    (raptorId, board) <- caldaiaBoard s registry "Ridgetop Raptor" ["Hunting Velociraptor"]
    let onStack = S.runPure (paying [ManaSymbol.Generic 3]) board (S.cast S.alice raptorId)
        resolved = S.runPure (paying []) onStack (Stack.resolveTop >> Engine.settleForPriority)
        spellKeywords = foldMap (\o -> Map.keysSet (Projection.keywordsOf o onStack)) (filter (\o -> Game.zoneOf o onStack == Just Zone.Stack) (Map.keys (GameState.objects onStack)))
        keywordsOf = case named "Ridgetop Raptor" resolved of
          [permanent] -> Map.keysSet (Projection.keywordsOf permanent resolved)
          _ -> Set.empty
        has keywords = (Set.member caldaiaBlitz keywords, Set.member velociraptorProwl keywords)
    Spec.assertEqWith s "CR 601.2a the spell had both grants" (has spellKeywords) (True, True)
    Spec.assertEqWith s "CR 400.7b the permanent keeps the blitz and not the prowl" (has keywordsOf) (True, False)
  -- CR 707.10 / 707.2 on Double Major {G}{U}, "Copy target creature spell you
  -- control, except it isn't legendary if the spell is legendary." The copy was
  -- not cast, so The Caldaia's "from your hand" does not reach it, and its
  -- record of the blitz paid arms no sacrifice once it holds no blitz to say so.
  Spec.it s "CR 707.10 a Double Major copy of a Giant cast for The Caldaia's blitz gets neither haste nor the sacrifice" $ do
    (giantId, board) <- caldaiaBoard s registry "Hill Giant" []
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    major <- S.printingOf s registry "Double Major"
    let onStack = S.runPure (paying [ManaSymbol.Generic 3]) board (S.cast S.alice giantId)
        (majorId, withMajor) = S.addHandCard major S.alice (S.landsFor island S.alice 1 (S.landsFor forest S.alice 1 onStack))
        resolved = S.runPure (paying []) withMajor (S.cast S.alice majorId >> Monad.replicateM_ (3 :: Int) (Engine.settleForPriority >> Stack.resolveTop) >> Engine.settleForPriority)
        after = throughEndStep 8 resolved
    Spec.assertEqWith s "CR 707.10 only the cast Giant attacked bob, for 3" (S.lifeOf S.bob after) (Just 17)
    Spec.assertEqWith s "CR 702.152a only the cast Giant was sacrificed and drew; the token copy stayed" (length (named "Hill Giant" after), drawn after) (1, 1)
  -- CR 702.85a's cascade "functions only while the spell with cascade is on the
  -- stack": Imoti, Celebrant of Bounty's grant to a Trained Orgg {6}{R} is a
  -- trigger of the stack, which Keyword.functionsOnBattlefield reads off the
  -- roster it is minted into.
  Spec.it s "CR 400.7b a Trained Orgg keeps The Caldaia's blitz and not Imoti's cascade" $ do
    (orggId, board) <- caldaiaBoard s registry "Trained Orgg" ["Imoti, Celebrant of Bounty"]
    let onStack = S.runPure (paying [ManaSymbol.Generic 3]) board (S.cast S.alice orggId)
        resolved = S.runPure (paying []) onStack (Monad.replicateM_ (2 :: Int) (Stack.resolveTop >> Engine.settleForPriority))
        keywordsOf = case named "Trained Orgg" resolved of
          [permanent] -> Map.keysSet (Projection.keywordsOf permanent resolved)
          _ -> Set.empty
    Spec.assertEqWith s "CR 400.7b the permanent keeps the blitz and not the cascade" (Set.member caldaiaBlitz keywordsOf, Set.member Keyword.Cascade keywordsOf) (True, False)
  Spec.it s "CR 702.152b Sabin under The Caldaia draws once for whichever blitz was paid, and not at all hard-cast" $ do
    (sabinId, board) <- caldaiaBoard s registry "Sabin, Master Monk" []
    let -- Double strike adds CR 510.4's first-strike damage step.
        through wanted = throughEndStep 9 (castPaying wanted sabinId board)
        plane = through [ManaSymbol.Generic 3]
        own = through [ManaSymbol.Generic 2, theRed, theRed]
        printed = through [ManaSymbol.Generic 4, theRed]
    Spec.assertEqWith s "CR 702.152b paid the plane's blitz, Sabin drew one card" (drawn plane) 1
    Spec.assertEqWith s "CR 702.152b paid its own blitz, Sabin drew one card" (drawn own) 1
    Spec.assertEqWith s "hard-cast, with both blitz abilities unpaid, it drew nothing and stayed" (drawn printed, length (named "Sabin, Master Monk" printed)) (0, 1)

-- alice on turn with The Caldaia face up, six Mountains, `creature` and a
-- Mountain to discard in hand, and `others` on her battlefield.
caldaiaBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> m (ObjectId.ObjectId, GameState.GameState)
caldaiaBoard s registry creature others = do
  mountain <- S.printingOf s registry "Mountain"
  card <- S.printingOf s registry creature
  permanents <- traverse (S.printingOf s registry) others
  board <- planarBoard s registry ["The Caldaia"]
  let (creatureId, gs1) = S.addHandCard card S.alice (S.landsFor mountain S.alice 6 board)
      (_, gs2) = S.addHandCard mountain S.alice gs1
      gs3 = List.foldl' (\g p -> snd (S.addPermanent p S.alice g)) gs2 permanents
  pure
    ( creatureId,
      (inMain S.alice gs3)
        { GameState.turn =
            (GameState.turn (inMain S.alice gs3))
              { TurnRegisters.remaining = S.phasesAfter Phase.PrecombatMain
              }
        }
    )

-- CR 601.2b answered with `wanted`'s mana, and every attack with everything.
paying :: [ManaSymbol.ManaSymbol] -> Prompt.Prompt r -> r
paying wanted p = case p of
  Prompt.ChooseCost _ _ _ candidates _ _ -> Maybe.fromMaybe (Cost.firstOffered candidates) (List.find ((== Just (ManaCost.MkManaCost wanted)) . Cost.Type.mana . CandidateCost.cost) candidates)
  Prompt.DeclareAttackers {} -> S.aggressiveAnswer p
  _ -> S.identityAnswer p

-- Cast `oid` for alice paying `wanted`, and resolve it.
castPaying :: (Stack.HasCallStack) => [ManaSymbol.ManaSymbol] -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
castPaying wanted oid gs = S.runPure (paying wanted) (S.runPure (paying wanted) gs (S.cast S.alice oid)) (Stack.resolveTop >> Engine.settleForPriority)

-- `n` steps on from the precombat main phase, attacking with everything: eight
-- reach the end step and resolve its delayed triggers.
throughEndStep :: Int -> GameState.GameState -> GameState.GameState
throughEndStep n gs = List.foldl' (\g _ -> S.runPure (paying []) g Engine.runStep) gs [1 .. n]

named :: String -> GameState.GameState -> [ObjectId.ObjectId]
named name gs = filter (\o -> Projection.hasName (CardName.MkCardName (Text.pack name)) o gs) (Set.toList (GameState.battlefield gs))

-- The cards alice drew: her library starts at twenty.
drawn :: GameState.GameState -> Int
drawn gs = 20 - length (Game.zoneMembers Zone.Library S.alice gs)

theRed :: ManaSymbol.ManaSymbol
theRed = ManaSymbol.OfType (ManaType.Colored Color.Red)

caldaiaBlitz :: Keyword.Keyword
caldaiaBlitz = Keyword.Blitz (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) [])

velociraptorProwl :: Keyword.Keyword
velociraptorProwl = Keyword.Prowl (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2, theRed])) [])

-- alice's five Islands, and Path of the Enigma and two Forests in her hand, in
-- her main phase.
enigmaBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> GameState.GameState -> m (ObjectId.ObjectId, GameState.GameState)
enigmaBoard s registry gs = do
  island <- S.printingOf s registry "Island"
  forest <- S.printingOf s registry "Forest"
  path <- S.printingOf s registry "Path of the Enigma"
  let lands = List.foldl' (\g _ -> snd (S.addPermanent island S.alice g)) (inMain S.alice gs) [1 .. 5 :: Int]
      held = List.foldl' (\g _ -> snd (S.addHandCard forest S.alice g)) lands [1 .. 2 :: Int]
  pure (S.addHandCard path S.alice held)

-- Path of the Enigma's answers: bob is the target, alice votes `alices` and bob
-- `bobs`.
enigmaAnswer :: String -> String -> Prompt.Prompt r -> r
enigmaAnswer alices bobs p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets
  Prompt.ChooseVote _ pid _ offered _ ->
    let wanted = BallotChoice.ForWord (SlotName.MkSlotName (Text.pack (if pid == S.alice then alices else bobs)))
     in Just (Maybe.fromMaybe (NonEmpty.head offered) (List.find (== wanted) (NonEmpty.toList offered)))
  _ -> S.identityAnswer p

-- The planar die shows `n`, and a choice among cards takes the last one
-- offered, which is not the default.
rollingKeepingLast :: Natural.Natural -> Prompt.Prompt r -> r
rollingKeepingLast n p = case p of
  Prompt.ChooseCardFromAmong _ _ _ candidates -> NonEmpty.last candidates
  _ -> rolling n p

-- `who` concedes, and a choice among cards takes the last one offered.
concedingKeepingLast :: PlayerId.PlayerId -> Prompt.Prompt r -> r
concedingKeepingLast who p = case p of
  Prompt.ChooseCardFromAmong _ _ _ candidates -> NonEmpty.last candidates
  _ -> conceding who p

-- The names of the face-up planar cards.
faceUpNames :: GameState.GameState -> [Maybe CardName.CardName]
faceUpNames gs = fmap (\oid -> fmap Face.name (Game.faceOf oid gs)) (Planechase.faceUp gs)

-- The names in this player's planar deck, top first.
deckNames :: PlayerId.PlayerId -> GameState.GameState -> [Maybe CardName.CardName]
deckNames pid gs = fmap (\oid -> fmap Face.name (Game.faceOf oid gs)) (Planechase.deckOf pid gs)

cardName :: String -> Maybe CardName.CardName
cardName = Just . CardName.MkCardName . Text.pack

-- A two-player board with alice's planar deck stacked in the order named, top
-- first, the top one face up (CR 103.7), and twenty Forests in each library.
-- No opening hands are drawn, so both hands are empty.
planarBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m GameState.GameState
planarBoard s registry order = do
  forest <- S.printingOf s registry "Forest"
  planes <- traverse (S.printingOf s registry) order
  let alices = (Deck.fromCards (Map.singleton forest 20)) {Deck.sideDecks = Map.singleton SideDeck.Planar (Map.fromSet (const 1) (Set.fromList planes))}
      bobs = Deck.fromCards (Map.singleton forest 20)
      built = S.runPure S.identityAnswer (Setup.emptyGame S.bothPlayers) (Setup.createDeck S.alice alices >> Setup.createDeck S.bob bobs)
      rank oid = maybe (length order) (\face -> Maybe.fromMaybe (length order) (List.elemIndex (Face.name face) (fmap (CardName.MkCardName . Text.pack) order))) (Game.faceOf oid built)
      stacked = Game.overSideDecks SideDeck.Planar (Map.adjust (Seq.sortOn rank) S.alice) built
  pure (S.runPure S.identityAnswer stacked (Planechase.setStartingPlane Nothing S.alice))

-- A board seated in the order named, each seat's planar deck stacked in the
-- order named, top first, and `starter`'s top card face up (CR 103.7). Twenty
-- Forests in each library; no opening hands.
seatedPlanarBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> PlayerId.PlayerId -> [(PlayerId.PlayerId, [String])] -> m GameState.GameState
seatedPlanarBoard s registry starter seats = do
  forest <- S.printingOf s registry "Forest"
  decks <- traverse (\(pid, order) -> (\planes -> (pid, (Deck.fromCards (Map.singleton forest 20)) {Deck.sideDecks = Map.singleton SideDeck.Planar (Map.fromSet (const 1) (Set.fromList planes))})) <$> traverse (S.printingOf s registry) order) seats
  let seated = Maybe.fromMaybe S.threePlayers (NonEmpty.nonEmpty (fmap fst seats))
      built = S.runPure S.identityAnswer (Setup.emptyGame seated) (mapM_ (uncurry Setup.createDeck) decks)
      rank order oid = maybe (length order) (\face -> Maybe.fromMaybe (length order) (List.elemIndex (Face.name face) (fmap (CardName.MkCardName . Text.pack) order))) (Game.faceOf oid built)
      stacked = Game.overSideDecks SideDeck.Planar (Map.mapWithKey (\pid deck -> maybe deck (\order -> Seq.sortOn (rank order) deck) (List.lookup pid seats))) built
  pure (S.runPure S.identityAnswer stacked (Planechase.setStartingPlane Nothing starter))

-- A board under CR 901.15's single planar deck option, seated in the order
-- named and each seat bringing the planar cards named, the communal deck stacked
-- in `order`, top first, and `starter`'s turn-up face up (CR 103.7). Twenty
-- Forests in each library; no opening hands.
communalBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> PlayerId.PlayerId -> [String] -> [(PlayerId.PlayerId, [String])] -> m GameState.GameState
communalBoard s registry starter order seats = do
  forest <- S.printingOf s registry "Forest"
  decks <- traverse (\(pid, brought) -> (\planes -> (pid, (Deck.fromCards (Map.singleton forest 20)) {Deck.sideDecks = Map.singleton SideDeck.Planar (Map.fromSet (const 1) (Set.fromList planes))})) <$> traverse (S.printingOf s registry) brought) seats
  let seated = Maybe.fromMaybe S.threePlayers (NonEmpty.nonEmpty (fmap fst seats))
      settings = GameSettings.plain {GameSettings.singlePlanarDeck = True}
      built = S.runPure S.identityAnswer (Setup.gameWith settings seated) (mapM_ (uncurry Setup.createDeck) decks)
      rank oid = maybe (length order) (\face -> Maybe.fromMaybe (length order) (List.elemIndex (Face.name face) (fmap (CardName.MkCardName . Text.pack) order))) (Game.faceOf oid built)
      stacked = Game.overSideDecks SideDeck.Planar (fmap (Seq.sortOn rank)) built
  pure (S.runPure S.identityAnswer stacked (Planechase.setStartingPlane Nothing starter))

-- `who` concedes when asked; everyone else plays on, and every other prompt is
-- answered by identity.
conceding :: PlayerId.PlayerId -> Prompt.Prompt r -> r
conceding who p = case p of
  Prompt.Concede asked -> if asked == who then Concession.Concedes else Concession.Continues
  _ -> S.identityAnswer p

-- `pid`'s precombat main phase with priority and an empty stack.
inMain :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
inMain pid gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = pid,
            TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.priority = Just pid
          }
    }

-- `pid`'s end step begins and every trigger resolves.
endStep :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
endStep pid gs =
  let step = Phase.Ending EndingStep.EndStep
      begun =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan step pid))
          ( gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.activePlayer = pid,
                      TurnRegisters.phase = step,
                      TurnRegisters.priority = Just pid
                    }
              }
          )
   in S.runPure S.identityAnswer begun Engine.priorityLoop

-- Answer the planar die with this number and everything else by identity.
rolling :: Natural.Natural -> Prompt.Prompt r -> r
rolling n p = case p of
  Prompt.RollDie _ -> n
  _ -> S.identityAnswer p

-- Spatial Merging's board: alice on Tazeem rolls the Planeswalker symbol and
-- encounters Spatial Merging, answering its bottom arrangement of the two
-- revealed phenomena reversed.
spatialMerging :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
spatialMerging s registry = do
  board <- planarBoard s registry ["Tazeem", "Spatial Merging", "Mutual Epiphany", "Panopticon", "Fixed Point in Time", "The Dining Car", "Orzhova"]
  let answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ArrangeLibraryArrivals _ _ _ batch -> reverse (zipWith const [0 ..] batch)
        _ -> rolling 6 p
  pure (S.runPure answer (inMain S.alice board) (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop))

-- Interplanar Tunnel's board: alice on Tazeem rolls the Planeswalker symbol
-- and encounters Interplanar Tunnel, choosing Panopticon from among the
-- revealed planes and answering the random order reversed.
interplanarTunnel :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
interplanarTunnel s registry = do
  board <- planarBoard s registry ["Tazeem", "Interplanar Tunnel", "Orzhova", "Mutual Epiphany", "Grixis", "Panopticon", "Fixed Point in Time", "Naya", "Akoum", "Unyaro"]
  let nameOf oid = fmap Face.name (Game.faceOf oid board)
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseCardFromAmong _ _ _ candidates -> Maybe.fromMaybe (NonEmpty.head candidates) (List.find ((== cardName "Panopticon") . nameOf) (NonEmpty.toList candidates))
        Prompt.Shuffle batch -> reverse batch
        _ -> rolling 6 p
  pure (S.runPure answer (inMain S.alice board) (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop))

-- Answer a bottom arrangement with the card named on `gs` bottommost, the rest
-- as given, and everything else by identity.
bottomFirst :: GameState.GameState -> String -> Prompt.Prompt r -> r
bottomFirst gs bottommost p = case p of
  Prompt.ArrangeLibraryArrivals _ _ _ batch ->
    let names = fmap (\oid -> fmap Face.name (Game.faceOf oid gs)) batch
        (first, rest) = List.partition ((== cardName bottommost) . snd) (zip [0 ..] names)
     in fmap fst (first <> rest)
  _ -> S.identityAnswer p

-- alice rolls the planar die showing `n`, and whatever it triggers resolves.
rollAndResolve :: Natural.Natural -> GameState.GameState -> GameState.GameState
rollAndResolve n gs = S.runPure (rolling n) gs (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)

-- Raiders' Allegiance, Plane -- Ixalan (un-set, Oracle text checked on
-- Scryfall, 2026-10-17): "Raid -- At the beginning of your second main phase,
-- for each player dealt combat damage this turn, you get a point counter and
-- create a 2/2 black Pirate creature token with menace. / Whenever you
-- planeswalk away from here, each player with the most point counters or tied
-- for the most point counters creates three Treasure tokens and draws three
-- cards. Then remove all point counters from each player. / Whenever Chaos
-- ensues, proliferate for each Pirate you control."
raidersSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
raidersSpec s registry = Spec.describe s "Raiders' Allegiance" $ do
  -- Four seats; alice's Goblin Piker deals combat damage to bob and carol and
  -- noncombat damage to dave, then her second main phase begins.
  Spec.it s "CR 510.2 raid counts the players dealt combat damage this turn" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Raiders' Allegiance"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (pikerId, stocked) = S.addPermanent piker S.alice board
        begin phase gs =
          Event.recordEvent
            (GameEvent.StepBegan (StepBegan.MkStepBegan phase S.alice))
            ( gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.phase = phase,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            )
        hit target kind = DamageEvent.MkDamageEvent pikerId (Recipient.ToPlayer target) 1 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing kind False
        damaged = S.runPure S.identityAnswer (begin Phase.PrecombatMain stocked) (Damage.applyDamage Settle.none [hit S.bob DamageKind.Combat, hit S.carol DamageKind.Combat, hit S.dave DamageKind.Noncombat])
        raided = S.runPure S.identityAnswer (begin Phase.PostcombatMain damaged) Engine.priorityLoop
    Spec.assertEqWith s "CR 510.2 two players took combat damage: alice has two point counters" (S.playerCounterOf PlayerCounterKind.Point S.alice raided) 2
    Spec.assertEqWith s "and two Pirates" (controllersNamed "Pirate Token" raided) [Just S.alice, Just S.alice]

  -- CR 801.18 for a plane's read of what happened: four seats at range 1. alice's
  -- Piker hits bob and dave's hits carol, outside alice's range; the plane sees
  -- both, where Furious Spinesplitter on the same board would see bob alone.
  Spec.it s "CR 801.18 raid counts a player dealt combat damage outside the planar controller's range" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Raiders' Allegiance"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (alicePiker, withAlice) = S.addPermanent piker S.alice board
        (davePiker, stocked) = S.addPermanent piker S.dave withAlice
        ranged = S.withRange 1 stocked
        begin phase gs =
          Event.recordEvent
            (GameEvent.StepBegan (StepBegan.MkStepBegan phase S.alice))
            ( gs
                { GameState.turn =
                    (GameState.turn gs)
                      { TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.phase = phase,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            )
        hit source target = DamageEvent.MkDamageEvent source (Recipient.ToPlayer target) 1 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Combat False
        damaged = S.runPure S.identityAnswer (begin Phase.PrecombatMain ranged) (Damage.applyDamage Settle.none [hit alicePiker S.bob, hit davePiker S.carol])
        raided = S.runPure S.identityAnswer (begin Phase.PostcombatMain damaged) Engine.priorityLoop
    Spec.assertEqWith s "CR 801.18 two players took combat damage: alice has two point counters" (S.playerCounterOf PlayerCounterKind.Point S.alice raided) 2
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

  -- Three seats: alice and bob tied on three point counters, carol on two.
  -- alice planeswalks away; the two leaders each create three Treasures and draw
  -- three, carol neither, and every point counter goes.
  Spec.it s "CR 122.1 planeswalking away rewards every player tied for the most point counters" $ do
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Raiders' Allegiance", "Tazeem"]), (S.bob, []), (S.carol, [])]
    let counted = S.addPlayerCounter PlayerCounterKind.Point 3 S.alice (S.addPlayerCounter PlayerCounterKind.Point 3 S.bob (S.addPlayerCounter PlayerCounterKind.Point 2 S.carol (inMain S.alice board)))
        walked = rollAndResolve 6 counted
        players = [S.alice, S.bob, S.carol]
    Spec.assertEqWith s "the tied leaders drew three each, carol none" (fmap (\x -> S.handSize x walked) players) [3, 3, 0]
    Spec.assertEqWith s "and created three Treasures each" (List.sort (controllersNamed "Treasure Token" walked)) (fmap Just [S.alice, S.alice, S.alice, S.bob, S.bob, S.bob])
    Spec.assertEqWith s "then every point counter was removed" (fmap (\pid -> S.playerCounterOf PlayerCounterKind.Point pid walked) players) [0, 0, 0]
    Spec.assertEqWith s "alice walked to Tazeem" (faceUpNames walked) [cardName "Tazeem"]

  -- CR 801.18 / 901.13 for a plane's proliferate: four seats at range 1, alice
  -- controlling two Pirates and bob one, carol -- outside alice's range -- with
  -- a poison counter. Chaos proliferates twice, and carol is offered each time.
  Spec.it s "CR 801.18 its chaos proliferates once per Pirate alice controls, outside her range too" $ do
    pilferer <- S.printingOf s registry "Impulsive Pilferer"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Raiders' Allegiance"]), (S.bob, []), (S.carol, []), (S.dave, [])]
    let (_, b1) = S.addPermanent pilferer S.alice board
        (_, b2) = S.addPermanent pilferer S.alice b1
        (_, b3) = S.addPermanent pilferer S.bob b2
        ranged = S.withRange 1 (S.addPlayerCounter PlayerCounterKind.Poison 1 S.carol (inMain S.alice b3))
        everything :: Prompt.Prompt r -> r
        everything p = case p of
          Prompt.ChooseProliferate _ _ oids pids -> (Set.fromList oids, Set.fromList pids)
          _ -> rolling 5 p
        chaos = S.runPure everything ranged (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 801.18 carol's poison grew by one per proliferate: two" (S.playerCounterOf PlayerCounterKind.Poison S.carol chaos) 3
    Spec.assertBool s (not (Game.inRangeOf S.alice S.carol ranged)) "carol is outside alice's range"

-- CR 901.11 / 701.31d: what a planeswalk sets off -- "When you planeswalk to"
-- (Panopticon), "When you planeswalk away from" (Orzhova, CR 603.10g's
-- look-back) and "until a player planeswalks" (Agyrem). Oracle text checked on
-- Scryfall, 2026-10-17.
planeswalkSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
planeswalkSpec s registry = Spec.describe s "CR 901.11" $ do
  -- Panopticon: "When you planeswalk to Panopticon, draw a card." alice rolls
  -- the Planeswalker symbol off Academy at Tolaria West; the pair is Panopticon
  -- as the starting plane, which CR 901.5 lets trigger nothing.
  Spec.it s "CR 701.31d planeswalking to Panopticon draws a card, and starting on it does not" $ do
    walkedTo <- planarBoard s registry ["Academy at Tolaria West", "Panopticon"]
    startedOn <- planarBoard s registry ["Panopticon", "Academy at Tolaria West"]
    let walked = rollAndResolve 6 (inMain S.alice walkedTo)
        started = S.runPure S.identityAnswer (inMain S.alice startedOn) Engine.priorityLoop
    Spec.assertEqWith s "CR 701.31d alice drew one for walking to Panopticon" (S.handSize S.alice walked) 1
    Spec.assertEqWith s "Panopticon is the face-up plane" (faceUpNames walked) [cardName "Panopticon"]
    Spec.assertEqWith s "CR 901.5 starting on Panopticon draws nothing" (S.handSize S.alice started) 0

  -- Orzhova: "When you planeswalk away from Orzhova, each player returns all
  -- creature cards from their graveyard to the battlefield." By the time the
  -- trigger is looked for, Orzhova is face down on the bottom of alice's
  -- planar deck as a new object, so only CR 603.10g's look-back finds the
  -- ability. A creature card in each graveyard and a land beside alice's.
  Spec.it s "CR 603.10g planeswalking away from Orzhova returns each player's creature cards" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    lions <- S.printingOf s registry "Savannah Lions"
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Orzhova", "Tazeem"]
    let (_, b1) = S.addGraveyardCard bears S.alice (inMain S.alice board)
        (_, b2) = S.addGraveyardCard lions S.bob b1
        (_, stocked) = S.addGraveyardCard forest S.alice b2
        walked = rollAndResolve 6 stocked
        blank = rollAndResolve 1 stocked
    Spec.assertEqWith s "CR 603.10g alice's Grizzly Bears returned under her control" (controllersNamed "Grizzly Bears" walked) [Just S.alice]
    Spec.assertEqWith s "and bob's Savannah Lions under his" (controllersNamed "Savannah Lions" walked) [Just S.bob]
    Spec.assertEqWith s "the Forest stays in alice's graveyard" (zoneNames Zone.Graveyard S.alice walked) [cardName "Forest"]
    Spec.assertEqWith s "CR 701.31b Tazeem is face up, Orzhova face down" (faceUpNames walked, deckNames S.alice walked) ([cardName "Tazeem"], [cardName "Orzhova"])
    Spec.assertEqWith s "a blank roll walks nowhere and returns nothing" (length (zoneNames Zone.Graveyard S.alice blank), length (zoneNames Zone.Graveyard S.bob blank)) (2, 1)

  -- CR 901.10 / 701.31d: bob, active, concedes while his Orzhova is face up.
  -- It leaves the game with him, which is walking away from it, and carol --
  -- CR 800.4p's planar controller -- turns up her Tazeem. The trigger is
  -- carol's (CR 901.6): bob's own creature card left with him, and alice's and
  -- carol's return.
  Spec.it s "CR 701.31d a plane leaving with its owner is walked away from" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    lions <- S.printingOf s registry "Savannah Lions"
    giant <- S.printingOf s registry "Hill Giant"
    board <- seatedPlanarBoard s registry S.bob [(S.alice, ["Tazeem"]), (S.bob, ["Orzhova"]), (S.carol, ["Tazeem"])]
    let (_, b1) = S.addGraveyardCard bears S.alice (inMain S.bob board)
        (_, b2) = S.addGraveyardCard giant S.bob b1
        (_, stocked) = S.addGraveyardCard lions S.carol b2
        gone = S.runPure (conceding S.bob) stocked Engine.priorityLoop
    Spec.assertEqWith s "CR 701.31d alice's Grizzly Bears returned under her control" (controllersNamed "Grizzly Bears" gone) [Just S.alice]
    Spec.assertEqWith s "and carol's Savannah Lions under hers" (controllersNamed "Savannah Lions" gone) [Just S.carol]
    Spec.assertEqWith s "CR 901.10 carol's Tazeem is face up" (faceUpNames gone) [cardName "Tazeem"]
    Spec.assertEqWith s "CR 800.4a bob's Hill Giant left with him" (controllersNamed "Hill Giant" gone) []

  -- Agyrem: "Whenever chaos ensues, creatures can't attack you until a player
  -- planeswalks." alice's chaos on her turn stores the restriction; it outlasts
  -- her cleanup into bob's turn, and bob's own planeswalk ends it.
  Spec.it s "CR 901.11 Agyrem's chaos keeps creatures off alice until a player planeswalks" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Agyrem", "Tazeem"]), (S.bob, ["Tazeem"])]
    let (bear, stocked) = S.addPermanent bears S.bob (inMain S.alice board)
        chaos = rollAndResolve 5 stocked
        handoff gs = inMain S.bob (S.runPure S.identityAnswer (Expiry.dropAtCleanup gs) Engine.handoffTurn)
        bobsTurn = handoff chaos
        walked = S.runPure (rolling 6) bobsTurn (Planechase.roll S.manaPerformer S.bob >> Engine.priorityLoop)
        mayAttack gs = Combat.legalAttackDeclarationAs S.bob [(bear, AttackTarget.OfPlayer S.alice)] (declaringAt S.alice gs)
    Spec.assertBool s (mayAttack (handoff stocked)) "with no chaos, bob's Grizzly Bears may attack alice on his turn"
    Spec.assertBool s (not (mayAttack bobsTurn)) "CR 611.2a after chaos and alice's cleanup, it may not"
    Spec.assertBool s (mayAttack walked) "CR 901.11 once bob planeswalks, it may again"
    Spec.assertEqWith s "bob walked to his Tazeem" (faceUpNames walked) [cardName "Tazeem"]

  -- Unyaro: "At the beginning of your end step, if you planeswalked to Unyaro
  -- this turn, untap all creatures. They phase out until a player
  -- planeswalks." alice walks off Tazeem onto Unyaro with her tapped Grizzly
  -- Bears and bob's Savannah Lions, wearing her Pacifism, on the battlefield.
  -- At her end step both creatures untap and phase out until a player
  -- planeswalks (CR 610.4), the Aura indirectly (CR 702.26g); no untap step
  -- brings them back (CR 610.4a); bob's planeswalk on his turn does.
  Spec.it s "CR 610.4 Unyaro phases every creature out until a player planeswalks" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    lions <- S.printingOf s registry "Savannah Lions"
    pacifism <- S.printingOf s registry "Pacifism"
    board <- seatedPlanarBoard s registry S.alice [(S.alice, ["Tazeem", "Unyaro"]), (S.bob, ["Panopticon"])]
    let (bear, b1) = S.addPermanent bears S.alice (inMain S.alice board)
        (lion, b2) = S.addPermanent lions S.bob b1
        (aura, b3) = S.addPermanent pacifism S.alice b2
        stocked = S.tapObject bear (S.attach aura lion b3)
        ended = endStep S.alice (rollAndResolve 6 stocked)
        untap pid gs = S.runPure S.identityAnswer gs {GameState.turn = (GameState.turn gs) {TurnRegisters.activePlayer = pid}} (Engine.runTurnBasedActions (Phase.Beginning BeginningStep.Untap))
        bobsTurn = untap S.bob (inMain S.bob (S.runPure S.identityAnswer (Expiry.dropAtCleanup ended) Engine.handoffTurn))
        walked = S.runPure (rolling 6) bobsTurn (Planechase.roll S.manaPerformer S.bob >> Engine.priorityLoop)
        present gs = fmap (\x -> Set.member x (GameState.battlefield gs)) [bear, lion, aura]
    Spec.assertEqWith s "alice walked to Unyaro" (faceUpNames ended) [cardName "Unyaro"]
    Spec.assertEqWith s "CR 702.26b at her end step all three are gone" (present ended) [False, False, False]
    Spec.assertBool s (not (Game.isTapped bear ended)) "CR 701.26b the Bears untapped first"
    Spec.assertEqWith s "CR 610.4a bob's untap step and alice's bring nothing back" (present (untap S.alice bobsTurn)) [False, False, False]
    Spec.assertEqWith s "bob walked to Panopticon" (faceUpNames walked) [cardName "Panopticon"]
    Spec.assertEqWith s "CR 610.4 once bob planeswalks, all three phase in" (present walked) [True, True, True]
    Spec.assertEqWith s "CR 702.26g the Pacifism still enchanting the Lions" (Game.lookupObject aura walked >>= Object.attachedTo) (Just (Recipient.ToCreature lion))
    Spec.assertEqWith s "CR 610.4 the Bears phased out until a planeswalk, under alice" (Phasing.phasedOutStatus bear ended) (Just (PhasedOut.Until S.alice (Just (ReturnEnding.Planeswalked Nothing)) Nothing))
    Spec.assertEqWith s "and the Lions under bob" (Phasing.phasedOutStatus lion ended) (Just (PhasedOut.Until S.bob (Just (ReturnEnding.Planeswalked Nothing)) Nothing))
    Spec.assertEqWith s "CR 702.26g the Pacifism phased out indirectly" (Phasing.phasedOutStatus aura ended) (Just (PhasedOut.Indirectly S.alice))

  -- CR 603.4: starting on Unyaro (CR 901.5) is not planeswalking to it, which
  -- CR 901.11 begins after the game has started, so the end step leaves alice's
  -- tapped Grizzly Bears alone.
  Spec.it s "CR 603.4 Unyaro does nothing at the end of a turn nobody planeswalked to it" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    board <- planarBoard s registry ["Unyaro", "Tazeem"]
    let (bear, stocked) = S.addPermanent bears S.alice (inMain S.alice board)
        ended = endStep S.alice (S.tapObject bear stocked)
    Spec.assertBool s (Set.member bear (GameState.battlefield ended)) "the Bears stay on the battlefield"
    Spec.assertBool s (Game.isTapped bear ended) "and stay tapped"

  -- CR 610.4c: alice planeswalks away to Celestine Reef, which has no
  -- planeswalk trigger, with Unyaro's end-step trigger on the stack. Its "if" still holds, the planeswalk to Unyaro being in the log, so
  -- her Grizzly Bears untap; the planeswalk happened after the trigger, so they
  -- do not phase out.
  Spec.it s "CR 610.4c a planeswalk after Unyaro's trigger leaves the creatures in" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    board <- planarBoard s registry ["Tazeem", "Unyaro", "Celestine Reef"]
    let (bear, stocked) = S.addPermanent bears S.alice (inMain S.alice board)
        walked = rollAndResolve 6 (S.tapObject bear stocked)
        step = Phase.Ending EndingStep.EndStep
        begun = Event.recordEvent (GameEvent.StepBegan (StepBegan.MkStepBegan step S.alice)) walked {GameState.turn = (GameState.turn walked) {TurnRegisters.phase = step, TurnRegisters.priority = Just S.alice}}
        stacked = S.runPure S.identityAnswer begun Engine.settleForPriority
        resolved = S.runPure S.identityAnswer stacked (Planechase.planeswalk PlaneswalkCause.Instruction PlaneswalkAway.FromEveryCard Nothing S.alice >> Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
        unwalked = S.runPure S.identityAnswer stacked (Stack.resolveTop >> Engine.settleForPriority)
    Spec.assertEqWith s "the trigger is on the stack" (length (Game.allStacks stacked)) 1
    Spec.assertBool s (not (Set.member bear (GameState.battlefield unwalked))) "with no planeswalk, the Bears phase out"
    Spec.assertBool s (Set.member bear (GameState.battlefield resolved)) "CR 610.4c after one, they stay"
    Spec.assertBool s (not (Game.isTapped bear resolved)) "CR 603.4 though the untap still happened"

  -- Unyaro's chaos ability: two 2/2 white and blue Knights with vigilance.
  Spec.it s "CR 311.7 Unyaro's chaos makes two white and blue Knights with vigilance" $ do
    board <- planarBoard s registry ["Unyaro", "Tazeem"]
    let chaos = rollAndResolve 5 (inMain S.alice board)
        knights = named "Knight Token" chaos
    Spec.assertEqWith s "alice has two Knights" (fmap (\x -> Projection.controllerOf x chaos) knights) [Just S.alice, Just S.alice]
    Spec.assertBool s (all (\k -> Projection.hasKeyword Keyword.Vigilance k chaos) knights) "each with vigilance"
    Spec.assertEqWith s "white and blue" (fmap (\x -> Projection.colorsOf x chaos) knights) (replicate 2 (Set.fromList [Color.White, Color.Blue]))

  -- Agyrem's first two abilities: a white creature that dies comes back to the
  -- battlefield under its OWNER's control at the next end step, a nonwhite one
  -- to its owner's hand. bob's Savannah Lions and alice's Grizzly Bears die
  -- together; alice controls the triggers (CR 901.6).
  Spec.it s "CR 603.7 Agyrem returns a dead white creature to the battlefield and a nonwhite one to hand" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    lions <- S.printingOf s registry "Savannah Lions"
    board <- planarBoard s registry ["Agyrem", "Tazeem"]
    let (lionsId, b1) = S.addPermanent lions S.bob (inMain S.alice board)
        (bearId, stocked) = S.addPermanent bears S.alice b1
        died = S.runPure S.identityAnswer stocked (Event.simultaneously (Event.changeZone Settle.none lionsId Zone.Graveyard >> Event.changeZone Settle.none bearId Zone.Graveyard) >> Engine.priorityLoop)
        ended = endStep S.alice died
    Spec.assertEqWith s "both wait in their owners' graveyards until the end step" (zoneNames Zone.Graveyard S.bob died, zoneNames Zone.Graveyard S.alice died) ([cardName "Savannah Lions"], [cardName "Grizzly Bears"])
    Spec.assertEqWith s "CR 603.7 the white Savannah Lions returns under bob's control" (controllersNamed "Savannah Lions" ended) [Just S.bob]
    Spec.assertEqWith s "and the nonwhite Grizzly Bears goes to alice's hand" (zoneNames Zone.Hand S.alice ended) [cardName "Grizzly Bears"]

  -- CR 901.11c on the CR 901.10 road: bob's Orzhova and carol's Sanctum of
  -- Serra ("When you planeswalk away from Sanctum of Serra, destroy all nonland
  -- permanents.") are both face up -- Spatial Merging's board, turned up here by
  -- hand -- and bob concedes. carol turns up her Tazeem, and that
  -- planeswalk walks away from every face-up plane, Sanctum too, though it
  -- stays face up. alice's Sol Ring is destroyed.
  Spec.it s "CR 901.11c a departing owner's planeswalk walks away from the plane left face up" $ do
    ring <- S.printingOf s registry "Sol Ring"
    board <- seatedPlanarBoard s registry S.bob [(S.alice, ["Tazeem"]), (S.bob, ["Orzhova"]), (S.carol, ["Sanctum of Serra", "Tazeem"])]
    let merged = S.runPure S.identityAnswer board (Monad.void (Planechase.turnUpTop Nothing S.carol))
        (ringId, stocked) = S.addPermanent ring S.alice (inMain S.bob merged)
        gone = S.runPure (conceding S.bob) stocked Engine.priorityLoop
    Spec.assertEqWith s "the premise: Orzhova and Sanctum of Serra are face up" (List.sort (faceUpNames stocked)) [cardName "Orzhova", cardName "Sanctum of Serra"]
    Spec.assertEqWith s "CR 901.11c Sanctum of Serra's trigger destroyed alice's Sol Ring" (zoneNames Zone.Graveyard S.alice gone) [cardName "Sol Ring"]
    Spec.assertBool s (Maybe.isNothing (Game.lookupObject ringId gone) || notElem ringId (Set.toList (GameState.battlefield gone))) "and it is off the battlefield"
    Spec.assertEqWith s "CR 901.10 Sanctum stays face up beside carol's Tazeem" (List.sort (faceUpNames gone)) [cardName "Sanctum of Serra", cardName "Tazeem"]

  -- CR 701.31d and Spatial Merging's ruling: alice rolls the Planeswalker
  -- symbol off Tazeem and encounters Spatial Merging, which reveals Mutual
  -- Epiphany, Panopticon ("When you planeswalk to Panopticon, draw a card."),
  -- Fixed Point in Time and The Dining Car ("When you planeswalk to The Dining
  -- Car, each player creates a Food token."), and planeswalks to both planes at
  -- once. Both "planeswalk to" abilities trigger; the revealed phenomena are
  -- not encountered, so alice draws one card, not five, and they go to the
  -- bottom in the order she states, beneath Spatial Merging.
  Spec.it s "CR 701.31d Spatial Merging planeswalks to two planes at once" $ do
    merged <- spatialMerging s registry
    Spec.assertEqWith s "both planes are face up, and Spatial Merging is not" (List.sort (faceUpNames merged)) [cardName "Panopticon", cardName "The Dining Car"]
    Spec.assertEqWith s "CR 701.31d Panopticon drew alice one card" (S.handSize S.alice merged) 1
    Spec.assertEqWith s "CR 701.31d The Dining Car made each player a Food" (Set.size (GameState.battlefield merged)) 2
    Spec.assertEqWith s "the other revealed cards are on the bottom in the stated order" (deckNames S.alice merged) (fmap cardName ["Orzhova", "Tazeem", "Spatial Merging", "Fixed Point in Time", "Mutual Epiphany"])

  -- Spatial Merging's ruling: the next planeswalk leaves both planes, and
  -- their owner chooses their order on the bottom -- each way round, so the
  -- order is alice's answer and not the engine's.
  Spec.it s "CR 401.4 the owner orders the planes a planeswalk leaves together" $ do
    merged <- spatialMerging s registry
    let leaving bottommost = S.runPure (bottomFirst merged bottommost) merged (Planechase.planeswalk PlaneswalkCause.Instruction PlaneswalkAway.FromEveryCard Nothing S.alice >> Engine.priorityLoop)
    Spec.assertEqWith s "the walk reaches Orzhova" (faceUpNames (leaving "Panopticon")) [cardName "Orzhova"]
    Spec.assertEqWith s "Panopticon bottommost when alice says so" (deckNames S.alice (leaving "Panopticon")) (fmap cardName ["Tazeem", "Spatial Merging", "Fixed Point in Time", "Mutual Epiphany", "The Dining Car", "Panopticon"])
    Spec.assertEqWith s "The Dining Car bottommost when alice says so" (deckNames S.alice (leaving "The Dining Car")) (fmap cardName ["Tazeem", "Spatial Merging", "Fixed Point in Time", "Mutual Epiphany", "Panopticon", "The Dining Car"])

  -- Interplanar Tunnel's encounter (Oracle text checked on Scryfall,
  -- 2026-11-16): alice reveals down to her fifth plane, keeping Panopticon
  -- ("When you planeswalk to Panopticon, draw a card.") rather than the first
  -- one, Orzhova, and the rest go under Unyaro and Tazeem in the order the
  -- randomness answered (reversed here), nobody arranging them. Planeswalking
  -- away from the phenomenon (CR 312.7) turns up Panopticon.
  Spec.it s "CR 608.2d Interplanar Tunnel puts the plane chosen on top and the rest on the bottom at random" $ do
    tunnelled <- interplanarTunnel s registry
    Spec.assertEqWith s "the walk away reaches Panopticon" (faceUpNames tunnelled) [cardName "Panopticon"]
    Spec.assertEqWith s "whose trigger drew alice a card" (S.handSize S.alice tunnelled) 1
    Spec.assertEqWith s "the rest are on the bottom in the random order, beneath the unrevealed cards" (deckNames S.alice tunnelled) (fmap cardName ["Unyaro", "Tazeem", "Akoum", "Naya", "Fixed Point in Time", "Grixis", "Mutual Epiphany", "Orzhova", "Interplanar Tunnel"])

  -- Sanctum of Serra on the planar die's road: alice planeswalks away and every
  -- nonland permanent is destroyed, whoever controls it; the Forest stays. Its
  -- chaos ability ("you may have your life total become 20") on the pair, taken
  -- and declined.
  Spec.it s "CR 603.10g planeswalking away from Sanctum of Serra destroys all nonland permanents" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    ring <- S.printingOf s registry "Sol Ring"
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Sanctum of Serra", "Tazeem"]
    let (_, b1) = S.addPermanent bears S.alice (inMain S.alice board)
        (_, b2) = S.addPermanent ring S.bob b1
        (_, stocked) = S.addPermanent forest S.alice b2
        walked = rollAndResolve 6 stocked
        hurt = stocked {GameState.players = Map.adjust (\p -> p {Player.life = 7}) S.alice (GameState.players stocked)}
        declining :: Prompt.Prompt r -> r
        declining p = case p of
          Prompt.ChooseOptional {} -> OptionalDecision.Declines
          _ -> rolling 5 p
        exercising :: Prompt.Prompt r -> r
        exercising p = case p of
          Prompt.ChooseOptional {} -> OptionalDecision.Exercises
          _ -> rolling 5 p
        rolled = Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop
    Spec.assertEqWith s "CR 603.10g alice's Grizzly Bears and bob's Sol Ring are destroyed" (zoneNames Zone.Graveyard S.alice walked, zoneNames Zone.Graveyard S.bob walked) ([cardName "Grizzly Bears"], [cardName "Sol Ring"])
    Spec.assertEqWith s "and alice's Forest stays" (length (named "Forest" walked)) 1
    Spec.assertEqWith s "chaos: alice may have her life total become 20" (S.lifeOf S.alice (S.runPure exercising hurt rolled)) (Just 20)
    Spec.assertEqWith s "and may decline" (S.lifeOf S.alice (S.runPure declining hurt rolled)) (Just 7)

  -- Mount Keralia, Plane -- Regatha (Oracle text checked on Scryfall,
  -- 2026-11-14): a pressure counter at each end step, the active player being
  -- the planar controller (CR 901.6), damage from the
  -- departed plane (CR 608.2h), and the chaos shield over planes by name (CR
  -- 609.7b), which outlives the plane it came from.
  Spec.it s "CR 608.2h planeswalking away from Mount Keralia deals its pressure, and its chaos shield spares alice's permanents" $ do
    giant <- S.printingOf s registry "Hill Giant"
    bears <- S.printingOf s registry "Grizzly Bears"
    jace <- S.printingOf s registry "Jace Beleren"
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Mount Keralia", "Tazeem"]
    let (giantId, b1) = S.addPermanent giant S.alice board
        (alicesJace, b2) = S.addPermanent jace S.alice b1
        (_, b3) = S.addPermanent bears S.bob b2
        (bobsJace, b4) = S.addPermanent jace S.bob b3
        loyal = S.addCounter CounterKind.Loyalty 3 bobsJace (S.addCounter CounterKind.Loyalty 3 alicesJace b4)
        pressured = inMain S.alice (endStep S.bob (endStep S.alice loyal))
        keralia = Maybe.fromMaybe S.noSource (Maybe.listToMaybe (Planechase.faceUp pressured))
        walked = rollAndResolve 6 pressured
        -- CR 901.9: the second roll costs {1}, which the Forest pays.
        shielded = rollAndResolve 6 (rollAndResolve 5 (snd (S.addPermanent forest S.alice pressured)))
        loyalty = S.counterOf CounterKind.Loyalty
    Spec.assertEqWith s "CR 901.6 alice's end step and bob's: two pressure counters" (S.counterOf pressure keralia pressured) 2
    Spec.assertEqWith s "CR 608.2h the departed plane dealt two to alice's Hill Giant" (S.damageOf giantId walked) (Just 2)
    Spec.assertEqWith s "and two to each Jace" (loyalty alicesJace walked, loyalty bobsJace walked) (1, 1)
    Spec.assertEqWith s "and bob's Grizzly Bears died" (zoneNames Zone.Graveyard S.bob walked) [cardName "Grizzly Bears"]
    Spec.assertEqWith s "CR 701.31b Tazeem is face up, Mount Keralia face down" (faceUpNames walked, deckNames S.alice walked) ([cardName "Tazeem"], [cardName "Mount Keralia"])
    Spec.assertEqWith s "the second roll walked to Tazeem" (faceUpNames shielded) [cardName "Tazeem"]
    Spec.assertEqWith s "CR 609.7b after chaos, alice's Hill Giant takes nothing" (S.damageOf giantId shielded) (Just 0)
    Spec.assertEqWith s "nor her Jace, while bob's takes two" (loyalty alicesJace shielded, loyalty bobsJace shielded) (3, 1)
    Spec.assertEqWith s "and bob's Grizzly Bears still died" (zoneNames Zone.Graveyard S.bob shielded) [cardName "Grizzly Bears"]

  -- Eloren Wilds, Plane -- Shandalar (Oracle text checked on Scryfall,
  -- 2026-11-04). Bob taps while alice is the planar controller, so "that player"
  -- is no "you". Sol Ring's mana is an artifact's and the extra {C} is the
  -- plane's (its ruling, CR 106.3).
  Spec.it s "CR 106.12a Eloren Wilds adds one more of what a tapped permanent made, to who tapped it" $ do
    ring <- S.printingOf s registry "Sol Ring"
    board <- planarBoard s registry ["Eloren Wilds", "Tazeem"]
    let (ringId, stocked) = S.addPermanent ring S.bob (inMain S.alice board)
        tapped = S.runPure S.identityAnswer stocked (S.tapForMana ringId)
        units gs pid = case Game.poolOf pid gs of Mana.Type.MkMana us -> us
    Spec.assertEqWith s "CR 106.4 bob holds three colorless" (fmap ManaUnit.manaType (units tapped S.bob)) (replicate 3 ManaType.Colorless)
    Spec.assertEqWith s "the third is the plane's, no artifact's" (fmap (Set.null . ManaUnit.tags) (units tapped S.bob)) [False, False, True]
    Spec.assertEqWith s "alice, the plane's controller, holds none" (fmap ManaUnit.manaType (units tapped S.alice)) []
  -- Gyre Engineer makes {G}{U}: one mana of ONE type, and the type is bob's to
  -- choose (Heartbeat of Spring's ruling, of this wording).
  Spec.it s "Eloren Wilds offers the tapped permanent's two types and adds the one chosen" $ do
    engineer <- S.printingOf s registry "Gyre Engineer"
    board <- planarBoard s registry ["Eloren Wilds", "Tazeem"]
    let (engineerId, stocked) = S.addPermanent engineer S.bob (inMain S.alice board)
        typesAfter :: (forall r. Prompt.Prompt r -> r) -> [ManaType.ManaType]
        typesAfter pick = case Game.poolOf S.bob (S.runPure pick stocked (S.tapForMana engineerId)) of
          Mana.Type.MkMana us -> fmap ManaUnit.manaType us
        taking :: (forall a. NonEmpty.NonEmpty a -> a) -> Prompt.Prompt r -> r
        taking which p = case p of
          Prompt.ChooseManaType _ _ _ offered -> which offered
          _ -> S.identityAnswer p
        green = ManaType.Colored Color.Green
        blue = ManaType.Colored Color.Blue
    Spec.assertEqWith s "the first offered is the {U} it made" (typesAfter (taking NonEmpty.head)) [green, blue, blue]
    Spec.assertEqWith s "the last offered is the {G} it made" (typesAfter (taking NonEmpty.last)) [green, blue, green]
  -- "Whenever chaos ensues, target player can't cast spells until a player
  -- planeswalks." The Bears are alice's in each board; only the target differs.
  Spec.it s "CR 901.11 Eloren Wilds' chaos stops the target casting until a player planeswalks" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Eloren Wilds", "Tazeem"]
    let (_, f1) = S.addPermanent forest S.alice (inMain S.alice board)
        (_, f2) = S.addPermanent forest S.alice f1
        (bearId, stocked) = S.addHandCard bears S.alice f2
        aiming :: PlayerId.PlayerId -> Prompt.Prompt r -> r
        aiming pid p = case p of
          Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer pid))) sets
          Prompt.RollDie _ -> 5
          _ -> S.identityAnswer p
        chaosOn pid = S.runPure (aiming pid) stocked (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        walked = S.runPure (rolling 6) (chaosOn S.alice) (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        mayCast gs = any (S.isCastOf bearId) (Action.legalActions S.alice gs)
    Spec.assertBool s (mayCast stocked) "alice may cast the Bears before chaos"
    Spec.assertBool s (mayCast (chaosOn S.bob)) "and after chaos aimed at bob"
    Spec.assertBool s (not (mayCast (chaosOn S.alice))) "CR 611.2a not after chaos aimed at her"
    Spec.assertBool s (mayCast walked) "CR 901.11 and again once a player planeswalks"

  -- Celestine Reef: "Creatures without flying or islandwalk can't attack." on
  -- bob's turn, against Grizzly Bears, Ornithopter and Meandering Towershell.
  Spec.it s "CR 508.1c Celestine Reef keeps creatures without flying or islandwalk from attacking" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    thopter <- S.printingOf s registry "Ornithopter"
    towershell <- S.printingOf s registry "Meandering Towershell"
    board <- planarBoard s registry ["Celestine Reef"]
    let (bearId, b1) = S.addPermanent bears S.bob board
        (thopterId, b2) = S.addPermanent thopter S.bob b1
        (shellId, stocked) = S.addPermanent towershell S.bob b2
        declaring = declaringAt S.alice (inMain S.bob stocked)
        mayAttack oid = Combat.legalAttackDeclarationAs S.bob [(oid, AttackTarget.OfPlayer S.alice)] declaring
    Spec.assertBool s (not (mayAttack bearId)) "Grizzly Bears may not attack"
    Spec.assertBool s (mayAttack thopterId) "Ornithopter, flying, may"
    Spec.assertBool s (mayAttack shellId) "Meandering Towershell, islandwalk, may"

  -- Celestine Reef's chaos: "until a player planeswalks, you can't lose the
  -- game". alice at 0 life stays in the game, and loses once she planeswalks,
  -- paying {1} for her second roll with a Forest.
  Spec.it s "CR 901.11 Celestine Reef's chaos keeps alice in the game until a player planeswalks" $ do
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Celestine Reef", "Tazeem"]
    let (_, stocked) = S.addPermanent forest S.alice (inMain S.alice board)
        chaos = rollAndResolve 5 stocked
        dying gs = gs {GameState.players = Map.adjust (\p -> p {Player.life = 0}) S.alice (GameState.players gs)}
        held = S.runPure S.identityAnswer (dying chaos) Engine.priorityLoop
        walked = S.runPure (rolling 6) held (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        unprotected = S.runPure S.identityAnswer (dying stocked) Engine.priorityLoop
    Spec.assertBool s (elem S.alice (Game.stillPlaying held)) "CR 901.11 at 0 life after chaos, alice is still in the game"
    Spec.assertBool s (notElem S.alice (Game.stillPlaying walked)) "and once she planeswalks she loses"
    Spec.assertBool s (notElem S.alice (Game.stillPlaying unprotected)) "with no chaos, 0 life loses at once"

  -- Inys Haen: "When you planeswalk to Inys Haen ..., mill three cards." and
  -- "When you planeswalk away from Inys Haen, each player returns all land
  -- cards from their graveyard to the battlefield tapped." alice walks to it,
  -- milling three Forests, then away, paying {1} with a Forest; bob's Forest
  -- comes back under his control.
  Spec.it s "CR 603.10g Inys Haen mills on the way in and returns every graveyard's lands tapped on the way out" $ do
    forest <- S.printingOf s registry "Forest"
    board <- planarBoard s registry ["Academy at Tolaria West", "Inys Haen", "Tazeem"]
    let (_, b1) = S.addPermanent forest S.alice (inMain S.alice board)
        (_, stocked) = S.addGraveyardCard forest S.bob b1
        arrived = rollAndResolve 6 stocked
        left = S.runPure (rolling 6) arrived (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        alicesForests gs = filter (\oid -> Projection.controllerOf oid gs == Just S.alice) (named "Forest" gs)
    Spec.assertEqWith s "CR 701.31d walking to Inys Haen milled three" (length (zoneNames Zone.Graveyard S.alice arrived)) 3
    Spec.assertEqWith s "CR 603.10g walking away returned alice's three Forests beside the one she tapped" (length (alicesForests left)) 4
    Spec.assertBool s (all (\x -> Game.isTapped x left) (alicesForests left)) "all tapped"
    Spec.assertEqWith s "and bob's Forest under his control" (fmap (\x -> Projection.controllerOf x left) (filter (\oid -> Projection.controllerOf oid left == Just S.bob) (named "Forest" left))) [Just S.bob]
    Spec.assertEqWith s "no land is left in a graveyard" (zoneNames Zone.Graveyard S.alice left, zoneNames Zone.Graveyard S.bob left) ([], [])

  -- Mojave Desert: "each player searches their library for up to two basic
  -- land or Desert cards and puts them onto the battlefield tapped ... If a
  -- Desert entered the battlefield under a player's control this way, they
  -- create a 1/1 black Snake creature token with deathtouch." alice finds her
  -- Desert and a Forest, bob two Forests.
  Spec.it s "CR 608.2c walking to Mojave Desert gives a Snake to the player whose Desert entered, and not to the other" $ do
    desert <- S.printingOf s registry "Desert"
    board <- planarBoard s registry ["Academy at Tolaria West", "Mojave Desert"]
    let (desertId, stocked) = S.addLibraryCard desert S.alice (inMain S.alice board)
        preferring :: Prompt.Prompt r -> r
        preferring p = case p of
          Prompt.Search _ _ offered cap -> List.genericTake cap (filter (== desertId) offered <> filter (/= desertId) offered)
          _ -> rolling 6 p
        walked = S.runPure preferring stocked (Planechase.roll S.manaPerformer S.alice >> Engine.priorityLoop)
        tappedHeldBy name pid = length (filter (\oid -> Projection.controllerOf oid walked == Just pid && Game.isTapped oid walked) (named name walked))
    Spec.assertEqWith s "Mojave Desert is the face-up plane" (faceUpNames walked) [cardName "Mojave Desert"]
    Spec.assertEqWith s "CR 701.23 alice's Desert and Forest entered tapped" (tappedHeldBy "Desert" S.alice, tappedHeldBy "Forest" S.alice) (1, 1)
    Spec.assertEqWith s "and bob's two Forests" (tappedHeldBy "Forest" S.bob) 2
    Spec.assertEqWith s "only alice, whose Desert entered, made a Snake" (controllersNamed "Snake Token" walked) [Just S.alice]

  -- Mojave Desert's chaos: "create X 1/1 black Snake creature token with
  -- deathtouch, where X is 1 plus the number of nonbasic land types among lands
  -- that player controls", that player read as the trigger's controller, alice
  -- (docs/decisions/whose-lands-mojave-deserts-chaos-counts.md).
  -- Her Desert and Scavenger Grounds share one Desert type, Urza's Mine adds
  -- Urza's and Mine, the Forest's basic type adds nothing, and bob's Cave is
  -- not hers: X is 1 + 3.
  Spec.it s "CR 205.3i Mojave Desert's chaos makes one Snake plus one per nonbasic land type among alice's lands" $ do
    lands <- traverse (S.printingOf s registry) ["Forest", "Desert", "Scavenger Grounds", "Urza's Mine"]
    tunnel <- S.printingOf s registry "Secret Tunnel"
    board <- planarBoard s registry ["Mojave Desert"]
    let alices = List.foldl' (\gs land -> snd (S.addPermanent land S.alice gs)) (inMain S.alice board) lands
        (_, stocked) = S.addPermanent tunnel S.bob alices
        chaos = rollAndResolve 5 stocked
    Spec.assertEqWith s "four Snakes, all alice's" (controllersNamed "Snake Token" chaos) (replicate 4 (Just S.alice))

-- The controllers of the permanents with this name.
controllersNamed :: String -> GameState.GameState -> [Maybe PlayerId.PlayerId]
controllersNamed name gs = fmap (\x -> Projection.controllerOf x gs) (named name gs)

-- The controllers of the face-up planar cards with this name.
faceUpControllers :: String -> GameState.GameState -> [Maybe PlayerId.PlayerId]
faceUpControllers name gs = fmap (\oid -> Projection.controllerOf oid gs) (filter (\oid -> fmap Face.name (Game.faceOf oid gs) == cardName name) (Planechase.faceUp gs))

-- The names of the cards in this player's zone, ordered.
zoneNames :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [Maybe CardName.CardName]
zoneNames zone pid gs = List.sort (fmap (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))

-- The declare attackers step with `defending` as the one defending player.
declaringAt :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
declaringAt defending gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
            TurnRegisters.combat = Combat.emptyCombat {Combat.Type.defenders = [defending]}
          }
    }

-- Mount Keralia's counter.
pressure :: CounterKind.CounterKind Keyword.Keyword
pressure = CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "pressure"))
