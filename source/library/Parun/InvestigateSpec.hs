{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Resolve over investigate (CR 701.16a), suspect (CR 701.60), the
-- token-making effects around them, the effects that reveal or cast at random,
-- and CR 608.2g's offers to cast. The machinery is Parun.ResolveSpec.
module Parun.InvestigateSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- The names of the cards in one player's copy of a zone, in that zone's order.
-- Named rather than compared by id because CR 400.7 mints a new object on every
-- move, so an id taken before a zone change never matches the one after it.
namesIn :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [Maybe CardName.CardName]
namesIn zone pid gs = fmap (\oid -> fmap S.nameOf (Game.cardOf oid gs)) (Game.zoneMembers zone pid gs)

-- CR 701.60, proved by Person of Interest {3}{R} Creature -- Human Rogue 2/2,
-- "When this creature enters, suspect it. Create a 2/2 white and blue Detective
-- creature token."
--
-- The Detective is what makes every case below a PAIR on one board: it is
-- alice's (or bob's) other creature, created by the same resolution, and the only
-- thing that differs between the two is the designation. A fixture that read the
-- card wrong, or a menace grant aimed at the wrong object, fails the second half
-- of each assertion rather than passing for a board-shaped reason.
--
-- CR 701.60c has two halves in two different subsystems, so both are asserted at
-- gameplay level: menace goes through Parun.Engine.Projection's layer-6 grant and
-- is read by a block declaration, "can't block" goes through
-- Parun.Engine.CombatRestriction and is read by another.
personOfInterestSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
personOfInterestSpec s registry = Spec.describe s "PersonOfInterest" $ do
  let -- The board after the CR 603.6a enters trigger has resolved: `pid` gets the
      -- Person of Interest and its Detective, and the Pikers fill out whichever
      -- side the case needs. S.entersWithTrigger rather than a cast, because
      -- S.combatBoardOf starts in the declare attackers step, where no spell can
      -- be cast.
      board mine theirs pid = do
        poi <- S.printingOf s registry "Person of Interest"
        piker <- S.printingOf s registry "Goblin Piker"
        let (gs0, ours, yours) = S.combatBoardOf (replicate mine piker) (replicate theirs piker)
            (poiId, gs1) = S.entersWithTrigger poi pid gs0
            settled = S.runPure S.identityAnswer gs1 (Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
        pure (settled, poiId, ours, yours)
  Spec.it s "CR 701.60a the enters trigger suspects the Person and not the Detective it makes" $ do
    (gs, poiId, _, _) <- board 0 0 S.alice
    case S.tokensOf gs of
      [tokenId] -> do
        Spec.assertEqWith s "the Person is suspected, the Detective is not" (suspectedOf poiId gs, suspectedOf tokenId gs) (Just True, Just False)
        Spec.assertEqWith s "the token is a 2/2" (S.powerToughnessOf tokenId gs) (Just (2, 2))
        Spec.assertEqWith s "a Detective creature" (Projection.cardTypesOf tokenId gs, Projection.subtypesOf tokenId gs) (Set.singleton CardType.Creature, Set.singleton Subtype.Detective)
        Spec.assertEqWith s "white and blue" (Projection.colorsOf tokenId gs) (Set.fromList [Color.White, Color.Blue])
        Spec.assertEqWith s "CR 111.2: alice created it, so alice controls it" (Projection.controllerOf tokenId gs) (Just S.alice)
      other -> Spec.assertFailure s ("expected exactly one token, got " <> show (Foldable.length other))
  -- CR 701.60a's "until it leaves the battlefield", asserted on
  -- Object.newIncarnation directly for the reason Parun.TriggerSpec's renown case
  -- gives: nothing writes the field on an entry, and Parun.SetupSpec's CR 400.7
  -- case is blind to a field the forgetting never touches.
  Spec.it s "CR 701.60a the designation does not survive CR 400.7" $ do
    (gs, poiId, _, _) <- board 0 0 S.alice
    case Game.lookupObject poiId gs of
      Nothing -> Spec.assertFailure s "expected to find the Person"
      Just obj -> Spec.assertEqWith s "this incarnation is suspected, the next one is not" (isSuspected obj, isSuspected (Object.newIncarnation obj)) (True, False)
  Spec.it s "CR 701.60c a suspected creature has menace, so one blocker cannot block it" $ do
    -- bob's two Pikers are the falsifier for reading rule 701.60c as "can't be
    -- blocked": the very creature that cannot block the Person alone can block it
    -- alongside the other, and the block survives a real declare blockers step.
    (entered, poiId, _, blockers) <- board 0 2 S.alice
    let gs = S.runPure S.aggressiveAnswer entered (Combat.declareAttackers S.manaPerformer S.alice)
    case (S.tokensOf gs, blockers) of
      ([tokenId], [first, second]) -> do
        Spec.assertEqWith s "the Person has menace and the Detective does not" (Projection.hasKeyword Keyword.Menace poiId gs, Projection.hasKeyword Keyword.Menace tokenId gs) (True, False)
        Spec.assertEqWith s "the Person is attacking" (S.attackerDeclarationsOf gs) [poiId]
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton first (Set.singleton poiId)) gs)) "one blocker is illegal"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.fromList [(first, Set.singleton poiId), (second, Set.singleton poiId)]) gs) "two are legal"
        let after = S.runPure S.aggressiveAnswer gs (Combat.declareBlockers S.manaPerformer)
        Spec.assertEqWith s "and both block" (Combat.blockersOf poiId after) (Set.fromList [first, second])
      other -> Spec.assertFailure s ("expected one token and two blockers, got " <> show other)

