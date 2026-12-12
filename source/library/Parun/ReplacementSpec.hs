{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Replacement (the CR 616.1 loop, its buckets and its prompt) and
-- the funnels that raise proposed events through it. Mostly gameplay-level --
-- put a board together, cast or resolve, assert on game state -- but a case
-- reaches for a more direct construction whenever gameplay cannot produce the
-- exact shape the property under test needs. Where a case departs from
-- gameplay-level testing, it justifies itself at the point it happens, rather
-- than here.
module Parun.ReplacementSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.DamageReplacementSpec as DamageReplacementSpec
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.PreventionSpec as PreventionSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone

-- CR 614.5's applied set is what makes the CR 616.1 loop TERMINATE, not merely
-- correct: a regression there (an effect invoking itself repeatedly, e.g. two
-- Hardened Scales re-triggering each other forever) manifests as this group
-- hanging, not failing. "CR 614.5 two Hardened Scales are two instances" below
-- is the case that asserts the CORRECTNESS half (each gets exactly one
-- opportunity); the suite's timeout is the safety net for the TERMINATION half
-- -- it asserts nothing on a green run, and guards a hang rather than a
-- slowdown. This group used to carry a five-second budget of its own, dropped
-- with every other per-group budget in #3284: a hang fails at any figure, and
-- the slowest case here runs 0.02s.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Replacement" $ do
  -- P9: a pattern's permanent match runs through the lower Parun.Engine.Filter over
  -- the PROJECTED view, the same evaluator Parun.Engine.Cost narrows sacrifices with
  -- (#111 retired). CR 205.2b/300.2/613.1d: creature-ness is projected; the
  -- trivial filter And [] matches every permanent (what AnyPermanent was).
  Spec.it s "CR 614.1 matchesPermanent narrows a permanent through Filter.matches" $ do
    swamp <- S.printingOf s registry "Swamp"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let base = S.landsInPlay swamp 1
        (piker, g1) = S.addPermanent pikerPrinting S.alice base
        land = case Set.toList (GameState.battlefield base) of
          oid : _ -> Just oid
          [] -> Nothing
    case land of
      Nothing -> Spec.assertFailure s "fixture did not build a land"
      Just landId -> do
        Spec.assertBool s (Replacement.matchesPermanent (Projection.viewsOf g1) g1 Nothing Map.empty Nothing (Filter.Type.HasCardType CardType.Creature) piker) "the creature matches HasCardType Creature"
        Spec.assertBool s (not (Replacement.matchesPermanent (Projection.viewsOf g1) g1 Nothing Map.empty Nothing (Filter.Type.HasCardType CardType.Creature) landId)) "the land does not match HasCardType Creature"
        Spec.assertBool s (Replacement.matchesPermanent (Projection.viewsOf g1) g1 Nothing Map.empty Nothing (Filter.Type.And []) landId) "the trivial filter matches the land too"
  -- NOT a CR 614.5 test: this does not exercise the applied set at all. After
  -- the first Rest in Peace redirects the event to Exile, the SECOND Rest in
  -- Peace's pattern (whenDestination = Graveyard) no longer matches the
  -- rewritten event, so `applies` alone -- not CR 614.5's applied-set --
  -- is what stops the second application. Deleting the applied-set logic
  -- from `loop` entirely leaves this test passing. What it actually proves:
  -- a redirect whose output no longer matches its own `whenDestination`
  -- cannot re-fire. See "CR 614.5 the applied set ..." below for the real
  -- 614.5 coverage.
  Spec.it s "CR 614.1a a redirect that no longer matches its own pattern cannot re-fire" $ do
    restInPeace <- S.printingOf s registry "Rest in Peace"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let (_, g0) = S.addPermanent restInPeace S.alice (Setup.emptyGame S.bothPlayers)
        (_, g1) = S.addPermanent restInPeace S.alice g0
        (piker, g2) = S.addPermanent pikerPrinting S.bob g1
        after = S.runPure S.identityAnswer g2 (Event.changeZone Settle.none piker Zone.Graveyard)
    Spec.assertEqWith s "not in a graveyard" (length (Game.zoneMembers Zone.Graveyard S.bob after)) 0
    Spec.assertEqWith s "exactly one object in exile" (Set.size (GameState.exile after)) 1
  Spec.it s "CR 616.1 value-equal candidates elide the prompt (nothing to choose)" $ do
    restInPeace <- S.printingOf s registry "Rest in Peace"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let (_, g0) = S.addPermanent restInPeace S.alice (Setup.emptyGame S.bothPlayers)
        (_, g1) = S.addPermanent restInPeace S.alice g0
        (piker, g2) = S.addPermanent pikerPrinting S.bob g1
        asked = PreventionSpec.answersFor S.identityAnswer g2 (Event.changeZone Settle.none piker Zone.Graveyard)
    Spec.assertBool s (not (PreventionSpec.wasAskedToReplace asked)) "no ChooseReplacement was raised"
  -- The other side of Replacement.readsApplier, and the reason it exists rather
  -- than a blanket "compare the controller too". Rest in Peace's pattern is
  -- the trivial Filter under ControllerRelation.Related AnyPlayer, so alice's copy
  -- and bob's are both applicable to bob's dying Piker at once, equal in `effect`
  -- and differing only in who controls the row. Applying either exiles the same
  -- card, so there is nothing to decide and nothing to ask -- where comparing
  -- `(effect, controller)` unconditionally would have started prompting.
  Spec.it s "CR 616.1 value-equal candidates under DIFFERENT controllers still elide" $ do
    restInPeace <- S.printingOf s registry "Rest in Peace"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let (_, g0) = S.addPermanent restInPeace S.alice (Setup.emptyGame S.bothPlayers)
        (_, g1) = S.addPermanent restInPeace S.bob g0
        (piker, g2) = S.addPermanent pikerPrinting S.bob g1
        after = S.runPure S.identityAnswer g2 (Event.changeZone Settle.none piker Zone.Graveyard)
        asked = PreventionSpec.answersFor S.identityAnswer g2 (Event.changeZone Settle.none piker Zone.Graveyard)
    Spec.assertEqWith s "the Piker was exiled, not buried" (Set.size (GameState.exile after)) 1
    Spec.assertBool s (not (PreventionSpec.wasAskedToReplace asked)) "no ChooseReplacement was raised"
  -- Sharing the pass's board is what CR 704.3 asks of the two halves'
  -- REPLACEMENT collection (cr-704-3-a-rest-in-peace-the-pass-buries-still-
  -- exiles-what-the-pass-destroys-cr-704-5g.json); it is not what it asks of
  -- the destroy funnel's existence filter, which stays live. CR 614.7 is why:
  -- "If a replacement effect would replace an event, but that
  -- event never happens, the replacement effect simply doesn't do anything."
  -- A permanent the pass's put-into-graveyard half has already moved is not
  -- on the battlefield to be destroyed, so the destruction never happens and
  -- a regeneration shield on it must be neither applied nor spent.
  --
  -- The one shape in the pool that reaches it: a permanent named by both
  -- halves of one pass. CR 704.5f's victims can never also be CR 704.5g's
  -- (Parun.Engine.Sba's classify gives 704.5f priority) and Parun.Engine.Sba already
  -- excludes CR 704.5j's and CR 704.5k's by name, so an Aura -- named by CR
  -- 704.5m in the first half and CR 704.5g in the second -- is all that is
  -- left. Getting one takes Liquimetal Coating plus Skilled Animator, since
  -- every printed enchantment animator excludes Auras: the Aura is made an
  -- artifact first, then animated as one. See Parun.AuraSpec's CR 303.4d case
  -- for the same fixture proving the detach-then-bury order this builds on.
  --
  -- The shield is seeded rather than activated because CR 701.19a's shield
  -- "protects the permanent" its effect names, and the only two producers in
  -- the pool -- Drudge Skeletons and Uthden Troll -- name themselves. No Aura
  -- prints one, so there is no gameplay route to a shield on this Aura.
  Spec.it s "CR 614.7 an Aura the same pass buries is never offered to a regeneration shield" $ do
    island <- S.printingOf s registry "Island"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    coating <- S.printingOf s registry "Liquimetal Coating"
    animator <- S.printingOf s registry "Skilled Animator"
    let base = S.landsInPlay island 3 -- {2}{U} for the Animator
        (creature, g1) = S.addPermanent pikerPrinting S.alice base
        (aura, g2) = S.addPermanent unholyStrength S.alice g1
        (coatingId, g3) = S.addPermanent coating S.alice (S.attach aura creature g2)
        ready =
          g3
            { GameState.turn =
                (GameState.turn g3)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        activated = S.runPure (PreventionSpec.aimObject aura) ready (Activate.activateAbility S.alice coatingId (PreventionSpec.theAbility coating))
        coated = S.runPure (PreventionSpec.aimObject aura) activated Stack.resolveTop
        (withSpell, spellId) = S.handOne animator coated
        entered = S.runPure (PreventionSpec.aimObject aura) withSpell (S.cast S.alice spellId >> Stack.resolveTop)
        triggered = S.runPure (PreventionSpec.aimObject aura) entered Engine.settleForPriority
        animated = S.runPure (PreventionSpec.aimObject aura) triggered Stack.resolveTop
        -- One pass, so the two state-based actions stay separately
        -- observable: CR 704.5p unattaches the animated Aura here and CR
        -- 704.5m buries it on the pass below.
        unattachedNow = S.settleSba animated
        -- Lethal damage on the 5/5 makes CR 704.5g name it too, so the next
        -- pass names it in BOTH halves.
        armed = S.addRegenShield aura (S.markDamage aura 5 unattachedNow)
        after = S.settleSba armed
    Spec.assertEqWith s "setup: the Aura is an unattached 5/5" (S.powerToughnessOf aura armed) (Just (5, 5))
    Spec.assertEqWith s "setup: attached to nothing, so CR 704.5m names it" (fmap Object.attachedTo (Game.lookupObject aura armed)) (Just Nothing)
    Spec.assertEqWith s "setup: with lethal damage, so CR 704.5g names it as well" (S.damageOf aura armed) (Just 5)
    Spec.assertEqWith s "setup: exactly one floating replacement, the shield" (length (StoredEffects.replacements (GameState.stored armed))) 1
    Spec.assertBool s (not (Set.member aura (GameState.battlefield after))) "CR 704.5m buried it"
    Spec.assertEqWith s "in its owner's graveyard, not regenerated" (length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
    Spec.assertEqWith s "and the shield was never spent on a destruction that did not happen" (length (StoredEffects.replacements (GameState.stored after))) 1
  Spec.it s "CR 614.1a a move whose destination the pattern misses is untouched" $ do
    restInPeace <- S.printingOf s registry "Rest in Peace"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let (_, g0) = S.addPermanent restInPeace S.alice (Setup.emptyGame S.bothPlayers)
        (piker, g1) = S.addPermanent pikerPrinting S.bob g0
        -- Rest in Peace watches graveyard-bound moves only; a bounce to hand
        -- is not one, so the loop finds no candidate and the move stands.
        after = S.runPure S.identityAnswer g1 (Event.changeZone Settle.none piker Zone.Hand)
    Spec.assertEqWith s "in bob's hand" (length (Game.zoneMembers Zone.Hand S.bob after)) 1
    Spec.assertEqWith s "nothing was exiled" (Set.size (GameState.exile after)) 0
  Spec.it s "CR 614.7 an event that never happens does not consume a shield" $ do
    darksteelMyr <- S.printingOf s registry "Darksteel Myr"
    let base = Setup.emptyGame S.bothPlayers
        (myr, g1) = S.addPermanent darksteelMyr S.alice base
        shielded = S.addRegenShield myr g1
        after = S.runPure S.identityAnswer shielded (Event.destroy Settle.none Regenerability.Regenerable [myr])
    Spec.assertBool s (Set.member myr (GameState.battlefield after)) "the indestructible creature survives"
    Spec.assertEqWith s "the shield is intact" (length (StoredEffects.replacements (GameState.stored after))) 1
  -- CR 208.2b's own elision, at the ChoiceOf boundary: such an ability
  -- "lists two or more specific power and toughness values", so a
  -- single-option as-enters choice is not a 208.2b choice at all and
  -- must apply with no ChooseEntryOption prompt. NOT the same shape as
  -- the CR 616.1 "one Hardened Scales alone is not asked about" case
  -- above -- that is one CANDIDATE in a race between several sources;
  -- this is one OPTION inside a single candidate's own payload, which
  -- 616.1 (choosing which replacement effect applies) never reaches.
  -- Built as rules-level data (a floating EntryR ChoiceOf with one
  -- option, seeded via S.addReplacement) rather than a synthetic card
  -- file: no printed card in the pool has a single-option choice.
  Spec.it s "CR 400.3 an Opponents zone-change redirect exiles an opponent's card, not your own" $ do
    -- Leyline of the Void's shape without the Leyline: a floating redirect
    -- whose source alice controls. Bob's card is exiled on the way to his
    -- graveyard; alice's own reaches hers untouched.
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let (src, g1) = S.addPermanent pikerPrinting S.alice (Setup.emptyGame S.bothPlayers)
        (mine, g2) = S.addPermanent pikerPrinting S.alice g1
        (theirs, g3) = S.addPermanent pikerPrinting S.bob g2
        g4 = S.addReplacement (PreventionSpec.leylineShape src (fst (Game.freshTimestamp g3))) g3
        after = S.runPure S.identityAnswer g4 (Event.changeZone Settle.none mine Zone.Graveyard >> Event.changeZone Settle.none theirs Zone.Graveyard)
    Spec.assertEqWith s "alice's own card reaches her graveyard" (length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
    Spec.assertEqWith s "bob's does not" (length (Game.zoneMembers Zone.Graveyard S.bob after)) 0
    Spec.assertEqWith s "it was exiled instead" (length (Game.zoneMembers Zone.Exile S.bob after)) 1
  Spec.it s "CR 400.3 the zone-change subject is the card's OWNER, not its controller" $ do
    -- A card alice OWNS but bob CONTROLS still dies to alice's graveyard
    -- (CR 400.3), so alice's own redirect must not exile it. A
    -- controller-based test would, which is the case this pins.
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let slot = SlotName.MkSlotName (Text.pack "target")
        (src, g1) = S.addPermanent pikerPrinting S.alice (Setup.emptyGame S.bothPlayers)
        (oid, g2) = S.addPermanent pikerPrinting S.alice g1
        g3 = S.addReplacement (PreventionSpec.leylineShape src (fst (Game.freshTimestamp g2))) g2
        stolen =
          S.runPure S.identityAnswer g3 $
            Resolve.applyEffect S.noSource S.noSource S.bob (Map.singleton slot (Set.singleton (Recipient.ToObject oid))) (Map.singleton slot (Set.singleton (Recipient.ToObject oid))) (Effect.GainControl (GainControl.MkGainControl Duration.Indefinite (ObjectRef.InSlot slot) Nothing (PlayerRef.Relative PlayerRelation.You)))
        after = S.runPure S.identityAnswer stolen (Event.changeZone Settle.none oid Zone.Graveyard)
    Spec.assertEqWith s "bob really did take control of it" (Projection.controllerOf oid stolen) (Just S.bob)
    Spec.assertEqWith s "it reaches its OWNER's graveyard, unexiled" (length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
    Spec.assertEqWith s "and nothing was exiled" (length (Game.zoneMembers Zone.Exile S.alice after)) 0
  Spec.it s "CR 208.2b a single-option ChoiceOf is not a choice and must not prompt" $ do
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let (piker, g1) = S.addPermanent pikerPrinting S.alice (Setup.emptyGame S.bothPlayers)
        (ts, g2) = Game.freshTimestamp g1
        onlyOption = EntryOption.MkEntryOption {EntryOption.power = 3, EntryOption.toughness = 3, EntryOption.keywords = Set.empty, EntryOption.subtypes = Set.empty}
        active =
          ActiveReplacement.MkActiveReplacement
            { ActiveReplacement.effect = ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.ChoiceOf [onlyOption])),
              ActiveReplacement.source = piker,
              ActiveReplacement.controller = S.alice,
              ActiveReplacement.timestamp = ts,
              ActiveReplacement.expiry = Expiry.AtCleanup,
              ActiveReplacement.uses = Uses.Once,
              ActiveReplacement.origin = ReplacementOrigin.Other,
              ActiveReplacement.condition = Nothing,
              ActiveReplacement.rider = Nothing,
              ActiveReplacement.slots = Map.empty,
              ActiveReplacement.choices = SourceChoices.MkSourceChoices Map.empty Set.empty Nothing Nothing Nothing Acquisition.Own Nothing
            }
        g3 = S.addReplacement active g2
        asked = PreventionSpec.answersFor S.identityAnswer g3 (Event.runEntry Settle.none Nothing Nothing Set.empty piker)
        after = S.runPure S.identityAnswer g3 (Event.runEntry Settle.none Nothing Nothing Set.empty piker)
    Spec.assertBool s (not (PreventionSpec.wasAskedForEntryOption asked)) "no ChooseEntryOption was raised"
    Spec.assertEqWith s "the sole option applied anyway" (Projection.powerOf piker after) (Just 3)
  -- #79: resolveDestruction answers with the SETTLED object, not a Bool. The
  -- identity of what the CR 616.1 loop hands back is what Event.destroy must
  -- put into the graveyard; collapsing it to a predicate is what made a
  -- redirecting DestructionRewrite silently unimplementable.
  Spec.it s "CR 701.8 an unreplaced destruction settles on the object itself" $ do
    swamp <- S.printingOf s registry "Swamp"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let base = S.landsInPlay swamp 1
        (piker, g1) = S.addPermanent pikerPrinting S.alice base
        (settled, _) = S.runPureWith S.identityAnswer g1 (Event.resolveDestruction Nothing DestructionCause.ByEffect Regenerability.Regenerable piker)
    Spec.assertEqWith s "the object it was asked about" settled (Just piker)
  Spec.it s "CR 701.19a a regenerated destruction settles on nothing" $ do
    swamp <- S.printingOf s registry "Swamp"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    let base = S.landsInPlay swamp 1
        (piker, g1) = S.addPermanent pikerPrinting S.alice base
        (settled, _) = S.runPureWith S.identityAnswer (S.addRegenShield piker g1) (Event.resolveDestruction Nothing DestructionCause.ByEffect Regenerability.Regenerable piker)
    Spec.assertEqWith s "consumed by the shield" settled Nothing
  galvanicBlastSpec s registry
  voltaicSurgeSpec s registry
  undergrowthScavengerSpec s registry
  fixedEntryCostSpec s registry
  darkblastSpec s registry

-- Aim every target slot at bob himself. CR 115.4's "any target" admits a player,
-- and a life total is the cleanest readout of an amount: 2, 4 and 8 are three
-- distinct answers with no toughness or state-based action in the way.
atBob :: Prompt.Prompt r -> r
atBob p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets
  _ -> S.identityAnswer p

-- CR 614.15's self-replacement effects and CR 616.1a's bucket, through the one
-- card in the pool that prints one.
--
-- Galvanic Blast is CR 614.15's own description almost word for word -- "the text
-- creating a self-replacement effect is usually part of the ability whose effect
-- is being replaced, but the text can be a separate ability, particularly when
-- preceded by an ability word." Metalcraft is the ability word -- CR 207.2c lists
-- it by name and says ability words "have no special rules meaning" -- the clause
-- replaces the damage the spell's own first line deals, and the whole thing is
-- one instant.
--
-- The card's two lines resolve as two effects in the ISA, and in the opposite
-- order from the printing: the Replace comes first so the replacement exists
-- before the DealDamage proposes the event it replaces (CR 614.4, "replacement
-- effects must exist before the appropriate event occurs"). Nothing observes the
-- gap: CR 117.3b gives the active player priority only AFTER a spell resolves,
-- and CR 608.2g's last sentence forbids casting or activating anything during one.
-- So the printed reading and this one agree on every board.
galvanicBlastSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
galvanicBlastSpec s registry =
  Spec.describe s "Galvanic Blast (CR 614.15)" $ do
    -- CR 614.15's "own effect(s)": the clause replaces the damage ITS OWN SOURCE is
    -- dealing and nothing else.
    --
    -- The row is seeded rather than cast, and its use count is widened to
    -- Unlimited, because Galvanic Blast cannot show this on any board: the
    -- Blast's own damage event is the first one the row is ever offered, and
    -- Uses.Once spends it there (CR 614.3), so a second event would be untouched
    -- whatever the pattern said. Widening the count is what lets both events
    -- reach the same row, which is what isolates the PATTERN. Everything else --
    -- the funnel, the CR 616.1 loop, the rewrite -- is the real machinery, and
    -- the shape seeded is the one data/cards/galvanic-blast.json carries.
    Spec.it s "CR 614.15 a source-scoped rewrite takes its own source's damage and no one else's" $ do
      pikerPrinting <- S.printingOf s registry "Goblin Piker"
      let base = Setup.emptyGame S.bothPlayers
          (mine, g1) = S.addPermanent pikerPrinting S.alice base
          (theirs, g2) = S.addPermanent pikerPrinting S.bob g1
          (victim, g3) = S.addPermanent pikerPrinting S.bob g2
          (ts, g4) = Game.freshTimestamp g3
          armed = S.addReplacement (blastShape mine ts) g4
          hit src = S.runPure S.identityAnswer armed (Damage.applyDamage Settle.none [DamageEvent.MkDamageEvent src (Recipient.ToCreature victim) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty Nothing DamageKind.Noncombat False])
      Spec.assertEqWith s "its own source's 2 becomes 4" (S.damageOf victim (hit mine)) (Just 4)
      Spec.assertEqWith s "another source's 2 stays 2" (S.damageOf victim (hit theirs)) (Just 2)

-- Synthetic Voltaic Surge {1}{R} Instant: "Until end of turn, if a source you
-- control would deal damage to a permanent or player and you control three or
-- more artifacts, it deals double that damage to that permanent or player
-- instead." A floating (CR 614.3) row with a stated duration whose printed "if"
-- is separated from the resolution that installed it, which is what makes CR
-- 614.1's "they aren't locked in ahead of time" observable: the clause is asked
-- as the damage would happen, not when the row was created.
--
-- SYNTHETIC because the shape has no printing. The clause and the rewrite are
-- both taken from cards that do print them -- Anthem of Rakdos ("if a source you
-- control would deal damage to a permanent or player, it deals double that
-- damage . . . instead") and Galvanic Blast's metalcraft count -- and what no
-- card puts together is that pair with a DURATION. Scryfall, 2026-08-21:
-- `(t:instant or t:sorcery) o:"this turn" o:"instead" o:"if you"`,
-- `o:"this turn" o:"would" o:"instead" o:"as long as"`,
-- `o:"this turn" o:"would" o:"instead" (o:"only while" or o:"only as long as" or
-- o:"only if you")` and `o:"the next time" o:"would" o:"instead" o:"if"` return
-- only two families: one-shot spells whose "if" is settled inside their own
-- resolution (Galvanic Blast, Cackling Flames, Twinstrike, Winds of Qal Sisma)
-- and permanents whose "as long as" rides a static ability (Anthem of Rakdos,
-- Aether Revolt, Jared Carthalion). A printing of either family with a stated
-- duration would refute this and replace the synthetic.
--
-- Bonesplitter is the artifact, NOT Darksteel Myr: the case below destroys one to
-- turn the clause off, and rule 702.12b would refuse. Unattached it modifies
-- nothing, so the board reads only its count.
--
-- Firebolt deals 2, so bob's life tells the two readings apart at every step: 20,
-- then 18 (printed) or 16 (doubled), then 14 either way is the coincidence this
-- avoids by asserting the intermediate.
surgeBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Int -> (GameState.GameState, ObjectId.ObjectId, [ObjectId.ObjectId], [ObjectId.ObjectId])
surgeBoard mountain splitter surge firebolt artifacts =
  let base = S.landsFor mountain S.alice 5 (Setup.emptyGame S.bothPlayers)
      addArtifact (ids, g) _ = let (oid, g4) = S.addPermanent splitter S.alice g in (ids <> [oid], g4)
      (splitters, g1) = List.foldl' addArtifact ([], base) [1 .. artifacts]
      (surgeId, g2) = S.addHandCard surge S.alice g1
      addBolt (ids, g) _ = let (oid, g4) = S.addHandCard firebolt S.alice g in (ids <> [oid], g4)
      (bolts, g3) = List.foldl' addBolt ([], g2) [1 :: Int, 2]
   in ( g3
          { GameState.turn =
              (GameState.turn g3)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          },
        surgeId,
        bolts,
        splitters
      )

voltaicSurgeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
voltaicSurgeSpec s registry =
  Spec.describe s "Synthetic Voltaic Surge (CR 614.1)" $ do
    let board artifacts = do
          mountain <- S.printingOf s registry "Mountain"
          splitter <- S.printingOf s registry "Bonesplitter"
          surge <- S.printingOf s registry "Synthetic Voltaic Surge"
          firebolt <- S.printingOf s registry "Firebolt"
          pure (splitter, surgeBoard mountain splitter surge firebolt artifacts)
    -- THE PROVING TEST. The clause is true when the row is installed and false
    -- when the second Firebolt would be doubled, and NOTHING removed the row: a
    -- gate read at installation doubles both, and a row that was swept would
    -- leave StoredEffects.replacements empty.
    Spec.it s "CR 614.1 the clause is re-asked, so losing an artifact turns the row off without removing it" $ do
      (_, (gs, surgeId, bolts, splitters)) <- board 3
      case (bolts, splitters) of
        ([first_, second], doomed : _) -> do
          let armed = PreventionSpec.castAndResolve atBob gs surgeId
              doubled = PreventionSpec.castAndResolve atBob armed first_
              shrunk = S.runPure S.identityAnswer doubled (Event.destroy Settle.none Regenerability.Regenerable [doomed])
              after = PreventionSpec.castAndResolve atBob shrunk second
          Spec.assertEqWith s "the first Firebolt is doubled while alice controls three artifacts" (S.lifeOf S.bob doubled) (Just 16)
          Spec.assertEqWith s "the second lands at its printed 2 once one artifact is gone" (S.lifeOf S.bob after) (Just 14)
          -- By NAME rather than by a controls-count: alice owns every artifact
          -- on this board, so S.countOnBattlefieldByName's owner index answers
          -- the control question too (see Parun.Support).
          Spec.assertEqWith s "setup: alice is down to two artifacts" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Bonesplitter")) S.alice shrunk) 2
          Spec.assertEqWith s "and the row is still installed -- it stopped applying, it was not removed" (length (StoredEffects.replacements (GameState.stored after))) 1
        _ -> Spec.assertFailure s "fixture should hold two Firebolts and three artifacts"

-- Galvanic Blast's metalcraft clause as a floating row: the damage THIS source is
-- dealing, whatever its kind, becomes 4 (CR 614.15 / 614.1a). Uses.Unlimited
-- rather than the card's Once, for the reason its one caller gives.
blastShape :: ObjectId.ObjectId -> Timestamp.Timestamp -> ActiveReplacement.ActiveReplacement
blastShape src ts =
  ActiveReplacement.MkActiveReplacement
    { ActiveReplacement.effect =
        ReplacementEffect.DamageR (DamageR.MkDamageR (DamagePattern.MkDamagePattern Nothing Filter.Type.IsSource Nothing Nothing Nothing Nothing Nothing Nothing) (DamageRewrite.Scale (Scaling.Exactly (Quantity.Literal 4))) Seq.empty False),
      ActiveReplacement.source = src,
      ActiveReplacement.controller = S.alice,
      ActiveReplacement.timestamp = ts,
      ActiveReplacement.expiry = Expiry.Never,
      ActiveReplacement.uses = Uses.Unlimited,
      ActiveReplacement.origin = ReplacementOrigin.SelfReplacement,
      ActiveReplacement.condition = Nothing,
      ActiveReplacement.rider = Nothing,
      ActiveReplacement.slots = Map.empty,
      ActiveReplacement.choices = SourceChoices.MkSourceChoices Map.empty Set.empty Nothing Nothing Nothing Acquisition.Own Nothing
    }

-- How many battlefield permanents `pid` CONTROLS are printed with this name. NOT
-- S.countOnBattlefieldByName, which counts by OWNER (Game.zoneMembers filters the
-- shared battlefield by Object.owner) -- the whole point of a CR 616.1b rewrite
-- is that the owner and the controller have come apart.
controlledNamed :: CardName.CardName -> PlayerId.PlayerId -> GameState.GameState -> Int
controlledNamed wanted pid gs =
  length (filter (\oid -> fmap Face.name (Game.faceOf oid gs) == Just wanted) (Projection.controls pid gs))

-- CR 614.1c's variable amount: "This creature enters with a number of +1/+1
-- counters on it equal to the number of creature cards in all graveyards."
undergrowthScavengerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
undergrowthScavengerSpec s registry =
  Spec.describe s "Undergrowth Scavenger (CR 614.1c)" $ do
    -- CR 614.12 / 608.2f: Scratch.enteredFrom, which lets the second
    -- Scavenger Rise of the Dark Realms returns count the first, lasts only as
    -- long as the move's arrivingTogether scope. The count itself is the
    -- scenario undergrowth-scavengers-returned-together-count-each-other.
    Spec.it s "CR 614.12 a batch's recorded origins are gone once it has moved" $ do
      swamp <- S.printingOf s registry "Swamp"
      scavenger <- S.printingOf s registry "Undergrowth Scavenger"
      rise <- S.printingOf s registry "Rise of the Dark Realms"
      let buried = snd (S.addGraveyardCard scavenger S.alice (snd (S.addGraveyardCard scavenger S.alice (S.landsInPlay swamp 9))))
          (gs, held) = S.handOne rise buried
          ready =
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = Phase.PrecombatMain,
                      TurnRegisters.activePlayer = S.alice,
                      TurnRegisters.priority = Just S.alice
                    }
              }
          after = S.runPure S.identityAnswer ready (S.cast S.alice held >> Stack.resolveTop >> Engine.settleForPriority)
      Spec.assertEqWith s "both Scavengers entered" (onBattlefieldNamed "Undergrowth Scavenger" after) 2
      Spec.assertEqWith s "no origin is left recorded" (Scratch.enteredFrom (GameState.scratch after)) Map.empty

-- How many of alice's permanents carry this name.
onBattlefieldNamed :: String -> GameState.GameState -> Int
onBattlefieldNamed name = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack name)) S.alice

fixedEntryCostSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
fixedEntryCostSpec s registry =
  Spec.describe s "Fixed entry costs across a batch (CR 614.12b)" $ do
    -- Storm the Festival puts Wood Elemental and Heart of Yavimaya onto the
    -- battlefield together, the Elemental's entry running first. Its first
    -- answer takes both Forests, starving the Heart: that answer is refused and
    -- the question asked again, and the second answer keeps one Forest back.
    Spec.it s "an any-number answer starving a later member is asked again (CR 614.12b)" $ do
      after <- festivalAfter s registry ["Wood Elemental", "Heart of Yavimaya"]
      Spec.assertEqWith s "Heart of Yavimaya entered" (onBattlefieldNamed "Heart of Yavimaya" after) 1
      Spec.assertEqWith s "Wood Elemental is a 1/1 off the one Forest its second answer named" (woodElementalSize after) (Just (1, 1))

-- Storm the Festival {3}{G}{G}{G} Sorcery, "Look at the top five cards of your
-- library. You may put up to two permanent cards with mana value 5 or less from
-- among them onto the battlefield. Put the rest on the bottom of your library in
-- a random order." (Oracle text checked against api.scryfall.com.) alice
-- casts it off three Llanowar Elves and three Islands; only then are two
-- untapped Forests put onto the battlefield, so no payment can tap one. Her
-- library, top first, is `top` followed by four Islands. Resolves the spell and
-- settles the board, putting `top` onto the battlefield. Wood Elemental's first
-- answer is every Forest offered and each later one only the first Forest,
-- pinned by id.
festivalAfter :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m GameState.GameState
festivalAfter s registry top = do
  storm <- S.printingOf s registry "Storm the Festival"
  forest <- S.printingOf s registry "Forest"
  island <- S.printingOf s registry "Island"
  elves <- S.printingOf s registry "Llanowar Elves"
  tops <- Monad.mapM (S.printingOf s registry) top
  let withElves = List.foldl' (\g p -> snd (S.addPermanent p S.alice g)) (S.landsFor island S.alice 3 (Setup.emptyGame S.bothPlayers)) (replicate 3 elves)
      islands = List.foldl' (\g p -> snd (S.addLibraryCard p S.alice g)) withElves (replicate 4 island)
      -- Bottom first: S.addLibraryCard puts each new card on top.
      addTop (ids, g) p = let (oid, g1) = S.addLibraryCard p S.alice g in (oid : ids, g1)
      (topIds, stocked) = List.foldl' addTop ([], islands) (reverse tops)
      (withSpell, spell) = S.handOne storm stocked
      cast = S.runPure S.identityAnswer withSpell (S.cast S.alice spell)
      (firstForest, board1) = S.addPermanent forest S.alice cast
      (_, gs) = S.addPermanent forest S.alice board1
      answer :: Prompt.Prompt r -> State.State Int r
      answer p = case p of
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.CardsFromAmong offered _ _ -> pure (Set.fromList (filter (\x -> List.elem x topIds) offered))
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.ToSacrifice candidates _ _ -> do
          asked <- State.get
          State.put (asked + 1)
          pure (Set.fromList (if asked == 0 then candidates else filter (== firstForest) candidates))
        _ -> pure (S.identityAnswer p)
  pure (snd (State.evalState (Engine.runGame answer gs (Stack.resolveTop >> Engine.settleForPriority)) 0))

-- Wood Elemental's power and toughness, read off the one on alice's battlefield.
woodElementalSize :: GameState.GameState -> Maybe (Integer, Integer)
woodElementalSize after = PreventionSpec.newestNamed (CardName.MkCardName (Text.pack "Wood Elemental")) after >>= \oid -> S.powerToughnessOf oid after

-- alice controls `mountains` untapped Mountains and `forests` untapped Forests
-- in a precombat main phase with priority, holding one card per printing in
-- `hand`. Returns the state and the hand ids in the order given.
--
-- Two land printings rather than blueBoard's one, because riot's producers are
-- Gruul: Zhur-Taa Goblin is {R}{G}.
riotBoard :: Printing.Printing -> Int -> Printing.Printing -> Int -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId])
riotBoard mountain mountains forest forests hand =
  let base = S.landsInPlay mountain mountains
      -- S.addPermanent puts one permanent of a printing onto the battlefield,
      -- settled; nothing in it is creature-specific, which is what lets a second
      -- land printing join a board S.landsInPlay built from one.
      addLand g _ = snd (S.addPermanent forest S.alice g)
      withForests = List.foldl' addLand base (replicate forests ())
      addOne (ids, g) p = let (oid, g1) = S.addHandCard p S.alice g in (ids <> [oid], g1)
      (held, gs) = List.foldl' addOne ([], withForests) hand
   in ( gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          },
        held
      )

