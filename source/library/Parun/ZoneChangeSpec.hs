{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Resolve over the effects that move an object between zones or
-- change a life total: library position, drawing, losing life, the life-total
-- exchanges and the zone exchanges. The machinery is Parun.ResolveSpec.
module Parun.ZoneChangeSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- The names of the cards in one player's copy of a zone, in that zone's order.
-- Named rather than compared by id because CR 400.7 mints a new object on every
-- move, so an id taken before a zone change never matches the one after it.
namesIn :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [Maybe CardName.CardName]
namesIn zone pid gs = fmap (\oid -> fmap S.nameOf (Game.cardOf oid gs)) (Game.zoneMembers zone pid gs)

-- Answers ChooseTargets by pointing every slot at bob (the opponent), otherwise
-- behaves like identityAnswer. Used to aim a player-targeting spell at bob.
atBobAnswer :: Prompt.Prompt r -> r
atBobAnswer p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets
  _ -> S.identityAnswer p

-- atBobAnswer with Library of Leng's CR 614.1a "may" answered as given.
lengAnswer :: OptionalDecision.OptionalDecision -> Prompt.Prompt r -> r
lengAnswer decision p = case p of
  Prompt.ChooseRedirect {} -> decision
  _ -> atBobAnswer p

-- CR 401.4's owner, answering Prompt.ArrangeLibraryArrivals: bob reverses the
-- order he is offered when `reversing`, and keeps it otherwise; any other seat
-- asked keeps it, so asking the wrong player leaves the move order.
arrangedBy :: Bool -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> [Natural.Natural]
arrangedBy reversing pid oids
  | reversing && pid == S.bob = reverse (zipWith const [0 ..] oids)
  | otherwise = zipWith const [0 ..] oids

-- Library of Leng under bob, who holds a Forest and an Island over a library
-- of one Goblin Piker; alice casts Mind Rot at him and he puts both discards on
-- top. Two cards are his whole hand, so CR 609.3 takes both unasked, in hand
-- order: handCards adds at the front, so the Island goes first and the Forest
-- lands on it. Returns the resolved state.
lengMindRotBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m GameState.GameState
lengMindRotBoard s registry reversing = do
  swamp <- S.printingOf s registry "Swamp"
  forest <- S.printingOf s registry "Forest"
  island <- S.printingOf s registry "Island"
  piker <- S.printingOf s registry "Goblin Piker"
  mindRot <- S.printingOf s registry "Mind Rot"
  leng <- S.printingOf s registry "Library of Leng"
  let base = S.landsInPlay swamp 3
      (_, withLeng) = S.addPermanent leng S.bob base
      (_, stocked) = S.addLibraryCard piker S.bob withLeng
      withHand = handCards island S.bob 1 (handCards forest S.bob 1 stocked)
      (gs, spellId) = S.handOne mindRot withHand
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ArrangeLibraryArrivals _ pid _ oids -> arrangedBy reversing pid oids
        _ -> lengAnswer OptionalDecision.Exercises p
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice spellId))
  pure (snd (Engine.runGamePure answer cast Stack.resolveTop))

-- Wheel of Sun and Moon, alice's, enchanting bob, who controls a Goblin Piker
-- and an Ogre Sentry over a library of one Typhoid Rats; alice casts Day of
-- Judgment, and both creatures go to the bottom of bob's library. Returns the
-- resolved state.
wheelJudgmentBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m GameState.GameState
wheelJudgmentBoard s registry reversing = do
  plains <- S.printingOf s registry "Plains"
  piker <- S.printingOf s registry "Goblin Piker"
  sentry <- S.printingOf s registry "Ogre Sentry"
  rats <- S.printingOf s registry "Typhoid Rats"
  wheel <- S.printingOf s registry "Wheel of Sun and Moon"
  judgment <- S.printingOf s registry "Day of Judgment"
  let base = S.landsInPlay plains 4
      (wheelId, withWheel) = S.addPermanent wheel S.alice base
      enchanting = S.attachTo wheelId (Recipient.ToPlayer S.bob) withWheel
      (_, withPiker) = S.addPermanent piker S.bob enchanting
      (_, withSentry) = S.addPermanent sentry S.bob withPiker
      (_, stocked) = S.addLibraryCard rats S.bob withSentry
      (gs, spellId) = S.handOne judgment stocked
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ArrangeLibraryArrivals _ pid _ oids -> arrangedBy reversing pid oids
        _ -> S.identityAnswer p
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice spellId))
  pure (snd (Engine.runGamePure answer cast Stack.resolveTop))

-- Wheel of Sun and Moon, alice's, enchanting bob, over a library of Plains,
-- Island, Swamp, Mountain and Forest from the top, then a Goblin Piker; alice
-- casts Tome Scour at bob, and the five milled cards go to the bottom of that
-- same library one by one. Returns the resolved state.
wheelScourBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m GameState.GameState
wheelScourBoard s registry reversing = do
  island <- S.printingOf s registry "Island"
  wheel <- S.printingOf s registry "Wheel of Sun and Moon"
  scour <- S.printingOf s registry "Tome Scour"
  pile <- traverse (S.printingOf s registry) ["Goblin Piker", "Forest", "Mountain", "Swamp", "Island", "Plains"]
  let base = S.landsInPlay island 1
      (wheelId, withWheel) = S.addPermanent wheel S.alice base
      enchanting = S.attachTo wheelId (Recipient.ToPlayer S.bob) withWheel
      stocked = Foldable.foldl' (\g printing -> snd (S.addLibraryCard printing S.bob g)) enchanting pile
      (gs, spellId) = S.handOne scour stocked
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ArrangeLibraryArrivals _ pid _ oids -> arrangedBy reversing pid oids
        _ -> atBobAnswer p
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice spellId))
  pure (snd (Engine.runGamePure answer cast Stack.resolveTop))

-- Wheel of Sun and Moon enchanting alice, over her library of Plains, Island,
-- Goblin Piker and Swamp from the top; she casts Curate and surveils both top
-- cards into her graveyard, Plains first, so both go to the bottom; then she
-- draws the Piker, and Curate itself follows them under (CR 608.2n). She
-- reverses the arrangement she is offered when
-- `reversing`. Returns the resolved state.
wheelCurateBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m GameState.GameState
wheelCurateBoard s registry reversing = do
  island <- S.printingOf s registry "Island"
  wheel <- S.printingOf s registry "Wheel of Sun and Moon"
  curate <- S.printingOf s registry "Curate"
  pile <- traverse (S.printingOf s registry) ["Swamp", "Goblin Piker", "Island", "Plains"]
  let base = S.landsInPlay island 2
      (wheelId, withWheel) = S.addPermanent wheel S.alice base
      enchanting = S.attachTo wheelId (Recipient.ToPlayer S.alice) withWheel
      stocked = Foldable.foldl' (\g printing -> snd (S.addLibraryCard printing S.alice g)) enchanting pile
      (gs, spellId) = S.handOne curate stocked
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseSurveil _ _ looked -> (looked, [])
        Prompt.ArrangeLibraryArrivals _ pid _ oids
          | reversing && pid == S.alice -> reverse (zipWith const [0 ..] oids)
          | otherwise -> zipWith const [0 ..] oids
        _ -> S.identityAnswer p
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice spellId))
  pure (snd (Engine.runGamePure answer cast Stack.resolveTop))

