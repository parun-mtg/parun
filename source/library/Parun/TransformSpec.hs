{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- The CR 701.27 transform cases a scenario cannot express; the rest live in
-- data/scenarios/transform/. Each case here names what it needs and no scenario
-- check or move offers:
--
-- \* CR 712.11a's second sentence: no printed card puts a card that is not
--   double-faced onto the battlefield transformed, so the instruction is issued
--   straight at Parun.Engine.Event.Move.changeZoneEntering.
--
-- \* CR 701.27f's "each event is read at its own turn": it needs one resolution
--   that turns a permanent over twice, and no printed card does; the
--   transformEveryCreature sweep stands in for it.
--
-- \* CR 604.2 / 801.16's loop attribution, Parun.Engine.Event.Trigger.firesWithout:
--   a unit call on the trigger machinery, which no scenario move or check reaches.
--
-- \* CR 712.8's "only the front face is offered from a hand": the back face
--   prints no mana cost, so the offered actions read the same either way, and
--   the case asserts Parun.Engine.Card.castableFaces directly, which no scenario
--   check reads.
--
-- \* CR 702.146a's granted disturb: its producer, Synthetic Restless Vigil, is a
--   synthetic card, and the Haskell case stays until a printed one is found.
module Parun.TransformSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as A
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Aang, at the Crossroads // Aang, Destined Savior: a Human on its front face
-- and not on its back, which is what the bystander cases below turn over.
aangFront :: CardName.CardName
aangFront = CardName.MkCardName (Text.pack "Aang, at the Crossroads")

-- "Transform all creatures", the shape CR 701.27a takes when a spell rather than
-- the permanent's own ability asks -- Moonmist's "transform all Humans" with a
-- wider filter, for the cases below that turn a permanent over without its own
-- ability.
transformEveryCreature :: Effect.Effect card ability
transformEveryCreature = Effect.Transform (ObjectRef.EachMatching (Filter.Type.HasCardType CardType.Creature))

-- alice and bob, nothing on the battlefield: the base every case here builds on.
emptyBoard :: GameState.GameState
emptyBoard = Setup.emptyGame S.bothPlayers

-- The sweep as some named object's resolution. `resolving` is what CR 701.27g
-- asks about -- whether the thing turning the permanent over is an ABILITY of
-- that permanent -- so it is a parameter rather than baked in.
sweepFrom :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
sweepFrom resolving gs = S.runPure S.identityAnswer gs (Resolve.applyEffect resolving S.noSource S.alice Map.empty Map.empty transformEveryCreature)

-- The sweep as a resolution with no live object behind it at all -- S.noSource
-- names nothing, which is what an effect applied straight in a spec looks like.
sweep :: GameState.GameState -> GameState.GameState
sweep = sweepFrom S.noSource

-- CR 117.5's settle, where CR 603.3 gathers what triggered and puts it on the
-- stack.
gather :: GameState.GameState -> GameState.GameState
gather gs = S.runPure S.identityAnswer gs Engine.settleForPriority

resolveTop :: GameState.GameState -> GameState.GameState
resolveTop gs = S.runPure S.identityAnswer gs Stack.resolveTop

-- Resolve EVERYTHING the gather put on the stack, not just its top.
resolveStack :: GameState.GameState -> GameState.GameState
resolveStack gs = foldr (\_ g -> resolveTop g) gs (TurnRegisters.stack (GameState.turn gs))

-- The face this permanent is showing, by name (CR 709.4a).
faceNameOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe CardName.CardName
faceNameOf oid gs = fmap Face.name (Game.faceOf oid gs)

-- What Cult of the Waxing Moon makes.
wolfToken :: CardName.CardName
wolfToken = CardName.MkCardName (Text.pack "Wolf Token")

-- The front face Thraben Gargoyle's card prints.
gargoyleName :: CardName.CardName
gargoyleName = CardName.MkCardName (Text.pack "Thraben Gargoyle")

-- The back face Thraben Gargoyle's card prints.
antagonizerName :: CardName.CardName
antagonizerName = CardName.MkCardName (Text.pack "Stonewing Antagonizer")

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Transform" $ do
  -- CR 712.8: "A double-faced spell is cast with its front face up by default."
  -- ONE name offered from a hand, where CR 716.3's adventurer card offers two and
  -- CR 709.3's split card offers two -- the whole difference between the layouts
  -- at the point of casting.
  --
  -- Asserted TWICE, because the offer list alone cannot tell CR 712.8 from an
  -- accident: Stonewing Antagonizer prints no mana cost, and CR 202.1b's "having
  -- no mana cost represents an unpayable cost" is not a free one
  -- (Parun.Engine.Cost.canPay's Nothing arm), so a back face proposed all the way
  -- to the cost gate would be dropped there and the list would read the same.
  -- The falsifier -- Parun.Engine.Card.castableFaces answering with the whole
  -- NonEmpty, as it does for Split and Adventure -- is caught only by asking
  -- that function directly, so both are here and neither stands alone.
  --
  -- The Gargoyle and not Ratchet, because CR 712.8's "by default" has a printed
  -- exception and Ratchet prints it: a transforming card whose front face has
  -- more than meets the eye offers two names, which is CR 712.8d and is
  -- moreThanMeetsTheEyeSpec's. This case is about a card that has no such
  -- ability, which is what leaves CR 712.8's default the whole answer.
  Spec.it s "CR 712.8 only the front face is offered from a hand" $ do
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    island <- S.printingOf s registry "Island"
    let (gs, _) = S.handOne gargoyle (S.landsInPlay island 1)
        namesOffered = Maybe.mapMaybe (\action -> case action of A.Cast _ n _ -> Just n; _ -> Nothing) (Action.legalActions S.alice gs)
    Spec.assertEqWith
      s
      "CR 712.8: the card proposes its front face and no other"
      (fmap Face.name (Card.castableFaces (Printing.card gargoyle)))
      [gargoyleName]
    Spec.assertEqWith s "and the action list offers that one cast" namesOffered [gargoyleName]
  -- CR 712.11a's second sentence, which has no printing: every card that prints
  -- the "transformed" wording returns ITSELF, and each of them is double-faced.
  -- So the instruction is issued straight at the door, once per layout.
  --
  -- Goblin Piker is the single-faced card, and it appears TWICE -- once
  -- transformed and once not -- so "nothing was ever put onto the battlefield by
  -- this call" cannot be why the refusal reads as one. Thraben Gargoyle is the
  -- other control: the same call, the same board shape, a double-faced card, and
  -- it enters showing the face CR 712.11a names.
  Spec.it s "CR 712.11a a card that isn't double-faced stays in its current zone" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    let transformed = EntryRiders.defaultValue {EntryRiders.transformed = True}
        put riders printing =
          let (board, oid) = S.handOne printing emptyBoard
           in (oid, S.runPure S.identityAnswer board (Monad.void (Event.changeZoneEntering Settle.none oid Zone.Battlefield LibraryPosition.defaultValue riders (Just S.alice))))
        (refusedId, refused) = put transformed piker
        (_, entered) = put EntryRiders.defaultValue piker
        (_, turned) = put transformed gargoyle
    Spec.assertEqWith s "the single-faced card is the same object, still in hand" (fmap Object.zone (Game.lookupObject refusedId refused)) (Just Zone.Hand)
    Spec.assertEqWith s "so nothing entered the battlefield" (Game.zoneMembers Zone.Battlefield S.alice refused) []
    Spec.assertEqWith s "the same card put there UNtransformed does enter" (fmap (\oid -> Projection.namesOf oid entered) (Game.zoneMembers Zone.Battlefield S.alice entered)) [Set.singleton (CardName.MkCardName (Text.pack "Goblin Piker"))]
    Spec.assertEqWith s "and a double-faced card enters showing its back face" (fmap (\oid -> Projection.namesOf oid turned) (Game.zoneMembers Zone.Battlefield S.alice turned)) [Set.singleton antagonizerName]
  -- The only board that can tell the SAMPLE from a live read, and the one
  -- Parun.Types.Transformed's own argument names: a permanent that turns twice
  -- before the CR 117.5 scan. Two turns is one resolution's two clauses -- CR
  -- 701.27g's gate is only for a permanent's own ability, and `sweep` is neither
  -- -- so both events wait for the same scan, at which the board shows the front
  -- face and nothing else.
  --
  -- CR 701.27f reads each event at its own turn, so exactly one of the two is a
  -- turn into a non-Human creature. An arm re-deriving the characteristics at the
  -- scan sees a Human twice over and makes no Wolf at all.
  Spec.it s "CR 701.27f each event is read at its own turn, not at the scan" $ do
    cult <- S.printingOf s registry "Cult of the Waxing Moon"
    aang <- S.printingOf s registry "Aang, at the Crossroads"
    let (_, withCult) = S.addPermanent cult S.alice emptyBoard
        (aangId, board) = S.addPermanent aang S.alice withCult
        turned = sweep (sweep board)
        after = resolveStack (gather turned)
    Spec.assertEqWith s "the one turn into a non-Human made one Wolf" (S.countOnBattlefieldByName wolfToken S.alice after) 1
    Spec.assertEqWith s "and the scan saw a Human, the permanent being back on its front face" (faceNameOf aangId turned) (Just aangFront)
  -- CR 801.16's loop attribution asks whether a trigger fires with some
  -- permanents' effects removed (Event.Trigger.firesWithout), re-reading the
  -- event's snapshot on that board. alice's Synthetic Turnabout Brute has its
  -- regenerate ability only while she controls a Demon (CR 604.2), so removing
  -- her Renegade Demon flips the clause while leaving the Brute's
  -- characteristics as they were, and the Audit's trigger no longer fires. Asked
  -- of the entry point directly: no mandatory loop in data/cards/ turns a
  -- permanent over each cycle.
  Spec.it s "CR 604.2 / 801.16 the Audit's trigger does not fire without the Demon" $ do
    audit <- S.printingOf s registry "Synthetic Turnabout Audit"
    initiate <- S.printingOf s registry "Synthetic Turnabout Initiate"
    demon <- S.printingOf s registry "Renegade Demon"
    let (auditId, withAudit) = S.addPermanent audit S.alice emptyBoard
        (_, withInitiate) = S.addPermanent initiate S.alice withAudit
        (demonId, board) = S.addPermanent demon S.alice withInitiate
        turned = sweep board
        transforms = filter (\logged -> case LoggedEvent.event logged of GameEvent.Transformed _ -> True; _ -> False) (Foldable.toList (TurnRegisters.events (GameState.turn turned)))
        audits = filter (\p -> PendingTrigger.source p == TriggerSource.OfObject auditId) (Trigger.eventTriggers transforms turned)
    Spec.assertEqWith s "without the Demon the Audit's trigger does not fire" (fmap (\p -> Trigger.firesWithout (Set.singleton demonId) p turned) audits) [False]
    Spec.assertEqWith s "with it, it does" (fmap (\p -> Trigger.firesWithout Set.empty p turned) audits) [True]
  -- The same rule from the other side: a disturb GRANTED. Synthetic Restless
  -- Vigil {2}{U} Enchantment, "Creature cards in your graveyard have disturb
  -- {1}{U}", over Thraben Gargoyle {1} 2/2 // Stonewing Antagonizer 4/2, which
  -- prints no disturb. CR 613.1f gives the buried front face the ability, and CR
  -- 712.8d lets it reach the back face. A pair of boards differing only in the
  -- Vigil; two Islands pay the granted {1}{U}, and the Gargoyle's own {1} is no
  -- route out of a graveyard at all.
  Spec.it s "CR 702.146a a disturb granted to a card in a graveyard casts it transformed" $ do
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    island <- S.printingOf s registry "Island"
    vigil <- S.printingOf s registry "Synthetic Restless Vigil"
    let onTurn gs =
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.priority = Just S.alice
                  }
            }
        (buried, without) = fmap onTurn (S.addGraveyardCard gargoyle S.alice (S.landsInPlay island 2))
        granted = snd (S.addPermanent vigil S.alice without)
        antagonizer = CardName.MkCardName (Text.pack "Stonewing Antagonizer")
        offeredNames gs = do
          A.Cast o n _ <- Action.legalActions S.alice gs
          Monad.guard (o == buried)
          pure n
        resolved = S.runPure S.identityAnswer (S.runPure S.identityAnswer granted (Cast.castSpell S.manaPerformer S.alice buried antagonizer Facing.FaceUp)) Stack.resolveTop
        gargoyleIn gs = filter (\o -> fmap S.nameOf (Game.cardOf o gs) == Just (S.printingName gargoyle)) (Game.zoneMembers Zone.Battlefield S.alice gs)
    Spec.assertEqWith s "CR 712.8a / 702.146b it arrives back face up: the 4/2 Antagonizer" (fmap (\o -> (Projection.namesOf o resolved, S.powerToughnessOf o resolved)) (gargoyleIn resolved)) [(Set.singleton antagonizer, Just (4, 2))]
    Spec.assertEqWith s "CR 613.1f the Vigil offers the back face, and without it the graveyard offers nothing" (offeredNames granted, offeredNames without) ([antagonizer], [])
