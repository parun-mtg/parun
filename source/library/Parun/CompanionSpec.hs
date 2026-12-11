{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers rule 702.139 end to end: Parun.Types.Player's startingDeck, companion
-- and companionTaken with Parun.Engine.Setup.createDeck that writes the first of
-- them, Parun.Engine.Companion's condition, reveal round and special action, the
-- Parun.Types.Keyword.Companion arm that carries the condition, and
-- Parun.Types.Action's PutCompanionIntoHand with Parun.Engine.Action's offer and
-- Parun.Engine.Engine's arm for it.
--
-- Zirda, the Dawnwaker (IKO companion cycle) is the fixture: its condition is
-- "each permanent card in your starting deck has an activated ability", written
-- in card data as @Or [Not permanentCard, HasActivatedAbility]@.
-- Yorion, Sky Nomad is the deck-size condition's, read against
-- Parun.Types.GameSettings' format, Lutri, the Spellchaser the
-- distinct-names condition's, Umori, the Collector the shared-card-type
-- condition's, and Jegantha, the Wellspring the repeated-symbol one.
--
-- THE BOARD SHAPE that makes the condition case discriminating. Both decks hold
-- Mountains, Birds of Paradise and Lightning Bolts; bob's holds one Doomed
-- Traveler and alice's does not, and that is the whole difference between them.
-- Each card is a control of its own:
--
-- \* the Mountain is CR 305.6's intrinsic ability, printed on no card, so an
--   implementation reading only Face.activatedAbilities rejects every real deck;
-- \* Birds of Paradise's only activated ability is a MANA ability, so an
--   implementation reading the NonManaAbility kind instead rejects
--   alice's deck too -- which is rule 605.1a's exclusion, and Zirda does not
--   write it;
-- \* the Lightning Bolt is not a permanent card, so an implementation dropping
--   the condition's @Not@ disjunct rejects both decks;
-- \* the Doomed Traveler has no activated ability at all, which is the one card
--   that is supposed to fail bob's deck.
module Parun.CompanionSpec where

import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Companion as Companion
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Companion" $ do
  startingDeck s registry
  revealing s registry
  deckSize s registry
  differentNames s registry
  sharedCardType s registry
  manaValueCeiling s registry
  repeatedSymbols s registry
  tribesAndManaValue s registry
  newGames s registry
  mainGameCompanion s registry
  specialAction s registry
  commanderGame s registry

-- CR 103.2b: reveal the first companion offered rather than declining, which is
-- what Parun.Engine.Script.declining -- and so S.identityAnswer -- answers.
--
-- Answers only that prompt: every mulligan and every other pre-game choice falls
-- through to the declining base, so the reveal is the one thing this answerer
-- changes about a setup.
revealingAnswer :: Prompt.Prompt r -> r
revealingAnswer p = case p of
  Prompt.ChooseCompanion _ _ candidates -> Just (NonEmpty.head candidates)
  _ -> S.identityAnswer p

-- A deck of `cards` with Zirda set aside in the sideboard, mirrored to nobody --
-- the two seats' decks differ, which is what the condition cases turn on.
deckOf :: Printing.Printing -> [(Printing.Printing, Natural.Natural)] -> Deck.Deck
deckOf zirda cards =
  (Deck.fromCards (Map.fromListWith (+) cards))
    { Deck.sideboard = Map.singleton zirda 1
    }

-- The whole of CR 103, run for real: two decks, the sideboard set aside, the
-- reveal round, and CR 103.5's opening hands.
setup :: (forall r. Prompt.Prompt r -> r) -> Deck.Deck -> Deck.Deck -> GameState.GameState
setup = setupWith GameSettings.plain

-- `setup` in a game started with these settings.
setupWith :: GameSettings.GameSettings -> (forall r. Prompt.Prompt r -> r) -> Deck.Deck -> Deck.Deck -> GameState.GameState
setupWith settings answer aliceDeck bobDeck =
  snd
    ( Engine.runGamePure
        answer
        (Setup.gameWith settings S.bothPlayers)
        (Setup.newGame S.performer ((S.alice, aliceDeck) :| [(S.bob, bobDeck)]))
    )

-- The two decks the condition cases compare, differing in the Doomed Traveler
-- and in nothing else.
decks :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Printing.Printing, Deck.Deck, Deck.Deck)
decks s registry = do
  zirda <- S.printingOf s registry "Zirda, the Dawnwaker"
  mountain <- S.printingOf s registry "Mountain"
  birds <- S.printingOf s registry "Birds of Paradise"
  bolt <- S.printingOf s registry "Lightning Bolt"
  traveler <- S.printingOf s registry "Doomed Traveler"
  let shared = [(mountain, 20), (birds, 4), (bolt, 4)]
  pure (zirda, deckOf zirda shared, deckOf zirda ((traveler, 4) : shared))

companionOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe OutsideCard.OutsideCard
companionOf pid gs = Map.lookup pid (GameState.players gs) >>= Player.companion

startingDeckOf :: PlayerId.PlayerId -> GameState.GameState -> Map.Map PrintingId.PrintingId Natural.Natural
startingDeckOf pid gs =
  maybe Map.empty Player.startingDeck (Map.lookup pid (GameState.players gs))