-- Angelic Sleuth {2}{W} Creature -- Angel Advisor 2/3, flying (New Capenna
-- Commander; name, cost, type line, power, toughness and oracle text checked
-- against Scryfall 2026-09-03), data/cards/angelic-sleuth.json:
--
--   Flying
--   Whenever another permanent you control leaves the battlefield, if it had
--   counters on it, investigate.
--
-- CR 122.1's bare sum read as a Boolean and aimed by AgainstSlot at
-- Parun.Engine.Binding's departedPermanent, exactly as Resourceful Defense's
-- own intervening "if" in data/scenarios/put-counter/cr-603-4-resourceful-defense-a-permanent-that-had-no-counters-puts-none.json -- the SAME
-- Quantity.ObjectCountersOfAnyKind arm, a different clause behind it. The
-- resolution itself is CR 701.16a's plain Create, proved gameplay-level
-- already by data/scenarios/investigate/cr-111-10f-cracking-the-clue-draws-a-card-and-the-token-ceases-to-exist-cr-111-7.json; this group's subject is the trigger
-- condition's two-part filter -- "another" (Filter.Not IsSource) and "you
-- control" (Filter.HeldBy Holder.Controller) -- and the intervening "if" gating it.
--
-- One board for every case: alice's Sleuth, one of alice's own Pikers as the
-- bystander the positive and negative cases kill, and one of bob's as the
-- opponent's-permanent case. Lethal damage (10, past any body on this board)
-- is what sends a permanent to the graveyard; S.identityAnswer suffices
-- throughout since Create's quantity is a literal 1 with no target slot.
angelicSleuthSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
angelicSleuthSpec s registry = Spec.describe s "AngelicSleuth" $ do
  let board = do
        sleuth <- S.printingOf s registry "Angelic Sleuth"
        piker <- S.printingOf s registry "Goblin Piker"
        let (sleuthId, g1) = S.addPermanent sleuth S.alice (Setup.emptyGame S.bothPlayers)
            (victimId, g2) = S.addPermanent piker S.alice g1
            (opponentId, g3) = S.addPermanent piker S.bob g2
        pure (sleuthId, victimId, opponentId, g3)
      -- Lethal damage, state-based actions, then gather and resolve whatever
      -- trigger that produced.
      killAndResolve oid gs =
        let died = S.settleSba (S.markDamage oid 10 gs)
            settled = S.runPure S.identityAnswer died Engine.settleForPriority
         in (settled, S.runPure S.identityAnswer settled Stack.resolveTop)
  -- THE CASE THIS UNIT EXISTS FOR: another permanent alice controls leaves
  -- with a counter on it.
  Spec.it s "CR 122.1 another permanent's counter triggers an investigate" $ do
    (sleuthId, victimId, _, built) <- board
    let before = S.addCounter CounterKind.PlusOnePlusOne 2 victimId built
    Spec.assertEqWith s "the Piker carries two +1/+1 counters" (S.counterOf CounterKind.PlusOnePlusOne victimId before) 2
    let (settled, after) = killAndResolve victimId before
    Spec.assertEqWith s "the trigger reached the stack" (Foldable.length (TurnRegisters.stack (GameState.turn settled))) 1
    Spec.assertEqWith s "alice investigated: one Clue token" (fmap (\x -> S.soleFaceName x after) (S.tokensOf after)) [CardName.MkCardName (Text.pack "Clue Token")]
    Spec.assertEqWith s "and the Piker is off the battlefield" (S.onBattlefield victimId after) False
    Spec.assertBool s (Set.member sleuthId (GameState.battlefield after)) "and the Sleuth itself is untouched"
  -- CR 603.4's "otherwise it does nothing", on a board differing from the
  -- first case in exactly one thing: the same Piker, carrying no counters.
  Spec.it s "CR 603.4 a permanent with no counters investigates nothing" $ do
    (_, victimId, _, before) <- board
    Spec.assertEqWith s "no counters on it at all" (S.counterOf CounterKind.PlusOnePlusOne victimId before) 0
    let (settled, after) = killAndResolve victimId before
    Spec.assertEqWith s "nothing reached the stack" (TurnRegisters.stack (GameState.turn settled)) []
    Spec.assertEqWith s "no Clue" (S.tokensOf after) []
  -- "Another": the Sleuth carries the same two counters and dies the same
  -- lethal way, and Filter.Not IsSource is what keeps its own departure from
  -- triggering it. Without this case a filter that dropped the IsSource
  -- clause would still pass the case above.
  Spec.it s "the Sleuth's own departure does not trigger itself" $ do
    (sleuthId, _, _, built) <- board
    let before = S.addCounter CounterKind.PlusOnePlusOne 2 sleuthId built
    Spec.assertEqWith s "the Sleuth carries two +1/+1 counters" (S.counterOf CounterKind.PlusOnePlusOne sleuthId before) 2
    let (settled, after) = killAndResolve sleuthId before
    Spec.assertEqWith s "nothing reached the stack" (TurnRegisters.stack (GameState.turn settled)) []
    Spec.assertEqWith s "no Clue" (S.tokensOf after) []
  -- "You control": bob's Piker carries the same counters and dies the same
  -- way, and Filter.HeldBy Holder.Controller You is what keeps an opponent's permanent
  -- from triggering it.
  Spec.it s "CR 603.6c an opponent's departing permanent does not trigger it" $ do
    (_, _, opponentId, built) <- board
    let before = S.addCounter CounterKind.PlusOnePlusOne 2 opponentId built
    Spec.assertEqWith s "bob's Piker carries two +1/+1 counters" (S.counterOf CounterKind.PlusOnePlusOne opponentId before) 2
    let (settled, after) = killAndResolve opponentId before
    Spec.assertEqWith s "nothing reached the stack" (TurnRegisters.stack (GameState.turn settled)) []
    Spec.assertEqWith s "no Clue" (S.tokensOf after) []

