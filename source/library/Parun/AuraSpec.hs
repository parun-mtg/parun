-- Pattern matching on Parun.Types.Prompt, a GADT, in aimedAtObject below.
{-# LANGUAGE GADTs #-}
-- crimeSpec's `run` takes an ANSWERER, which is polymorphic in the prompt's
-- answer type -- Parun.CostSpec's reason for the same pragma.
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Aura spells resolving (CR 608.2b, 303.4) and the attachment substrate:
-- Parun.Engine.Attach (CR 701.3) and Parun.Engine.Sba's attachment state-based
-- actions (CR 704.5m, 704.5n, 704.5p). CR 303.4f's Aura entering from anywhere
-- else is data/scenarios/aura's; CR 303.4k's Aura turned face up is
-- Parun.FaceDownSpec's.
--
-- Also Parun.Engine.Replacement's CR 614.1c as-enters basic-land-type choice,
-- whose producer is an Aura (Convincing Mirage).
module Parun.AuraSpec where

import Control.Monad ((<=<))
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable as Interchangeable
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Target as Target
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Answers every CR 601.2c target offer with the named object when it is offered
-- at all, and with the smallest of the rest when it is not. Top level so that it
-- stays rank-1 polymorphic in the prompt's result; a `let` binding under the
-- monomorphism restriction cannot answer two prompts of different result types.
aimedAtObject :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimedAtObject oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> S.preferring ((==) (Just oid) . Recipient.objectOf) sets
  _ -> S.identityAnswer p

-- CR 301.5 / 702.6: Equipment. Shares the attachment substrate with Auras --
-- Object.attachedTo, and an affected set read off it -- so what is genuinely new
-- is the CR 701.3 Attach keyword action that MOVES an already-on-the-battlefield permanent,
-- and CR 704.5n's detach-rather-than-bury state-based action; see #193. The
-- Reattach group below is the same keyword action aimed the other way, at a
-- permanent the effect TARGETS rather than at its own source.
equipmentSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
equipmentSpec s registry = Spec.describe s "Equipment" $ do
  -- CR 301.5a: "The creature an Equipment is attached to is called the
  -- 'equipped creature'." CR 301.5f makes the phrase name a creature and not
  -- merely a host, so Bonesplitter's affected set spells the type out beside the
  -- attachment; Parun.ProjectionSpec's HoneCounter group is where the difference
  -- shows, and its Basilisk Collar case is what proves the type gate bites.
  Spec.it s "CR 301.5a the equipped creature gets the Equipment's bonus" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    let base = Setup.emptyGame S.bothPlayers
        (creature, withCreature) = S.addPermanent piker S.alice base
        (equip, gs) = S.addPermanent bonesplitter S.alice withCreature
        attached = S.attach equip creature gs
    Spec.assertEqWith s "unequipped, the Piker is 2/1" (Projection.powerOf creature gs) (Just 2)
    Spec.assertEqWith s "equipped, it is 4/1" (Projection.powerOf creature attached) (Just 4)
    Spec.assertEqWith s "toughness is untouched by +2/+0" (Projection.toughnessOf creature attached) (Just 1)
  -- CR 608.2h / 113.7a: the Leechcraft is destroyed in response to its own
  -- enters trigger, which still taps the creature it enchanted as it left
  -- (Parun.Types.LastKnown.host). Bob's second Piker is not interchangeable
  -- with that one while the trigger waits (Parun.Engine.Interchangeable's
  -- namedByAnother); a third Piker the Aura never touched is the control. The
  -- gameplay case is data/scenarios/aura's Leechcraft scenario.
  Spec.it s "CR 608.2h a departed Aura's enters trigger still names the creature it enchanted" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    leechcraft <- S.printingOf s registry "Bewitching Leechcraft"
    let (enchanted, g1) = S.addPermanent piker S.bob (S.landsInPlay island 2)
        (bystander, g2) = S.addPermanent piker S.bob g1
        (untouched, g3) = S.addPermanent piker S.bob g2
        (withSpell, spellId) = S.handOne leechcraft g3
        triggered = S.runPure S.identityAnswer (S.runPure S.identityAnswer (S.runPure (aimedAtObject enchanted) withSpell (S.cast S.alice spellId)) Stack.resolveTop) Engine.settleForPriority
        auras = Set.toList (Game.attachments enchanted triggered)
        destroyed = Foldable.foldl' (\g aura -> S.runPure S.identityAnswer g (Event.changeZone Settle.none aura Zone.Graveyard)) triggered auras
        resolved = S.runPure S.identityAnswer destroyed Stack.resolveTop
        tappedOf oid g = fmap Object.tapped (Game.lookupObject oid g)
        alike = Interchangeable.objects (Projection.projectAll destroyed) destroyed
    Spec.assertEqWith s "the enchanted Piker is tapped, the bystander is not" (tappedOf enchanted resolved, tappedOf bystander resolved) (Just TapState.Tapped, Just TapState.Untapped)
    Spec.assertEqWith s "while the trigger waits, the enchanted Piker is not alike with the bystander" (alike enchanted bystander, alike bystander enchanted) (False, False)
    Spec.assertEqWith s "control leg: two Pikers the Aura never touched are alike" (alike bystander untouched) True
    Spec.assertEqWith s "CR 608.2h the departed Aura's view names the host it had" (fmap (fmap (Recipient.objectOf <=< Filter.attachedTo) . Projection.viewWithLastKnownAnywhere destroyed) auras) [Just (Just enchanted)]
    Spec.assertEqWith s "setup: one Aura, gone, its trigger waiting, the Piker untapped" (Foldable.length auras, Foldable.any (\x -> Set.member x (GameState.battlefield destroyed)) auras, Foldable.length (TurnRegisters.stack (GameState.turn destroyed)), tappedOf enchanted destroyed) (1, False, 1, Just TapState.Untapped)
  -- CR 704.5n: "If an Equipment or Fortification is attached to an illegal
  -- permanent or to a player, it becomes unattached from that permanent or
  -- player. It REMAINS ON THE BATTLEFIELD." The shape difference from an
  -- Aura, which CR 704.5m buries instead; see #193.
  Spec.it s "CR 704.5n an Equipment whose creature dies detaches and stays on the battlefield" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    let base = Setup.emptyGame S.bothPlayers
        (creature, withCreature) = S.addPermanent piker S.alice base
        (equip, g2) = S.addPermanent bonesplitter S.alice withCreature
        attached = S.attach equip creature g2
        gone = S.runPure S.identityAnswer attached (Event.changeZone Settle.none creature Zone.Graveyard)
        after = S.settleSba gone
    Spec.assertBool s (Set.member equip (GameState.battlefield after)) "the Equipment survives"
    Spec.assertEqWith s "and is unattached" (fmap Object.attachedTo (Game.lookupObject equip after)) (Just Nothing)
  -- CR 301.5: "It can't legally be attached to anything that isn't a
  -- creature." An Equipment left on a noncreature permanent detaches too --
  -- the same SBA, a different way of becoming illegal.
  Spec.it s "CR 301.5 an Equipment attached to a noncreature permanent detaches" $ do
    mountain <- S.printingOf s registry "Mountain"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    let base = Setup.emptyGame S.bothPlayers
        (land, withLand) = S.addPermanent mountain S.alice base
        (equip, g2) = S.addPermanent bonesplitter S.alice withLand
        attached = S.attach equip land g2
        after = S.settleSba attached
    Spec.assertBool s (Set.member equip (GameState.battlefield after)) "the Equipment survives"
    Spec.assertEqWith s "and is unattached" (fmap Object.attachedTo (Game.lookupObject equip after)) (Just Nothing)

-- alice's board for the fortify cases, with four Forests to pay with. The
-- timing is set by hand because CR 702.67a's "activate only as a sorcery" is a
-- real gate (CR 307.5).
--
-- Never tap the Arbor: Darksteel Garrison's "becomes tapped" trigger would put
-- a second object on the stack.
fortifyBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
fortifyBoard s registry = do
  forest <- S.printingOf s registry "Forest"
  dryadArbor <- S.printingOf s registry "Dryad Arbor"
  tower <- S.printingOf s registry "Tower of the Magistrate"
  garrison <- S.printingOf s registry "Darksteel Garrison"
  let base = S.landsInPlay forest 4
      (arborId, g1) = S.addPermanent dryadArbor S.alice base
      (towerId, g2) = S.addPermanent tower S.alice g1
      (garrisonId, g3) = S.addPermanent garrison S.alice g2
  pure
    ( arborId,
      towerId,
      garrisonId,
      g3
        { GameState.turn =
            (GameState.turn g3)
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.priority = Just S.alice
              }
        }
    )

-- CR 702.16a's "protection from artifacts", the quality Tower of the Magistrate
-- grants and the one Darksteel Garrison has.
protectionFromArtifacts :: Keyword.Keyword
protectionFromArtifacts = Keyword.Protection Protection.MkProtection {Protection.quality = Filter.Type.HasCardType CardType.Artifact, Protection.spares = Nothing}