startingDeck :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
startingDeck s registry = Spec.describe s "CR 103.2a the starting deck" $ do
  -- CR 103.2a: "those cards are set aside. After this happens, each player's deck
  -- is considered their starting deck." The sideboard is the discriminating half
  -- -- a reader that recorded Deck.cards <> Deck.sideboard, or that read the
  -- library after CR 103.5's draws, disagrees with both assertions below.
  Spec.it s "is the deck without the sideboard, and survives the opening draws" $ do
    (zirda, aliceDeck, _) <- decks s registry
    mountain <- S.printingOf s registry "Mountain"
    let gs = setup S.identityAnswer aliceDeck aliceDeck
        recorded = startingDeckOf S.alice gs
        idOf printing = Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping gs))
    Spec.assertEqWith s "CR 103.2a: the twenty Mountains are in it" (idOf mountain >>= \i -> Map.lookup i recorded) (Just 20)
    Spec.assertEqWith s "CR 103.2a: and the sideboard's Zirda is not" (idOf zirda >>= \i -> Map.lookup i recorded) Nothing
    Spec.assertEqWith s "CR 400.11a: Zirda is outside the game instead" (fmap (\i -> Map.findWithDefault 0 i (maybe Map.empty Player.outsideTheGame (Map.lookup S.alice (GameState.players gs)))) (idOf zirda)) (Just 1)
    Spec.assertEqWith s "CR 103.5's seven draws did not shrink it" (sum (Map.elems recorded)) 28

  -- CR 702.139b's second sentence: "in a Commander game, this is also before
  -- you've set aside your commander". So the commander is IN the starting deck
  -- even though CR 903.6 starts it in the command zone -- the one place this
  -- field parts from what createDeck dealt into the library.
  Spec.it s "CR 702.139b counts the commander, which never reached the library" $ do
    (zirda, aliceDeck, _) <- decks s registry
    birds <- S.printingOf s registry "Birds of Paradise"
    let commanderDeck = aliceDeck {Deck.commander = Map.singleton birds 1}
        gs = setup S.identityAnswer commanderDeck aliceDeck
        idOf printing = Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping gs))
        recorded = startingDeckOf S.alice gs
    Spec.assertEqWith s "CR 702.139b: the fifth Birds is the commander" (idOf birds >>= \i -> Map.lookup i recorded) (Just 5)
    Spec.assertEqWith s "CR 903.6: and bob, who designated none, has four" (idOf birds >>= \i -> Map.lookup i (startingDeckOf S.bob gs)) (Just 4)
    Spec.assertEqWith s "the sideboard is still out of it" (idOf zirda >>= \i -> Map.lookup i recorded) Nothing

revealing :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
revealing s registry = Spec.describe s "CR 103.2b the reveal" $ do
  -- CR 103.2b: "they may do so only if their deck fulfills the condition of that
  -- card's companion ability." The two seats hold the same sideboard and the same
  -- answerer, so the only thing that can decide the pair is CR 702.139a's
  -- condition read against CR 103.2a's starting deck.
  Spec.it s "CR 702.139a is offered to the deck that fulfills the condition and to no other" $ do
    (zirda, aliceDeck, bobDeck) <- decks s registry
    let gs = setup revealingAnswer aliceDeck bobDeck
        idOf printing = Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping gs))
    Spec.assertEqWith s "CR 702.139a: alice's every permanent card has an activated ability" (companionOf S.alice gs) (fmap OutsideCard.InPool (idOf zirda))
    Spec.assertEqWith s "CR 702.139a: bob's Doomed Traveler has none, so he may not reveal" (companionOf S.bob gs) Nothing
    Spec.assertEqWith s "CR 103.2b: the revealed card stays outside the game" (fmap (\i -> Map.findWithDefault 0 i (maybe Map.empty Player.outsideTheGame (Map.lookup S.alice (GameState.players gs)))) (idOf zirda)) (Just 1)

  -- CR 702.122a: crew is an activated ability of a Vehicle card, and CR 113.6
  -- limits only where it FUNCTIONS, so the card HAS it in a library, as a card
  -- has cycling (CR 702.29b) on the battlefield. Consulate Dreadnought's only text is
  -- "Crew 6" (data/cards/consulate-dreadnought.json; Oracle text checked against
  -- api.scryfall.com, 2026-10-09), so a reader of a printed card that minted
  -- rule 702's battlefield abilities nowhere rejects alice's deck. bob's holds the
  -- same cards with Doomed Travelers in the Dreadnoughts' place.
  Spec.it s "CR 702.122a a Vehicle whose one activated ability is crew fulfills it" $ do
    (zirda, aliceDeck, bobDeck) <- decks s registry
    dreadnought <- S.printingOf s registry "Consulate Dreadnought"
    let vehicles = aliceDeck {Deck.cards = Map.insert dreadnought 4 (Deck.cards aliceDeck)}
        gs = setup revealingAnswer vehicles bobDeck
        idOf printing = Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping gs))
    Spec.assertEqWith s "CR 702.139a: alice's four Dreadnoughts have crew, so she reveals Zirda" (companionOf S.alice gs) (fmap OutsideCard.InPool (idOf zirda))
    Spec.assertEqWith s "CR 702.139a: bob's Travelers in their place have nothing" (companionOf S.bob gs) Nothing

  -- CR 103.2b's "if any players WISH to reveal": declining is an answer, and the
  -- default one. The board is alice's from the case above, so the only difference
  -- is what the answerer said.
  Spec.it s "CR 103.2b a player who declines reveals nothing" $ do
    (_, aliceDeck, _) <- decks s registry
    let revealed = setup revealingAnswer aliceDeck aliceDeck
        declined = setup S.identityAnswer aliceDeck aliceDeck
    Spec.assertBool s (Maybe.isJust (companionOf S.alice revealed)) "the same deck can reveal"
    Spec.assertEqWith s "CR 103.2b: and declining is an answer" (companionOf S.alice declined) Nothing

