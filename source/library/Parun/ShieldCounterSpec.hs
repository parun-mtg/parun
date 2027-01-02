{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Replacement over shield counters (CR 122.1c) and the remaining
-- printed replacements after them: Hurr Jackal and the cases no scenario check
-- reaches. Split out of Parun.ReplacementSpec, which keeps the machinery.
module Parun.ShieldCounterSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.PreventionSpec as PreventionSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 122.1c: the replacement and the prevention effect one or more shield
-- counters create, proven SEPARATELY: a shielded creature merely surviving
-- cannot tell "the destruction was replaced" from "the damage was prevented".
-- These are the prevention's cases; the replacement's, which destroy without
-- dealing damage (Doom Blade), are scenarios in data/scenarios/shield-counter.
shieldCounterSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
shieldCounterSpec s registry = Spec.describe s "Shield counters (CR 122.1c)" $ do
  let shields = PreventionSpec.countersOn CounterKind.Shield
      -- One of alice's cards, cast at `victim` from her hand and resolved.
      castAt victim printing gs =
        let (held, g1) = S.addHandCard printing S.alice gs
         in S.runPure (PreventionSpec.raceAnswer victim victim) g1 (S.cast S.alice held >> Stack.resolveTop)
      -- One noncombat damage event, from `src`, at `n`.
      hit src recipient n =
        DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False False False False False False False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      -- alice's Palace Guard with `n` shield counters written onto it, bob's
      -- Spider-Punk beside it when `withPunk`, and two Mountains for the Bolt the
      -- CR 615.12 cases below aim at it. A 1/4, because a permanent that
      -- DIES to the unprevented damage reads 0 counters under either reading of
      -- the rule (CR 122.2), which tells them apart not at all.
      guardBoard withPunk n = do
        mountain <- S.printingOf s registry "Mountain"
        guardPrinting <- S.printingOf s registry "Palace Guard"
        punkPrinting <- S.printingOf s registry "Spider-Punk"
        let (guard_, g1) = S.addPermanent guardPrinting S.alice (S.landsInPlay mountain 2)
            shielded = S.addCounter CounterKind.Shield n guard_ g1
        pure (guard_, if withPunk then snd (S.addPermanent punkPrinting S.bob shielded) else shielded)
  -- CR 122.1c / 615.13: the pair's one prevention effect is applied once to
  -- simultaneous damage events, so one counter covers both and two lose one
  -- (docs/decisions/whether-one-shield-counter-covers-two-simultaneous-hits.md).
  -- The scenarios one-shield-counter-prevents-both-blockers-damage and
  -- two-shield-counters-lose-one-to-two-blockers play it in combat; this holds
  -- the two counts side by side and that neither is asked an order.
  Spec.it s "CR 122.1c one application covers two simultaneous hits for one counter, and asks nothing" $ do
    plains <- S.printingOf s registry "Plains"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    giantPrinting <- S.printingOf s registry "Hill Giant"
    let (giant, g1) = S.addPermanent giantPrinting S.alice (S.landsInPlay plains 1)
        (big, g2) = S.addPermanent pikerPrinting S.bob g1
        (small, g3) = S.addPermanent pikerPrinting S.bob g2
        batch = [hit big (Recipient.ToCreature giant) 5, hit small (Recipient.ToCreature giant) 2]
        shielded n = S.addCounter CounterKind.Shield n giant g3
        after n = PreventionSpec.settleDamage S.identityAnswer (shielded n) batch
        asked n = PreventionSpec.answersFor S.identityAnswer (shielded n) (Damage.applyDamage Settle.none batch)
    Spec.assertEqWith s "one counter: neither event happened" (amounts (after 1)) []
    Spec.assertEqWith s "two counters: neither event happened" (amounts (after 2)) []
    Spec.assertEqWith s "one counter: it is spent" (shields giant (after 1)) 0
    Spec.assertEqWith s "two counters: one is left" (shields giant (after 2)) 1
    Spec.assertEqWith s "nothing was asked" (asked 1 <> asked 2) []
  -- CR 615.12's MIDDLE clause over CR 122.1c: the Bolt lands in full AND the
  -- counter comes off, which tells this reading from "an inert prevention does
  -- nothing at all". THE CONTROL is the same board minus Spider-Punk, whose
  -- shield prevents the whole 3.
  Spec.it s "CR 615.12 an unpreventable Bolt is prevented not at all and takes the counter anyway" $ do
    bolt <- S.printingOf s registry "Lightning Bolt"
    (guard_, punked) <- guardBoard True 1
    (controlGuard, unpunked) <- guardBoard False 1
    let once = S.settleSba (castAt guard_ bolt punked)
        control = S.settleSba (castAt controlGuard bolt unpunked)
    Spec.assertEqWith s "setup: one shield counter on the 1/4, on both boards" (shields guard_ punked) 1
    Spec.assertEqWith s "the whole 3 is marked: the shield prevented none of it" (S.damageOf guard_ once) (Just 3)
    Spec.assertBool s (Set.member guard_ (GameState.battlefield once)) "and the 1/4 lived through it, so its counters are still readable"
    Spec.assertEqWith s "the counter came off anyway (CR 615.12's middle clause)" (shields guard_ once) 0
    Spec.assertEqWith s "control: without Spider-Punk the same Bolt is prevented whole" (S.damageOf controlGuard control) (Just 0)
    Spec.assertEqWith s "control: spending the same one counter" (shields controlGuard control) 0
  -- The same divergence where it reaches the BOARD rather than the bookkeeping,
  -- as its own case so that it fails on its own: a counter wrongly left on would
  -- go on to replace the next destruction (CR 122.1c's first sentence).
  Spec.it s "CR 122.1c the counter the unpreventable Bolt spent no longer replaces a destruction" $ do
    bolt <- S.printingOf s registry "Lightning Bolt"
    (guard_, punked) <- guardBoard True 1
    let once = S.settleSba (castAt guard_ bolt punked)
        destroyed = S.runPure S.identityAnswer once (Event.destroy Settle.none Regenerability.Regenerable [guard_])
    Spec.assertBool s (Set.member guard_ (GameState.battlefield once)) "setup: the 1/4 survived the Bolt"
    Spec.assertBool s (not (Set.member guard_ (GameState.battlefield destroyed))) "and an effect's destruction then goes unreplaced"
  -- CR 615.12a: the inert application does not re-invoke itself, so one of the
  -- two counters comes off and not both. The CR 616.1 applied-set is
  -- load-bearing here: the event survives the application, so the loop goes
  -- round again and re-collects this very row.
  Spec.it s "CR 615.12a the unpreventable Bolt's one application takes one counter, not both" $ do
    bolt <- S.printingOf s registry "Lightning Bolt"
    (guard_, punked) <- guardBoard True 2
    let once = S.settleSba (castAt guard_ bolt punked)
        destroyed = S.runPure S.identityAnswer once (Event.destroy Settle.none Regenerability.Regenerable [guard_])
    Spec.assertEqWith s "setup: two shield counters" (shields guard_ punked) 2
    Spec.assertEqWith s "the whole 3 is still marked" (S.damageOf guard_ once) (Just 3)
    Spec.assertEqWith s "one counter came off, not both" (shields guard_ once) 1
    Spec.assertBool s (Set.member guard_ (GameState.battlefield destroyed)) "and the survivor still replaces a destruction"

-- Hurr Jackal {R} Creature -- Jackal 1/1, whole text: "{T}: Target creature
-- can't be regenerated this turn." (oracle checked on Scryfall)
--
-- CR 701.19c's LASTING prohibition, which knows nothing about the destruction
-- that eventually comes, so it has to be read at Event.resolveDestruction. The
-- destruction below is the CR 704.5g state-based action, deliberately: an
-- Effect.Destroy carries its own Regenerability.
--
-- THE BOARD. alice's Jackal, and bob's TWO creatures -- a 2/1 Goblin Piker and
-- a 3/3 War Mammoth, each with a regeneration shield. Only the Piker is
-- targeted, which separates "prohibits the creature named" from "prohibits
-- every creature".
--
-- Returned twice: once with the Jackal's ability never activated, and once
-- with it resolved on the Piker.
jackalBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
jackalBoard jackal piker mammoth =
  let base = Setup.emptyGame S.bothPlayers
      (jackalId, g1) = S.addPermanent jackal S.alice base
      (victim, g2) = S.addPermanent piker S.bob g1
      (bystander, g3) = S.addPermanent mammoth S.bob g2
      control =
        Game.overTurn
          ( \registers ->
              registers
                { TurnRegisters.priority = Just S.alice
                }
          )
          (S.addRegenShield bystander (S.addRegenShield victim g3))

      activated = S.runPure (aimingAtObject victim) control (Activate.activateAbility S.alice jackalId (PreventionSpec.theAbility jackal) >> Stack.resolveTop)
   in (control, victim, bystander, activated)

-- CR 601.2c: aim the Jackal's ability at one particular creature. The offered
-- set is FILTERED rather than rebuilt, so the target the engine re-reads at
-- resolution (CR 608.2b) is the one it offered. Three creatures are on the
-- board, so the prompt is a real choice.
aimingAtObject :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimingAtObject oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) (Just oid) . Recipient.objectOf) . snd) sets
  _ -> S.identityAnswer p