-- CR 404.3's owner, answering Prompt.ArrangeGraveyardCards: bob gives
-- `answer` the batch he is offered; any other seat asked takes any order, so
-- asking the wrong player leaves the move order.
graveyardBy :: ([ObjectId.ObjectId] -> GraveyardArrangement.GraveyardArrangement) -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> GraveyardArrangement.GraveyardArrangement
graveyardBy answer pid oids
  | pid == S.bob = answer oids
  | otherwise = GraveyardArrangement.AnyOrder

-- Reverse the offered batch.
reversedBatch :: [ObjectId.ObjectId] -> GraveyardArrangement.GraveyardArrangement
reversedBatch oids = GraveyardArrangement.InOrder (reverse (zipWith const [0 ..] oids))

-- bob controls Volrath's Shapeshifter over a library of Ogre Sentry, Plains,
-- Island, Swamp and Mountain from the top, then a Goblin Piker, with his
-- graveyard order set to `order`, or left at the game's default; alice casts Tome Scour at him, so the Sentry
-- is milled first and the Mountain last, and bob gives `answer` any
-- arrangement he is offered. Returns the resolved state and the Shapeshifter.
shapeshifterScourBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Maybe GraveyardOrder.GraveyardOrder -> ([ObjectId.ObjectId] -> GraveyardArrangement.GraveyardArrangement) -> m (GameState.GameState, ObjectId.ObjectId)
shapeshifterScourBoard s registry order arrange = do
  island <- S.printingOf s registry "Island"
  shapeshifter <- S.printingOf s registry "Volrath's Shapeshifter"
  scour <- S.printingOf s registry "Tome Scour"
  pile <- traverse (S.printingOf s registry) ["Goblin Piker", "Mountain", "Swamp", "Island", "Plains", "Ogre Sentry"]
  let base = maybe id (Game.setGraveyardOrder S.bob) order (S.landsInPlay island 1)
      (shifterId, withShifter) = S.addPermanent shapeshifter S.bob base
      stocked = Foldable.foldl' (\g printing -> snd (S.addLibraryCard printing S.bob g)) withShifter pile
      (gs, spellId) = S.handOne scour stocked
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ArrangeGraveyardCards _ pid oids -> graveyardBy arrange pid oids
        _ -> atBobAnswer p
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice spellId))
  pure (snd (Engine.runGamePure answer cast Stack.resolveTop), shifterId)

-- bob controls a Goblin Piker and an Ogre Sentry, and arranges what he is
-- offered with `answer`, his graveyard order Matters; alice casts Day of
-- Judgment. Returns the resolved state.
judgmentBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> ([ObjectId.ObjectId] -> GraveyardArrangement.GraveyardArrangement) -> m GameState.GameState
judgmentBoard s registry arrange = do
  plains <- S.printingOf s registry "Plains"
  piker <- S.printingOf s registry "Goblin Piker"
  sentry <- S.printingOf s registry "Ogre Sentry"
  judgment <- S.printingOf s registry "Day of Judgment"
  let base = Game.setGraveyardOrder S.bob GraveyardOrder.Matters (S.landsInPlay plains 4)
      (_, withPiker) = S.addPermanent piker S.bob base
      (_, withSentry) = S.addPermanent sentry S.bob withPiker
      (gs, spellId) = S.handOne judgment withSentry
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ArrangeGraveyardCards _ pid oids -> graveyardBy arrange pid oids
        _ -> S.identityAnswer p
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice spellId))
  pure (snd (Engine.runGamePure answer cast Stack.resolveTop))

-- alice, her graveyard order Matters, casts Curate over her library of Plains,
-- Island and Goblin Piker from the top and surveils both top cards into her
-- graveyard, Plains first. Any graveyard arrangement she is offered she
-- reverses. Returns the resolved state.
curateBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
curateBoard s registry = do
  island <- S.printingOf s registry "Island"
  curate <- S.printingOf s registry "Curate"
  pile <- traverse (S.printingOf s registry) ["Goblin Piker", "Island", "Plains"]
  let base = Game.setGraveyardOrder S.alice GraveyardOrder.Matters (S.landsInPlay island 2)
      stocked = Foldable.foldl' (\g printing -> snd (S.addLibraryCard printing S.alice g)) base pile
      (gs, spellId) = S.handOne curate stocked
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseSurveil _ _ looked -> (looked, [])
        Prompt.ArrangeGraveyardCards _ _ oids -> reversedBatch oids
        _ -> S.identityAnswer p
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice spellId))
  pure (snd (Engine.runGamePure answer cast Stack.resolveTop))

-- Three seats: alice controls Pulmonic Sliver; carol owns a Lymph Sliver bob
-- controls, over a library of one Goblin Piker each for bob and carol. The
-- Lymph Sliver is destroyed; bob answers the redirect as given and any other
-- seat asked answers the opposite. Returns the state and the two printings the
-- assertions name.
pulmonicBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> OptionalDecision.OptionalDecision -> m (GameState.GameState, Printing.Printing, Printing.Printing)
pulmonicBoard s registry decision = do
  pulmonic <- S.printingOf s registry "Pulmonic Sliver"
  lymph <- S.printingOf s registry "Lymph Sliver"
  piker <- S.printingOf s registry "Goblin Piker"
  let (_, withPulmonic) = S.addPermanent pulmonic S.alice S.threePlayerGame
      (lymphId, withLymph) = S.addPermanent lymph S.carol withPulmonic
      stolen = S.giveControl lymphId S.bob withLymph
      (_, g1) = S.addLibraryCard piker S.bob stolen
      (_, g2) = S.addLibraryCard piker S.carol g1
      opposite = if decision == OptionalDecision.Exercises then OptionalDecision.Declines else OptionalDecision.Exercises
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseRedirect _ pid _ _ -> if pid == S.bob then decision else opposite
        _ -> S.identityAnswer p
      after = S.runPure answer g2 (Event.destroy Settle.none Regenerability.Regenerable [lymphId])
  pure (after, lymph, piker)

