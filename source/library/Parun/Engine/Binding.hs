{-# LANGUAGE Safe #-}

module Parun.Engine.Binding where

import Control.Monad ((<=<))
import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Read as Text.Read
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RollCause as RollCause
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.TapState as TapState

-- The RESERVED SLOTS. No card may declare one as a target slot or bind one,
-- which would overwrite the engine's stamp (Parun.CardSpec's "no reserved
-- binding slot"), and none is a target (CR 115.10a), so CR 608.2b has nothing
-- to re-validate: Resolve's legalSlot answers True for a slot that declares no
-- target.

-- CR 601.2b: a spell's single chosen X.
variableX :: SlotName.SlotName
variableX = SlotName.MkSlotName (Text.pack "X")

-- CR 700.2: a modal spell's chosen modes. Distinct from variableX.
chosenModes :: SlotName.SlotName
chosenModes = SlotName.MkSlotName (Text.pack "modes")

-- CR 700.2e: the player who chose a spell's modes. Stamped only for a face
-- whose Face.modeChooser is not @You@.
modeChooser :: SlotName.SlotName
modeChooser = SlotName.MkSlotName (Text.pack "modeChooser")

-- CR 700.2: how many more modes than printed the offer a spell is cast under
-- lets its caster choose (CastOffer.additionalModes). Stamped only where any.
additionalModes :: SlotName.SlotName
additionalModes = SlotName.MkSlotName (Text.pack "additionalModes")

-- CR 707.5: an object's copy snapshot.
copySource :: SlotName.SlotName
copySource = SlotName.MkSlotName (Text.pack "copySource")

-- CR 111.3 / 731.2a: an object's OWN copiable values where a stamp rather than
-- a card holds them -- a token's or a copy's as it was created, a merged
-- permanent's merge -- so a later copy effect stamped under `copySource` covers
-- them without erasing them.
ownCopySource :: SlotName.SlotName
ownCopySource = SlotName.MkSlotName (Text.pack "ownCopySource")

-- CR 731.2i / 707.8a / 707.10g: an object's own values with it turned over,
-- beside `ownCopySource` -- a MERGED permanent's merge with each double-faced
-- component turned, or a double-faced token copy's or spell copy's other
-- face -- its CR 731.2h flipped reading nested as PC.flipped as the current
-- one's is.
turnedCopySource :: SlotName.SlotName
turnedCopySource = SlotName.MkSlotName (Text.pack "turnedCopySource")

-- CR 731.2e / 731.2f: a face-up MERGED permanent's reading of its merge with
-- every component face up, where it holds a face-down one; `ownCopySource`
-- holds the one in force (`setMergeCopy`).
upMergeSource :: SlotName.SlotName
upMergeSource = SlotName.MkSlotName (Text.pack "upMergeSource")

-- CR 701.20a / 731.2a: a MERGED permanent's reading of its merge with each
-- side's copy effects left out, where it differs from `ownCopySource`'s -- what
-- a reveal of the face-down pile shows.
shownMergeSource :: SlotName.SlotName
shownMergeSource = SlotName.MkSlotName (Text.pack "shownMergeSource")

-- CR 613.2a: records that `ownCopySource` holds an as-enters shape's values,
-- and what it held before: a stamp, or none where the object's own card gave
-- them (`setEntryShape`).
beneathShape :: SlotName.SlotName
beneathShape = SlotName.MkSlotName (Text.pack "beneathShape")

-- CR 702.165d: a triggered ability's SOURCE's copiable values (CR 707.2),
-- stamped as the ability is put on the stack (Parun.Engine.Engine.placeBorne),
-- so what backup grants is fixed then rather than read off the source at
-- resolution.
placedSourceCopy :: SlotName.SlotName
placedSourceCopy = SlotName.MkSlotName (Text.pack "placedSourceCopy")

-- CR 113.7: a triggered ability's SOURCE object, bound as the ability is
-- placed.
--
-- Stamped on a SPELL too (CR 201.5), with CR 601.2a's incarnation. A COPY of a
-- spell re-stamps it with the copy's own id, where a copy of an ABILITY keeps
-- the original's (CR 707.10b;
-- data/scenarios/resolve/cr-707-10-a-copy-of-the-escape-*).
--
-- Parun.CardSpec's lint of declared slots against read ones SUBTRACTS the
-- reserved names a carrier binds from the READ side before comparing. Loosening
-- it to a subset check would silently retire its "declared but never read"
-- half.
triggerSource :: SlotName.SlotName
triggerSource = SlotName.MkSlotName (Text.pack "self")

-- CR 109.5: a spell's or an ability's CONTROLLER ("you"): the caster
-- (CR 601.2i), the activator, or the controller as the ability triggered.
--
-- Needed for damage, whose recipient is an ObjectRef (data/scenarios/cast's
-- "Char deals 4 to bob"); other opcodes say "you" with a PlayerRef.
you :: SlotName.SlotName
you = SlotName.MkSlotName (Text.pack "you")

-- CR 603.2: the PLAYER an event trigger's event names, "that player" in CR
-- 702.70a's poisonous. Not `you`: it is generally an opponent.
--
-- Parun.Engine.Event.Binding.eventBindingSlots enumerates the conditions that
-- stamp it, and reading it under any other is a failing test.
--
-- The attack conditions name two DIFFERENT players under it: CR 508.3a's is the
-- defending player CR 508.5 resolves, which moves with a reselected attack (CR
-- 508.7; Event.Binding.reseatDefendingPlayer), and CR 508.3b's the player
-- attacked.
--
-- Three binders are no trigger: CR 614.1a's DamageRewrite.RunEffects stamps the
-- player a replaced damage event would have dealt damage to,
-- DrawRewrite.RunEffects the player who would have drawn, and
-- TokenPlus.RunEffects the player who would have created the token.
triggerPlayer :: SlotName.SlotName
triggerPlayer = SlotName.MkSlotName (Text.pack "thatPlayer")

-- CR 802.2a: the defending player a spell or ability CHOSE, where it has no
-- attacking creature to resolve "defending player" by. Choosing the target is
-- that choice, so it is stamped as the targets are announced
-- (Parun.Engine.Target.stampDefendingPlayers) and CR 608.2b re-checks a target
-- against the player chosen rather than against every defending player. An
-- ability reading the role outside a target slot binds its controller's choice
-- here as it resolves (Parun.Engine.Resolve's chooseDefendingPlayer).
chosenDefendingPlayers :: SlotName.SlotName
chosenDefendingPlayers = SlotName.MkSlotName (Text.pack "chosenDefendingPlayers")

-- CR 118.12a: the players a resolution cost's answer SELECTED, "they" in "each
-- opponent sacrifices a permanent of their choice unless they pay {1}". Stamped
-- as the gate is answered (Parun.Engine.Resolve.payGateAdmits).
--
-- Which players depends on Parun.Types.PayBranch: IfNotPaid, the offered
-- players who did not pay; IfPaid, the ones who did; IfNonePaid, every offered
-- player, when none paid.
--
-- SEVERAL players, unlike `triggerPlayer`: a reader that takes one recipient
-- (Parun.Types.SlotArity.One) reads NOTHING out of it once two seats are in it;
-- PlayerRef.EachInSlot takes them all (Parun.TriggerSpec's "only the seats that
-- did not pay").
--
-- Parun.CardSpec's dataflow lint answers a read of it only for a mode one of
-- whose clauses states a gate. A loop over numbers with a gate binds it for its
-- own body alone (Parun.Types.ForEachNumber).
gatePlayers :: SlotName.SlotName
gatePlayers = SlotName.MkSlotName (Text.pack "thosePlayers")

-- CR 603.5: the players who TOOK a clause's printed "may", "they" in a sentence
-- whose "may" is not the resolving controller's. Stamped by
-- Parun.Engine.Resolve.exercises.
--
-- Not `gatePlayers`: one clause may carry both a printed "may" and a CR 118.12
-- gate, and a shared name would have the second answer overwrite the first.
--
-- SEVERAL players: PlayerRef.EachInSlot takes them all, where PlayerRef.InSlot
-- reads NOBODY out of a slot holding two seats. Parun.CardSpec's dataflow lint
-- admits a read of it only for a mode one of whose clauses prints a "may".
mayPlayers :: SlotName.SlotName
mayPlayers = SlotName.MkSlotName (Text.pack "thoseWhoMay")

-- CR 608.2d / 701.55d: the players who ANNOUNCED a branch of an either-or while
-- that branch is performed, "that player" in a limb aimed at its chooser.
--
-- Stamped by Parun.Engine.Resolve.chosenBranch, every seat that announced the
-- branch at once (CR 608.2e), and by villainousPass, one seat at a time (CR
-- 701.55d), so PlayerRef.EachInSlot reads it. Not `mayPlayers`: a limb may
-- carry a printed "may" of its own, whose answer would overwrite this.
-- Parun.CardSpec's dataflow lint admits a read of it only for a mode one of
-- whose clauses is half of an either-or.
facingPlayers :: SlotName.SlotName
facingPlayers = SlotName.MkSlotName (Text.pack "thoseFacing")

-- CR 400.7e / CR 603.6c: "it", the object the EVENT names, whichever condition
-- placed the ability: a departure's new incarnation, an entrant, a permanent
-- turned face up or given counters, and CR 400.7f's Aura card. It may be gone
-- by resolution (CR 608.2h), so an effect reading it must tolerate a dead id.
--
-- For a departure it is not `triggerSource`: that is CR 113.7a's SOURCE as it
-- last existed, for what the ability says ABOUT itself; this is the CARD where
-- the move put it, for what it DOES to itself. Collapsing them either way is a
-- silent wrong answer: every such effect a no-op on a dead id, or every
-- viewWithLastKnown quantity read off the graveyard card.
--
-- Two writers are not eventBindings. An ability whose own effect performs the
-- move binds the arrival here through Effect.MoveToZone's slot (CR 400.7; CR
-- 310.12b, Parun.Engine.Battle.siegeDefeat), and
-- Parun.Engine.Resolve.Effect.runPreventionRider binds the recipient of the
-- prevented damage for a CR 615.5 rider.
--
-- A condition that binds it only SOMETIMES is in
-- Event.eventBindingSlotsSometimes: CR 400.7e withholds it when the destination
-- is hidden (CR 400.2), and the ability then finds nothing. An object's trigger
-- keeps it only where it reads it (CR 609.7a, Event.Trigger.arrivalsIfRead).
--
-- ONE object usually (setBecame), SEVERAL as a group (setBecameGroup) for a
-- melded permanent leaving the battlefield (CR 713.8c), a refused manifest
-- dread (CR 701.62a, 701.40f) or a OneOrMore batch (CR 603.2c).
-- Parun.Engine.Event.Binding.setArrivals makes the choice.
became :: SlotName.SlotName
became = SlotName.MkSlotName (Text.pack "became")

-- The card a zone change put into a HAND, the arrival CR 400.7e withholds from
-- `became` because a hand is hidden (CR 400.2). Bound for the digital effects
-- that reach it anyway (Kithkin Brinefarer) and for a ZoneChangeR rider whose
-- replacement names the card itself
-- (Parun.Engine.Resolve.Effect.runDamageRewriteEffect).
handArrival :: SlotName.SlotName
handArrival = SlotName.MkSlotName (Text.pack "handArrival")

-- CR 603.2: the AMOUNT an event trigger's event names, "that much". Stamped as
-- the trigger is gathered; Parun.Engine.Event.Binding.eventBindingSlots tells
-- the card lint which conditions stamp it.
--
-- Read through Quantity.InSlot, off the stack object and then
-- Parun.Types.Scratch.ambientAmounts, where Resolve.Effect.runPreventionRider
-- and runDamageRewriteEffect write it for a rider with no object to be bound on
-- (CR 615.5).
eventAmount :: SlotName.SlotName
eventAmount = SlotName.MkSlotName (Text.pack "thatMuch")

-- CR 615.5 / 615.12: the damage a prevention's effect was applied to, prevented
-- or not, as its rider reads it: "prevent that damage and remove that many
-- +1/+1 counters" (Polukranos, Unchained). `eventAmount` beside it is what was
-- "prevented this way", 0 of damage that can't be. Written by
-- Parun.Engine.Resolve.Effect.runPreventionRider alone, through
-- Parun.Types.Scratch.ambientAmounts.
offeredDamage :: SlotName.SlotName
offeredDamage = SlotName.MkSlotName (Text.pack "thatDamage")

-- CR 706.2: the total of the results a numbered roll kept, "the result", bound
-- by its trigger beside the highest of them under `eventAmount`
-- (docs/decisions/what-the-result-of-a-roll-of-several-dice-is.md); and a
-- CostComponent.RollDie payment's one result.
rollTotal :: SlotName.SlotName
rollTotal = SlotName.MkSlotName (Text.pack "thatResult")

-- CR 615.5 / 615.13 / 120.1: a prevention's SOURCE, the object that would have
-- dealt the damage ("that source's controller", through
-- PlayerRef.HolderOfBound). A CR 615.13 trigger binds every source its Filter
-- admits at once; a CR 615.5 rider
-- (Parun.Engine.Resolve.Effect.runPreventionRider) one source per run.
--
-- Not `triggerSource` (CR 113.7a), the card that shielded.
--
-- ROUTINELY DEAD by the time a trigger's payload runs (CR 609.7a admits a spell
-- that has since resolved), so every read of it goes through last known
-- information.
preventedDamageSource :: SlotName.SlotName
preventedDamageSource = SlotName.MkSlotName (Text.pack "thatDamageSource")