-- CR 701.60b read as a CRITERION, proved by Rune-Brand Juggler {B}{R} Creature --
-- Human Shaman 2/2 (data/cards/rune-brand-juggler.json): "When this creature
-- enters, suspect up to one target creature you control. {3}{B}{R}, Sacrifice a
-- suspected creature: Target creature gets -5/-5 until end of turn."
--
-- The Filter atom rides a CR 701.21a sacrifice cost, so the designation decides
-- both whether the ability can be activated at all and which permanent pays for
-- it. Boggart Brute is on the board in both cases below, and it is what separates
-- the designation from what CR 701.60c hangs off it: its menace is PRINTED and it
-- is never suspected, so a criterion reading the menace grant rather than the
-- designation would offer it as fodder.
runeBrandJugglerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
runeBrandJugglerSpec s registry = Spec.describe s "RuneBrandJuggler" $ do
  -- The same board, the same lands and the same three creatures; the one
  -- difference is CR 115.6's announcement, which leaves nothing suspected.
  Spec.it s "CR 701.60b with nothing suspected the cost cannot be paid, though the creatures and the mana are the same" $ do
    (jugglerId, pikerId, bruteId, _, gs0) <- jugglerBoard s registry
    let entered = S.runPure decliningTargets gs0 (Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
    Spec.assertEqWith s "the ETB was declined, so no creature is suspected" (fmap (\x -> suspectedOf x entered) [pikerId, bruteId, jugglerId]) [Just False, Just False, Just False]
    case Activatable.abilitiesFor jugglerId entered of
      [ability] -> do
        -- NOT a mana or a timing failure: the case above answers True for the same
        -- ability, on the same five lands, with the same three creatures and the
        -- same target available -- the designation is the only thing that moved.
        Spec.assertBool s (not (Activatable.activatable S.alice jugglerId ability entered)) "three unsuspected creatures are not candidates"
      other -> Spec.assertFailure s ("expected exactly one activated ability on the Juggler, got " <> show (Foldable.length other))

-- Rune-Brand Juggler entering under alice, who also controls the Goblin Piker its
-- trigger will suspect and a Boggart Brute it will not, plus exactly the {3}{B}{R}
-- the activated ability costs (four Swamps and a Mountain). bob's Wall of Stone is
-- the ability's target, a 0/8 so that -5/-5 is legible without CR 704.5f taking it
-- away.
jugglerBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
jugglerBoard s registry = do
  swamp <- S.printingOf s registry "Swamp"
  mountain <- S.printingOf s registry "Mountain"
  piker <- S.printingOf s registry "Goblin Piker"
  brute <- S.printingOf s registry "Boggart Brute"
  wall <- S.printingOf s registry "Wall of Stone"
  juggler <- S.printingOf s registry "Rune-Brand Juggler"
  let (_, g1) = S.addPermanent mountain S.alice (S.landsInPlay swamp 4)
      (pikerId, g2) = S.addPermanent piker S.alice g1
      (bruteId, g3) = S.addPermanent brute S.alice g2
      (wallId, g4) = S.addPermanent wall S.bob g3
      (jugglerId, g5) = S.entersWithTrigger juggler S.alice g4
      gs =
        g5
          { GameState.turn =
              (GameState.turn g5)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
  pure (jugglerId, pikerId, bruteId, wallId, gs)

-- CR 701.60b's designation, read off the object.
suspectedOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Bool
suspectedOf oid gs = fmap isSuspected (Game.lookupObject oid gs)

-- CR 701.60b asked of one object, which is Set membership rather than a field.
isSuspected :: Object.Object -> Bool
isSuspected = Set.member Designation.Suspected . Object.designations

-- CR 701.60a's transition read as a TRIGGER EVENT (CR 603.2), proved by Synthetic
-- Neighborhood Watch {1}{W} Enchantment, "Whenever a permanent becomes suspected,
-- draw a card." Synthetic: Scryfall `o:/becomes? suspected/`, 2026-09-29, finds
-- only Airtight Alibi, whose clause ends the designation rather than watching it
-- begin; a printed "whenever ... becomes suspected" would replace it.
--
-- The Watch and two library cards are added under alice, and a Juggler's enters
-- trigger is resolved down to an empty stack, so a trigger that did fire has also
-- resolved by the time the hand is read. The first three cases are jugglerBoard
-- and differ in one thing each: the target announced, and whether the Piker was
-- suspected already. The last moves the Juggler and its target to bob's side.
neighborhoodWatchSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
neighborhoodWatchSpec s registry =
  let handSize gs = Foldable.length (Game.zoneMembers Zone.Hand S.alice gs)
      resolveDown :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      resolveDown answer gs =
        S.runPure answer gs $ do
          Engine.settleForPriority
          Stack.resolveTop
          Engine.settleForPriority
          Stack.resolveTop
          Engine.settleForPriority
      watching gs0 = do
        watch <- S.printingOf s registry "Synthetic Neighborhood Watch"
        piker <- S.printingOf s registry "Goblin Piker"
        brute <- S.printingOf s registry "Boggart Brute"
        let (_, g1) = S.addPermanent watch S.alice gs0
            (_, g2) = S.addLibraryCard piker S.alice g1
        pure (snd (S.addLibraryCard brute S.alice g2))
      suspect oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.insert Designation.Suspected (Object.designations o)}) oid (GameState.objects gs)}
   in Spec.describe s "SyntheticNeighborhoodWatch" $ do
        -- The proving test.
        Spec.it s "CR 701.60a the Piker becoming suspected draws alice a card" $ do
          (_, pikerId, _, _, board) <- jugglerBoard s registry
          gs <- watching board
          let after = resolveDown (takingTargets 1 [pikerId]) gs
          Spec.assertEqWith s "the Watch drew one card" (handSize gs, handSize after) (0, 1)
          Spec.assertEqWith s "because the Piker became suspected" (suspectedOf pikerId after) (Just True)
          Spec.assertEqWith s "and the stack is empty" (TurnRegisters.stack (GameState.turn after)) []
        -- The same board with the target declined (CR 115.6): nothing becomes
        -- suspected, so nothing triggers.
        Spec.it s "CR 603.2 with nothing suspected the Watch draws nothing" $ do
          (_, pikerId, bruteId, _, board) <- jugglerBoard s registry
          gs <- watching board
          let after = resolveDown decliningTargets gs
          Spec.assertEqWith s "the Watch drew nothing" (handSize after) 0
          Spec.assertEqWith s "since no creature is suspected" (fmap (\x -> suspectedOf x after) [pikerId, bruteId]) [Just False, Just False]
        -- CR 701.60d: the Juggler aims at a Piker that is suspected already, so its
        -- suspect writes nothing and there is no event to trigger on.
        Spec.it s "CR 701.60d re-suspecting a suspected permanent draws nothing" $ do
          (_, pikerId, _, _, board) <- jugglerBoard s registry
          gs <- watching (suspect pikerId board)
          let after = resolveDown (takingTargets 1 [pikerId]) gs
          Spec.assertEqWith s "the Watch drew nothing" (handSize after) 0
          Spec.assertEqWith s "though the Piker is still suspected" (suspectedOf pikerId after) (Just True)

