{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Replacement over enters-the-battlefield replacements (CR 614.1c,
-- CR 614.12, CR 122.6): riot, unleash and bloodthirst, entering tapped or with
-- counters, and the as-enters choices from Agent's Toolkit to Squad Captain.
-- Split out of Parun.ReplacementSpec, which keeps the machinery.
module Parun.EntryReplacementSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.PreventionSpec as PreventionSpec
import qualified Parun.Registry as Registry
import qualified Parun.ReplacementSpec as ReplacementSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TurnRegisters as TurnRegisters

riotSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
riotSpec s registry = Spec.describe s "Riot (CR 702.136)" $ do
  -- A creature WITHOUT riot enters through the same funnel and is asked nothing
  -- (the riot scenarios under data/scenarios/entry-replacement answer ChooseRiot,
  -- so each fails if the controller is not asked).
  Spec.it s "CR 702.136a a creature without riot raises no riot prompt" $ do
    mountain <- S.printingOf s registry "Mountain"
    forest <- S.printingOf s registry "Forest"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let (gs, held) = ReplacementSpec.riotBoard mountain 3 forest 0 [pikerPrinting]
    case held of
      pikerCard : _ ->
        let asked = PreventionSpec.answersFor S.identityAnswer gs (S.cast S.alice pikerCard >> Stack.resolveTop)
         in Spec.assertBool s (not (ReplacementSpec.wasAskedForRiot asked)) "no ChooseRiot was raised"
      _ -> Spec.assertFailure s "fixture did not deal a card"

-- CR 702.54c: bloodthirst, whose gameplay cases (Bloodrage Vampire's N,
-- Petrified Wood-Kin's X) are scenarios under data/scenarios/entry-replacement.
bloodthirstSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
bloodthirstSpec s _ =
  Spec.describe s "Bloodthirst (CR 702.54)" $ do
    -- "If an object has multiple instances of bloodthirst, each applies
    -- separately." Asserted at the mint rather than at gameplay level, because
    -- nothing in the pool prints or grants a second instance -- the same footing
    -- Parun.TriggerSpec's vanishing group states its rule 702.63c claim on.
    Spec.it s "CR 702.54c each instance is its own row" $
      Spec.assertEqWith
        s
        "bloodthirst 1 held twice mints two rows"
        (Keyword.Engine.mintedReplacementsFor (Keyword.Bloodthirst (Just 1)) 2)
        (replicate 2 (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.Bloodthirst (Just 1)))))