-- Yorion, Sky Nomad's "your starting deck contains at least twenty cards more
-- than the minimum deck size" (CR 702.139a), the minimum being the game's
-- format's (CR 100.2a, 100.2b, 903.5a). Every deck is Mountains with Yorion in
-- the sideboard, so the count is the only thing that differs.
deckSize :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
deckSize s registry = Spec.describe s "CR 702.139a a deck-size condition" $ do
  let under family = GameSettings.plain {GameSettings.format = Just (Format.MkFormat family Nothing Set.empty)}
      mountains yorion mountain n = deckOf yorion [(mountain, n)]
      revealed settings deck = companionOf S.alice (setupWith settings revealingAnswer deck deck)
  -- CR 100.2a: sixty, so eighty is enough and seventy-nine is not.
  Spec.it s "CR 100.2a a constructed deck reveals Yorion at eighty cards and not at seventy-nine" $ do
    yorion <- S.printingOf s registry "Yorion, Sky Nomad"
    mountain <- S.printingOf s registry "Mountain"
    let gs = setupWith (under RuleFamily.Constructed) revealingAnswer (mountains yorion mountain 80) (mountains yorion mountain 79)
    Spec.assertEqWith s "CR 702.139a: alice's eighty cards are twenty over sixty" (companionOf S.alice gs) (fmap OutsideCard.InPool (Map.lookup yorion (Bookkeeping.printingIds (GameState.bookkeeping gs))))
    Spec.assertEqWith s "CR 702.139a: bob's seventy-nine are one short" (companionOf S.bob gs) Nothing

  -- CR 100.2b: the same sixty cards meet a limited minimum of forty.
  Spec.it s "CR 100.2b a limited deck of sixty reveals Yorion, and a constructed one does not" $ do
    yorion <- S.printingOf s registry "Yorion, Sky Nomad"
    mountain <- S.printingOf s registry "Mountain"
    let deck = mountains yorion mountain 60
    Spec.assertBool s (Maybe.isJust (revealed (under RuleFamily.Limited) deck)) "CR 100.2b: twenty over forty"
    Spec.assertEqWith s "CR 100.2a: none over sixty" (revealed (under RuleFamily.Constructed) deck) Nothing

  -- CR 702.139b counts the commander: 119 Mountains and it make 120, twenty
  -- over CR 903.5a's 100, and 118 and it make one short.
  Spec.it s "CR 702.139b a Commander deck counts its commander toward 120" $ do
    yorion <- S.printingOf s registry "Yorion, Sky Nomad"
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let commanded n = (mountains yorion mountain n) {Deck.commander = Map.singleton shimatsu 1}
        gs = setupWith (under RuleFamily.Commander) revealingAnswer (commanded 119) (commanded 118)
    Spec.assertBool s (Maybe.isJust (companionOf S.alice gs)) "CR 903.5a: 119 and the commander are twenty over 100"
    Spec.assertEqWith s "CR 702.139b: 118 and the commander are one short" (companionOf S.bob gs) Nothing

  -- Yorion's ruling of 2020-04-17: casual freeform play is constructed, so a
  -- game under no format counts from sixty.
  Spec.it s "CR 100.2a a game under no format reveals Yorion at eighty cards and not at seventy-nine" $ do
    yorion <- S.printingOf s registry "Yorion, Sky Nomad"
    mountain <- S.printingOf s registry "Mountain"
    Spec.assertBool s (Maybe.isJust (revealed GameSettings.plain (mountains yorion mountain 80))) "no format: eighty cards are twenty over sixty"
    Spec.assertEqWith s "no format: seventy-nine are one short" (revealed GameSettings.plain (mountains yorion mountain 79)) Nothing

-- Lutri, the Spellchaser's "each nonland card in your starting deck has a
-- different name" (CR 702.139a, 201.2b). Both decks hold twenty Mountains, which
-- the condition exempts, so a second copy of one nonland card is the only thing
-- that differs.
differentNames :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
differentNames s registry = Spec.describe s "CR 702.139a a distinct-names condition" $ do
  Spec.it s "CR 201.2b one copy of each nonland card reveals Lutri, and a second Bolt does not" $ do
    lutri <- S.printingOf s registry "Lutri, the Spellchaser"
    mountain <- S.printingOf s registry "Mountain"
    birds <- S.printingOf s registry "Birds of Paradise"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let shared = [(mountain, 20), (birds, 1)]
        gs = setup revealingAnswer (deckOf lutri ((bolt, 1) : shared)) (deckOf lutri ((bolt, 2) : shared))
    Spec.assertEqWith s "CR 702.139a: alice's nonland cards each have their own name, the twenty Mountains aside" (companionOf S.alice gs) (fmap OutsideCard.InPool (Map.lookup lutri (Bookkeeping.printingIds (GameState.bookkeeping gs))))
    Spec.assertEqWith s "CR 201.2b: bob's two Lightning Bolts share a name" (companionOf S.bob gs) Nothing

