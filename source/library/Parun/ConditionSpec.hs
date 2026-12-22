{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Condition, Parun.Types.Condition and Parun.Types.Comparison,
-- including what Condition.holds makes of Parun.Engine.Quantity's IsMonarch,
-- EnteredThisTurn, EnteredFrom, WasCastFrom, WasToken, WasBlocking,
-- DamageDealtThisTurn, WasBlockedThisTurn and TimesHappened.
module Parun.ConditionSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Count every battlefield object; the stub view decides how many match.
everyPermanent :: Count.Type.Count Quantity.Type.Quantity
everyPermanent =
  Count.Type.MkCount
    (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
    (Filter.Type.And [])
    Aggregation.Members

-- n Swamps on the battlefield, and a ViewOf (via S.stubView, Parun.Support's
-- second consumer per Task 3) describing each of them.
boardOf :: Printing.Printing -> Integer -> (Count.ViewOf, GameState.GameState)
boardOf swamp n =
  let gs0 = Setup.emptyGame S.bothPlayers
      step (ids, g) _ =
        let (oid, g2) = S.addPermanent swamp S.alice g
         in (ids <> [oid], g2)
      (oids, gs) = Foldable.foldl' step ([], gs0) [1 .. n]
      table = fmap (\oid -> (oid, Set.empty, Set.singleton Subtype.Swamp, Just S.alice)) oids
   in (S.stubView table, gs)

context :: Filter.Context
context = Filter.contextFor Teams.none (Just S.alice) (Just (ObjectId.MkObjectId 0))

check :: Printing.Printing -> Integer -> Comparison.Comparison -> Integer -> Bool
check swamp n comparison threshold =
  let (viewOf, gs) = boardOf swamp n
   in Condition.holds
        viewOf
        context
        gs
        (ObjectId.MkObjectId 0)
        (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Count everyPermanent) comparison (Quantity.Type.Literal threshold)))

-- Pins the trigger's target to one card by FILTERING the offered set, takes CR
-- 608.2g's "may", and attacks bob with everything otherwise.
--
-- The target is filtered rather than built, so CR 608.2b's re-read at resolution
-- cannot drop it, and it is pinned by identity rather than searched for: an
-- answerer picking whatever was legal would find the same card again after a
-- mutation.
stealing :: ObjectId.ObjectId -> Prompt.Prompt r -> r
stealing wanted p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, legal) -> Set.filter ((== Just wanted) . Recipient.objectOf) legal) sets
  Prompt.OfferedCast {} -> OptionalDecision.Exercises
  _ -> S.attackTo S.bob p