-- CR 301.6 / 702.67: Fortifications. Dryad Arbor is the host because CR 702.16d
-- needs a land that can gain protection, and the pool's grants reach only
-- creatures. Tower of the Magistrate is the grant: the Garrison is a colorless
-- artifact, so "artifacts" is the one quality of it a printed card can name.
fortificationSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
fortificationSpec s registry = Spec.describe s "Fortification" $ do
  -- CR 702.16b, not rule 702.16d's first sentence: a Fortification is the
  -- source of its own fortify ability, so a protected land is refused as a
  -- TARGET before "can't be fortified" is reached. The two readings agree here
  -- (attachRestrictionSpec's header).
  Spec.it s "CR 702.16b a land with protection from artifacts is not offered to the fortify ability" $ do
    (arborId, towerId, garrisonId, gs) <- fortifyBoard s registry
    case (Projection.abilitiesOf garrisonId gs, Projection.abilitiesOf towerId gs) of
      ([fortifyAbility], [_, protect]) -> do
        let protected =
              let activated = S.runPure (aimAtOffered arborId) gs (Activate.activateAbility S.alice towerId protect)
               in S.runPure (aimAtOffered arborId) activated Stack.resolveTop
            after =
              let activated = S.runPure (aimAtOffered arborId) protected (Activate.activateAbility S.alice garrisonId fortifyAbility)
               in S.runPure (aimAtOffered arborId) activated Stack.resolveTop
        Spec.assertEqWith s "the fortify resolved onto nothing" (fmap Object.attachedTo (Game.lookupObject garrisonId after)) (Just Nothing)
        Spec.assertBool s (Projection.hasKeyword protectionFromArtifacts arborId protected) "the land had the protection when the fortify resolved"
      abilities -> Spec.assertFailure s ("expected one fortify ability and two Tower abilities, got " <> show (fmap Foldable.length abilities))
  -- CR 301.6: "It can't legally be attached to an object that isn't a land."
  -- CR 704.5n's illegal-host conjunct, the Equipment group's CR 301.5 case with
  -- the card types swapped. Hand-built, because rule 702.67a's own target slot
  -- would never offer a creature.
  Spec.it s "CR 301.6 a Fortification attached to a nonland detaches and stays on the battlefield" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    garrison <- S.printingOf s registry "Darksteel Garrison"
    let base = Setup.emptyGame S.bothPlayers
        (creature, withCreature) = S.addPermanent piker S.alice base
        (garrisonId, g2) = S.addPermanent garrison S.alice withCreature
        attached = S.attachTo garrisonId (Recipient.ToObject creature) g2
        after = S.settleSba attached
    Spec.assertEqWith s "the Fortification is unattached" (fmap Object.attachedTo (Game.lookupObject garrisonId after)) (Just Nothing)
    Spec.assertBool s (Set.member garrisonId (GameState.battlefield after)) "and survives"

-- CR 704.5p, the sibling of CR 704.5n above: 704.5n asks whether the HOST is
-- still legal, and this asks whether the attached permanent may be attached to
-- anything at all. Both detach and leave the permanent on the battlefield.
unattachableSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
unattachableSpec s registry = Spec.describe s "Unattachable" $ do
  -- CR 704.5p, second sentence: "if any nonbattle, noncreature permanent that's
  -- neither an Aura, an Equipment, nor a Fortification is attached to an object
  -- or player, it becomes unattached and remains on the battlefield." The
  -- attachment is hand-built, the way the CR 301.5 case in the Equipment group
  -- above hand-builds an Equipment on a land. What it pins is that the branch
  -- reads the permanent's own types and not its host's: the Piker here is a
  -- legal host for anything that may be attached at all.
  Spec.it s "CR 704.5p a land attached to a creature detaches and stays on the battlefield" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let base = Setup.emptyGame S.bothPlayers
        (creature, withCreature) = S.addPermanent piker S.alice base
        (land, g2) = S.addPermanent mountain S.alice withCreature
        attached = S.attach land creature g2
        after = S.settleSba attached
    Spec.assertBool s (Set.member land (GameState.battlefield after)) "the land survives"
    Spec.assertEqWith s "and is unattached" (fmap Object.attachedTo (Game.lookupObject land after)) (Just Nothing)

-- CR 702.5d: "Auras that can enchant a player can target and be attached to
-- players. Such Auras can't target permanents and can't be attached to
-- permanents." Curse of Death's Hold is the proving card -- "Enchant player.
-- Creatures enchanted player controls get -1/-1" -- and it is the one that needs
-- BOTH halves of an enchant-player Aura: the Pool.Players enchant slot, which
-- Face.enchant could already express, and a static ability whose affected set is
-- reached THROUGH the enchanted player (Affected.AttachedPlayerControls).
enchantPlayerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
enchantPlayerSpec s registry = Spec.describe s "EnchantPlayer" $ do
  -- SYNTHETIC. "Synthetic Puppeteer's Yoke" {3}{U}{U} Enchantment - Aura:
  -- "Enchant player. You control all permanents enchanted player controls." The
  -- only shape that reaches Affected.AttachedPlayerControls through the CR
  -- 613.1b layer-2 fold; nothing printed hands control over through the
  -- enchanted player (Scryfall, 2026-09-08).
  --
  -- Two card types, so a creature-only filter fails. CR 302.6: the Piker
  -- settles under bob first, so only alice's own untap step lets her attack
  -- with it.
  --
  -- THREE SEATS: carol's Piker is what a set that dropped the controller
  -- conjunct would sweep up too.
  Spec.it s "CR 613.1b/303.4m a static grant reached through the enchanted player hands over every permanent they control" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    forest <- S.printingOf s registry "Forest"
    yoke <- S.printingOf s registry "Synthetic Puppeteer's Yoke"
    let (creature, withCreature) = S.addPermanent piker S.bob S.threePlayerGame
        (land, withLand) = S.addPermanent forest S.bob withCreature
        (hers, withHers) = S.addPermanent piker S.carol withLand
        his = S.runPure S.identityAnswer withHers (Engine.settleAll S.bob)
        (aura, withAura) = S.addPermanent yoke S.alice his
        yoked = S.attachTo aura (Recipient.ToPlayer S.bob) withAura
        settled = S.runPure S.identityAnswer yoked (Engine.settleAll S.alice)
        gone = S.runPure S.identityAnswer settled (Event.changeZone Settle.none aura Zone.Graveyard)
    Spec.assertBool s (Combat.canAttack S.alice creature settled) "alice attacks with the creature the enchanted player owns"
    Spec.assertEqWith s "his Forest is hers too -- permanents, not creatures -- and carol's Piker is nobody's business" (fmap (\oid -> Projection.controllerOf oid settled) [land, hers]) [Just S.alice, Just S.carol]
    Spec.assertEqWith s "CR 604.2: the Yoke leaves and bob has his Piker back" (Projection.controllerOf creature gone) (Just S.bob)
  -- CR 613.8a/613.8b the other way round: a steal that hands carol's Piker TO
  -- the enchanted player changes what the Yoke applies to, so the Yoke waits
  -- for it even though it is older, and then takes the Piker. In timestamp
  -- order alone the Yoke would apply first, find the Piker carol's, and leave
  -- it to the steal. The steal is a stored layer-2 effect with its own
  -- timestamp, as an Act of Treason bob cast would leave.
  Spec.it s "CR 613.8b a permanent stolen for the enchanted player after the Yoke is handed over" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    forest <- S.printingOf s registry "Forest"
    yoke <- S.printingOf s registry "Synthetic Puppeteer's Yoke"
    let (creature, withCreature) = S.addPermanent piker S.carol S.threePlayerGame
        (_, withLand) = S.addPermanent forest S.bob withCreature
        (aura, withAura) = S.addPermanent yoke S.alice withLand
        stolen = S.giveControl creature S.bob (S.attachTo aura (Recipient.ToPlayer S.bob) withAura)
    Spec.assertEqWith s "alice controls carol's Piker" (Projection.controllerOf creature stolen) (Just S.alice)

-- CR 303.4f's Aura entering under a player who does not own it: alice takes
-- bob's Archnemesis ("Enchant opponent") with Crime, so CR 109.5's "you" and CR
-- 702.16k's "that player controls" are both alice, never bob, its owner.
--
-- A PAIR differing in bob's Absolute Virtue alone: without it the Aura enchants
-- bob, with it nothing is legal and CR 303.4g leaves the card where it was.
-- Judged as bob's, the Aura would go onto alice in both.
crimeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
crimeSpec s registry =
  let crime = CardName.MkCardName (Text.pack "Crime")
      -- Eight lands for a {3}{W}{B} sorcery, twice its cost, so a payment that taps
      -- one source at a time cannot fail for reasons of its own.
      lands plains swamp = S.landsFor swamp S.alice 4 (S.landsFor plains S.alice 4 (Setup.emptyGame S.bothPlayers))
      -- Cast the named half, resolve, and take one CR 704.3 pass.
      run :: (forall r. Prompt.Prompt r -> r) -> CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
      run answer half spell gs =
        S.settleSba (snd (Engine.runGamePure answer gs (Cast.castSpell S.manaPerformer S.alice spell half Facing.FaceUp >> Stack.resolveTop)))
      archnemesisBoard withVirtue = do
        plains <- S.printingOf s registry "Plains"
        swamp <- S.printingOf s registry "Swamp"
        card <- S.printingOf s registry "Crime"
        archnemesis <- S.printingOf s registry "Archnemesis"
        virtue <- S.printingOf s registry "Absolute Virtue"
        let base = lands plains swamp
            guarded = if withVirtue then snd (S.addPermanent virtue S.bob base) else base
            (auraId, withAura) = S.addGraveyardCard archnemesis S.bob guarded
            (gs, spell) = S.handOne card withAura
            after = run S.castAnswer crime spell gs
            returned = filter (\oid -> Game.cardOf oid after == Just (Printing.card archnemesis)) (Set.toList (GameState.battlefield after))
        pure (auraId, spell, returned, after)
   in Spec.describe s "Crime // Punishment" $ do
        Spec.it s "CR 303.4f bob's Archnemesis enters under alice enchanting bob, her opponent" $ do
          (_, _, returned, after) <- archnemesisBoard False
          Spec.assertEqWith s "Archnemesis enchants bob" (fmap (\oid -> Game.lookupObject oid after >>= Object.attachedTo) returned) [Just (Recipient.ToPlayer S.bob)]
          Spec.assertEqWith s "and alice controls it" (fmap (\x -> Projection.controllerOf x after) returned) [Just S.alice]
        -- The ObjectId is the discriminator, for CR 303.4g's reason:
        -- "remains in its current zone" and "entered and was buried" are the same
        -- zone, and only a move mints a new id (CR 400.7).
        Spec.it s "CR 303.4g / 702.16k with bob protected from alice, Archnemesis never leaves his graveyard" $ do
          (auraId, spell, returned, after) <- archnemesisBoard True
          Spec.assertEqWith s "the Aura is the same object it always was, still in bob's graveyard" (fmap Object.zone (Game.lookupObject auraId after)) (Just Zone.Graveyard)
          Spec.assertEqWith s "and no Archnemesis reached the battlefield" returned []
          Spec.assertBool s (Maybe.isNothing (Game.lookupObject spell after)) "while Crime did resolve and leave the stack"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Aura" $ do
  auraSpec s registry
  equipmentSpec s registry
  fortificationSpec s registry
  unattachableSpec s registry
  reattachSpec s registry
  auraGraftSpec s registry
  enchantPlayerSpec s registry
  crimeSpec s registry
  attachRestrictionSpec s registry
  bestowSpec s registry
  licidSpec s registry
  equipmentTokenSpec s registry
  auraTokenSpec s registry
  animateDeadSpec s registry
  groupAttachSpec s registry
  auraSwapSpec s registry

-- The battlefield permanents attached to `host`: how a test finds a resolved
-- Aura spell, whose own id names nothing afterwards (CR 400.7).
--
-- Compared through Recipient.objectOf because the stored tag is the enchant
-- slot's, not the host's: a Pool.Creatures slot stores ToCreature, a
-- Pool.Permanents slot ToObject.
attachedTo :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
attachedTo host gs =
  filter
    (\oid -> (Game.lookupObject oid gs >>= Object.attachedTo >>= Recipient.objectOf) == Just host)
    (Set.toList (GameState.battlefield gs))

-- The slot named "target" on a card's FIRST printed activated ability -- the
-- committed declaration, not a restatement of it, so a test asserting what it admits
-- is asserting what the card really says. Crown of the Ages and Miracle Worker are
-- the two callers, each printing exactly one such ability.
activatedTargetSlot :: Printing.Printing -> Maybe TargetSlot.TargetSlot
activatedTargetSlot printing = case Face.activatedAbilities (S.combinedFace printing) of
  ability : _ -> Map.lookup (SlotName.MkSlotName (Text.pack "target")) (Modal.allTargetSlots (ActivatedAbility.modal ability))
  [] -> Nothing

-- Answers Prompt.ChooseTargets by FILTERING the offered set down to the recipients
-- that name one object, rather than constructing a recipient of its own: a
-- hand-built Recipient.ToObject the pool never offered is dropped by CR 608.2b's
-- re-read at resolution with no error, which is how a targeting test goes green
-- and empty.
aimAtOffered :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtOffered oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) (Just oid) . Recipient.objectOf) . snd) sets
  _ -> S.identityAnswer p

