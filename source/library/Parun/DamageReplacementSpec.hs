{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Replacement over damage rewrites (CR 615.5 through 615.13, CR
-- 614.9 redirection): the amount-capping and counted shields from Divine
-- Deflection on, Spider-Punk's and Selfless Squire's kind, the redirects of
-- Captain's Maneuver and Harm's Way, and the APNAP order of CR 616.1. Split out of
-- Parun.ReplacementSpec, which keeps the machinery.
module Parun.DamageReplacementSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Stack as Stack
import qualified Parun.PreventionSpec as PreventionSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

-- CR 615.10's static shield with an amount, which is the shape neither Fog's
-- blanket prevention nor CR 615.7's countdown can reach: Temple Altisaur ({4}{W}
-- Creature -- Dinosaur 3/4) prints "If a source would deal damage to another
-- Dinosaur you control, prevent all but 1 of that damage" (name, cost, type
-- line, P/T and Oracle text checked against api.scryfall.com 2026-08-29). Its
-- whole text is that one ability, so nothing else on the card can be what these
-- assertions read.
--
-- The rewrite is a FLOOR on what survives rather than a ceiling on what is
-- stopped, and each case below moves exactly one thing off one board:
--
--   * the RECIPIENT, across the printed clause's three narrowings -- "another"
--     (the Altisaur's own damage lands whole), "Dinosaur" (the Goblin Piker's
--     does), and "you control" (bob's Dinosaur's does);
--   * the AMOUNT, an event already at the floor passing through untouched;
--   * the BATCH SIZE, CR 615.10's last sentence -- two simultaneous events each
--     keep their own 1, and nobody is asked which the shield covers;
--   * the SOURCE, over CR 615.12's "can't be prevented", which is what proves
--     the rewrite is a PREVENTION effect (CR 615.1a) rather than an
--     instead-amount that happens to shrink the event: an instead-amount would
--     still cut the Excruciator's 3 to 1, where a prevention prevents none of
--     it.
--
-- Numbers all distinct: the floor is 1, the ordinary hit is 5, the unpreventable
-- one is 3, and the shielded Dinosaur is a 4/4. Damage is settled through
-- Damage.applyDamage rather than a resolution, so nothing has taken priority to
-- run CR 704.3's check and a 4/4 with 5 marked on it is marked rather than dead.
templeAltisaurSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
templeAltisaurSpec s registry = Spec.describe s "Temple Altisaur (CR 615.10)" $ do
  let hit src recipient n =
        DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      withBoard act = do
        plains <- S.printingOf s registry "Plains"
        altisaurPrinting <- S.printingOf s registry "Temple Altisaur"
        raptorPrinting <- S.printingOf s registry "Putrid Raptor"
        pikerPrinting <- S.printingOf s registry "Goblin Piker"
        let base = S.landsInPlay plains 1
            (altisaur, g1) = S.addPermanent altisaurPrinting S.alice base
            (raptor, g2) = S.addPermanent raptorPrinting S.alice g1
            (piker, g3) = S.addPermanent pikerPrinting S.alice g2
            (theirs, g4) = S.addPermanent raptorPrinting S.bob g3
            (source, g5) = S.addPermanent pikerPrinting S.bob g4
        act altisaur raptor piker theirs source g5
  -- The behaviour and the printed clause's three narrowings, off ONE board: the
  -- only difference between the four readings below is which permanent the same
  -- 5 is aimed at.
  Spec.it s "CR 615.10 all but 1 of the 5 is prevented, and only for another Dinosaur alice controls"
    . withBoard
    $ \altisaur raptor piker theirs source board -> do
      let at victim = PreventionSpec.settleDamage S.identityAnswer board [hit source (Recipient.ToCreature victim) 5]
      Spec.assertEqWith s "setup: the shielded Dinosaur is a 4/4" (S.powerToughnessOf raptor board) (Just (4, 4))
      Spec.assertEqWith s "1 of the 5 is marked on the Dinosaur beside it" (S.damageOf raptor (at raptor)) (Just 1)
      Spec.assertEqWith s "the Altisaur is not \"another\", so its own 5 lands whole" (S.damageOf altisaur (at altisaur)) (Just 5)
      Spec.assertEqWith s "the Goblin Piker is no Dinosaur, so its 5 lands whole" (S.damageOf piker (at piker)) (Just 5)
      Spec.assertEqWith s "and bob's Dinosaur is not one alice controls" (S.damageOf theirs (at theirs)) (Just 5)
  -- The AMOUNT, one field of the event over: an event already at the floor is
  -- handed back untouched rather than shrunk or dropped, which is the half of
  -- the rewrite a "prevent all" reading cannot produce.
  Spec.it s "CR 615.10 an event already at the floor passes through whole"
    . withBoard
    $ \_ raptor _ _ source board -> do
      let after = PreventionSpec.settleDamage S.identityAnswer board [hit source (Recipient.ToCreature raptor) 1]
      Spec.assertEqWith s "the lone 1 is marked, nothing having been prevented" (S.damageOf raptor after) (Just 1)
  -- CR 615.10's last sentence -- the shield "will apply separately to damage
  -- from other applicable events that would happen at the same time" -- which is
  -- the rule stating the OPPOSITE of CR 615.7 for a static shield: two
  -- simultaneous events each keep their own 1, where a countdown of 1 would have
  -- covered one of them and asked which. Hence no AllocateDamage: with no supply
  -- to divide there is nothing to decide, and Replacement.remainingOf giving this
  -- rewrite one is what that negative catches.
  Spec.it s "CR 615.10 two simultaneous events each keep 1, and nothing is asked"
    . withBoard
    $ \_ raptor _ theirs source board -> do
      let batch = [hit source (Recipient.ToCreature raptor) 5, hit theirs (Recipient.ToCreature raptor) 3]
          after = PreventionSpec.settleDamage S.identityAnswer board batch
      Spec.assertEqWith s "1 from each event is marked, so 2 in all" (S.damageOf raptor after) (Just 2)
      Spec.assertEqWith s "and both events happened, each at 1" (fmap DamageEvent.amount (S.damageEventsOf after)) [1, 1]
      Spec.assertBool
        s
        (not (PreventionSpec.wasAskedToAllocateDamage (PreventionSpec.answersFor S.identityAnswer board (Damage.applyDamage Settle.none batch))))
        "no AllocateDamage was raised: a static shield allocates nothing across a batch"