-- Exactly lethal to each (CR 704.5g): the Piker is a 2/1 and the Mammoth a 3/3,
-- so the two amounts differ and a fixture that damaged the wrong creature could
-- not be lethal to it by accident.
hurtBoth :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
hurtBoth victim bystander gs = S.markDamage bystander 3 (S.markDamage victim 1 gs)

-- The names of the cards in this player's graveyard. CR 400.7: a permanent that
-- is destroyed reaches the graveyard as a NEW object with a new id, so the id
-- the board was built with cannot be looked for there.
buriedNames :: PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
buriedNames pid gs =
  Maybe.mapMaybe
    ( \oid -> case fmap Object.source (Game.lookupObject oid gs) of
        Just (Source.OfCard printingId) -> fmap S.nameOf (Game.cardOfPrinting printingId gs)
        _ -> Nothing
    )
    (Game.zoneMembers Zone.Graveyard pid gs)

hurrJackalSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
hurrJackalSpec s registry = Spec.describe s "Hurr Jackal (CR 701.19c)" $ do
  let withBoard act = do
        jackal <- S.printingOf s registry "Hurr Jackal"
        piker <- S.printingOf s registry "Goblin Piker"
        mammoth <- S.printingOf s registry "War Mammoth"
        act (S.nameOf (Printing.card piker)) (jackalBoard jackal piker mammoth)
  Spec.it s "CR 701.19c / 704.5g the prohibited creature's shield does not save it from lethal damage"
    . withBoard
    $ \pikerName (_, victim, bystander, activated) -> do
      let settled = S.settleSba (hurtBoth victim bystander activated)
      -- The gameplay quantity first: what is in bob's graveyard. CR 400.7 mints
      -- a new object as the permanent moves, so the burial is asserted by NAME
      -- and the battlefield by id.
      Spec.assertEqWith s "the prohibited creature is in its owner's graveyard, and it alone" (buriedNames S.bob settled) [pikerName]
      Spec.assertBool s (not (Set.member victim (GameState.battlefield settled))) "and off the battlefield"
      -- THE CONTROL LEG, on this same board and this same CR 704.5g pass: the
      -- creature the ability never named regenerates. Without it the assertions
      -- above cannot tell a keyed prohibition from one that broke regeneration
      -- outright.
      Spec.assertBool s (Set.member bystander (GameState.battlefield settled)) "the creature the ability never named regenerates (CR 701.19a)"
      Spec.assertEqWith s "and CR 701.19a removed its damage" (S.damageOf bystander settled) (Just 0)
      -- CR 701.19c's sharp half: the prohibited creature's shield was never
      -- APPLIED, so it was never spent either. One of the two shields went, and
      -- it is the one that regenerated the Mammoth.
      Spec.assertEqWith s "the unapplied shield was not consumed" (Foldable.length (StoredEffects.replacements (GameState.stored settled))) 1
  Spec.it s "CR 701.19a the same board without the ability: both shields hold"
    . withBoard
    $ \_ (control, victim, bystander, _) -> do
      let settled = S.settleSba (hurtBoth victim bystander control)
      Spec.assertBool s (Set.member victim (GameState.battlefield settled)) "the Piker regenerates when nothing forbade it"
      Spec.assertBool s (Set.member bystander (GameState.battlefield settled)) "and so does the Mammoth"
      Spec.assertEqWith s "nothing reached bob's graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.bob settled)) 0

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Replacement" $ do
  shieldCounterSpec s registry
  hurrJackalSpec s registry