-- CR 701.3 Attach, aimed at the effect's TARGET rather than at its source: an
-- opcode that moves an Aura already on the battlefield, which the Auras unit left
-- unbuilt. Crown of the Ages is the proving card -- "{4}, {T}: Attach target Aura
-- attached to a creature to another creature".
reattachSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
reattachSpec s registry = Spec.describe s "Reattach" $ do
  -- CR 303.4b through the target slot: the same Aura is offered on the Piker
  -- and withheld on a Mountain, so AttachedTo's narrowing does the work.
  --
  -- The Aura on a noncreature permanent is hand-built: CR 704.5m would bury it
  -- on the next state-based-action pass.
  Spec.it s "CR 303.4b Crown of the Ages offers an Aura on a creature and not one on a land" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    crown <- S.printingOf s registry "Crown of the Ages"
    let base = Setup.emptyGame S.bothPlayers
        (creature, g1) = S.addPermanent piker S.alice base
        (land, g2) = S.addPermanent mountain S.alice g1
        (aura, g3) = S.addPermanent unholyStrength S.alice g2
        (crownObj, g4) = S.addPermanent crown S.alice g3
        onCreature = S.attach aura creature g4
        onLand = S.attach aura land g4
        offered gs = fmap (\theSlot -> Target.legalRecipients StackObjectKind.Spell (Just S.alice) crownObj theSlot gs) (activatedTargetSlot crown)
        admits oid gs = fmap (Set.member (Recipient.ToObject oid)) (offered gs)
    Spec.assertEqWith s "on the Piker the Aura is a legal target" (admits aura onCreature) (Just True)
    Spec.assertEqWith s "on the Mountain it is not" (admits aura onLand) (Just False)
    -- Not vacuous for a second reason: the slot rejects the Crown itself on
    -- the very board where it accepts the Aura.
    Spec.assertEqWith s "and the Crown is never a candidate" (admits crownObj onCreature) (Just False)
  -- CR 303.4j: a FAILURE MODE, not a fizzle -- the ability resolved and only
  -- the move did not happen.
  --
  -- No card in the pool reaches a destination that is not a creature: one
  -- chosen on resolution is only ever one the Aura may enchant (CR 608.2d). So
  -- the destination is a slot's, driven directly.
  Spec.it s "CR 303.4j attaching an Aura to something it cannot enchant leaves it where it was" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    crown <- S.printingOf s registry "Crown of the Ages"
    let base = Setup.emptyGame S.bothPlayers
        (first, g1) = S.addPermanent piker S.alice base
        (land, g2) = S.addPermanent mountain S.alice g1
        (aura, g3) = S.addPermanent unholyStrength S.alice g2
        (crownObj, g4) = S.addPermanent crown S.alice g3
        gs = S.attach aura first g4
        slot = SlotName.MkSlotName (Text.pack "target")
        host = SlotName.MkSlotName (Text.pack "host")
        slots = Map.fromList [(slot, Set.singleton (Recipient.ToObject aura)), (host, Set.singleton (Recipient.ToObject land))]
        after =
          S.runPure S.identityAnswer gs $
            Resolve.applyEffect
              crownObj
              crownObj
              S.alice
              slots
              slots
              (Effect.AttachBound (AttachBound.MkAttachBound slot host))
        stampOf g = fmap Object.timestamp (Game.lookupObject aura g)
        settled = S.settleSba (S.settleSba after)
    Spec.assertEqWith s "the Aura did not move onto the land" (fmap Object.attachedTo (Game.lookupObject aura after)) (Just (Just (Recipient.ToCreature first)))
    Spec.assertEqWith s "and was not restamped" (stampOf after) (stampOf gs)
    Spec.assertEqWith s "the Piker still has the bonus" (S.powerToughnessOf first after) (Just (4, 2))
    -- CR 704.5m: a failed move must not leave the Aura in a state the
    -- state-based actions then punish -- it is still on a legal host.
    Spec.assertBool s (Set.member aura (GameState.battlefield settled)) "and the Aura is not buried afterwards"

-- CR 303.4e: an effect that changes the AURA's own controller and moves it in
-- one resolution (Aura Graft).
--
-- "attached to a permanent" excludes an enchant-player Aura (CR 303.4).
-- "another permanent IT CAN ENCHANT" is Filter.CanHostSubject, a restriction on
-- the choice, unlike CR 303.4j's backstop for a destination nobody chooses on
-- resolution.
auraGraftSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
auraGraftSpec s registry = Spec.describe s "AuraGraft" $ do
  -- Between a host leaving and the pass that buries the Aura (CR 704.5m), the
  -- recorded attachment names an object no longer on the battlefield, which CR
  -- 110.1 says is no permanent. So the atom has to read the battlefield rather
  -- than stop at the stored recipient.
  --
  -- Hand-built, since CR 704.3 runs the pass before a player gets priority.
  Spec.it s "CR 110.1 an Aura whose host has left the battlefield is not attached to a permanent" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    auraGraft <- S.printingOf s registry "Aura Graft"
    let base = Setup.emptyGame S.bothPlayers
        (creature, g1) = S.addPermanent piker S.alice base
        (aura, g2) = S.addPermanent unholyStrength S.alice g1
        (gs, graft) = S.handOne auraGraft (S.attach aura creature g2)
        bounced = S.runPure S.identityAnswer gs (Event.changeZone Settle.none creature Zone.Hand)
        offers g = fmap (Set.member (Recipient.ToObject aura) . (\theSlot -> Target.legalRecipients StackObjectKind.Spell (Just S.alice) graft theSlot g)) (S.spellTargetSlot auraGraft)
    Spec.assertEqWith s "while the Piker is there the Aura is a legal target" (offers gs) (Just True)
    -- CR 400.7 minted a new object in the hand, so the recipient the Aura
    -- still holds names an id nothing on the battlefield answers to.
    Spec.assertBool s (Maybe.isJust (Game.lookupObject aura bounced >>= Object.attachedTo)) "the Aura is still attached to the old id"
    Spec.assertEqWith s "but it is no longer attached to a PERMANENT" (offers bounced) (Just False)

auraSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
auraSpec s registry = Spec.describe s "Aura" $ do
  -- CR 608.2b: an Aura spell is the first PERMANENT spell in this pool that
  -- can be countered on resolution. Before this task, Stack sent every
  -- permanent spell to the battlefield with no target check at all.
  Spec.it s "CR 608.2b: an Aura spell whose target left is countered on resolution" $ do
    swamp <- S.printingOf s registry "Swamp"
    piker <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    let base = S.landsInPlay swamp 1
        (creature, withCreature) = S.addPermanent piker S.bob base
        (gs, spellId) = S.handOne unholyStrength withCreature
        cast = snd (Engine.runGamePure S.identityAnswer gs (S.cast S.alice spellId))
        -- The target leaves in response, so no legal target remains at resolution.
        bounced = S.runPure S.identityAnswer cast (Event.changeZone Settle.none creature Zone.Hand)
        after = snd (Engine.runGamePure S.identityAnswer bounced Stack.resolveTop)
    Spec.assertEqWith s "nothing attached on the battlefield" (filter (\o -> Object.zone o == Zone.Battlefield && Maybe.isJust (Object.attachedTo o)) (Map.elems (GameState.objects after))) []
    Spec.assertEqWith s "the Aura is in its owner's graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
  -- CR 704.5m, and CR 704.3's repeat. SBAs are simultaneous, so the pass that
  -- buries the creature judged the Aura against a state in which that creature was
  -- still there; the Aura falls off on the NEXT pass. Asserting both passes is the
  -- point -- an implementation that dropped the Aura in pass one would be reading
  -- post-pass state, which is what CR 704.3's "simultaneously" forbids.
  Spec.it s "CR 704.5m: an Aura whose creature died falls off on the next SBA pass" $ do
    swamp <- S.printingOf s registry "Swamp"
    piker <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    let base = S.landsInPlay swamp 1
        (creature, withCreature) = S.addPermanent piker S.bob base
        (aura, withAura) = S.addPermanent unholyStrength S.alice withCreature
        attached = S.attach aura creature withAura
        -- Goblin Piker is 2/1; Unholy Strength makes it 4/2, so 2 damage is not
        -- lethal and 3 is (CR 704.5g reads TOTAL marked damage against projected
        -- toughness).
        damaged = S.markDamage creature 3 attached
        pass1 = S.settleSba damaged
        pass2 = S.settleSba pass1
    Spec.assertEqWith s "the creature is gone after pass one" (Game.lookupObject creature pass1) Nothing
    Spec.assertBool s (Set.member aura (GameState.battlefield pass1)) "the Aura is still on the battlefield after pass one"
    Spec.assertBool s (not (Set.member aura (GameState.battlefield pass2))) "the Aura is gone from the battlefield after pass two"
    Spec.assertEqWith s "and is in its OWNER's graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice pass2)) 1
  -- CR 704.5m's remaining clause: unattached. Its third clause -- attached to an
  -- object the enchant slot no longer admits (CR 303.4c) -- is reached two ways:
  -- by a CONTROL change (the Control Magic and Setessan Training case below), and
  -- by the host ceasing to be a creature at all, which is the pair of cases
  -- immediately after this one.
  Spec.it s "CR 704.5m: an unattached Aura on the battlefield goes to the graveyard" $ do
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    let base = Setup.emptyGame S.bothPlayers
        (aura, gs) = S.addPermanent unholyStrength S.alice base
        after = S.settleSba gs
    Spec.assertBool s (not (Set.member aura (GameState.battlefield after))) "never attached, so it falls off immediately"
  -- CR 604.2 / 613.1b: a control grant under an "as long as" clause takes the
  -- Piker only while the clause holds. The two boards without Confiscate differ
  -- in alice's Forest alone. With it, Confiscate is the NEWER effect, so in
  -- timestamp order alone the Usurpation would apply first and still see
  -- alice's Forest; CR 613.8a makes the Usurpation wait on the steal that
  -- changes whether it exists, and it then finds no Forest of alice's.
  Spec.it s "CR 604.2/613.8a a control grant applies only while its as-long-as clause holds" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    forest <- S.printingOf s registry "Forest"
    usurpation <- S.printingOf s registry "Synthetic Sylvan Usurpation"
    confiscate <- S.printingOf s registry "Confiscate"
    let (creature, withCreature) = S.addPermanent piker S.bob S.threePlayerGame
        usurped gs = let (a, g) = S.addPermanent usurpation S.alice gs in S.attach a creature g
        (land, withLand) = S.addPermanent forest S.alice withCreature
        withForest = usurped withLand
        withoutForest = usurped withCreature
        confiscated = let (c, g) = S.addPermanent confiscate S.bob withForest in S.attach c land g
        onTurnOf pid gs =
          S.runPure
            S.identityAnswer
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.activePlayer = pid
                    }
              }
            (Engine.settleAll pid)
    Spec.assertBool s (Combat.canAttack S.alice creature (onTurnOf S.alice withForest)) "alice, who controls a Forest, may attack with bob's Piker"
    Spec.assertBool s (Combat.canAttack S.bob creature (onTurnOf S.bob withoutForest)) "with no Forest of alice's, bob keeps his Piker"
    Spec.assertBool s (Combat.canAttack S.bob creature (onTurnOf S.bob confiscated)) "once bob confiscates alice's Forest, bob has his Piker back"
  -- CR 302.6 across turns (#62): control from an Aura is INDEFINITE, so alice
  -- still holds the creature at her own untap step, where Engine.settleAll must
  -- settle it for its controller. Act of Treason cannot test this: its control
  -- ends at cleanup (CR 514.2).
  --
  -- Nothing is forced. The middle assertion, that the steal makes the Piker
  -- sick again for alice, is what #198 got wrong.
  Spec.it s "CR 302.6 (#62): a creature held under indefinite control settles at the thief's untap step" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    controlMagic <- S.printingOf s registry "Control Magic"
    let base = Setup.emptyGame S.bothPlayers
        (creature, withCreature) = S.addPermanent piker S.bob base
        settledForBob = S.runPure S.identityAnswer withCreature (Engine.settleAll S.bob)
        (aura, withAura) = S.addPermanent controlMagic S.alice settledForBob
        stolen = S.attach aura creature withAura
        settled = S.runPure S.identityAnswer stolen (Engine.settleAll S.alice)
    Spec.assertEqWith s "alice controls it" (Projection.controllerOf creature stolen) (Just S.alice)
    Spec.assertBool s (not (Combat.canAttack S.alice creature stolen)) "the turn she steals it, it cannot attack"
    Spec.assertBool s (Combat.canAttack S.alice creature settled) "and it has settled under her control, so it can attack"

-- CR 303.4's last sentence and CR 301.5's equivalent for an Equipment
-- (Parun.Engine.AttachRestriction). Consecrate Land and Goblin Brawler between
-- them reach both places the answer is asked: the move
-- (Parun.Engine.Attach.attachmentFor, CR 701.3a) and the state-based re-check
-- (Parun.Engine.Sba.fallsOff, CR 704.5m/303.4c).
--
-- TARGETING is deliberately not restricted, as both cards' Gatherer rulings
-- say; only protection forbids it, by CR 702.16b.
--
-- Protection also mints this restriction (CR 702.16c, 702.16d). What stays here
-- is what a scenario cannot build: a second White Ward (a placement refuses an
-- Aura the host is protected from) and a Nemesis whose choice follows the
-- attachment.
--
-- Rule 702.16d's ATTACH GATE is not proved here: an equip or fortify ability's
-- source is the attaching permanent itself, so CR 702.16b refuses the target
-- first. data/scenarios/aura/'s "CR 702.16b/702.16d whole cards" board proves
-- it through Effect.AttachBound, whose source is a third object.
attachRestrictionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
attachRestrictionSpec s registry = Spec.describe s "AttachRestriction" $ do
  -- CR 301.5b's last sentence, at the MOVE: "if an effect attempts to attach an
  -- Equipment to an object that can't be equipped by it, the Equipment doesn't
  -- move." The equip ability targets legally either way, so the two runs differ
  -- in exactly one thing -- which creature the target slot names -- and the
  -- Piker run is the positive control that says the board, the mana and the
  -- ability all work.
  Spec.it s "CR 301.5b whole cards: Bonesplitter equips the Piker and fails to move onto Goblin Brawler" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    brawler <- S.printingOf s registry "Goblin Brawler"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    let base0 = S.landsInPlay island 1
        (pikerId, base1) = S.addPermanent piker S.alice base0
        (brawlerId, base2) = S.addPermanent brawler S.alice base1
        (splitterId, base3) = S.addPermanent bonesplitter S.alice base2
        ready =
          base3
            { GameState.turn =
                (GameState.turn base3)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        -- From the PROJECTION, not the face: Bonesplitter declares CR 702.6a's
        -- keyword and prints no activated ability of its own.
        equip = case Projection.abilitiesOf splitterId ready of
          ability : _ -> Just ability
          [] -> Nothing
    case equip of
      Nothing -> Spec.assertFailure s "Bonesplitter should offer rule 702.6a's minted equip ability"
      Just ability -> do
        let run victim =
              snd
                ( Engine.runGamePure
                    (aimRecipient (Recipient.ToCreature victim))
                    (snd (Engine.runGamePure (aimRecipient (Recipient.ToCreature victim)) ready (Activate.activateAbility S.alice splitterId ability)))
                    Stack.resolveTop
                )
            ontoPiker = run pikerId
            ontoBrawler = run brawlerId
        Spec.assertEqWith s "before: a plain 2/1 Piker" (S.powerToughnessOf pikerId ready) (Just (2, 1))
        Spec.assertEqWith s "before: a plain 2/2 Brawler" (S.powerToughnessOf brawlerId ready) (Just (2, 2))
        -- CR 303.4/301.5's destination limit, at gameplay level: the +2/+0 never
        -- arrives, because the Equipment never moved.
        Spec.assertEqWith s "CR 301.5b: the Brawler is still a 2/2" (S.powerToughnessOf brawlerId ontoBrawler) (Just (2, 2))
        Spec.assertEqWith s "and the Bonesplitter is still unattached" (fmap Object.attachedTo (Game.lookupObject splitterId ontoBrawler)) (Just Nothing)
        -- The positive control on the same board: nothing about the equip
        -- ability, the mana or the target slot is broken.
        Spec.assertEqWith s "the Piker it CAN equip is a 4/1" (S.powerToughnessOf pikerId ontoPiker) (Just (4, 1))
        Spec.assertEqWith s "with the Bonesplitter on it (CR 701.3a)" (fmap Object.attachedTo (Game.lookupObject splitterId ontoPiker)) (Just (Just (Recipient.ToCreature pikerId)))
  -- CR 702.16n's "this Aura" form and its last sentence, on a pair of boards
  -- differing only in a second White Ward. Placed by hand, since CR 702.16b
  -- and CR 702.16c keep a second Ward from being cast or attached onto a
  -- creature the first protects; data/scenarios/white-ward-spares-itself.json
  -- is the cast road.
  Spec.it s "CR 702.16n whole cards: one White Ward stays on its creature, and two bury each other" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    ward <- S.printingOf s registry "White Ward"
    let (host, base1) = S.addPermanent piker S.alice S.threePlayerGame
        (firstWard, base2) = S.addPermanent ward S.alice base1
        alone = S.attach firstWard host base2
        (secondWard, base3) = S.addPermanent ward S.alice alone
        paired = S.attach secondWard host base3
        afterAlone = S.settleSba alone
        afterPaired = S.settleSba paired
    Spec.assertBool s (not (S.onBattlefield firstWard afterPaired) && not (S.onBattlefield secondWard afterPaired)) "CR 702.16n: each Ward's protection from white buries the other"
    Spec.assertBool s (S.onBattlefield firstWard afterAlone) "and a lone Ward stays on the creature it protects"
  -- CR 702.16k's Aura sentence, by True-Name Nemesis's Filter.OfChosenPlayer
  -- (Parun.Engine.Keyword.withChoices,
  -- Parun.Engine.AttachRestriction.barredBy).
  --
  -- THREE SEATS and a pair of boards differing only in WHOM the Nemesis chose:
  -- only who CONTROLS the Pacifism can decide the case, and two seats would
  -- collapse "the chosen player" onto alice.
  --
  -- The choice ARRIVES AFTER the attachment, since the attach gate would
  -- otherwise refuse the pairing. The stamp stands in for the entry choice,
  -- which Parun.DamageSpec's True-Name Nemesis group proves.
  Spec.it s "CR 702.16k whole cards: a Nemesis that chose alice buries her Aura, and one that chose carol keeps it" $ do
    nemesis <- S.printingOf s registry "True-Name Nemesis"
    pacifism <- S.printingOf s registry "Pacifism"
    let (nemesisId, base1) = S.addPermanent nemesis S.bob S.threePlayerGame
        (auraId, base2) = S.addPermanent pacifism S.alice base1
        wearing = S.attach auraId nemesisId base2
        chose who = S.settleSba (wearing {GameState.objects = Map.adjust (\o -> o {Object.chosen = (Object.chosen o) {ObjectChoices.players = Map.singleton Acquisition.Own (Map.singleton (PlayerChoice.ChosenPlayer ChoiceOrdinal.First) who)}}) nemesisId (GameState.objects wearing)})
        choseAlice = chose S.alice
        choseCarol = chose S.carol
    Spec.assertBool s (Set.member auraId (GameState.battlefield (S.settleSba wearing))) "before any choice the Aura is legally attached"
    Spec.assertBool s (not (Set.member auraId (GameState.battlefield choseAlice))) "CR 702.16k / 704.5m alice was chosen, so her Aura is off the battlefield after one pass"
    Spec.assertBool s (Set.member auraId (GameState.battlefield choseCarol)) "and with carol chosen instead the same Aura stays where it is"
    Spec.assertEqWith s "CR 704.5m in its owner's graveyard, and alice owns it" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice choseAlice)) 1