-- CR 702.64 absorb, which is CR 615.10's static shield read from the other end:
-- rule 702.64a's "prevent N of that damage" is a CEILING on what is stopped where
-- Temple Altisaur's is a FLOOR on what survives.
--
-- Lymph Sliver {4}{W} Creature -- Sliver 3/3 prints "All Sliver creatures have
-- absorb 1." and nothing else (name, cost, type line, P\/T and Oracle text
-- checked against api.scryfall.com 2026-09-17), so nothing else on the card can
-- be what these assertions read. It is the only paper printing of the keyword,
-- which makes absorb a GRANTED ability here in every case: the row is minted off
-- Parun.Engine.Projection's characteristics rather than off a printed keyword, and
-- "All Sliver creatures" reaches the Lymph Sliver itself.
--
-- Each case below moves exactly one thing off one board:
--
--   * the RECIPIENT, over the grant's quality -- the Goblin Piker is no Sliver
--     and its damage lands whole;
--   * the AMOUNT, an event at or under the ceiling being prevented whole (CR
--     615.6) rather than shrunk;
--   * the SOURCE, CR 702.64b's "it will apply separately to damage from other
--     sources" -- a second source's event is cut by the full 1 again, where a CR
--     615.7 countdown of 1 would have been spent by the first.
--
-- Numbers all distinct: the ceiling is 1, the first hit 3, the second 4, and both
-- Slivers are 3/3, so damage is settled through Damage.applyDamage with no
-- priority in between and CR 704.3 never runs.
absorbSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
absorbSpec s registry = Spec.describe s "Absorb (CR 702.64)" $ do
  let hit src recipient n =
        DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      withBoard act = do
        plains <- S.printingOf s registry "Plains"
        lymphPrinting <- S.printingOf s registry "Lymph Sliver"
        venserPrinting <- S.printingOf s registry "Venser's Sliver"
        pikerPrinting <- S.printingOf s registry "Goblin Piker"
        giantPrinting <- S.printingOf s registry "Hill Giant"
        let base = S.landsInPlay plains 1
            (lymph, g1) = S.addPermanent lymphPrinting S.alice base
            (venser, g2) = S.addPermanent venserPrinting S.alice g1
            (piker, g3) = S.addPermanent pikerPrinting S.alice g2
            (source, g4) = S.addPermanent pikerPrinting S.bob g3
            (other, g5) = S.addPermanent giantPrinting S.bob g4
        act lymph venser piker source other g5
  -- The behaviour and the grant's quality, off ONE board: the only difference
  -- between the three readings is which permanent the same 3 is aimed at.
  Spec.it s "CR 702.64a 1 of the 3 is prevented, and only for a Sliver"
    . withBoard
    $ \lymph venser piker source _ board -> do
      let at victim = PreventionSpec.settleDamage S.identityAnswer board [hit source (Recipient.ToCreature victim) 3]
      Spec.assertEqWith s "2 of the 3 is marked on the other Sliver" (S.damageOf venser (at venser)) (Just 2)
      Spec.assertEqWith s "and on the Lymph Sliver itself, which \"all Sliver creatures\" reaches" (S.damageOf lymph (at lymph)) (Just 2)
      Spec.assertEqWith s "the Goblin Piker is no Sliver, so its 3 lands whole" (S.damageOf piker (at piker)) (Just 3)
  -- The AMOUNT, one field of the event over: an event at the ceiling is prevented
  -- WHOLE (CR 615.6) rather than handed back at 0, which is the half a
  -- "prevent all but N" reading gets backwards.
  Spec.it s "CR 702.64a an event at the ceiling never happens"
    . withBoard
    $ \_ venser _ source _ board -> do
      let after = PreventionSpec.settleDamage S.identityAnswer board [hit source (Recipient.ToCreature venser) 1]
      Spec.assertEqWith s "nothing is marked" (S.damageOf venser after) (Just 0)
      Spec.assertEqWith s "and no damage event happened at all" (fmap DamageEvent.amount (S.damageEventsOf after)) []
  -- CR 702.64b's own sentence -- "it will apply separately to damage from other
  -- sources" -- read over two events one after the other in the same turn: the
  -- second source's 4 loses the full 1 again.
  --
  -- What this case does NOT tell apart is the CR 615.7 reading: a keyword's row is
  -- re-minted off the projection for each application, so a countdown would be
  -- whole again by the second settlement and cut it to 3 as well. The case below,
  -- where both events are in ONE batch, is the one that discriminates, and the
  -- mutation to PreventNext reddens it alone.
  Spec.it s "CR 702.64b a second source in the same turn is cut by the full 1 again"
    . withBoard
    $ \_ venser _ source other board -> do
      let first_ = PreventionSpec.settleDamage S.identityAnswer board [hit source (Recipient.ToCreature venser) 3]
          after = PreventionSpec.settleDamage S.identityAnswer first_ [hit other (Recipient.ToCreature venser) 4]
      Spec.assertEqWith s "the first source's 3 was cut to 2" (S.damageOf venser first_) (Just 2)
      Spec.assertEqWith s "and the second's 4 to 3, so 5 in all rather than 6" (S.damageOf venser after) (Just 5)