-- Answer riot's "may" one way, and everything else the way S.aggressiveAnswer
-- does -- which declares every attacker it is offered, so one answerer carries
-- both halves of a case that casts a creature and then attacks with it.
riotChoosing :: OptionalDecision.OptionalDecision -> Prompt.Prompt r -> r
riotChoosing choice p = case p of
  Prompt.ChooseRiot {} -> choice
  _ -> S.aggressiveAnswer p

wasAskedForRiot :: [Response.Response] -> Bool
wasAskedForRiot responses = riotAsks responses > 0

-- How many times riot's "may" was put to a player. CR 702.136b turns this into
-- an assertion rather than a diagnostic: one instance, one ask.
riotAsks :: [Response.Response] -> Int
riotAsks responses =
  let isRiot r = case r of
        Response.ChoseRiot _ -> True
        _ -> False
   in length (filter isRiot responses)

-- Turn the LAST riot answer in a transcript into a decline, leaving every other
-- answer alone.
--
-- A transcript rewrite because a `Prompt r -> r` answerer cannot do it: CR
-- 702.136b's two prompts name the same decider, the same player and the same
-- permanent, so nothing in the prompt tells them apart, while a positional
-- transcript does. Parun.Engine.Replay.replay is the same machinery MulliganSpec
-- replays an opening hand with.
declineLastRiot :: [Response.Response] -> [Response.Response]
declineLastRiot responses =
  let flipFirst rs = case rs of
        [] -> []
        Response.ChoseRiot _ : rest -> Response.ChoseRiot OptionalDecision.Declines : rest
        r : rest -> r : flipFirst rest
   in reverse (flipFirst (reverse responses))