-- Answers every target slot with one fixed recipient, deferring everything else
-- to S.identityAnswer. These cases mix a
-- Pool.Creatures slot (Unholy Strength's enchant) with a Pool.Permanents one
-- (Crown of the Ages' "target Aura"), and a recipient tagged for the wrong pool
-- is not in the legal set at all.
aimRecipient :: Recipient.Recipient -> Prompt.Prompt r -> r
aimRecipient recipient p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton recipient)) sets
  _ -> S.identityAnswer p

-- The names of the cards in a player's HAND. Where a destination assertion has to
-- go, because S.countByName sums the hand with the library and a search that
-- moves a card from one to the other leaves that sum unchanged.
handNames :: PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
handNames pid gs = Maybe.mapMaybe (fmap S.nameOf . flip Game.cardOf gs) (Game.zoneMembers Zone.Hand pid gs)

-- CR 702.103: bestow. ONE board and two answerers, so only the candidate CR
-- 601.2b's announcement settles on differs. TWO creatures to enchant: a board
-- with one cannot tell "the granted enchant slot was consulted" from "the host
-- was hardcoded".
--
-- CR 702.103d: Thalia, Guardian of Thraben (CR 601.2f, 118.9d) and Aether Storm
-- (CR 601.3a) judge the Aura the spell becomes rather than the creature it
-- prints.
--
-- The LAST case has no creature and then one: it measures whether CR 601.2c
-- leaves the bestow candidate on offer, not which host is chosen.
bestowSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
bestowSpec s registry = Spec.describe s "Bestow" $ do
  -- CR 702.103d through CR 601.3's search exception: the bestow candidate is
  -- judged as an Aura where the card lies, in the LIBRARY. Synthetic Glacial
  -- Blessing grants the Rollicker the permission; the pair differs only in
  -- Aether Storm, under one answerer naming the printed cost. Were the library's
  -- stamp invisible, the Storm would take both candidates and nothing would cast.
  Spec.it s "CR 702.103d a bestow card cast while searching is judged as an Aura" $ do
    mountain <- S.printingOf s registry "Mountain"
    mammoth <- S.printingOf s registry "War Mammoth"
    rollicker <- S.printingOf s registry "Nyxborn Rollicker"
    blessing <- S.printingOf s registry "Synthetic Glacial Blessing"
    storm <- S.printingOf s registry "Aether Storm"
    let (host, gs1) = S.addPermanent mammoth S.alice (S.landsInPlay mountain 4)
        (_, gs2) = S.addPermanent blessing S.alice gs1
        (_, board) = S.addLibraryCard rollicker S.alice gs2
        stormed = snd (S.addPermanent storm S.alice board)
        searchCasting :: Prompt.Prompt r -> r
        searchCasting p = case p of
          Prompt.CastWhileSearching _ _ options -> Maybe.listToMaybe options
          _ -> payingPrinted host p
        castThere gs = S.runPure searchCasting gs (Cast.castWhileSearching Nothing S.manaPerformer S.alice)
        typesOnStack gs = fmap (\x -> Projection.cardTypesOf x gs) (topOfStack gs)
    Spec.assertEqWith
      s
      "CR 702.103d: under Aether Storm the Rollicker is cast from the library as an Aura spell"
      (typesOnStack (castThere stormed))
      (Just (Set.singleton CardType.Enchantment))
    Spec.assertEqWith
      s
      "and without it the same answerer casts the creature spell"
      (typesOnStack (castThere board))
      (Just (Set.fromList [CardType.Creature, CardType.Enchantment]))

-- The spell CR 601.2a put on the stack -- the incarnation every assertion above
-- reads, since CR 400.7 makes it a different object from the card in the hand.
topOfStack :: GameState.GameState -> Maybe ObjectId.ObjectId
topOfStack gs = case TurnRegisters.stack (GameState.turn gs) of
  oid : _ -> Just oid
  [] -> Nothing

-- CR 601.2b's announcement answered by NAMING a cost rather than an index, and CR
-- 601.2c's target by FILTERING the offered set rather than building a recipient:
-- an answerer that hands back a Recipient.ToObject of the same permanent is a
-- different recipient, and CR 608.2b's re-read drops it silently.
castingFor :: [ManaSymbol.ManaSymbol] -> ObjectId.ObjectId -> Prompt.Prompt r -> r
castingFor wanted host p = case p of
  Prompt.ChooseCost _ _ _ candidates _ _ ->
    Maybe.fromMaybe (Cost.firstOffered candidates) (Foldable.find ((== Just (ManaCost.MkManaCost wanted)) . Cost.Type.mana . CandidateCost.cost) candidates)
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((== Just host) . Recipient.objectOf) . snd) sets
  _ -> S.identityAnswer p

-- The answerer naming Nyxborn Rollicker's printed {R} rather than its bestow cost.
payingPrinted :: ObjectId.ObjectId -> Prompt.Prompt r -> r
payingPrinted = castingFor [theRed]

-- The one coloured symbol both of Nyxborn Rollicker's costs are written in.
theRed :: ManaSymbol.ManaSymbol
theRed = ManaSymbol.OfType (ManaType.Colored Color.Red)