-- CR 400.7 with CR 614.12a. Stuffy Doll ("As this creature enters, choose a
-- player.") is the one as-enters choice a game cannot reach after the object has
-- left: its gameplay cases are scenarios under data/scenarios/entry-replacement.
--
-- Kept in Haskell because it calls Object.newIncarnation on a type; no check kind
-- reads an object's choices after a zone change, and a recast asks again.
stuffyDollSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
stuffyDollSpec s registry =
  let chosenOn oid g = Game.lookupObject oid g >>= Map.lookup (PlayerChoice.ChosenPlayer ChoiceOrdinal.First) . Map.findWithDefault Map.empty Acquisition.Own . ObjectChoices.players . Object.chosen
      -- alice casts the Doll off five Mountains on a three-seat board and answers
      -- the choice with `who`, pinned to a PlayerId rather than an index.
      castDoll :: Printing.Printing -> Printing.Printing -> PlayerId.PlayerId -> (GameState.GameState, Maybe ObjectId.ObjectId)
      castDoll doll mountain who =
        let (withCard, oid) = S.handOne doll (S.landsFor mountain S.alice 5 S.threePlayerGame)
            step :: Prompt.Prompt r -> r
            step p = case p of
              Prompt.ChoosePlayer {} -> who
              _ -> S.identityAnswer p
            ((_, after), _) = Replay.record step withCard (S.cast S.alice oid >> Stack.resolveTop)
            entered = case Set.toList (Set.difference (GameState.battlefield after) (GameState.battlefield withCard)) of
              o : _ -> Just o
              [] -> Nothing
         in (after, entered)
   in Spec.describe s "Stuffy Doll (CR 614.1c)" $ do
        -- Object.newIncarnation is a record UPDATE, so omitting the field there
        -- compiles and silently carries a chosen player across a zone change;
        -- -Werror cannot name that site, and this is what stands in its place.
        -- Mirrors Parun.GameSpec's Painter's Servant ObjectChoices.colors case.
        Spec.it s "CR 400.7 a new incarnation has chosen nobody" $ do
          doll <- S.printingOf s registry "Stuffy Doll"
          mountain <- S.printingOf s registry "Mountain"
          case castDoll doll mountain S.bob of
            (gs, Just dollId) -> do
              Spec.assertEqWith s "the object going in genuinely carried a chosen player" (chosenOn dollId gs) (Just S.bob)
              Spec.assertEqWith
                s
                "CR 400.7 the rebuilt object forgot the player it chose"
                (fmap (Map.lookup (PlayerChoice.ChosenPlayer ChoiceOrdinal.First) . Map.findWithDefault Map.empty Acquisition.Own . ObjectChoices.players . Object.chosen . Object.newIncarnation) (Game.lookupObject dollId gs))
                (Just Nothing)
            _ -> Spec.assertFailure s "the Doll did not reach the battlefield"

-- CR 120.3b / 120.3d with CR 122.6: the counters a DAMAGE event causes are put on
-- through the same two placement funnels every other counter goes through, so a
-- counter replacement reaches them.
--
-- Ichor Rats ({1}{B}{B} Creature -- Phyrexian Rat 2/1, "Infect. When this
-- creature enters, each player gets a poison counter.") is the source, and its two
-- power is what keeps the three readings apart: two unreplaced, four doubled, one
-- halved. One power would make the halved reading zero, which no board can tell
-- from a placement that never happened.
--
-- The praetor's SEAT is the only difference between each pair, and it is the axis
-- CR 120.3b and CR 120.3d both name: "that source's controller" puts these
-- counters, so alice's praetor doubles them wherever they land, and bob's halves
-- the ones he himself receives. A reading that asked whose permanent or player
-- was AFFECTED would double bob's boards instead.
--
-- Three seats, so the praetor's controller can be a third party to the placement
-- rather than always one of its two ends.
damageCountersSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
damageCountersSpec s registry = Spec.describe s "Counters damage causes (CR 120.3b, CR 120.3d)" $ do
  let -- alice attacks bob with one Ichor Rats; `watcher` seats that card under that
      -- player, Nothing being the control board. bob gets one creature per printing
      -- in `blockers` and blocks with all of them.
      board watcher blockers = do
        rats <- S.printingOf s registry "Ichor Rats"
        seat <- traverse (\(name, _) -> S.printingOf s registry name) watcher
        printings <- traverse (S.printingOf s registry) blockers
        let (gs0, mine, theirs, _) = S.threePlayerCombat [rats] printings []
            seated = case (seat, watcher) of
              (Just printing, Just (_, pid)) -> snd (S.addPermanent printing pid gs0)
              _ -> gs0
        pure $ case mine of
          [rat] -> Just (theirs, S.runCombat (fights rat theirs) seated)
          _ -> Nothing
      -- ONLY the Rats attack and only bob's `blockers` block, so a hasty praetor on
      -- either side neither attacks nor blocks and the boards differ in nothing but
      -- the replacement. With one blocker CR 510.1c forces the whole assignment, so
      -- no division is asked for.
      fights :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> Prompt.Prompt r -> r
      fights rat blockers p = case p of
        Prompt.DeclareAttackers _ _ ids -> filter (== rat) ids
        Prompt.DeclareBlockers _ _ mine _ ->
          Map.fromList (fmap (\b -> (b, Set.singleton rat)) (filter (\b -> Foldable.elem b blockers) (fmap fst mine)))
        Prompt.ChooseDefender {} -> S.bob
        _ -> S.identityAnswer p
      poisonOn = S.playerCounterOf PlayerCounterKind.Poison
      shrunk = PreventionSpec.countersOn CounterKind.MinusOneMinusOne
  Spec.it s "CR 120.3b alice's praetor doubles the poison her Ichor Rats deals bob" $ do
    doubled <- board (Just ("Vorinclex, Monstrous Raider", S.alice)) []
    plain <- board Nothing []
    case (doubled, plain) of
      (Just (_, twice), Just (_, once)) -> do
        Spec.assertEqWith s "twice that many" (poisonOn S.bob twice) 4
        Spec.assertEqWith s "and two without the praetor" (poisonOn S.bob once) 2
        Spec.assertEqWith s "CR 120.3b's poison instead of the life loss" (S.lifeOf S.bob twice) (Just 20)
      _ -> Spec.assertFailure s "fixture did not build both boards"
  -- The putter axis: bob's own praetor HALVES the poison bob receives, because
  -- alice is the one putting it. This is the case a recipient-based reading gets
  -- backwards -- bob is its controller's "you", so it would double instead.
  Spec.it s "CR 120.3b bob's praetor halves the poison he receives" $ do
    halved <- board (Just ("Vorinclex, Monstrous Raider", S.bob)) []
    plain <- board Nothing []
    case (halved, plain) of
      (Just (_, half), Just (_, once)) -> do
        Spec.assertEqWith s "half of two, rounded down" (poisonOn S.bob half) 1
        Spec.assertEqWith s "and two without the praetor" (poisonOn S.bob once) 2
      _ -> Spec.assertFailure s "fixture did not build both boards"
  -- CR 120.3d's creature half, on the same axis. Wall of Stone ({1}{R}{R} Creature
  -- -- Wall 0/8, defender) is the blocker: it survives every reading, so the count
  -- is readable rather than gone with the creature, and its zero power assigns no
  -- damage back for CR 704.5h to act on.
  Spec.it s "CR 120.3d alice's praetor doubles the -1/-1 counters her Ichor Rats causes" $ do
    doubled <- board (Just ("Vorinclex, Monstrous Raider", S.alice)) ["Wall of Stone"]
    plain <- board Nothing ["Wall of Stone"]
    case (doubled, plain) of
      (Just ([wall], twice), Just ([bare], once)) -> do
        Spec.assertEqWith s "twice that many" (shrunk wall twice) 4
        Spec.assertEqWith s "and two without the praetor" (shrunk bare once) 2
        Spec.assertEqWith s "CR 120.3d's counters instead of marked damage" (S.damageOf wall twice) (Just 0)
      _ -> Spec.assertFailure s "fixture did not build both boards"
  -- The creature half's putter axis, and the pair that settles it: the Wall is
  -- BOB's permanent, so a recipient-based reading would double these four times
  -- over. Alice is putting them, so bob's praetor halves them.
  Spec.it s "CR 120.3d bob's praetor halves the counters put on his own Wall of Stone" $ do
    halved <- board (Just ("Vorinclex, Monstrous Raider", S.bob)) ["Wall of Stone"]
    plain <- board Nothing ["Wall of Stone"]
    case (halved, plain) of
      (Just ([wall], half), Just ([bare], once)) -> do
        Spec.assertEqWith s "half of two, rounded down" (shrunk wall half) 1
        Spec.assertEqWith s "and two without the praetor" (shrunk bare once) 2
      _ -> Spec.assertFailure s "fixture did not build both boards"
  -- CR 614.16 versus CR 614.1, which is what CounterCause.ByRule settles here: rule
  -- 120.3's results are dictated by the rules, so Doubling Season -- "if an EFFECT
  -- would put one or more counters on a permanent you control" -- does not reach
  -- them, where the praetor's clauses name a player and do. Bob controls the Season
  -- and the Wall, so the only thing keeping it off is the cause.
  --
  -- Not vacuous: the cases above are the same board with the praetor in the same
  -- seat, and they move the count in both directions.
  Spec.it s "CR 614.16 Doubling Season does not reach the counters damage causes" $ do
    seasoned <- board (Just ("Doubling Season", S.bob)) ["Wall of Stone"]
    plain <- board Nothing ["Wall of Stone"]
    case (seasoned, plain) of
      (Just ([wall], watched), Just ([bare], once)) -> do
        Spec.assertEqWith s "two, not four" (shrunk wall watched) 2
        Spec.assertEqWith s "the same two the bare board shows" (shrunk bare once) 2
      _ -> Spec.assertFailure s "fixture did not build both boards"

-- CR 122.6 with CR 701.53a: the counters an EFFECT says a token enters the
-- battlefield with. "To incubate N, create an Incubator token that enters the
-- battlefield with N +1/+1 counters on it" (CR 701.53a) is one of the two
-- wordings in data/cards that write Parun.Types.EntryRiders' `counters` onto an
-- Effect.Create -- Printlifter Ooze's is the other, in printlifterSpec below, and
-- undying and persist write the rider onto a MoveToZone -- and Eyes of Gitaxias
-- ({2}{U} Sorcery, "Incubate 3. Draw a card.") is the producer picked for it: its
-- other sentence asks for no choice, and its THREE is the count that tells the
-- readings apart.
--
-- Six doubled, one halved and three unreplaced are three different numbers, which
-- is what a board with one or two counters could not say.
--
-- The token is CR 111.10i's predefined Incubator token: a colorless Incubator
-- artifact with "{2}: Transform this token", whose back face is a 0/0 colorless
-- Phyrexian artifact creature named Phyrexian Token. The transform case,
-- data/scenarios/entry-replacement/cr-701-53a-the-doubled-counters-are-the-transformed-token-s-praetor.json,
-- is what makes the count matter rather than merely be readable: a 0/0 wearing these
-- counters is the P/T the rest of the game sees.
--
-- Every assertion reads a permanent on the BATTLEFIELD: a token that left it
-- would cease to exist (CR 111.7) and take the assertion with it.
entryCountersSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
entryCountersSpec s registry = Spec.describe s "The counters a Create says its token enters with (CR 122.6)" $ do
  let incubatorName = CardName.MkCardName (Text.pack "Incubator Token")
      -- BOTH seats hold five untapped Islands, so `caster` moves who is paying and
      -- nothing else; `watcher` seats one printing under one player, and Nothing is
      -- the control board.
      --
      -- The caster's library is stocked because the sorcery's second sentence draws
      -- (CR 104.3c).
      board caster watcher = do
        island <- S.printingOf s registry "Island"
        eyes <- S.printingOf s registry "Eyes of Gitaxias"
        seat <- traverse (\(name, _) -> S.printingOf s registry name) watcher
        let bothSeated = Foldable.foldl' (\g _ -> snd (S.addPermanent island S.bob g)) (S.landsInPlay island 5) [1 .. 5 :: Int]
            seated = case (seat, watcher) of
              (Just printing, Just (_, pid)) -> snd (S.addPermanent printing pid bothSeated)
              _ -> bothSeated
            (held, g1) = S.addHandCard eyes caster seated
            (_, g2) = S.addLibraryCard island caster g1
            after = S.runPure S.identityAnswer g2 (S.cast caster held >> Stack.resolveTop)
        pure (PreventionSpec.newestNamed incubatorName after, after)
      plusOnes = PreventionSpec.countersOn CounterKind.PlusOnePlusOne
  -- CR 614.16 reaches the placement at all, which is the whole of what the rider
  -- being routed through Event.putCounters buys: without it the token arrives with
  -- the three the effect asked for and no praetor can move them.
  Spec.it s "CR 122.6a alice's praetor doubles the three counters her Incubator token enters with" $ do
    (doubledToken, doubled) <- board S.alice (Just ("Vorinclex, Monstrous Raider", S.alice))
    (plainToken, plain) <- board S.alice Nothing
    case (doubledToken, plainToken) of
      (Just twice, Just once) -> do
        Spec.assertEqWith s "twice that many" (plusOnes twice doubled) 6
        Spec.assertEqWith s "and three without the praetor" (plusOnes once plain) 3
      _ -> Spec.assertFailure s "the token did not reach the battlefield"

-- Zameck Guildmage {G}{U} Creature -- Elf Wizard 2/2, whole text: "{G}{U}: This
-- turn, each creature you control enters with an additional +1/+1 counter on it.
-- / {G}{U}, Remove a +1\/+1 counter from a creature you control: Draw a card."
-- (oracle checked on Scryfall 2026-09-05)
--
-- CR 614.3's FLOATING row carrying CR 614.1c's counter rewrite, aimed at other
-- permanents by Filter: Gather Specimens' shape with the rewrite swapped from
-- EntryRewrite.UnderControlOf to EntryRewrite.WithCounters. Every other
-- counter row in data/cards rides the entering permanent's own static ability
-- with Filter.IsSource -- Barkhide Troll's, the counter half of Faerie Squadron's
-- EntryRewrite.EntersWith, and the ones Parun.Engine.Keyword mints for vanishing,
-- fading and modular -- so this is the
-- first row that reads the counter count for a permanent OTHER than the one the
-- row came from.
--
-- The second ability is transcribed too, on
-- CostComponent.RemoveCounters, and is Parun.CostSpec's Zameck Guildmage
-- group rather than this one's: nothing here activates it, so the boards below
-- are unchanged by it.
--
-- THE BOARD: alice's Guildmage plus a Forest, an Island, a Mountain and a Plains
-- -- the ability's {G}{U} and the Goblin Piker's {1}{R} with nothing over -- and
-- bob holds a Piker of his own over a Mountain and a Plains. The three cases
-- below are the SAME board and differ in one action each: whether the ability
-- resolved before the Piker was cast, and whose Piker it was.
zameckGuildmageSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
zameckGuildmageSpec s registry = Spec.describe s "Zameck Guildmage (CR 614.3)" $ do
  let pikerName = CardName.MkCardName (Text.pack "Goblin Piker")
      board = do
        forest <- S.printingOf s registry "Forest"
        island <- S.printingOf s registry "Island"
        mountain <- S.printingOf s registry "Mountain"
        plains <- S.printingOf s registry "Plains"
        guildmage <- S.printingOf s registry "Zameck Guildmage"
        piker <- S.printingOf s registry "Goblin Piker"
        let alicesLands = S.landsFor plains S.alice 1 (S.landsFor mountain S.alice 1 (S.landsFor island S.alice 1 (S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers))))
            lands = S.landsFor plains S.bob 1 (S.landsFor mountain S.bob 1 alicesLands)
            (mageId, withMage) = S.addPermanent guildmage S.alice lands
            (alicesPiker, withAlices) = S.addHandCard piker S.alice withMage
            (bobsPiker, withBobs) = S.addHandCard piker S.bob withAlices
            -- Stocked so CR 104.3c does not decide the last case before its
            -- assertion runs: it advances two whole turns, and both players draw.
            stock g _ = snd (S.addLibraryCard plains S.alice (snd (S.addLibraryCard plains S.bob g)))
            stocked = Foldable.foldl' stock withBobs [1 .. (4 :: Int)]
            ready =
              stocked
                { GameState.turn =
                    (GameState.turn stocked)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
        pure (PreventionSpec.theAbility guildmage, mageId, alicesPiker, bobsPiker, ready)
      -- Activate the first ability and resolve it, which is what installs the row.
      arm (ability, mageId, _, _, ready) =
        S.runPure S.identityAnswer ready (Activate.activateAbility S.alice mageId ability >> Stack.resolveTop)
      castFor pid gs pikerId = S.runPure S.identityAnswer gs (S.cast pid pikerId >> Stack.resolveTop)
  -- THE PROVING CASE. The Piker is printed 2/1 and enters 3/2, the counter being
  -- the observable and the power/toughness what it is for (CR 613.4c layer 7c).
  Spec.it s "CR 614.1c a creature entering after the ability resolved enters with the additional counter" $ do
    built@(_, mageId, alicesPiker, _, _) <- board
    let after = castFor S.alice (arm built) alicesPiker
    case PreventionSpec.newestNamed pikerName after of
      Just oid -> do
        Spec.assertEqWith s "one +1/+1 counter on the Piker that entered" (PreventionSpec.countersOn CounterKind.PlusOnePlusOne oid after) 1
        Spec.assertEqWith s "so the printed 2/1 is a 3/2" (S.powerToughnessOf oid after) (Just (3, 2))
        -- CR 614.1's row replaces an ENTRY, so the permanent that was already on
        -- the battlefield when the ability resolved gets nothing.
        Spec.assertEqWith s "and the Guildmage, already on the battlefield, has none" (PreventionSpec.countersOn CounterKind.PlusOnePlusOne mageId after) 0
      _ -> Spec.assertFailure s "the Piker did not reach the battlefield"
  -- CR 109.5 on an ACTIVATED ability: "you" is the player who activated it, so
  -- the row's Filter.HeldBy Holder.Controller passes over bob's creature. Without this case
  -- a row matching every creature would look identical to the printed one.
  Spec.it s "CR 109.5 the opponent's creature is not one alice controls, so the row passes over it" $ do
    built@(_, _, _, bobsPiker, _) <- board
    let after = castFor S.bob (arm built) bobsPiker
    case PreventionSpec.newestNamed pikerName after of
      Just oid -> do
        Spec.assertEqWith s "no +1/+1 counter on bob's Piker" (PreventionSpec.countersOn CounterKind.PlusOnePlusOne oid after) 0
        Spec.assertEqWith s "so it is the printed 2/1" (S.powerToughnessOf oid after) (Just (2, 1))
      _ -> Spec.assertFailure s "bob's Piker did not reach the battlefield"

-- CR 702.38: amplify, on Feral Throwback ({4}{G}{G} 3/3 Beast, "Amplify 2" and
-- provoke). Its gameplay cases are scenarios under data/scenarios/entry-replacement.
amplifySpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
amplifySpec s _ = Spec.describe s "Amplify (CR 702.38)" $ do
  -- CR 702.38b: "if a creature has multiple instances of amplify, each one
  -- works separately." Asserted at the mint rather than at gameplay level,
  -- because nothing in the pool prints or grants a second instance -- the
  -- footing the bloodthirst group's rule 702.54c case states.
  Spec.it s "CR 702.38b each instance is its own row" $
    Spec.assertEqWith
      s
      "amplify 2 held twice mints two rows"
      (Keyword.Engine.mintedReplacementsFor (Keyword.Amplify 2) 2)
      (replicate 2 (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.RevealAnyNumber (RevealAnyNumber.MkRevealAnyNumber (Filter.Type.Shares Trait.CreatureType Anchor.Source) 2 CoEntering.Unrevealable)))))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Replacement" $ do
  riotSpec s registry
  bloodthirstSpec s registry
  amplifySpec s registry
  stuffyDollSpec s registry
  damageCountersSpec s registry
  entryCountersSpec s registry
  zameckGuildmageSpec s registry