-- Add k cards of a printing to pid's hand (each a fresh Hand-zone object).
handCards :: Printing.Printing -> PlayerId.PlayerId -> Int -> GameState.GameState -> GameState.GameState
handCards printing pid k gs =
  let addOne g =
        let (printingId, gP) = Game.intern printing g
            (oid, g1) = Game.freshObjectId gP
            obj =
              (Game.cardObject oid pid printingId Zone.Hand (Timestamp.MkTimestamp 0))
                { Object.sickness = Sickness.Settled pid
                }
         in g1
              { GameState.objects = Map.insert oid obj (GameState.objects g1),
                GameState.hand = Map.insertWith (<>) pid (Seq.singleton oid) (GameState.hand g1)
              }
   in Foldable.foldl' (\g _ -> addOne g) gs [1 .. k]

-- Put k cards of a printing into pid's library, each on top of the last, for a
-- draw to find.
stockLibrary :: Printing.Printing -> PlayerId.PlayerId -> Int -> GameState.GameState -> GameState.GameState
stockLibrary printing pid k gs = Foldable.foldl' (\g _ -> snd (S.addLibraryCard printing pid g)) gs [1 .. k]

-- Who drew, in the order they drew, read off the turn-scoped event log. CR
-- 121.1 makes a draw one library-to-hand move, and a library and a hand each
-- belong to one player, so the moved card's owner is the drawer. Any OTHER route
-- from library to hand would count here too; no fixture below has one.
drawersOf :: GameState.GameState -> [PlayerId.PlayerId]
drawersOf gs =
  let drawer zc =
        if ZoneChange.from zc == Zone.Library && ZoneChange.to zc == Zone.Hand
          then fmap Object.owner (Game.lookupObject (ZoneChange.object zc) gs)
          else Nothing
   in Maybe.mapMaybe drawer (S.zoneChangesOf gs)

zoneChangeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
zoneChangeSpec s registry = Spec.describe s "ZoneChange" $ do
  -- CR 121.2c: "If more than one player is instructed to draw cards, the
  -- active player performs all of their draws first, then each other player
  -- in turn order does the same." The seat order the players map answers in
  -- is not that order, so this needs an active player who is not the first
  -- seat: alice casts an INSTANT on BOB's turn, which makes seat order
  -- [alice, bob, carol] and turn order [bob, carol, alice] disagree.
  --
  -- The draws are read back off the turn-scoped event log -- the same log a
  -- trigger scans (CR 603.2) -- because that is where the order of the
  -- individual draws is observable; the hand sizes alone are order-blind.
  Spec.it s "CR 121.2c Vision Skeins draws for the active player first, then in turn order" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    visionSkeins <- S.printingOf s registry "Vision Skeins"
    let -- S.landsInPlay builds its own two-seat game, so the {1}{U} goes on
        -- a three-seat board one Island at a time.
        withMana = Foldable.foldl' (\g _ -> snd (S.addPermanent island S.alice g)) S.threePlayerGame [1 .. (2 :: Int)]
        withLibs = stockLibrary piker S.carol 2 (stockLibrary piker S.bob 2 (stockLibrary piker S.alice 2 withMana))
        (gs0, spellId) = S.handOne visionSkeins withLibs
        -- handOne hands alice the turn along with the card, so bob takes the
        -- turn back. Cast.castSpell gates neither timing nor priority, but
        -- the fixture is a legal board regardless: Vision Skeins is an
        -- INSTANT, which alice may cast on bob's turn.
        gs =
          gs0
            { GameState.turn =
                (GameState.turn gs0)
                  { TurnRegisters.activePlayer = S.bob
                  }
            }
        cast = snd (Engine.runGamePure S.identityAnswer gs (S.cast S.alice spellId))
        after = snd (Engine.runGamePure S.identityAnswer cast Stack.resolveTop)
    Spec.assertEqWith
      s
      "bob (active) draws both of his, then carol, then the caster"
      (drawersOf after)
      [S.bob, S.bob, S.carol, S.carol, S.alice, S.alice]
    Spec.assertEqWith s "and everyone holds two" (fmap (\pid -> S.handSize pid after) [S.alice, S.bob, S.carol]) [2, 2, 2]
  -- CR 401.4: "if an effect puts two or more cards in a specific position in a
  -- library at the same time, the owner of those cards may arrange them in any
  -- order" -- Library of Leng's own ruling says the same. Mind Rot's two
  -- discards are one event (CR 608.2f), each redirected onto the top of bob's
  -- library, so bob is asked their order. The pair differs in bob's answer
  -- alone: kept, the Forest moved last is on top; reversed, the Island is, and
  -- it is what bob draws next.
  Spec.it s "CR 401.4 bob orders the two Mind Rot discards Library of Leng puts on top of his library" $ do
    reversed <- lengMindRotBoard s registry True
    kept <- lengMindRotBoard s registry False
    let name = Just . CardName.MkCardName . Text.pack
    Spec.assertEqWith s "reversed: the Island is on top, over the Forest" (namesIn Zone.Library S.bob reversed) [name "Island", name "Forest", name "Goblin Piker"]
    Spec.assertEqWith s "kept: the Forest is on top, over the Island" (namesIn Zone.Library S.bob kept) [name "Forest", name "Island", name "Goblin Piker"]
    Spec.assertEqWith s "and his graveyard is empty" (namesIn Zone.Graveyard S.bob reversed) []
  -- The same rule through the destroy funnel: Wheel of Sun and Moon sends Day of
  -- Judgment's two victims to the bottom of bob's library together, and bob
  -- orders them from the bottom up.
  Spec.it s "CR 401.4 bob orders the two creatures Wheel of Sun and Moon puts under his library" $ do
    reversed <- wheelJudgmentBoard s registry True
    kept <- wheelJudgmentBoard s registry False
    let name = Just . CardName.MkCardName . Text.pack
    Spec.assertEqWith s "reversed: the Goblin Piker is on the bottom" (namesIn Zone.Library S.bob reversed) [name "Typhoid Rats", name "Ogre Sentry", name "Goblin Piker"]
    Spec.assertEqWith s "kept: the Ogre Sentry is on the bottom" (namesIn Zone.Library S.bob kept) [name "Typhoid Rats", name "Goblin Piker", name "Ogre Sentry"]
  -- And through the mill funnel, which moves its cards one at a time outside
  -- any event bracket: Tome Scour's five cards reach the bottom together all
  -- the same (CR 701.17a, one instruction), so bob orders them.
  Spec.it s "CR 401.4 bob orders the five cards Wheel of Sun and Moon puts under his library from Tome Scour" $ do
    reversed <- wheelScourBoard s registry True
    kept <- wheelScourBoard s registry False
    let names = fmap (Just . CardName.MkCardName . Text.pack) :: [String] -> [Maybe CardName.CardName]
    Spec.assertEqWith s "reversed: the Plains, milled first, is on the bottom" (namesIn Zone.Library S.bob reversed) (names ["Goblin Piker", "Forest", "Mountain", "Swamp", "Island", "Plains"])
    Spec.assertEqWith s "kept: the Forest, milled last, is on the bottom" (namesIn Zone.Library S.bob kept) (names ["Goblin Piker", "Plains", "Island", "Swamp", "Mountain", "Forest"])
  -- And through a surveil's graveyard half (CR 701.25a), the same one-by-one
  -- road.
  Spec.it s "CR 401.4 alice orders the two cards she surveils under her library with Wheel of Sun and Moon" $ do
    reversed <- wheelCurateBoard s registry True
    kept <- wheelCurateBoard s registry False
    let names = fmap (Just . CardName.MkCardName . Text.pack) :: [String] -> [Maybe CardName.CardName]
    Spec.assertEqWith s "reversed: the Plains, put first, is under the Island" (namesIn Zone.Library S.alice reversed) (names ["Swamp", "Island", "Plains", "Curate"])
    Spec.assertEqWith s "kept: the Island, put last, is under the Plains" (namesIn Zone.Library S.alice kept) (names ["Swamp", "Plains", "Island", "Curate"])
    Spec.assertEqWith s "and she drew the Goblin Piker" (namesIn Zone.Hand S.alice reversed) (names ["Goblin Piker"])
  -- CR 404.3: "if an effect or rule puts two or more cards into the same
  -- graveyard at the same time, the owner of those cards may arrange them in
  -- any order", and CR 404.1 makes the top observable: Volrath's Shapeshifter
  -- has the full text of the top card of bob's graveyard. Tome Scour mills
  -- five at once (CR 701.17a), so bob, whose graveyard order Matters, is asked
  -- -- he and not alice, who cast it.
  Spec.it s "CR 404.3 bob puts the milled Ogre Sentry on top of his graveyard, and Volrath's Shapeshifter becomes it" $ do
    (reversed, shifterId) <- shapeshifterScourBoard s registry (Just GraveyardOrder.Matters) reversedBatch
    let names = fmap (Just . CardName.MkCardName . Text.pack) :: [String] -> [Maybe CardName.CardName]
    Spec.assertEqWith s "the Shapeshifter is a 3/3 Ogre Sentry" (Projection.namesOf shifterId reversed, S.powerToughnessOf shifterId reversed) (Set.singleton (CardName.MkCardName (Text.pack "Ogre Sentry")), Just (3, 3))
    Spec.assertEqWith s "the Ogre Sentry is on top" (namesIn Zone.Graveyard S.bob reversed) (names ["Mountain", "Swamp", "Island", "Plains", "Ogre Sentry"])
  -- The same board with bob's standing setting left at a new game's default:
  -- the order does not matter to him, so he is not asked and the cards keep the order they
  -- moved in, his reversing answer never given.
  Spec.it s "CR 404.3 bob, to whom graveyard order does not matter, is not asked" $ do
    (unasked, shifterId) <- shapeshifterScourBoard s registry Nothing reversedBatch
    let names = fmap (Just . CardName.MkCardName . Text.pack) :: [String] -> [Maybe CardName.CardName]
    Spec.assertEqWith s "the Mountain, milled last, is on top, and the Shapeshifter is its printed 0/1" (Projection.namesOf shifterId unasked, S.powerToughnessOf shifterId unasked) (Set.singleton (CardName.MkCardName (Text.pack "Volrath's Shapeshifter")), Just (0, 1))
    Spec.assertEqWith s "in the order they moved" (namesIn Zone.Graveyard S.bob unasked) (names ["Ogre Sentry", "Plains", "Island", "Swamp", "Mountain"])
  -- Asked, bob may answer that this batch's order does not matter to him; it
  -- then keeps the order it moved in.
  Spec.it s "CR 404.3 answering any order keeps the order the cards moved in" $ do
    (anyOrder, shifterId) <- shapeshifterScourBoard s registry (Just GraveyardOrder.Matters) (const GraveyardArrangement.AnyOrder)
    let names = fmap (Just . CardName.MkCardName . Text.pack) :: [String] -> [Maybe CardName.CardName]
    Spec.assertEqWith s "the Mountain is on top" (namesIn Zone.Graveyard S.bob anyOrder) (names ["Ogre Sentry", "Plains", "Island", "Swamp", "Mountain"])
    Spec.assertEqWith s "and the Shapeshifter is its printed 0/1" (S.powerToughnessOf shifterId anyOrder) (Just (0, 1))
  -- The same rule through the destroy funnel: Day of Judgment's two victims
  -- reach bob's graveyard at once, and he orders them.
  Spec.it s "CR 404.3 bob orders the two creatures Day of Judgment puts into his graveyard" $ do
    reversed <- judgmentBoard s registry reversedBatch
    kept <- judgmentBoard s registry (GraveyardArrangement.InOrder . zipWith const [0 ..])
    Spec.assertEqWith s "reversed is kept, the other way up" (namesIn Zone.Graveyard S.bob reversed) (reverse (namesIn Zone.Graveyard S.bob kept))
    Spec.assertEqWith s "two cards" (Foldable.length (namesIn Zone.Graveyard S.bob kept)) 2
  -- A surveil's answer already orders the cards it puts into the graveyard
  -- (Prompt.ChooseSurveil), so alice is not asked again: her reversing
  -- answerer leaves the Plains, put first, under the Island, and Curate on top
  -- (CR 608.2n).
  Spec.it s "CR 404.3 a surveil's graveyard cards are not arranged a second time" $ do
    after <- curateBoard s registry
    let names = fmap (Just . CardName.MkCardName . Text.pack) :: [String] -> [Maybe CardName.CardName]
    Spec.assertEqWith s "the Plains, then the Island, then Curate" (namesIn Zone.Graveyard S.alice after) (names ["Plains", "Island", "Curate"])
  -- Pulmonic Sliver's GRANTED "may" row (CR 614.1a), on a stolen Sliver: alice
  -- controls Pulmonic, carol owns Lymph Sliver, bob controls it. CR 109.5 makes
  -- bob, the controller of the Sliver the ability is on, the one asked; CR 400.3
  -- sends the card to carol's library. The pair differs in the answerer's flip
  -- alone: bob's answer is as given and every other seat answers the opposite,
  -- so asking alice or carol lands the card in the wrong zone in both cases.
  Spec.it s "CR 109.5 / 400.3 Pulmonic Sliver's granted redirect asks the Sliver's controller and tops its owner's library" $ do
    (after, lymph, piker) <- pulmonicBoard s registry OptionalDecision.Exercises
    Spec.assertEqWith s "lymph sliver is on top of carol's library" (namesIn Zone.Library S.carol after) [Just (S.printingName lymph), Just (S.printingName piker)]
    Spec.assertEqWith s "and bob's library is untouched" (namesIn Zone.Library S.bob after) [Just (S.printingName piker)]
  Spec.it s "CR 614.1a Pulmonic Sliver's granted redirect declined leaves the Sliver in its owner's graveyard" $ do
    (after, lymph, piker) <- pulmonicBoard s registry OptionalDecision.Declines
    Spec.assertEqWith s "lymph sliver is in carol's graveyard" (namesIn Zone.Graveyard S.carol after) [Just (S.printingName lymph)]
    Spec.assertEqWith s "and carol's library is untouched" (namesIn Zone.Library S.carol after) [Just (S.printingName piker)]

drawCardSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
drawCardSpec s registry = Spec.describe s "DrawCard" $ do
  Spec.it s "CR 121.2 drawCard moves the top library card to hand" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let base = Setup.emptyGame S.bothPlayers
        (_, withCard) = S.addLibraryCard piker S.alice base
        after = S.runPure S.identityAnswer withCard (Event.drawCard Settle.none S.alice)
    Spec.assertEqWith s "one card in hand" (S.handSize S.alice after) 1
    Spec.assertEqWith s "library empty" (Game.zoneMembers Zone.Library S.alice after) []

-- The life events the whole step logged, by player and amount. CR 701.12c makes
-- the exchange a GAIN and a LOSS rather than two assignments, so this is what a
-- "whenever you gain life" trigger would have to read.
lifeGains :: GameState.GameState -> [(PlayerId.PlayerId, Natural.Natural)]
lifeGains gs = Maybe.mapMaybe (\ev -> case ev of GameEvent.LifeGained (LifeChange.MkLifeChange pid n _ _ _) -> Just (pid, n); _ -> Nothing) (S.eventsOf gs)

lifeLosses :: GameState.GameState -> [(PlayerId.PlayerId, Natural.Natural)]
lifeLosses gs = Maybe.mapMaybe (\ev -> case ev of GameEvent.LifeLost (LifeChange.MkLifeChange pid n _ _ _) -> Just (pid, n); _ -> Nothing) (S.eventsOf gs)

-- CR 119.5: "If an effect sets a player's life total to a specific number, the
-- player gains or loses the necessary amount of life to end up with the new
-- total." So a set is NOT a third kind of life event: it is a gain or a loss,
-- whichever the arithmetic makes it, and everything that watches gaining or
-- losing life sees it. The whole group exists to hold that reading in place.
--
-- Magister Sphinx, {4}{W}{U}{B} Artifact Creature -- Sphinx 5/5 with flying,
-- "When this creature enters, target player's life total becomes 10." The
-- literal, so the SAME card is a gain at one seat and a loss at another -- and
-- the first two cases below are one board differing in nothing but which seat
-- the trigger names. Arbiter of Knollridge's fold and Biorhythm's per-seat
-- count are data/scenarios/zone-change/cr-119-5-*.json.
--
-- Three seats at 4, 27 and 13 -- distinct, and one above 10 and two below, so the
-- Sphinx cases tell a gain from a loss. Only the CR 119.9 case changes a
-- starting total, moving carol to 10 so that the seat the trigger names is
-- already there.
--
-- The watchers are what make the claim about EVENTS rather than about totals.
-- Ajani's Pridemate ("whenever you gain life, put a +1/+1 counter on this
-- creature") is on the board for the gain side and Mindcrank ("whenever an
-- opponent loses life, that player mills that many cards") for the loss side, so
-- every case asserts which of the two fired -- and a set that wrote Player.life
-- directly would leave both silent while every life total still came out right.
setLifeTotalSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
setLifeTotalSpec s registry =
  let -- Cast, then settle-and-resolve until the stack runs dry: the spell, then
      -- CR 603.6a's entry trigger, then whatever the life change itself
      -- triggered. Deliberately NOT Engine.priorityLoop, which advances the turn
      -- and clears TurnRegisters.events out from under lifeGains and lifeLosses. Six
      -- passes is more than the deepest case needs, and settling or resolving an
      -- empty stack is a no-op.
      castAndTrigger :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
      castAndTrigger answer spellId gs =
        let step board = S.runPure answer (S.runPure answer board Engine.settleForPriority) Stack.resolveTop
         in Foldable.foldl' (\board _ -> step board) (S.runPure answer gs (S.cast S.alice spellId)) [1 .. 6 :: Int]
      -- Pinned, not searched: the trigger's target slot takes `who` and nothing
      -- else, so a mutation cannot be repaired by an answerer that goes looking
      -- for a legal option. Three players and a count of one, so there is a real
      -- choice to pin.
      aimedAt :: PlayerId.PlayerId -> Prompt.Prompt r -> r
      aimedAt who p = case p of
        Prompt.ChooseTargets _ _ _ sets -> S.preferring (== Recipient.ToPlayer who) sets
        _ -> S.identityAnswer p
      countersOn oid gs = fmap (Map.findWithDefault 0 CounterKind.PlusOnePlusOne . Object.counters) (Game.lookupObject oid gs)
      graveyardSize pid gs = Seq.length (Map.findWithDefault Seq.empty pid (GameState.graveyard gs))
      -- The three seats, alice holding the mana and both watchers, and every
      -- library stocked so Mindcrank has something to mill and CR 104.3c never
      -- fires. `lands` is the mana base the spell needs; everything else is
      -- shared by all four cases.
      setBoard lands pridemate mindcrank filler spell aliceLife bobLife carolLife =
        let withLands = Foldable.foldl' (\board (printing, n) -> S.landsFor printing S.alice n board) S.threePlayerGame lands
            (aliceMate, withAliceMate) = S.addPermanent pridemate S.alice withLands
            (bobMate, withBobMate) = S.addPermanent pridemate S.bob withAliceMate
            (_, withCrank) = S.addPermanent mindcrank S.alice withBobMate
            stocked = Foldable.foldl' (\board pid -> stockLibrary filler pid 30 board) withCrank [S.alice, S.bob, S.carol]
            at pid n = Map.adjust (\pl -> pl {Player.life = n}) pid
            lifed = stocked {GameState.players = at S.alice aliceLife (at S.bob bobLife (at S.carol carolLife (GameState.players stocked)))}
            (gs, spellId) = S.handOne spell lifed
         in (aliceMate, bobMate, spellId, gs)
      sphinxBoard aliceLife bobLife carolLife = do
        plains <- S.printingOf s registry "Plains"
        island <- S.printingOf s registry "Island"
        swamp <- S.printingOf s registry "Swamp"
        pridemate <- S.printingOf s registry "Ajani's Pridemate"
        mindcrank <- S.printingOf s registry "Mindcrank"
        piker <- S.printingOf s registry "Goblin Piker"
        sphinx <- S.printingOf s registry "Magister Sphinx"
        pure (setBoard [(plains, 5), (island, 1), (swamp, 1)] pridemate mindcrank piker sphinx aliceLife bobLife carolLife)
   in Spec.describe s "SetLifeTotal" $ do
        -- The gain direction. alice is BELOW 10, so reaching it is a gain of 6 --
        -- and her Pridemate sees it, which is the whole CR 119.5 claim.
        Spec.it s "CR 119.5 Magister Sphinx sets a total UPWARD, and that is a life gain" $ do
          (aliceMate, bobMate, spellId, gs) <- sphinxBoard 4 27 13
          let after = castAndTrigger (aimedAt S.alice) spellId gs
          Spec.assertEqWith s "alice reached 10" (S.lifeOf S.alice after) (Just 10)
          Spec.assertEqWith s "bob, untargeted, keeps his 27" (S.lifeOf S.bob after) (Just 27)
          Spec.assertEqWith s "carol, untargeted, keeps her 13" (S.lifeOf S.carol after) (Just 13)
          Spec.assertEqWith s "logged as a gain of exactly 6" (lifeGains after) [(S.alice, 6)]
          Spec.assertEqWith s "and as no loss at all" (lifeLosses after) []
          Spec.assertEqWith s "alice's Pridemate saw the gain" (countersOn aliceMate after) (Just 1)
          Spec.assertEqWith s "bob's did not: it was not his life" (countersOn bobMate after) (Just 0)
          Spec.assertEqWith s "and Mindcrank stayed silent: nobody lost life" (graveyardSize S.bob after) 0
        -- The control twin, differing in ONE thing: the seat the trigger names.
        -- bob is ABOVE 10, so the identical card is a LOSS of 17 -- Mindcrank
        -- fires and the Pridemate does not, which is the pair that tells a set
        -- from a gain.
        Spec.it s "CR 119.5 the control: the same card set DOWNWARD is a life loss" $ do
          (aliceMate, bobMate, spellId, gs) <- sphinxBoard 4 27 13
          let after = castAndTrigger (aimedAt S.bob) spellId gs
          Spec.assertEqWith s "bob came down to 10" (S.lifeOf S.bob after) (Just 10)
          Spec.assertEqWith s "alice, untargeted, keeps her 4" (S.lifeOf S.alice after) (Just 4)
          Spec.assertEqWith s "carol, untargeted, keeps her 13" (S.lifeOf S.carol after) (Just 13)
          Spec.assertEqWith s "logged as a loss of exactly 17" (lifeLosses after) [(S.bob, 17)]
          Spec.assertEqWith s "and as no gain at all" (lifeGains after) []
          Spec.assertEqWith s "Mindcrank milled bob for exactly 17" (graveyardSize S.bob after) 17
          Spec.assertEqWith s "alice's Pridemate stayed silent" (countersOn aliceMate after) (Just 0)
          Spec.assertEqWith s "and so did bob's: losing life is not gaining it" (countersOn bobMate after) (Just 0)