-- CR 613.1f's NAMED ability removal and CR 116.2c's pay-to-end, on Gliding
-- Licid: "This creature loses this ability and becomes an Aura enchantment with
-- enchant creature. Attach it to target creature. You may pay {U} to end this
-- effect."
licidSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
licidSpec s registry = Spec.describe s "Licid" $ do
  -- The SCOPE of the removal: two boards differing only in the NAME the removal
  -- carries. Gliding Licid's own resolution cannot show it, since
  -- (Modification.LoseAllAbilities Nothing) is identical there: CR 613.6 spares
  -- the Licid's other ability from a layer-6 strip, and the enchant the same
  -- sentence grants has a later timestamp than the removal (CR 613.9).
  --
  -- alice can pay on both boards, so a negative cannot pass for being broke.
  Spec.it s "CR 613.1f the removal reads the NAME: one that matches nothing removes nothing" $ do
    island <- S.printingOf s registry "Island"
    licid <- S.printingOf s registry "Gliding Licid"
    let base = S.landsInPlay island 3
        (lic, placed) = S.addPermanent licid S.alice base
        ready =
          placed
            { GameState.turn =
                (GameState.turn placed)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
        withRemoval name = S.withEffectAt lic (Timestamp.MkTimestamp 500) (Modification.LoseNamedAbility (AbilityName.MkAbilityName (Text.pack name))) ready
        matching = withRemoval "animate"
        mismatched = withRemoval "no ability has this name"
        activatableOn gs = Foldable.any (\ability -> Activatable.activatable S.alice lic ability gs) (Projection.abilitiesOf lic gs)
    -- The CONTROL first: with no removal at all the ability is there and usable,
    -- so neither board below can be reading a Licid that never had it.
    Spec.assertBool s (activatableOn ready) "CR 602.2: with no removal alice may activate it"
    -- THE discriminating pair.
    Spec.assertBool s (activatableOn mismatched) "and a removal naming no ability of this card leaves it activatable"
    Spec.assertBool s (not (activatableOn matching)) "while the removal naming it takes it away"
    Spec.assertEqWith s "which is one ability gone rather than every ability" (Foldable.length (Projection.abilitiesOf lic matching)) 0
    Spec.assertEqWith s "and none gone on the mismatched board" (Foldable.length (Projection.abilitiesOf lic mismatched)) 1

-- CR 301.5c: living weapon's create doubled by Doubling Season. The ordinary
-- living-weapon cases (CR 702.92a, 702.163a, 702.182a, 701.3b, 707.5) are
-- data/scenarios/aura's; this one stays because which of two identical Germs
-- the Equipment took is told apart only by object id, and no scenario check
-- (nor `View`) separates two tokens of one name by creation order.
equipmentTokenSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
equipmentTokenSpec s registry = Spec.describe s "EquipmentToken" $ do
  -- CR 614.16 doubles the create, so living weapon's "it" stands for two Germs
  -- -- Parun.Engine.Resolve.Common.bindObjects binds BOTH, as the rulings on
  -- Anointed Procession and Flamerush Rider require. The attach is the one
  -- reader that cannot take them all: under CR 301.5c the Equipment's
  -- controller chooses one, and the other dies (Batterskull's ruling).
  --
  -- Pinned to the LAST Germ offered rather than searched: the engine's own
  -- fallback is the first, so answering last is what discriminates.
  Spec.it s "CR 301.5c whole cards: under Doubling Season the Husk mints two Germs and its controller picks which one it equips" $ do
    husk <- S.printingOf s registry "Flayer Husk"
    doublingSeason <- S.printingOf s registry "Doubling Season"
    let (_, doubled) = S.addPermanent doublingSeason S.alice (Setup.emptyGame S.bothPlayers)
        (equipmentId, staged) = S.entersWithTrigger husk S.alice doubled
        placed = S.runPure equipLastOffered staged Engine.settleForPriority
        resolved = S.runPure equipLastOffered placed Stack.resolveTop
        settled = S.runPure equipLastOffered resolved Engine.settleForPriority
        minted = List.sort (S.tokensOf resolved)
    Spec.assertEqWith s "CR 614.16: the replacement really doubled living weapon's create" (Foldable.length minted) 2
    -- The gameplay-level assertion: the Germ the controller named is the one
    -- wearing the Husk, so it is a 1/1, and the other 0/0 is buried (CR 704.5f).
    Spec.assertEqWith s "CR 301.5c: the SECOND Germ was named, so only it survives as a 1/1" (fmap (\oid -> S.powerToughnessOf oid settled) minted) [Nothing, Just (1, 1)]
    Spec.assertEqWith s "CR 701.3a: the Husk is attached to that same Germ" (fmap Object.attachedTo (Game.lookupObject equipmentId settled)) (Just (fmap Recipient.ToCreature (Maybe.listToMaybe (drop 1 minted))))

-- CR 301.5c's choice of which of several minted Germs the Equipment equips,
-- pinned to the LAST candidate offered: the engine's own fallback is the first,
-- so a mutation cannot be repaired into the same answer.
equipLastOffered :: Prompt.Prompt r -> r
equipLastOffered p = case p of
  Prompt.ChooseAttachment _ _ _ offered -> NonEmpty.last offered
  _ -> S.identityAnswer p

-- CR 601.2c then CR 115.6: announces ONE target for every slot and aims it at
-- `oid`. Top level for aimedAtObject's reason -- the answerer must stay rank-1
-- polymorphic in the prompt's result type.
announcingOneAt :: ObjectId.ObjectId -> Prompt.Prompt r -> r
announcingOneAt oid p = case p of
  Prompt.AnnounceTargets _ _ _ offers -> fmap (const 1) offers
  Prompt.ChooseTargets _ _ _ sets -> S.preferring ((==) (Just oid) . Recipient.objectOf) sets
  _ -> S.identityAnswer p

-- CR 303.4i by Preston Garvey, Minuteman, whose "up to one target land" lets a
-- seat announce none, leaving EntryRiders.attachedTo undefined: "If the Aura is
-- a token, it isn't created."
--
-- TWO LANDS, so an attachment by CR 303.4f's entry choice and one by the
-- effect's own target land in different places.
--
-- READ BEFORE THE STATE-BASED ACTIONS: an Aura token created unattached would
-- be buried by CR 704.5m and cease to exist by CR 111.7 on the next check, so a
-- later read cannot tell "never created" from "created and buried". The trigger
-- is therefore resolved with Stack.resolveTop alone.
auraTokenSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
auraTokenSpec s registry =
  let combatStep = Phase.Combat CombatStep.BeginningOfCombat
      -- CR 603.2b's record this trigger matches, written by hand rather than by
      -- walking a whole turn.
      beginCombat gs =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan combatStep S.alice))
          ( gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = combatStep,
                      TurnRegisters.activePlayer = S.alice
                    }
              }
          )
      -- CR 603.3b / 601.2c: the trigger goes on the stack here, which is where the
      -- announcement is made -- so the answerer that differs between the two cases
      -- is this one's.
      settle :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      settle answer gs = snd (Engine.runGamePure answer gs Engine.settleForPriority)
      -- CR 608.2 alone: no state-based actions, for the reason above.
      resolveTop gs = S.runPure S.identityAnswer gs Stack.resolveTop
      settleSba gs = snd (Engine.runGamePure S.identityAnswer gs Engine.settleForPriority)
      auraTokens gs = filter (\oid -> Set.member Subtype.Aura (Projection.subtypesOf oid gs)) (S.tokensOf gs)
      board = do
        preston <- S.printingOf s registry "Preston Garvey, Minuteman"
        forest <- S.printingOf s registry "Forest"
        mountain <- S.printingOf s registry "Mountain"
        let (_, gs1) = S.addPermanent preston S.alice (Setup.emptyGame S.bothPlayers)
            (forestId, gs2) = S.addPermanent forest S.alice gs1
            (mountainId, gs3) = S.addPermanent mountain S.alice gs2
        pure (forestId, mountainId, beginCombat gs3)
   in Spec.describe s "AuraToken" $ do
        -- CR 303.4i's other half, and the one that makes the rider worth having:
        -- the effect names the host, so CR 303.4f's entry choice never runs.
        Spec.it s "CR 303.4i whole card: the Aura token enters attached to the land the effect named" $ do
          (forestId, mountainId, staged) <- board
          let resolved = resolveTop (settle (announcingOneAt mountainId) staged)
              settled = settleSba resolved
          case auraTokens resolved of
            [token] -> do
              Spec.assertEqWith s "CR 303.4i: attached to the land the effect targeted, and not to the other one" (fmap Object.attachedTo (Game.lookupObject token settled)) (Just (Just (Recipient.ToObject mountainId)))
              -- CR 613.1f: the token's own static ability reaches the land only
              -- through the attachment, so this is the attachment read off the
              -- board a player sees rather than off Object.attachedTo.
              Spec.assertBool s (Foldable.length (Projection.abilitiesOf mountainId settled) > Foldable.length (Projection.abilitiesOf forestId settled)) "the enchanted land has an activated ability the other land has not"
              Spec.assertBool s (Set.member token (GameState.battlefield settled)) "CR 704.5m: legally attached, so the token survives the state-based actions"
            other -> Spec.assertFailure s ("expected exactly one Aura token, got " <> show (Foldable.length other))