-- The library alice searches, the ids of whichever of its cards the ability
-- names, and every id in it. The last is what lets an assertion say which SUBSET
-- the search offered rather than how many.
data CookbookBoard = MkCookbookBoard
  { cookbookState :: GameState.GameState,
    cookbookIds :: [ObjectId.ObjectId],
    cookbookLibrary :: [ObjectId.ObjectId]
  }

-- Asmoranomardicadaistinaculdacar on the battlefield with its CR 603.6a enters
-- trigger pending, over a four-card library. Passing False for `withCookbooks`
-- swaps the two copies of the named card for two more Golden Eggs and changes
-- nothing else -- same library size, same card types, same seat, same phase --
-- so the pair of boards differs in the NAME and in nothing that could make a
-- search fail for another reason.
--
-- Two copies of the named card, not one: a set assertion over a single member
-- cannot tell a filter that matched by name from one that admitted every card in
-- the library. The Golden Egg is an ARTIFACT, as the Cookbook is, so the two are
-- separated by the name alone; the Mountain is the card of another type the
-- filter is also asked of.
cookbookBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m CookbookBoard
cookbookBoard s registry withCookbooks = do
  mountain <- S.printingOf s registry "Mountain"
  egg <- S.printingOf s registry "Golden Egg"
  cookbook <- S.printingOf s registry "The Underworld Cookbook"
  asmor <- S.printingOf s registry "Asmoranomardicadaistinaculdacar"
  let named = if withCookbooks then cookbook else egg
      (mountainId, g1) = S.addLibraryCard mountain S.alice (Setup.emptyGame S.bothPlayers)
      (eggId, g2) = S.addLibraryCard egg S.alice g1
      (firstId, g3) = S.addLibraryCard named S.alice g2
      (secondId, g4) = S.addLibraryCard named S.alice g3
      (_, g5) = S.entersWithTrigger asmor S.alice g4
  pure
    MkCookbookBoard
      { cookbookState = g5,
        cookbookIds = if withCookbooks then [firstId, secondId] else [],
        cookbookLibrary = [mountainId, eggId, firstId, secondId]
      }

-- Takes CR 603.5's "may", records every candidate set the search offered, and
-- finds `wanted` -- PINNED, so an answerer cannot repair the assertion by going
-- looking for a legal pick after a mutation. Finds nothing when nothing is
-- pinned, which is the negative board's answer.
cookbookAnswer :: [ObjectId.ObjectId] -> Prompt.Prompt r -> State.State [[ObjectId.ObjectId]] r
cookbookAnswer wanted p = case p of
  Prompt.ChooseOptional {} -> pure OptionalDecision.Exercises
  Prompt.Search _ _ matches _ -> do
    State.modify' (\searches -> searches <> [matches])
    pure wanted
  Prompt.Shuffle library -> pure library
  _ -> pure (S.identityAnswer p)

-- Settle the pending enters trigger onto the stack and resolve it, keeping both
-- the candidate sets the search offered and the board it left behind.
runCookbook :: [ObjectId.ObjectId] -> CookbookBoard -> ([[ObjectId.ObjectId]], GameState.GameState)
runCookbook wanted board =
  let ((_, gs), searches) =
        State.runState
          (Engine.runGame (cookbookAnswer wanted) (cookbookState board) Engine.priorityLoop)
          []
   in (searches, gs)