-- CR 601.2a's caster and CR 400.3's zone owner on DIFFERENT seats: the board
-- Parun.Engine.Quantity's WasCastFrom arm needed and parun could not build until
-- Tinybones, the Pickpocket landed. alice's Tinybones deals combat damage to bob
-- and casts an Archfiend's Vessel out of BOB's graveyard, so the spell's caster
-- is alice and the graveyard -- and by CR 400.3 the card -- is bob's.
--
-- TWO READERS ON ONE BOARD, answering opposite ways off that one cast:
--
--   * Breathless Knight's "you cast it from A graveyard" is caster You over
--     PlayerRef.Relative AnyPlayer's graveyards, and it holds -- the Knight takes its
--     +1/+1 counter.
--   * The Vessel's own "you cast it from YOUR graveyard" is caster You over your
--     own graveyard, and it does not -- no Demon token.
--
-- One reference could not have told them apart: naming alice it would have made
-- both false, naming the table both true, and the pair is what makes a fix that
-- merely widens the reference visible. The EnteredFrom disjunct each card carries
-- beside its WasCastFrom one is false either way: a permanent spell enters the
-- battlefield out of the STACK (CR 608.3), not out of any graveyard.
foreignGraveyardCastSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
foreignGraveyardCastSpec s registry =
  Spec.describe s "ForeignGraveyardCast"
    . Spec.it s "CR 601.2a a creature cast out of ANOTHER player's graveyard grows the Knight"
    $ do
      swamp <- S.printingOf s registry "Swamp"
      tinybones <- S.printingOf s registry "Tinybones, the Pickpocket"
      knight <- S.printingOf s registry "Breathless Knight"
      vessel <- S.printingOf s registry "Archfiend's Vessel"
      amalgam <- S.printingOf s registry "Prized Amalgam"
      let (combat, mine, _) = S.combatBoardOf [tinybones, knight] []
          (stolen, staged) = S.addGraveyardCard vessel S.bob (S.landsFor swamp S.alice 2 combat)
          after = S.runCombat (stealing stolen) (snd (S.addGraveyardCard amalgam S.bob staged))
          vessels owner =
            filter
              (\oid -> S.soleFaceName oid after == S.printingName vessel && fmap Object.owner (Map.lookup oid (GameState.objects after)) == Just owner)
              (Set.toList (GameState.battlefield after))
      case mine of
        [_, knightId] -> do
          Spec.assertEqWith s "CR 603.4 the Knight grew, so it read the cast out of bob's graveyard" (Projection.powerOf knightId after, Projection.toughnessOf knightId after) (Just 3, Just 3)
          -- The same cast, read by the card whose clause names ONE graveyard.
          -- Without this a fix that widened the reference instead of splitting it
          -- would pass the assertion above.
          Spec.assertEqWith s "CR 603.4 and the Vessel's own YOUR graveyard clause was false, so no Demon" (Foldable.length (S.tokensOf after)) 0
          -- CR 601.2a's CASTER, on the one board where it comes apart from the
          -- zone's owner. bob's own Prized Amalgam reads "you cast it from your
          -- graveyard" -- his graveyard, and the card was cast out of it, but by
          -- ALICE. Its other two conjuncts both hold, which leaves the caster the
          -- only one that can answer no, and its delayed ability is what an
          -- answer of yes would have armed.
          Spec.assertEqWith s "CR 601.2a bob did not cast it, so his Amalgam armed nothing" (Seq.length (StoredEffects.delayedTriggers (GameState.stored after))) 0
          -- The board, recorded after the behaviour: the cast really happened and
          -- really was out of a pile that is not alice's, so the negatives above
          -- are the clauses' answers rather than a cast that never took place.
          case vessels S.bob of
            [taken] -> Spec.assertEqWith s "CR 400.3 the Vessel bob owns is alice's permanent" (Projection.controllerOf taken after) (Just S.alice)
            other -> Spec.assertFailure s ("expected exactly one Vessel bob owns on the battlefield, got " <> show (Foldable.length other))
        other -> Spec.assertFailure s ("expected alice's two creatures, got " <> show (Foldable.length other))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Condition" $ do
  Spec.describe s "Exactly" $ do
    Spec.it s "CR 603.8 holds when the count equals the threshold" $ do
      swamp <- S.printingOf s registry "Swamp"
      Spec.assertBool s (check swamp 0 Comparison.Exactly 0) "0 == 0"

    Spec.it s "CR 603.8 fails when the count differs" $ do
      swamp <- S.printingOf s registry "Swamp"
      Spec.assertBool s (not (check swamp 1 Comparison.Exactly 0)) "1 /= 0"

  Spec.describe s "AtLeast" $ do
    Spec.it s "holds at the threshold" $ do
      swamp <- S.printingOf s registry "Swamp"
      Spec.assertBool s (check swamp 3 Comparison.AtLeast 3) "3 >= 3"

    Spec.it s "fails below the threshold" $ do
      swamp <- S.printingOf s registry "Swamp"
      Spec.assertBool s (not (check swamp 2 Comparison.AtLeast 3)) "2 < 3"

  Spec.describe s "AtMost" $ do
    Spec.it s "holds below the threshold" $ do
      swamp <- S.printingOf s registry "Swamp"
      Spec.assertBool s (check swamp 0 Comparison.AtMost 1) "0 <= 1"

    Spec.it s "holds at the threshold" $ do
      swamp <- S.printingOf s registry "Swamp"
      Spec.assertBool s (check swamp 1 Comparison.AtMost 1) "1 <= 1"

    Spec.it s "fails above the threshold" $ do
      swamp <- S.printingOf s registry "Swamp"
      Spec.assertBool s (not (check swamp 2 Comparison.AtMost 1)) "2 > 1"

  Spec.describe s "an undeterminable side is false, never true" $ do
    Spec.it s "when the MEASURED side cannot be evaluated" $ do
      -- Relative with no perspective: Count.evaluate is Nothing, and a
      -- total holds must collapse that to False (CR 611.2b's conservative
      -- reading), not to a vacuous True.
      swamp <- S.printingOf s registry "Swamp"
      let (viewOf, gs) = boardOf swamp 0
          count =
            Count.Type.MkCount
              (Scope.InZone (InZone.MkInZone Zone.Hand (PlayerRef.Relative PlayerRelation.You)))
              (Filter.Type.And [])
              Aggregation.Members
      Spec.assertBool
        s
        ( not $
            Condition.holds
              viewOf
              (Filter.contextFor Teams.none Nothing Nothing)
              gs
              (ObjectId.MkObjectId 0)
              (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Count count) Comparison.Exactly (Quantity.Type.Literal 0)))
        )
        "false"

    Spec.it s "when the THRESHOLD side cannot be evaluated" $ do
      -- Quantity.Type.InSlot Binding.variableX with no binding on the object:
      -- same collapse.
      swamp <- S.printingOf s registry "Swamp"
      let (viewOf, gs) = boardOf swamp 0
      Spec.assertBool
        s
        ( not $
            Condition.holds
              viewOf
              context
              gs
              (ObjectId.MkObjectId 0)
              (Condition.Type.Compares (Compares.MkCompares (Quantity.Type.Count everyPermanent) Comparison.Exactly (Quantity.Type.InSlot Binding.variableX)))
        )
        "false"

  foreignGraveyardCastSpec s registry
  ashlingSpec s registry
  rumorGathererSpec s registry
  omnathSpec s registry
  necrobloomSpec s registry
  guidingSpiritSpec s registry