-- Reverse the Sands, {6}{W}{W} Sorcery: "Redistribute any number of players'
-- life totals. (Each of those players gets one life total back.)" CR 119.7 and
-- CR 119.8 name the action; every seat's new total is CR 119.5's gain or loss,
-- which setLifeTotalSpec above holds in place for one recipient. The choice is
-- the resolving controller's (CR 608.2c-d, and the card's own ruling "you
-- choose which player gets which life total when the spell resolves"). The
-- permutations a game can answer are data/scenarios/zone-change/; what stays
-- here is an answer the scenario runner refuses before the engine sees it, and
-- the offer and the elision, driven through Resolve.applyEffect directly.
redistributeLifeTotalsSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
redistributeLifeTotalsSpec s registry =
  let -- setLifeTotalSpec's driver: cast, then settle-and-resolve until the stack
      -- runs dry, so the spell and everything its life changes triggered all
      -- resolve. Deliberately NOT Engine.priorityLoop, which advances the turn
      -- and clears TurnRegisters.events out from under lifeGains and lifeLosses.
      castAndTrigger :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
      castAndTrigger answer spellId gs =
        let step board = S.runPure answer (S.runPure answer board Engine.settleForPriority) Stack.resolveTop
         in Foldable.foldl' (\board _ -> step board) (S.runPure answer gs (S.cast S.alice spellId)) [1 .. 6 :: Int]
      -- PINNED, not searched: the answer is exactly these pairs whatever the
      -- prompt offers, so a mutation to the engine's own handling cannot be
      -- repaired by an answerer that goes hunting for a legal permutation.
      assigning :: [(PlayerId.PlayerId, PlayerId.PlayerId)] -> Prompt.Prompt r -> r
      assigning pairs p = case p of
        Prompt.ChooseRedistribution {} -> Map.fromList pairs
        _ -> S.identityAnswer p
      graveyardSize pid gs = Seq.length (Map.findWithDefault Seq.empty pid (GameState.graveyard gs))
      -- alice holds the mana and casts; every seat has a Pridemate, bob has the
      -- Mindcrank, and every library is stocked deep enough that no mill
      -- reaches CR 104.3c.
      sandsBoard = do
        plains <- S.printingOf s registry "Plains"
        pridemate <- S.printingOf s registry "Ajani's Pridemate"
        mindcrank <- S.printingOf s registry "Mindcrank"
        piker <- S.printingOf s registry "Goblin Piker"
        sands <- S.printingOf s registry "Reverse the Sands"
        let withLands = S.landsFor plains S.alice 8 S.threePlayerGame
            (_, g1) = S.addPermanent pridemate S.alice withLands
            (_, g2) = S.addPermanent pridemate S.bob g1
            (_, g3) = S.addPermanent pridemate S.carol g2
            (_, g4) = S.addPermanent mindcrank S.bob g3
            stocked = Foldable.foldl' (\board pid -> stockLibrary piker pid 40 board) g4 [S.alice, S.bob, S.carol]
            at pid n = Map.adjust (\pl -> pl {Player.life = n}) pid
            lifed = stocked {GameState.players = at S.alice 27 (at S.bob 4 (at S.carol 13 (GameState.players stocked)))}
            (gs, spellId) = S.handOne sands lifed
        pure (spellId, gs)
      -- The board a refused answer is checked against: nothing moved, and
      -- nothing was logged.
      assertUntouched :: (Stack.HasCallStack) => GameState.GameState -> m ()
      assertUntouched after = do
        Spec.assertEqWith s "alice keeps her 27" (S.lifeOf S.alice after) (Just 27)
        Spec.assertEqWith s "bob keeps his 4" (S.lifeOf S.bob after) (Just 4)
        Spec.assertEqWith s "carol keeps her 13" (S.lifeOf S.carol after) (Just 13)
        Spec.assertEqWith s "no gain" (lifeGains after) []
        Spec.assertEqWith s "no loss" (lifeLosses after) []
        -- Load-bearing: the spent sorcery and nothing else is in alice's
        -- graveyard, so the spell really RESOLVED and no Mindcrank mill followed.
        -- Without it the case below would pass just as well on a spell that
        -- fizzled.
        Spec.assertEqWith s "the spell resolved, and milled nobody doing it" (graveyardSize S.alice after) 1
   in Spec.describe s "RedistributeLifeTotals" $ do
        -- #222, an outsider: dave is not in this game. This answer IS a
        -- permutation -- its keys and its values are the same two seats -- so
        -- only the candidate check refuses it. The scenario runner refuses an
        -- answer outside the offer before the engine sees it, so this stays here.
        Spec.it s "#222 an answer naming a player who is not in the game is refused" $ do
          (spellId, gs) <- sandsBoard
          assertUntouched (castAndTrigger (assigning [(S.alice, S.dave), (S.dave, S.alice)]) spellId gs)
        -- CR 102.1: the offer is the players IN the game, not the keys of
        -- GameState.players, which keep a departed seat's row. Driven through
        -- Resolve.applyEffect rather than a cast, the narrowest path that raises
        -- the prompt at all.
        Spec.it s "CR 102.1 every player in the game is offered, beside the total they hold, and a departed seat is not" $ do
          piker <- S.printingOf s registry "Goblin Piker"
          let (src, g0) = S.addPermanent piker S.alice S.threePlayerGame
              at pid n = Map.adjust (\pl -> pl {Player.life = n}) pid
              gs = g0 {GameState.players = at S.alice 27 (at S.bob 4 (at S.carol 13 (GameState.players g0)))}
              recording :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, Integer)] r
              recording p = case p of
                Prompt.ChooseRedistribution _ _ offered -> do
                  State.put offered
                  pure (S.identityAnswer p)
                _ -> pure (S.identityAnswer p)
              offerOf g = List.sort (State.execState (Engine.runGame recording g (Resolve.applyEffect src src S.alice Map.empty Map.empty Effect.RedistributeLifeTotals)) [])
              gone = S.runPure S.identityAnswer gs (Departure.leaveGame Departure.Type.Conceded S.carol)
          Spec.assertEqWith s "all three seats, each beside its own total" (offerOf gs) [(S.alice, 27), (S.bob, 4), (S.carol, 13)]
          Spec.assertEqWith s "carol conceded, so she is no longer a candidate" (offerOf gone) [(S.alice, 27), (S.bob, 4)]
        -- Where the rules leave nothing to ask, do not ask. One candidate admits
        -- only the identity and no candidate not even that, so both are the same
        -- assignment however they are answered; two candidates is a real choice.
        Spec.it s "one remaining player leaves only the identity, so no prompt is raised" $ do
          piker <- S.printingOf s registry "Goblin Piker"
          let (src, gs) = S.addPermanent piker S.alice S.threePlayerGame
              countingAnswer :: Prompt.Prompt r -> State.State Int r
              countingAnswer p = case p of
                Prompt.ChooseRedistribution {} -> do
                  State.modify (+ 1)
                  pure (S.identityAnswer p)
                _ -> pure (S.identityAnswer p)
              asks g = State.execState (Engine.runGame countingAnswer g (Resolve.applyEffect src src S.alice Map.empty Map.empty Effect.RedistributeLifeTotals)) 0
              leaves pid g = S.runPure S.identityAnswer g (Departure.leaveGame Departure.Type.Conceded pid)
              two = leaves S.carol gs
              one = leaves S.bob two
          Spec.assertEqWith s "three seats: a real decision" (asks gs) 1
          Spec.assertEqWith s "two seats: still a real decision, the swap being legal" (asks two) 1
          Spec.assertEqWith s "one seat: only the identity, so nothing to ask" (asks one) 0