-- CR 702.52a / 614.11: Darkblast ({B} Instant, "Target creature gets -1/-1 until
-- end of turn. / Dredge 3" -- name, cost, type line and Oracle text checked
-- against api.scryfall.com 2026-09-18).
--
-- The pool's dredge producer and the only row rule 702 mints into a GRAVEYARD:
-- Parun.Engine.Keyword.graveyardReplacementsOf builds it off the card's keywords and
-- Parun.Engine.Projection.replacementsAffecting's graveyard walk gathers it, so
-- nothing has to be cast for the row to stand.
--
-- THE BOARD in every case: the Darkblast in alice's graveyard, her library
-- stocked with basics of four distinct names, and one call to Event.drawCard --
-- the narrowest path that raises CR 121.1's WouldDraw. The three cases differ in
-- exactly one thing each: the answer to the dredge prompt, and the size of the
-- library.
--
-- Every number is distinct -- four library cards, a dredge of three, one card
-- returned -- so no two readings land on the same count.
darkblastSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
darkblastSpec s registry = Spec.describe s "Darkblast (CR 702.52)" $ do
  Spec.it s "CR 702.52a dredging returns the card and mills three instead of drawing" $ do
    board <- dredgeBoard s registry 4
    let after = S.runPure dredging board (Event.drawCard Settle.none S.alice)
    Spec.assertEqWith s "CR 702.52a the Darkblast came back, and no library card was drawn" (handNames S.alice after) [CardName.MkCardName (Text.pack "Darkblast")]
    Spec.assertEqWith s "CR 701.17a three cards were milled, not one drawn" (length (Game.zoneMembers Zone.Library S.alice after)) 1
    Spec.assertEqWith s "CR 614.6 and the graveyard holds those three alone" (length (DamageReplacementSpec.graveyardNames S.alice after)) 3
  -- The CONTROL for the case above: the same board and the same answerer, one
  -- card short of rule 702.52a's "at least N cards in your library", which rule
  -- 702.52b is the other half of. Parun.Engine.Replacement.stocked keeps the row
  -- out of CR 616.1's offer entirely, so the draw happens as proposed.
  Spec.it s "CR 702.52b a library short of three is not offered the dredge at all" $ do
    board <- dredgeBoard s registry 2
    let after = S.runPure dredging board (Event.drawCard Settle.none S.alice)
    Spec.assertEqWith s "CR 702.52b the Darkblast stayed in the graveyard" (DamageReplacementSpec.graveyardNames S.alice after) [CardName.MkCardName (Text.pack "Darkblast")]
    Spec.assertEqWith s "CR 121.1 so alice drew her card" (S.handSize S.alice after) 1
    Spec.assertEqWith s "and only that one card left her library" (length (Game.zoneMembers Zone.Library S.alice after)) 1

-- Alice's graveyard holding one Darkblast, and her library `n` basics of
-- distinct names. Distinct names so a milled card cannot be mistaken for
-- another, and basics so nothing in the library carries a row of its own.
dredgeBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
dredgeBoard s registry n = do
  darkblast <- S.printingOf s registry "Darkblast"
  basics <- Monad.mapM (S.printingOf s registry) (take n ["Island", "Mountain", "Forest", "Plains"])
  let (_, g1) = S.addGraveyardCard darkblast S.alice (Setup.emptyGame S.bothPlayers)
  pure (List.foldl' (\g b -> snd (S.addLibraryCard b S.alice g)) g1 basics)

-- Exercises the dredge and nothing else, pinned rather than searched: every
-- other decision falls through to S.identityAnswer, which declines.
dredging :: Prompt.Prompt r -> r
dredging p = case p of
  Prompt.ChooseDredge {} -> OptionalDecision.Exercises
  _ -> S.identityAnswer p

-- graveyardNames one zone over.
handNames :: PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
handNames pid gs = List.sort (Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers Zone.Hand pid gs))