-- Animate Dead. Bob's Goblin Piker is the target, so "under your control" and
-- the owner's graveyard it is sacrificed into are two different players.
-- Between the Aura entering and its trigger resolving it enchants a graveyard
-- card, which CR 303.4c / 704.5m must not bury: settleSba runs in that window.
animateDeadSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
animateDeadSpec s registry = Spec.describe s "Animate Dead" $ do
  let setUp = do
        swamp <- S.printingOf s registry "Swamp"
        piker <- S.printingOf s registry "Goblin Piker"
        animate <- S.printingOf s registry "Animate Dead"
        let (pikerCard, base0) = S.addGraveyardCard piker S.bob (S.landsInPlay swamp 2)
            (gs, spellId) = S.handOne animate base0
            cast = snd (Engine.runGamePure (aimedAtObject pikerCard) gs (S.cast S.alice spellId))
        pure (pikerCard, cast)
      step game gs = snd (Engine.runGamePure S.identityAnswer gs game)
      pikerName = CardName.MkCardName (Text.pack "Goblin Piker")
      animateName = CardName.MkCardName (Text.pack "Animate Dead")
      named name zone pid gs = filter (\oid -> fmap Face.name (Game.faceOf oid gs) == Just name) (Game.zoneMembers zone pid gs)
  Spec.it s "CR 303.4c / 400.7: the returned creature is alice's, enchanted, at -1/-0; leaving sacrifices it" $ do
    (_, cast) <- setUp
    let entered = S.settleSba (step Stack.resolveTop cast)
        returned = S.settleSba (step Stack.resolveTop (step Engine.placePendingTriggers entered))
        creatures = named pikerName Zone.Battlefield S.bob returned
        -- FIRST, and read off every returned Piker rather than a matched one, so
        -- an Aura that fell off or a creature left in the graveyard reddens THIS.
        enchantedBy creature = fmap (\aura -> fmap Face.name (Game.faceOf aura returned)) (attachedTo creature returned)
    Spec.assertEqWith
      s
      "the Piker is back under alice's control, Animate Dead on it, at 1 power"
      (fmap (\creature -> (Projection.controllerOf creature returned, enchantedBy creature, Projection.powerOf creature returned)) creatures)
      [(Just S.alice, [Just animateName], Just 1)]
    let gone = S.settleSba (step (Foldable.traverse_ (\oid -> Event.changeZone Settle.none oid Zone.Graveyard) (Foldable.concatMap (\x -> attachedTo x returned) creatures)) returned)
        sacrificed = S.settleSba (step Stack.resolveTop (step Engine.placePendingTriggers gone))
    Spec.assertEqWith
      s
      "the leaves trigger sacrifices it into bob's graveyard"
      (named pikerName Zone.Battlefield S.bob sacrificed, Foldable.length (named pikerName Zone.Graveyard S.bob sacrificed))
      ([], 1)