-- Umori, the Collector's "each nonland card in your starting deck shares a card
-- type" (CR 702.139a, 205.2a), on its ruling's example: artifact creature and
-- creature share Creature, and adding a bare artifact leaves no type on all.
sharedCardType :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
sharedCardType s registry = Spec.describe s "CR 702.139a a shared-card-type condition" $ do
  Spec.it s "CR 205.2a an artifact creature and a creature reveal Umori, and an artifact beside them does not" $ do
    umori <- S.printingOf s registry "Umori, the Collector"
    mountain <- S.printingOf s registry "Mountain"
    birds <- S.printingOf s registry "Birds of Paradise"
    ornithopter <- S.printingOf s registry "Ornithopter"
    stone <- S.printingOf s registry "Mind Stone"
    let shared = [(mountain, 20), (birds, 2), (ornithopter, 2)]
        gs = setup revealingAnswer (deckOf umori shared) (deckOf umori ((stone, 1) : shared))
    Spec.assertEqWith s "CR 702.139a: alice's nonland cards are all creatures, the twenty Mountains aside" (companionOf S.alice gs) (fmap OutsideCard.InPool (Map.lookup umori (Bookkeeping.printingIds (GameState.bookkeeping gs))))
    Spec.assertEqWith s "CR 205.2a: bob's Mind Stone is no creature, and his Birds no artifact" (companionOf S.bob gs) Nothing

-- Lurrus of the Dream-Den's "each permanent card in your starting deck has mana
-- value 2 or less" (CR 702.139a, 202.3). Divination's mana value 3 is exempt,
-- being no permanent card; bob's Hill Giant is not.
manaValueCeiling :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
manaValueCeiling s registry = Spec.describe s "CR 702.139a a mana-value condition" $ do
  Spec.it s "CR 202.3 permanent cards of mana value 2 or less reveal Lurrus, and Hill Giant beside them does not" $ do
    lurrus <- S.printingOf s registry "Lurrus of the Dream-Den"
    mountain <- S.printingOf s registry "Mountain"
    bears <- S.printingOf s registry "Grizzly Bears"
    divination <- S.printingOf s registry "Divination"
    giant <- S.printingOf s registry "Hill Giant"
    let shared = [(mountain, 20), (bears, 2), (divination, 2)]
        gs = setup revealingAnswer (deckOf lurrus shared) (deckOf lurrus ((giant, 1) : shared))
    Spec.assertEqWith s "CR 702.139a: alice's permanent cards are Mountains and Grizzly Bears, and Divination is no permanent card" (companionOf S.alice gs) (fmap OutsideCard.InPool (Map.lookup lurrus (Bookkeeping.printingIds (GameState.bookkeeping gs))))
    Spec.assertEqWith s "CR 202.3: bob's Hill Giant has mana value 4" (companionOf S.bob gs) Nothing

-- Jegantha, the Wellspring's "no card in your starting deck has more than one of
-- the same mana symbol in its mana cost" (CR 702.139a, 107.4). Both decks hold
-- twenty Mountains, Birds of Paradise and Lightning Bolts, none repeating a
-- symbol; each case adds one card to bob's.
repeatedSymbols :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
repeatedSymbols s registry = Spec.describe s "CR 702.139a a repeated-symbol condition" $ do
  let against :: (Stack.HasCallStack) => String -> m (Maybe OutsideCard.OutsideCard)
      against extra = do
        jegantha <- S.printingOf s registry "Jegantha, the Wellspring"
        mountain <- S.printingOf s registry "Mountain"
        birds <- S.printingOf s registry "Birds of Paradise"
        bolt <- S.printingOf s registry "Lightning Bolt"
        added <- S.printingOf s registry extra
        let shared = [(mountain, 20), (birds, 2), (bolt, 2)]
            gs = setup revealingAnswer (deckOf jegantha shared) (deckOf jegantha ((added, 1) : shared))
        Spec.assertEqWith s "CR 702.139a: no card of alice's repeats a symbol" (companionOf S.alice gs) (fmap OutsideCard.InPool (Map.lookup jegantha (Bookkeeping.printingIds (GameState.bookkeeping gs))))
        pure (companionOf S.bob gs)
  Spec.it s "CR 107.4 Ball Lightning's {R}{R}{R} keeps Jegantha back" $ do
    bob <- against "Ball Lightning"
    Spec.assertEqWith s "CR 107.4a: {R} three times" bob Nothing

  -- The ruling's {(r/g)}{(r/g)}: the exact symbol, hybrid as much as any.
  Spec.it s "CR 107.4e Umori's two {B/G} keep Jegantha back" $ do
    bob <- against "Umori, the Collector"
    Spec.assertEqWith s "CR 107.4e: {B/G} twice" bob Nothing

  -- CR 709.4b: the combined cost's separate symbols, {3}{W}{B} beside {X}{B}{G}.
  Spec.it s "CR 709.4b Crime // Punishment's halves together repeat {B}" $ do
    bob <- against "Crime"
    Spec.assertEqWith s "CR 709.4b: {B} in each half" bob Nothing

  -- The control for the three above: a card adding symbols none of the shared
  -- cards hold twice.
  Spec.it s "CR 107.4 Grizzly Bears' {1}{G} repeats nothing" $ do
    bob <- against "Grizzly Bears"
    Spec.assertBool s (Maybe.isJust bob) "CR 702.139a: {1} and {G} once each"