-- CR 201.2 makes a name a characteristic like any other, and CR 709.4a fixes the
-- test as membership. Proved by Asmoranomardicadaistinaculdacar
-- (data/cards/asmoranomardicadaistinaculdacar.json): "When
-- Asmoranomardicadaistinaculdacar enters, you may search your library for a card
-- named The Underworld Cookbook, reveal it, put it into your hand, then shuffle."
-- The Underworld Cookbook (data/cards/the-underworld-cookbook.json) is the other
-- half of the pair.
cookbookSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
cookbookSpec s registry = Spec.describe s "TheUnderworldCookbook" $ do
  Spec.it s "CR 201.2 the search offers exactly the cards with the printed name" $ do
    board <- cookbookBoard s registry True
    let (searches, _) = runCookbook (take 1 (cookbookIds board)) board
    Spec.assertEqWith s "the library holds four cards" (Foldable.length (cookbookLibrary board)) 4
    -- Identity, not count: BOTH Cookbooks and neither the Golden Egg nor the
    -- Mountain. A filter that admitted every artifact, or every card, fails here
    -- rather than at the find below.
    Spec.assertEqWith s "one search, offering both Cookbooks and nothing else" (fmap Set.fromList searches) [Set.fromList (cookbookIds board)]
  Spec.it s "CR 701.23e the found card is revealed and put into its owner's hand" $ do
    board <- cookbookBoard s registry True
    let (_, after) = runCookbook (take 1 (cookbookIds board)) board
        cookbookName = CardName.MkCardName $ Text.pack "The Underworld Cookbook"
    -- By NAME rather than by the id that was pinned: CR 400.7 mints a new object
    -- when the card leaves the library, so the card in the hand is not the id the
    -- search was answered with. The identity assertion is the candidate-set case
    -- above; this one is about where the card ended up.
    Spec.assertEqWith s "the named card, and only it, is in alice's hand" (namesIn Zone.Hand S.alice after) [Just cookbookName]
    -- One Cookbook was taken and the other was not, which a "found everything the
    -- filter admitted" reading would fail.
    Spec.assertEqWith s "the other three cards stayed in the library" (Foldable.length (namesIn Zone.Library S.alice after)) 3
    Spec.assertEqWith s "one of them still the second Cookbook" (Foldable.length (filter (== Just cookbookName) (namesIn Zone.Library S.alice after))) 1
  Spec.it s "CR 701.23b nothing is offered when no card in the library has the name" $ do
    -- The same board with the two Cookbooks swapped for Golden Eggs. The search
    -- still happens -- the trigger resolves and the library is still read -- so
    -- an empty offer is the filter's answer rather than a step that never ran.
    board <- cookbookBoard s registry False
    let (searches, after) = runCookbook [] board
    Spec.assertEqWith s "the library holds four cards here too" (Foldable.length (cookbookLibrary board)) 4
    Spec.assertEqWith s "one search, offering nothing" searches [[]]
    Spec.assertEqWith s "and alice's hand is empty" (Foldable.length (Game.zoneMembers Zone.Hand S.alice after)) 0