-- CR 122.6 / 603.2: the kinds of counter a counter trigger's event moved and
-- how many of each (Binding.kinds), a batch's the sum of its members'
-- (Parun.Engine.Event.Binding.batchBindings).
thoseKinds :: SlotName.SlotName
thoseKinds = SlotName.MkSlotName (Text.pack "thoseKinds")

-- CR 614.1c: the permanents sacrificed as a permanent entered, by every
-- as-enters sacrifice it has, devour's included (CR 702.82a). A group of
-- DEPARTURES (CR 400.7), so its Scope.OverBound count reads CR 608.2h's last
-- known information
-- (data/scenarios/planechase/wood-elemental-under-jund-counts-a-devoured-forest-token-by-last-known-information.json).
-- The permanent's static abilities read it
-- (Parun.Engine.SourceContext.staticContext). A trigger's slot objects are its
-- own, and Parun.AbilitySlotLintSpec's triggered lint rejects one naming this
-- slot: a trigger counting what it devoured reads `devoured`.
--
-- Stamped on the PERMANENT and not on the spell that made it: the record
-- belongs to the incarnation that entered (CR 400.7), and one that has not
-- entered counts nothing (CR 208.2a).
sacrificedAsEntered :: SlotName.SlotName
sacrificedAsEntered = SlotName.MkSlotName (Text.pack "thatSacrificedAsEntered")

-- CR 702.82b: the permanents a permanent devoured, by every devour instance it
-- has, and no other as-enters sacrifice (`sacrificedAsEntered`). Stamped on the
-- permanent, kept in CR 608.2h's record (LastKnown.record), and carried onto
-- each ability the permanent triggers that reads it
-- (Parun.Engine.Event.Trigger.bearerRecord; data/scenarios/voracious-dragon-*).
-- Its static abilities read it off the permanent
-- (Parun.Engine.SourceContext.staticContext;
-- data/scenarios/hellkite-hatchling-*).
devoured :: SlotName.SlotName
devoured = SlotName.MkSlotName (Text.pack "thatDevoured")

