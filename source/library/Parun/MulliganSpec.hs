{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Mulligan: the CR 103.5 opening-hand / mulligan process.
module Parun.MulliganSpec where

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
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mulligan as Mulligan
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HandActionIndex as HandActionIndex
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.MulliganOffer as MulliganOffer
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Zone as Zone

-- Move every object a player owns onto their library (mirror of
-- SetupSpec.poolToLibrary), to craft a known-size, identity-shuffled library.
poolToLibrary :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
poolToLibrary pid gs =
  let mine = Map.keys (Map.filter (\o -> Object.owner o == pid) (GameState.objects gs))
      onLibrary o = o {Object.zone = Zone.Library}
   in gs
        { GameState.objects = Foldable.foldl' (flip (Map.adjust onLibrary)) (GameState.objects gs) mine,
          GameState.battlefield = Set.difference (GameState.battlefield gs) (Set.fromList mine),
          GameState.library = Map.insert pid (Seq.fromList mine) (GameState.library gs)
        }

-- n Mountains in each player's library, nothing elsewhere.
libraryGame :: Printing.Printing -> Int -> GameState.GameState
libraryGame = libraryGameWith GameSettings.plain

-- libraryGame, started with these options. CR 903.12a's Brawl option and the
-- same board without it differ in exactly one thing: the seat count is fixed.
libraryGameWith :: GameSettings.GameSettings -> Printing.Printing -> Int -> GameState.GameState
libraryGameWith settings mountain n =
  let g0 = Setup.gameWith settings S.bothPlayers
      addMany pid g = Foldable.foldl' (\h _ -> snd (S.addPermanent mountain pid h)) g (replicate n ())
   in poolToLibrary S.bob (poolToLibrary S.alice (addMany S.bob (addMany S.alice g0)))

libSize :: PlayerId.PlayerId -> GameState.GameState -> Int
libSize pid gs = Foldable.length (Game.zoneMembers Zone.Library pid gs)

libBottom :: Int -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
libBottom k pid gs = reverse (take k (reverse (Game.zoneMembers Zone.Library pid gs)))

-- Keep always: reproduces the pre-mulligan draw.
keepAnswer :: Prompt.Prompt r -> r
keepAnswer p = case p of
  Prompt.DeclareMulligan {} -> MulliganDecision.Keep
  _ -> S.identityAnswer p

-- Mulligan while fewer than `k` taken, then keep. Bottom the first `count`.
mulliganUpTo :: Natural.Natural -> Prompt.Prompt r -> r
mulliganUpTo k p = case p of
  Prompt.DeclareMulligan _ _ offer ->
    if MulliganOffer.taken offer < k then MulliganDecision.Mulligan else MulliganDecision.Keep
  _ -> S.identityAnswer p

run :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
run answer gs = snd (Engine.runGamePure answer gs (Mulligan.openingHands S.performer [S.alice, S.bob]))

-- CR 800.1: the three-seat twin of libraryGame -- n Mountains in each of the
-- three players' libraries, nothing elsewhere. The SEAT COUNT is what CR 103.5c
-- reads (through Mulligan.freeMulligans), so this must be built from
-- S.threePlayers: a two-seat game with a third player's cards in it is not a
-- multiplayer game.
libraryGame3 :: Printing.Printing -> Int -> GameState.GameState
libraryGame3 mountain n =
  let g0 = Setup.emptyGame S.threePlayers
      addMany pid g = Foldable.foldl' (\h _ -> snd (S.addPermanent mountain pid h)) g (replicate n ())
   in poolToLibrary S.carol (poolToLibrary S.bob (poolToLibrary S.alice (addMany S.carol (addMany S.bob (addMany S.alice g0)))))

-- run, for three seats. CR 103.5: the declaration order is the turn order, so
-- the list is [alice, bob, carol] and not a set.
run3 :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
run3 answer gs = snd (Engine.runGamePure answer gs (Mulligan.openingHands S.performer [S.alice, S.bob, S.carol]))

-- Always mulligan, recording every player asked. How many times a player is
-- ASKED is how parun expresses CR 103.5's limit ("A player can take mulligans
-- until their opening hand would be zero cards, after which they may not take
-- further mulligans"): a hand of zero is a forced keep and is never asked. So
-- counting asks is how CR 103.5c's second clause -- the free mulligan does not
-- count toward the number of mulligans a player may take -- becomes observable.
recordAlwaysMulligan :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
recordAlwaysMulligan p = case p of
  Prompt.DeclareMulligan _ pid _ -> do
    State.modify' (pid :)
    pure MulliganDecision.Mulligan
  _ -> pure (S.identityAnswer p)

-- Alice's library in an explicit, non-uniform order of 20 pairwise-DISTINCT
-- printings, so an individual library card can be told apart by its printed
-- Card identity even after a CR 400.7 zone-change reincarnation:
-- Event.changeZone (Parun.Engine.Event.Core) mints every moved card a FRESH ObjectId --
-- mkObj there only resets zone/tapped/damage/sickness/bindings/counters/
-- timestamp -- so a card's pre-move id is never equal to its post-move id,
-- which is why an order test can't compare ObjectIds across the move. Source
-- (hence the printed Card, read back via Game.cardOf) is the one field mkObj
-- carries forward unchanged, so it survives the reincarnation and is what
-- this test tracks instead. Bob's library is uniform Mountains; only alice
-- mulligans in the accompanying test, so bob's composition never enters the
-- assertion.
distinctPrintings :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m [Printing.Printing]
distinctPrintings s registry =
  traverse
    (S.printingOf s registry)
    [ "Mountain",
      "Swamp",
      "Forest",
      "Goblin Piker",
      "Bird Maiden",
      "Nimble Birdsticker",
      "Ogre Sentry",
      "Windseeker Centaur",
      "Goblin Chariot",
      "Sabretooth Tiger",
      "Ridgetop Raptor",
      "Typhoid Rats",
      "War Mammoth",
      "Lightning Bolt",
      "Giant Growth",
      "Humility",
      "Serpent's Gift",
      "Blood Moon",
      "Urborg, Tomb of Yawgmoth",
      "Opalescence"
    ]

orderedLibraryGame :: Printing.Printing -> [Printing.Printing] -> GameState.GameState
orderedLibraryGame mountain printings =
  let g0 = Setup.emptyGame S.bothPlayers
      addOrdered pid g = Foldable.foldl' (\h p -> snd (S.addPermanent p pid h)) g printings
      addUniform pid g = Foldable.foldl' (\h _ -> snd (S.addPermanent mountain pid h)) g printings
   in poolToLibrary S.bob (poolToLibrary S.alice (addUniform S.bob (addOrdered S.alice g0)))

-- Alice mulligans exactly twice then keeps; bob keeps at once. On each Bottom
-- prompt, bottoms the FIRST `count` cards of the (post-redraw) hand in
-- REVERSED order -- a deliberately NON-identity order -- so the test can
-- prove the library bottom honors that exact chosen order, not just the
-- chosen set.
bottomReversedAnswer :: Prompt.Prompt r -> r
bottomReversedAnswer p = case p of
  Prompt.DeclareMulligan _ pid offer -> if pid == S.alice && MulliganOffer.taken offer < 2 then MulliganDecision.Mulligan else MulliganDecision.Keep
  Prompt.Bottom _ _ hand count -> reverse (List.genericTake count hand)
  _ -> S.identityAnswer p

-- alice's library: a Serum Powder on top, then `n` Mountains; bob's is uniform
-- Mountains. poolToLibrary orders a library by ascending ObjectId, which is
-- insertion order, so the Powder added first is the top card and is drawn into
-- her opening hand -- CR 103.5b's window reads the HAND, so it has to be drawn
-- and not merely owned.
powderGame :: Printing.Printing -> Printing.Printing -> Int -> GameState.GameState
powderGame powder mountain n =
  let g0 = Setup.emptyGame S.bothPlayers
      addMany p pid k g = Foldable.foldl' (\h _ -> snd (S.addPermanent p pid h)) g (replicate k ())
      withAlice = addMany mountain S.alice n (addMany powder S.alice 1 g0)
   in poolToLibrary S.bob (poolToLibrary S.alice (addMany mountain S.bob n withAlice))

-- Records every CR 103.5b offer's candidate list, declines it, and keeps.
recordWindow :: Prompt.Prompt r -> State.State [[(ObjectId.ObjectId, HandActionIndex.HandActionIndex)]] r
recordWindow p = case p of
  Prompt.MulliganAction _ _ candidates -> do
    State.modify' (candidates :)
    pure Nothing
  Prompt.DeclareMulligan {} -> pure MulliganDecision.Keep
  _ -> pure (S.identityAnswer p)

-- Takes the first offered CR 103.5b action whenever one is offered, and always
-- keeps. With a single Powder in the deck the window loop ends by itself: the
-- action exiles the Powder along with the rest of the hand, so the redrawn hand
-- offers nothing.
usePowder :: Prompt.Prompt r -> r
usePowder p = case p of
  Prompt.MulliganAction _ _ candidates -> Maybe.listToMaybe candidates
  Prompt.DeclareMulligan {} -> MulliganDecision.Keep
  _ -> S.identityAnswer p

-- Takes the offered CR 103.5b action whose index is `i`, and always keeps.
-- Answering by INDEX is the whole point: the fixture card grants two actions, so
-- the ObjectId alone would not say which of them was taken.
useActionAt :: Natural.Natural -> Prompt.Prompt r -> r
useActionAt i p = case p of
  Prompt.MulliganAction _ _ candidates ->
    Foldable.find (\(_, index) -> index == HandActionIndex.MkHandActionIndex i) candidates
  Prompt.DeclareMulligan {} -> MulliganDecision.Keep
  _ -> S.identityAnswer p

-- alice's library: a Synthetic Twofold Powder on top, then `n` Mountains; bob's
-- is uniform. The Powder is drawn into her opening hand, which is where CR
-- 103.5b reads from.
twofoldGame :: Printing.Printing -> Printing.Printing -> Int -> GameState.GameState
twofoldGame twofold mountain n =
  let g0 = Setup.emptyGame S.bothPlayers
      addMany p pid k g = Foldable.foldl' (\h _ -> snd (S.addPermanent p pid h)) g (replicate k ())
      withAlice = addMany mountain S.alice n (addMany twofold S.alice 1 g0)
   in poolToLibrary S.bob (poolToLibrary S.alice (addMany mountain S.bob n withAlice))

-- alice's library: a Chancellor of the Forge on top, then `n` Mountains; bob's
-- is uniform. The Chancellor is drawn into her opening hand, which is where CR
-- 103.6 reads from -- and like the Egret's, its action leaves it there.
chancellorGame :: Printing.Printing -> Printing.Printing -> Int -> GameState.GameState
chancellorGame chancellor mountain n =
  let g0 = Setup.emptyGame S.bothPlayers
      addMany p pid k g = Foldable.foldl' (\h _ -> snd (S.addPermanent p pid h)) g (replicate k ())
      withAlice = addMany mountain S.alice n (addMany chancellor S.alice 1 g0)
   in poolToLibrary S.bob (poolToLibrary S.alice (addMany mountain S.bob n withAlice))

-- alice's library: a Synthetic Twofold Leyline on top, then `n` Mountains; bob's
-- is uniform. The card grants one action of each CR 103.6 kind, battlefield
-- (index 0) then reveal (index 1).
twofoldLeylineGame :: Printing.Printing -> Printing.Printing -> Int -> GameState.GameState
twofoldLeylineGame leyline mountain n =
  let g0 = Setup.emptyGame S.bothPlayers
      addMany p pid k g = Foldable.foldl' (\h _ -> snd (S.addPermanent p pid h)) g (replicate k ())
      withAlice = addMany mountain S.alice n (addMany leyline S.alice 1 g0)
   in poolToLibrary S.bob (poolToLibrary S.alice (addMany mountain S.bob n withAlice))

-- Takes the CR 103.6 action at the next index of `picks` on each offer, declines
-- once the list runs out or the index is not offered, and keeps; every offer's
-- candidate list is recorded. By INDEX for useActionAt's reason.
takeOpeningAt :: [Natural.Natural] -> Prompt.Prompt r -> State.State [[(ObjectId.ObjectId, HandActionIndex.HandActionIndex)]] r
takeOpeningAt picks p = case p of
  Prompt.OpeningHandAction _ _ candidates -> do
    seen <- State.get
    State.put (candidates : seen)
    pure $ case drop (Foldable.length seen) picks of
      i : _ -> Foldable.find (\(_, index) -> index == HandActionIndex.MkHandActionIndex i) candidates
      [] -> Nothing
  Prompt.DeclareMulligan {} -> pure MulliganDecision.Keep
  _ -> pure (S.identityAnswer p)

-- Takes the first offered CR 103.6 action for the first `k` offers, declines the
-- next, and keeps; every offer's candidate list is recorded.
--
-- takeThenDecline's shape on the other channel, and bounded by the ANSWERER for
-- that helper's reason. `k` greater than one is how the CR 103.6b cap becomes
-- observable: an interpreter that WOULD take the action twice can only do so if
-- the window offers it twice.
takeOpeningThenDecline :: Int -> Prompt.Prompt r -> State.State [[(ObjectId.ObjectId, HandActionIndex.HandActionIndex)]] r
takeOpeningThenDecline k p = case p of
  Prompt.OpeningHandAction _ _ candidates -> do
    seen <- State.get
    State.put (candidates : seen)
    pure (if Foldable.length seen < k then Maybe.listToMaybe candidates else Nothing)
  Prompt.DeclareMulligan {} -> pure MulliganDecision.Keep
  _ -> pure (S.identityAnswer p)

-- The names of the cards alice REVEALED (CR 701.20a), in event order. CR
-- 701.20e's look logs a Looked, never a Revealed, so this counts the reveals
-- alone.
revealedNames :: GameState.GameState -> [String]
revealedNames gs =
  let revealedName event = case event of
        GameEvent.Revealed (Revealed.MkRevealed pid _ _ pc)
          | pid == S.alice ->
              fmap (Text.unpack . CardName.unwrap) (Maybe.listToMaybe (Set.toList (PC.names pc)))
        _ -> Nothing
   in Maybe.mapMaybe revealedName (S.eventsOf gs)

-- Records alice's offer at each of her declarations, chronologically reversed,
-- and mulligans her twice before keeping; everyone else keeps at once. What the
-- offer SAYS is the point: `taken` and the cards the next mulligan would bottom
-- are different numbers once CR 103.5c's free mulligan exists.
recordOffers :: Prompt.Prompt r -> State.State [(Natural.Natural, Natural.Natural)] r
recordOffers p = case p of
  Prompt.DeclareMulligan _ pid offer ->
    if pid == S.alice
      then do
        State.modify' ((MulliganOffer.taken offer, MulliganOffer.bottomCount offer) :)
        pure (if MulliganOffer.taken offer < 2 then MulliganDecision.Mulligan else MulliganDecision.Keep)
      else pure MulliganDecision.Keep
  _ -> pure (S.identityAnswer p)

-- alice's library with a Leyline of the Void on top and `n` Mountains under it;
-- bob's is uniform Mountains. The Leyline is drawn into her opening hand, which
-- is where CR 103.6 reads from.
leylineGame :: Printing.Printing -> Printing.Printing -> Int -> GameState.GameState
leylineGame leyline mountain n =
  let g0 = Setup.emptyGame S.bothPlayers
      addMany p pid k g = Foldable.foldl' (\h _ -> snd (S.addPermanent p pid h)) g (replicate k ())
      withAlice = addMany mountain S.alice n (addMany leyline S.alice 1 g0)
   in poolToLibrary S.bob (poolToLibrary S.alice (addMany mountain S.bob n withAlice))

-- Takes every offered CR 103.6 action; keeps every hand.
useOpeningAction :: Prompt.Prompt r -> r
useOpeningAction p = case p of
  Prompt.OpeningHandAction _ _ candidates -> Maybe.listToMaybe candidates
  Prompt.DeclareMulligan {} -> MulliganDecision.Keep
  _ -> S.identityAnswer p

-- Records the prompt stream as tags, so a test can prove CR 103.6's window opens
-- only once the whole CR 103.5 process is complete, and in turn order.
recordOpeningOrder :: Prompt.Prompt r -> State.State [(Text.Text, PlayerId.PlayerId)] r
recordOpeningOrder p = case p of
  Prompt.DeclareMulligan _ pid _ -> do
    State.modify' ((Text.pack "declare", pid) :)
    pure MulliganDecision.Keep
  Prompt.OpeningHandAction _ pid _ -> do
    State.modify' ((Text.pack "opening", pid) :)
    pure Nothing
  _ -> pure (S.identityAnswer p)

-- Records each DeclareMulligan's pid, so the test can assert a kept player is
-- not asked again. Alice keeps immediately; bob mulligans twice then keeps.
recordAsks :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
recordAsks p = case p of
  Prompt.DeclareMulligan _ pid offer -> do
    State.modify' (pid :)
    pure (if pid == S.bob && MulliganOffer.taken offer < 2 then MulliganDecision.Mulligan else MulliganDecision.Keep)
  _ -> pure (S.identityAnswer p)

-- Mulligans `n` times as alice, then keeps -- so the bottoming step runs with a
-- known count.
mulliganingTwice :: Prompt.Prompt r -> Maybe r
mulliganingTwice p = case p of
  Prompt.DeclareMulligan _ pid offer ->
    Just (if pid == S.alice && MulliganOffer.taken offer < 2 then MulliganDecision.Mulligan else MulliganDecision.Keep)
  _ -> Nothing

-- Names the first card of the hand it is ACTUALLY offered, twice. Reading the
-- offered hand is what makes this a dedupe test: a fixed list computed elsewhere
-- would name ids that are not in the post-mulligan hand and be rejected by the
-- membership filter instead, never reaching the duplicate check.
bottomDuplicatingFirst :: Prompt.Prompt r -> r
bottomDuplicatingFirst p = case mulliganingTwice p of
  Just r -> r
  Nothing -> case p of
    Prompt.Bottom _ _ hand _ -> case hand of
      h : _ -> [h, h]
      [] -> []
    _ -> S.identityAnswer p

-- Names two ids that were never in any hand.
bottomInventing :: Prompt.Prompt r -> r
bottomInventing p = case mulliganingTwice p of
  Just r -> r
  Nothing -> case p of
    Prompt.Bottom {} -> [ObjectId.MkObjectId 9998, ObjectId.MkObjectId 9999]
    _ -> S.identityAnswer p

-- #222: an answer that is not a permutation of the library must not become the
-- library. CR 701.24a defines a shuffle as randomising the order of the cards
-- that are there -- not as replacing them.
-- Answers Prompt.Shuffle with a fixed list, whatever was offered -- the lying
-- interpreter #222 is about. Top-level so it stays polymorphic in the prompt's
-- result type; a `let` binding would not.
shuffleAnswering :: [ObjectId.ObjectId] -> Prompt.Prompt r -> r
shuffleAnswering answer p = case p of
  Prompt.Shuffle _ -> answer
  _ -> S.identityAnswer p

-- An HONEST interpreter: a genuine permutation of what it was offered.
reversingShuffle :: Prompt.Prompt r -> r
reversingShuffle p = case p of
  Prompt.Shuffle ids -> reverse ids
  _ -> S.identityAnswer p

trustedAnswerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
trustedAnswerSpec s registry =
  Spec.describe s "TrustedAnswers" $ do
    -- CR 103.5: after mulliganing twice, alice bottoms exactly two cards and
    -- keeps five. An interpreter naming the same card twice must not bottom it
    -- twice -- the second move is a no-op on an id that has already left, so the
    -- hand would silently end up one card too big.
    --
    -- TWO mulligans, not one: with n = 1 the duplicate is truncated away by
    -- `take n` before the dedupe is ever consulted, and the test would pass
    -- against the bug it exists to catch.
    Spec.it s "#222 a bottoming answer that repeats a card still bottoms two" $ do
      mountain <- S.printingOf s registry "Mountain"
      let after = run bottomDuplicatingFirst (libraryGame mountain 20)
      Spec.assertEqWith s "alice mulliganed twice, so she keeps five" (Foldable.length (Game.zoneMembers Zone.Hand S.alice after)) 5
    Spec.it s "#222 a bottoming answer naming cards not in hand still bottoms from the hand" $ do
      mountain <- S.printingOf s registry "Mountain"
      let after = run bottomInventing (libraryGame mountain 20)
      Spec.assertEqWith s "alice still ends on five" (Foldable.length (Game.zoneMembers Zone.Hand S.alice after)) 5
      Spec.assertBool s (Foldable.notElem (ObjectId.MkObjectId 9999) (Game.zoneMembers Zone.Library S.alice after)) "and no invented card reached her library"
    Spec.it s "#222 a shuffle answer that duplicates a card is refused" $ do
      forest <- S.printingOf s registry "Forest"
      let (a, g1) = S.addLibraryCard forest S.alice (Setup.emptyGame S.bothPlayers)
          (b, gs) = S.addLibraryCard forest S.alice g1
          -- The interpreter returns one card twice: a library that would gain a
          -- card and lose one.
          after = S.runPure (shuffleAnswering [a, a]) gs (Event.shuffleLibrary S.alice)
      Spec.assertEqWith s "the library still holds both cards, once each" (List.sort (Game.zoneMembers Zone.Library S.alice after)) [a, b]
    Spec.it s "#222 a shuffle answer naming a card that was never there is refused" $ do
      forest <- S.printingOf s registry "Forest"
      let (a, g1) = S.addLibraryCard forest S.alice (Setup.emptyGame S.bothPlayers)
          (b, gs) = S.addLibraryCard forest S.alice g1
          phantom = ObjectId.MkObjectId 9999
          after = S.runPure (shuffleAnswering [a, phantom]) gs (Event.shuffleLibrary S.alice)
      Spec.assertEqWith s "no invented card entered the library" (List.sort (Game.zoneMembers Zone.Library S.alice after)) [a, b]
    -- The control: an honest permutation IS honoured, so the guard cannot pass
    -- by ignoring every answer.
    Spec.it s "#222 an honest permutation is honoured" $ do
      forest <- S.printingOf s registry "Forest"
      let (a, g1) = S.addLibraryCard forest S.alice (Setup.emptyGame S.bothPlayers)
          (b, gs) = S.addLibraryCard forest S.alice g1
          before = Game.zoneMembers Zone.Library S.alice gs
          after = S.runPure reversingShuffle gs (Event.shuffleLibrary S.alice)
      Spec.assertEqWith s "the fixture really has two cards" (List.sort before) [a, b]
      Spec.assertEqWith s "the order is the reversal the interpreter asked for" (Game.zoneMembers Zone.Library S.alice after) (reverse before)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Parun.Engine.Mulligan" $ do
    Spec.it s "CR 103.6b a card revealed from the opening hand stays revealed until the first turn begins" $ do
      -- The reveal is a lasting one: bob sees the Chancellor in alice's hand
      -- until the first turn begins, and not once its first step has begun.
      chancellor <- S.printingOf s registry "Chancellor of the Forge"
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = chancellorGame chancellor mountain 20
          ((_, afterWindow), _offers) = State.runState (Engine.runGame (takeOpeningThenDecline 1) gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) []
          begun = S.runPure S.identityAnswer afterWindow Engine.runStep
          named oid = fmap S.nameOf (Game.cardOf oid afterWindow) == Just (CardName.MkCardName (Text.pack "Chancellor of the Forge"))
      case filter named (Game.zoneMembers Zone.Hand S.alice afterWindow) of
        [card] -> do
          Spec.assertEqWith s "CR 103.6b: the opponent sees it before the first turn" (Visibility.sees (Viewpoint.Seat S.bob) card afterWindow) Visibility.Type.Visible
          Spec.assertEqWith s "CR 103.6b: and not once the first turn's first step has begun" (Visibility.sees (Viewpoint.Seat S.bob) card begun) Visibility.Type.Obscured
        cards -> Spec.assertEqWith s "one Chancellor in alice's hand" (Foldable.length cards) 1
    Spec.it s "CR 103.6: a card revealed first may still begin the game on the battlefield" $ do
      -- The discriminating case for CR 103.6's "any such actions in any order":
      -- CR 103.6b caps the reveal and nothing else, so the battlefield action
      -- survives it. A cap on the whole card would end the window after the
      -- reveal and leave the card in hand.
      leyline <- S.printingOf s registry "Synthetic Twofold Leyline"
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = twofoldLeylineGame leyline mountain 20
          ((_, after), offers) = State.runState (Engine.runGame (takeOpeningAt [1, 0]) gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) []
      Spec.assertEqWith s "CR 103.6a: the revealed card is on the battlefield" (Foldable.length (Game.zoneMembers Zone.Battlefield S.alice after)) 1
      Spec.assertEqWith s "and her hand is one smaller" (S.handSize S.alice after) 6
      Spec.assertEqWith s "CR 701.20a: it was revealed once" (revealedNames after) ["Synthetic Twofold Leyline"]
      Spec.assertEqWith
        s
        "CR 103.6b: both actions, then the battlefield action alone"
        (reverse (fmap (fmap snd) offers))
        [[HandActionIndex.MkHandActionIndex 0, HandActionIndex.MkHandActionIndex 1], [HandActionIndex.MkHandActionIndex 0]]
    Spec.it s "CR 103.6: a card put onto the battlefield first can no longer be revealed" $ do
      -- The other order: CR 103.6a's action takes the card out of the hand, so
      -- the reveal is gone with it and the window asks nothing more.
      leyline <- S.printingOf s registry "Synthetic Twofold Leyline"
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = twofoldLeylineGame leyline mountain 20
          ((_, after), offers) = State.runState (Engine.runGame (takeOpeningAt [0, 1]) gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) []
      Spec.assertEqWith s "CR 103.6a: the card is on the battlefield" (Foldable.length (Game.zoneMembers Zone.Battlefield S.alice after)) 1
      Spec.assertEqWith s "and nothing was revealed" (revealedNames after) []
      Spec.assertEqWith s "after one offer, none" (Foldable.length offers) 1
    Spec.it s "CR 103.5b: one card granting two actions offers both" $ do
      -- Nothing in CR 103 caps how many such actions a card grants, so the two
      -- are two offers with the same granting card and different indices. A
      -- single offer here would mean the second action is unreachable.
      twofold <- S.printingOf s registry "Synthetic Twofold Powder"
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = twofoldGame twofold mountain 20
          ((_, _after), offered) = State.runState (Engine.runGame recordWindow gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) []
      Spec.assertEqWith s "exactly one offer -- alice's, in the one round she declares" (Foldable.length offered) 1
      Spec.assertEqWith s "and it offered two actions" (fmap Foldable.length offered) [2]
      Spec.assertEqWith
        s
        "both from the same card, as its first and second action"
        (fmap (fmap snd) offered)
        [[HandActionIndex.MkHandActionIndex 0, HandActionIndex.MkHandActionIndex 1]]
      Spec.assertEqWith
        s
        "and the two entries name one card, not two"
        (fmap (Set.size . Set.fromList . fmap fst) offered)
        [1]
    Spec.it s "CR 103.5b: taking the FIRST of two actions does the first one's thing" $ do
      twofold <- S.printingOf s registry "Synthetic Twofold Powder"
      mountain <- S.printingOf s registry "Mountain"
      let after = run (useActionAt 0) (twofoldGame twofold mountain 20)
      Spec.assertEqWith s "her opening seven are exiled" (Foldable.length (Game.zoneMembers Zone.Exile S.alice after)) 7
      Spec.assertEqWith s "her hand is a full seven again" (S.handSize S.alice after) 7
      Spec.assertEqWith s "and nothing went to the battlefield" (Foldable.length (Game.zoneMembers Zone.Battlefield S.alice after)) 0
    Spec.it s "CR 103.5b: taking the SECOND of two actions does the second one's thing" $ do
      -- The discriminating case: the same card, the same window, the other
      -- index. Exiling nothing and putting exactly the granting card onto the
      -- battlefield is what tells the second action apart from the first.
      twofold <- S.printingOf s registry "Synthetic Twofold Powder"
      mountain <- S.printingOf s registry "Mountain"
      let after = run (useActionAt 1) (twofoldGame twofold mountain 20)
      Spec.assertEqWith s "the granting card is on the battlefield" (Foldable.length (Game.zoneMembers Zone.Battlefield S.alice after)) 1
      Spec.assertEqWith s "her hand is one smaller" (S.handSize S.alice after) 6
      Spec.assertEqWith s "and nothing was exiled" (Foldable.length (Game.zoneMembers Zone.Exile S.alice after)) 0
    Spec.it s "CR 103.5b: a two-action card replays deterministically" $ do
      twofold <- S.printingOf s registry "Synthetic Twofold Powder"
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = twofoldGame twofold mountain 20
          ((_, recorded), responses) = Replay.record (useActionAt 1) gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
          ((_, replayed), desync) = Replay.replay responses gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
      Spec.assertEqWith s "the transcript answered every prompt" desync Nothing
      Spec.assertEqWith s "the battlefield the second action made matches" (Game.zoneMembers Zone.Battlefield S.alice recorded) (Game.zoneMembers Zone.Battlefield S.alice replayed)
      Spec.assertEqWith s "and the replay exiled nothing either" (Foldable.length (Game.zoneMembers Zone.Exile S.alice replayed)) 0
    Spec.it s "CR 103.5b: a hand with no granting card is not asked" $ do
      -- Where the rules leave nothing to ask, don't prompt.
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = libraryGame mountain 20
          ((_, _after), offered) = State.runState (Engine.runGame recordWindow gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) []
      Spec.assertEqWith s "no window prompt at all" offered []
    Spec.it s "CR 103.5b: a game with a mulligan action replays deterministically" $ do
      powder <- S.printingOf s registry "Serum Powder"
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = powderGame powder mountain 20
          ((_, recorded), responses) = Replay.record usePowder gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
          ((_, replayed), desync) = Replay.replay responses gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
      Spec.assertEqWith s "the transcript answered every prompt" desync Nothing
      Spec.assertEqWith s "alice hand matches" (S.handSize S.alice recorded) (S.handSize S.alice replayed)
      Spec.assertEqWith s "alice exile matches" (Game.zoneMembers Zone.Exile S.alice recorded) (Game.zoneMembers Zone.Exile S.alice replayed)
      Spec.assertEqWith
        s
        "alice library ORDER matches"
        (Game.zoneMembers Zone.Library S.alice recorded)
        (Game.zoneMembers Zone.Library S.alice replayed)
    Spec.it s "CR 103.5: all-Keep draws exactly seven, library shrinks by seven" $ do
      mountain <- S.printingOf s registry "Mountain"
      let after = run keepAnswer (libraryGame mountain 20)
      Spec.assertEqWith s "alice hand" (S.handSize S.alice after) 7
      Spec.assertEqWith s "alice library" (libSize S.alice after) 13
    Spec.it s "CR 103.5: one mulligan bottoms one card (hand of six)" $ do
      mountain <- S.printingOf s registry "Mountain"
      let after = run (mulliganUpTo 1) (libraryGame mountain 20)
      Spec.assertEqWith s "alice hand" (S.handSize S.alice after) 6
    Spec.it s "CR 103.5: two mulligans bottom two cards (hand of five)" $ do
      mountain <- S.printingOf s registry "Mountain"
      let after = run (mulliganUpTo 2) (libraryGame mountain 20)
      Spec.assertEqWith s "alice hand" (S.handSize S.alice after) 5
    Spec.it s "CR 103.5 final sentence: mulligan floors at a zero-card hand" $ do
      -- A 7-card library: redraw is always 7, but the loop bottoms up to the
      -- growing count; the process deterministically terminates with alice's
      -- opening hand floored at zero cards (never negative).
      mountain <- S.printingOf s registry "Mountain"
      let after = run (mulliganUpTo 100) (libraryGame mountain 7)
      Spec.assertEqWith s "opening hand floored at zero" (S.handSize S.alice after) 0
    Spec.it s "CR 103.5: bottomed cards are the ones NOT in the opening hand" $ do
      -- One mulligan: hand is 6, and the 1 bottomed card is at the library
      -- bottom, distinct (by id) from the six in hand.
      mountain <- S.printingOf s registry "Mountain"
      let after = run (mulliganUpTo 1) (libraryGame mountain 20)
          handIds = Set.fromList (Game.zoneMembers Zone.Hand S.alice after)
          bottom1 = libBottom 1 S.alice after
      Spec.assertEqWith s "the bottomed card is not in hand" (filter (\x -> Set.member x handIds) bottom1) []
    Spec.it s "CR 103.5: the chosen bottom ORDER is honored, not just the set" $ do
      -- alice's deck (top to bottom) is 20 distinct printings, index 0 drawn
      -- first. Opening hand takes indices 0..6; round 1 (taken 0->1) returns
      -- them to the bottom, redraws indices 7..13, and bottoms (reversed)
      -- index 7 alone -- a singleton, no order to prove yet. Round 2 (taken
      -- 1->2) returns the surviving hand (8..13) to the bottom, redraws
      -- indices 14..19,0, and bottoms count=2 reversed: [15,14] -- humility
      -- then giantGrowth, a genuinely non-identity order. Round 3 (taken=2)
      -- keeps, ending the process.
      mountain <- S.printingOf s registry "Mountain"
      printings <- distinctPrintings s registry
      humility <- S.printingOf s registry "Humility"
      giantGrowth <- S.printingOf s registry "Giant Growth"
      let gs0 = orderedLibraryGame mountain printings
          after = run bottomReversedAnswer gs0
          bottomCards = fmap (\oid -> Game.cardOf oid after) (libBottom 2 S.alice after)
          -- The round-2 bottoming returns indices [15, 14] of distinctPrintings
          -- (humility, then giantGrowth); named directly to avoid a partial `!!`.
          expectedCards = fmap (Just . Printing.card) [humility, giantGrowth]
      Spec.assertEqWith s "library bottom equals the chosen order exactly (humility, then giantGrowth)" bottomCards expectedCards
    Spec.it s "CR 103.5: keeping is terminal -- a kept player is not asked again" $ do
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = libraryGame mountain 20
          ((_, _after), asked) = State.runState (Engine.runGame recordAsks gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) []
      Spec.assertEqWith s "alice kept round 1, so was asked exactly once" (Foldable.length (filter (== S.alice) asked)) 1
      Spec.assertBool s (Foldable.length (filter (== S.bob) asked) > 1) "bob mulliganed twice then kept, so was asked more than once"
    Spec.it s "CR 103.5: a game with mulligans replays deterministically" $ do
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = libraryGame mountain 20
          ((_, recorded), responses) = Replay.record (mulliganUpTo 2) gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
          ((_, replayed), desync) = Replay.replay responses gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
      Spec.assertEqWith s "the transcript answered every prompt" desync Nothing
      Spec.assertEqWith s "alice hand matches" (S.handSize S.alice recorded) (S.handSize S.alice replayed)
      Spec.assertEqWith s "alice library matches" (libSize S.alice recorded) (libSize S.alice replayed)
      Spec.assertEqWith
        s
        "alice library ORDER matches"
        (Game.zoneMembers Zone.Library S.alice recorded)
        (Game.zoneMembers Zone.Library S.alice replayed)
    Spec.it s "CR 728.3/730.3: a short library still flags drewFromEmpty through the mulligan path" $ do
      -- bob has a 5-card library; his 7-card opening draw empties it and flags
      -- the failed draw. Driven by an actual mulligan (mulliganUpTo 1) so the
      -- flag is shown to SURVIVE the shuffle-back-and-redraw path, not merely
      -- the initial draw -- "regardless of any mulligans" (CR 728.3 / 730.3).
      mountain <- S.printingOf s registry "Mountain"
      let g0 = Setup.emptyGame S.bothPlayers
          addMany pid n g = Foldable.foldl' (\h _ -> snd (S.addPermanent mountain pid h)) g (replicate n ())
          gs0 = poolToLibrary S.bob (poolToLibrary S.alice (addMany S.bob 5 (addMany S.alice 20 g0)))
          after = run (mulliganUpTo 1) gs0
      Spec.assertBool s (Set.member S.bob (GameState.drewFromEmpty after)) "bob drew from an empty library"
    Spec.it s "CR 103.5c/800.6: one free mulligan at three seats, none at two" $ do
      Spec.assertEqWith s "three seats: the first mulligan is free" (Mulligan.freeMulligans S.threePlayerGame) 1
      Spec.assertEqWith s "two seats: none is" (Mulligan.freeMulligans (Setup.emptyGame S.bothPlayers)) 0
    Spec.it s "CR 800.1: a game that BEGAN with three players keeps its free mulligan after a departure" $
      -- CR 800.1: "A multiplayer game is a game that begins with more than two
      -- players." Begins with, not currently has. GameState.seating is the
      -- permanent seating roster, so this stays 1 with two survivors; an
      -- implementation that counted Game.stillPlaying would answer 0.
      Spec.assertEqWith
        s
        "still one free mulligan with two survivors"
        (Mulligan.freeMulligans (S.departs Departure.Type.Conceded S.bob S.threePlayerGame))
        1
    Spec.it s "CR 103.5c: the first mulligan bottoms nothing and the second bottoms one" $ do
      -- Two runs over the same three-seat board. Today both bottom one more
      -- card than they should: takeMulligan bottoms `count` unconditionally,
      -- so the first mulligan leaves a hand of 6 and the second a hand of 5.
      mountain <- S.printingOf s registry "Mountain"
      let once = run3 (mulliganUpTo 1) (libraryGame3 mountain 20)
          twice = run3 (mulliganUpTo 2) (libraryGame3 mountain 20)
      Spec.assertEqWith s "alice's free first mulligan keeps all seven" (S.handSize S.alice once) 7
      Spec.assertEqWith s "bob's too" (S.handSize S.bob once) 7
      Spec.assertEqWith s "carol's too" (S.handSize S.carol once) 7
      Spec.assertEqWith s "and nothing went to the bottom of alice's library" (libSize S.alice once) 13
      Spec.assertEqWith s "the second mulligan bottoms exactly one" (S.handSize S.alice twice) 6
      Spec.assertEqWith s "two-player: unchanged, the first mulligan bottoms one" (S.handSize S.alice (run (mulliganUpTo 1) (libraryGame mountain 20))) 6
    Spec.it s "CR 903.12g/103.5c: a TWO-seat Brawl game's first mulligan is free too" $ do
      -- CR 103.5c states the union of the two causes -- "in a multiplayer game
      -- and in any Brawl game" -- so the same allowance is reached at two seats
      -- by the option alone. Every leg is the same two-seat board with the same
      -- twenty Mountains; the only difference is MatchScope.settings.
      mountain <- S.printingOf s registry "Mountain"
      let once = run (mulliganUpTo 1) (libraryGameWith GameSettings.plain {GameSettings.brawl = True} mountain 20)
          twice = run (mulliganUpTo 2) (libraryGameWith GameSettings.plain {GameSettings.brawl = True} mountain 20)
          ordinary = run (mulliganUpTo 1) (libraryGame mountain 20)
      Spec.assertEqWith s "alice's free first mulligan keeps all seven" (S.handSize S.alice once) 7
      Spec.assertEqWith s "bob's too" (S.handSize S.bob once) 7
      Spec.assertEqWith s "and nothing went to the bottom of alice's library" (libSize S.alice once) 13
      Spec.assertEqWith s "her second mulligan bottoms exactly one" (S.handSize S.alice twice) 6
      Spec.assertEqWith s "the same two seats outside Brawl pay from the first" (S.handSize S.alice ordinary) 6
    Spec.it s "CR 903.12g second clause: the Brawl game's free mulligan does not count toward the limit either" $ do
      -- The counting twin of the CR 103.5c second-clause case below, at two
      -- seats rather than three: hand plus
      -- library is 20 throughout, so the process ends when the bottomed count
      -- reaches seven. Ordinary two seats run 6,5,4,3,2,1,0 -- seven asks; the
      -- Brawl leg gets one more, 7,6,5,4,3,2,1,0.
      mountain <- S.printingOf s registry "Mountain"
      let asksIn gs0 = snd (State.runState (Engine.runGame recordAlwaysMulligan gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) [])
          brawl = asksIn (libraryGameWith GameSettings.plain {GameSettings.brawl = True} mountain 20)
          ordinary = asksIn (libraryGame mountain 20)
      Spec.assertEqWith s "two-seat Brawl: alice may take eight mulligans" (Foldable.length (filter (== S.alice) brawl)) 8
      Spec.assertEqWith s "two seats outside Brawl: seven" (Foldable.length (filter (== S.alice) ordinary)) 7
    Spec.it s "CR 103.5c second clause: the free mulligan does not count toward the limit either" $ do
      -- Hand + library is 20 throughout, so the redraw is always a full seven
      -- and the process ends exactly when the bottomed count reaches seven.
      -- Two seats: hands run 6,5,4,3,2,1,0 -- seven asks. Three seats: the
      -- first is free, so 7,6,5,4,3,2,1,0 -- eight asks. Today both give
      -- seven, because the free allowance does not exist.
      mountain <- S.printingOf s registry "Mountain"
      let asksIn owners gs0 = snd (State.runState (Engine.runGame recordAlwaysMulligan gs0 (Mulligan.openingHands S.performer owners)) [])
          three = asksIn [S.alice, S.bob, S.carol] (libraryGame3 mountain 20)
          two = asksIn [S.alice, S.bob] (libraryGame mountain 20)
      Spec.assertEqWith s "three seats: alice may take eight mulligans" (Foldable.length (filter (== S.alice) three)) 8
      Spec.assertEqWith s "two seats: seven, unchanged" (Foldable.length (filter (== S.alice) two)) 7
    Spec.it s "CR 103.5c: the declaration says what the mulligan COSTS, not just how many were taken" $ do
      -- The two seat counts agree on `taken` at every step and disagree on the
      -- cost at every step: three seats get CR 103.5c's free first mulligan,
      -- so alice's opening declaration offers (taken 0, bottom 0) where a
      -- two-player game offers (taken 0, bottom 1). An answerer holding only
      -- the raw count cannot tell those apart, which is what #176 was about.
      mountain <- S.printingOf s registry "Mountain"
      let offersIn owners gs0 = reverse (snd (State.runState (Engine.runGame recordOffers gs0 (Mulligan.openingHands S.performer owners)) []))
      Spec.assertEqWith
        s
        "three seats: the first mulligan is free, so it bottoms nothing"
        (offersIn [S.alice, S.bob, S.carol] (libraryGame3 mountain 20))
        [(0, 0), (1, 1), (2, 2)]
      Spec.assertEqWith
        s
        "two seats: every mulligan costs, from the first"
        (offersIn [S.alice, S.bob] (libraryGame mountain 20))
        [(0, 1), (1, 2), (2, 3)]
    Spec.it s "CR 103.5 each declaration is logged, with the cards a mulligan bottoms" $ do
      -- Three seats, so alice's first mulligan is free (CR 103.5c) and her
      -- second bottoms one; bob and carol keep at once.
      mountain <- S.printingOf s registry "Mountain"
      let answer :: Prompt.Prompt r -> r
          answer p = case p of
            Prompt.DeclareMulligan _ pid offer
              | pid == S.alice && MulliganOffer.taken offer < 2 -> MulliganDecision.Mulligan
              | otherwise -> MulliganDecision.Keep
            _ -> S.identityAnswer p
          after = run3 answer (libraryGame3 mountain 20)
          declarations = do
            logged <- Foldable.foldr (:) [] (TurnRegisters.events (GameState.turn after))
            GameEvent.MulliganDeclared d <- [LoggedEvent.event logged]
            pure (d, Visibility.witnessed (Viewpoint.Seat S.bob) logged)
          declaredBy pid decision n = (MulliganDeclared.MkMulliganDeclared pid decision n, Visibility.Type.Visible)
      Spec.assertEqWith
        s
        "every declaration, in order, each public to bob"
        declarations
        [ declaredBy S.alice MulliganDecision.Mulligan 0,
          declaredBy S.bob MulliganDecision.Keep 0,
          declaredBy S.carol MulliganDecision.Keep 0,
          declaredBy S.alice MulliganDecision.Mulligan 1,
          declaredBy S.alice MulliganDecision.Keep 0
        ]
      Spec.assertEqWith s "and the second mulligan bottomed what it said" (S.handSize S.alice after) 6
    Spec.it s "CR 103.6: no granting card means no prompt" $ do
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = libraryGame mountain 20
          (_, tags) = State.runState (Engine.runGame recordOpeningOrder gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])) []
      Spec.assertEqWith s "no opening-hand prompt at all" (filter (\(tag, _) -> tag == Text.pack "opening") tags) []
    Spec.it s "CR 103.6: a game with an opening-hand action replays deterministically" $ do
      leyline <- S.printingOf s registry "Leyline of the Void"
      mountain <- S.printingOf s registry "Mountain"
      let gs0 = leylineGame leyline mountain 20
          ((_, recorded), responses) = Replay.record useOpeningAction gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
          ((_, replayed), desync) = Replay.replay responses gs0 (Mulligan.openingHands S.performer [S.alice, S.bob])
      Spec.assertEqWith s "the transcript answered every prompt" desync Nothing
      Spec.assertEqWith s "battlefield matches" (Game.zoneMembers Zone.Battlefield S.alice recorded) (Game.zoneMembers Zone.Battlefield S.alice replayed)
      Spec.assertEqWith s "hand matches" (S.handSize S.alice recorded) (S.handSize S.alice replayed)
    Spec.it s "CR 103.5c: a mulligan that bottoms nothing asks nothing" $ do
      -- Where the rules leave nothing to ask, don't prompt: choosing zero of
      -- seven cards has exactly one legal answer. Today the free mulligan is
      -- not free, so each of the three players is asked to bottom one card and
      -- three Response.PutOnBottom entries are recorded.
      mountain <- S.printingOf s registry "Mountain"
      let bottomsIn owners gs0 =
            let (_, log_) = Replay.record (mulliganUpTo 1) gs0 (Mulligan.openingHands S.performer owners)
                isBottom r = case r of
                  Response.PutOnBottom _ -> True
                  _ -> False
             in Foldable.length (filter isBottom log_)
      Spec.assertEqWith s "three seats: no bottom choice is asked for a free mulligan" (bottomsIn [S.alice, S.bob, S.carol] (libraryGame3 mountain 20)) 0
      Spec.assertEqWith s "two seats: both players are still asked" (bottomsIn [S.alice, S.bob] (libraryGame mountain 20)) 2
    trustedAnswerSpec s registry