-- Kaheera, the Orphanguard's "each creature card in your starting deck is a Cat,
-- Elemental, Nightmare, Dinosaur, or Beast card" and Keruga, the Macrosage's
-- "only cards with mana value 3 or greater and land cards" (CR 702.139a). Both
-- decks hold twenty Mountains, which both conditions admit; bob's one extra
-- card is the only difference.
tribesAndManaValue :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
tribesAndManaValue s registry = Spec.describe s "CR 702.139a a creature-type and a mana-value condition" $ do
  let reveals :: (Stack.HasCallStack) => String -> [(String, Natural.Natural)] -> String -> m (Maybe OutsideCard.OutsideCard)
      reveals companion shared extra = do
        c <- S.printingOf s registry companion
        mountain <- S.printingOf s registry "Mountain"
        added <- S.printingOf s registry extra
        kept <- traverse (\(name, n) -> (\p -> (p, n)) <$> S.printingOf s registry name) shared
        let cards = (mountain, 20) : kept
            gs = setup revealingAnswer (deckOf c cards) (deckOf c ((added, 1) : cards))
        Spec.assertEqWith s "CR 702.139a: alice's deck meets the condition" (companionOf S.alice gs) (fmap OutsideCard.InPool (Map.lookup c (Bookkeeping.printingIds (GameState.bookkeeping gs))))
        pure (companionOf S.bob gs)
  Spec.it s "CR 205.3m a Hill Giant keeps Kaheera back, and the creature types leave other cards alone" $ do
    bob <- reveals "Kaheera, the Orphanguard" [("Savannah Lions", 2), ("Hunted Nightmare", 2), ("Lightning Bolt", 2)] "Hill Giant"
    Spec.assertEqWith s "CR 702.139a: a Giant is none of the five types" bob Nothing
  Spec.it s "CR 205.3m a Dinosaur beside the others still reveals Kaheera" $ do
    bob <- reveals "Kaheera, the Orphanguard" [("Savannah Lions", 2), ("Hunted Nightmare", 2), ("Lightning Bolt", 2)] "Earthshaker Dreadmaw"
    Spec.assertBool s (Maybe.isJust bob) "CR 702.139a: a Dinosaur is one of the five types"
  Spec.it s "CR 202.3 a mana value of two keeps Keruga back" $ do
    bob <- reveals "Keruga, the Macrosage" [("Hill Giant", 4), ("Serra Angel", 2)] "Grizzly Bears"
    Spec.assertEqWith s "CR 702.139a: Grizzly Bears is mana value 2" bob Nothing
  Spec.it s "CR 202.3 a mana value of three reveals Keruga" $ do
    bob <- reveals "Keruga, the Macrosage" [("Hill Giant", 4), ("Serra Angel", 2)] "Hill Giant"
    Spec.assertBool s (Maybe.isJust bob) "CR 702.139a: mana value 3 is enough"