-- CR 107.1c / 701.9b: "discard any number of" matching cards -- the discarding
-- player picks the subset, none included, out of the matching cards in their own
-- hand (Parun.Types.Discard's AnyNumber arm), and what moved is bound for the
-- rest of the resolution to count.
--
-- A test-local answerer rather than the Board harness, whose vocabulary has no
-- resolution-time subset choice: each leg pins the subset by position in the
-- offer, so a fallback that happened to agree cannot answer for the engine.
anyNumberDiscardSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
anyNumberDiscardSpec s registry =
  let -- Cast the card and run the priority loop out under one answerer, keeping
      -- every response so "never asked" and "asked, answered nothing" differ.
      runCast :: (forall r. Prompt.Prompt r -> r) -> (GameState.GameState, ObjectId.ObjectId) -> (GameState.GameState, [Response.Response])
      runCast answer (withSpell, spell) =
        let ((_, afterCast), castResponses) = Replay.record answer withSpell (S.cast S.alice spell)
            ((_, after), loopResponses) = Replay.record answer afterCast Engine.priorityLoop
         in (after, castResponses <> loopResponses)
      -- Accepts every printed "may" and discards the offered cards `pick` keeps.
      discarding :: ([ObjectId.ObjectId] -> [ObjectId.ObjectId]) -> (forall q. Prompt.Prompt q -> q) -> Prompt.Prompt r -> r
      discarding pick fallback p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.ToDiscard offered _ _ -> Set.fromList (pick offered)
        _ -> fallback p
      -- The rest of alice's hand, added AFTER S.handOne, which replaces it.
      withHand fill (gs, spell) = (fill gs, spell)
      -- Aims the reflexive trigger at the one creature named, FILTERING the offer.
      atWall :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      atWall wallId p = case p of
        Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, offered) -> Set.filter (\r -> Recipient.objectOf r == Just wallId) offered) sets
        _ -> S.identityAnswer p
      askedForTargets :: [Response.Response] -> Bool
      askedForTargets = Foldable.any (\r -> case r of Response.ChoseTargets _ -> True; _ -> False)
      sortedNames zone pid gs = List.sort (namesIn zone pid gs)
   in Spec.describe s "CR 107.1c discard any number of cards" $ do
        -- Borborygmos and Fblthp {2}{G}{U}{R}: "whenever Borborygmos and Fblthp
        -- enters or attacks, draw a card, then you may discard any number of land
        -- cards. When you discard one or more cards this way, Borborygmos and
        -- Fblthp deals twice that much damage to target creature."
        --
        -- alice holds three Mountains and a Goblin Piker and draws a Piker, so the
        -- offer is the three lands alone; bob's Wall of Stone is a 0/8, alive
        -- under every amount below, so its marked damage IS the reading. Three
        -- legs over one board, differing only in the subset: all three lands, one,
        -- none. Twice three and twice one separate the count from a literal and
        -- from the Times; none is CR 603.12's "when you discard one or more"
        -- staying unarmed.
        let borborygmosBoard = do
              borborygmos <- S.printingOf s registry "Borborygmos and Fblthp"
              forest <- S.printingOf s registry "Forest"
              island <- S.printingOf s registry "Island"
              mountain <- S.printingOf s registry "Mountain"
              swamp <- S.printingOf s registry "Swamp"
              piker <- S.printingOf s registry "Goblin Piker"
              wall <- S.printingOf s registry "Wall of Stone"
              let lands = Foldable.foldl' (\g land -> snd (S.addPermanent land S.alice g)) (Setup.emptyGame S.bothPlayers) [forest, island, mountain, swamp, swamp]
                  (wallId, withWall) = S.addPermanent wall S.bob lands
                  staged = withHand (handCards piker S.alice 1 . handCards mountain S.alice 3) (S.handOne borborygmos (stockLibrary piker S.alice 3 withWall))
              pure (wallId, staged, S.printingName mountain, S.printingName piker)
        Spec.it s "CR 603.12 Borborygmos and Fblthp deals twice the lands discarded to the target" $ do
          (wallId, staged, mountain, piker) <- borborygmosBoard
          let (after, _) = runCast (discarding id (atWall wallId)) staged
          Spec.assertEqWith s "the wall took twice three" (fmap Object.damage (Game.lookupObject wallId after)) (Just 6)
          Spec.assertEqWith s "every land in hand was discarded" (sortedNames Zone.Graveyard S.alice after) (replicate 3 (Just mountain))
          Spec.assertEqWith s "and the pikers were never offered" (sortedNames Zone.Hand S.alice after) (replicate 2 (Just piker))
        Spec.it s "CR 107.1c Borborygmos and Fblthp discards only the chosen subset" $ do
          (wallId, staged, mountain, piker) <- borborygmosBoard
          let (after, _) = runCast (discarding (take 1) (atWall wallId)) staged
          Spec.assertEqWith s "the wall took twice one" (fmap Object.damage (Game.lookupObject wallId after)) (Just 2)
          Spec.assertEqWith s "one land discarded" (sortedNames Zone.Graveyard S.alice after) [Just mountain]
          Spec.assertEqWith s "the other two kept" (sortedNames Zone.Hand S.alice after) [Just piker, Just piker, Just mountain, Just mountain]
        Spec.it s "CR 603.12 Borborygmos and Fblthp discarding none arms no reflexive trigger" $ do
          (wallId, staged, _, _) <- borborygmosBoard
          let (after, responses) = runCast (discarding (const []) (atWall wallId)) staged
          Spec.assertEqWith s "the wall took nothing" (fmap Object.damage (Game.lookupObject wallId after)) (Just 0)
          Spec.assertBool s (not (askedForTargets responses)) "and no reflexive trigger asked for a target"
          Spec.assertEqWith s "nothing discarded" (namesIn Zone.Graveyard S.alice after) []
          Spec.assertBool s (Foldable.any (\r -> case r of Response.ChoseAnyNumberToDiscard _ -> True; _ -> False) responses) "though the choice was put to alice"