-- CR 702.82b: ONE devour instance's count, "devoured this way" (Thromok the
-- Insatiable's restated N), which counting `devoured` would overstate under a
-- second instance. Bound only in the context its own multiplier is evaluated in
-- (Parun.Engine.Event.Core's ActOnPermanents arm), never on an object.
devouredThisWay :: SlotName.SlotName
devouredThisWay = SlotName.MkSlotName (Text.pack "thatManyDevouredThisWay")

-- CR 701.21a: the permanent a COST payment sacrificed, "the sacrificed
-- creature". Stamped on the ability object or spell the payment was for
-- (CR 601.2h, 602.2b; data/scenarios/cost's "a creature sacrificed to pay a
-- cast's additional cost"), and on the resolving object for a CR 118.12 cost
-- paid as one resolves (Parun.Engine.Resolve.Common.foldPaid).
--
-- An as-enters sacrifice binds it for the size it sets alone (Dracoplasm), in
-- the context that size is evaluated in and never on the permanent, so another
-- as-enters sacrifice's creatures are not counted.
--
-- The permanent is gone by the time the ability resolves, so every read of it
-- is CR 608.2h's last known information
-- (Parun.Engine.Resolve.Slots.effectViewOf). "Sacrifice this" needs no slot:
-- `triggerSource` names it.
sacrificedPermanent :: SlotName.SlotName
sacrificedPermanent = SlotName.MkSlotName (Text.pack "thatSacrificedPermanent")

-- CR 601.2h: what a cost sacrificed that isn't its text's "the sacrificed
-- creature", sacrificedPermanent: what "sacrifice this" took, the Food a forage
-- did (CR 701.61a), and what a part another effect's cost lent did
-- (Parun.Engine.Cost.payKeeping). Read only by Game.sacrificedToPay. Not a CR
-- 609.7a referent: `referents` drops it.
sacrificedBeside :: SlotName.SlotName
sacrificedBeside = SlotName.MkSlotName (Text.pack "thatPermanentSacrificedBeside")

-- CR 702.132a: the player other than a spell's caster who spent mana to cast
-- it, as a SpellCast trigger binds them. Unbound where nobody else spent any.
-- One player, assist choosing one, and beside `triggerPlayer`, the caster.
assistingPlayer :: SlotName.SlotName
assistingPlayer = SlotName.MkSlotName (Text.pack "thatAssistingPlayer")

setAssistingPlayer :: Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAssistingPlayer = maybe id (Map.insert assistingPlayer . toPlayer)

-- CR 119.4: how much life a payment paid, as payLife settled it, and for an
-- AbilityActivated trigger the life paid for its ability. Unbound where that is
-- none
-- (docs/decisions/whether-paying-0-life-is-life-paid-to-activate-an-ability.md).
lifePaid :: SlotName.SlotName
lifePaid = SlotName.MkSlotName (Text.pack "thatMuchLifePaid")

setLifePaid :: Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setLifePaid paid
  | paid == 0 = id
  | otherwise = Map.insert lifePaid (toAmount paid)

setSacrificed :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setSacrificed oids
  | Set.null oids = id
  | otherwise = Map.union (paidObjects sacrificedPermanent (Set.map Recipient.ToObject oids))

-- CR 702.119a / 702.119c: the permanent sacrificed for the spell's emerge cost
-- (Cost.emergeVictim). Apart from sacrificedPermanent, which names every
-- permanent the spell's own costs sacrificed. Kept by the permanent the spell
-- becomes (paidCostRecord), and by a copy of the spell (CR 707.10).
emergeSacrifice :: SlotName.SlotName
emergeSacrifice = SlotName.MkSlotName (Text.pack "thatEmergeSacrifice")

-- CR 601.2h: the permanents a COST payment returned to hand (CR 702.49c). Each
-- is a new object in a hand by the time the ability resolves (CR 400.7), so
-- every read is CR 608.2h's last known information.
returnedPermanent :: SlotName.SlotName
returnedPermanent = SlotName.MkSlotName (Text.pack "thatReturnedPermanent")

-- CR 601.2h: the permanents a COST payment exiled, "the exiled creature", as
-- the ids they had BEFORE the move, so every read is CR 608.2h's last known
-- information of the permanent. The card in exile is exiledCard's.
exiledPermanent :: SlotName.SlotName
exiledPermanent = SlotName.MkSlotName (Text.pack "thatExiledPermanent")

-- CR 601.2h: the card a COST payment exiled, what CR 702.167a's "Return this
-- card to the battlefield" names after craft's "Exile this permanent". Folded
-- onto the ability object or the spell.
--
-- The EXILE incarnation, the other way round from sacrificedPermanent: that new
-- object (CR 400.7) is what the printed sentence goes on to move, so a plain
-- read is CURRENT information (CR 608.2h). "The exiled card's power" is the
-- card as it last was in the graveyard, read through BoundReading.BeforeMove
-- instead (Corpse Explosion's 2022-04-29 ruling;
-- corpse-explosion-reads-lhurgoyf-s-power-as-it-last-was-in-the-graveyard).
--
-- A cost exiling several binds them all. Left UNBOUND where nothing arrived in
-- exile: a replacement effect may have sent the object elsewhere, and a slot
-- naming the object that did not arrive would be read as CR 608.2h information
-- the rules never granted.
exiledCard :: SlotName.SlotName
exiledCard = SlotName.MkSlotName (Text.pack "thatExiledCard")

-- CR 702.167c: a CostComponent.ExileMaterials payment's EXILE incarnations, for
-- exiledCard's reason. Parun.Engine.Resolve.Arms.Zones's MoveToZone arm links
-- each card still in exile to the permanent the craft ability returns
-- (Links.exiledWith).
craftMaterials :: SlotName.SlotName
craftMaterials = SlotName.MkSlotName (Text.pack "thoseCraftMaterials")

-- CR 601.2h: a CostComponent.ExileCardsTotalling payment's EXILE incarnations,
-- for exiledCard's reason.
totalledExiles :: SlotName.SlotName
totalledExiles = SlotName.MkSlotName (Text.pack "thoseExiledCards")

-- CR 702.167c: the ExileLink.ability a craft material's link carries, so "the
-- exiled cards used to craft it" reads those cards alone and not what the
-- permanent's other abilities exile (CR 607.2a). Reserved, as the slot names
-- above are.
craftLink :: AbilityName.AbilityName
craftLink = AbilityName.MkAbilityName (Text.pack "thoseCraftMaterials")

-- CR 607.2b / 614.14: the ExileLink.ability an as-enters exile's link carries
-- (Parun.Engine.Event.Core's EntryRewrite.ExileFromGraveyard arm), so "target
-- creature card exiled with it" reads the cards that replacement exiled and not
-- what the permanent's other abilities exile (CR 607.1). Reserved, as craftLink
-- is.
entryExileLink :: AbilityName.AbilityName
entryExileLink = AbilityName.MkAbilityName (Text.pack "exiledAsThisEntered")

-- CR 607.1d: the ExileLink.ability of a token's or an emblem's view of what
-- its creator exiled (linkAsSeenBy), so its other abilities, reading
-- OwnAbilities, do not read those cards. Reserved, as craftLink is.
creatorLink :: AbilityName.AbilityName
creatorLink = AbilityName.MkAbilityName (Text.pack "exiledByThisCreator")

-- CR 602.5c / 607.5 / 113.2c: the name an ability an object acquires from
-- `oid` carries, drawn from that object's id and, for a named one, its own
-- name: an exiled card lending its abilities (Modification.GainCardAbilities),
-- or a permanent or resolution granting one printing a once-only rider
-- (Projection's GainAbility arm). Two identically worded abilities from two
-- sources are then two abilities to a restriction on their use, and none is the
-- holder's own ability of that name. Reserved, as craftLink is.
acquiredFrom :: ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> AbilityName.AbilityName
acquiredFrom oid =
  let card = AbilityName.MkAbilityName (acquiredPrefix <> Text.pack (show (ObjectId.unwrap oid)))
   in maybe card (qualified card)

-- CR 607.2a / 607.5: whether acquiredFrom gave this name, so what an ability
-- acquired that way exiled is linked to none of its holder's own abilities.
isAcquired :: AbilityName.AbilityName -> Bool
isAcquired = Text.isPrefixOf acquiredPrefix . AbilityName.unwrap

-- Whether acquiredFrom drew this name from `oid`, at any link of a lend of a
-- lent ability.
isAcquiredFrom :: ObjectId.ObjectId -> AbilityName.AbilityName -> Bool
isAcquiredFrom oid = Foldable.elem oid . acquiredSources

-- The last object to lend the ability.
acquiredSource :: AbilityName.AbilityName -> Maybe ObjectId.ObjectId
acquiredSource = Maybe.listToMaybe . acquiredSources

-- Every object acquiredFrom drew this name from, the last to lend the ability
-- first and the one that first granted it last.
acquiredSources :: AbilityName.AbilityName -> [ObjectId.ObjectId]
acquiredSources name = Maybe.fromMaybe [] $ do
  digits <- Text.stripPrefix acquiredPrefix (AbilityName.unwrap name)
  (n, rest) <- either (const Nothing) Just (Text.Read.decimal digits)
  oid <- ObjectId.MkObjectId <$> Natural.toWord64 n
  pure (oid : foldMap (acquiredSources . AbilityName.MkAbilityName) (Text.stripPrefix (Text.pack "/") rest))

-- CR 603.3b: the name an ability carries as written, acquiredFrom's naming
-- undone; Nothing for an unnamed one.
asWritten :: Maybe AbilityName.AbilityName -> Maybe AbilityName.AbilityName
asWritten name = case name of
  Just n | isAcquired n -> case Text.Extra.breakOn (Text.pack "/") (AbilityName.unwrap n) of
    (_, rest) | Text.null rest -> Nothing
    (_, rest) -> Just (AbilityName.MkAbilityName (Text.drop 1 rest))
  _ -> name

-- | CR 607.5: the ability a name stated inside the ability `reader` means. A
-- reader acquired from a lending card means that card's ability of the name,
-- as acquired beside it (acquiredFrom); any other reader the name as written
-- (data/scenarios/myr-welder-ignores-what-its-acquired-warden-exiled.json).
nameAsRead :: Maybe AbilityName.AbilityName -> AbilityName.AbilityName -> AbilityName.AbilityName
nameAsRead reader name = maybe name (\x -> qualified x name) (pairOf reader)

-- | CR 603.7 / 613.1f: the delayed abilities a name stated inside the ability
-- `reader` can mean, out of those its source declares. A reader acquired from a
-- lending card means that card's, filed under acquiredFrom's name, ahead of the
-- holder's own of the same name; any other reader the declarations as they
-- stand
-- (data/scenarios/koh-the-face-stealer-arms-the-delayed-trigger-of-the-chosen-card.json).
-- The precedence is a regression fence.
delayedAsRead :: Maybe AbilityName.AbilityName -> Map.Map AbilityName.AbilityName a -> Map.Map AbilityName.AbilityName a
delayedAsRead reader declared = case pairOf reader of
  Nothing -> declared
  Just card ->
    let prefix = AbilityName.unwrap (qualified card (AbilityName.MkAbilityName Text.empty))
        lent =
          Map.fromList
            ( do
                (key, ability) <- Map.toList declared
                Just name <- [Text.stripPrefix prefix (AbilityName.unwrap key)]
                pure (AbilityName.MkAbilityName name, ability)
            )
     in Map.union lent declared

-- | CR 607.2a / 607.5: whether `link`, as `src` sees it (linkAsSeenBy), files
-- its card against `src` in `pile`, as a reader named `reader` that came with
-- `acquisition` means it. THE one test of membership in a pile
-- (Parun.Engine.Game.linkedPile).
--
-- Only a link filed under the reader's own acquisition: a pair a copy effect
-- brought is linked to no ability the object had before (CR 607.5).
--
-- OfCreator reads creatorLink alone, the view linkAsSeenBy gives a token or an
-- emblem of what its creator exiled, under the acquisition it entered with,
-- never an acquired ability's; the source's other abilities are linked to none
-- of it (CR 607.1;
-- data/scenarios/hofri-ghostforge-s-crab-spirit-keeps-the-crab-card-apart-from-the-exiled-land.json).
--
-- OwnAbilities is every exiling ability paired with the reader: a reader
-- acquired from a lending card (isAcquired) is linked only to the abilities
-- acquired from that card, every other reader only to exiling abilities that
-- were not acquired that way (CR 607.1a).
isLinkedExile :: Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> ExileLink.ExileLink -> Bool
isLinkedExile reader acquisition pile src link =
  ExileLink.source link == src && ExileLink.acquisition link == acquisition && case pile of
    -- creatorLink is OfCreator's alone (linkAsSeenBy).
    ExiledPile.OwnAbilities -> pairOf (ExileLink.ability link) == pairOf reader && ExileLink.ability link /= Just creatorLink
    -- CR 607.2d: the card of that pile Event.chooseQuality last marked.
    ExiledPile.LastChosen -> ExileLink.chosen link && pairOf (ExileLink.ability link) == pairOf reader
    ExiledPile.OfAbility name -> ExileLink.ability link == Just (nameAsRead reader name)
    ExiledPile.AsItEntered -> ExileLink.ability link == Just entryExileLink
    ExiledPile.CraftMaterials -> ExileLink.ability link == Just craftLink
    ExiledPile.OfCreator -> ExileLink.ability link == Just creatorLink && Maybe.isNothing (pairOf reader)
    -- CR 607.2n links by name, not by object: Game.linkedPile reads that pile
    -- off Links.exiledBeforeGame, and no ExileLink is filed for it.
    ExiledPile.WithCardsNamed _ -> False

-- | CR 607.2a / 607.1d: `link` as the abilities of `src` read it, `creator`
-- being the object whose ability created `src`, an emblem (Object.creator): as
-- filed for its source, and filed against `src` under creatorLink, which only
-- its OfCreator pile reads, for a token it names (ExileLink.tokens) or a card
-- in the creator's OwnAbilities pile; Nothing for any other object. A copy of
-- the spell the card paid for reads it as the source does (CR 707.10).
-- Parun.Engine.Game.linkSeenBy reads `creator` off the board.
linkAsSeenBy :: ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> ExileLink.ExileLink -> Maybe ExileLink.ExileLink
linkAsSeenBy src creator link
  | Set.member src (linkHolders link) = Just link {ExileLink.source = src}
  | Set.member src (ExileLink.tokens link) || Foldable.any (\c -> isLinkedExile Nothing Acquisition.Own ExiledPile.OwnAbilities c link) creator =
      Just link {ExileLink.source = src, ExileLink.ability = Just creatorLink, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False}
  | otherwise = Nothing

-- | CR 607.2a / 707.10: the objects a link belongs to: its source, and the
-- copies of the spell the card was exiled to pay for
-- (docs/decisions/whether-a-copy-of-a-spell-has-the-cards-exiled-to-pay-for-it.md).
linkHolders :: ExileLink.ExileLink -> Set.Set ObjectId.ObjectId
linkHolders link = Set.insert (ExileLink.source link) (ExileLink.copies link)

-- The lending card a link's or a reader's ability name was acquired from, as
-- acquiredFrom names an unnamed ability of it; Nothing for the holder's
-- own. Dropping a named one's own name is a REGRESSION FENCE: no card in
-- data/cards/ pairs an acquired "exiled with" reader with a NAMED exiling
-- ability beside it, so keeping the whole name leaves the suite green.
pairOf :: Maybe AbilityName.AbilityName -> Maybe AbilityName.AbilityName
pairOf =
  let card t = acquiredPrefix <> Text.takeWhile Char.isDigit (Text.drop (Text.length acquiredPrefix) t)
   in fmap (AbilityName.MkAbilityName . card . AbilityName.unwrap) . Monad.mfilter isAcquired

-- The name acquiredFrom gives the ability named `name` acquired from the
-- card whose unnamed abilities it names `card`.
qualified :: AbilityName.AbilityName -> AbilityName.AbilityName -> AbilityName.AbilityName
qualified card name = AbilityName.MkAbilityName (AbilityName.unwrap card <> Text.pack "/" <> AbilityName.unwrap name)

acquiredPrefix :: Text.Text
acquiredPrefix = Text.pack "acquiredFrom"

-- | CR 607.1a / 707.9a: the name of an activated ability a copy effect's
-- exception let `holder` keep ("and has this ability"), drawn from the
-- holder's id and, for a named one, its own name. It counts as printed on the
-- holder, so it reads under the holder's own acquisition
-- (Parun.Engine.Game.acquisitionFor; CR 607.2b), and a second instance the
-- copy brought does not (CR 607.5). Reserved, as craftLink is.
keptAbility :: ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> AbilityName.AbilityName
keptAbility holder =
  let kept = AbilityName.MkAbilityName (keptPrefix <> Text.pack (show (ObjectId.unwrap holder)))
   in maybe kept (qualified kept)

-- | Whether keptAbility named this ability kept by `holder`.
isKeptOn :: ObjectId.ObjectId -> AbilityName.AbilityName -> Bool
isKeptOn holder name =
  let kept = AbilityName.unwrap (keptAbility holder Nothing)
      t = AbilityName.unwrap name
   in t == kept || Text.isPrefixOf (kept <> Text.pack "/") t

keptPrefix :: Text.Text
keptPrefix = Text.pack "keptByCopy"

-- CR 400.7j: the cards a DiscardThis or DiscardCards COST payment discarded, as
-- the objects they became in the graveyard. The new incarnation, so every read
-- is CURRENT information, and unbound where the card did not arrive in a public
-- zone, as exiledCard is.
--
-- Carried onto the permanent a spell becomes by paidCostRecord (CR 400.7d),
-- where its entry replacement reads it.
discardedCard :: SlotName.SlotName
discardedCard = SlotName.MkSlotName (Text.pack "thatDiscardedCard")

-- CR 400.7j: the card a PutExiledIntoGraveyard COST payment put into a
-- graveyard, as the object it became there; read as discardedCard is.
graveyardedCard :: SlotName.SlotName
graveyardedCard = SlotName.MkSlotName (Text.pack "thatGraveyardedCard")

-- CR 701.17c: the cards a MoveTopOfLibrary COST payment milled, as the objects
-- they became in the graveyard; read as discardedCard is.
milledCard :: SlotName.SlotName
milledCard = SlotName.MkSlotName (Text.pack "thatMilledCard")

-- CR 601.2f: the permanents a COST payment TAPPED, "the tapped creature". The
-- payment moves nothing, so a read is CURRENT information until the permanent
-- leaves, and its last known after (CR 608.2h). {T} needs no slot: CR 107.5
-- taps the SOURCE, `triggerSource`.
--
-- CostComponent.TapForTotalPower is deliberately NOT bound here but under
-- `tappedForTotalPower`: merging the two would make Binding.onlyOne answer
-- Nothing on a cost carrying both components, which
-- data/cards/synthetic-crewed-battery.json prints.
tappedPermanent :: SlotName.SlotName
tappedPermanent = SlotName.MkSlotName (Text.pack "thatTappedPermanent")

-- CR 113.7 / 602.2 / 201.5a: in the cost, an effect or a clause's condition of
-- an ability a static ability or a copy effect's exception (CR 707.9a,
-- Parun.Engine.Replacement.boundToGranter) grants, the object granting it,
-- where IsSource is the receiver (Fishing Pole). Parun.Engine.Projection's
-- GainAbility arm bakes it into the granter's id, so two Poles grant two
-- abilities, each naming its own. An ability reading it by slot has it bound by
-- setGranter as it is activated or put on the stack.
grantingPermanent :: SlotName.SlotName
grantingPermanent = SlotName.MkSlotName (Text.pack "thatGrantingPermanent")

-- CR 701.26b: the permanent that became untapped, stamped for a
-- TriggerCondition.BecomesTapState watching that direction, or untapped to pay
-- a CostComponent.TapPermanents. Read as tappedPermanent is.
untappedPermanent :: SlotName.SlotName
untappedPermanent = SlotName.MkSlotName (Text.pack "thatUntappedPermanent")

tapStatePermanent :: TapState.TapState -> SlotName.SlotName
tapStatePermanent status = case status of
  TapState.Tapped -> tappedPermanent
  TapState.Untapped -> untappedPermanent

-- CR 707.9g: the object a CR 707.5 entry copied, bound for the triggered
-- ability linked to that replacement. Stamped by
-- Parun.Engine.Event.Copy.becomeCopyAs as it arms the ability, and framed there
-- for a clause's CR 707.9 condition too and, by Parun.Engine.Event.Core, for
-- its counters' amounts.
copiedObject :: SlotName.SlotName
copiedObject = SlotName.MkSlotName (Text.pack "thatCopiedObject")

-- CR 601.2f: the permanents a CostComponent.TapForTotalPower payment tapped,
-- apart from tappedPermanent's for the reason given there.
--
-- CR 702.122b and CR 702.171c read it: Parun.Engine.Activate records a
-- GameEvent.TappedForKeyword for each as the payment completes. CR 702.122c's
-- look-back reads that event rather than this slot
-- (Parun.Engine.Count.actedOnThisTurn), the relation outliving the payment.
--
-- SET-VALUED: a reader taking Binding.onlyOne of it would go quiet on every
-- crew paid by more than one creature.
tappedForTotalPower :: SlotName.SlotName
tappedForTotalPower = SlotName.MkSlotName (Text.pack "thatTappedForTotalPower")

-- CR 702.51c: the creatures that convoked a spell, off the substitutes its
-- payment made (Parun.Engine.Cast). Each reads as it exists or last existed
-- (CR 608.2h), and a copy of the spell names the original's (CR 707.10), where
-- Filter.ConvokedSourceThisTurn asks only the permanents still there.
--
-- Bound only on a spell whose text reads it: unread, the convokers would be
-- sources the spell refers to (CR 609.7a).
convokers :: SlotName.SlotName
convokers = SlotName.MkSlotName (Text.pack "thoseThatConvokedIt")

-- CR 601.2h: the cards a CostComponent.RevealCardsFromHand payment revealed.
-- The reveal moves nothing (CR 701.20b), so a read is CURRENT information until
-- the card leaves the hand, and its last known after (CR 608.2h).
--
-- Carried onto the permanent the spell becomes by paidCostRecord (CR 400.7d),
-- where only Quantity.WasBound reads it.
revealedCard :: SlotName.SlotName
revealedCard = SlotName.MkSlotName (Text.pack "thatRevealedCard")

-- CR 607.2h: "that card", which a TriggerCondition.RevealedThisWay trigger's
-- linked static revealed (God-Eternal Kefnet). Not revealedCard, which the
-- permanent's cast-time record carries onto every ability it triggers
-- (CR 400.7d): a permanent cast for a reveal that becomes a Kefnet copy keeps
-- both. It CAN leave the hand before the trigger resolves, and
-- Parun.Engine.Resolve.Common.castableCopy then reads its last known
-- information (CR 608.2h).
revealedThisWay :: SlotName.SlotName
revealedThisWay = SlotName.MkSlotName (Text.pack "thatCardRevealedThisWay")

-- CR 601.2b: the card its activator chose as X would be announced, where that
-- choice defines X (DefinedX.choice), read by the defined X and by the effect
-- alike.
definingCard :: SlotName.SlotName
definingCard = SlotName.MkSlotName (Text.pack "thatDefiningCard")

-- CR 601.2d / 602.2b: the permanent its activator chose to unattach for the
-- cost, where a target slot divides a number read off it
-- (Parun.Engine.Cost.unattachChoices). Bound by Parun.Engine.Activate.
unattachedPermanent :: SlotName.SlotName
unattachedPermanent = SlotName.MkSlotName (Text.pack "thatUnattachedPermanent")

-- CR 701.4a: the objects a CostComponent.Behold payment beheld, one per behold.
-- CR 701.4b asks whether the action was taken, through Quantity.WasBound, so
-- that reader must not go back to the board for the quality the object had.
beheldObject :: SlotName.SlotName
beheldObject = SlotName.MkSlotName (Text.pack "thatBeheldObject")

-- CR 701.59a: the cards a CostComponent.CollectEvidence payment exiled, what CR
-- 701.59c's linked "if evidence was collected" asks after, through
-- Quantity.WasBound. Carried onto the permanent the spell becomes by
-- paidCostRecord. Not a CR 609.7a referent:
-- `referents` drops it.
collectedEvidence :: SlotName.SlotName
collectedEvidence = SlotName.MkSlotName (Text.pack "thatCollectedEvidence")

-- CR 701.67a: a CostComponent.Waterbend payment's amount, what "if this spell's
-- additional cost was paid" asks after through Quantity.WasBound, carried onto
-- the permanent by paidCostRecord. An AMOUNT, since the payment may tap
-- nothing.
waterbendCost :: SlotName.SlotName
waterbendCost = SlotName.MkSlotName (Text.pack "thatWaterbendCost")

-- CR 701.68a: the N a CostComponent.Blight payment blighted, what "if this
-- spell's additional cost was paid" asks after through Quantity.WasBound. An
-- AMOUNT and not the blighted creature: a creature the counter killed is still
-- a cost paid.
blightCost :: SlotName.SlotName
blightCost = SlotName.MkSlotName (Text.pack "thatBlightCost")

-- CR 118.9 / 601.2b: the index, as an amount, of the PRINTED alternative cost a
-- spell was cast for (CandidateCost.printedAlternative), what "if the {1}{B}
-- cost was paid" asks after through Quantity.WasBound. Unbound for any other
-- cost, a granted alternative or "without paying its mana cost" included.
printedAlternativeCost :: SlotName.SlotName
printedAlternativeCost = SlotName.MkSlotName (Text.pack "thatAlternativeCost")

-- CR 118.8b / 601.2b: how many times, as an amount, the face's printed optional
-- cost at this index into CastingCosts.optionalCosts was paid. Bound, zero
-- included, for every cast of a face printing one.
optionalCostPaid :: Natural.Natural -> SlotName.SlotName
optionalCostPaid index = SlotName.MkSlotName (Text.pack ("thatOptionalCost" <> show (index + 1)))

-- CR 118.8 / 601.2b / 607.2i: the index, as an amount, of the option chosen for
-- the face's printed cost choice at this index into
-- CastingCosts.additionalCostChoices. "If the modified creature was sacrificed"
-- (Lethal Throwdown) reads the choice and not the creature. Bound for every
-- cast of a face printing one, and through CR 602.2b for every activation of an
-- ability with choices inside its cost (ActivatedAbility.costChoices).
additionalCostChosen :: Natural.Natural -> SlotName.SlotName
additionalCostChosen index = SlotName.MkSlotName (Text.pack ("thatAdditionalCostChoice" <> show (index + 1)))

-- CR 118.1 / 601.2h: HOW MANY counters, as an amount, a
-- CostComponent.RemoveCounters payment took off, which the payer settles while
-- paying (CounterSpread.FromAmongAtLeast), so nothing but the payment records
-- it.
removedCounters :: SlotName.SlotName
removedCounters = SlotName.MkSlotName (Text.pack "thatManyCountersRemoved")

-- CR 606.4 / 606.5: how many loyalty counters a loyalty ability's payment
-- removed -- the combined cost actually paid, not the printed one. Folded onto
-- the ability by Parun.Engine.Activate.
loyaltyRemoved :: SlotName.SlotName
loyaltyRemoved = SlotName.MkSlotName (Text.pack "thatManyLoyaltyRemoved")

-- CR 400.7d: the part of a spell's binding environment the permanent it becomes
-- keeps. Parun.Engine.Event.Core.changeZoneWithCause writes it onto the
-- permanent, and Parun.Engine.Event.Trigger stamps triggeredRecord below onto
-- every ability that permanent triggers.
--
-- beheldObject is left out: Scryfall `o:beheld -t:instant -t:sorcery`,
-- 2026-09-25, returns no permanent that reads it. A permanent printing "if a
-- [quality] was beheld" would want it here.
paidCostRecord :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
paidCostRecord bindings = Map.restrictKeys bindings paidCostRecordSlots

paidCostRecordSlots :: Set.Set SlotName.SlotName
paidCostRecordSlots = Set.fromList [collectedEvidence, waterbendCost, revealedCard, returnedPermanent, discardedCard, emergeSacrifice, sacrificedPermanent]

-- CR 608.2h: what of a permanent's bindings its last known information keeps
-- (LastKnown.record) for an ability it triggers: its cost record, and what it
-- devoured (CR 702.82b).
permanentRecord :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
permanentRecord bindings = Map.restrictKeys bindings (Set.insert devoured paidCostRecordSlots)

-- CR 400.7d / 609.7a: what of permanentRecord an ability the permanent TRIGGERS
-- carries, given the slots the ability reads. emergeSacrifice, devoured and
-- sacrificedPermanent only where it reads them: bound unread, they would be sources the ability refers
-- to
-- (cr-609-7a-an-emerged-permanents-trigger-does-not-refer-to-the-creature-sacrificed).
-- Not returnedPermanent
-- (data/scenarios/prevention/cr-609-7a-a-web-slung-permanents-trigger-does-not-refer-to-the-returned-creature.json)
-- or discardedCard: only the entry replacement reads them, and an ability on
-- the stack holding one would refer to an object no triggered text names.
triggeredRecord :: Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
triggeredRecord reads_ bindings =
  Map.withoutKeys
    (permanentRecord bindings)
    (Set.union (Set.fromList [returnedPermanent, discardedCard]) (Set.difference (Set.fromList [emergeSacrifice, devoured, sacrificedPermanent]) reads_))

-- CR 702.122b / 702.171c / 702.184a: the VEHICLE a creature just crewed, the
-- MOUNT it just saddled ("that Vehicle") or the permanent it just stationed.
-- Not `triggerSource` (CR 113.7). It may be a dead id by resolution.
crewedOrSaddled :: SlotName.SlotName
crewedOrSaddled = SlotName.MkSlotName (Text.pack "thatCrewedOrSaddled")

-- CR 702.122e: the creatures that paid THAT crew activation's cost, off
-- GameEvent.BecameCrewed.
--
-- Not `tappedForTotalPower`, though the two hold the same ids: that one is gone
-- with the ability object (CR 608.2n), while this rides the trigger onto the
-- stack, so a Vehicle crewed twice in a turn has two triggers and each reads
-- its own set.
--
-- Bound as a GROUP (Binding.objects). Unordered; nothing may read it
-- positionally.
crewers :: SlotName.SlotName
crewers = SlotName.MkSlotName (Text.pack "thoseThatCrewedIt")

-- CR 106.12a: the permanent that was TAPPED FOR MANA, the "its" in "its
-- controller". Not `triggerSource` (CR 113.7), which is the permanent watching.
-- Not `tappedPermanent`, a COST slot: merging them would make Binding.onlyOne
-- answer Nothing for an ability whose cost taps other permanents.
--
-- Still on the battlefield when CR 605.4a applies a triggered mana ability; it
-- may be a dead id by the time any other trigger resolves.
manaSource :: SlotName.SlotName
manaSource = SlotName.MkSlotName (Text.pack "thatManaSource")

-- CR 106.12a: the mana that tap produced, beside `manaSource`. Bound as the
-- trigger is gathered, since the land may be tapped again before the ability
-- resolves.
producedMana :: SlotName.SlotName
producedMana = SlotName.MkSlotName (Text.pack "thatProducedMana")

-- CR 603.6c: the permanent a leaves-the-battlefield trigger WATCHED, "it" in
-- "whenever a permanent you control leaves the battlefield, if it had counters
-- on it".
--
-- ZoneChange.departed, NOT ZoneChange.object, which is `became`: this is the
-- permanent as it last existed on the battlefield (CR 603.10a, 608.2h), bound
-- even where CR 400.7e withholds the arrival.
--
-- Bound for a TriggerCondition.Leaves whose subject is not the source, an
-- Attached one included (CR 303.4b), and for CR 701.21a's PermanentSacrificed.
-- A batched TriggerCondition.LeavesZone binds its departed CARDS here as a
-- group (Parun.Engine.Event.Binding.leavesZoneSlots). Not under a self
-- TriggerCondition.Leaves, whose departed id already IS CR 113.7a's
-- `triggerSource`.
--
-- The object is gone by construction, so every read of it is CR 608.2h's last
-- known information (Parun.Engine.Resolve.Slots.effectViewOf).
departedPermanent :: SlotName.SlotName
departedPermanent = SlotName.MkSlotName (Text.pack "thatDepartedPermanent")

-- CR 400.7e: the new object an Attached Leaves' enchanted permanent became in
-- the public zone it moved to. That form's `became` is the Aura's own CR 400.7f
-- incarnation, so the host's needs a second name; every other form's host
-- arrival IS `became`. A group for a melded host (CR 713.8c). Kept only for an
-- ability that reads it (CR 609.7a, Event.Trigger.arrivalsIfRead).
departedCard :: SlotName.SlotName
departedCard = SlotName.MkSlotName (Text.pack "thatDepartedCard")

-- CR 113.7 / 614.6: the source of the spell or ability causing a draw a
-- DrawRewrite.RunEffects replaced, "the cycled card". Its reads are CR 608.2h's
-- last known information through Parun.Engine.Resolve.Slots.effectViewOf, the
-- cycled card having left the hand as the cost was paid.
causingSource :: SlotName.SlotName
causingSource = SlotName.MkSlotName (Text.pack "thatCausingSource")

-- CR 706.1: the spell or ability whose instruction rolled the die a
-- PlayerRollsResult trigger watched. Unbound for a roll to visit, or one no
-- spell or ability on the stack called for. It has usually resolved, so its
-- reads are last known information (CR 608.2h). Kept only for an ability that
-- reads it (CR 609.7a, Event.Trigger.arrivalsIfRead).
rolledFor :: SlotName.SlotName
rolledFor = SlotName.MkSlotName (Text.pack "rolledFor")

-- CR 701.52a: that the die a PlayerRollsResult trigger watched was a roll to
-- visit Attractions, asked through Quantity.WasBound. An amount, its result.
rolledToVisit :: SlotName.SlotName
rolledToVisit = SlotName.MkSlotName (Text.pack "rolledToVisit")

-- CR 614.6: the card a draw a DrawRewrite.RunEffects replaced would have taken,
-- still in the library. Unbound for an empty library.
undrawnCard :: SlotName.SlotName
undrawnCard = SlotName.MkSlotName (Text.pack "thatUndrawnCard")

-- CR 609.1: the CONTROLLER of the spell or ability whose effect caused a
-- CausedBy condition's event, "that opponent". Not `triggerPlayer`, which the
-- narrowed condition may bind to another player.
causingController :: SlotName.SlotName
causingController = SlotName.MkSlotName (Text.pack "thatCausingController")

-- CR 614.1a / 614.6: the permanent whose destruction a
-- DestructionRewrite.RunEffects, whose untap an UntapRewrite.RunEffects, or
-- whose being dealt damage a DamageRewrite.RunEffects replaced ("that land",
-- "it", "that creature"), and the spell whose countering a CounteringR replaced
-- ("that spell").
sparedPermanent :: SlotName.SlotName
sparedPermanent = SlotName.MkSlotName (Text.pack "thatSparedPermanent")

-- CR 701.66a: the land an earthbend animated, "that land", the subject of the
-- delayed ability the rule creates. Stamped onto the resolving object, so CR
-- 603.7c's captured environment carries it and the delayed ability's
-- TriggerCondition.Leaves can name it (LeavingPermanent.Bound).
--
-- Reserved because the delayed ability lives in the engine and cannot know what
-- a card called its slot.
earthbentLand :: SlotName.SlotName
earthbentLand = SlotName.MkSlotName (Text.pack "thatEarthbentLand")

-- CR 701.65a: the objects an airbend exiled, "those objects". Written by the
-- MoveToZone Parun.Engine.Airbend mints and read back by
-- Parun.Engine.Resolve.Arms.Counters's Airbend arm, since the permission is
-- stamped onto what CR 400.7 actually minted in exile, and nothing else can
-- name those ids.
airbentObjects :: SlotName.SlotName
airbentObjects = SlotName.MkSlotName (Text.pack "thoseAirbentObjects")

-- CR 701.57a: the cards a discover exiled, written by the walk
-- Parun.Engine.Discover.walk mints and read by its later steps.
discoveredCards :: SlotName.SlotName
discoveredCards = SlotName.MkSlotName (Text.pack "thoseDiscoverExiles")

-- CR 701.72a: the PERMANENTS an assimilate names. Placed in the arm's own
-- `legal` by Parun.Engine.Resolve.Arms.Counters's Assimilate arm and never
-- stored: the instructions Parun.Engine.Assimilate writes run inside that arm,
-- and nothing after it reads them.
assimilatedPermanents :: SlotName.SlotName
assimilatedPermanents = SlotName.MkSlotName (Text.pack "thoseAssimilatedPermanents")

-- The Unstable FAQ's reassemble: the Contraption whose control a reassemble
-- takes, placed in the arm's own `legal` by
-- Parun.Engine.Resolve.Arms.Counters's Reassemble arm and never stored, as
-- assimilatedPermanents is.
reassembledContraption :: SlotName.SlotName
reassembledContraption = SlotName.MkSlotName (Text.pack "thatReassembledContraption")

-- CR 701.72b: assimilatedPermanents' twin naming the CARDS in other zones.
assimilatedCards :: SlotName.SlotName
assimilatedCards = SlotName.MkSlotName (Text.pack "thoseAssimilatedCards")

-- CR 601.2i: a cast trigger's WATCHED SPELL, "that spell". Not `became`: being
-- cast is no zone change. Nor `triggerSource` (CR 113.7a), the permanent
-- watching.
--
-- It may be a dead id: the spell can leave the stack before the trigger
-- resolves (CR 608.2h), and CR 701.6a's funnel no-ops on an id that names
-- nothing.
--
-- Parun.Engine.Cost.armSpentOnSpell binds the spell CR 106.6's spend-triggering
-- mana was spent to cast here too.
--
-- A CR 305.1 land play binds its land here as well: the one "it" a CR 603.1b
-- "play a land or cast a spell" names under both branches, which
-- Event.eventBindingSlots' intersection needs.
castSpell :: SlotName.SlotName
castSpell = SlotName.MkSlotName (Text.pack "thatSpell")

-- CR 305.1 / 614.1d: the land a play is putting onto the battlefield, read by
-- the entry row a permission's rider installs for that one play
-- (Parun.Engine.Cast.installLandEntry).
playedLand :: SlotName.SlotName
playedLand = SlotName.MkSlotName (Text.pack "thatPlayedLand")

-- CR 115.1 / 601.2c: as one group, every OBJECT the spell under `castSpell`
-- targeted as it became cast or copied, and, as a DealDamage `damaged` slot
-- holds them, every PLAYER it targeted. Read off the stack object when the
-- trigger binds, so a target changed later (CR 115.7) is not seen
-- (docs/decisions/which-objects-a-cast-triggers-those-creatures-names.md). An
-- empty group where the spell targets no object. Kept only for an ability that
-- refers to them, and only those its condition describes where it describes any
-- (CR 609.7a, Event.Trigger.arrivalsIfRead).
castSpellTargets :: SlotName.SlotName
castSpellTargets = SlotName.MkSlotName (Text.pack "thatSpellsTargets")

-- CR 107.3e: the X of the spell under `castSpell`, cast or copied (CR 707.10),
-- 0 where it has none. Read off the stack object when the trigger binds, and
-- again as the trigger resolves (Stack.rereadCastX, CR 608.2h).
castSpellX :: SlotName.SlotName
castSpellX = SlotName.MkSlotName (Text.pack "thatSpellsX")

-- CR 602.2a / 603.3: an ABILITY'S OWN STACK OBJECT, the printed "this ability",
-- and what "all other activated and triggered abilities" leaves out (Ulalek).
-- Bound for an activated or object-borne triggered ability; CR 605.3b's mana
-- ability never reaches the stack.
--
-- Not `triggerSource` (CR 113.7), an object with its own records: CR 400.7d's
-- mana is the source's, the activation's the ability's.
--
-- NOT a CR 609.7a referent, and `referents`
-- drops it by name: the text reads the activation's own record, and counting it
-- would undo rule 609.7a's stop at "a spell on the stack".
thisAbility :: SlotName.SlotName
thisAbility = SlotName.MkSlotName (Text.pack "thisAbility")

-- CR 601.2c: a spell's or an activated ability's targets bound AGAIN, all slots
-- as one group, so a cost another permanent adds can ask "is this a target of
-- that spell" without knowing the spell's slot names (Filter.IsTarget). A GROUP
-- rather than a target binding, so nothing that counts or re-validates targets
-- sees them twice. Handed to a payability gate's aiming the same way
-- (withAnnouncedTargets). Not stamped for a triggered ability, which has no
-- CR 601.2h payment for a cost to read it in. A damage recipient's qualifier
-- and a damage shield's described recipient are framed with it too, from the
-- deal-time targets of the damage's source and cause respectively
-- (Parun.Engine.Filter.dealtTargetsContext).
announcedTargets :: SlotName.SlotName
announcedTargets = SlotName.MkSlotName (Text.pack "announcedTargets")

setAnnouncedTargets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAnnouncedTargets chosen =
  let objects = Set.fromList (Foldable.concatMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) (Map.elems chosen))
   in if Set.null objects then id else Map.insert announcedTargets (toObjects (Seq.fromList (Set.toAscList objects)))

-- A gate's aiming with announcedTargets added, the shape Cost.announcedSlots
-- reads off a stamped object.
withAnnouncedTargets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
withAnnouncedTargets aiming =
  let objects = Set.unions (Map.elems (objectsOfSlots aiming))
   in if Set.null objects then aiming else Map.insert announcedTargets (Set.map Recipient.ToObject objects) aiming

-- CR 601.2c: the SPELL OR ABILITY THAT DID THE TARGETING, rule 702.21a's "that
-- spell or ability"; its "that player" is `triggerPlayer`. Whichever became a
-- target: the bearer (ward), its controller or a permanent it watches.
--
-- Not `castSpell`: an activated ability records no cast event, and two slots
-- make a mismatched payload a dead name.
--
-- ONE object, never a group: a spell naming the bearer twice is one event and
-- one ability (Event.becameTarget; Unsettled Mariner's ruling). It may be a
-- dead id: the targeting spell can be countered before the trigger resolves,
-- and CR 701.6a's funnel then no-ops.
targetingObject :: SlotName.SlotName
targetingObject = SlotName.MkSlotName (Text.pack "thatTargetingObject")

-- CR 602.2b / 601.2i / 603.3b: the ABILITY whose activation or triggering fired
-- the trigger, "copy that ability". An ability countered while the trigger
-- waits is still copied, from what Parun.Engine.Game.cease filed in
-- Snapshots.stackArchive (CR 608.2h). Parun.Engine.Cost.armSpentOnAbility binds
-- it too: the ability CR 106.6's spend-triggering mana was spent to activate.
thatAbility :: SlotName.SlotName
thatAbility = SlotName.MkSlotName (Text.pack "thatAbility")

-- CR 509.3d: the CREATURE THAT BLOCKED the bearer, rule 702.25a's "the blocking
-- creature". Not `triggerSource` (CR 113.7a), the ATTACKING creature here.
--
-- One object, never a group: CR 509.3d triggers once for each creature that
-- blocks. It may be a dead id by resolution.
blockingCreature :: SlotName.SlotName
blockingCreature = SlotName.MkSlotName (Text.pack "thatBlocker")

-- CR 509.3b: `blockingCreature`'s mirror, the CREATURE THE BEARER BLOCKED. Two
-- slots rather than one "the other creature", so a payload naming the wrong one
-- reads a dead name.
blockedCreature :: SlotName.SlotName
blockedCreature = SlotName.MkSlotName (Text.pack "thatAttacker")

-- CR 509.3b / 509.3d: the creature a pairwise block trigger NAMED, whichever
-- side it is on (Infinite Authority's "the first creature", its host as the
-- trigger saw it).
--
-- Not `blockingCreature` or `blockedCreature`: a CR 603.1b AnyOf of both roles
-- reads the two together as "that creature", the other end, and the named end
-- under either would name the bearer too.
blockingOrBlocked :: SlotName.SlotName
blockingOrBlocked = SlotName.MkSlotName (Text.pack "thatBlockingOrBlockedCreature")

-- CR 506.5: the creature that was declared as an attacker, rule 702.83a's "that
-- creature", off GameEvent.AttackerDeclared. Not `triggerSource` (CR 113.7a):
-- the bearer is routinely a different permanent. Not `blockedCreature`, the
-- attacker a BLOCK named.
--
-- Also CR 508.4's creature put onto the battlefield attacking, under a Matching
-- Enters whose Filter requires it (Parun.Engine.Event.Binding.entersSlots), and
-- CR 508.1h's taxed creature, bound by Parun.Engine.AttackCost.costsOn while a
-- counted share is read.
--
-- One object, never a group. It may be a dead id by resolution.
attackingCreature :: SlotName.SlotName
attackingCreature = SlotName.MkSlotName (Text.pack "thatAttackingCreature")

-- CR 608.2e: the objects and players a CR 608.2f loop has bound for its OTHER
-- members so far, as its body reads them ("choose a different opponent"). A
-- creature Nihiloor chose for one opponent is no choice for the next though
-- none is tapped yet
-- (docs/decisions/one-creature-per-opponent-for-nihiloor.md). Gone when the
-- loop ends.
--
-- A GROUP (Binding.objects, its players in Binding.targets).
chosenForOthers :: SlotName.SlotName
chosenForOthers = SlotName.MkSlotName (Text.pack "thoseChosenForOthers")

-- CR 508.3c: the attackers a batch attack trigger counted: the declared
-- attackers which the condition's Filter admits, off
-- GameEvent.AttackersDeclared, or for CR 508.3b's "is attacked" the creatures
-- declared attacking that target, off GameEvent.BecameAttacked.
--
-- A GROUP (Binding.objects), so a creature that joins the attack later is not
-- among them. Unordered; nothing may read it positionally.
attackingCreatures :: SlotName.SlotName
attackingCreatures = SlotName.MkSlotName (Text.pack "thoseAttackingCreatures")

-- CR 508.3c: the players `attackingCreatures` were declared attacking, for a
-- once-per-declaration trigger. A planeswalker or battle attacked adds no
-- player. SEVERAL players or none, read as `damagedPlayers` is.
attackedPlayers :: SlotName.SlotName
attackedPlayers = SlotName.MkSlotName (Text.pack "thoseAttackedPlayers")

-- CR 509.3e: a count trigger's creatures on the other side of the block, "one
-- of those creatures": the creatures the bearer's creature blocks, or those
-- blocking it, that the count's Filter admits.
--
-- A GROUP (Binding.objects), fixed by the event rather than re-read at
-- resolution, and unordered. One slot for both roles, so CR 603.1b's AnyOf of
-- "blocks or becomes blocked by" keeps it (eventBindingSlots intersects).
blockCreatures :: SlotName.SlotName
blockCreatures = SlotName.MkSlotName (Text.pack "thoseBlockCreatures")

-- CR 508.3d / 508.3e: the player who DECLARED the attackers, and for
-- CR 509.3g's batch the unblocked creatures' controller.
--
-- Not `triggerPlayer`: under CR 508.3e both players are subjects at once, and
-- that slot carries the ATTACKED one, so a payload naming the wrong player
-- reads a dead slot instead of the other seat.
--
-- Not TurnRegisters.activePlayer: CR 508.1's declaration is what this reads,
-- stamped from the event.
attackingPlayer :: SlotName.SlotName
attackingPlayer = SlotName.MkSlotName (Text.pack "thatAttackingPlayer")

-- CR 603.2c / 510.2: the CONTROLLER of the permanents a batch combat-damage
-- trigger admitted, as the damage was dealt. One seat per trigger:
-- Parun.Engine.Event.Trigger splits the batch by it, so damagers two players
-- control are two occurrences. A bystander's DealsDamage binds its one
-- damager's.
--
-- Not `attackingPlayer`: a creature can deal combat damage to a player without
-- attacking (CR 510.1d, 614.9), and CR 805.10c's "attacking player" names one
-- of several seats.
damagersController :: SlotName.SlotName
damagersController = SlotName.MkSlotName (Text.pack "thatDamagersController")

-- CR 110.2a: the player who PUT a single entrant onto the battlefield
-- (Moved.putBy). Not `triggerPlayer`, which holds the player it entered under:
-- Yavimaya Dryad puts a Forest under another's control.
--
-- CR 122.6a: or the player who put a counter trigger's counters;
-- `triggerPlayer` there is the player who GOT counters. Its holder's Filter
-- reads the slot too, "a creature THEY control" (Parun.Engine.Event.Match), and
-- binding it for the payload waits on that conjunct
-- (Parun.Engine.Event.Binding.heldByPutter).
putter :: SlotName.SlotName
putter = SlotName.MkSlotName (Text.pack "thatPutter")

-- CR 120.1: the OBJECT THAT DEALT the damage. Combat's by name only:
-- IsDealtDamage's per-source reading stamps it for CR 120.2b's noncombat damage
-- too, and cards already write the wire spelling `thatDamager`.
--
-- Not `triggerSource` (CR 113.7a): a bystander's bearer is routinely a
-- different permanent from the damager.
--
-- One object per event, never a group: Parun.Engine.Damage records one
-- DamageEvent per source-and-recipient pair, so two creatures connecting are
-- two abilities each naming one object. It may be a dead id: a trampler can die
-- to its blocker in the same CR 510.2 event.
combatDamager :: SlotName.SlotName
combatDamager = SlotName.MkSlotName (Text.pack "thatDamager")

-- CR 603.2c: a batch damage trigger's damagers, one per GameEvent.DamageDealt a
-- TriggerCondition.PermanentsDealDamageToPlayer matched, which batchBindings
-- appends into one occurrence's group. A GROUP (Binding.objects), unordered.
combatDamagers :: SlotName.SlotName
combatDamagers = SlotName.MkSlotName (Text.pack "thoseDamagers")

-- CR 603.2c: the players a "to one or more players" damage trigger's occurrence
-- hit, one per GameEvent.DamageDealt, which batchBindings unites into the
-- occurrence's set. PlayerRef.EachInSlot reads them and Quantity.BoundCount
-- counts them. Not `triggerPlayer`, which holds one and splits a batch by it.
damagedPlayers :: SlotName.SlotName
damagedPlayers = SlotName.MkSlotName (Text.pack "thoseDamagedPlayers")

-- CR 120.3h / 122.1: the players who took a CounterMotion.TakenOff trigger's
-- counters off, themselves or through damage. SEVERAL where their damage was
-- dealt at once (CR 510.2), read as `damagedPlayers` is.
counterTakers :: SlotName.SlotName
counterTakers = SlotName.MkSlotName (Text.pack "thoseWhoTookCounters")

-- CR 603.2 / 701.38a: the opponents who voted for a choice a finished vote
-- trigger's controller voted for. SEVERAL players or none, read as
-- `damagedPlayers` is.
votedWithYou :: SlotName.SlotName
votedWithYou = SlotName.MkSlotName (Text.pack "thoseWhoVotedWithYou")

-- CR 603.2 / 701.38a: votedWithYou's counterpart, the opponents who voted for a
-- choice its controller didn't vote for.
votedOtherwise :: SlotName.SlotName
votedOtherwise = SlotName.MkSlotName (Text.pack "thoseWhoVotedOtherwise")

-- CR 702.134c: the creature that WAS MENTORED, and not the mentor. Not
-- `triggerSource` (CR 113.7a): the bearer may be an Equipment (Aegis of the
-- Legion).
--
-- One object, never a group: rule 702.134a's ability has one target. It may be
-- a dead id by resolution.
mentoredCreature :: SlotName.SlotName
mentoredCreature = SlotName.MkSlotName (Text.pack "thatMentoredCreature")

-- CR 702.110b: the creature that was exploited. Not `triggerSource`
-- (CR 113.7a), the exploiter, except where it sacrificed itself.
--
-- One object, never a group: two exploits are two events. It is in a graveyard
-- by the time the trigger resolves, so CR 608.2h's last-known reader answers
-- for it.
exploitedCreature :: SlotName.SlotName
exploitedCreature = SlotName.MkSlotName (Text.pack "thatExploitedCreature")

-- CR 701.3a: the object the BEARER became attached to. Not `triggerSource`
-- (CR 113.7a), which is the ATTACHMENT here. The host-scoped reading of the
-- same event binds nothing: there the bearer IS the host. One object, never a
-- group.
--
-- An activation whose ability refers to its source's host stamps that here as
-- well (Parun.Engine.Referent.hostReferredTo; Plasma Caster's ruling), and an
-- attachment's own trigger the host it had as it triggered
-- (Parun.Engine.Event.Trigger.hostIfReferredTo).
attachedHost :: SlotName.SlotName
attachedHost = SlotName.MkSlotName (Text.pack "thatHost")

-- CR 701.3d: the object the bearer became UNATTACHED from, `attachedHost`'s
-- mirror. Two slots, so a payload naming the wrong one reads a dead name.
--
-- The id is routinely DEAD by resolution: CR 701.3d counts the host leaving its
-- zone as becoming unattached (CR 603.10c).
unattachedHost :: SlotName.SlotName
unattachedHost = SlotName.MkSlotName (Text.pack "thatFormerHost")

-- CR 701.3a / 701.3d: "that Aura" read by a bystander (AttachmentEnd.Neither):
-- the attachment. The host is `attachedHost` or `unattachedHost` as ever.
attachingObject :: SlotName.SlotName
attachingObject = SlotName.MkSlotName (Text.pack "thatAttachment")

toObject :: ObjectId.ObjectId -> Binding.Binding
toObject oid = toRecipients (Set.singleton (Recipient.ToObject oid))

-- CR 601.2c: one slot's answer is a set because one instance of the word
-- "target" may take several.
toRecipients :: Set.Set Recipient.Recipient -> Binding.Binding
toRecipients rs = Binding.empty {Binding.targets = if Set.null rs then Nothing else Just rs}

-- SEVERAL objects as a group. A distinct field rather than a list of
-- Recipients: this is a definition and never a target (CR 115.10a), so it is
-- not subject to CR 608.2b.
toObjects :: Seq.Seq ObjectId.ObjectId -> Binding.Binding
toObjects oids = Binding.empty {Binding.objects = Just oids}

toPlayer :: PlayerId.PlayerId -> Binding.Binding
toPlayer pid = toRecipients (Set.singleton (Recipient.ToPlayer pid))

-- Rides `targets` rather than `objects`: a player is a Recipient (CR 115.1) and
-- the objects field holds ObjectIds.
toPlayers :: Set.Set PlayerId.PlayerId -> Binding.Binding
toPlayers = toRecipients . Set.map Recipient.ToPlayer

-- What a missing event would have bound (Parun.Engine.Event.Delayed.force):
-- nothing, answered so, its number 0 (CR 107.2). A clause reading only such
-- slots is inert (Resolve.clauseIsInert), as one whose targets are all gone is.
unfilled :: Binding.Binding
unfilled = (toAmount 0) {Binding.targets = Just Set.empty}

toAmount :: Natural.Natural -> Binding.Binding
toAmount = toSignedAmount . toInteger

-- toAmount for a number that can be negative, which CR 107.1b has a comparison
-- use as it is.
toSignedAmount :: Integer -> Binding.Binding
toSignedAmount n = Binding.empty {Binding.amount = Just n}

-- | A binding that holds one placed sticker and nothing else (CR 123.6e).
toSticker :: StickerRef.StickerRef -> Binding.Binding
toSticker ref = Binding.empty {Binding.sticker = Just ref}

-- | A binding that holds one player vote's tally (CR 701.38a), naming the
-- players who received a vote as its players, so PlayerRef.EachPlayerExcept
-- over the slot is "each player who received no votes".
toVotes :: Map.Map PlayerId.PlayerId Natural.Natural -> Binding.Binding
toVotes tally = (toPlayers (Map.keysSet (Map.filter (> 0) tally))) {Binding.votes = Just tally}

setTriggerSource :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTriggerSource oid = Map.insert triggerSource (toObject oid)

-- CR 201.5a: the object that first granted an ability, as its name records
-- (acquiredSources), whatever has lent it on since; Nothing for a name
-- acquiredFrom did not give.
firstGranter :: Maybe AbilityName.AbilityName -> Maybe ObjectId.ObjectId
firstGranter name = Maybe.listToMaybe . reverse . acquiredSources =<< name

-- CR 201.5a / 608.2h: bind an ability's granter under the reserved
-- grantingPermanent slot, so the granted ability reads it by slot, off its last
-- known information once it has left. Only for an ability that refers to it
-- (Parun.Engine.Referent.granterReferredTo).
setGranter :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setGranter oid = Map.insert grantingPermanent (toObject oid)

setYou :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setYou pid = Map.insert you (toPlayer pid)

setModeChooser :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setModeChooser pid = Map.insert modeChooser (toPlayer pid)

setTriggerPlayer :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTriggerPlayer pid = Map.insert triggerPlayer (toPlayer pid)

setBecame :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBecame oid = Map.insert became (toObject oid)

setHandArrival :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setHandArrival oid = Map.insert handArrival (toObject oid)

-- CR 615.13: every source one application covered, as recipients, so
-- ObjectRef.InSlot names them all.
setPreventedDamageSources :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPreventedDamageSources oids = Map.insert preventedDamageSource (toRecipients (Set.map Recipient.ToObject oids))

-- setBecame for SEVERAL cards, bound as a group so an ObjectRef.InSlot reader
-- acts on each of them (Parun.Engine.Event.Binding.setArrivals).
setBecameGroup :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBecameGroup oids = Map.insert became (toObjects oids)

setTapStatePermanent :: TapState.TapState -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTapStatePermanent status oid = Map.insert (tapStatePermanent status) (toObject oid)

setManaSource :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setManaSource oid = Map.insert manaSource (toObject oid)

-- CR 106.12a: one unit a type, since TappedForMana.mana says no amount.
setProducedMana :: Set.Set ManaType.ManaType -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setProducedMana types = Map.insert producedMana (Binding.empty {Binding.mana = Just (Mana.MkMana (fmap ManaUnit.plain (Set.toList types)))})

setDepartedPermanent :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDepartedPermanent oid = Map.insert departedPermanent (toObject oid)

setCastSpell :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCastSpell oid = Map.insert castSpell (toObject oid)

setCastSpellX :: Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCastSpellX n = Map.insert castSpellX (toAmount n)

-- CR 115.1: its objects as a group, its players as recipients.
setCastSpellTargets :: Set.Set Recipient.Recipient -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCastSpellTargets targets =
  let players = Set.filter (Maybe.isJust . Recipient.playerOf) targets
   in Map.insert castSpellTargets ((toObjects (Seq.fromList (Maybe.mapMaybe Recipient.objectOf (Set.toAscList targets)))) {Binding.targets = if Set.null players then Nothing else Just players})

setThisAbility :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setThisAbility oid = Map.insert thisAbility (toObject oid)

setTargetingObject :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTargetingObject oid = Map.insert targetingObject (toObject oid)

setThatAbility :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setThatAbility oid = Map.insert thatAbility (toObject oid)

setBlockingCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockingCreature oid = Map.insert blockingCreature (toObject oid)

setBlockingOrBlocked :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockingOrBlocked oid = Map.insert blockingOrBlocked (toObject oid)

setBlockedCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockedCreature oid = Map.insert blockedCreature (toObject oid)

setAttackingCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackingCreature oid = Map.insert attackingCreature (toObject oid)

setAttackingCreatures :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackingCreatures oids = Map.insert attackingCreatures (toObjects oids)

setAttackedPlayers :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackedPlayers pids = Map.insert attackedPlayers (toPlayers pids)

setBlockCreatures :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockCreatures oids = Map.insert blockCreatures (toObjects oids)

setAttackingPlayer :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackingPlayer pid = Map.insert attackingPlayer (toPlayer pid)

setDamagersController :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDamagersController pid = Map.insert damagersController (toPlayer pid)

setPutter :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPutter pid = Map.insert putter (toPlayer pid)

setCausingController :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCausingController pid = Map.insert causingController (toPlayer pid)

setCombatDamager :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCombatDamager oid = Map.insert combatDamager (toObject oid)

setCombatDamagers :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCombatDamagers oids = Map.insert combatDamagers (toObjects oids)

setDamagedPlayers :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDamagedPlayers pids = Map.insert damagedPlayers (toPlayers pids)

setCounterTakers :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCounterTakers pids = Map.insert counterTakers (toPlayers pids)

setVotedWithYou :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setVotedWithYou pids = Map.insert votedWithYou (toPlayers pids)

setVotedOtherwise :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setVotedOtherwise pids = Map.insert votedOtherwise (toPlayers pids)

setMentoredCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setMentoredCreature oid = Map.insert mentoredCreature (toObject oid)

setExploitedCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setExploitedCreature oid = Map.insert exploitedCreature (toObject oid)

setCrewedOrSaddled :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCrewedOrSaddled oid = Map.insert crewedOrSaddled (toObject oid)

setCrewers :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCrewers oids = Map.insert crewers (toObjects (Seq.fromList (Set.toList oids)))

setAttachedHost :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttachedHost oid = Map.insert attachedHost (toObject oid)

setAttachingObject :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttachingObject oid = Map.insert attachingObject (toObject oid)

setUnattachedHost :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setUnattachedHost oid = Map.insert unattachedHost (toObject oid)

-- Fold the slots a COST PAYMENT bound (Parun.Types.Payment.Paid) into a binding
-- environment. Left-biased, and harmlessly so: every key here is a reserved
-- name.
--
-- Set-valued like a target slot, so a payment that sacrificed SEVERAL
-- permanents lands on `onlyOne`'s Nothing rather than on one of them. Those
-- several are ALSO bound as a GROUP (toObjects), so the Filter.Context readers,
-- which see a group but no multi-object target, see them too (CR 701.59c). Both
-- fields name the same objects, so no reader can see them disagree.
setPaid :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPaid = Map.union

paidObjects :: SlotName.SlotName -> Set.Set Recipient.Recipient -> Map.Map SlotName.SlotName Binding.Binding
paidObjects slot recipients = Map.singleton slot (paidRecipients recipients)

-- setPaid's shape for a payment's objects: the recipients, and the same objects
-- as a group once there are two.
paidRecipients :: Set.Set Recipient.Recipient -> Binding.Binding
paidRecipients recipients =
  let oids = Maybe.mapMaybe Recipient.objectOf (Set.toAscList recipients)
   in if Foldable.length oids >= 2
        then (toRecipients recipients) {Binding.objects = Just (Seq.fromList oids)}
        else toRecipients recipients

-- The slots two components of one cost bound, in one map. Recipients are
-- UNIONED per slot rather than left-biased: "Sacrifice a Swamp and a Forest" is
-- two Sacrifice components writing one reserved name, and what that names is
-- the pair -- which onlyOne then declines to read as a single object, rather
-- than silently answering with whichever component was paid first. Amounts are
-- SUMMED for the same reason, and spent mana is appended: several payers paying
-- one offer (payOffers) spent all of it.
mergePaid :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
mergePaid =
  let recipientsOf b = Maybe.fromMaybe Set.empty (Binding.targets b)
      merge a b =
        (paidRecipients (Set.union (recipientsOf a) (recipientsOf b)))
          { Binding.amount = Foldable.asum [(+) <$> Binding.amount a <*> Binding.amount b, Binding.amount a, Binding.amount b],
            Binding.mana = Foldable.asum [(\x y -> Mana.MkMana (Mana.unwrap x <> Mana.unwrap y)) <$> Binding.mana a <*> Binding.mana b, Binding.mana a, Binding.mana b]
          }
   in Map.unionWith merge

-- CR 118.12 / 603.2: the mana a resolution-time payment spent
-- (Parun.Engine.Cost.payReadingThen), which a trigger of the act that payment
-- marks binds too (PayGate.marks, eventBindings): "spent this way", read by
-- Quantity.AgainstSlot.
paidMana :: SlotName.SlotName
paidMana = SlotName.MkSlotName (Text.pack "manaSpentThisWay")

setPaidMana :: Mana.Mana -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPaidMana spent
  | Foldable.null (Mana.unwrap spent) = id
  | otherwise = Map.insert paidMana (Binding.empty {Binding.mana = Just spent})

setEventAmount :: Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setEventAmount n = Map.insert eventAmount (toAmount n)

-- The result and the cause of a die a PlayerRollsResult trigger watched.
setDieResult :: DieResult.DieResult PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDieResult settled =
  let caused = case DieResult.cause settled of
        Nothing -> id
        Just (RollCause.Resolving oid) -> Map.insert rolledFor (toObject oid)
        Just RollCause.Visiting -> Map.insert rolledToVisit (toAmount (DieResult.result settled))
   in caused . setEventAmount (DieResult.result settled)

setRollTotal :: Maybe Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setRollTotal = maybe id (Map.insert rollTotal . toAmount)

setThoseKinds :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setThoseKinds = Map.insert thoseKinds . toKinds

toKinds :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> Binding.Binding
toKinds ks = Binding.empty {Binding.kinds = Just ks}

toNames :: Set.Set CardName.CardName -> Binding.Binding
toNames ns = Binding.empty {Binding.names = Just ns}

kindsOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
kindsOf slot = Binding.kinds <=< Map.lookup slot

modesOf :: Map.Map SlotName.SlotName Binding.Binding -> Seq.Seq ModeIndex.ModeIndex
modesOf m = Maybe.fromMaybe Seq.empty (Binding.modes =<< Map.lookup chosenModes m)

-- CR 601.2c: the chosen targets. An empty set is dropped: a slot whose count
-- was announced as zero (CR 115.6) is not a filled slot, and CR 608.2b's fizzle
-- measures the filled ones.
targetsOf :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
targetsOf = Map.filter (not . Set.null) . Map.mapMaybe Binding.targets

-- oneBySlot's object half over an environment's own targets. A Filter.Context's
-- slot map is objectsBySlot below, which keeps a slot naming several.
objectSlots :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName ObjectId.ObjectId
objectSlots = objectsIn . targetsOf

-- objectSlots' player twin, what Parun.Engine.Filter.bakeBound substitutes into
-- a target slot's CR 603.2 "that player" atom.
--
-- No CR 608.2b legality filter: the slot this is read for is `triggerPlayer`,
-- which the EVENT bound and which was never a target to become illegal.
playerSlots :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName PlayerId.PlayerId
playerSlots = playersIn . targetsOf

slotPlayers :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId)
slotPlayers = playersBySlot . targetsOf

-- What Parun.Engine.Filter.Context's slotPlayers holds: every PLAYER each
-- target slot names, where playerSlots collapses to CR 601.2c's one recipient.
--
-- ABSENT versus EMPTY matters: a slot naming only an object is here with an
-- empty set, so Parun.Engine.Count.slotPlayers declines it rather than falling
-- back to the source's bindings, which are not an ability's own.
playersBySlot :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId)
playersBySlot = fmap (Set.fromList . Maybe.mapMaybe Recipient.playerOf . Set.toList)

-- oneBySlot's player half, over the PROJECTED targets a resolution already
-- holds: CR 601.2c's chosen recipients, already filtered by CR 608.2b, which is
-- what a CR 611.2b duration's condition is baked against at
-- Parun.Engine.Expiry.arm.
playersIn :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName PlayerId.PlayerId
playersIn = Map.mapMaybe Recipient.playerOf . oneBySlot

-- oneBySlot's object half: what Parun.Engine.Quantity.bakeBound bakes a
-- HolderOfBound ... Itself to as a CR 611.2b duration begins.
objectsIn :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName ObjectId.ObjectId
objectsIn = Map.mapMaybe Recipient.objectOf . oneBySlot

-- The ONE recipient each slot of a TARGET map names: a slot naming a player and
-- an object answers neither (onlyOne).
--
-- Targets only, deliberately, where recipientsBySlot below reads the whole
-- slot. A singular back reference (CR 608.2c) has a singular antecedent, so a
-- singular reader of a slot that can hold a group is a card authored against
-- the wrong one, and Parun.EffectLintSpec's "no card reads a slot a plural move
-- bound with a singular reader" rejects it. That lint holds only while a group,
-- even of one, answers Nothing here. Parun.AbilitySlotLintSpec's "no
-- multi-target slot is read one at a time" is the same fence for a slot CR
-- 601.2c gave several targets.
oneBySlot :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Recipient.Recipient
oneBySlot = Map.mapMaybe onlyOne

-- A reader that cannot take several recipients (CR 601.2c) must not silently
-- take one of them. Parun.Engine.Filter.soleInSlot states the same doctrine
-- over a Filter.Context's whole slot.
onlyOne :: Set.Set Recipient.Recipient -> Maybe Recipient.Recipient
onlyOne rs = case Set.toList rs of
  [r] -> Just r
  _ -> Nothing

-- A negative amount is read as 0 (CR 107.1b).
amountOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe Natural.Natural
amountOf slot = fmap Integer.toNaturalSaturating . signedAmountOf slot

-- amountOf with a negative number kept, for a comparison or a calculation to
-- use (CR 107.1b).
signedAmountOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe Integer
signedAmountOf slot = Binding.amount <=< Map.lookup slot

manaOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe Mana.Mana
manaOf slot m = Binding.mana =<< Map.lookup slot m

-- The objects bound as a GROUP at a slot. Nothing when the slot holds a single
-- target instead, so a reader that offers both shapes can tell "them" from "it"
-- without a tag.
objectsOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe (Seq.Seq ObjectId.ObjectId)
objectsOf slot m = Binding.objects =<< Map.lookup slot m

groupsOf :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Seq.Seq ObjectId.ObjectId)
groupsOf = Map.mapMaybe Binding.objects

-- objectsBySlot over a whole environment's own targets, as announced: no CR
-- 608.2b re-check, which is right for every caller -- CR 603.4's
-- intervening-"if" is checked at CR 608.2a, before targets are re-checked, and
-- the rest read an announcement or a payment rather than a resolution.
slotObjects :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
slotObjects m = objectsBySlot (targetsOf m) m

-- Every object a binding environment names: every target a slot holds
-- (CR 601.2c) and every member of a group a clause defines without targeting it
-- (CR 115.10a).
--
-- FOUR SLOTS ARE DROPPED, by NAME rather than by comparing ids:
--
--  - thisAbility holds the ability's OWN id (CR 602.2a, 603.3).
--    Counting it would undo CR 609.7a's second class, which stops short of an
--    ability (Parun.ReplacementSpec).
--  - announcedTargets repeats the targets the target slots already name.
--  - collectedEvidence records whether evidence was collected, all CR
--    701.59c's linked text asks
--    (cr-609-7a-the-evidence-the-inspector-collected-is-not-a-source-it-refers-to).
--  - sacrificedBeside is what another effect's added cost sacrificed,
--    which that effect's text names and this object's does not; a foraged Food
--    (docs/decisions/whether-forage-refers-to-the-food-it-sacrificed.md); and
--    what "sacrifice this" took, which Parun.Engine.Resolve.Common.sourceObjectOf already names
--    (data/scenarios/cost/cr-609-7a-*-is-not-a-source-*).
--
-- The other paid-cost slots stay, whether or not the effect reads them again:
-- the cost's own words refer to the object it paid with, and the ability on the
-- stack carries that text.
referents :: Map.Map SlotName.SlotName Binding.Binding -> [ObjectId.ObjectId]
referents bindings =
  let named = Map.withoutKeys bindings (Set.fromList [thisAbility, collectedEvidence, announcedTargets, sacrificedBeside])
   in foldMap Set.toList (slotObjects named)

-- THE answer to "what does each slot name", for every
-- Parun.Engine.Filter.Context (Parun.Engine.Projection.framedBySlots): every
-- recipient of a target slot, every member of a group (CR 115.10a) as an object
-- recipient, and a key for every slot the environment bound at all, so an "up
-- to one" slot answered with none (CR 601.2c) is present and EMPTY, apart from
-- a slot nobody has answered yet, which is absent.
--
-- `targets` is the caller's: the announcement's own at CR 601.2c, the
-- recipients CR 608.2b left legal at resolution. Only the KEYS of `bindings`
-- are read beside its groups, so a target CR 608.2b dropped stays dropped.
recipientsBySlot :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
recipientsBySlot targets bindings =
  Map.unionsWith
    Set.union
    [ targets,
      fmap (Set.fromList . fmap Recipient.ToObject . Foldable.toList) (groupsOf bindings),
      Set.empty <$ bindings
    ]

-- The objects each slot names, recipientsBySlot's object half: a slot naming
-- none is absent, so `Map.member` and "names an object" are one question. A
-- reader that can take no more than one narrows through
-- Parun.Engine.Filter.soleInSlot; IsBound and Count's OverBound take the set.
objectsBySlot :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
objectsBySlot targets bindings = objectsOfSlots (recipientsBySlot targets bindings)

-- The object half of a recipient map, a slot naming no object dropped.
objectsOfSlots :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
objectsOfSlots = Map.filter (not . Set.null) . fmap (Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList)

-- The copy snapshot stored on an object, if any (CR 707.2): a copy effect's
-- stamp, over the object's own (`ownCopySource`).
copyOf :: Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
copyOf m
  -- Nearly every object, on a read every walk makes of every object.
  | Map.null m = Nothing
  | otherwise = Binding.copy =<< Foldable.asum [Map.lookup copySource m, Map.lookup ownCopySource m]

-- A copy effect's stamp alone, without the object's own values beneath it
-- (CR 707.2, 613.2a).
copyEffectOf :: Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
copyEffectOf m = Binding.copy =<< Map.lookup copySource m

-- The copy stamps alone, copyOf's two slots: what a card carries onto the
-- stack as it is cast (CR 601.2a, Parun.Engine.Cast.carryCopyIntoSpell).
copyStamps :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
copyStamps m = Map.restrictKeys m (Set.fromList [copySource, ownCopySource])

placedSourceCopyOf :: Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
placedSourceCopyOf m = Binding.copy =<< Map.lookup placedSourceCopy m

setPlacedSourceCopy :: ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPlacedSourceCopy pc = Map.insert placedSourceCopy (Binding.empty {Binding.copy = Just pc})

-- CR 707.3: stamp a copy effect's snapshot under the reserved copySource slot,
-- over whatever an earlier one stamped there. The object's own values
-- (`setOwnCopy`) stay beneath it (CR 613.7).
setCopy :: ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCopy pc = Map.insert copySource (Binding.empty {Binding.copy = Just pc})

-- CR 111.3 / 707.2: stamp an object's own copiable values as it is created --
-- a token's or a copy's -- or as it merges (CR 731.2a), under `ownCopySource`.
-- Later than any copy effect stamped before it (CR 613.7), so that stamp goes.
setOwnCopy :: ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setOwnCopy pc = Map.insert ownCopySource (Binding.empty {Binding.copy = Just pc}) . Map.delete copySource . Map.delete beneathShape

-- CR 613.2a / 707.2: stamp an as-enters shape over an unmerged object's own
-- values, with its turned reading where it has one, noting under `beneathShape`
-- what they were. A double-faced token copy gets no note: its stamps already
-- hold both faces' values, and turning would leave the noted one behind.
setEntryShape :: Maybe ProjectedCharacteristics.ProjectedCharacteristics -> ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setEntryShape turned pc m =
  let beneath = case Map.lookup beneathShape m of
        Just noted -> Just noted
        Nothing
          | Map.member turnedCopySource m -> Nothing
          | otherwise -> Just (Binding.empty {Binding.copy = Binding.copy =<< Map.lookup ownCopySource m})
   in Map.alter (const beneath) beneathShape (setTurnedCopy turned (setOwnCopy pc m))

-- CR 111.3: the values a token copy was created with, its front face's where
-- `frontUp` says which is showing, beneath any copy effect and as-enters shape;
-- Nothing for an object whose printing holds them.
createdAs :: Bool -> Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
createdAs frontUp m =
  let created = withoutEntryShape m
      own = Binding.copy =<< Map.lookup ownCopySource created
   in if frontUp then own else Foldable.asum [turnedCopyOf created, own]

-- Undoes `setEntryShape`.
withoutEntryShape :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
withoutEntryShape m = case Map.lookup beneathShape m of
  Nothing -> m
  Just noted ->
    Map.delete beneathShape $
      if Maybe.isJust (Binding.copy noted)
        then Map.insert ownCopySource noted m
        else Map.delete turnedCopySource (Map.delete ownCopySource m)

-- CR 707.8a / 707.10g / 731.2i: stamp an object's own values with it turned
-- over, under `turnedCopySource`, beside the ones `setOwnCopy` stamps; Nothing
-- for an object with no other face clears the slot.
setTurnedCopy :: Maybe ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTurnedCopy turned = Map.alter (const (fmap (\pc -> Binding.empty {Binding.copy = Just pc}) turned)) turnedCopySource

turnedCopyOf :: Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
turnedCopyOf m = Binding.copy =<< Map.lookup turnedCopySource m

-- CR 400.7a / 707.10f / 707.10g: the copy stamps an object `m` describes keeps
-- as it becomes a new one -- a permanent spell resolving -- `stamp` as its own
-- values, beside its own turned reading unless a copy effect covers them.
keptCopy :: Maybe ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
keptCopy stamp m = foldMap (\pc -> setTurnedCopy (if Map.member copySource m then Nothing else turnedCopyOf m) (setOwnCopy pc Map.empty)) stamp

-- CR 731.2a with CR 731.2i: readings of one merge, the current one as the
-- object's own values, the turned-over one beside it, and CR 701.20a's shown
-- one where it differs, each carrying its CR 731.2h flipped reading as
-- PC.flipped.
--
-- CR 708.2 / 731.2e: where a face-down component stays face down under a
-- face-up topmost one, the current reading takes that component's face-down
-- characteristics and the reading with every component face up waits under
-- `upMergeSource` for CR 731.2f's turn (`unstashMergeCopy`); Nothing where the
-- two agree. The shown reading is stored where it differs from that one.
setMergeCopy :: ProjectedCharacteristics.ProjectedCharacteristics -> ProjectedCharacteristics.ProjectedCharacteristics -> Maybe ProjectedCharacteristics.ProjectedCharacteristics -> ProjectedCharacteristics.ProjectedCharacteristics -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setMergeCopy pc turnedPc upPc shownPc =
  Map.alter (const (if shownPc == Maybe.fromMaybe pc upPc then Nothing else Just (Binding.empty {Binding.copy = Just shownPc}))) shownMergeSource
    . Map.alter (const (fmap (\up -> Binding.empty {Binding.copy = Just up}) upPc)) upMergeSource
    . setTurnedCopy (Just turnedPc)
    . setOwnCopy pc

-- CR 731.2f: a merged permanent turns face up or down, so every component shows
-- one status and the reading with every component face up becomes the current
-- one. The turned reading takes it too: a pile holding the stash is face up, so
-- its turn is face down, which CR 731.2j refuses a pile with a double-faced
-- component, so a pile that turns has no turned reading of its own.
unstashMergeCopy :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
unstashMergeCopy m = case Map.lookup upMergeSource m of
  Just up -> Map.insert ownCopySource up (Map.insert turnedCopySource up (Map.delete upMergeSource m))
  Nothing -> m

-- CR 731.2i / 707.8a / 707.10g: a merged permanent or a double-faced copy
-- transforms, so the turned reading of its own values becomes the current one,
-- its flipped reading with it (CR 710.4). A SWAP, so turning it back restores
-- the reading it had. It turns under a later copy effect too, which keeps
-- covering it. A merge's shown reading (`shownMergeSource`) stays: it is read
-- face down alone (CR 731.2j).
turnCopy :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
turnCopy m = case (Map.lookup ownCopySource m, Map.lookup turnedCopySource m) of
  (Just current, Just turned) -> Map.insert ownCopySource turned (Map.insert turnedCopySource current m)
  _ -> m

-- CR 708.10: these bindings without a copy effect's stamp -- the card beneath
-- a face-down permanent that is a copy. The object's own values stay
-- (`ownCopySource`): a token's or a copy's (CR 111.3), and a merge's (CR
-- 731.2a), read with the copy effects its sides had left out
-- (`shownMergeSource`). An as-enters shape goes too, being the permanent's and
-- no card's.
withoutCopyEffect :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
withoutCopyEffect m = maybe id (Map.insert ownCopySource) (Map.lookup shownMergeSource m) (Map.delete copySource (withoutEntryShape m))