-- CR 728.1 / 730.2: a restart and a subgame each start a new game following rule
-- 103, so CR 103.2a's starting deck is taken again from the cards the new game is
-- built from and CR 103.2b's reveal is put again.
--
-- Every board starts from `setup`'s real CR 103 over alice's Zirda-fulfilling
-- deck, and the pairs differ in ONE Doomed Traveler: where it sits, or whether it
-- is there at all.
newGames :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
newGames s registry = Spec.describe s "CR 728.1 / 730.2 a new game" $ do
  -- CR 728.2 involves every card alice owns that was in the game, a card a wish
  -- brought in among them; the Traveler on the battlefield stands for that card.
  -- So the restarted game's deck holds a permanent card with no activated
  -- ability, and CR 103.2b no longer lets her reveal Zirda.
  Spec.it s "CR 728.2 a restart reads its starting deck again and re-asks the reveal" $ do
    (zirda, aliceDeck, _) <- decks s registry
    traveler <- S.printingOf s registry "Doomed Traveler"
    let revealed = setup revealingAnswer aliceDeck aliceDeck
        restart gs = S.runPure revealingAnswer gs (Setup.restartGame S.performer Set.empty S.alice)
        changed = restart (snd (S.addPermanent traveler S.alice revealed))
        unchanged = restart revealed
        idOf gs printing = Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping gs))
    Spec.assertEqWith s "CR 103.2b: the new deck holds the Traveler, so Zirda is not her companion" (companionOf S.alice changed) Nothing
    Spec.assertEqWith s "CR 103.2b: and without it she reveals Zirda again" (companionOf S.alice unchanged) (fmap OutsideCard.InPool (idOf unchanged zirda))
    Spec.assertEqWith s "CR 103.2a: the Traveler is in the new starting deck" (idOf changed traveler >>= \i -> Map.lookup i (startingDeckOf S.alice changed)) (Just 1)
    Spec.assertEqWith s "CR 103.2a: which is all twenty-nine of her cards" (sum (Map.elems (startingDeckOf S.alice changed))) 29

  -- CR 702.139b counts the commander, which CR 903.6 holds back from the new
  -- library exactly as it did from the first.
  Spec.it s "CR 702.139b a restart's starting deck counts the commander" $ do
    (_, aliceDeck, _) <- decks s registry
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let built = setup S.identityAnswer (aliceDeck {Deck.commander = Map.singleton shimatsu 1}) aliceDeck
        restarted = S.runPure S.identityAnswer built (Setup.restartGame S.performer Set.empty S.alice)
        idOf printing = Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping restarted))
    Spec.assertEqWith s "CR 702.139b: Shimatsu is in the new starting deck" (idOf shimatsu >>= \i -> Map.lookup i (startingDeckOf S.alice restarted)) (Just 1)
    Spec.assertEqWith s "CR 903.6: having begun the new game in the command zone" (length (Game.zoneMembers Zone.Command S.alice restarted)) 1

  -- CR 103.2b's "if any players WISH to reveal" is asked anew: a player who
  -- declined in the restarted game may reveal in the new one.
  Spec.it s "CR 728.1 a player who declined may reveal after a restart" $ do
    (zirda, aliceDeck, _) <- decks s registry
    let declined = setup S.identityAnswer aliceDeck aliceDeck
        restarted = S.runPure revealingAnswer declined (Setup.restartGame S.performer Set.empty S.alice)
    Spec.assertEqWith s "CR 103.2b: she reveals Zirda in the new game" (companionOf S.alice restarted) (fmap OutsideCard.InPool (Map.lookup zirda (Bookkeeping.printingIds (GameState.bookkeeping restarted))))
    Spec.assertEqWith s "having revealed nothing in the first" (companionOf S.alice declined) Nothing

  -- CR 730.2: the subgame's deck is the main-game LIBRARY and nothing else, so a
  -- Traveler in alice's main-game hand stays out of it while one in her library
  -- is in it. CR 730.1b: the main game's companion is untouched by the subgame.
  Spec.it s "CR 730.2 a subgame's starting deck is the main-game library" $ do
    (zirda, aliceDeck, _) <- decks s registry
    traveler <- S.printingOf s registry "Doomed Traveler"
    let parentOf place = snd (place traveler S.alice (setup revealingAnswer aliceDeck aliceDeck))
        subOf parent = S.runPure revealingAnswer (Setup.subgameStateFrom S.alice parent) (Setup.startGameFromCards S.performer Set.empty)
        inLibrary = parentOf S.addLibraryCard
        inHand = parentOf S.addHandCard
        idOf gs printing = Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping gs))
        hidden = subOf inLibrary
    Spec.assertEqWith s "CR 103.2b: a Traveler in her main-game library bars Zirda in the subgame" (companionOf S.alice hidden) Nothing
    Spec.assertEqWith s "CR 730.2: one in her main-game hand does not" (companionOf S.alice (subOf inHand)) (fmap OutsideCard.InPool (idOf inHand zirda))
    Spec.assertEqWith s "CR 730.1b: the main game still has Zirda as her companion afterwards" (companionOf S.alice (Setup.funnelBack hidden inLibrary)) (fmap OutsideCard.InPool (idOf inLibrary zirda))

-- CR 730.4: inside a subgame every main-game object is outside the game, so a
-- companion card alice owns in her main-game HAND is one CR 103.2b lets her
-- reveal. Her sideboard is empty, so that object is the only candidate there is.
-- CR 116.2g's {3} then brings that very object in, which CR 730.4a takes out of
-- the main game once the subgame ends.
--
-- A FACE-DOWN main-game Zirda beside it is the control: CR 708.2 leaves it no
-- companion ability, so it is never offered.
mainGameCompanion :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
mainGameCompanion s registry = Spec.describe s "CR 730.4 a subgame's companion" $ do
  Spec.it s "CR 730.4 a main-game companion card may be revealed and taken in a subgame" $ do
    zirda <- S.printingOf s registry "Zirda, the Dawnwaker"
    mountain <- S.printingOf s registry "Mountain"
    birds <- S.printingOf s registry "Birds of Paradise"
    let built = setup S.identityAnswer (Deck.fromCards (Map.fromList [(mountain, 20), (birds, 4)])) (Deck.fromCards (Map.fromList [(mountain, 24)]))
        -- The face-down one FIRST, so it has the lower id and would head the
        -- offer if it were offered at all.
        (faceDown, onField) = S.addPermanent zirda S.alice built
        (zirdaInHand, parent) = S.addHandCard zirda S.alice onField
        hidden = parent {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Manifested}) faceDown (GameState.objects parent)}
        sub = S.runPure revealingAnswer (Setup.subgameStateFrom S.alice hidden) (Setup.startGameFromCards S.performer Set.empty)
        withLands = List.foldl' (\g _ -> snd (S.addPermanent mountain S.alice g)) sub [1 :: Int, 2, 3]
        ready =
          withLands
            { GameState.turn =
                (GameState.turn withLands)
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.priority = Just S.alice
                  }
            }
        taken = S.runPure S.identityAnswer ready (Companion.take S.manaPerformer S.alice)
        zirdasInHand gs = filter (\oid -> fmap S.nameOf (Game.cardOf oid gs) == Just (CardName.MkCardName (Text.pack "Zirda, the Dawnwaker"))) (Game.zoneMembers Zone.Hand S.alice gs)
    Spec.assertEqWith s "CR 103.2b / 730.4: she reveals the Zirda in her main-game hand, not the face-down one" (companionOf S.alice sub) (Just (OutsideCard.InAnotherGame zirdaInHand))
    Spec.assertEqWith s "CR 116.2g: paying {3} puts it into her subgame hand" (length (zirdasInHand taken)) 1
    Spec.assertBool s (List.notElem zirdaInHand (Game.zoneMembers Zone.Hand S.alice (Setup.applyCrossings taken hidden))) "CR 730.4a: and the main game has lost it"