-- Effect.AttachAll: every permanent an ObjectRef names moves to ONE destination
-- chosen as the effect resolves (CR 701.3a). Glamer Spinners' 2008-05-01
-- rulings say the receiver must be able to be enchanted by ALL the Auras.
--
-- THE BOARD, in ObjectId order, since the answerer takes the ascending offer by
-- index. Alice's Goblin Piker first: an unfilled Filter.Context.slotControllers
-- makes Filter.ControllerRelatesToBound vacuously TRUE and would offer it. Then
-- bob's Island, which no Aura here can enchant, and his Apostle of Purifying
-- Light, whose protection from black (CR 702.16c) admits Pacifism but not
-- Unholy Strength, so a per-Aura reading offers it. Then the target, bob's
-- Foriysian Brigade ("another"). Last the two legal receivers, two so that the
-- choice is really asked.
groupAttachSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
groupAttachSpec s registry =
  let -- Targets FILTERED out of the offer, never built; the destination by INDEX.
      spinnersAnswer :: ObjectId.ObjectId -> (NonEmpty.NonEmpty ObjectId.ObjectId -> ObjectId.ObjectId) -> Prompt.Prompt r -> r
      spinnersAnswer victim choose p = case p of
        Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((== Just victim) . Recipient.objectOf) . snd) sets
        Prompt.ChoosePermanent _ _ _ offered _ _ -> choose offered
        _ -> S.identityAnswer p
      settle :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      settle answer gs = S.runPure answer gs Engine.settleForPriority
      hostOf oid gs = Game.lookupObject oid gs >>= Object.attachedTo >>= Recipient.objectOf
      spinnersBoard withReceivers = do
        island <- S.printingOf s registry "Island"
        spinners <- S.printingOf s registry "Glamer Spinners"
        piker <- S.printingOf s registry "Goblin Piker"
        apostle <- S.printingOf s registry "Apostle of Purifying Light"
        brigade <- S.printingOf s registry "Foriysian Brigade"
        giant <- S.printingOf s registry "Hill Giant"
        berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
        unholy <- S.printingOf s registry "Unholy Strength"
        pacifism <- S.printingOf s registry "Pacifism"
        let (decoy, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
            g2 = S.landsFor island S.bob 1 g1
            (warded, g3) = S.addPermanent apostle S.bob g2
            (victim, g4) = S.addPermanent brigade S.bob g3
            (receivers, g5) =
              if withReceivers
                then
                  let (a, h1) = S.addPermanent giant S.bob g4
                      (b, h2) = S.addPermanent berserkers S.bob h1
                   in ([a, b], h2)
                else ([], g4)
            (strength, g6) = S.addPermanent unholy S.alice g5
            (pacified, g7) = S.addPermanent pacifism S.alice g6
            (_, entered) = S.entersWithTrigger spinners S.alice (S.attach pacified victim (S.attach strength victim g7))
        pure (decoy, warded, victim, receivers, strength, pacified, entered)
   in Spec.describe s "AttachAll" $ do
        Spec.it s "CR 701.3a Glamer Spinners moves every Aura to one receiver that can host them all" $ do
          (decoy, warded, victim, receivers, strength, pacified, entered) <- spinnersBoard True
          case receivers of
            [giant, berserkers] -> do
              let run choose =
                    let answer :: Prompt.Prompt r -> r
                        answer = spinnersAnswer victim choose
                     in S.runPure answer (settle answer entered) Stack.resolveTop
                  taking = run NonEmpty.head
                  takingLast = run NonEmpty.last
              -- THE gameplay-level assertion, ahead of every proxy: both Auras
              -- are on the FIRST receiver offered. A vacuous same-controller
              -- atom would offer alice's Piker first, a per-Aura host test the
              -- warded Apostle, a missing "another" the Brigade itself.
              Spec.assertEqWith s "both Auras went to bob's Hill Giant" (hostOf strength taking, hostOf pacified taking) (Just giant, Just giant)
              Spec.assertEqWith s "and in the other leg both to his Berserkers" (hostOf strength takingLast, hostOf pacified takingLast) (Just berserkers, Just berserkers)
              Spec.assertEqWith s "the Giant is 3/3 + 2/+1" (S.powerToughnessOf giant taking) (Just (5, 4))
              Spec.assertEqWith s "the Brigade is a plain 2/4 again" (S.powerToughnessOf victim taking) (Just (2, 4))
              Spec.assertEqWith s "alice's Piker and bob's Apostle carry nothing" (S.powerToughnessOf decoy taking, S.powerToughnessOf warded taking) (Just (2, 1), Just (2, 1))
            _ -> Spec.assertFailure s "the fixture wanted two receivers"
        -- The same board less the two receivers, the one difference: the warded
        -- Apostle could take Pacifism alone, and the ruling says neither moves.
        Spec.it s "CR 701.3a with no receiver able to host every Aura, none moves" $ do
          (_, warded, victim, _, strength, pacified, entered) <- spinnersBoard False
          let answer :: Prompt.Prompt r -> r
              answer = spinnersAnswer victim NonEmpty.head
              after = S.runPure answer (settle answer entered) Stack.resolveTop
          Spec.assertEqWith s "both Auras stay on the Brigade" (hostOf strength after, hostOf pacified after) (Just victim, Just victim)
          Spec.assertEqWith s "the Apostle took nothing" (S.powerToughnessOf warded after) (Just (2, 1))
          Spec.assertEqWith s "and the trigger did resolve" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 0

-- CR 702.65 / 701.12d: aura swap, by Arcanum Wings.
--
-- Russet Wolves is a second creature, so CR 303.4f's host question would be a
-- real prompt were the exchange to ask it; the answerer then names the Wolves.
-- alice's hand holds two Auras, so the hand choice is a real prompt too. A
-- test-local answerer, since no scenario move answers ChooseOptional or
-- ChooseCardInHand.
auraSwapSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
auraSwapSpec s registry =
  let answer :: ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
      answer wanted wrongHost p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        Prompt.ChooseCardInHand {} -> wanted
        Prompt.ChooseAttachment _ _ _ offered | Foldable.elem wrongHost (NonEmpty.toList offered) -> wrongHost
        _ -> S.identityAnswer p
      run :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> Maybe (GameState.GameState, [Response.Response])
      run answerer wingsId gs = case Projection.abilitiesOf wingsId gs of
        [ability] ->
          let ((_, after), responses) = Replay.record answerer gs (Activate.activateAbility S.alice wingsId ability >> Stack.resolveTop)
           in Just (after, responses)
        _ -> Nothing
      hostPrompts = Foldable.length . filter (\r -> case r of Response.ChoseAttachment _ -> True; _ -> False)
      hostOf oid gs = Game.lookupObject oid gs >>= Object.attachedTo >>= Recipient.objectOf
      namedOnBattlefield name gs = filter (\oid -> fmap S.nameOf (Game.cardOf oid gs) == Just (CardName.MkCardName (Text.pack name))) (Set.toList (GameState.battlefield gs))
      sorted = List.sort . fmap (CardName.MkCardName . Text.pack)
   in Spec.describe s "AuraSwap" $ do
        Spec.it s "CR 701.12e the chosen Aura enters attached to the Wings' host, and the Wings go to hand" $ do
          (pikerId, wolvesId, wingsId, pacifismId, _, gs) <- auraSwapBoard s registry S.alice
          case run (answer pacifismId wolvesId) wingsId gs of
            Just (after, responses) -> do
              Spec.assertEqWith s "Pacifism enchants the Piker, the creature the Wings enchanted" (fmap (\x -> hostOf x after) (namedOnBattlefield "Pacifism" after)) [Just pikerId]
              Spec.assertEqWith s "the Wings are in alice's hand beside Wild Growth" (List.sort (handNames S.alice after)) (sorted ["Arcanum Wings", "Wild Growth"])
              Spec.assertEqWith s "CR 303.4f asked nobody for a host" (hostPrompts responses) 0
              Spec.assertBool s (not (Projection.hasKeyword Keyword.Flying pikerId after)) "and the Piker has lost flying"
            Nothing -> Spec.assertFailure s "Arcanum Wings has not exactly one ability"
        Spec.it s "CR 702.65b an Aura that cannot enchant the host leaves both where they were" $ do
          (pikerId, wolvesId, wingsId, _, growthId, gs) <- auraSwapBoard s registry S.alice
          case run (answer growthId wolvesId) wingsId gs of
            Just (after, _) -> do
              Spec.assertEqWith s "Wild Growth and Pacifism are both still in alice's hand" (List.sort (handNames S.alice after)) (sorted ["Pacifism", "Wild Growth"])
              Spec.assertEqWith s "and the Wings still enchant the Piker" (hostOf wingsId after) (Just pikerId)
            Nothing -> Spec.assertFailure s "Arcanum Wings has not exactly one ability"
        Spec.it s "CR 701.12d a Wings bob owns is not exchanged with a card alice owns" $ do
          (pikerId, wolvesId, wingsId, pacifismId, _, gs) <- auraSwapBoard s registry S.bob
          case run (answer pacifismId wolvesId) wingsId gs of
            Just (after, _) -> do
              Spec.assertEqWith s "Pacifism and Wild Growth are both still in alice's hand" (List.sort (handNames S.alice after)) (sorted ["Pacifism", "Wild Growth"])
              Spec.assertEqWith s "and the Wings still enchant the Piker" (hostOf wingsId after) (Just pikerId)
            Nothing -> Spec.assertFailure s "Arcanum Wings has not exactly one ability"
        -- CR 400.7: the Wings leave in response, so "this permanent" names an
        -- object no longer in the game. CR 608.2d offers no "may" over an
        -- exchange that cannot happen, and nobody is asked for a hand card.
        Spec.it s "CR 400.7 an aura swap whose Wings have left asks nothing and exchanges nothing" $ do
          (_, wolvesId, wingsId, pacifismId, _, gs) <- auraSwapBoard s registry S.alice
          case Projection.abilitiesOf wingsId gs of
            [ability] -> do
              let activated = S.runPure (answer pacifismId wolvesId) gs (Activate.activateAbility S.alice wingsId ability)
                  gone = S.runPure S.identityAnswer activated (Event.changeZone Settle.none wingsId Zone.Graveyard)
                  ((_, after), responses) = Replay.record (answer pacifismId wolvesId) gone Stack.resolveTop
              Spec.assertEqWith s "nobody was asked anything as the ability resolved" responses []
              Spec.assertEqWith s "Pacifism and Wild Growth are both still in alice's hand" (List.sort (handNames S.alice after)) (sorted ["Pacifism", "Wild Growth"])
            _ -> Spec.assertFailure s "Arcanum Wings has not exactly one ability"
        -- CR 207.2a / 612.2: rule 702.65a's "an Aura card" is the rule's word,
        -- not the Wings', so Synthetic Enchanted Evolution's Aura -> Background
        -- reaches only the Wings' own type line (CR 704.5p detaches them) and the
        -- swap still offers the two Auras and neither Background
        -- (CR 702.1).
        Spec.it s "CR 612.2 an Aura swap on Wings changed to Background still offers the Auras" $ do
          (wingsId, evolved, textChanged) <- textChangedSwap s registry ("Raised by Giants", "Master Chef") (Subtype.Aura, Subtype.Background)
          Spec.assertEqWith s "CR 704.5p the changed Wings stay on the battlefield, attached to nothing" (Set.member wingsId (GameState.battlefield evolved), hostOf wingsId evolved) (True, Nothing)
          case textChanged of
            Just (_, (pacifismId, growthId), _, offers, _) ->
              Spec.assertEqWith s "the swap offered the two Auras" (fmap List.sort offers) [List.sort [pacifismId, growthId]]
            Nothing -> Spec.assertFailure s "the changed Wings have not exactly one ability"
        -- THE PAIR: the same board and the same Evolution, naming a swap the
        -- Wings' text holds no word of, so rule 702.65a's Aura stands.
        Spec.it s "CR 612.1 an Aura swap the change does not touch offers the Auras" $ do
          (_, _, textChanged) <- textChangedSwap s registry ("Raised by Giants", "Master Chef") (Subtype.Curse, Subtype.Background)
          case textChanged of
            Just (pikerId, (pacifismId, growthId), _, offers, after) -> do
              Spec.assertEqWith s "the swap offered the two Auras" (fmap List.sort offers) [[pacifismId, growthId]]
              Spec.assertEqWith s "Pacifism enchants the Piker" (fmap (\x -> hostOf x after) (namedOnBattlefield "Pacifism" after)) [Just pikerId]
            Nothing -> Spec.assertFailure s "the Wings have not exactly one ability"

-- auraSwapSpec's text-change board. Synthetic Enchanted Evolution is Artificial
-- Evolution's shape over CR 205.3h's enchantment types: no printing changes one
-- (Scryfall, 2026-10-06), and CR 612.2's word classes are examples. Her hand
-- holds two cards of each kind, so the hand choice is a real prompt either way.
-- Returns the Wings, the board the Evolution left, and, when the Wings still
-- have their one ability there, the Piker, the two Auras, the two named cards,
-- every ChooseCardInHand offer in order, and the board after the swap.
textChangedSwap :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> (String, String) -> (Subtype.Subtype, Subtype.Subtype) -> m (ObjectId.ObjectId, GameState.GameState, Maybe (ObjectId.ObjectId, (ObjectId.ObjectId, ObjectId.ObjectId), (ObjectId.ObjectId, ObjectId.ObjectId), [[ObjectId.ObjectId]], GameState.GameState))
textChangedSwap s registry (firstName, secondName) (from, to) = do
  wings <- S.printingOf s registry "Arcanum Wings"
  island <- S.printingOf s registry "Island"
  piker <- S.printingOf s registry "Goblin Piker"
  wolves <- S.printingOf s registry "Russet Wolves"
  pacifism <- S.printingOf s registry "Pacifism"
  growth <- S.printingOf s registry "Wild Growth"
  first <- S.printingOf s registry firstName
  second <- S.printingOf s registry secondName
  evolution <- S.printingOf s registry "Synthetic Enchanted Evolution"
  let mana = S.landsFor island S.alice 4 S.threePlayerGame
      (pikerId, g1) = S.addPermanent piker S.alice mana
      (_, g2) = S.addPermanent wolves S.alice g1
      (wingsId, g3) = S.addPermanent wings S.alice g2
      (pacifismId, g4) = S.addHandCard pacifism S.alice (S.attach wingsId pikerId g3)
      (growthId, g5) = S.addHandCard growth S.alice g4
      (firstId, g6) = S.addHandCard first S.alice g5
      (secondId, g7) = S.addHandCard second S.alice g6
      (evolutionId, g8) = S.addHandCard evolution S.alice g7
      evolving :: Prompt.Prompt r -> r
      evolving p = case p of
        Prompt.ChooseTargets _ _ _ offers -> S.preferring ((== Just wingsId) . Recipient.objectOf) offers
        Prompt.ChooseWordSwap {} -> (TextWord.SubtypeWord from, TextWord.SubtypeWord to)
        _ -> S.identityAnswer p
      evolved =
        S.runPure
          evolving
          g8
            { GameState.turn =
                (GameState.turn g8)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
          (S.cast S.alice evolutionId >> Stack.resolveTop >> Engine.settleForPriority)
      -- Records each hand offer and takes its least id, the first named card
      -- whenever the offer assertions hold; bob is the CR 303.4f answer, never
      -- the first offered.
      recording :: Prompt.Prompt r -> State.State [[ObjectId.ObjectId]] r
      recording p = case p of
        Prompt.ChooseOptional {} -> pure OptionalDecision.Exercises
        Prompt.ChooseCardInHand _ _ _ offered -> do
          State.modify' (<> [NonEmpty.toList offered])
          pure (Foldable.minimum offered)
        Prompt.ChoosePlayer _ _ _ offered -> pure (if Foldable.elem S.bob (NonEmpty.toList offered) then S.bob else NonEmpty.head offered)
        _ -> pure (S.identityAnswer p)
  pure . (,,) wingsId evolved $ case Projection.abilitiesOf wingsId evolved of
    [ability] ->
      let ((_, after), offers) = State.runState (Engine.runGame recording evolved (Activate.activateAbility S.alice wingsId ability >> Stack.resolveTop >> Engine.settleForPriority)) []
       in Just (pikerId, (pacifismId, growthId), (firstId, secondId), offers, after)
    _ -> Nothing

-- auraSwapSpec's board: three Islands, the Piker wearing Arcanum Wings (owned by
-- `owner`, controlled by alice), the Wolves, and Pacifism and Wild Growth in
-- alice's hand. Returns the Piker, the Wolves, the Wings, Pacifism, Wild Growth
-- and the board.
auraSwapBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> PlayerId.PlayerId -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
auraSwapBoard s registry owner = do
  wings <- S.printingOf s registry "Arcanum Wings"
  island <- S.printingOf s registry "Island"
  piker <- S.printingOf s registry "Goblin Piker"
  wolves <- S.printingOf s registry "Russet Wolves"
  pacifism <- S.printingOf s registry "Pacifism"
  growth <- S.printingOf s registry "Wild Growth"
  let mana = S.landsFor island S.alice 3 S.threePlayerGame
      (pikerId, g1) = S.addPermanent piker S.alice mana
      (wolvesId, g2) = S.addPermanent wolves S.alice g1
      (wingsId, g3) = S.addPermanent wings owner g2
      controlled = if owner == S.alice then g3 else S.giveControl wingsId S.alice g3
      (pacifismId, g4) = S.addHandCard pacifism S.alice (S.attach wingsId pikerId controlled)
      (growthId, g5) = S.addHandCard growth S.alice g4
  pure
    ( pikerId,
      wolvesId,
      wingsId,
      pacifismId,
      growthId,
      g5
        { GameState.turn =
            (GameState.turn g5)
              { TurnRegisters.priority = Just S.alice
              }
        }
    )