-- These bindings without the values a token copy was created with, of either
-- face, a copy effect's stamp staying (Parun.Engine.Game.withThirdSide).
withoutCreatedCopy :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
withoutCreatedCopy m = Map.withoutKeys m (Set.fromList [ownCopySource, turnedCopySource, beneathShape])

-- These bindings with no copiable values stamped of any kind: a permanent that
-- becomes another card (Parun.Engine.Event.Specialize).
withoutCopies :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
withoutCopies m = Map.withoutKeys m (Set.fromList [copySource, ownCopySource, turnedCopySource, upMergeSource, shownMergeSource, beneathShape])

-- The binding environment stamped on a stack object at cast. The reserved names
-- cannot collide with a target slot (lint-enforced), so the merges below never
-- actually merge; they are insertWith rather than insert so a future binding
-- kind sharing a slot keeps both choices instead of clobbering one.
fromChoices ::
  Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) ->
  Maybe Natural.Natural ->
  Seq.Seq ModeIndex.ModeIndex ->
  Map.Map SlotName.SlotName Binding.Binding
fromChoices targets mAmount mModes =
  let fromTargets = Map.filter (Maybe.isJust . Binding.targets) (fmap toRecipients targets)
      withX = case mAmount of
        Nothing -> fromTargets
        Just n ->
          Map.insertWith mergeBinding variableX (toAmount n) fromTargets
   in if Seq.null mModes
        then withX
        else Map.insertWith mergeBinding chosenModes (Binding.empty {Binding.modes = Just mModes}) withX