-- alice with `lands` Mountains untapped in her precombat main phase holding
-- priority, TWO Zirdas outside the game, and `chosen` saying whether CR 103.2b's
-- reveal named it. bob is seated and has neither.
--
-- TWO copies, which CR 100.4a allows and which is what makes CR 116.2g's
-- once-per-game clause observable at all: with one copy the pool guard in
-- Companion.canTake refuses the second action whatever the flag says, so a board
-- holding one cannot tell the two conjuncts apart.
--
-- Hand-built rather than played on from `setup` above, because CR 116.2g's window
-- is a main phase with an empty stack and a real setup ends before the first
-- turn (CR 103.8).
actionBoard :: Printing.Printing -> Printing.Printing -> Bool -> Int -> (PrintingId.PrintingId, GameState.GameState)
actionBoard mountain zirda chosen lands =
  let gs0 = S.landsInPlay mountain lands
      (zirdaId, gs1) = Game.intern zirda gs0
      stock p =
        p
          { Player.outsideTheGame = Map.singleton zirdaId 2,
            Player.companion = if chosen then Just (OutsideCard.InPool zirdaId) else Nothing
          }
   in ( zirdaId,
        gs1
          { GameState.players = Map.adjust stock S.alice (GameState.players gs1),
            GameState.turn =
              (GameState.turn gs1)
                { TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

specialAction :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
specialAction s registry = Spec.describe s "CR 116.2g the special action" $ do
  -- CR 116.2g's four clauses, one board apiece and each differing from the
  -- offered board in exactly one thing: no companion chosen, the wrong phase, one
  -- Mountain short of {3}.
  Spec.it s "is offered only to a player who chose one, at sorcery speed, who can pay {3}" $ do
    mountain <- S.printingOf s registry "Mountain"
    zirda <- S.printingOf s registry "Zirda, the Dawnwaker"
    let (_, offered) = actionBoard mountain zirda True 3
        (_, unchosen) = actionBoard mountain zirda False 3
        (_, poor) = actionBoard mountain zirda True 2
        upkeep =
          offered
            { GameState.turn =
                (GameState.turn offered)
                  { TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep
                  }
            }
        opponents =
          offered
            { GameState.turn =
                (GameState.turn offered)
                  { TurnRegisters.activePlayer = S.bob
                  }
            }
    Spec.assertBool s (List.elem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice offered)) "CR 116.2g: three Mountains and a chosen companion"
    Spec.assertBool s (List.notElem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice unchosen)) "CR 103.2b: nobody who revealed nothing may take it"
    Spec.assertBool s (List.notElem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice poor)) "CR 116.2g: two Mountains do not pay {3}"
    Spec.assertBool s (List.notElem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice upkeep)) "CR 116.2g: nor in an upkeep step"
    Spec.assertBool s (List.notElem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice opponents)) "CR 116.2g: nor on an opponent's turn"

  -- CR 116.2g / 702.139a: "put that card from outside the game into their hand".
  -- The HAND, which is the assertion this unit exists to prove -- not the
  -- battlefield, not the library, not exile.
  --
  -- CR 702.139c is the second half: the pool is spent, so the card is in the game
  -- for good, and CR 116.2g's once-per-game clause is what the third assertion
  -- reads.
  Spec.it s "CR 702.139a paying {3} puts the companion into its owner's hand, once" $ do
    mountain <- S.printingOf s registry "Mountain"
    zirda <- S.printingOf s registry "Zirda, the Dawnwaker"
    -- SIX Mountains, where the offer case above needs three: the second attempt
    -- has to be able to pay {3} again, or the cost gate refuses it and CR 116.2g's
    -- once-per-game clause is the conjunct no assertion reaches.
    let (zirdaId, offered) = actionBoard mountain zirda True 6
        after = S.runPure S.identityAnswer offered (Companion.take S.manaPerformer S.alice)
        again = S.runPure S.identityAnswer after (Companion.take S.manaPerformer S.alice)
        named oid gs = fmap S.nameOf (Game.cardOf oid gs) == Just (CardName.MkCardName (Text.pack "Zirda, the Dawnwaker"))
        inHand gs = filter (\x -> named x gs) (Game.zoneMembers Zone.Hand S.alice gs)
        poolOf gs = Map.findWithDefault 0 zirdaId (maybe Map.empty Player.outsideTheGame (Map.lookup S.alice (GameState.players gs)))
    Spec.assertEqWith s "CR 116.2g: the companion is in alice's HAND" (length (inHand after)) 1
    Spec.assertEqWith s "CR 702.139c: and one copy is out of the pool, so it is in the game for good" (poolOf after) 1
    Spec.assertEqWith s "CR 116.2g: a second attempt puts nothing else in the hand" (length (inHand again)) 1
    Spec.assertBool s (List.notElem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice after)) "CR 116.2g: and the action is not offered a second time"
    Spec.assertEqWith s "CR 116.2g: which is the flag, read directly" (fmap Player.companionTaken (Map.lookup S.alice (GameState.players after))) (Just True)