-- Merfolk Spy is the card: {U} Creature -- Merfolk Rogue 1/1, "Islandwalk /
-- Whenever this creature deals combat damage to a player, that player reveals a
-- card at random from their hand." It is the pool's first Effect.Reveal inside a
-- triggered ability, and the first over somebody else's hand.
--
-- "At random" is not a property of any one outcome, since the engine does not
-- roll: it is "asked Prompt.RandomObject over the whole hand and honoured the
-- answer". So no single board can tell a random pick from a fixed one, and the
-- PAIR of boards below -- identical but for the index the interpreter answered
-- with -- is the whole proof. Revealing the head unasked passes the second and
-- fails the first.
randomRevealSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
randomRevealSpec s registry =
  let -- alice attacks with an unblocked Spy; bob holds `cards` and no blocker.
      -- THREE distinct printings in the hand, stocked in this order, so index 0
      -- is the first and index 2 the last (Game.zoneMembers hands back the
      -- zone's own order, CR 400.5). Three rather than one because a one-card
      -- hand elides the ask entirely, and rather than two because two would make
      -- the pinned index a coin flip.
      board spy cards = case S.combatBoardOf [spy] [] of
        (base, ours, yours) -> (ours, yours, Foldable.foldl' (\g p -> snd (S.addHandCard p S.bob g)) base cards)
      -- Answers Prompt.RandomObject by INDEX into the offer, attacking with
      -- everything otherwise. Pinned by index rather than read off the prompt's
      -- fields: an answerer that hunted for "a legal card" would go on answering
      -- legally after a mutation broke which card the engine honours, and these
      -- cases would stay green over it.
      rolling :: Int -> Prompt.Prompt r -> r
      rolling i p = case p of
        Prompt.RandomObject offered -> case List.drop (min i (Foldable.length (NonEmpty.toList offered) - 1)) (NonEmpty.toList offered) of
          h : _ -> h
          [] -> NonEmpty.head offered
        _ -> S.aggressiveAnswer p
      -- Who showed what, by name. The SEAT is asserted alongside the name in
      -- every leg: rule 701.20a's shower is the player carrying out the
      -- instruction, which here is bob and not the trigger's controller alice,
      -- and two seats are what tell those two readings apart.
      revealed gs = fmap (fmap (List.sort . fmap (Text.unpack . CardName.unwrap) . Set.toList)) (S.revealsOf gs)
      spyCards = ["Merfolk Spy", "Goblin Piker", "Bog Wraith", "Bird Maiden"]
   in Spec.describe s "RandomReveal" $ do
        Spec.it s "CR 701.20a a random reveal shows the card randomness named, not the first in hand" $ do
          ps <- traverse (S.printingOf s registry) spyCards
          case ps of
            [spy, piker, wraith, maiden] -> case board spy [piker, wraith, maiden] of
              ([attacker], [], gs) -> do
                let after = S.runCombat (rolling 2) gs
                Spec.assertBool s (S.onBattlefield attacker after) "the unblocked Spy survived combat"
                Spec.assertEqWith s "CR 510.1b: its one damage reached bob" (S.lifeOf S.bob after) (Just 19)
                Spec.assertEqWith s "the LAST card in bob's hand was revealed, by bob" (revealed after) [(S.bob, ["Goblin Piker"])]
                Spec.assertEqWith s "CR 701.20b: revealing moved nothing" (S.handSize S.bob after) 3
              _ -> Spec.assertFailure s "fixture should give alice one attacker and bob none"
            _ -> Spec.assertFailure s "four printings"
        -- The other half of the pair: the same board, the same everything, one
        -- different answer.
        Spec.it s "CR 701.20a the same board with a different roll reveals a different card" $ do
          ps <- traverse (S.printingOf s registry) spyCards
          case ps of
            [spy, piker, wraith, maiden] -> case board spy [piker, wraith, maiden] of
              ([_], [], gs) -> do
                let after = S.runCombat (rolling 0) gs
                Spec.assertEqWith s "the FIRST card this time" (revealed after) [(S.bob, ["Bird Maiden"])]
                Spec.assertEqWith s "and nothing moved either way" (S.handSize S.bob after) 3
              _ -> Spec.assertFailure s "fixture should give alice one attacker and bob none"
            _ -> Spec.assertFailure s "four printings"
        Spec.it s "CR 701.20a and the middle card, which no fixed reading of the hand reaches" $ do
          ps <- traverse (S.printingOf s registry) spyCards
          case ps of
            [spy, piker, wraith, maiden] -> case board spy [piker, wraith, maiden] of
              ([_], [], gs) -> do
                let after = S.runCombat (rolling 1) gs
                Spec.assertEqWith s "bob showed the Wraith" (revealed after) [(S.bob, ["Bog Wraith"])]
              _ -> Spec.assertFailure s "fixture should give alice one attacker and bob none"
            _ -> Spec.assertFailure s "four printings"
        -- CR 104.4b, GameSpec's lastChoiceSpec one effect over: being asked for
        -- randomness is not being offered a CHOICE, so the ask must go through
        -- Game.ask and leave Bookkeeping.lastChoice alone -- otherwise a loop
        -- containing a random reveal would look interruptible and
        -- Departure.checkMandatoryLoop could never call it a draw. Driven through
        -- Resolve.applyEffect rather than combat because declaring attackers is
        -- itself a choice and would stamp the field either way.
        Spec.it s "CR 104.4b a random reveal is not an optional action" $ do
          piker <- S.printingOf s registry "Goblin Piker"
          wraith <- S.printingOf s registry "Bog Wraith"
          maiden <- S.printingOf s registry "Bird Maiden"
          let base = Foldable.foldl' (\g p -> snd (S.addHandCard p S.bob g)) (Setup.emptyGame S.bothPlayers) [piker, wraith, maiden]
              gs = base {GameState.bookkeeping = (GameState.bookkeeping base) {Bookkeeping.lastChoice = Timestamp.MkTimestamp 0}}
              effect = Effect.Reveal (Reveal.MkReveal (ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand (PlayerRef.Relative PlayerRelation.Opponent) (Filter.Type.And []) (Quantity.Type.Literal 1))) Nothing Nothing)
              after = S.runPure (rolling 1) gs (Resolve.applyEffect S.noSource S.noSource S.alice Map.empty Map.empty effect)
          Spec.assertEqWith s "the roll was honoured here too" (revealed after) [(S.bob, ["Bog Wraith"])]
          Spec.assertEqWith s "and nobody was recorded as having been offered a choice" (Bookkeeping.lastChoice (GameState.bookkeeping after)) (Timestamp.MkTimestamp 0)

-- Wild Evocation is the card: {5}{R} Enchantment, "At the beginning of each
-- player's upkeep, that player reveals a card at random from their hand. If it's
-- a land card, the player puts it onto the battlefield. Otherwise, the player
-- casts it without paying its mana cost if able."
--
-- The pool's only producer of CR 608.2g's "INSTRUCTS" half, and its only
-- OfferCast whose caster is somebody other than the resolving controller. Both
-- readings need two seats to separate, so ALICE controls the enchantment and BOB
-- takes the upkeep: a one-seat board would make "that player casts it" and "the
-- resolving controller casts it" agree, and would make "each player's upkeep"
-- indistinguishable from "your upkeep".
--
-- The revealed card is bound and read back twice -- once by Filter.IsBound in
-- each branch's condition, once by ObjectRef.InSlot, which OfferCast's own ref
-- also names -- which
-- is what makes Effect.Reveal's slot load-bearing rather than decoration.
--
-- "If it's a land card" is counted over EVERY player's hand rather than over the
-- upkeep player's, and the two are the same question: the Filter.IsBound
-- conjunct already names exactly one card, so the scope only has to reach it.
-- Either spelling answers now that a Count reads a trigger's slot-named player
-- (Parun.CountSpec's Price of Knowledge); this one is what the card has always
-- said.
wildEvocationSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
wildEvocationSpec s registry =
  let -- alice controls the enchantment; bob holds `cards` in the order given, so
      -- index 0 is the first (CR 400.5, through Game.zoneMembers). S.addHandCard
      -- puts its card at the FRONT of the hand, so the last named is stocked
      -- first.
      board evocation cards =
        let (_, withEvocation) = S.addPermanent evocation S.alice (Setup.emptyGame S.bothPlayers)
         in Foldable.foldl' (\g p -> snd (S.addHandCard p S.bob g)) withEvocation (reverse cards)
      -- BOB's upkeep, stamped and recorded: the half @Relative AnyPlayer@ buys,
      -- since under @Relative You@ the trigger would not fire here at all.
      atBobsUpkeep gs =
        let upkeep = Phase.Beginning BeginningStep.Upkeep
         in Event.recordEvent
              (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.bob))
              ( gs
                  { GameState.turn =
                      (GameState.turn gs)
                        { TurnRegisters.phase = upkeep,
                          TurnRegisters.activePlayer = S.bob
                        }
                  }
              )
      runBobsUpkeep :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      runBobsUpkeep answer gs =
        let began = atBobsUpkeep gs
            settled = S.runPure answer began Engine.settleForPriority
         in S.runPure answer settled Engine.priorityLoop
      -- Bob's library, which `board` leaves empty. LOAD-BEARING for every leg
      -- whose cast resolves a draw: CR 704.5b makes a draw from an empty library
      -- lose bob the game at the next SBA check, which on a two-seat board hands
      -- alice the game (CR 104.2a) and leaves the assertions reading a finished
      -- one.
      withLibrary ps gs = Foldable.foldl' (\g p -> snd (S.addLibraryCard p S.bob g)) gs ps
      -- randomRevealSpec's answerer, pinned by INDEX for its reason: one that
      -- hunted the offer for a castable card would go on answering legally after
      -- a mutation broke which card the engine honours.
      rolling :: Int -> Prompt.Prompt r -> r
      rolling i p = case p of
        Prompt.RandomObject offered -> case List.drop (min i (Foldable.length (NonEmpty.toList offered) - 1)) (NonEmpty.toList offered) of
          h : _ -> h
          [] -> NonEmpty.head offered
        _ -> S.identityAnswer p
      -- The same, counting every question the offer puts to a player: CR 608.2g's
      -- "allows" half, and CR 709.3's half-choice beside it. BOTH, so that "nobody
      -- was asked" means what it says on a board where the offered card has two
      -- castable halves.
      --
      -- Threaded through State rather than pinned, since two OfferedCast prompts
      -- over one board are structurally identical and a pure answerer could not
      -- tell them apart.
      offersUnder :: Int -> GameState.GameState -> Int
      offersUnder i gs =
        let counting :: Prompt.Prompt r -> State.State Int r
            counting p = case p of
              Prompt.OfferedCast {} -> do
                State.modify (+ 1)
                pure (S.identityAnswer p)
              Prompt.ChooseOfferedCastSpell {} -> do
                State.modify (+ 1)
                pure (S.identityAnswer p)
              _ -> pure (rolling i p)
         in State.execState
              (Engine.runGame counting (atBobsUpkeep gs) (Engine.settleForPriority >> Engine.priorityLoop))
              0
      -- Test B's answerer, pinning CR 709.3's half BY NAME. Returns the wanted
      -- name whether or not it was offered: Resolve.offerCast rejects rather than
      -- repairs, so a leg whose half stopped being offered goes red instead of
      -- quietly casting the other one. The OBJECT is taken off the prompt, every
      -- option here being a half of the one card the offer names.
      choosingHalf :: CardName.CardName -> Prompt.Prompt r -> r
      choosingHalf want p = case p of
        Prompt.ChooseOfferedCastSpell _ _ options -> (fst (NonEmpty.head options), want)
        _ -> rolling 0 p
      -- CR 118.8c's question alone, counted, with CR 709.3's half pinned by name:
      -- "bob was asked whether to cast" on a board whose offered card has two
      -- castable halves, only one of them excused.
      offersChoosing :: CardName.CardName -> GameState.GameState -> Int
      offersChoosing want gs =
        let counting :: Prompt.Prompt r -> State.State Int r
            counting p = case p of
              Prompt.OfferedCast {} -> do
                State.modify (+ 1)
                pure (S.identityAnswer p)
              _ -> pure (choosingHalf want p)
         in State.execState
              (Engine.runGame counting (atBobsUpkeep gs) (Engine.settleForPriority >> Engine.priorityLoop))
              0
      -- choosingHalf TAKING CR 608.2g's offer, for the same reason `exercising`
      -- below does it: S.identityAnswer declines, so a leg asserting an excused
      -- cast can still be made would be green whatever the engine did.
      takingHalf :: CardName.CardName -> Prompt.Prompt r -> r
      takingHalf want p = case p of
        Prompt.OfferedCast {} -> OptionalDecision.Exercises
        _ -> choosingHalf want p
      named n = CardName.MkCardName (Text.pack n)
      zoneOf zone gs = fmap (\oid -> maybe "?" (Text.unpack . CardName.unwrap . Face.name) (Game.faceOf oid gs)) (Game.zoneMembers zone S.bob gs)
      bobsHand = zoneOf Zone.Hand
      bobsGraveyard = zoneOf Zone.Graveyard
      -- Three distinct printings, none of them a land, so every index is a
      -- different card and the "otherwise" branch is the one taken.
      spells = ["Goblin Piker", "Bog Wraith", "Bird Maiden"]
   in Spec.describe s "WildEvocation" $ do
        -- CR 118.8's "or applied to a spell ... from another effect": Synthetic
        -- Curator's Levy (alice's) makes every spell cost an additional "Discard
        -- a creature card", a stated quality in bob's hand. The Piker prints no
        -- additional cost, so only the applied one can excuse it. The pair
        -- differs in the Levy alone; the hand holds two more creature cards, so
        -- the cost is payable on both boards.
        Spec.it s "CR 118.8c an additional cost another effect applies excuses the cast too" $ do
          evocation <- S.printingOf s registry "Wild Evocation"
          levy <- S.printingOf s registry "Synthetic Curator's Levy"
          ps <- traverse (S.printingOf s registry) spells
          let without = board evocation ps
              levied = snd (S.addPermanent levy S.alice without)
              after = runBobsUpkeep (rolling 0) levied
          Spec.assertEqWith s "with the Levy out, bob was ASKED whether to cast the Piker" (offersUnder 0 levied) 1
          Spec.assertEqWith s "and declining left his whole hand in place" (bobsHand after) ["Goblin Piker", "Bog Wraith", "Bird Maiden"]
          Spec.assertEqWith s "without it, the same hand is still instructed" (offersUnder 0 without) 0
        -- CR 118.8c is a property of the HALF being cast, which CR 709.3a is what
        -- makes it: "only the chosen half is evaluated to see if it can be
        -- cast". So one mandatory offer of a two-halved card can excuse one half
        -- and force the other, off the same board and the same offer.
        --
        -- Synthetic Ransack // Synthetic Ransom is the card, and no printing is.
        -- Scryfall `(layout:adventure or layout:split or layout:modal_dfc or
        -- layout:omen) o:/as an additional cost/`, 2026-09-14, returns four --
        -- Kazuul's Fury // Kazuul's Cliffs, Start // Finish, My Precious //
        -- Allure of Power, and Extus, Oriq Overlord // Awaken the Blood Avatar --
        -- and every one of them sacrifices a creature, which CR 400.2 makes a
        -- PUBLIC zone (Extus's is a "you may" besides, an optional cost rule
        -- 118.8c does not reach at all). A printing pairing a multi-half layout
        -- with a hidden-zone additional cost is what would refute that.
        --
        -- The synthetic's two halves differ in exactly one thing: the front
        -- states "discard a land card" (CR 701.23b's stated quality in CR 400.2's
        -- hidden zone) and the back states no additional cost at all.
        --
        -- The Forest is in bob's hand throughout, so the cost is PAYABLE and the
        -- third leg pays it: this is rule 118.8c's "even if those cards are
        -- present in that zone" rather than the CR 601.3 guard the Plummet leg
        -- above exercises.
        Spec.it s "CR 118.8c the excuse is the half's, so one half is offered and the other forced" $ do
          evocation <- S.printingOf s registry "Wild Evocation"
          ransack <- S.printingOf s registry "Synthetic Ransack"
          forest <- S.printingOf s registry "Forest"
          piker <- S.printingOf s registry "Goblin Piker"
          wraith <- S.printingOf s registry "Bog Wraith"
          bolt <- S.printingOf s registry "Lightning Bolt"
          let gs = withLibrary [wraith, bolt] (board evocation [ransack, forest, piker])
              ransackLeg = runBobsUpkeep (choosingHalf (named "Synthetic Ransack")) gs
              ransomLeg = runBobsUpkeep (choosingHalf (named "Synthetic Ransom")) gs
              takenLeg = runBobsUpkeep (takingHalf (named "Synthetic Ransack")) gs
              librarySize g = Foldable.length (Game.zoneMembers Zone.Library S.bob g)
          Spec.assertEqWith s "the half stating NO hidden-zone cost is still an instruction: bob gained the five life without being asked" (S.lifeOf S.bob ransomLeg) (Just 25)
          Spec.assertEqWith s "the half that states one became a may, and declining it drew nothing and discarded nothing" (S.lifeOf S.bob ransackLeg, librarySize ransackLeg, bobsGraveyard ransackLeg) (Just 20, 2, [])
          Spec.assertEqWith s "and taking it pays the stated-quality cost: the Forest was discarded and two cards drawn" (List.sort (bobsGraveyard takenLeg), librarySize takenLeg) (["Forest", "Synthetic Ransack//Synthetic Ransom"], 0)
          Spec.assertEqWith s "so exactly one of the two halves put CR 118.8c's question on the wire" (offersChoosing (named "Synthetic Ransack") gs, offersChoosing (named "Synthetic Ransom") gs) (1, 0)