setDivisions :: Map.Map SlotName.SlotName (Map.Map Recipient.Recipient Natural.Natural) -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDivisions divisions bindings = Map.foldrWithKey (\slot division -> Map.insertWith mergeBinding slot (Binding.empty {Binding.division = Just division})) bindings divisions

-- CR 601.2d: what each divided slot's division gave this recipient, matched by
-- referent so a recipient retagged on its way to the effect still finds its
-- part. A slot that gave it nothing has no key.
sharesOf :: Recipient.Recipient -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Natural.Natural
sharesOf recipient = Map.mapMaybe (fmap snd . Foldable.find (Recipient.sameReferent recipient . fst) . Map.toList <=< Binding.division)

-- CR 601.2b: the counts announced beside X (Parun.Engine.Cost.announcedCounts).
fromAnnounced :: Map.Map SlotName.SlotName Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding
fromAnnounced = fmap toAmount

-- Combine two bindings for the same slot, preferring the left's present choice
-- in each field. Inputs are disjoint per field by construction, so this is a
-- total, order-independent merge.
mergeBinding :: Binding.Binding -> Binding.Binding -> Binding.Binding
mergeBinding a b =
  Binding.MkBinding
    { Binding.targets = Foldable.asum [Binding.targets a, Binding.targets b],
      Binding.amount = Foldable.asum [Binding.amount a, Binding.amount b],
      Binding.modes = Foldable.asum [Binding.modes a, Binding.modes b],
      Binding.copy = Foldable.asum [Binding.copy a, Binding.copy b],
      Binding.objects = Foldable.asum [Binding.objects a, Binding.objects b],
      Binding.sticker = Foldable.asum [Binding.sticker a, Binding.sticker b],
      Binding.votes = Foldable.asum [Binding.votes a, Binding.votes b],
      Binding.division = Foldable.asum [Binding.division a, Binding.division b],
      Binding.perMember = Foldable.asum [Binding.perMember a, Binding.perMember b],
      Binding.mana = Foldable.asum [Binding.mana a, Binding.mana b],
      Binding.kinds = Foldable.asum [Binding.kinds a, Binding.kinds b],
      Binding.names = Foldable.asum [Binding.names a, Binding.names b]
    }