-- Random discards that need more than the discard itself.
-- Checked against api.scryfall.com, 2026-09-28:
--
-- Rowdy Crew {2}{R}{R} Creature -- Human Pirate 3/3, trample -- "When this
-- creature enters, draw three cards, then discard two cards at random. If two
-- cards that share a card type are discarded this way, put two +1/+1 counters on
-- this creature."
--
-- Rites of Initiation {R} Instant -- "Discard any number of cards at random.
-- Creatures you control get +1/+0 until end of turn for each card discarded this
-- way."
randomDiscardProcessSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
randomDiscardProcessSpec s registry = Spec.describe s "CR 701.9b random discards that share or announce" $ do
  -- Rites of Initiation off one Mountain. alice holds three other cards and
  -- controls a Goblin Piker (2/1); bob controls a Llanowar Elves (1/1), which
  -- "creatures you control" must not reach.
  let rites number = do
        mountain <- S.printingOf s registry "Mountain"
        ritesCard <- S.printingOf s registry "Rites of Initiation"
        piker <- S.printingOf s registry "Goblin Piker"
        elves <- S.printingOf s registry "Llanowar Elves"
        held <- traverse (S.printingOf s registry) ["Hill Giant", "Lightning Bolt", "Mountain"]
        let lands = S.landsFor mountain S.alice 1 S.threePlayerGame
            (pikerId, withPiker) = S.addPermanent piker S.alice lands
            (elvesId, withElves) = S.addPermanent elves S.bob withPiker
            (withRites, ritesId) = S.handOne ritesCard withElves
            stocked = Foldable.foldl' (\gs p -> snd (S.addHandCard p S.alice gs)) withRites held
            named_ :: Natural.Natural
            named_ = number
            answer :: Prompt.Prompt r -> r
            answer p = case p of
              Prompt.ChooseNumber {} -> named_
              _ -> S.identityAnswer p
            cast = S.runPure answer stocked (S.cast S.alice ritesId)
            ((_, after), transcript) = Replay.record answer cast Stack.resolveTop
            numbers = filter (\r -> case r of Response.ChoseNumber _ -> True; _ -> False) transcript
        pure (fmap fst (S.powerToughnessOf pikerId after), fmap fst (S.powerToughnessOf elvesId after), S.handSize S.alice after, numbers)
  Spec.it s "CR 107.1c Rites of Initiation discards the two cards alice names and pumps her creature by two" $ do
    (pikerPower, elvesPower, handLeft, numbers) <- rites 2
    Spec.assertEqWith s "the Piker gets +2/+0" pikerPower (Just 4)
    Spec.assertEqWith s "one card left in alice's hand" handLeft 1
    Spec.assertEqWith s "bob's Elves are untouched" elvesPower (Just 1)
    Spec.assertEqWith s "CR 608.2d alice named the number" numbers [Response.ChoseNumber 2]
  -- Five named, three held: CR 609.3 discards the three, and the bonus counts
  -- the cards discarded rather than the number named.
  Spec.it s "CR 609.3 Rites of Initiation counts the cards discarded, not the number named" $ do
    (pikerPower, _, handLeft, _) <- rites 5
    Spec.assertEqWith s "the Piker gets +3/+0" pikerPower (Just 5)
    Spec.assertEqWith s "alice's hand is empty" handLeft 0

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Resolve" $ do
  zoneChangeSpec s registry
  randomDiscardProcessSpec s registry
  anyNumberDiscardSpec s registry
  drawCardSpec s registry
  setLifeTotalSpec s registry
  redistributeLifeTotalsSpec s registry