-- `actionBoard` turned into a Commander game: Shimatsu designated as alice's
-- commander through Setup.createDeck, and the two Zirdas put back in her pool,
-- which createDeck refilled from the deck's empty sideboard.
commandedBoard :: [Printing.Printing] -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
commandedBoard commanders zirdaId gs =
  let built = S.runPure S.identityAnswer gs (Setup.createDeck S.alice ((Deck.fromCards Map.empty) {Deck.commander = Map.fromList (fmap (\c -> (c, 1)) commanders)}))
      restock p = p {Player.outsideTheGame = Map.singleton zirdaId 2}
   in built {GameState.players = Map.adjust restock S.alice (GameState.players built)}

commanderGame :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
commanderGame s registry = Spec.describe s "CR 903.11a a Commander game" $ do
  -- CR 702.139d / 903.11a, the whole of CR 103 run for real: Zirda as commander
  -- and a second Zirda as companion. The reveal stands; the {3} action does not
  -- bring in a card named like one in her starting deck. The control is the
  -- same deck with no commander.
  Spec.it s "CR 903.11a a second Zirda is revealed beside a Zirda commander, and not taken" $ do
    (zirda, aliceDeck, _) <- decks s registry
    mountain <- S.printingOf s registry "Mountain"
    let ready deck =
          let built = setup revealingAnswer deck aliceDeck
              withLands = List.foldl' (\g _ -> snd (S.addPermanent mountain S.alice g)) built [1 :: Int, 2, 3]
           in withLands
                { GameState.turn =
                    (GameState.turn withLands)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
        commanded = ready (aliceDeck {Deck.commander = Map.singleton zirda 1})
        plain = ready aliceDeck
    Spec.assertBool s (Maybe.isJust (companionOf S.alice commanded)) "CR 103.2b: she reveals the companion"
    Spec.assertBool s (List.notElem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice commanded)) "CR 903.11a: but may not take it"
    Spec.assertBool s (List.elem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice plain)) "with no commander she may"

  -- CR 903.11a's two name limbs apart. "Owns in the current game": a Zirda in
  -- her hand that was never in her starting deck bars the action, and only in a
  -- Commander game.
  Spec.it s "CR 903.11a a Zirda she owns in the game bars the companion" $ do
    mountain <- S.printingOf s registry "Mountain"
    zirda <- S.printingOf s registry "Zirda, the Dawnwaker"
    aurelia <- S.printingOf s registry "Aurelia, the Warleader"
    let (zirdaId, plain) = actionBoard mountain zirda True 3
        commanded = commandedBoard [aurelia] zirdaId plain
        holding = snd . S.addHandCard zirda S.alice
        offeredOn gs = List.elem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice gs)
    Spec.assertBool s (offeredOn commanded) "CR 702.139d: a Commander game offers the action"
    Spec.assertBool s (not (offeredOn (holding commanded))) "CR 903.11a: not with a Zirda in her hand"
    Spec.assertBool s (offeredOn (holding plain)) "CR 903.11: outside a Commander game the Zirda in hand is no bar"

  -- "Had in their starting deck": a Zirda recorded there and owned nowhere in
  -- the game bars it too.
  Spec.it s "CR 903.11a a Zirda in her starting deck bars the companion" $ do
    mountain <- S.printingOf s registry "Mountain"
    zirda <- S.printingOf s registry "Zirda, the Dawnwaker"
    aurelia <- S.printingOf s registry "Aurelia, the Warleader"
    let (zirdaId, plain) = actionBoard mountain zirda True 3
        commanded = commandedBoard [aurelia] zirdaId plain
        stamp p = p {Player.startingDeck = Map.insert zirdaId 1 (Player.startingDeck p)}
        stamped = commanded {GameState.players = Map.adjust stamp S.alice (GameState.players commanded)}
    Spec.assertBool s (List.notElem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice stamped)) "CR 903.11a: a Zirda in her starting deck bars it"

  -- The colour-identity limb: Zirda is red and white. Shimatsu's red alone bars
  -- her, and so does Rograkh's; Aurelia's red and white admit her, and so do
  -- Rograkh and Sidar Kondo together (CR 702.124c).
  Spec.it s "CR 903.11a a companion outside her commanders' colour identity is not taken" $ do
    mountain <- S.printingOf s registry "Mountain"
    zirda <- S.printingOf s registry "Zirda, the Dawnwaker"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    aurelia <- S.printingOf s registry "Aurelia, the Warleader"
    rograkh <- S.printingOf s registry "Rograkh, Son of Rohgahh"
    sidar <- S.printingOf s registry "Sidar Kondo of Jamuraa"
    let (zirdaId, plain) = actionBoard mountain zirda True 3
        offeredUnder commanders = List.elem Action.Type.PutCompanionIntoHand (Action.legalActions S.alice (commandedBoard commanders zirdaId plain))
    Spec.assertBool s (not (offeredUnder [shimatsu])) "CR 903.11a: not under a mono-red commander"
    Spec.assertBool s (offeredUnder [aurelia]) "CR 903.4: a red and white commander admits her"
    Spec.assertBool s (not (offeredUnder [rograkh])) "CR 903.4: Rograkh's colour indicator is red alone"
    Spec.assertBool s (offeredUnder [rograkh, sidar]) "CR 702.124c: with Sidar Kondo the pair's identity covers her"