-- CR 601.2c's announcement, answered with a stated number for every variable
-- slot -- where S.identityAnswer announces as many as the board allows.
announcingCount :: Natural.Natural -> Prompt.Prompt r -> r
announcingCount n p = case p of
  Prompt.AnnounceTargets _ _ _ offers -> fmap (const n) offers
  _ -> S.identityAnswer p

-- Announces `n` targets per slot and aims them at `wanted`, in that order of
-- preference. S.identityAnswer would take the least Recipients instead, which on
-- these boards is not what the assertions are about.
takingTargets :: Natural.Natural -> [ObjectId.ObjectId] -> Prompt.Prompt r -> r
takingTargets n wanted p = case p of
  Prompt.AnnounceTargets {} -> announcingCount n p
  Prompt.ChooseTargets _ _ _ sets -> S.preferring (maybe False (\oid -> Foldable.elem oid wanted) . Recipient.objectOf) sets
  _ -> S.identityAnswer p

-- CR 115.6: declines every optional slot, announcing zero targets. Everything
-- else is S.identityAnswer's answer, which for ChooseTargets fills what it is
-- offered -- so the two answerers differ in exactly one decision.
decliningTargets :: Prompt.Prompt r -> r
decliningTargets p = case p of
  Prompt.AnnounceTargets _ _ _ offers -> fmap (const 0) offers
  _ -> S.identityAnswer p

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Resolve" $ do
  cookbookSpec s registry
  personOfInterestSpec s registry
  angelicSleuthSpec s registry
  runeBrandJugglerSpec s registry
  neighborhoodWatchSpec s registry
  randomRevealSpec s registry
  wildEvocationSpec s registry