-- CR 615.12's damage that "can't be prevented", whose one producer in the pool
-- is Spider-Punk ({1}{R} Legendary Creature -- Spider Human Hero 2/1, Marvel's
-- Spider-Man 92), set against a COUNTDOWN shield, Mending Hands ("Prevent the
-- next 4 damage that would be dealt to any target this turn"). Fog and Selfless
-- Squire install prevention rows too, but CR 615.7's remaining amount is what
-- clause 3 is about, and the countdown producers in data/cards/ are Mending
-- Hands, Healing Grace, Test of Faith and Decorated Griffin -- Mending Hands
-- being the one that narrows nothing else.
--
-- The rule's first and third clauses: the damage is dealt in full though an
-- applicable shield is there, and "existing damage prevention shields won't be
-- reduced by damage that can't be prevented" -- the shield read here is the
-- countdown amount that sentence names, and every case below asserts it
-- untouched, which is what keeps the middle clause's application from
-- over-reaching into it. The MIDDLE clause is shieldCounterSpec's, where CR
-- 122.1c's amount-independent counter removal makes it observable.
--
-- The MIDDLE clause's other half -- CR 615.5's authored rider, which an
-- amount-scaled one (testOfFaithSpec above) cannot show at a prevented amount of
-- 0 -- is phantomTigerSpec's, on this same Spider-Punk pairing.
--
-- EVERY case here has a CONTROL on a board that differs in Spider-Punk and in
-- nothing else, so no assertion can pass because the damage would have got
-- through anyway: the control board's shield genuinely prevents it. The first
-- case's control is the scenario
-- cr-615-12-the-unreduced-shield-still-covers-the-next-2-once-spider-punk-is-gone--control;
-- the second runs literally the same script over both boards.
--
-- The DAMAGE BATCHES are hand-built and the SPELL is not, for mendingHandsSpec's
-- reason: casting Mending Hands for real is what proves the card, while reaching
-- a real two-attacker combat batch would mean driving a whole combat phase to
-- produce a fixture these assertions read straight off.
spiderPunkSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spiderPunkSpec s registry = Spec.describe s "Spider-Punk (CR 615.12)" $ do
  let hit src recipient n =
        DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      -- alice's Piker is shielded by a Mending Hands she really casts on it;
      -- bob's TWO Pikers are the sources of the hand-built events. Two of them
      -- rather than one because CR 615.7's choice clause is conditioned on
      -- "damage ... by two or more applicable sources at the same time", which
      -- one source repeated does not satisfy on the rule's letter.
      --
      -- The Spider-Punks ride out as a LIST -- singleton or empty -- so both
      -- boards can be driven by one script, and destroying "the Punks" is a
      -- no-op on the control.
      withBoard act = do
        plains <- S.printingOf s registry "Plains"
        pikerPrinting <- S.printingOf s registry "Goblin Piker"
        mendingHands <- S.printingOf s registry "Mending Hands"
        punkPrinting <- S.printingOf s registry "Spider-Punk"
        let build withPunk =
              let base = S.landsInPlay plains 1
                  (victim, g1) = S.addPermanent pikerPrinting S.alice base
                  (attacker, g2) = S.addPermanent pikerPrinting S.bob g1
                  (other, g3) = S.addPermanent pikerPrinting S.bob g2
                  (punk, g4) = S.addPermanent punkPrinting S.alice g3
                  (punks, g5) = if withPunk then ([punk], g4) else ([], g3)
                  (g6, spellId) = S.handOne mendingHands g5
               in (victim, attacker, other, punks, PreventionSpec.castAndResolve (PreventionSpec.aimCreature victim) g6 spellId)
        act build
  -- CR 615.12's first and third clauses on one board. The shield is applicable
  -- and is still applied -- CR 615.12a gives it exactly one application, which
  -- is why this terminates -- but it prevents none of the damage, and it is not
  -- reduced by damage it could not prevent.
  Spec.it s "CR 615.12 with Spider-Punk the same 3 lands in full, and the shield is not reduced"
    . withBoard
    $ \build -> do
      let (victim, attacker, _, _, shielded) = build True
          after = PreventionSpec.settleDamage S.identityAnswer shielded [hit attacker (Recipient.ToCreature victim) 3]
      Spec.assertEqWith s "setup: the same shield is on the same creature" (PreventionSpec.shieldsLeft shielded) [4]
      Spec.assertEqWith s "the whole 3 is marked on the shielded creature" (S.damageOf victim after) (Just 3)
      Spec.assertEqWith s "and the event happened, at its full amount" (amounts after) [3]
      Spec.assertEqWith s "the shield still holds all 4" (PreventionSpec.shieldsLeft after) [4]
  -- The ELISION half, and the CR 615.7 prompt's other gate: two applicable
  -- sources deal damage to the shielded creature at the same time, and the rule
  -- gives its controller the choice of which the shield prevents -- but only
  -- when that choice can change the board. It cannot here, since an
  -- unpreventable batch costs THIS shield nothing in any order (CR 615.12's last
  -- sentence), so nothing is asked and the whole 8 lands either way. A CR 122.1c
  -- shield counter is the opposite and is asked about, since the rule's middle
  -- clause spends it either way -- shieldCounterSpec's CR 101.4c pair.
  Spec.it s "CR 615.12 / 615.7 an unpreventable batch asks the shielded creature's controller nothing"
    . withBoard
    $ \build -> do
      let (victim, attacker, other, _, shielded) = build True
          (controlVictim, controlAttacker, controlOther, _, controlShielded) = build False
          batch = [hit attacker (Recipient.ToCreature victim) 5, hit other (Recipient.ToCreature victim) 3]
          controlBatch = [hit controlAttacker (Recipient.ToCreature controlVictim) 5, hit controlOther (Recipient.ToCreature controlVictim) 3]
      Spec.assertBool
        s
        (PreventionSpec.wasAskedToAllocateDamage (PreventionSpec.answersFor S.identityAnswer controlShielded (Damage.applyDamage Settle.none controlBatch)))
        "setup: without Spider-Punk 4 cannot cover 5 and 3, so alice is asked"
      Spec.assertBool
        s
        (not (PreventionSpec.wasAskedToAllocateDamage (PreventionSpec.answersFor S.identityAnswer shielded (Damage.applyDamage Settle.none batch))))
        "no AllocateDamage was raised: no division of unpreventable damage spends the shield"
      let after = PreventionSpec.settleDamage S.identityAnswer shielded batch
      Spec.assertEqWith s "both events happened in full" (amounts after) [5, 3]
      Spec.assertEqWith s "the whole 8 is marked" (S.damageOf victim after) (Just 8)
      Spec.assertEqWith s "and the shield is untouched" (PreventionSpec.shieldsLeft after) [4]

-- CR 615.12 NARROWED, whose producer is Excruciator ({6}{R}{R} Creature --
-- Avatar 7/7, Ravnica: City of Guilds 121, "Damage that would be dealt by this
-- creature can't be prevented"). Spider-Punk's sentence names no quality of the
-- damage and this one names its SOURCE -- CR 120.1's "an object that deals
-- damage is the source of that damage", which is Parun.Types.DamagePattern's
-- `whatSource`.
--
-- alice's Goblin Piker is shielded by a Mending Hands she really casts on it,
-- and bob controls Excruciator AND a Goblin Piker. The case sends the
-- Excruciator's 3 into that one shield, and it lands whole and costs the shield
-- nothing; the scenario
-- cr-615-7-the-shield-still-prevents-a-non-excruciator-source-s-3-whole is its
-- control, another source's 3 prevented whole beside the same Excruciator. The
-- one-batch case is the scenario
-- cr-615-12-one-batch-the-excruciator-s-7-lands-and-the-piker-s-2-is-prevented.
--
-- The DAMAGE BATCH is hand-built and the SPELL is not, for spiderPunkSpec's
-- reason: the shield's remaining 4 is read straight off the store, which no
-- scenario check (no `View` of a shield's amount) can state.
excruciatorSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
excruciatorSpec s registry = Spec.describe s "Excruciator (CR 615.12)" $ do
  let hit src recipient n =
        DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      withBoard act = do
        plains <- S.printingOf s registry "Plains"
        pikerPrinting <- S.printingOf s registry "Goblin Piker"
        mendingHands <- S.printingOf s registry "Mending Hands"
        excruciator <- S.printingOf s registry "Excruciator"
        let base = S.landsInPlay plains 1
            (victim, g1) = S.addPermanent pikerPrinting S.alice base
            (piker, g2) = S.addPermanent pikerPrinting S.bob g1
            (avatar, g3) = S.addPermanent excruciator S.bob g2
            (g4, spellId) = S.handOne mendingHands g3
        act victim piker avatar (PreventionSpec.castAndResolve (PreventionSpec.aimCreature victim) g4 spellId)
  -- CR 615.12 for the source the clause names: the same shield, on the same
  -- creature, on the same board, prevents none of the Excruciator's 3 and is not
  -- reduced by it.
  Spec.it s "CR 615.12 the Excruciator's 3 lands in full, and the shield is not reduced"
    . withBoard
    $ \victim _ avatar shielded -> do
      let after = PreventionSpec.settleDamage S.identityAnswer shielded [hit avatar (Recipient.ToCreature victim) 3]
      Spec.assertEqWith s "setup: the same shield is on the same creature" (PreventionSpec.shieldsLeft shielded) [4]
      Spec.assertEqWith s "the whole 3 is marked on the shielded creature" (S.damageOf victim after) (Just 3)
      Spec.assertEqWith s "and the event happened, at its full amount" (amounts after) [3]
      Spec.assertEqWith s "the shield still holds all 4" (PreventionSpec.shieldsLeft after) [4]

-- CR 615.12 narrowed on TWO axes at once, whose producer is Questing Beast
-- ({2}{G}{G} Legendary Creature -- Beast 4/4, Throne of Eldraine 171, "Combat
-- damage that would be dealt by creatures you control can't be prevented").
-- Excruciator's clause above names ONE object (Filter.IsSource) and says nothing
-- about the kind; this one names a SET by characteristic and pins CR 120.1's
-- source to CR 510.2's combat damage, so it is the pool's one statement of CR
-- 615.12 where both `whichKind` and a characteristic `whatSource` have to be
-- read -- Excruciator's and Malignus' write IsSource and Spider-Punk's writes
-- neither field.
--
-- CR 109.5: the "you" inside whatSource is the ABILITY'S SOURCE's controller,
-- which is the Maybe ObjectId Parun.Engine.PlayerEffect.unpreventable threads out
-- beside each pattern -- bob's, and not the shielded creature's controller.
--
-- ONE board carries both cases, excruciatorSpec's design and for its reason:
-- alice's Goblin Piker is shielded by a Mending Hands she really casts on it,
-- alice controls a SECOND Piker, and bob controls a Piker and the Beast. The two
-- controls -- another controller's creature's combat damage, and the same
-- creature's noncombat damage, both prevented -- are the scenarios
-- cr-615-7-combat-damage-from-a-creature-the-beast-s-controller-does-not-control-is-prevented
-- and cr-615-7-noncombat-damage-from-a-creature-the-beast-s-controller-controls-is-prevented.
--
-- The DAMAGE BATCHES are hand-built and the SPELL is not, for spiderPunkSpec's
-- reason: that is what lets a case name DamageKind.Combat without driving a
-- whole combat phase to produce a fixture these assertions read straight off.
questingBeastSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
questingBeastSpec s registry = Spec.describe s "Questing Beast (CR 615.12)" $ do
  let hit kind src recipient n =
        DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing kind False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      withBoard act = do
        plains <- S.printingOf s registry "Plains"
        pikerPrinting <- S.printingOf s registry "Goblin Piker"
        mendingHands <- S.printingOf s registry "Mending Hands"
        questingBeast <- S.printingOf s registry "Questing Beast"
        let base = S.landsInPlay plains 1
            (victim, g1) = S.addPermanent pikerPrinting S.alice base
            (hers, g2) = S.addPermanent pikerPrinting S.alice g1
            (his, g3) = S.addPermanent pikerPrinting S.bob g2
            (_, g4) = S.addPermanent questingBeast S.bob g3
            (g5, spellId) = S.handOne mendingHands g4
        act victim hers his (PreventionSpec.castAndResolve (PreventionSpec.aimCreature victim) g5 spellId)
  -- THE CARD: the same shield, the same creature, the same 3, and the source is
  -- now a creature BOB controls. It lands whole and the shield is not reduced
  -- (CR 615.12's last sentence).
  --
  -- Bob's GOBLIN PIKER and not the Beast itself, which is what separates this
  -- clause from Excruciator's: an engine reading whatSource as Filter.IsSource
  -- would prevent this damage.
  Spec.it s "CR 615.12 combat damage from a creature the Beast's controller DOES control lands in full"
    . withBoard
    $ \victim _ his shielded -> do
      let after = PreventionSpec.settleDamage S.identityAnswer shielded [hit DamageKind.Combat his (Recipient.ToCreature victim) 3]
      Spec.assertEqWith s "setup: the same shield is on the same creature" (PreventionSpec.shieldsLeft shielded) [4]
      Spec.assertEqWith s "the whole 3 is marked on the shielded creature" (S.damageOf victim after) (Just 3)
      Spec.assertEqWith s "and the event happened, at its full amount" (amounts after) [3]
      Spec.assertEqWith s "the shield still holds all 4" (PreventionSpec.shieldsLeft after) [4]
  -- Both directions in ONE batch, which is what makes the narrowing a per-EVENT
  -- fact rather than a per-board one, exactly as excruciatorSpec's third case is.
  --
  -- The two amounts DIFFER, and that is what makes the case discriminate: with 3
  -- and 3 an engine that had the two events exactly backwards would leave the
  -- same board and every assertion here would pass on it.
  Spec.it s "CR 615.12 one batch: bob's Piker's combat 3 lands and alice's Piker's combat 2 is prevented"
    . withBoard
    $ \victim hers his shielded -> do
      let after = PreventionSpec.settleDamage S.identityAnswer shielded [hit DamageKind.Combat his (Recipient.ToCreature victim) 3, hit DamageKind.Combat hers (Recipient.ToCreature victim) 2]
      Spec.assertEqWith s "only bob's Piker's event happened" (amounts after) [3]
      Spec.assertEqWith s "so only its 3 is marked" (S.damageOf victim after) (Just 3)
      Spec.assertEqWith s "and only alice's Piker's 2 came off the shield" (PreventionSpec.shieldsLeft after) [2]

-- CR 615.1 / 609.7b again, on two axes at once: a shield that names its source by
-- CHARACTERISTIC and narrows by DAMAGE KIND. Its producer is Moonmist ({1}{G}
-- Instant, "Transform all Humans. Prevent all combat damage that would be dealt
-- this turn by creatures other than Werewolves and Wolves"). Luminesce with a
-- subtype EXCLUSION where Luminesce has a colour list, plus the kind narrowing
-- Luminesce's card has not.
--
-- THE VACUITY TRAP is that "prevented" and "prevents everything" leave the same
-- board when every source matches or none does, so the batch carries THREE
-- sources whose readings all differ: a Wolf (Russet Wolves), a Werewolf (Tovolar,
-- Dire Overlord) and neither (Goblin Piker). The discriminating assertion is on
-- the SURVIVING EVENTS' SOURCE IDS rather than on alice's life, because the Wolf
-- and the Werewolf deal the same 3: a life total cannot tell "Werewolf dropped
-- from the Or" from "Wolf dropped from the Or", and would pass under either.
--
-- Tovolar's front face is a Human Werewolf, so Moonmist's OWN first sentence
-- names him -- and CR 702.145b's third static ability refuses it
-- (data/scenarios/daytime is the proof). Nothing here rests on which way that
-- goes: the damage amounts are hand-built rather than read off power, and both
-- of his faces are Werewolves.
--
-- The DAMAGE BATCH is hand-built and the SPELL is not, for mendingHandsSpec's
-- reason.
--
-- The card's `HasCardType Creature` conjunct ("by CREATURES other than ...") is a
-- REGRESSION FENCE here rather than a proved behaviour: deleting it leaves the
-- whole suite green, because CR 510.1a makes attacking and blocking creatures the
-- only assigners of combat damage, so no rules-legal board separates the two
-- readings. It is written because a hand-built batch like this one can name a
-- Forest as a Combat source, and the card file should say what the card says.
moonmistSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
moonmistSpec s registry = Spec.describe s "Moonmist (CR 615.1, CR 609.7b)" $ do
  let hit kind src n = DamageEvent.MkDamageEvent src (Recipient.ToPlayer S.alice) n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing kind False
      sources gs = fmap DamageEvent.source (S.damageEventsOf gs)
      withBoard act = do
        forest <- S.printingOf s registry "Forest"
        wolfPrinting <- S.printingOf s registry "Russet Wolves"
        werewolfPrinting <- S.printingOf s registry "Tovolar, Dire Overlord"
        pikerPrinting <- S.printingOf s registry "Goblin Piker"
        moonmist <- S.printingOf s registry "Moonmist"
        let base = S.landsInPlay forest 2
            (wolf, g1) = S.addPermanent wolfPrinting S.bob base
            (werewolf, g2) = S.addPermanent werewolfPrinting S.bob g1
            (piker, g3) = S.addPermanent pikerPrinting S.bob g2
            (g4, spellId) = S.handOne moonmist g3
        act wolf werewolf piker (PreventionSpec.castAndResolve S.castAnswer g4 spellId)
  Spec.it s "CR 615.1 the Piker's combat 2 is prevented and the Wolf's and the Werewolf's 3s land"
    . withBoard
    $ \wolf werewolf piker shielded -> do
      let batch = [hit DamageKind.Combat wolf 3, hit DamageKind.Combat werewolf 3, hit DamageKind.Combat piker 2]
          after = S.runPure S.identityAnswer shielded (Damage.applyDamage Settle.none batch)
      -- The behavioural assertion leads, so no proxy below it can absorb a
      -- mutation to the card's filter and report itself instead.
      Spec.assertEqWith s "the Wolf's and the Werewolf's events happened, the Piker's did not" (sources after) [wolf, werewolf]
      Spec.assertEqWith s "so alice loses 3 and 3 and no more" (S.lifeOf S.alice after) (Just 14)
      Spec.assertEqWith s "supporting: the shield is a floating replacement" (Foldable.length (StoredEffects.replacements (GameState.stored shielded))) 1
      Spec.assertEqWith s "supporting: alice started on 20" (S.lifeOf S.alice shielded) (Just 20)
      Spec.assertEqWith s "and it lasts the turn rather than being used up (CR 615.3)" (Foldable.length (StoredEffects.replacements (GameState.stored after))) 1
  -- The KIND half, which luminesceSpec's card cannot reach: the very same Piker
  -- dealing the very same 2 as NONCOMBAT damage is not prevented. A card file that
  -- dropped whichKind passes the case above and fails this one.
  Spec.it s "CR 615.1 the same source's NONCOMBAT 2 is not prevented"
    . withBoard
    $ \_ _ piker shielded -> do
      let after = S.runPure S.identityAnswer shielded (Damage.applyDamage Settle.none [hit DamageKind.Noncombat piker 2])
      Spec.assertEqWith s "the event happened" (sources after) [piker]
      Spec.assertEqWith s "and alice took it" (S.lifeOf S.alice after) (Just 18)

-- CR 615.13's trigger read BLIND to which prevention applied: Selfless Squire
-- ({3}{W} Creature -- Human Soldier 1/1, Flash, "When this creature enters, prevent all
-- damage that would be dealt to you this turn. Whenever damage that would be
-- dealt to you is prevented, put that many +1/+1 counters on this creature").
--
-- Four properties, and between them they are the rule: a prevention that
-- prevents something fires the ability, the ability is handed HOW MUCH was
-- prevented, one prevention effect across several SIMULTANEOUS events fires it
-- ONCE, and damage prevented to a permanent is not damage prevented to a player.
-- The first four are scenarios (data/scenarios/damage-replacement/cr-615-13-*,
-- from "whole card" through "someone else's prevention"); the case left here
-- is the shield spanning two players (CR 109.5, #3079), not part of that move.
selflessSquireSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
selflessSquireSpec s registry = Spec.describe s "Selfless Squire (CR 615.13)" $ do
  let hit src recipient n =
        DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      -- Settle one damage batch, then let whatever it triggered go on the stack
      -- and resolve. One trigger per pass, which is all any case here makes.
      strikeAndSettle gs batch =
        let dealt = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none batch >> Engine.settleForPriority)
         in (dealt, S.runPure S.identityAnswer dealt Stack.resolveTop)
  -- CR 109.5's relation, read alongside CR 615.13's amount: Selfless Squire's
  -- condition says "damage that would be dealt to YOU", and alice is its only
  -- "you" -- so a shield admitting MORE than alice must bind only her share,
  -- never the total it stopped for everyone it covers.
  --
  -- Synthetic Impartial Ward ({1}{W} Instant, "Prevent the next 10 damage that
  -- would be dealt to any player this turn") is the producer: no card in
  -- data/cards/ writes a PreventNextDamage/PreventAllDamage shield whose player
  -- half admits more than one player -- every whoRecipient in the pool is You
  -- (divine-deflection, comeuppance, synthetic-communal-bulwark,
  -- synthetic-parting-ward, ajani-steadfast, pariah), and Scryfall o:"prevent" o:"any player"
  -- o:"this turn" and o:"damage that would be dealt to an opponent",
  -- 2026-09-03, neither hit a shield of this shape (#3079).
  --
  -- Distinct shares -- alice's 2, bob's 4 -- so a sum (6) cannot be mistaken
  -- for her own (2), and the Squire is put on directly so only the Ward's
  -- shield is in play.
  Spec.it s "CR 109.5 a shield spanning two players binds only the relation's own share, not their sum (#3079)" $ do
    plains <- S.printingOf s registry "Plains"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    squirePrinting <- S.printingOf s registry "Selfless Squire"
    ward <- S.printingOf s registry "Synthetic Impartial Ward"
    let base = S.landsInPlay plains 2
        (attacker, g1) = S.addPermanent pikerPrinting S.bob base
        (squire, g2) = S.addPermanent squirePrinting S.alice g1
        (g3, spellId) = S.handOne ward g2
        shielded = PreventionSpec.castAndResolve S.identityAnswer g3 spellId
        batch = [hit attacker (Recipient.ToPlayer S.alice) 2, hit attacker (Recipient.ToPlayer S.bob) 4]
        (dealt, after) = strikeAndSettle shielded batch
    Spec.assertEqWith s "setup: the Ward installed a floating shield holding 10" (PreventionSpec.shieldsLeft shielded) [10]
    Spec.assertEqWith s "both shares were prevented whole" (amounts after) []
    -- The record the binding reads: ONE prevention, holding each player's own
    -- share -- not one row per player.
    Spec.assertEqWith
      s
      "one prevention was recorded, holding each player's share"
      (fmap DamagePrevented.amounts (PreventionSpec.preventionsRecorded after))
      [Map.singleton attacker (Map.fromList [(Recipient.ToPlayer S.alice, 2), (Recipient.ToPlayer S.bob, 4)])]
    Spec.assertEqWith s "exactly one trigger was gathered" (Foldable.length (TurnRegisters.stack (GameState.turn dealt))) 1
    -- The discriminating assertion: alice's OWN 2, never the application's 6.
    -- An eventBindings that does not re-ask the relation sums the whole record
    -- and puts 6 counters on instead.
    Spec.assertEqWith s "so the Squire counts alice's 2, not alice-and-bob's 6" (PreventionSpec.countersOn CounterKind.PlusOnePlusOne squire after) 2
    Spec.assertEqWith s "leaving the 1/1 a 3/3" (S.powerToughnessOf squire after) (Just (3, 3))

-- Every floating redirection row, as (kind, source side, destination). The three
-- things Resolve bakes, read back off the store: a case that asserted only on
-- where the damage landed could not tell a redirect aimed at the right creature
-- from one that always aims at the first attacker.
redirectRows :: GameState.GameState -> [(Maybe DamageKind.DamageKind, Maybe Recipient.Recipient, RedirectDestination.RedirectDestination Recipient.Recipient)]
redirectRows gs = do
  active <- StoredEffects.replacements (GameState.stored gs)
  case ActiveReplacement.effect active of
    ReplacementEffect.DamageR (DamageR.MkDamageR pat (DamageRewrite.Redirect dest) _ _ _) -> pure (DamagePattern.whichKind pat, DamagePattern.whichRecipient pat, dest)
    _ -> []

-- Every floating COUNTED redirection row, as (remaining, source side, destination,
-- watched source): redirectRows' twin for DamageRewrite.RedirectNext, read back
-- off the store so a case can tell a spent row from one never installed.
countedRedirectRows :: GameState.GameState -> [(Natural.Natural, Maybe Recipient.Recipient, RedirectDestination.RedirectDestination Recipient.Recipient, Maybe ObjectId.ObjectId)]
countedRedirectRows gs = do
  active <- StoredEffects.replacements (GameState.stored gs)
  case ActiveReplacement.effect active of
    ReplacementEffect.DamageR (DamageR.MkDamageR pat (DamageRewrite.RedirectNext remaining dest) _ _ _) -> pure (remaining, DamagePattern.whichRecipient pat, dest, DamagePattern.whichSource pat)
    _ -> []

-- Aim Harm's Way at bob and choose `src` as CR 609.7a's source.
aimAtBobChoosing :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtBobChoosing src p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter (== Recipient.ToPlayer S.bob) . snd) sets
  Prompt.ChooseDamageSource _ _ _ candidates ->
    Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find (== src) (NonEmpty.toList candidates))
  _ -> S.identityAnswer p

-- Spend a contested countdown on the batch's hits in `wanted` order, by
-- RECIPIENT.
orderedBy :: [Recipient.Recipient] -> Prompt.Prompt r -> r
orderedBy wanted p = case p of
  Prompt.AllocateDamage _ _ _ events share ->
    S.allocateInOrder (\e -> Maybe.fromMaybe (Foldable.length wanted) (List.elemIndex (DamageEvent.target e) wanted)) events share
  _ -> S.identityAnswer p

-- CR 614.9's redirection between two TARGETED players with a counted X, whose
-- producer is Captain's Maneuver ({X}{R}{W} Instant: "The next X damage that
-- would be dealt to target creature, planeswalker, or player this turn is dealt
-- to another target creature, planeswalker, or player instead."; name, cost,
-- type line and Oracle text checked against api.scryfall.com 2026-09-30).
--
-- Three seats, so bob can leave the game without ending it; carol's Piker is
-- the source, so bob's leaving takes nothing of the board with him. alice casts
-- it at X=2, from herself to bob.
captainsManeuverSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
captainsManeuverSpec s registry = Spec.describe s "Captain's Maneuver (CR 614.9, CR 615.7)" $ do
  let hit src recipient n = DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      strike src recipient n g = S.runPure S.identityAnswer g (Damage.applyDamage Settle.none [hit src recipient n])
      board = do
        mountain <- S.printingOf s registry "Mountain"
        plains <- S.printingOf s registry "Plains"
        piker <- S.printingOf s registry "Goblin Piker"
        maneuver <- S.printingOf s registry "Captain's Maneuver"
        let lands = S.landsFor plains S.alice 1 (S.landsFor mountain S.alice 3 S.threePlayerGame)
            (attacker, g1) = S.addPermanent piker S.carol lands
            (maneuverId, g2) = S.addHandCard maneuver S.alice g1
            ready =
              g2
                { GameState.turn =
                    (GameState.turn g2)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            redirected = S.runPure aimAliceToBobAtTwo ready (S.cast S.alice maneuverId >> Stack.resolveTop)
        pure (attacker, redirected)
  Spec.it s "CR 614.9 the next 2 of carol's 5 to alice is dealt to bob instead" $ do
    (attacker, redirected) <- board
    let after = strike attacker (Recipient.ToPlayer S.alice) 5 redirected
    Spec.assertEqWith s "bob, the other target, takes the 2 that moved" (S.lifeOf S.bob after) (Just 18)
    Spec.assertEqWith s "alice takes the remaining 3" (S.lifeOf S.alice after) (Just 17)
    Spec.assertEqWith s "setup: one counted row of 2, from alice to bob" (countedRedirectRows redirected) [(2, Just (Recipient.ToPlayer S.alice), RedirectDestination.Fixed (Recipient.ToPlayer S.bob), Nothing)]

-- Captain's Maneuver at X=2, `from` at alice and `to` at bob, each filtered
-- out of its offered set rather than built.
aimAliceToBobAtTwo :: Prompt.Prompt r -> r
aimAliceToBobAtTwo p = case p of
  Prompt.ChooseX {} -> XDecision.Announces 2
  Prompt.ChooseTargets _ _ _ sets ->
    Map.mapWithKey (\slot (_, legal) -> Set.filter (== Recipient.ToPlayer (if slot == SlotName.MkSlotName (Text.pack "from") then S.alice else S.bob)) legal) sets
  _ -> S.identityAnswer p

-- CR 614.9's redirection over a DESCRIBED recipient side with CR 615.7's
-- countdown and CR 609.7a's chosen source, whose producer is Harm's Way ({W}
-- Instant: "The next 2 damage that a source of your choice would deal to you
-- and/or permanents you control this turn is dealt to any target instead.";
-- name, cost, type line and Oracle text checked against api.scryfall.com
-- 2026-09-03).
--
-- Divine Deflection's recipient side on a redirection: ONE row and one
-- countdown over alice and everything she controls, read live at each damage
-- event, rather than a row per recipient. The destination is bob himself, so the
-- moved damage is read off a life total.
--
-- The chosen source is omega, deliberately not the first candidate offered, so
-- an engine that took the head would watch the wrong source.
harmsWaySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
harmsWaySpec s registry = Spec.describe s "Harm's Way (CR 614.9, CR 615.7, CR 609.7a)" $ do
  let hit src recipient n = DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      targets gs = fmap DamageEvent.target (S.damageEventsOf gs)
      strike src recipient n g = S.runPure S.identityAnswer g (Damage.applyDamage Settle.none [hit src recipient n])
      board = do
        plains <- S.printingOf s registry "Plains"
        piker <- S.printingOf s registry "Goblin Piker"
        harmsWay <- S.printingOf s registry "Harm's Way"
        let base = S.landsInPlay plains 1
            (mine, g1) = S.addPermanent piker S.alice base
            (alpha, g2) = S.addPermanent piker S.bob g1
            (omega, g3) = S.addPermanent piker S.bob g2
            (harmsWayId, g4) = S.addHandCard harmsWay S.alice g3
            ready =
              g4
                { GameState.turn =
                    (GameState.turn g4)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            redirected = S.runPure (aimAtBobChoosing omega) ready (S.cast S.alice harmsWayId >> Stack.resolveTop)
        pure (mine, alpha, omega, ready, redirected)
  Spec.it s "CR 615.7 the chosen source's 5 to alice: 2 is dealt to bob and 3 to alice" $ do
    (_, _, omega, _, redirected) <- board
    let after = strike omega (Recipient.ToPlayer S.alice) 5 redirected
    -- THE gameplay assertion: the moved 2 lands on the target, the rest stays.
    Spec.assertEqWith s "bob, the target, takes the 2 that moved" (S.lifeOf S.bob after) (Just 18)
    Spec.assertEqWith s "alice takes the remaining 3" (S.lifeOf S.alice after) (Just 17)
    Spec.assertEqWith s "two events, the moved one settling last" (zip (amounts after) (targets after)) [(3, Recipient.ToPlayer S.alice), (2, Recipient.ToPlayer S.bob)]
    Spec.assertEqWith s "the row is spent and gone" (countedRedirectRows after) []
    -- The proxies, after the behaviour: one described row, naming no recipient
    -- by id, aimed at bob and watching omega.
    Spec.assertEqWith s "setup: one counted row of 2 over a described recipient side" (countedRedirectRows redirected) [(2, Nothing, RedirectDestination.Fixed (Recipient.ToPlayer S.bob), Just omega)]
  Spec.it s "CR 611.2c a permanent alice controls is covered by the same countdown" $ do
    (mine, _, omega, _, redirected) <- board
    let first = strike omega (Recipient.ToCreature mine) 1 redirected
        second = strike omega (Recipient.ToCreature mine) 3 first
        third = strike omega (Recipient.ToCreature mine) 2 second
    Spec.assertEqWith s "the 1 to alice's creature moves whole" (S.damageOf mine first) (Just 0)
    Spec.assertEqWith s "and lands on bob" (S.lifeOf S.bob first) (Just 19)
    -- CR 615.7's one countdown: 1 is left, so the next 3 splits 1 and 2.
    Spec.assertEqWith s "the next 3 leaves 2 on the creature" (S.damageOf mine second) (Just 2)
    Spec.assertEqWith s "and 1 more on bob" (S.lifeOf S.bob second) (Just 18)
    Spec.assertEqWith s "and once spent, the next 2 stays whole" (S.damageOf mine third) (Just 4)
    Spec.assertEqWith s "bob takes no more" (S.lifeOf S.bob third) (Just 18)
  -- CR 609.7a: the row watches the ONE source alice chose.
  Spec.it s "CR 609.7a the unchosen source's damage to alice stays where it was aimed" $ do
    (_, alpha, _, _, redirected) <- board
    let after = strike alpha (Recipient.ToPlayer S.alice) 3 redirected
    Spec.assertEqWith s "alice takes alpha's whole 3" (S.lifeOf S.alice after) (Just 17)
    Spec.assertEqWith s "and bob takes nothing" (S.lifeOf S.bob after) (Just 20)
    Spec.assertEqWith s "and the row is unspent" (fmap (\(n, _, _, _) -> n) (countedRedirectRows after)) [2]
  -- The description's other edge: a permanent bob controls is not "a permanent
  -- you control".
  Spec.it s "CR 611.2c the chosen source's damage to bob's own creature is not covered" $ do
    (_, alpha, omega, _, redirected) <- board
    let after = strike omega (Recipient.ToCreature alpha) 3 redirected
    Spec.assertEqWith s "bob's creature takes the whole 3" (S.damageOf alpha after) (Just 3)
    Spec.assertEqWith s "and bob takes nothing" (S.lifeOf S.bob after) (Just 20)
  -- CR 615.7's allocation on a redirection: "If the chosen source would
  -- simultaneously deal damage to multiple permanents you control ... Harm's Way
  -- will redirect just 2 of that damage ... You choose which 2 damage is
  -- redirected" (Oracle rulings). One question to alice, and the answer decides
  -- which recipient keeps its damage.
  Spec.it s "CR 615.7 a simultaneous batch contends for the 2, and alice divides it" $ do
    (mine, _, omega, _, redirected) <- board
    let batch = [hit omega (Recipient.ToCreature mine) 3, hit omega (Recipient.ToPlayer S.alice) 3]
        creatureFirst = S.runPure (orderedBy [Recipient.ToCreature mine]) redirected (Damage.applyDamage Settle.none batch)
        aliceFirst = S.runPure (orderedBy [Recipient.ToPlayer S.alice]) redirected (Damage.applyDamage Settle.none batch)
    Spec.assertEqWith s "creature first: it keeps 1" (S.damageOf mine creatureFirst) (Just 1)
    Spec.assertEqWith s "and alice keeps her whole 3" (S.lifeOf S.alice creatureFirst) (Just 17)
    Spec.assertEqWith s "alice first: she keeps 1" (S.lifeOf S.alice aliceFirst) (Just 19)
    Spec.assertEqWith s "and the creature keeps its whole 3" (S.damageOf mine aliceFirst) (Just 3)
    -- CR 120.6: the event alice gave NONE of the 2 to is dealt whole and alone,
    -- with no 0-damage event beside it -- Replacement.allocatedOut, which keeps a
    -- share of 0 out of CR 616.1's offer rather than covering 0 of the event.
    Spec.assertEqWith
      s
      "the creature's 3 is one event, and the moved 2 and its residue the other two"
      (zip (amounts aliceFirst) (targets aliceFirst))
      [(3, Recipient.ToCreature mine), (1, Recipient.ToPlayer S.alice), (2, Recipient.ToPlayer S.bob)]
    Spec.assertEqWith s "either way bob takes exactly the 2" (fmap (\x -> S.lifeOf x creatureFirst) [S.bob] <> fmap (\x -> S.lifeOf x aliceFirst) [S.bob]) [Just 18, Just 18]
    Spec.assertBool s (PreventionSpec.wasAskedToAllocateDamage (PreventionSpec.answersFor (orderedBy [Recipient.ToPlayer S.alice]) redirected (Damage.applyDamage Settle.none batch))) "alice was asked how to divide the 2"
  -- The BASELINE: the same board, the spell never cast.
  Spec.it s "CR 614.9 no redirect, no move: alice takes the whole 5" $ do
    (_, _, omega, ready, _) <- board
    let after = strike omega (Recipient.ToPlayer S.alice) 5 ready
    Spec.assertEqWith s "alice takes all 5" (S.lifeOf S.alice after) (Just 15)
    Spec.assertEqWith s "bob takes nothing" (S.lifeOf S.bob after) (Just 20)
    Spec.assertEqWith s "setup: no row" (countedRedirectRows ready) []

-- The names of the cards in a player's graveyard, sorted.
graveyardNames :: PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
graveyardNames pid gs = List.sort (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers Zone.Graveyard pid gs))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Replacement" $ do
  templeAltisaurSpec s registry
  absorbSpec s registry
  spiderPunkSpec s registry
  excruciatorSpec s registry
  questingBeastSpec s registry
  moonmistSpec s registry
  selflessSquireSpec s registry
  harmsWaySpec s registry
  captainsManeuverSpec s registry