-- CR 608.2n / 608.2i: how many times an ACTIVATED ability has resolved this
-- turn, which Quantity.TimesHappened folds off
-- GameEvent.ActivatedAbilityResolved.
--
-- Ashling the Pilgrim ({1}{R} Legendary Creature -- Elemental Shaman 1/1,
-- "{1}{R}: Put a +1/+1 counter on Ashling. If this is the third time this
-- ability has resolved this turn, remove all +1/+1 counters from Ashling, and it
-- deals that much damage to each creature and each player.") is the fixture:
-- the clause is a printed "if" over CR 602.2a's "this ability", read through
-- Binding.thisAbility. rumorGathererSpec and omnathSpec below are the triggered
-- twin.
--
-- THE BOARD SHAPE that makes the cases discriminating. bob's Blind-Spot Giant is
-- 4/3 and his Palace Guard 1/4, so 3 damage takes exactly one of them and the
-- survivor is the proof the amount was 3 rather than "enough" -- and Ashling
-- itself is 1/1 once its counters come off, so it dies to its own sweep, which is
-- what CR 608.2c's printed order means and a damage-before-removal reading would
-- not show. alice holds SIX Mountains, two per activation, so the third
-- activation in the reset case below is paid for out of what turn one left.
--
-- Asserted on the BOARD rather than on the log: the counts, the life totals and
-- who is left standing are what the card prints.
ashlingSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
ashlingSpec s registry = Spec.describe s "Ashling the Pilgrim (CR 608.2n)" $ do
  let giantName = CardName.MkCardName (Text.pack "Blind-Spot Giant")
      guardName = CardName.MkCardName (Text.pack "Palace Guard")
      ashlingName = CardName.MkCardName (Text.pack "Ashling the Pilgrim")
      -- alice's Ashling and six untapped Mountains against bob's two creatures.
      setUp = do
        ashling <- S.printingOf s registry "Ashling the Pilgrim"
        mountain <- S.printingOf s registry "Mountain"
        giant <- S.printingOf s registry "Blind-Spot Giant"
        guard_ <- S.printingOf s registry "Palace Guard"
        let (ashlingId, withAshling) = S.addPermanent ashling S.alice (S.landsInPlay mountain 6)
            (_, withGiant) = S.addPermanent giant S.bob withAshling
            (_, withGuard) = S.addPermanent guard_ S.bob withGiant
        pure (ashlingId, withGuard)
  Spec.it s "CR 608.2n the third resolution this turn removes the counters and deals that much damage" $ do
    (ashlingId, board) <- setUp
    case Maybe.listToMaybe (Projection.abilitiesOf ashlingId board) of
      Nothing -> Spec.assertFailure s "Ashling the Pilgrim should declare one activated ability"
      Just pump -> do
        let after = Foldable.foldl' (\gs _ -> activateAshling ashlingId pump gs) board [1 .. (3 :: Int)]
        Spec.assertEqWith s "CR 608.2n the 4/3 Blind-Spot Giant was dealt the 3 damage of the three counters removed" (S.countOnBattlefieldByName giantName S.bob after) 0
        Spec.assertEqWith s "and the 1/4 Palace Guard survived it, so the amount was 3 rather than lethal to everything" (S.countOnBattlefieldByName guardName S.bob after) 1
        Spec.assertEqWith s "CR 608.2c the counters came off first, so Ashling met its own 3 damage as a 1/1" (S.countOnBattlefieldByName ashlingName S.alice after) 0
        Spec.assertEqWith s "and each player was dealt 3" (S.lifeOf S.bob after) (Just 17)
        Spec.assertEqWith s "alice included, the sweep naming each player and not each opponent" (S.lifeOf S.alice after) (Just 17)

-- One activation of Ashling's ability by alice, resolved and settled. alice is
-- given priority because a board does not imply a window (S.priorityGame's
-- sentence), and the mana comes off her untapped Mountains.
activateAshling :: ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> GameState.GameState
activateAshling ashlingId pump gs =
  let activated =
        S.runPure
          S.identityAnswer
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
          (Activate.activateAbility S.alice ashlingId pump)
   in snd (Engine.runGamePure S.identityAnswer activated (Stack.resolveTop >> Engine.settleForPriority))

-- CR 608.2n / 603.3: the same count on a TRIGGERED ability, read through the
-- thisAbility slot Parun.Engine.Engine.placeBorne stamps and filed by
-- GameEvent.TriggeredAbilityResolved.
--
-- Rumor Gatherer ({1}{W}{W} Creature -- Elf Wizard 2/1, "Alliance -- Whenever
-- another creature you control enters, scry 1. If this is the second time this
-- ability has resolved this turn, draw a card instead.", Oracle text verified
-- Scryfall 2026-09-27). Three Goblin Pikers enter from alice's hand one at a
-- time, each trigger resolving before the next enters. The hand and the scry
-- log part company on each resolution: the first and third scry and draw
-- nothing, the second draws and does not scry -- so an engine that counted
-- nothing, or counted every trigger as the first, leaves a readable wrong board.
rumorGathererSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
rumorGathererSpec s registry = Spec.describe s "Rumor Gatherer (CR 608.2n)"
  . Spec.it s "CR 608.2n the second resolution this turn draws instead of scrying, and the first and third scry"
  $ do
    gatherer <- S.printingOf s registry "Rumor Gatherer"
    piker <- S.printingOf s registry "Goblin Piker"
    plains <- S.printingOf s registry "Plains"
    let (_, withGatherer) = S.addPermanent gatherer S.alice (Setup.emptyGame S.bothPlayers)
        stocked = Foldable.foldl' (\g _ -> snd (S.addLibraryCard plains S.alice g)) withGatherer [1 .. (5 :: Int)]
        (first, g1) = S.addHandCard piker S.alice stocked
        (second, g2) = S.addHandCard piker S.alice g1
        (third, board) = S.addHandCard piker S.alice g2
        once = enterFromHand first board
        twice = enterFromHand second once
        thrice = enterFromHand third twice
    Spec.assertEqWith s "CR 608.2n the second resolution drew a card, so alice still holds two cards after putting a second one down" (S.handSize S.alice twice) 2
    Spec.assertEqWith s "and it scried nothing, the draw being instead of the scry" (scriesBy S.alice twice) 1
    Spec.assertEqWith s "the third resolution scried again" (scriesBy S.alice thrice) 2
    Spec.assertEqWith s "and drew nothing" (S.handSize S.alice thrice) 1
    Spec.assertEqWith s "the first resolution scried" (scriesBy S.alice once) 1
    Spec.assertEqWith s "and drew nothing" (S.handSize S.alice once) 2

-- Omnath, Locus of Creation ({R}{G}{W}{U} Legendary Creature -- Elemental 4/4,
-- "When Omnath enters, draw a card." and "Landfall -- Whenever a land you
-- control enters, you gain 4 life if this is the first time this ability has
-- resolved this turn. If it's the second time, add {R}{G}{W}{U}. If it's the
-- third time, Omnath deals 4 damage to each opponent and each planeswalker you
-- don't control.", Oracle text verified Scryfall 2026-09-27). Four Forests enter
-- from alice's hand in turn: each of the first three resolutions does one thing
-- and only that, and the fourth does nothing. Ajani Steadfast under each seat
-- tells "you don't control" from "each planeswalker".
omnathSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
omnathSpec s registry = Spec.describe s "Omnath, Locus of Creation (CR 608.2n)"
  . Spec.it s "CR 608.2n each landfall resolution this turn does what its count names"
  $ do
    omnath <- S.printingOf s registry "Omnath, Locus of Creation"
    forest <- S.printingOf s registry "Forest"
    ajani <- S.printingOf s registry "Ajani Steadfast"
    let (_, withOmnath) = S.addPermanent omnath S.alice (Setup.emptyGame S.bothPlayers)
        (bobsAjani, withBobs) = S.addPermanent ajani S.bob withOmnath
        (alicesAjani, withAlices) = S.addPermanent ajani S.alice withBobs
        loyal = S.addCounter CounterKind.Loyalty 6 alicesAjani (S.addCounter CounterKind.Loyalty 9 bobsAjani withAlices)
        (lands, board) = Foldable.foldl' (\(acc, g) _ -> let (oid, g') = S.addHandCard forest S.alice g in (acc <> [oid], g')) ([], loyal) [1 .. (4 :: Int)]
        steps = drop 1 (List.scanl (flip enterFromHand) board lands)
        poolSize pid gs = maybe 0 (Foldable.length . Mana.Type.unwrap) (Map.lookup pid (GameState.manaPool gs))
    case steps of
      [once, twice, thrice, fourth] -> do
        Spec.assertEqWith s "CR 608.2n the third resolution dealt bob 4" (S.lifeOf S.bob thrice) (Just 16)
        Spec.assertEqWith s "and 4 to the planeswalker alice does not control" (S.counterOf CounterKind.Loyalty bobsAjani thrice) 5
        Spec.assertEqWith s "and none to the one she does" (S.counterOf CounterKind.Loyalty alicesAjani thrice) 6
        Spec.assertEqWith s "the second resolution added {R}{G}{W}{U} and gained nothing" (poolSize S.alice twice, S.lifeOf S.alice twice) (4, Just 24)
        Spec.assertEqWith s "the first resolution gained 4 and added nothing" (poolSize S.alice once, S.lifeOf S.alice once) (0, Just 24)
        Spec.assertEqWith s "the fourth resolution did nothing at all" (S.lifeOf S.alice fourth, S.lifeOf S.bob fourth, poolSize S.alice fourth) (Just 24, Just 16, 4)
      _ -> Spec.assertFailure s "four Forests should have entered"

-- CR 201.2b through a condition: The Necrobloom ({1}{W}{B}{G} Legendary
-- Creature -- Plant 2/7, "Landfall -- Whenever a land you control enters,
-- create a 0/1 green Plant creature token. If you control seven or more lands
-- with different names, create a 2/2 black Zombie creature token instead.",
-- Oracle text verified Scryfall 2026-09-30). alice controls six lands with six
-- names; a pair of boards differing only in the seventh land to enter -- a
-- Snow-Covered Forest, a seventh name, or a second Forest, seven lands with six
-- names.
necrobloomSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
necrobloomSpec s registry = Spec.describe s "The Necrobloom (CR 201.2b)"
  . Spec.it s "CR 201.2b seven lands make a Zombie only when they have seven names"
  $ do
    bloom <- S.printingOf s registry "The Necrobloom"
    lands <- traverse (S.printingOf s registry) ["Plains", "Island", "Swamp", "Mountain", "Forest", "Evolving Wilds"]
    forest <- S.printingOf s registry "Forest"
    snowy <- S.printingOf s registry "Snow-Covered Forest"
    let (_, withBloom) = S.addPermanent bloom S.alice (Setup.emptyGame S.bothPlayers)
        board = Foldable.foldl' (\g land -> snd (S.addPermanent land S.alice g)) withBloom lands
        tokens land =
          let (oid, g) = S.addHandCard land S.alice board
              after = enterFromHand oid g
              count name = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack name)) S.alice after
           in (count "Zombie Token", count "Plant Token")
    Spec.assertEqWith s "CR 201.2b a seventh name makes a Zombie and no Plant" (tokens snowy) (1, 0)
    Spec.assertEqWith s "CR 201.2b a second Forest leaves six names, so a Plant" (tokens forest) (0, 1)