-- CR 400.7h: `recipient` with a naming of `old` renamed to `new`, keeping its
-- kind.
renameRecipientObject :: ObjectId.ObjectId -> ObjectId.ObjectId -> Recipient.Recipient -> Recipient.Recipient
renameRecipientObject old new recipient =
  let rename oid = if oid == old then new else oid
   in case recipient of
        Recipient.ToCreature oid -> Recipient.ToCreature (rename oid)
        Recipient.ToPlaneswalker oid -> Recipient.ToPlaneswalker (rename oid)
        Recipient.ToBattle oid -> Recipient.ToBattle (rename oid)
        Recipient.ToObject oid -> Recipient.ToObject (rename oid)
        Recipient.ToPlayer pid -> Recipient.ToPlayer pid
        Recipient.ToPile pile -> Recipient.ToPile pile
        Recipient.ToTracker tracker -> Recipient.ToTracker tracker

-- CR 400.7h: `binding` with every naming of `old` renamed to `new`, each
-- recipient keeping its kind. Built field by field, as mergeBinding is, so a
-- new field is a missing-field error here rather than silently kept.
renameObject :: ObjectId.ObjectId -> ObjectId.ObjectId -> Binding.Binding -> Binding.Binding
renameObject old new binding =
  let rename oid = if oid == old then new else oid
      renameRecipient = renameRecipientObject old new
   in Binding.MkBinding
        { Binding.targets = fmap (Set.map renameRecipient) (Binding.targets binding),
          Binding.amount = Binding.amount binding,
          Binding.modes = Binding.modes binding,
          Binding.copy = Binding.copy binding,
          Binding.objects = fmap (fmap rename) (Binding.objects binding),
          Binding.sticker = Binding.sticker binding,
          Binding.votes = Binding.votes binding,
          Binding.division = fmap (Map.mapKeys renameRecipient) (Binding.division binding),
          Binding.perMember = fmap (Map.mapKeys renameRecipient) (Binding.perMember binding),
          Binding.mana = Binding.mana binding,
          Binding.kinds = Binding.kinds binding,
          Binding.names = Binding.names binding
        }