-- CR 603.2 / 603.3: one card alice holds is put onto the battlefield, the
-- abilities it triggers are placed at the next settle, and the top one resolves.
enterFromHand :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
enterFromHand oid gs =
  S.runPure
    S.identityAnswer
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.priority = Just S.alice
            }
      }
    (Event.changeZone Settle.none oid Zone.Battlefield >> Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)

-- How many times a player has scried this turn (CR 701.22b's scry event).
scriesBy :: PlayerId.PlayerId -> GameState.GameState -> Int
scriesBy pid gs =
  Foldable.length
    ( do
        GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.Scry p _ _) <- fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events (GameState.turn gs)))
        Monad.guard (p == pid)
        pure ()
    )

-- CR 404.1 read from inside a CONDITION: Scope.InPosition, which names ONE
-- position in a graveyard so that a Filter over it TESTS that card rather than
-- sweeping the pile.
--
-- Guiding Spirit {1}{W}{U} Creature -- Angel Spirit 1/2 -- "Flying. {T}: If the
-- top card of target player's graveyard is a creature card, put that card on top
-- of that player's library." (name, cost, type line, power, toughness and Oracle
-- text checked against api.scryfall.com, 2026-09-21). The flying is inert here;
-- the one activated ability is what these assertions read.
--
-- The board is built so that the readings of the clause are told apart, since a
-- board that cannot distinguish them proves nothing:
--
--   * THE TOP CARD versus ANY card. bob's graveyard is stocked with a creature
--     card UNDER a noncreature one in the second case, so a Count over the whole
--     zone filtered to creature cards holds where this one must not -- and the
--     effect would then move the noncreature card, which nothing about the
--     printed sentence permits.
--   * THE TOP CARD versus the OLDEST. A graveyard's top is its LAST member (CR
--     404.1), so each pile is asserted in its stored order and the card that
--     moved is named.
--   * TARGET PLAYER'S versus YOUR own. alice's own graveyard is topped by a
--     creature card and must be untouched -- Soldevi Digger's self-scoped read
--     of the same position is what this one is not.
--   * The TOP of the library versus its bottom. bob's library already holds a
--     card, so the two ends are different positions.
guidingSpiritSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
guidingSpiritSpec s registry =
  let -- alice's Guiding Spirit, settled so CR 302.6 leaves its {T} payable, with
      -- `buried` OLDEST FIRST in bob's graveyard (S.addGraveyardCard puts each
      -- on top, so the last name given is the top card). bob's library holds one
      -- Benalish Hero and alice's graveyard one Hill Giant, a creature card on
      -- top of a graveyard the ability never names.
      board buried = do
        spirit <- S.printingOf s registry "Guiding Spirit"
        giant <- S.printingOf s registry "Hill Giant"
        hero <- S.printingOf s registry "Benalish Hero"
        stocked <- traverse (S.printingOf s registry) buried
        let (spiritId, g1) = S.addPermanent spirit S.alice (Setup.emptyGame S.bothPlayers)
            g2 = Foldable.foldl' (\g p -> snd (S.addGraveyardCard p S.bob g)) g1 stocked
            g3 = snd (S.addGraveyardCard giant S.alice g2)
            g4 = snd (S.addLibraryCard hero S.bob g3)
        pure
          ( spirit,
            spiritId,
            g4
              { GameState.turn =
                  (GameState.turn g4)
                    { TurnRegisters.priority = Just S.alice
                    }
              }
          )
      named = CardName.MkCardName . Text.pack
      -- Both piles in their own stored order: a graveyard reads OLDEST FIRST (CR
      -- 404.1's arrival end is the last member) and a library TOP FIRST, which is
      -- why an arriving card is expected at opposite ends of the two lists.
      pilesOf pid gs = (zoneNames Zone.Graveyard pid gs, zoneNames Zone.Library pid gs)
      -- One activation of the Spirit's ability by alice, aimed at bob, resolved.
      activate spirit spiritId gs = case Maybe.listToMaybe (Face.activatedAbilities (S.combinedFace spirit)) of
        Nothing -> Nothing
        Just ability ->
          let activated = snd (Engine.runGamePure (aimAtPlayer S.bob) gs (Activate.activateAbility S.alice spiritId ability))
           in Just (snd (Engine.runGamePure (aimAtPlayer S.bob) activated Stack.resolveTop))
   in Spec.describe s "Guiding Spirit (CR 404.1)" $ do
        Spec.it s "CR 404.1 a creature card on top of the targeted graveyard goes on top of that player's library" $ do
          (spirit, spiritId, before) <- board ["Forest", "Goblin Piker"]
          case activate spirit spiritId before of
            Nothing -> Spec.assertFailure s "Guiding Spirit should print exactly one activated ability"
            Just after -> do
              Spec.assertEqWith
                s
                "the fixture really buried the Goblin Piker last, on top of the Forest"
                (fst (pilesOf S.bob before))
                [named "Forest", named "Goblin Piker"]
              Spec.assertEqWith
                s
                "the Goblin Piker is on top of bob's library, above the Benalish Hero, and the Forest is left behind"
                (pilesOf S.bob after)
                ([named "Forest"], [named "Goblin Piker", named "Benalish Hero"])
              Spec.assertEqWith
                s
                "alice's own graveyard is untouched, so the reference is the TARGETED player's rather than her own"
                (pilesOf S.alice after)
                ([named "Hill Giant"], [])
        -- THE discriminating case, and the one a Count over the whole graveyard
        -- gets wrong: a creature card is in the pile but is not on top, so the
        -- printed "if" is false and nothing moves.
        Spec.it s "CR 404.1 a creature card UNDER the top card does not satisfy the condition" $ do
          (spirit, spiritId, before) <- board ["Goblin Piker", "Forest"]
          case activate spirit spiritId before of
            Nothing -> Spec.assertFailure s "Guiding Spirit should print exactly one activated ability"
            Just after -> do
              Spec.assertEqWith
                s
                "the fixture really buried the Forest last, on top of the Goblin Piker"
                (fst (pilesOf S.bob before))
                [named "Goblin Piker", named "Forest"]
              Spec.assertEqWith
                s
                "both cards are still in bob's graveyard and his library still holds only the Benalish Hero"
                (pilesOf S.bob after)
                ([named "Goblin Piker", named "Forest"], [named "Benalish Hero"])
              Spec.assertEqWith
                s
                "the Spirit is alice's one permanent and it is tapped, so the ability was activated and resolved and the CONDITION is what stopped the move"
                (S.tappedCount S.alice after)
                1
        -- CR 404.1's empty pile has no top card, so the count is 0 and the clause
        -- is skipped -- the same answer as the case above by a different road.
        Spec.it s "CR 404.1 an empty graveyard has no top card, so nothing moves" $ do
          (spirit, spiritId, before) <- board []
          case activate spirit spiritId before of
            Nothing -> Spec.assertFailure s "Guiding Spirit should print exactly one activated ability"
            Just after ->
              Spec.assertEqWith
                s
                "bob's graveyard is still empty and his library is untouched"
                (pilesOf S.bob after)
                ([], [named "Benalish Hero"])

-- A zone's members as names, in the zone's own STORED order -- the sorted
-- readings elsewhere would hide which end of a graveyard or a library a card is
-- at, which is the whole question here.
zoneNames :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
zoneNames zone pid gs = Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs)

-- Answers every target slot with that player. Guiding Spirit's one slot is
-- Pool.Players, so this is the whole announcement.
aimAtPlayer :: PlayerId.PlayerId -> Prompt.Prompt r -> r
aimAtPlayer who p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer who))) sets
  _ -> S.identityAnswer p
