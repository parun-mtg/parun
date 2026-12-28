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
import qualified Parun.Types.CounterKind as CounterKind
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
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.TapState as TapState

-- CR 601.2b: the reserved slot under which a spell's single chosen X is stored.
-- No card's targetSlots may name it (lint-enforced): X is not a target, so it
-- needs a key the target namespace cannot collide with.
variableX :: SlotName.SlotName
variableX = SlotName.MkSlotName (Text.pack "X")

-- CR 700.2: the reserved slot under which a modal spell's chosen modes are
-- stored. No card's targetSlots may name it (lint-enforced): a mode is not a
-- target. Distinct from variableX.
chosenModes :: SlotName.SlotName
chosenModes = SlotName.MkSlotName (Text.pack "modes")

-- CR 700.2e: the reserved slot under which the player who chose a spell's
-- modes is bound, Fatal Lore's "that player". Stamped only for a face whose
-- Face.modeChooser is not @You@. No card's targetSlots may name it: the chooser
-- is not a target.
modeChooser :: SlotName.SlotName
modeChooser = SlotName.MkSlotName (Text.pack "modeChooser")

-- CR 707.5: the reserved slot under which an object's copy snapshot is stored.
-- No card's targetSlots may name it: a copy source is not a target.
copySource :: SlotName.SlotName
copySource = SlotName.MkSlotName (Text.pack "copySource")

-- CR 111.3 / 731.2a: the reserved slot under which an object's OWN copiable
-- values are stored where a stamp rather than a card holds them -- a token's or
-- a copy's as it was created, a merged permanent's merge -- so a later copy
-- effect stamped under `copySource` above covers them without erasing them. No
-- card's targetSlots may name it: an object's own values are not a target.
ownCopySource :: SlotName.SlotName
ownCopySource = SlotName.MkSlotName (Text.pack "ownCopySource")

-- CR 731.2i / 707.8a / 707.10g: the reserved slot under which an object's own
-- values with it turned over are stored, beside `ownCopySource` above -- a
-- MERGED permanent's merge with each double-faced component turned, or a
-- double-faced token copy's or spell copy's other face -- its CR 731.2h
-- flipped reading nested as PC.flipped as the current one's is. No card's
-- targetSlots may name it: an object's own values are not a target.
turnedCopySource :: SlotName.SlotName
turnedCopySource = SlotName.MkSlotName (Text.pack "turnedCopySource")

-- CR 731.2e / 731.2f: the reserved slot under which a face-up MERGED permanent
-- holding a face-down component keeps the reading of its merge with every
-- component face up, while `ownCopySource` above holds the one in force
-- (`setMergeCopy`). No card's targetSlots may name it: a merge is not a target.
upMergeSource :: SlotName.SlotName
upMergeSource = SlotName.MkSlotName (Text.pack "upMergeSource")

-- CR 701.20a / 731.2a: the reserved slot under which a MERGED permanent's
-- reading of its merge with each side's copy effects left out is stored, where
-- it differs from `ownCopySource`'s -- what a reveal of the face-down pile
-- shows. No card's targetSlots may name it: a merge is not a target.
shownMergeSource :: SlotName.SlotName
shownMergeSource = SlotName.MkSlotName (Text.pack "shownMergeSource")

-- CR 613.2a: the reserved slot recording that `ownCopySource` above holds an
-- as-enters shape's values, and what it held before: a stamp, or none where the
-- object's own card gave them (`setEntryShape`). No card's targetSlots may name
-- it: an object's own values are not a target.
beneathShape :: SlotName.SlotName
beneathShape = SlotName.MkSlotName (Text.pack "beneathShape")

-- CR 702.165d: the reserved slot under which a triggered ability's SOURCE's
-- copiable values (CR 707.2) are stamped as the ability is put on the stack
-- (Parun.Engine.Engine.placeBorne), so what backup grants is fixed then rather
-- than read off the source at resolution. No card's targetSlots may name it: a
-- source is not a target.
placedSourceCopy :: SlotName.SlotName
placedSourceCopy = SlotName.MkSlotName (Text.pack "placedSourceCopy")

-- CR 113.7: the reserved slot under which a triggered ability's SOURCE object
-- (the object whose ability triggered) is bound as the ability is placed, so
-- "this creature" / "this enchantment" is a slot read rather than a
-- self-referential opcode. No card's targetSlots may name it (lint-enforced): a
-- source is not a target.
--
-- Stamped on a SPELL too, and by the same name, because CR 201.5 says the same
-- thing about one: "text that refers to the object it's on by name means just
-- that particular object", and what CR 608.2 resolves a spell's instructions
-- against is the object on the stack. Parun.Engine.Cast.castSpell writes CR
-- 601.2a's incarnation here alongside `you` below, so Chronomantic Escape's
-- "exile Chronomantic Escape with three time counters on it" is the read a
-- kinship card's "this creature" is. A COPY of a spell re-stamps it with the
-- copy's own id, where a copy of an ABILITY keeps the original's under CR
-- 707.10b -- Parun.Engine.Resolve.Arms.Objects's CopyStackObject arm draws that line,
-- and Parun.ResolveSpec's "CR 201.5 a resolving spell naming itself" proves both.
--
-- Hazard this comment used to only predict, and which #1043 then resolved.
-- CardSpec.hs's "declared slots == read slots" equality lint now walks a card's
-- ABILITY modes as well as its spell's, and it would indeed be unsatisfiable
-- stated naively -- Resolve.slotsOf returns this slot for an effect that reads
-- it, while the rule above forbids the matching targetSlots entry. What makes it
-- statable is the discipline this comment named: CardSpec.modalSlotsOffend
-- SUBTRACTS the reserved names its carrier binds (this one, variableX,
-- chosenModes, copySource, you, thatPlayer, became, thatSpell, thisAbility) from the READ side
-- before comparing, rather than adding them to the declared side. Loosening it
-- back to a subset check would silently retire its "declared but never read"
-- half, which is the shape the ability lints carried until #1043.
triggerSource :: SlotName.SlotName
triggerSource = SlotName.MkSlotName (Text.pack "self")

-- CR 109.5: the reserved slot under which a spell's or an ability's CONTROLLER
-- is bound ("you"), so a targetless self-referential clause -- Sarcomancy's
-- "deals 1 damage to you" -- is a slot read rather than a new opcode.
--
-- Stamped on ALL THREE carriers, because rule 109.5 defines the word for all
-- three. "The words 'you' and 'your' on an object refer to the object's
-- controller, its would-be controller (if a player is attempting to play, cast,
-- or activate it)" covers a spell, and Parun.Engine.Cast.castSpell answers it at
-- CR 601.2i with the caster, who is the spell's controller. "For an activated
-- ability, this is the player who activated the ability. For a triggered
-- ability, this is the controller of the object when the ability triggered"
-- covers the other two: Parun.Engine.Activate.activateAbility answers the first,
-- Parun.Engine.Engine.placeBorne the second. CR 726.2's monarch pair is the fourth
-- stamp site (Parun.Engine.Engine.placeSourceless): those abilities have no object
-- for CR 109.5's triggered-ability sentence to name a controller of, and CR 726.2
-- supplies one itself -- "controlled by the player who was the monarch at the
-- time the abilities triggered".
--
-- Most spells that say "you" never touch this slot: they say it through an
-- opcode carrying a PlayerRef, which Parun.Engine.Resolve answers from the
-- resolving controller with no slot involved. The shape that needs the slot is
-- damage, whose recipient is an ObjectRef whose only player-reaching arm is a
-- bound one -- Char's "and 2 damage to you" (Parun.CastSpec's Char case).
--
-- "No card's targetSlots may name it" is lint-enforced as for the names above,
-- and reaches spells and abilities alike: a card declaring a "you" target slot
-- would be prompted for a target and have the answer clobbered by setYou.
you :: SlotName.SlotName
you = SlotName.MkSlotName (Text.pack "you")

-- CR 603.2: the reserved slot under which the PLAYER an event trigger's event
-- names is bound -- "that player" in CR 702.70a's poisonous. Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered, so the ability's
-- payload reads an ordinary slot rather than a "the damaged player" opcode.
--
-- Distinct from `you` (CR 109.5, the ability's CONTROLLER): the player the
-- event names is generally an opponent, and in a multiplayer game which
-- opponent is not derivable from the controller at all.
--
-- Not a target (nothing was chosen), so CR 608.2b has nothing to re-validate --
-- Resolve's legalSlot answers True for any slot that declares no target, which
-- is how this stays readable at resolution. `you`'s "no card's targetSlots may
-- name it" rule applies here too, under the same sweep. That an effect reading
-- this slot sits under a condition that binds it is enforced by
-- Parun.Engine.Event.Binding.eventBindingSlots, whose arms are the enumeration of the
-- conditions that stamp it -- CR 400.3's owner under the returned-to-hand
-- condition among them. Reading it under any other is a failing test.
--
-- The attack conditions name two DIFFERENT players under the one slot, and the
-- slot is the printed PHRASE rather than the fact: CR 508.3a's is the defending
-- player CR 508.5 resolves, and rule 508.3b's is the player attacked, which CR
-- 508.1b announced. Each is what "that player" means on the card that reads it.
-- The former moves with a reselected attack (CR 508.7;
-- Parun.Engine.Event.Binding.reseatDefendingPlayer).
--
-- Two binders are no trigger: CR 614.1a's DamageRewrite.RunEffects stamps the
-- player a replaced damage event would have dealt damage to, Undead Alchemist's
-- "instead that player mills that many cards" (Parun.Engine.Event.Core), and
-- DrawRewrite.RunEffects the player who would have drawn, Uba Mask's "that
-- player exiles that card".
triggerPlayer :: SlotName.SlotName
triggerPlayer = SlotName.MkSlotName (Text.pack "thatPlayer")

-- CR 802.2a: the reserved slot under which the defending player a spell or
-- ability CHOSE is bound, where it has no attacking creature to resolve
-- "defending player" by -- Yare's "target creature defending player controls".
-- Choosing the target is that choice, so it is the defending player
-- controlling the targets read against the role, stamped as they are announced
-- (Parun.Engine.Target.stampDefendingPlayers) so that CR 608.2b re-checks a
-- target against the player chosen rather than against every defending player.
-- An ability reading the role outside a target slot, with no attacking
-- creature to resolve it, binds its controller's choice here as it resolves
-- (Parun.Engine.Resolve's chooseDefendingPlayer; Kusari-Gama).
--
-- Not a target, so CR 608.2b re-validates nothing -- `gatePlayers`' posture,
-- and the same "no card's targetSlots may name it" sweep applies.
chosenDefendingPlayers :: SlotName.SlotName
chosenDefendingPlayers = SlotName.MkSlotName (Text.pack "chosenDefendingPlayers")

-- CR 118.12a: the reserved slot under which the players a resolution cost's
-- answer SELECTED are bound -- the printed word "they" in Rishadan Cutpurse's
-- "each opponent sacrifices a permanent of their choice unless they pay {1}".
-- Stamped by Parun.Engine.Resolve.payGateAdmits as the gate is answered, so the
-- clause's own instructions read an ordinary slot rather than a "the players who
-- didn't pay" opcode.
--
-- Which players are in it depends on Parun.Types.PayBranch: the IfNotPaid branch
-- gets the offered players who did not pay, the IfPaid branch the ones who did,
-- and the IfNonePaid branch every offered player, when none paid.
-- One slot for all three, because the printed word is the same word and which
-- branch a clause is is a fact about the CLAUSE.
--
-- SEVERAL players, which is the whole point and what parts it from
-- `triggerPlayer`: CR 118.12a's rewriting is per player, so a gate whose payer
-- names each opponent makes one offer per opponent and this slot holds every
-- seat whose answer selected the branch. A reader that takes one recipient
-- (Parun.Types.SlotArity.One) therefore reads NOTHING out of it once two seats
-- are in it; PlayerRef.EachInSlot is the reader that takes them all. Bellowing Mauler
-- aims a life-total opcode at this slot -- "each player loses 4 life unless
-- they sacrifice a nontoken creature of their choice" -- and Parun.TriggerSpec's
-- "CR 118.12a only the seats that did not pay lose the life" is where the
-- plural read is proved, on a board where one of three seats paid.
--
-- Not a target (nothing was chosen), so CR 608.2b has nothing to re-validate --
-- Resolve's legalSlot answers True for any slot that declares no target. `you`'s
-- "no card's targetSlots may name it" rule applies here too, under the same
-- sweep, and Parun.CardSpec's dataflow lint answers a read of it only for a mode
-- one of whose clauses states a gate. A loop over numbers with a gate binds
-- it for its own body alone (Parun.Types.ForEachNumber).
gatePlayers :: SlotName.SlotName
gatePlayers = SlotName.MkSlotName (Text.pack "thosePlayers")

-- CR 603.5: the reserved slot under which the players who TOOK a clause's
-- printed "may" are bound -- the word "they" in a sentence whose "may" is not
-- the resolving controller's. Jungle Wayfinder's "each player may search THEIR
-- library" is the producer; its search names this slot as its searcher.
--
-- Stamped by Parun.Engine.Resolve.exercises as the "may" is answered, which is
-- `gatePlayers` one question over -- and a separate name for that reason rather
-- than for tidiness: one clause may carry both a printed "may" and a CR 118.12
-- gate, and sharing the name would have the second answer overwrite the first.
--
-- SEVERAL players, and readable as several: PlayerRef.EachInSlot is the arm that
-- takes them all, where PlayerRef.InSlot reads one and so reads NOBODY out of a
-- slot holding two seats.
--
-- Not a target, so CR 608.2b re-validates nothing -- `gatePlayers`' posture, and
-- the same "no card's targetSlots may name it" sweep applies. Parun.CardSpec's
-- dataflow lint answers a read of it only for a mode one of whose clauses prints
-- a "may".
mayPlayers :: SlotName.SlotName
mayPlayers = SlotName.MkSlotName (Text.pack "thoseWhoMay")

-- CR 608.2d / 701.55d: the reserved slot under which the players who ANNOUNCED
-- a branch of an either-or are bound while that branch is performed -- the
-- words "that player" and "their choice" in a limb aimed at its chooser rather
-- than at the resolving controller. The Dalek Emperor's villainous "that player
-- sacrifices a creature of their choice" and The Pit's "each player creates
-- their choice of" a token are the producers.
--
-- Stamped by Parun.Engine.Resolve.chosenBranch, every seat that announced the
-- branch at once (CR 608.2e), and by villainousPass, one seat at a time (CR
-- 701.55d), so PlayerRef.EachInSlot reads it. It is `mayPlayers` one question
-- over, and a separate name for that reason: a limb may carry a printed "may" of
-- its own, and sharing the name would have the second answer overwrite the
-- first.
--
-- Not a target, so CR 608.2b re-validates nothing -- `gatePlayers`' posture, and
-- the same "no card's targetSlots may name it" sweep applies. Parun.CardSpec's
-- dataflow lint answers a read of it only for a mode one of whose clauses is
-- half of an either-or.
facingPlayers :: SlotName.SlotName
facingPlayers = SlotName.MkSlotName (Text.pack "thoseFacing")

-- CR 400.7e / CR 603.6c: the reserved slot under which a zone-change trigger's
-- ARRIVING incarnation is bound -- and, since turned-face-up triggers (CR 603.2)
-- took it, the slot for the object an event trigger's event NAMES more generally.
--
-- ONE slot for both directions of a zone change, because CR 400.7e is one rule
-- about whatever moved, not a rule about the ability's bearer:
--
--   * a DEPARTURE, where the mover is the bearer -- Endless Cockroaches.
--   * an ENTRY, where the mover is generally NOT the bearer -- Aether Flash.
--     Here `triggerSource` is the enchantment and this slot is the entrant, two
--     unrelated objects. The entrant may be gone by resolution (CR 608.2h),
--     which is why an effect reading this slot must tolerate a dead id.
--
-- For the departure direction it is a SECOND name for what one printed word
-- calls "it", and the two are not interchangeable, because CR 400.7 mints a
-- fresh id on every zone change:
--
--   * `triggerSource` is CR 113.7a's SOURCE, the permanent as it was on the
--     battlefield, read from CR 608.2h last known information by
--     Projection.viewWithLastKnown. Everything the ability says ABOUT itself.
--   * this slot is the CARD, wherever the move put it. Everything the ability
--     DOES to itself, because the other no longer exists to be moved.
--
-- A THIRD reader, and not a zone change at all: a CR 603.2 "whenever a permanent
-- is turned face up", whose subject Pine Walker untaps. CR 708.8 leaves one
-- permanent with one id there, so this slot and `triggerSource` name two
-- unrelated OBJECTS rather than two incarnations of one card -- the Aether Flash
-- shape above, not the Endless Cockroaches one. It is this slot and not a fresh
-- one because CR 400.7e's slot is the printed word "it", the thing the EVENT
-- names, and Parun.Engine.Resolve never learns which condition placed the ability
-- it is reading a slot for.
--
-- CR 122.1's counter placement is the same shape and the same slot -- Auntie
-- Ool, Cursewretch's "that creature" -- a marker going onto a permanent being no
-- zone change either. It differs from the face-up pair in one way: CR 704.5f can
-- have killed the subject before the CR 117.5 boundary, so the id here is dead
-- as often as a departure's is.
--
-- A FOURTH, and the one case where the id does not come off the triggering event
-- at all: CR 400.7f's "the new object that each Aura enchanting that permanent
-- became in its owner's graveyard", where the event is the HOST's death and this
-- slot is the bearer's own arrival, which CR 704.5m minted a pass later. Screams
-- from Within's "return this card" is the reader, and it is the Endless
-- Cockroaches shape once more -- two incarnations of one card -- so the same
-- slot rather than a fresh one. Parun.Engine.Event.Trigger.eventTriggers is what supplies
-- the id, off the batch.
--
-- Collapsing them either way is a silent wrong answer, not a type error:
-- binding only the source makes every such effect a no-op on a dead id, and
-- rebinding the source to the arrival redirects every viewWithLastKnown
-- quantity read onto the graveyard card's printed characteristics.
--
-- A SECOND writer, and the same notion of "it" from the other side: an ability
-- whose own effect performs the move binds the arrival here too, through
-- Effect.MoveToZone's CR 400.7 slot. Rule 310.12b's "exile it, then you may cast
-- it" is that shape (Parun.Engine.Battle.siegeDefeat), and the two writers cannot
-- collide -- eventBindings stamps this slot only for the conditions
-- Event.eventBindingSlots names, and a counter-removal condition is not one.
-- A THIRD writer: Parun.Engine.Resolve.Effect.runPreventionRider binds the
-- recipient of the prevented damage here, Vigor's "that creature", the event
-- a CR 615.5 rider follows naming it as a damage trigger's event does.
-- No CARD may bind it, which Parun.CardSpec's reservedBindings sweep enforces.
--
-- Stamped by Parun.Engine.Event.Binding.eventBindings alongside `triggerPlayer`, and not
-- a target -- same CR 608.2b posture as that slot, including the "no card's
-- targetSlots may name it" sweep and the eventBindingSlots check on reads. A
-- condition that binds it only SOMETIMES is accepted by that same lint through
-- Event.eventBindingSlotsSometimes: CR 400.7e withholds this slot when the
-- destination is hidden (CR 400.2), so the wider leaves-the-battlefield
-- condition binds it for a death and not for a bounce, and the rule's own answer
-- there is that the ability finds nothing. An object's trigger keeps it only
-- where it reads it (CR 609.7a, Event.Trigger.arrivalsIfRead).
--
-- ONE object usually, SEVERAL for a melded permanent leaving the battlefield:
-- CR 713.8c makes an effect that finds what it became find both cards. The
-- shape follows -- a recipient for one (setBecame), a group for several
-- (setBecameGroup) -- and Parun.Engine.Event.Binding.setArrivals is where the
-- choice is made and justified. CR 701.62a's "a card you put into your
-- graveyard this way" (Paranormal Analyst) is another plural: a CR 701.40f
-- refusal puts both looked-at cards there. A OneOrMore batch is the third (CR
-- 603.2c): Dunbarrow Revivalist's entrants, Hedge Shredder's milled lands, Rinoa,
-- Angel Wing's dead.
became :: SlotName.SlotName
became = SlotName.MkSlotName (Text.pack "became")

-- The card a zone change put into a HAND, the arrival CR 400.7e withholds from
-- `became` because a hand is hidden (CR 400.2). Bound for the digital effects
-- that reach it anyway -- Kithkin Brinefarer's "conjure a duplicate of that
-- card", Volatile Rift's "it perpetually gets +X/+0" -- so the paper rule on
-- `became` stands unchanged. Stamped by Parun.Engine.Event.Binding.eventBindings
-- for TriggerCondition.LeavesZone, and for a ZoneChangeR rider by
-- Parun.Engine.Resolve.Effect.runDamageRewriteEffect, whose replacement names
-- the card itself (Firestorm Phoenix's "that card"); reserved and not a
-- target, `became`'s posture.
handArrival :: SlotName.SlotName
handArrival = SlotName.MkSlotName (Text.pack "handArrival")

-- CR 603.2: the reserved slot under which the AMOUNT an event trigger's event
-- names is bound -- the printed words "that much". Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered, so the payload
-- reads an ordinary Quantity.InSlot rather than a "how much was prevented" or
-- "how much was gained" opcode.
--
-- ONE slot for every event that supplies a number, the way `became` is one slot
-- for both directions of a zone change, and for the same reason: the printed word
-- is the same word, and which rule produced the number is a fact about the
-- CONDITION rather than about the slot. The conditions that stamp it today:
--
--   * CR 615.13's prevention -- "put that many +1/+1 counters" on Selfless
--     Squire, "you gain that much life" on the same family's other cards.
--   * CR 119.9's life gain -- Sanguine Bond's "target opponent loses that much
--     life".
--   * Its mirror, a player losing life -- Exquisite Blood's "you gain that much
--     life".
--   * CR 510.2's combat damage to a player, in both its bearer-scoped and its
--     filtered form -- Questing Beast's "it deals that much damage to target
--     planeswalker that player controls", Shroofus Sproutsire's "create that many
--     1/1 green Saproling creature tokens".
--   * CR 120.3's damage to the bearer -- Coalhauler Swine's "it deals that much
--     damage to each player".
--   * CR 603.2c's batch of permanents dealing damage to a player, summed --
--     Quartzwood Crasher's "the amount of damage those creatures dealt".
--
-- No ability bears two conditions, so they can never collide on one object, and
-- Parun.Engine.Event.Binding.eventBindingSlots is what tells the card lint which of them
-- makes the slot available.
--
-- A NUMBER, where triggerPlayer and became are references, so this is the first
-- reserved slot read through Quantity rather than through a Ref. That is why
-- Parun.Engine.Quantity.evaluateFor's InSlot arm looks on the stack object, where
-- an amount an EFFECT bound mid-resolution lives too.
--
-- Read out of Parun.Types.Scratch.ambientAmounts too, and written there by
-- Parun.Engine.Resolve.Effect.runPreventionRider, which is CR 615.5's own channel: a
-- rider whose shielded recipient is a player has no object at all to be bound
-- on. Parun.Engine.Resolve.Effect.runDamageRewriteEffect writes it there likewise,
-- for one queued DamageRewrite.RunEffects entry's replaced damage. Nothing writes THIS name onto a
-- battlefield permanent, so the ambient read, coming last, shadows nothing.
--
-- Not a target (nothing was chosen), so the same CR 608.2b posture and the same
-- "no card's targetSlots may name it" sweep as `you`, `thatPlayer` and `became`.
-- Swept on the BINDING side too, which matters here more than for any of those
-- three: a card naming this one in an effect's bound SlotName -- Destroy's
-- count, MoveToZone's incarnation -- would write it to the resolving object,
-- over the event's amount. Parun.CardSpec's reservedBindings is that sweep.
eventAmount :: SlotName.SlotName
eventAmount = SlotName.MkSlotName (Text.pack "thatMuch")

-- CR 615.5 / 615.12: the reserved slot under which a prevention's rider reads
-- the damage the effect was applied to, prevented or not: "prevent that damage
-- and remove that many +1/+1 counters" (Polukranos, Unchained). `eventAmount`
-- beside it is what was "prevented this way", 0 of damage that can't be. Written
-- by Parun.Engine.Resolve.Effect.runPreventionRider alone, through
-- Parun.Types.Scratch.ambientAmounts; the same sweeps as `eventAmount`.
offeredDamage :: SlotName.SlotName
offeredDamage = SlotName.MkSlotName (Text.pack "thatDamage")

-- CR 706.2: the reserved slot under which a numbered roll's trigger binds the
-- total of the results the roll kept, Vexing Puzzlebox's "the result", beside
-- the highest of them under `eventAmount`
-- (docs/decisions/what-the-result-of-a-roll-of-several-dice-is.md); and under
-- which a CostComponent.RollDie payment binds its one result (Clay Golem). Not a
-- target: the same sweeps as eventAmount.
rollTotal :: SlotName.SlotName
rollTotal = SlotName.MkSlotName (Text.pack "thatResult")

-- CR 615.5 / 615.13 / 120.1: the reserved slot under which a prevention's
-- SOURCE is bound -- the object that would have dealt the damage, which
-- Deflecting Palm's and New Way Forward's "that source's controller" reads
-- through PlayerRef.HolderOfBound. Two writers, one per carrier, both off
-- the sources keying the prevention's `amounts`: a CR 615.13 trigger's is
-- Parun.Engine.Event.Binding.eventBindings, alongside `eventAmount`, binding
-- every source its Filter admits at once (Judgment of Alexander's "that
-- creature" over two attackers); a CR 615.5 rider's is
-- Parun.Engine.Resolve.Effect.runPreventionRider, binding one source per run.
--
-- Distinct from `triggerSource` (CR 113.7a), which names the ability's own
-- source: the bearer here is the card that shielded, and the object that would
-- have dealt the damage is somebody else's. Distinct from `triggerPlayer` for
-- the reason Parun.Types.PlayerRef.HolderOfBound gives: the printed sentence
-- names a player through an OBJECT, and CR 108.4's controller is read as the
-- payload runs rather than snapshotted as the damage was stopped.
--
-- ROUTINELY DEAD by the time a trigger's payload runs -- the source may have
-- been a spell that has since resolved (CR 609.7a admits one) -- which is
-- `blockingCreature`'s posture and the payload's problem: every read of it goes
-- through last known information, HolderOfBound's own
-- Projection.controllerWithLastKnown among them.
--
-- A CHARACTERISTIC of it reads its last known information through
-- Parun.Engine.Resolve.Slots.effectViewOf, like any slot's object -- Comeuppance's
-- "damage from a creature source", through ObjectRef.EachCardFromAmong.
--
-- Not a target (CR 115.10a; nothing was chosen), so the same CR 608.2b posture
-- and the same "no card's targetSlots may name it" sweep as `became`, and the
-- binding-side sweep `eventAmount` has.
preventedDamageSource :: SlotName.SlotName
preventedDamageSource = SlotName.MkSlotName (Text.pack "thatDamageSource")

-- CR 122.6 / 603.2: the reserved slot under which a counter trigger's event
-- binds the kinds of counter it moved and how many of each (Binding.kinds), a
-- batch's the sum of its members' (Parun.Engine.Event.Binding.batchBindings).
-- Aragorn, Company Leader's "those kinds of counters" reads the kinds through
-- Parun.Types.CounterKindsFrom.KindsBound; Captain Marvel, Apex Avenger's "the
-- same number and kind of counters" the tally through Effect.PutCountersFrom.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as eventAmount.
thoseKinds :: SlotName.SlotName
thoseKinds = SlotName.MkSlotName (Text.pack "thoseKinds")

-- CR 614.1c: the reserved slot under which a permanent records the permanents
-- sacrificed as it entered, by every as-enters sacrifice it has -- its own row
-- and devour's alike (CR 702.82a), so Wood Elemental's "the number of Forests
-- sacrificed as it entered" counts a Forest Jund's granted devour ate. A group
-- of DEPARTURES (CR 400.7), so its Scope.OverBound count reads each one's CR
-- 608.2h last known information:
-- data/scenarios/planechase/wood-elemental-under-jund-counts-a-devoured-forest-token-by-last-known-information.json
-- proves it. Stamped by Parun.Engine.Event's EntryRewrite.ActOnPermanents
-- arm on the entering permanent itself, which is where its static abilities
-- read it (Parun.Engine.SourceContext.staticContext): a trigger's slot objects
-- are its own, and Parun.AbilitySlotLintSpec's triggered lint rejects one
-- naming this slot: a trigger counting what it devoured reads `devoured`.
--
-- Stamped on the PERMANENT and not on the spell that made it: CR 400.7 mints a
-- new object on every zone change, so the record belongs to the incarnation
-- that entered, and one that has not entered counts nothing (CR 208.2a).
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as eventAmount.
sacrificedAsEntered :: SlotName.SlotName
sacrificedAsEntered = SlotName.MkSlotName (Text.pack "thatSacrificedAsEntered")

-- CR 702.82b: the reserved slot under which a permanent records the permanents
-- it devoured -- every one sacrificed to any devour instance it has (Jund's
-- granted devour beside a printed one), and no other as-enters sacrifice, which
-- `sacrificedAsEntered` holds. Stamped on the permanent like that record, kept
-- in CR 608.2h's (LastKnown.record), and carried onto each ability the
-- permanent triggers that reads it (Parun.Engine.Event.Trigger.bearerRecord):
-- Marrow Chomper's "each creature it devoured" counts it, Voracious Dragon's
-- "Goblins it devoured" counts its members' last known information by a
-- quality (data/scenarios/voracious-dragon-*). Its static abilities read it off
-- the permanent (Parun.Engine.SourceContext.staticContext): Hellkite
-- Hatchling's "if it devoured a creature" (data/scenarios/hellkite-hatchling-*).
-- Not a target: the same sweep as eventAmount.
devoured :: SlotName.SlotName
devoured = SlotName.MkSlotName (Text.pack "thatDevoured")

-- CR 702.82b: ONE devour instance's count, "devoured this way" -- what Thromok
-- the Insatiable's restated N reads, which counting `devoured` would
-- overstate under a second instance. Bound only in the context its own
-- multiplier is evaluated in (Parun.Engine.Event's ActOnPermanents arm),
-- never on an object. Not a target: the same sweep as eventAmount.
devouredThisWay :: SlotName.SlotName
devouredThisWay = SlotName.MkSlotName (Text.pack "thatManyDevouredThisWay")

-- CR 701.21a: the reserved slot under which the permanent a COST payment
-- sacrificed is bound -- "the sacrificed creature" in Jarad, Golgari Lich Lord's
-- "each opponent loses life equal to the sacrificed creature's power". Stamped
-- by Parun.Engine.Activate as the activation's payment returns (CR 601.2h at the
-- position CR 602.2b gives it), which is why the ability object holds it and its
-- source permanent does not. Parun.Engine.Cast stamps a SPELL's payment onto the
-- spell the same way, which is how Fling's "the sacrificed creature's power"
-- reads it off its own additional cost -- proved by Parun.CostSpec's "CR 601.2h a
-- creature sacrificed to pay a cast's additional cost is still readable when the
-- spell resolves". A CR 118.12 cost paid AS a spell or ability resolves is
-- folded onto the resolving object (Parun.Engine.Resolve.Common.foldPaid), which
-- is Feed the Pack's "the sacrificed creature's toughness". An as-enters
-- sacrifice binds it for the size it sets alone (Dracoplasm), in the context
-- that size is evaluated in and never on the permanent, so another as-enters
-- sacrifice's creatures are not counted.
--
-- The permanent is in a graveyard by the time the ability resolves, so every
-- read of it is CR 608.2h's last known information; Parun.Engine.Resolve.Slots.effectViewOf
-- is what licenses that for this slot.
--
-- Not needed for "sacrifice this": CR 113.7's `triggerSource` already names that
-- permanent, and Projection.viewWithLastKnown answers a gone SOURCE by rule
-- 608.2h without any of this.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedAsEntered above.
sacrificedPermanent :: SlotName.SlotName
sacrificedPermanent = SlotName.MkSlotName (Text.pack "thatSacrificedPermanent")

-- CR 601.2h: the reserved slot naming what a cost sacrificed that isn't its
-- text's "the sacrificed creature", sacrificedPermanent: what "sacrifice this"
-- took, the Food a forage did (CR 701.61a), and what a part another effect's
-- cost lent did (Parun.Engine.Cost.payKeeping). Read only by
-- Game.activationPaidFor. Not a target (CR 115.10a), and in the sweeps
-- sacrificedPermanent is in. Nor a CR 609.7a referent:
-- Parun.Engine.Resolve.Common.referentsOfBindings drops it.
sacrificedBeside :: SlotName.SlotName
sacrificedBeside = SlotName.MkSlotName (Text.pack "thatPermanentSacrificedBeside")

-- CR 702.132a: the reserved slot under which a SpellCast trigger binds the
-- player other than its caster who spent mana to cast the spell -- Yume,
-- Chronicler of Valor's "that player". Unbound where nobody else spent any.
-- One player, assist choosing one, and beside `triggerPlayer`, the caster. Not a
-- target (CR 115.10a).
assistingPlayer :: SlotName.SlotName
assistingPlayer = SlotName.MkSlotName (Text.pack "thatAssistingPlayer")

-- Bind the player who helped pay under assistingPlayer; nothing where none did.
setAssistingPlayer :: Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAssistingPlayer = maybe id (Map.insert assistingPlayer . toPlayer)

-- CR 119.4: the reserved slot under which a payment binds how much life it
-- paid, as payLife settled it, and an AbilityActivated trigger the life paid
-- for its ability (Verrak, Warped Sengir). Unbound where that is none
-- (docs/decisions/whether-paying-0-life-is-life-paid-to-activate-an-ability.md).
-- Not a target (CR 115.10a), and in the sweeps removedCounters is in.
lifePaid :: SlotName.SlotName
lifePaid = SlotName.MkSlotName (Text.pack "thatMuchLifePaid")

-- Bind `paid` under lifePaid; nothing where no life was paid.
setLifePaid :: Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setLifePaid paid
  | paid == 0 = id
  | otherwise = Map.insert lifePaid (toAmount paid)

-- Bind the permanents a cost sacrificed under sacrificedPermanent; nothing
-- where it sacrificed none.
setSacrificed :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setSacrificed oids
  | Set.null oids = id
  | otherwise = Map.union (paidObjects sacrificedPermanent (Set.map Recipient.ToObject oids))

-- CR 702.119a / 702.119c: the reserved slot under which Parun.Engine.Cast binds
-- the permanent sacrificed for the spell's emerge cost (Cost.emergeVictim) --
-- Adipose Offspring's "the sacrificed creature's toughness". Apart from
-- sacrificedPermanent, which names every permanent the spell's own costs
-- sacrificed. Kept by the permanent the spell becomes (paidCostRecord), and
-- copied with the rest of the bindings by a copy of the spell (CR 707.10).
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
emergeSacrifice :: SlotName.SlotName
emergeSacrifice = SlotName.MkSlotName (Text.pack "thatEmergeSacrifice")

-- CR 601.2h: the reserved slot under which the permanents a COST payment
-- returned to hand are bound -- what CR 702.49c's "the creature that was
-- returned to its owner's hand" names. sacrificedPermanent's route and its
-- posture: the permanent is a new object in a hand by the time the ability
-- resolves (CR 400.7), so every read is CR 608.2h's last known information.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
returnedPermanent :: SlotName.SlotName
returnedPermanent = SlotName.MkSlotName (Text.pack "thatReturnedPermanent")

-- CR 601.2h: the reserved slot under which the permanents a COST payment
-- exiled are bound -- Food Chain's "the exiled creature". returnedPermanent's
-- posture: the ids as they were BEFORE the move, so every read is CR 608.2h's
-- last known information of the permanent. The card in exile is exiledCard's.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
exiledPermanent :: SlotName.SlotName
exiledPermanent = SlotName.MkSlotName (Text.pack "thatExiledPermanent")

-- CR 601.2h: the reserved slot under which the card a COST payment exiled the
-- object the cost is on is bound -- what CR 702.167a's "Return this card to the
-- battlefield" names after craft's "Exile this permanent".
-- sacrificedPermanent's route: Parun.Engine.Activate folds the payment's bound
-- slots onto the ability object, and Parun.Engine.Cast onto the spell (Corpse
-- Explosion's "the exiled card's power"), so the later clause reads it like any
-- other slot.
--
-- The EXILE incarnation rather than the id the object had before the move, which
-- is the other way round from sacrificedPermanent: CR 400.7 makes the exiled
-- card a new object, and it is that object the printed sentence goes on to move,
-- so a plain read is CURRENT information (CR 608.2h's first clause) and
-- Parun.Engine.Resolve.Slots.effectViewOf needs no arm. "The exiled card's
-- power" is the card as it last was in the graveyard, read through
-- BoundReading.BeforeMove instead (Corpse Explosion's 2022-04-29 ruling;
-- corpse-explosion-reads-lhurgoyf-s-power-as-it-last-was-in-the-graveyard).
--
-- Bound by Parun.Engine.Cost.payComponent's MoveThisFrom arm's exile, the
-- component that exiles the object the cost is on, and by its
-- MoveCardsFromGraveyard, MoveCardsFromHand, MoveTopOfLibrary and
-- ExilePermanents arms' exiles (CR 400.7j) -- Lamplight Phoenix's "exile it"
-- names the card its dies trigger's `became` found, Jhoira of the Ghitu's "the
-- exiled card" the one from hand, Phyrexian Devourer's the one from the library,
-- Primordial Mist's "that card" the permanent's. A cost holding several binds
-- them all (The Book of Vile Darkness's "the exiled cards"); Say Its Name does
-- and reads none. Left UNBOUND where nothing arrived in exile -- a replacement
-- effect may have sent the object elsewhere, and a slot naming the object that
-- did not arrive would be read as CR 608.2h information the rules never granted.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
exiledCard :: SlotName.SlotName
exiledCard = SlotName.MkSlotName (Text.pack "thatExiledCard")

-- CR 702.167c: the reserved slot under which a CostComponent.ExileMaterials
-- payment binds the materials' EXILE incarnations, exiledCard's reason. Folded
-- onto the craft ability by Parun.Engine.Activate, and read by
-- Parun.Engine.Resolve.Arms.Zones's MoveToZone arm, which links each card still in
-- exile to the permanent that ability returns (GameState.exiledWith).
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
craftMaterials :: SlotName.SlotName
craftMaterials = SlotName.MkSlotName (Text.pack "thoseCraftMaterials")

-- CR 601.2h: the reserved slot under which a CostComponent.ExileCardsTotalling
-- payment binds the cards' EXILE incarnations, craftMaterials' reason -- Baron
-- Helmut Zemo's "copy those exiled cards". Folded onto the ability by
-- Parun.Engine.Activate, or by Parun.Engine.Resolve.Common.foldPaid for a CR
-- 118.12 cost (Winter, Cynical Opportunist), as every payment's slots are.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
totalledExiles :: SlotName.SlotName
totalledExiles = SlotName.MkSlotName (Text.pack "thoseExiledCards")

-- CR 702.167c: the ExileLink.ability a craft material's link carries, so "the
-- exiled cards used to craft it" reads those cards alone and not what the
-- permanent's other abilities exile (CR 607.2a). Reserved, as the slot names
-- above are.
craftLink :: AbilityName.AbilityName
craftLink = AbilityName.MkAbilityName (Text.pack "thoseCraftMaterials")

-- CR 607.2b / 614.14: the ExileLink.ability an as-enters exile's link carries
-- (Parun.Engine.Event's EntryRewrite.ExileFromGraveyard arm), so "target
-- creature card exiled with it" reads the cards that replacement exiled and not
-- what the permanent's other abilities exile (CR 607.1's "and not by any other
-- ability"). Reserved, as craftLink is.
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

-- The object acquiredFrom drew this name from, if it did: the last to lend the
-- ability.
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
-- undone: its own name, or Nothing for an unnamed one.
asWritten :: Maybe AbilityName.AbilityName -> Maybe AbilityName.AbilityName
asWritten name = case name of
  Just n | isAcquired n -> case Text.Extra.breakOn (Text.pack "/") (AbilityName.unwrap n) of
    (_, rest) | Text.null rest -> Nothing
    (_, rest) -> Just (AbilityName.MkAbilityName (Text.drop 1 rest))
  _ -> name

-- | CR 607.5: the ability a name stated inside the ability `reader` means. A
-- reader acquired from a lending card means that card's ability of the name,
-- as acquired beside it (acquiredFrom); any other reader the name as
-- written. Synthetic Split Reliquary's "the cards exiled with warden" and
-- Gliding Licid's "loses this ability" are the readers, the second only for
-- its own object (Parun.Engine.Resolve.Arms.Damage's ModifyTarget).
-- data/scenarios/myr-welder-ignores-what-its-acquired-warden-exiled.json is
-- the proof.
nameAsRead :: Maybe AbilityName.AbilityName -> AbilityName.AbilityName -> AbilityName.AbilityName
nameAsRead reader name = maybe name (\x -> qualified x name) (pairOf reader)

-- | CR 603.7 / 613.1f: the delayed abilities a name stated inside the ability
-- `reader` can mean, out of those its source declares. A reader acquired from
-- a lending card means that card's, which Projection's GainCardAbilities arm
-- files beside it under acquiredFrom's name, ahead of the holder's own of
-- the same name; any other reader the declarations as they stand.
-- data/scenarios/koh-the-face-stealer-arms-the-delayed-trigger-of-the-chosen-card.json
-- is the proof. The precedence is a regression fence: no board in the suite
-- has a holder and its lending card declare one name.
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
-- `acquisition` means it. THE one membership test every reader of
-- GameState.exiledWith goes through (Parun.Engine.Game.linkedPile).
--
-- Only a link filed under the reader's own acquisition: a pair a copy effect
-- brought is linked to no ability the object had before (CR 607.5).
--
-- OfCreator reads creatorLink alone, the view linkAsSeenBy gives a token or
-- an emblem of what its creator exiled, under the acquisition it entered with
-- (CR 607.5), never an acquired ability's: the source's other abilities,
-- copied or not, are linked to none of it, nor that pile to what they exiled
-- (CR 607.1).
-- data/scenarios/hofri-ghostforge-s-crab-spirit-keeps-the-crab-card-apart-from-the-exiled-land.json
-- is the proof.
--
-- OwnAbilities is every exiling ability paired with the reader: a reader
-- acquired from a lending card (isAcquired) is linked only to the
-- abilities acquired from that card; every other reader -- printed, or
-- "printed" by CR 607.1a's grant -- only to exiling abilities that were not
-- acquired that way. OfAbility names one exiling ability as the reader means
-- it (nameAsRead); AsItEntered and CraftMaterials the reserved ones under
-- entryExileLink and craftLink.
isLinkedExile :: Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> ExileLink.ExileLink -> Bool
isLinkedExile reader acquisition pile src link =
  ExileLink.source link == src && ExileLink.acquisition link == acquisition && case pile of
    -- creatorLink marks a token's or an emblem's view (linkAsSeenBy), which
    -- OfCreator alone reads.
    ExiledPile.OwnAbilities -> pairOf (ExileLink.ability link) == pairOf reader && ExileLink.ability link /= Just creatorLink
    -- CR 607.2d: the card of that pile Event.chooseQuality last marked.
    ExiledPile.LastChosen -> ExileLink.chosen link && pairOf (ExileLink.ability link) == pairOf reader
    ExiledPile.OfAbility name -> ExileLink.ability link == Just (nameAsRead reader name)
    ExiledPile.AsItEntered -> ExileLink.ability link == Just entryExileLink
    ExiledPile.CraftMaterials -> ExileLink.ability link == Just craftLink
    ExiledPile.OfCreator -> ExileLink.ability link == Just creatorLink && Maybe.isNothing (pairOf reader)
    -- CR 607.2n links by name, not by object: Game.linkedPile reads that pile
    -- off GameState.exiledBeforeGame, and no ExileLink is filed for it.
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

-- | CR 607.1a / 707.9a: the name an activated ability a copy effect's
-- exception let `holder` keep ("and has this ability") carries, drawn from the
-- holder's id and, for a named one, its own name, so it reads under the
-- holder's own acquisition (Parun.Engine.Game.acquisitionFor) and a second
-- instance the copy brought does not. Reserved, as craftLink is.
-- CR 607.1a: the kept ability counts as printed on the holder, so CR 607.2b's pair
-- holds; CR 607.5 gives a second instance the copy brought only its own pair.
-- Volatile Chimera's 2016-08-23 ruling is the neighbouring case (CR 607.2n).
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

-- CR 400.7j: the reserved slot under which the cards a DiscardThis or
-- DiscardCards COST payment discarded are bound, as the objects they became in
-- the graveyard -- Calim, Djinn Emperor's "return this card from your graveyard
-- to the battlefield tapped" after "Discard this card", Necromancer's Stockpile's "the
-- discarded card". exiledCard's route and posture: the new incarnation, so every
-- read is CURRENT information, and unbound where the card did not arrive in a
-- public zone.
--
-- Carried onto the permanent a spell becomes by paidCostRecord (CR 400.7d), where
-- its entry replacement reads it: Dralnu's Pet's "the discarded card's mana value".
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
discardedCard :: SlotName.SlotName
discardedCard = SlotName.MkSlotName (Text.pack "thatDiscardedCard")

-- CR 400.7j: the reserved slot under which the card a PutExiledIntoGraveyard
-- COST payment put into a graveyard is bound, as the object it became there --
-- Jester's Scepter's "that card". discardedCard's route and posture.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
graveyardedCard :: SlotName.SlotName
graveyardedCard = SlotName.MkSlotName (Text.pack "thatGraveyardedCard")

-- CR 701.17c: the reserved slot under which the cards a MoveTopOfLibrary COST
-- payment milled are bound, as the objects they became in the graveyard --
-- Charmed Pendant's "the milled card". discardedCard's route and posture.
--
-- Not a target, so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as sacrificedPermanent above.
milledCard :: SlotName.SlotName
milledCard = SlotName.MkSlotName (Text.pack "thatMilledCard")

-- CR 601.2f: the reserved slot under which the permanents a COST payment TAPPED
-- are bound -- "the tapped creature" in Unerring Sling's "deals damage equal to
-- the tapped creature's power". Stamped by Parun.Engine.Activate off the payment
-- CR 601.2h makes, sacrificedPermanent's route exactly. Parun.Engine.Cast stamps a
-- spell's payment the same way, so the slot is readable on either carrier; no
-- printing puts this component on a spell's additional cost, so nothing reads it
-- there.
--
-- Unlike sacrificedPermanent, the permanent is still on the battlefield when the
-- ability resolves -- CR 601.2h taps it, and tapping is not a zone change -- so
-- CR 608.2h's first clause applies and every read is CURRENT information.
-- Parun.Engine.Resolve.Slots.effectViewOf needs no arm for this slot; the ordinary
-- Projection.viewWithLastKnown road answers it.
--
-- Not needed for {T}: CR 107.5 taps the SOURCE, which CR 113.7's `triggerSource`
-- already names.
--
-- CostComponent.TapForTotalPower is deliberately NOT bound here. Its chosen set
-- answers a different question -- CR 702.122a's crewing creatures -- and merging
-- the two into one name would make Binding.onlyOne answer Nothing on a cost
-- carrying both components, which data/cards/synthetic-crewed-battery.json
-- prints. That set is `tappedForTotalPower` below.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as sacrificedPermanent above.
tappedPermanent :: SlotName.SlotName
tappedPermanent = SlotName.MkSlotName (Text.pack "thatTappedPermanent")

-- CR 113.7 / 602.2 / 201.5a: in the cost, an effect or a clause's condition of
-- an ability a static ability or a copy effect's exception (CR 707.9a,
-- Parun.Engine.Replacement.boundToGranter) grants, the object granting it, where
-- IsSource is the receiver -- Fishing Pole's "Tap Fishing Pole", Trusty
-- Boomerang's "Return Trusty Boomerang", Archery Training's "the number of
-- arrow counters on Archery Training". Parun.Engine.Projection's GainAbility
-- arm bakes it into the granter's id, so two Poles grant two abilities, each
-- naming its own. An ability reading it by slot is named for its granter there
-- too, and setGranter binds it as the ability is activated or put on the stack.
grantingPermanent :: SlotName.SlotName
grantingPermanent = SlotName.MkSlotName (Text.pack "thatGrantingPermanent")

-- CR 701.26b: the permanent that became untapped, stamped for a
-- TriggerCondition.BecomesTapState watching that direction -- Mesmeric Orb's
-- "that permanent's controller" -- or untapped to pay a
-- CostComponent.TapPermanents, Benthic Explorers' "that land".
-- tappedPermanent's posture.
untappedPermanent :: SlotName.SlotName
untappedPermanent = SlotName.MkSlotName (Text.pack "thatUntappedPermanent")

-- The slot naming the permanent that became tapped or untapped (CR 701.26).
tapStatePermanent :: TapState.TapState -> SlotName.SlotName
tapStatePermanent status = case status of
  TapState.Tapped -> tappedPermanent
  TapState.Untapped -> untappedPermanent

-- CR 707.9g: the object a CR 707.5 entry copied, bound for the triggered ability
-- linked to that replacement -- Wall of Stolen Identity's "the copied
-- creature". Stamped by Parun.Engine.Event.Copy.becomeCopyAs as it arms the ability,
-- and framed there for a clause's CR 707.9 condition too (Undercover
-- Operative's "that creature") and, by Parun.Engine.Event.Core, for its counters'
-- amounts (The Mimeoplasm's "the other card"). Not a target, so the same "no card's
-- targetSlots may name it" sweep as tappedPermanent above.
copiedObject :: SlotName.SlotName
copiedObject = SlotName.MkSlotName (Text.pack "thatCopiedObject")

-- CR 601.2f again, for the OTHER tapping component: the permanents a
-- CostComponent.TapForTotalPower payment tapped. Stamped by Parun.Engine.Activate
-- off the payment CR 601.2h makes, tappedPermanent's route exactly.
--
-- Its own name rather than tappedPermanent's, for the reason that slot gives: a
-- cost carrying both components (data/cards/synthetic-crewed-battery.json) would
-- otherwise answer Binding.onlyOne Nothing for either question.
--
-- CR 702.122b and CR 702.171c are what read it: a creature "crews a Vehicle" or
-- "saddles" a Mount when it is tapped to pay that ability's cost, and
-- Parun.Engine.Activate puts this set on GameEvent.Crewed or GameEvent.Saddled as
-- the payment completes so that Gearshift Ace's "whenever this creature crews a
-- Vehicle" can find itself in it. The component is not those two keywords' alone,
-- so the slot is named for the component; on any other cost nothing reads it.
-- CR 702.122c's look-back reads that same event rather than this slot
-- (Parun.Engine.Count.actedOnThisTurn), the relation outliving the payment.
--
-- SET-VALUED and read as a set: CR 702.122a's "any number" is a set by
-- construction, so a reader taking Binding.onlyOne of it would go quiet on every
-- crew paid by more than one creature.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as tappedPermanent above.
tappedForTotalPower :: SlotName.SlotName
tappedForTotalPower = SlotName.MkSlotName (Text.pack "thatTappedForTotalPower")

-- CR 702.51c: the reserved slot under which the creatures that convoked a spell
-- are bound, off the substitutes its payment made (Parun.Engine.Cast) --
-- Everything Comes to Dust's "a creature that convoked this spell". An ordinary
-- slot, so each reads as it exists or last existed (CR 608.2h), and a copy of
-- the spell names the original's (CR 707.10), where Filter.ConvokedSourceThisTurn
-- asks only the permanents still there.
--
-- Bound only on a spell whose text reads it, arrivalsIfRead's reason: unread,
-- the convokers would be sources the spell refers to (CR 609.7a).
--
-- Not a target (CR 115.10a), so the same "no card's targetSlots may name it"
-- sweep as tappedPermanent above.
convokers :: SlotName.SlotName
convokers = SlotName.MkSlotName (Text.pack "thoseThatConvokedIt")

-- CR 601.2h, for the component that CHOOSES a card and moves nothing:
-- the cards a CostComponent.RevealCardsFromHand payment revealed -- "the revealed
-- card" in Living Destiny's "you gain life equal to the revealed card's mana
-- value". Stamped by Parun.Engine.Cast off the payment CR 601.2h makes, which is
-- sacrificedPermanent's route on the CASTING side rather than the activating one.
--
-- The card is still in the payer's hand when the spell resolves -- CR 701.20b
-- moves nothing, and CR 701.20a keeps it revealed until the spell leaves the
-- stack -- so CR 608.2h's last-known clause is never reached: the card neither
-- left the zone it was expected in nor was moved out of a public one. Every read
-- is CURRENT information, tappedPermanent's posture rather than
-- sacrificedPermanent's, and Parun.Engine.Resolve.Slots.effectViewOf needs no arm.
--
-- Every card the payment revealed; Living Destiny reveals one, so Binding.onlyOne
-- answers its read.
--
-- Carried onto the permanent the spell becomes by paidCostRecord (CR 400.7d),
-- where only Quantity.WasBound reads it: Orator of Ojutai's "if you revealed a
-- Dragon card".
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as the slots above.
revealedCard :: SlotName.SlotName
revealedCard = SlotName.MkSlotName (Text.pack "thatRevealedCard")

-- CR 607.2h: the reserved slot under which Parun.Engine.Event.Binding.eventBindings
-- binds "that card" -- the card a TriggerCondition.RevealedThisWay trigger's
-- linked static revealed (God-Eternal Kefnet). Not revealedCard, which the
-- permanent's cast-time record carries onto every ability it triggers (CR
-- 400.7d): a permanent cast for a reveal that becomes a Kefnet copy keeps both.
-- That card CAN leave the hand before the trigger resolves, and
-- Parun.Engine.Resolve.Common.castableCopy then reads its last known
-- information (CR 608.2h).
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no card's
-- targetSlots may name it" sweep as the slots above.
revealedThisWay :: SlotName.SlotName
revealedThisWay = SlotName.MkSlotName (Text.pack "thatCardRevealedThisWay")

-- CR 701.4a: the reserved slot under which the objects a CostComponent.Behold
-- payment beheld are bound -- what CR 701.4b's "if a [quality] was beheld" asks
-- after (Osseous Exhale). revealedCard's route exactly: Parun.Engine.Cast folds
-- the payment's bound slots onto the spell, and no printing puts this component
-- on an activation cost.
--
-- Read by Quantity.WasBound and by nothing else, which is what rule 701.4b asks
-- for: the phrase is about whether the action was taken, not about the object,
-- so the reader must not go back to the board for the quality it had. That is
-- also why the binding spans both of rule 701.4a's zones without a reader
-- needing to know which one it came out of.
--
-- One object per behold, so a cost beholding three binds three (Kindle the
-- Inner Flame); WasBound asks only whether the slot is bound.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
-- CR 601.2b: the reserved slot under which Parun.Engine.Activate binds the
-- card its activator chose as X would be announced, where that choice defines
-- X (DefinedX.choice) -- Caller of the Untamed's "that card", read by the
-- defined X and by the effect alike.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
definingCard :: SlotName.SlotName
definingCard = SlotName.MkSlotName (Text.pack "thatDefiningCard")

-- CR 601.2d / 602.2b: the reserved slot under which Parun.Engine.Activate binds
-- the permanent its activator chose to unattach for the cost, where a target
-- slot divides a number read off it (Parun.Engine.Cost.unattachChoices) --
-- Captain America, First Avenger's "that Equipment's mana value".
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
unattachedPermanent :: SlotName.SlotName
unattachedPermanent = SlotName.MkSlotName (Text.pack "thatUnattachedPermanent")

beheldObject :: SlotName.SlotName
beheldObject = SlotName.MkSlotName (Text.pack "thatBeheldObject")

-- CR 701.59a: the reserved slot under which the cards a
-- CostComponent.CollectEvidence payment exiled are bound -- what CR 701.59c's
-- linked "if evidence was collected" asks after, through Quantity.WasBound.
-- beheldObject's route onto a spell, and carried onto the permanent the spell
-- becomes by paidCostRecord below.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above. Nor a CR 609.7a
-- referent: Parun.Engine.Resolve.Common.referentsOfBindings drops it.
collectedEvidence :: SlotName.SlotName
collectedEvidence = SlotName.MkSlotName (Text.pack "thatCollectedEvidence")

-- CR 701.67a: the reserved slot under which a CostComponent.Waterbend payment
-- binds the waterbend cost's amount -- what "if this spell's additional cost
-- was paid" asks after through Quantity.WasBound (Spirit Water Revival), and
-- carried onto the permanent by paidCostRecord below (Katara, Seeking
-- Revenge). An AMOUNT, since rule 701.67a's payment may tap nothing.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
waterbendCost :: SlotName.SlotName
waterbendCost = SlotName.MkSlotName (Text.pack "thatWaterbendCost")

-- CR 701.68a: the reserved slot under which a CostComponent.Blight payment
-- binds the N it blighted -- what "if this spell's additional cost was paid"
-- asks after through Quantity.WasBound (Cinder Strike), waterbendCost's shape.
-- An AMOUNT and not the blighted creature: the phrase asks whether the cost was
-- paid, and a creature the counter killed is still a cost paid.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
blightCost :: SlotName.SlotName
blightCost = SlotName.MkSlotName (Text.pack "thatBlightCost")

-- CR 118.9 / 601.2b: the reserved slot under which Parun.Engine.Cast binds,
-- as an amount, the index of the PRINTED alternative cost a spell was cast for
-- (CandidateCost.printedAlternative) -- what "if the {1}{B} cost was paid" asks
-- after through Quantity.WasBound (Baleful Mastery). Unbound for a spell cast
-- for any other cost, a granted alternative or "without paying its mana cost"
-- included. Copied with the rest of the bindings by a copy of the spell (CR
-- 707.10).
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
printedAlternativeCost :: SlotName.SlotName
printedAlternativeCost = SlotName.MkSlotName (Text.pack "thatAlternativeCost")

-- CR 118.8b / 601.2b: the reserved slot under which Parun.Engine.Cast binds,
-- as an amount, how many times the face's printed optional cost at this index
-- into CastingCosts.optionalCosts was paid -- what Taste of Paradise's "for each
-- additional {1}{G} you paid" and Undergrowth's "if this spell's additional cost
-- was paid" read. Bound, zero included, for every cast of a face printing one,
-- and copied with the rest of the bindings by a copy of the spell (CR 707.10).
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
optionalCostPaid :: Natural.Natural -> SlotName.SlotName
optionalCostPaid index = SlotName.MkSlotName (Text.pack ("thatOptionalCost" <> show (index + 1)))

-- CR 118.8 / 601.2b / 607.2i: the reserved slot under which Parun.Engine.Cast
-- binds, as an amount, the index of the option chosen for the face's printed
-- cost choice at this index into CastingCosts.additionalCostChoices -- what Lethal
-- Throwdown's "if the modified creature was sacrificed" reads, the choice and
-- not the creature deciding it. Bound for every cast of a face printing one,
-- and copied with the rest of the bindings by a copy of the spell (CR 707.10).
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
additionalCostChosen :: Natural.Natural -> SlotName.SlotName
additionalCostChosen index = SlotName.MkSlotName (Text.pack ("thatAdditionalCostChoice" <> show (index + 1)))

-- CR 118.1 / 601.2h: the reserved slot under which a
-- CostComponent.RemoveCounters payment binds HOW MANY counters it took
-- off -- Ooze Flux's "the number of +1\/+1 counters removed this way", which
-- the payer settles while paying (CounterSpread.FromAmongAtLeast), so it can be
-- read off nothing but the payment. An amount and nothing else, folded onto the
-- ability by Parun.Engine.Activate as every payment's slots are.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
removedCounters :: SlotName.SlotName
removedCounters = SlotName.MkSlotName (Text.pack "thatManyCountersRemoved")

-- CR 606.4 / 606.5: the reserved slot under which a loyalty ability's payment
-- binds how many loyalty counters it removed -- the combined cost actually paid,
-- not the printed one (Way of the Mind Sculptor). Folded onto the ability by
-- Parun.Engine.Activate, removedCounters' road; not a target either.
loyaltyRemoved :: SlotName.SlotName
loyaltyRemoved = SlotName.MkSlotName (Text.pack "thatManyLoyaltyRemoved")

-- CR 400.7d: the part of a spell's binding environment the permanent it
-- becomes keeps -- "information about the spell ... including what costs were
-- paid to cast that spell". Parun.Engine.Event.Core.changeZoneAttaching writes it
-- onto the permanent, and Parun.Engine.Event.Trigger stamps
-- triggeredRecord below onto every ability that permanent triggers.
-- Vitu-Ghazi Inspector is the reader.
--
-- collectedEvidence, waterbendCost (Katara, Seeking Revenge), revealedCard
-- (Orator of Ojutai, Scaleguard Sentinels), and returnedPermanent and
-- discardedCard, which a permanent's own entry replacement reads through
-- Parun.Engine.Replacement.collect (Scarlet Spider, Ben Reilly; Dralnu's Pet's
-- kicker): beheldObject
-- is the other slot a cost binds for a later "if" to read, and Scryfall
-- `o:beheld -t:instant -t:sorcery`, 2026-09-25, returns no permanent that reads
-- it. A permanent printing "if a [quality] was beheld" would want it here.
-- emergeSacrifice is Adipose Offspring's.
paidCostRecord :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
paidCostRecord bindings = Map.restrictKeys bindings paidCostRecordSlots

-- The slots paidCostRecord keeps.
paidCostRecordSlots :: Set.Set SlotName.SlotName
paidCostRecordSlots = Set.fromList [collectedEvidence, waterbendCost, revealedCard, returnedPermanent, discardedCard, emergeSacrifice]

-- CR 608.2h: what of a permanent's bindings its last known information keeps
-- (LastKnown.record) for an ability it triggers: its cost record, and what it
-- devoured (CR 702.82b).
permanentRecord :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
permanentRecord bindings = Map.restrictKeys bindings (Set.insert devoured paidCostRecordSlots)

-- CR 400.7d / 609.7a: what of permanentRecord an ability the permanent TRIGGERS
-- carries, given the slots the ability reads. emergeSacrifice and devoured only
-- where it reads them: bound unread, they would be sources the ability refers
-- to (cr-609-7a-an-emerged-permanents-trigger-does-not-refer-to-the-creature-sacrificed).
-- Not returnedPermanent: only the entry replacement reads it, and an
-- ability on the stack holding it would refer to the returned creature, which
-- no triggered text names. Parun.ScenarioSpec's "CR 609.7a a web-slung
-- permanent's trigger does not refer to the creature returned for its cost"
-- proves it. Not discardedCard either, for the same reason: only Dralnu's Pet's
-- entry replacement reads it.
triggeredRecord :: Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
triggeredRecord reads_ bindings =
  Map.withoutKeys
    (permanentRecord bindings)
    (Set.union (Set.fromList [returnedPermanent, discardedCard]) (Set.difference (Set.fromList [emergeSacrifice, devoured]) reads_))

-- CR 702.122b / 702.171c: the reserved slot under which the VEHICLE a creature
-- just crewed, or the MOUNT it just saddled, is bound -- the "that Vehicle" in
-- Gearshift Ace's "whenever this creature crews a Vehicle, that Vehicle gains
-- first strike until end of turn", and Canyon Vaulter's "that Mount or
-- Vehicle". Stamped by Parun.Engine.Event.Binding.eventBindings as the trigger
-- is gathered, manaSource's route rather than a payment's.
--
-- Not `triggerSource` (CR 113.7): the bearer is the CREWER and the Vehicle is the
-- other side of rule 702.122c's relation (the saddler and the Mount likewise),
-- which is exactly the pair the crewer-side wording keeps apart.
--
-- Every read is CURRENT information (CR 608.2h's first clause), tappedPermanent's
-- reason: the Vehicle is on the battlefield when it is crewed, and a
-- Vehicle that has left by the time the trigger resolves is one this effect
-- modifies nothing of. Parun.Engine.Resolve.Slots.effectViewOf needs no arm.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
crewedOrSaddled :: SlotName.SlotName
crewedOrSaddled = SlotName.MkSlotName (Text.pack "thatCrewedOrSaddled")

-- CR 702.122e's rider: the reserved slot under which the creatures that paid
-- THAT crew activation's cost are bound -- Mighty Servant of Leuk-o's "if it was
-- crewed by exactly two creatures", which is an intervening "if" and so must
-- mean only the crewers of the activation that caused the trigger. Stamped by
-- Parun.Engine.Event.Binding.eventBindings off GameEvent.BecameCrewed, which
-- Parun.Engine.Resolve carries the set on for exactly this reason.
--
-- Not `tappedForTotalPower` above, though the two hold the same ids: that slot
-- is the PAYMENT's, folded onto the ability object and gone with it (CR 608.2n),
-- while this one rides the trigger onto the stack. Rule 702.122e's rider is
-- about which activation, so a Vehicle crewed twice in a turn has two triggers
-- and each reads its own set here.
--
-- SET-VALUED for tappedForTotalPower's reason and bound as a GROUP
-- (Binding.objects) rather than as recipients: rule 702.122a's "any number" is a
-- set, and these are named, never targeted (CR 115.10a). The set carries no
-- order the game gives it, so nothing may read it positionally; the only reader
-- in the pool counts it.
crewers :: SlotName.SlotName
crewers = SlotName.MkSlotName (Text.pack "thoseThatCrewedIt")

-- CR 106.12a: the reserved slot under which the permanent that was TAPPED FOR
-- MANA is bound -- the "its" in Wild Growth's "whenever enchanted land is tapped
-- for mana, its controller adds an additional {G}", read through
-- PlayerRef.HolderOfBound. Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered.
--
-- Distinct from `tappedPermanent` above, which is a COST slot Parun.Engine.Activate
-- stamps off CR 601.2h's payment: that one names what an activation's cost
-- tapped, this one what CR 106.12's activation was made OF. Merging them would
-- make Binding.onlyOne answer Nothing for an ability whose cost taps other
-- permanents.
--
-- Not redundant with `triggerSource` (CR 113.7): the bearer is the Aura and the
-- permanent tapped for mana is its host, which is exactly the pair CR 106.12a's
-- Aura wording keeps apart.
--
-- Every read is CURRENT information, `tappedPermanent`'s reason: tapping is not
-- a zone change, so the permanent is still on the battlefield when CR 605.4a
-- applies the ability, and Parun.Engine.Resolve.Slots.effectViewOf needs no arm.
--
-- Not a target (CR 115.10a), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as the slots above.
manaSource :: SlotName.SlotName
manaSource = SlotName.MkSlotName (Text.pack "thatManaSource")

-- CR 106.12a: the reserved slot under which the mana that tap produced is bound,
-- beside `manaSource` -- C.A.M.P.'s "if that creature shares a color with the
-- mana that land produced". Bound as the trigger is gathered, since the land may
-- be tapped again before the ability resolves.
producedMana :: SlotName.SlotName
producedMana = SlotName.MkSlotName (Text.pack "thatProducedMana")

-- CR 603.6c: the reserved slot under which the permanent a leaves-the-battlefield
-- trigger WATCHED is bound -- the printed "it" in Resourceful Defense's "whenever
-- a permanent you control leaves the battlefield, if it had counters on it, put
-- those counters on target permanent you control". Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered, alongside
-- `triggerPlayer` and `became`.
--
-- ZoneChange.departed, NOT ZoneChange.object, and the two are the whole reason
-- this slot is not `became`: CR 400.7e's arriving incarnation is a different
-- object, which CR 122.2 left with no counters and whose controller CR 108.4a
-- would hand back as its owner -- and CR 400.7e withholds it entirely for a
-- hidden destination (CR 400.2), where this slot is bound just the same. What
-- the card says "it" about is the permanent as it last existed on the
-- battlefield, which is CR 603.10a's look-back and CR 608.2h's last known
-- information.
--
-- Bound for the BYSTANDER conditions only -- a TriggerCondition.Leaves whose
-- subject is not the source, any destination, where Cleopatra, Exiled
-- Pharaoh's "draw a card for each counter on it" reads it, and, for CR 303.4b's
-- enchanted creature, an Attached Leaves, where Banewasp Affliction's "that
-- creature's controller loses life equal to its toughness" reads it, and
-- CR 701.21a's PermanentSacrificed, where Prowling Geistcatcher's "if that
-- creature was a token" reads it. A batched TriggerCondition.LeavesZone binds
-- its departed CARDS here as a group, Spirit of Resilience's "those cards"
-- (Parun.Engine.Event.Binding.leavesZoneSlots). Under a self TriggerCondition.Leaves the
-- departed id already IS CR 113.7a's `triggerSource`, so a second name for one
-- object would be the redundancy a Self PutIntoZone's empty floor
-- declines.
--
-- Every read of it is CR 608.2h's last known information --
-- Parun.Engine.Resolve.Slots.effectViewOf is what licenses that for this slot, exactly
-- as it does for `sacrificedPermanent`, and for the same reason: the object is
-- gone by construction, so viewWithLastKnown's blank answer for a non-source id
-- would leave the clause permanently unanswerable. The trigger's own intervening
-- "if" needs no arm there, Parun.Engine.Event.Trigger.interveningHolds and
-- Parun.Engine.Stack's CR 608.2a re-check both reading the unscoped view already.
--
-- Not a target (CR 115.10a; nothing was chosen), so the same CR 608.2b posture
-- and the same "no card's targetSlots may name it" sweep as `became` and
-- `sacrificedPermanent`. Swept on the BINDING side too, for `eventAmount`'s
-- reason: a card writing this name into an effect's bound SlotName would shadow
-- the event's permanent with its own object.
departedPermanent :: SlotName.SlotName
departedPermanent = SlotName.MkSlotName (Text.pack "thatDepartedPermanent")

-- CR 400.7e: the new object an Attached Leaves' enchanted permanent became in
-- the public zone it moved to, Journey to Eternity's "return it to the
-- battlefield". That form's `became` is the Aura's own CR 400.7f incarnation,
-- so the host's needs a second name; every other form's host arrival IS
-- `became`. Reserved and not a target, `became`'s posture; a group for a
-- melded host (CR 713.8c), Event.Binding.setArrivals' shape. Kept only for an
-- ability that reads it (CR 609.7a, Event.Trigger.arrivalsIfRead).
departedCard :: SlotName.SlotName
departedCard = SlotName.MkSlotName (Text.pack "thatDepartedCard")

-- CR 113.7 / 614.6: the reserved slot under which the source of the spell or
-- ability causing a draw a DrawRewrite.RunEffects replaced is bound --
-- Unpredictable Cyclone's "the cycled card". Not a target (nothing was chosen),
-- so the same CR 608.2b posture and the same "no card's targetSlots may name it"
-- sweep as `departedPermanent`; its reads are CR 608.2h's last known information
-- through Parun.Engine.Resolve.Slots.effectViewOf, the cycled card having left
-- the hand as the cost was paid.
causingSource :: SlotName.SlotName
causingSource = SlotName.MkSlotName (Text.pack "thatCausingSource")

-- CR 614.6: the reserved slot under which the card a draw a
-- DrawRewrite.RunEffects replaced would have taken is bound, still in the
-- library -- Uba Mask's "exiles that card". Unbound for an empty library. Not a
-- target, so `causingSource`'s posture and sweep.
undrawnCard :: SlotName.SlotName
undrawnCard = SlotName.MkSlotName (Text.pack "thatUndrawnCard")

-- CR 609.1: the reserved slot under which the CONTROLLER of the spell or
-- ability whose effect caused a CausedBy condition's event is bound -- Karmic
-- Justice's "target permanent that opponent controls". Stamped by
-- Parun.Engine.Event.Binding.eventBindings; not a target, so the same CR
-- 608.2b posture and "no card's targetSlots may name it" sweep as
-- `triggerPlayer`, which the narrowed condition may bind to another player.
causingController :: SlotName.SlotName
causingController = SlotName.MkSlotName (Text.pack "thatCausingController")

-- CR 614.1a / 614.6: the reserved slot under which the permanent whose
-- destruction a DestructionRewrite.RunEffects, whose untap an
-- UntapRewrite.RunEffects, or whose being dealt damage a
-- DamageRewrite.RunEffects replaced is bound -- Crackling Emergence's "that
-- land", Edge of Malacol's "it", Soul-Scar Mage's "that creature" -- and the
-- spell whose countering a CounteringR replaced (Guile's "that spell"). Not a target (nothing was chosen), so the same CR
-- 608.2b posture and the same "no card's targetSlots may name it" sweep as
-- `departedPermanent`.
sparedPermanent :: SlotName.SlotName
sparedPermanent = SlotName.MkSlotName (Text.pack "thatSparedPermanent")

-- CR 701.66a: the reserved slot under which the land an earthbend animated is
-- bound -- "that land", the subject of the delayed ability rule 701.66a creates.
-- Stamped by Parun.Engine.Resolve.Arms.Counters's Earthbend arm onto the resolving
-- object, so CR 603.7c's captured environment carries it and the delayed
-- ability's TriggerCondition.Leaves can name it (LeavingPermanent.Bound).
--
-- Reserved rather than the card's own target slot name, because the delayed
-- ability lives in the engine (rule 701 being the rulebook's) and so cannot know
-- what a card called its slot. Not a target of the delayed ability (CR 115.10a):
-- the target was chosen by the spell or ability that earthbent, and nothing
-- re-checks it at CR 608.2b.
earthbentLand :: SlotName.SlotName
earthbentLand = SlotName.MkSlotName (Text.pack "thatEarthbentLand")

-- CR 701.65a: the reserved slot under which the objects an airbend exiled are
-- bound -- "those objects", the subject of rule 701.65a's second sentence.
-- Written by the MoveToZone Parun.Engine.Airbend mints and read back by
-- Parun.Engine.Resolve.Arms.Counters's Airbend arm, which is the only reader: the
-- permission that sentence states is stamped onto what the CR 400.7 funnel
-- actually minted in exile, and nothing else can name those ids.
--
-- Reserved rather than the card's own slot name, earthbentLand's reason: the
-- instruction lives in the engine (rule 701 being the rulebook's), so it cannot
-- know what a card called its slot.
airbentObjects :: SlotName.SlotName
airbentObjects = SlotName.MkSlotName (Text.pack "thoseAirbentObjects")

-- CR 701.57a: the reserved slot naming the cards a discover exiled, written by
-- the walk Parun.Engine.Discover.walk mints and read by its later steps.
-- Reserved for airbentObjects' reason.
discoveredCards :: SlotName.SlotName
discoveredCards = SlotName.MkSlotName (Text.pack "thoseDiscoverExiles")

-- CR 701.72a: the reserved slot naming the PERMANENTS an assimilate names,
-- which rule 701.72a's instructions act on. Placed in the arm's own `legal` by
-- Parun.Engine.Resolve.Arms.Counters's Assimilate arm and never stored: the
-- instructions Parun.Engine.Assimilate writes run inside that arm, and nothing
-- after it reads them. Reserved for airbentObjects' reason.
assimilatedPermanents :: SlotName.SlotName
assimilatedPermanents = SlotName.MkSlotName (Text.pack "thoseAssimilatedPermanents")

-- The Unstable FAQ's reassemble: the reserved slot naming the Contraption whose
-- control a reassemble takes, placed in the arm's own `legal` by
-- Parun.Engine.Resolve.Arms.Counters's Reassemble arm and never stored, as
-- assimilatedPermanents is. Reserved for airbentObjects' reason.
reassembledContraption :: SlotName.SlotName
reassembledContraption = SlotName.MkSlotName (Text.pack "thatReassembledContraption")

-- CR 701.72b: assimilatedPermanents' twin naming the CARDS in other zones,
-- which rule 701.72b puts onto the battlefield.
assimilatedCards :: SlotName.SlotName
assimilatedCards = SlotName.MkSlotName (Text.pack "thoseAssimilatedCards")

-- CR 601.2i: the reserved slot under which a cast trigger's WATCHED SPELL is
-- bound -- the printed "it" in Presence of the Master's "whenever a player casts
-- an enchantment spell, counter it", and "that spell" wherever a card spells the
-- word out. Stamped by Parun.Engine.Event.Binding.eventBindings as the trigger is
-- gathered, alongside `triggerPlayer` and `became`, so the payload reads an
-- ordinary slot rather than a "the spell that was cast" opcode.
--
-- NOT `became`, though both name an object an event produced, and the reason is
-- the word itself: CR 400.7e's `became` is the incarnation a card BECAME on
-- changing zones, and a spell being cast is not a zone change at all. CR 601.2a
-- moved the card to the stack earlier in the casting process and CR 601.2i's
-- event is the spell becoming CAST, at which point the object has become
-- nothing -- it is the same stack object it already was. Reusing the name would
-- also have to argue away a collision that is real rather than theoretical: an
-- ability whose condition is a zone change and whose payload names the cast
-- spell is not writable today, but the two writers are independent, and one slot
-- for two unrelated rules is what forces such an argument every time a reader is
-- added.
--
-- Distinct from `triggerSource` (CR 113.7a) for the same reason `became` is:
-- under this condition the bearer is a permanent watching the stack while the
-- spell is a separate object on it, controlled by another player as often as
-- not.
--
-- Not a target -- nothing was chosen -- so the same CR 608.2b posture as
-- `triggerPlayer` and `became`: Resolve's legalSlot answers True for a slot with
-- no target slot, which is how CR 701.6a's countering reaches it at resolution.
-- The "no card's targetSlots may name it" rule applies here too, under the same
-- Parun.CardSpec sweep, and the binding side of that sweep matters just as much:
-- a card writing this name into an effect's bound SlotName would shadow the
-- event's spell with its own object.
--
-- A dead id is possible and is the payload's problem, exactly as it is for
-- `became`: the spell can leave the stack before the trigger resolves (another
-- counterspell, or a second Presence of the Master), which is the case CR 608.2h
-- is about, and CR 701.6a's funnel no-ops on an id that names nothing.
--
-- Parun.Engine.Cost.armSpentOnSpell binds it too, for the same object: the
-- spell CR 106.6's spend-triggering mana was spent to cast (Pyromancer's
-- Goggles' "copy that spell").
--
-- A CR 305.1 land play binds its land here too, never a spell: the one "it"
-- a CR 603.1b "play a land or cast a spell" names under both branches
-- (Cemetery Protector), which Event.eventBindingSlots' intersection needs.
castSpell :: SlotName.SlotName
castSpell = SlotName.MkSlotName (Text.pack "thatSpell")

-- CR 305.1 / 614.1d: the reserved slot naming the land a play is putting onto
-- the battlefield, read by the entry row a permission's rider installs for that
-- one play (Parun.Engine.Cast.installLandEntry). Not a target, `castSpell`'s
-- posture.
playedLand :: SlotName.SlotName
playedLand = SlotName.MkSlotName (Text.pack "thatPlayedLand")

-- CR 115.1 / 601.2c: the reserved slot naming, as one group, every OBJECT the
-- spell under `castSpell` targeted as it became cast or copied -- Storm,
-- Windrider's "those creatures" -- and, as a DealDamage `damaged` slot holds
-- them, every PLAYER it targeted: Zevlor, Elturel Exile's "each other
-- opponent". Read off the stack object when the trigger binds, so a target
-- changed later (CR 115.7) is not seen
-- (docs/decisions/which-objects-a-cast-triggers-those-creatures-names.md). An
-- empty group where the spell targets no object. Kept only for an ability that
-- refers to them, and only those its condition describes where it describes any
-- (CR 609.7a, Event.Trigger.arrivalsIfRead). Not a target,
-- `castSpell`'s posture.
castSpellTargets :: SlotName.SlotName
castSpellTargets = SlotName.MkSlotName (Text.pack "thatSpellsTargets")

-- CR 107.3e: the reserved slot holding the X of the spell under `castSpell`,
-- cast or copied (CR 707.10), 0 where it has none -- Zaxara, the Exemplary's
-- "put X +1/+1 counters". Read off the stack object when the trigger binds, and
-- again as the trigger resolves (Stack.rereadCastX, CR 608.2h).
castSpellX :: SlotName.SlotName
castSpellX = SlotName.MkSlotName (Text.pack "thatSpellsX")

-- CR 602.2a / 603.3: the reserved slot under which an ABILITY'S OWN STACK
-- OBJECT is bound -- the printed "this ability" in Forsworn Paladin's "if mana
-- from a Treasure was spent to activate this ability" and in Ashling the
-- Pilgrim's and Rumor Gatherer's "if this is the ... time this ability has
-- resolved this turn", and what Ulalek, Fused Atrocity's "all other activated
-- and triggered abilities" leaves out. Stamped by
-- Parun.Engine.Activate and, for a triggered ability,
-- Parun.Engine.Engine.placeBorne as the ability is put on the stack, alongside
-- `triggerSource` and `you`.
--
-- Distinct from `triggerSource` (CR 113.7), which names the ability's SOURCE:
-- rule 602.2a creates the ability as an object that is not the source, and the
-- two carry different records -- CR 400.7d's mana is the source's for the spell
-- that became it and the ability's for the activation. Reading the source would
-- answer about the wrong payment.
--
-- Not a target, so the same CR 608.2b posture as `castSpell`; the "no card's
-- targetSlots may name it" rule and Parun.CardSpec's binding sweep apply here
-- too.
--
-- Bound for an activated or object-borne triggered ability. CR 605.3b's mana
-- ability never reaches the stack.
--
-- NOT a CR 609.7a referent, and Parun.Engine.Resolve.Common.referentsOfBindings drops it
-- by name for every carrier that reads a binding environment: this slot exists so
-- a card can read the activation's own record -- what paid for it, and how many
-- times it has resolved this turn -- or leave the ability out of
-- a sweep, not because printed text names the ability as some other object, and
-- counting it would undo rule 609.7a's stop at "a spell on
-- the stack".
thisAbility :: SlotName.SlotName
thisAbility = SlotName.MkSlotName (Text.pack "thisAbility")

-- CR 601.2c: the reserved slot under which a spell's or an activated ability's
-- targets are bound AGAIN, all slots as one group, so a cost another permanent
-- adds can ask "is this a target of that spell" without knowing the spell's slot
-- names (Filter.IsTarget). A GROUP rather than a target binding, so nothing that
-- counts or re-validates targets sees them twice. Stamped by
-- Parun.Engine.Cast.castProposed and Parun.Engine.Activate.activateAbility as the
-- targets are recorded, and handed to a payability gate's aiming the same way
-- (withAnnouncedTargets). Not stamped for a triggered ability, which has no CR
-- 601.2h payment for a cost to read it in. A damage recipient's qualifier and
-- a damage shield's described recipient are framed with it too, from the
-- deal-time targets of the damage's source and cause respectively
-- (Parun.Engine.Filter.dealtTargetsContext).
announcedTargets :: SlotName.SlotName
announcedTargets = SlotName.MkSlotName (Text.pack "announcedTargets")

-- Bind every object a slot map names under announcedTargets.
setAnnouncedTargets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAnnouncedTargets chosen =
  let objects = Set.fromList (Foldable.concatMap (Maybe.mapMaybe Recipient.objectOf . Set.toList) (Map.elems chosen))
   in if Set.null objects then id else Map.insert announcedTargets (toObjects (Seq.fromList (Set.toAscList objects)))

-- A gate's aiming with announcedTargets added, the shape Cost.announcedSlots
-- reads off a stamped object: every OBJECT the aiming names, as a group.
withAnnouncedTargets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
withAnnouncedTargets aiming =
  let objects = Set.unions (Map.elems (objectsOfSlots aiming))
   in if Set.null objects then aiming else Map.insert announcedTargets (Set.map Recipient.ToObject objects) aiming

-- CR 601.2c: the reserved slot under which the SPELL OR ABILITY THAT DID THE
-- TARGETING is bound -- rule 702.21a's "that spell or ability", which ward
-- counters; its "that player" is `triggerPlayer`. Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered, alongside
-- `castSpell` and the rest.
--
-- For BOTH sides of rule 601.2c's announcement, which is why it is worded over
-- the targeting object rather than over what was targeted: the bearer becoming a
-- target (a Self TriggerCondition.BecomesTargeted, ward's), the bearer's
-- CONTROLLER becoming one (a You subject, Amulet of Safekeeping's "counter that
-- spell or ability"), and a permanent the bearer watches becoming one (a
-- Matching subject, Diffusion Sliver's). The object bound is the same field of the same event each way.
--
-- Distinct from `castSpell` even though both name a stack object: that one is the
-- spell a CAST event named, and an activated ability targeting a warded permanent
-- records no cast event at all. A payload naming the wrong one would still
-- typecheck, so two slots make the mismatch a dead name instead.
--
-- Distinct from `triggerSource` (CR 113.7a) for `castSpell`'s reason: the bearer
-- is a permanent watching the stack, and the targeting object is another object
-- entirely -- one an opponent controls under the relation both readers' printings
-- narrow to.
--
-- ONE object, never a group: each chosen object becomes a target once (CR
-- 601.2c; Unsettled Mariner's ruling), so a spell naming the bearer twice is
-- one event and one ability (Event.becameTarget), holding one id. Two ward
-- instances are two abilities, and CR 701.6a's funnel no-ops on the second
-- counter.
--
-- Not a target (nothing was chosen), so the same CR 608.2b posture and the same
-- "no card's targetSlots may name it" sweep as `castSpell`. A dead id is possible
-- and is the payload's problem: the targeting spell can be countered by something
-- else before the trigger reading this slot resolves.
targetingObject :: SlotName.SlotName
targetingObject = SlotName.MkSlotName (Text.pack "thatTargetingObject")

-- CR 602.2b / 601.2i / 603.3b: the reserved slot under which the ABILITY whose
-- activation or triggering fired the trigger is bound -- Kurkesh, Onakke
-- Ancient's and Firebender Ascension's "copy that ability". `castSpell`'s
-- posture: not a target. An ability countered while the
-- trigger waits is still copied, from what Parun.Engine.Game.cease filed in
-- Snapshots.stackArchive (CR 608.2h). Parun.Engine.Cost.armSpentOnAbility binds
-- it too: the ability Sunken Palace's mana was spent to activate.
thatAbility :: SlotName.SlotName
thatAbility = SlotName.MkSlotName (Text.pack "thatAbility")

-- CR 509.3d: the reserved slot under which the CREATURE THAT BLOCKED the bearer
-- is bound -- rule 702.25a's "the blocking creature". Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered, alongside
-- `triggerPlayer`, `became` and `castSpell`, so flanking's payload is an
-- ordinary slot read rather than a "the creature that blocked me" opcode.
--
-- Distinct from `triggerSource` (CR 113.7a) for the reason `castSpell` is: under
-- this condition the bearer is the ATTACKING creature and the blocker is another
-- object, controlled by the defending player. Distinct from `became` because no
-- zone change happened at all -- CR 509.1g makes a creature a blocking creature
-- where it stands.
--
-- One slot per blocker, never a group: CR 509.3d triggers once for each creature
-- that blocks, so two blockers are two abilities each naming one object, and
-- nothing here holds a set.
--
-- Not a target (nothing was chosen), so the same CR 608.2b posture and the same
-- "no card's targetSlots may name it" sweep as `triggerPlayer` and `became`. A
-- dead id is possible and is the payload's problem, as it is for those: the
-- blocker can leave the battlefield before the trigger resolves.
blockingCreature :: SlotName.SlotName
blockingCreature = SlotName.MkSlotName (Text.pack "thatBlocker")

-- CR 509.3b: `blockingCreature`'s mirror -- the reserved slot under which the
-- CREATURE THE BEARER BLOCKED is bound, Loyal Sentry's "that creature". Stamped
-- by Parun.Engine.Event.Binding.eventBindings off the same GameEvent.BecameBlocking,
-- read from the BLOCKING side, so the bearer is the blocker and this names the
-- attacker.
--
-- Distinct from `blockingCreature` rather than one "the other creature in this
-- declaration" slot: a card reads whichever of the two it is not, and a payload
-- that named the wrong one would still typecheck. Two slots make the mismatch a
-- dead name instead.
--
-- One slot, never a group, and not a target: the same posture as
-- `blockingCreature`, for the same reasons.
blockedCreature :: SlotName.SlotName
blockedCreature = SlotName.MkSlotName (Text.pack "thatAttacker")

-- CR 509.3b / 509.3d: the reserved slot under which the creature a pairwise
-- block trigger NAMED is bound, whichever side it is on -- Infinite Authority's
-- "the first creature", its host as the trigger saw it, though the Aura has
-- moved since. Stamped by Parun.Engine.Event.Binding.eventBindings off
-- GameEvent.BecameBlocking beside the other end's slot.
--
-- Not `blockingCreature` or `blockedCreature`: a CR 603.1b AnyOf of both roles
-- (Ornery Goblin) reads the two together as "that creature", the other end,
-- and the named end under either would name the bearer too. Not
-- `attackingCreature` either: the printing names the creature without regard
-- to its side, so one slot serves both roles.
--
-- One object, not a target: `blockingCreature`'s posture.
blockingOrBlocked :: SlotName.SlotName
blockingOrBlocked = SlotName.MkSlotName (Text.pack "thatBlockingOrBlockedCreature")

-- CR 506.5: the reserved slot under which the creature that was declared as an
-- attacker is bound -- rule 702.83a's "that creature", the one exalted pumps.
-- Stamped by Parun.Engine.Event.Binding.eventBindings off GameEvent.AttackerDeclared --
-- the same event whose CR 508.5 defending player annihilator reads through
-- `triggerPlayer`, though this condition binds only the creature: rule 702.83a
-- names no player.
--
-- NOT `triggerSource` (CR 113.7a), and that is the whole reason it exists: rule
-- 702.83a's condition is "a creature YOU CONTROL attacks alone", so the bearer
-- watches the declaration and is routinely a different permanent from the
-- attacker -- an untapped Aven Squire held back while another creature attacks
-- is the ordinary case, not the corner one.
--
-- Distinct from `blockedCreature` even though both name an attacking creature:
-- that one is the attacker a BLOCK named (CR 509.3b), read from the blocker's
-- side, and a payload naming the wrong one would still typecheck. Two slots make
-- the mismatch a dead name instead.
--
-- Also CR 508.4's creature put onto the battlefield attacking, under a Matching
-- Enters whose Filter requires it (Parun.Engine.Event.Binding.entersSlots), so
-- "attacks or enters attacking" names one creature (Arni Metalbrow).
--
-- Also CR 508.1h's taxed creature, bound by Parun.Engine.AttackCost.costsOn
-- while a counted share is read (Nils, Discipline Enforcer's "that creature").
--
-- One object, never a group: the slot is stamped per declaration event, and the
-- only condition that reads it is one that fires when the declaration named
-- exactly one creature. Not a target (nothing was chosen), so the same CR 608.2b
-- posture and the same "no card's targetSlots may name it" sweep as
-- `blockingCreature`; a dead id by resolution is the payload's problem, as it is
-- there.
attackingCreature :: SlotName.SlotName
attackingCreature = SlotName.MkSlotName (Text.pack "thatAttackingCreature")

-- CR 608.2e: the reserved slot under which a CR 608.2f loop's body reads the
-- objects and players the loop has bound for its OTHER members so far (Dack
-- Fayden, Helping Hand's "choose a different opponent") -- Nihiloor's "for
-- each opponent, tap up to one untapped creature you control", where the
-- creature chosen for one opponent is no choice for the next though none is
-- tapped yet (docs/decisions/one-creature-per-opponent-for-nihiloor.md).
-- Stamped by Parun.Engine.Resolve.Arms.Zones's forEach for each member's step
-- and gone when the loop ends.
--
-- A GROUP (Binding.objects, its players in Binding.targets): named, never
-- targeted (CR 115.10a).
chosenForOthers :: SlotName.SlotName
chosenForOthers = SlotName.MkSlotName (Text.pack "thoseChosenForOthers")

-- CR 508.3c: the reserved slot under which the attackers a batch attack trigger
-- counted are bound -- Tyvar the Bellicose's "whenever one or more Elves you
-- control attack, THEY gain deathtouch". Stamped by
-- Parun.Engine.Event.Binding.eventBindings off GameEvent.AttackersDeclared: the
-- declared attackers that player controls which the condition's Filter admits,
-- so "they" names exactly what made the trigger fire. CR 508.3b's "is attacked"
-- binds it too, off GameEvent.BecameAttacked: the creatures declared attacking
-- that target (Garruk, Curse Breaker's "those creatures").
--
-- A GROUP (Binding.objects), crewers' reason: named, never targeted (CR
-- 115.10a), and a set CR 611.2c freezes when a resolution's effect begins, so a
-- creature that joins the attack later is not among them. Unordered; nothing may
-- read it positionally.
attackingCreatures :: SlotName.SlotName
attackingCreatures = SlotName.MkSlotName (Text.pack "thoseAttackingCreatures")

-- CR 508.3c: the reserved slot under which the players `attackingCreatures`
-- were declared attacking are bound, beside it, for a once-per-declaration
-- trigger -- Zurzoth, Chaos Rider's "you and those players". A planeswalker or
-- battle attacked adds no player. SEVERAL players or none, `damagedPlayers`'
-- reason and readers.
attackedPlayers :: SlotName.SlotName
attackedPlayers = SlotName.MkSlotName (Text.pack "thoseAttackedPlayers")

-- CR 509.3e: the reserved slot under which a count trigger's creatures on the
-- other side of the block are bound -- Godsend's "one of those creatures".
-- Stamped by Parun.Engine.Event.Binding.eventBindings off the event that
-- crossed the floor: the creatures the bearer's creature blocks, or those
-- blocking it, that the count's Filter admits.
--
-- A GROUP (Binding.objects), `attackingCreatures`' reason: named, never
-- targeted, fixed by the event rather than re-read at resolution, and unordered.
-- One slot for both roles, so CR 603.1b's AnyOf of "blocks or becomes blocked
-- by" keeps it (eventBindingSlots intersects).
blockCreatures :: SlotName.SlotName
blockCreatures = SlotName.MkSlotName (Text.pack "thoseBlockCreatures")

-- CR 508.3d / 508.3e: the reserved slot under which the player who DECLARED the
-- attackers is bound. Stamped by Parun.Engine.Event.Binding.eventBindings off
-- GameEvent.AttackersDeclared and GameEvent.BecameAttacked as the trigger is
-- gathered, and for CR 509.3g's batch off GameEvent.AttackerUnblocked, the
-- unblocked creatures' controller (Coveted Jewel's "that player").
--
-- "The attacking player" (Norn's Decree) and "that player" (Archnemesis) are the
-- printed phrases: Norn's Decree reads it under CR 508.3d, Archnemesis under
-- CR 508.3e.
--
-- Distinct from `triggerPlayer`, and that is why it exists: under CR 508.3e both
-- players are subjects at once, and that slot already carries the ATTACKED one
-- (CR 508.1b's announcement). One name per role, so a payload naming the wrong
-- player reads a dead slot instead of the other seat.
--
-- ONE name across both conditions rather than one per condition: rule 508.3d and
-- rule 508.3e name the same player by the same phrase, and a card moved from one
-- condition to the other would otherwise have to be rewritten.
--
-- Not the ACTIVE player under another name, though CR 506.2 makes them the same
-- seat on every board parun can build today: CR 508.1's declaration is what this
-- reads, and Parun.Engine.Event.Core stamps it from the event rather than from
-- TurnRegisters.activePlayer.
--
-- Not a target (nothing was chosen), so the same CR 608.2b posture and the same
-- "no card's targetSlots may name it" sweep as `attackingCreature`.
attackingPlayer :: SlotName.SlotName
attackingPlayer = SlotName.MkSlotName (Text.pack "thatAttackingPlayer")

-- CR 603.2c / 510.2: the reserved slot under which the CONTROLLER of the
-- permanents a batch combat-damage trigger admitted is bound, as the damage was
-- dealt -- Norn's Decree's "THAT OPPONENT gets a poison counter". Stamped by
-- Parun.Engine.Event.Binding.eventBindings off each GameEvent.DamageDealt the
-- condition matched, and one seat per trigger: Parun.Engine.Event.Trigger splits
-- the batch by it, so damagers two players control are two occurrences. A
-- bystander's DealsDamage binds its one damager's: Michiko Konda, Truth
-- Seeker's "that player".
--
-- Not `attackingPlayer`: a creature can deal combat damage to a player without
-- attacking (CR 510.1d's blocker, its damage redirected by CR 614.9), and CR
-- 805.10c's "attacking player" names one of several seats where this names the
-- one whose creatures connected.
damagersController :: SlotName.SlotName
damagersController = SlotName.MkSlotName (Text.pack "thatDamagersController")

-- CR 110.2a: the reserved slot under which the player who PUT a single entrant
-- onto the battlefield is bound (Moved.putBy) -- Tourach's Chant's "whenever a
-- player puts a Forest onto the battlefield ... that player". Stamped by
-- Parun.Engine.Event.Binding.eventBindings. Not `triggerPlayer`, which holds the
-- player it entered under: Yavimaya Dryad puts a Forest under another's control.
--
-- CR 122.6a: or the player who put a counter trigger's counters, Bold
-- Plagiarist's "they"; `triggerPlayer` there is the player who GOT counters.
-- Its holder's Filter reads the slot too, "a creature THEY control"
-- (Parun.Engine.Event.Match), and binding it for the payload waits on that
-- conjunct (Parun.Engine.Event.Binding.heldByPutter).
putter :: SlotName.SlotName
putter = SlotName.MkSlotName (Text.pack "thatPutter")

-- CR 120.1: the reserved slot under which the OBJECT THAT DEALT the damage --
-- its source -- is bound: Aragorn, Hornburg Hero's "double the number of +1/+1
-- counters on IT". Stamped by Parun.Engine.Event.Binding.eventBindings off the same
-- GameEvent.DamageDealt the condition matched, so the payload is an ordinary slot
-- read rather than a "the creature that hit them" opcode.
--
-- The name is combat's but the slot is not: IsDealtDamage's per-source reading
-- stamps it for CR 120.2b's noncombat damage too, which is Belltower Sphinx's
-- "that source's controller". The wire spelling is `thatDamager` and cards
-- already write it, so the name stays.
--
-- Distinct from `triggerSource` (CR 113.7a) for the reason `attackingCreature`
-- is: the bystander form of the condition watches every permanent its controller
-- has, so the bearer is routinely a different permanent from the damager, and
-- Aragorn watching a Wolf of his own is the ordinary case rather than the corner
-- one. A self-scoped reading needs no such slot, its damager BEING the bearer,
-- though DealsDamage stamps it for every reading alike.
--
-- One object per event, never a group: CR 510.2 deals all the assigned damage at
-- once, but Parun.Engine.Damage records one DamageEvent per source-and-recipient
-- pair, so two creatures connecting are two events and two abilities each naming
-- one object.
--
-- Not a target (nothing was chosen), so the same CR 608.2b posture and the same
-- "no card's targetSlots may name it" sweep as `blockingCreature`. A dead id is
-- possible and is the payload's problem: a trampler can die to its blocker in the
-- same CR 510.2 event.
combatDamager :: SlotName.SlotName
combatDamager = SlotName.MkSlotName (Text.pack "thatDamager")

-- CR 603.2c: the reserved slot under which a batch damage trigger's damagers
-- are bound -- Zurgo and Ojutai's "return one of THOSE DRAGONS". Stamped by
-- Parun.Engine.Event.Binding.eventBindings off each GameEvent.DamageDealt a
-- TriggerCondition.PermanentsDealDamageToPlayer matched, which batchBindings
-- appends into one occurrence's group.
--
-- A GROUP (Binding.objects), `attackingCreatures`' reason, beside the singular
-- `combatDamager` that one event's damager takes: named, never targeted, and
-- unordered.
combatDamagers :: SlotName.SlotName
combatDamagers = SlotName.MkSlotName (Text.pack "thoseDamagers")

-- CR 603.2c: the reserved slot under which the players a "to one or more
-- players" damage trigger's occurrence hit are bound -- Breeches, Brazen
-- Plunderer's "each of those opponents' libraries". Stamped by
-- Parun.Engine.Event.Binding.eventBindings one player per GameEvent.DamageDealt,
-- which batchBindings unites into the occurrence's set.
--
-- SEVERAL players, `gatePlayers`' reason: PlayerRef.EachInSlot reads them and
-- Quantity.BoundCount counts them. Not `triggerPlayer`, which holds one and
-- splits a batch by it. Not a target, so CR 608.2b re-validates nothing.
damagedPlayers :: SlotName.SlotName
damagedPlayers = SlotName.MkSlotName (Text.pack "thoseDamagedPlayers")

-- CR 603.2 / 701.38a: the reserved slot under which a finished vote's trigger
-- binds the opponents who voted for a choice its controller voted for -- Model
-- of Unity's. SEVERAL players or none, `damagedPlayers`' reason and readers.
votedWithYou :: SlotName.SlotName
votedWithYou = SlotName.MkSlotName (Text.pack "thoseWhoVotedWithYou")

-- CR 603.2 / 701.38a: votedWithYou's counterpart, the opponents who voted for a
-- choice its controller didn't vote for -- Erestor of the Council's X.
votedOtherwise :: SlotName.SlotName
votedOtherwise = SlotName.MkSlotName (Text.pack "thoseWhoVotedOtherwise")

-- CR 702.134c: the reserved slot under which the creature that WAS MENTORED is
-- bound -- Aegis of the Legion's "put a shield counter on that creature". Stamped
-- by Parun.Engine.Event.Binding.eventBindings off GameEvent.Mentored, alongside
-- `blockingCreature` and the rest, so the payload is an ordinary slot read rather
-- than a "the creature my equipped creature mentored" opcode.
--
-- The MENTORED creature and not the mentor, which is the pair's other half: rule
-- 702.134c names both, and the printed sentence acts on the second. The first
-- needs no slot -- Aegis' condition already reaches it through the source's
-- attachment, and no printed payload names it.
--
-- Distinct from `triggerSource` (CR 113.7a) for `blockingCreature`'s reason and
-- one more: the bearer here is an Equipment, so the mentor is not the bearer
-- either, and the mentored creature is a third object again.
--
-- One object, never a group: rule 702.134a's ability has one target, so each
-- resolution mentors exactly one creature and two mentors are two events. Not a
-- target (nothing was chosen), so the same CR 608.2b posture and the same "no
-- card's targetSlots may name it" sweep as `blockingCreature`; a dead id by
-- resolution is the payload's problem, as it is there.
mentoredCreature :: SlotName.SlotName
mentoredCreature = SlotName.MkSlotName (Text.pack "thatMentoredCreature")

-- CR 702.110b's "a creature": the creature that was exploited, which Profaner
-- of the Dead's "the exploited creature's toughness" and Henry Wu, InGen
-- Geneticist's "the exploited creature had power 3" read. Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered.
--
-- Distinct from `triggerSource` (CR 113.7a) for `mentoredCreature`'s reason: the
-- exploiter is a different object from the creature it sacrificed, except where
-- it sacrificed itself.
--
-- One object, never a group: rule 702.110b's ability sacrifices one creature, and
-- two exploits are two events. Not a target (nothing was chosen), so the same CR
-- 608.2b posture and the same "no card's targetSlots may name it" sweep as
-- `blockingCreature`; the object is in a graveyard by the time the trigger
-- resolves, and CR 608.2h's last-known reader is what answers for it.
exploitedCreature :: SlotName.SlotName
exploitedCreature = SlotName.MkSlotName (Text.pack "thatExploitedCreature")

-- CR 701.3a's "that creature": the object the BEARER became attached to, which
-- Enormous Energy Blade's "tap that creature" reads. Stamped by
-- Parun.Engine.Event.Binding.eventBindings as the trigger is gathered.
--
-- NOT `triggerSource` (CR 113.7a), which is the whole point of the pair: the
-- bearer here is the ATTACHMENT, so the host is a second object. The host-scoped
-- reading of the same event binds nothing at all -- there the bearer IS the host,
-- and the attachment has no printed reader.
--
-- One object, never a group: CR 701.3a attaches one permanent to one object, and
-- two attachments are two events. Not a target (nothing was chosen), so the same
-- CR 608.2b posture and the same "no card's targetSlots may name it" sweep as
-- `blockingCreature`.
--
-- An activation whose ability refers to its source's host stamps that here as
-- well (Parun.Engine.Referent.hostReferredTo): Plasma Caster's ruling judges
-- its target against the creature equipped then.
--
-- And an attachment's own trigger that refers to its host stamps the one it had
-- as it triggered (Parun.Engine.Event.Trigger.hostIfReferredTo): Aggression's
-- "that creature".
attachedHost :: SlotName.SlotName
attachedHost = SlotName.MkSlotName (Text.pack "thatHost")

-- CR 701.3d's "that permanent": the object the bearer became UNATTACHED from,
-- which Grafted Wargear's "sacrifice that permanent" reads. `attachedHost`'s
-- mirror, stamped the same way off the other event.
--
-- Distinct from `attachedHost` rather than one "the host in this act" slot, for
-- `blockedCreature`'s reason: a payload naming the wrong one would still
-- typecheck, and two slots make the mismatch a dead name instead.
--
-- The id is routinely DEAD by resolution -- CR 701.3d counts the host leaving its
-- zone as becoming unattached -- which is what CR 603.10c's look-back is for, and
-- is the payload's problem exactly as it is for `blockingCreature`.
--
-- A CHARACTERISTIC of a dead former host reads its last known information
-- through Parun.Engine.Resolve.Slots.effectViewOf, like any slot's object.
-- Nothing in print asks for one: Scryfall o:"becomes unattached", 2026-09-05,
-- returns Captain's Hook, Grafted Exoskeleton, Grafted Wargear, Killer Cosplay
-- and Stitcher's Graft, and every one of them names the ex-host as a whole
-- object rather than reading anything off it.
unattachedHost :: SlotName.SlotName
unattachedHost = SlotName.MkSlotName (Text.pack "thatFormerHost")

-- CR 701.3a / 701.3d's "that Aura" read by a bystander (AttachmentEnd.Neither):
-- the attachment, which Eriette, the Beguiler's duration and mana value
-- comparison read. The host is `attachedHost` or `unattachedHost` as ever.
-- Reserved and not a target, `attachedHost`'s posture.
attachingObject :: SlotName.SlotName
attachingObject = SlotName.MkSlotName (Text.pack "thatAttachment")

-- A binding that names one object and nothing else -- what a token bound by a
-- Create (CR 603.7c) or a trigger's source slot holds.
toObject :: ObjectId.ObjectId -> Binding.Binding
toObject oid = toRecipients (Set.singleton (Recipient.ToObject oid))

-- The general form of toObject and toPlayer below: a binding that names these
-- recipients and nothing else. CR 601.2c's answer for one slot, which is a set
-- because one instance of the word "target" may take several.
toRecipients :: Set.Set Recipient.Recipient -> Binding.Binding
toRecipients rs = Binding.empty {Binding.targets = if Set.null rs then Nothing else Just rs}

-- A binding that names SEVERAL objects and nothing else -- what a Create binds
-- for a card that refers back to every token it made at once, Thatcher Revolt's
-- "those tokens", and what a Destroy binds for a card that refers back to the
-- cards it buried, Come Back Wrong's "put into a graveyard this way".
-- toObject's plural, and a distinct field rather than a list of
-- Recipients: this is a definition and never a target (CR 115.10a), so it is not
-- subject to CR 608.2b.
toObjects :: Seq.Seq ObjectId.ObjectId -> Binding.Binding
toObjects oids = Binding.empty {Binding.objects = Just oids}

-- A binding that names one player and nothing else -- CR 730.1b's subgame winner
-- and CR 608.2d's chosen opponent, both bound by Parun.Engine.Resolve's
-- bindPlayerSlot. Mirrors toObject, but the recipient is a player (ToPlayer),
-- not an object.
toPlayer :: PlayerId.PlayerId -> Binding.Binding
toPlayer pid = toRecipients (Set.singleton (Recipient.ToPlayer pid))

-- toPlayer's plural: a binding that names SEVERAL players and nothing else --
-- CR 118.12a's per-player gate answer, bound by Parun.Engine.Resolve under
-- `gatePlayers`. Rides `targets` rather than `objects` for toPlayer's reason: a
-- player is a Recipient (CR 115.1) and the objects field holds ObjectIds.
toPlayers :: Set.Set PlayerId.PlayerId -> Binding.Binding
toPlayers = toRecipients . Set.map Recipient.ToPlayer

-- A binding that names one NUMBER and nothing else -- what a Destroy that
-- counts what it destroyed binds for a later "for each ... destroyed this way"
-- to read, and what CR 615.13's prevented amount rides
-- (Quantity.InSlot). Mirrors toObject and toPlayer, but the value is an
-- amount rather than a recipient, so it rides the same field CR 601.2b's chosen
-- X does.
toAmount :: Natural.Natural -> Binding.Binding
toAmount = toSignedAmount . toInteger

-- toAmount for a number that can be negative, which CR 107.1b has a comparison
-- use as it is: Lena, Selfless Champion's own power.
toSignedAmount :: Integer -> Binding.Binding
toSignedAmount n = Binding.empty {Binding.amount = Just n}

-- | A binding that holds one placed sticker and nothing else (CR 123.6e).
toSticker :: StickerRef.StickerRef -> Binding.Binding
toSticker ref = Binding.empty {Binding.sticker = Just ref}

-- | A binding that holds one player vote's tally (CR 701.38a), naming the
-- players who received a vote as its players, so PlayerRef.EachPlayerExcept
-- over the slot is Círdan the Shipwright's "each player who received no
-- votes". Not a target, so CR 608.2b re-validates nothing (`gatePlayers`).
toVotes :: Map.Map PlayerId.PlayerId Natural.Natural -> Binding.Binding
toVotes tally = (toPlayers (Map.keysSet (Map.filter (> 0) tally))) {Binding.votes = Just tally}

-- Bind an object under the reserved triggerSource slot. Dedicated and
-- single-purpose, so the insert cannot clobber another binding -- as below.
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

-- Bind a player under the reserved you slot.
setYou :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setYou pid = Map.insert you (toPlayer pid)

-- Bind a player under the reserved modeChooser slot (CR 700.2e).
setModeChooser :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setModeChooser pid = Map.insert modeChooser (toPlayer pid)

-- Bind a player under the reserved triggerPlayer slot.
setTriggerPlayer :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTriggerPlayer pid = Map.insert triggerPlayer (toPlayer pid)

-- Bind an object under the reserved became slot (CR 400.7e).
setBecame :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBecame oid = Map.insert became (toObject oid)

-- Bind an object under the reserved handArrival slot.
setHandArrival :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setHandArrival oid = Map.insert handArrival (toObject oid)

-- Bind objects under the reserved preventedDamageSource slot (CR 615.13): every
-- source one application covered, as recipients, so ObjectRef.InSlot names them
-- all.
setPreventedDamageSources :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPreventedDamageSources oids = Map.insert preventedDamageSource (toRecipients (Set.map Recipient.ToObject oids))

-- setBecame for a plural: the SEVERAL cards a melded permanent became as it left
-- the battlefield (CR 713.8c), that a manifest dread put into a graveyard (CR
-- 701.62a), or that a OneOrMore batch moved (CR 603.2c), bound as a group so an
-- ObjectRef.InSlot reader acts on each of them.
-- Parun.Engine.Event.Binding.setArrivals says why the shape differs from
-- setBecame's.
setBecameGroup :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBecameGroup oids = Map.insert became (toObjects oids)

-- Bind an object under the reserved slot for the status it became (CR 701.26).
setTapStatePermanent :: TapState.TapState -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTapStatePermanent status oid = Map.insert (tapStatePermanent status) (toObject oid)

-- Bind an object under the reserved manaSource slot (CR 106.12a).
setManaSource :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setManaSource oid = Map.insert manaSource (toObject oid)

-- Bind the types of mana a tap produced under the reserved producedMana slot (CR
-- 106.12a), one unit a type: TappedForMana.mana says no amount.
setProducedMana :: Set.Set ManaType.ManaType -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setProducedMana types = Map.insert producedMana (Binding.empty {Binding.mana = Just (Mana.MkMana (fmap ManaUnit.plain (Set.toList types)))})

-- Bind an object under the reserved departedPermanent slot (CR 603.10a).
setDepartedPermanent :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDepartedPermanent oid = Map.insert departedPermanent (toObject oid)

-- Bind an object under the reserved castSpell slot (CR 601.2i).
setCastSpell :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCastSpell oid = Map.insert castSpell (toObject oid)

-- Bind a spell's X under the reserved castSpellX slot (CR 107.3e).
setCastSpellX :: Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCastSpellX n = Map.insert castSpellX (toAmount n)

-- Bind a spell's targets under the reserved castSpellTargets slot (CR 115.1):
-- its objects as a group, its players as recipients.
setCastSpellTargets :: Set.Set Recipient.Recipient -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCastSpellTargets targets =
  let players = Set.filter (Maybe.isJust . Recipient.playerOf) targets
   in Map.insert castSpellTargets ((toObjects (Seq.fromList (Maybe.mapMaybe Recipient.objectOf (Set.toAscList targets)))) {Binding.targets = if Set.null players then Nothing else Just players})

-- Bind an object under the reserved thisAbility slot (CR 602.2a, 603.3).
setThisAbility :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setThisAbility oid = Map.insert thisAbility (toObject oid)

-- Bind an object under the reserved targetingObject slot (CR 601.2c).
setTargetingObject :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setTargetingObject oid = Map.insert targetingObject (toObject oid)

-- Bind an object under the reserved thatAbility slot (CR 602.2b / 603.3b).
setThatAbility :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setThatAbility oid = Map.insert thatAbility (toObject oid)

-- Bind an object under the reserved blockingCreature slot (CR 509.3d).
setBlockingCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockingCreature oid = Map.insert blockingCreature (toObject oid)

-- Bind an object under the reserved blockingOrBlocked slot (CR 509.3b / 509.3d).
setBlockingOrBlocked :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockingOrBlocked oid = Map.insert blockingOrBlocked (toObject oid)

-- Bind an object under the reserved blockedCreature slot (CR 509.3b).
setBlockedCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockedCreature oid = Map.insert blockedCreature (toObject oid)

-- Bind an object under the reserved attackingCreature slot (CR 506.5).
setAttackingCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackingCreature oid = Map.insert attackingCreature (toObject oid)

-- Bind the counted or attacking creatures under the reserved attackingCreatures
-- slot (CR 508.3b / 508.3c).
setAttackingCreatures :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackingCreatures oids = Map.insert attackingCreatures (toObjects oids)

-- Bind players under the reserved attackedPlayers slot (CR 508.3c).
setAttackedPlayers :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackedPlayers pids = Map.insert attackedPlayers (toPlayers pids)

-- Bind the counted creatures under the reserved blockCreatures slot (CR
-- 509.3e).
setBlockCreatures :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setBlockCreatures oids = Map.insert blockCreatures (toObjects oids)

-- Bind a player under the reserved attackingPlayer slot (CR 508.3d / 508.3e).
setAttackingPlayer :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttackingPlayer pid = Map.insert attackingPlayer (toPlayer pid)

-- Bind a player under the reserved damagersController slot (CR 603.2c).
setDamagersController :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDamagersController pid = Map.insert damagersController (toPlayer pid)

-- Bind a player under the reserved putter slot (CR 110.2a, 122.6a).
setPutter :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPutter pid = Map.insert putter (toPlayer pid)

-- Bind a player under the reserved causingController slot (CR 609.1).
setCausingController :: PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCausingController pid = Map.insert causingController (toPlayer pid)

-- Bind an object under the reserved combatDamager slot (CR 510.2).
setCombatDamager :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCombatDamager oid = Map.insert combatDamager (toObject oid)

-- Bind objects under the reserved combatDamagers slot (CR 603.2c).
setCombatDamagers :: Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCombatDamagers oids = Map.insert combatDamagers (toObjects oids)

-- Bind players under the reserved damagedPlayers slot (CR 603.2c).
setDamagedPlayers :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDamagedPlayers pids = Map.insert damagedPlayers (toPlayers pids)

-- Bind players under the reserved votedWithYou slot (CR 701.38a).
setVotedWithYou :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setVotedWithYou pids = Map.insert votedWithYou (toPlayers pids)

-- Bind players under the reserved votedOtherwise slot (CR 701.38a).
setVotedOtherwise :: Set.Set PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setVotedOtherwise pids = Map.insert votedOtherwise (toPlayers pids)

-- Bind an object under the reserved mentoredCreature slot (CR 702.134c).
setMentoredCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setMentoredCreature oid = Map.insert mentoredCreature (toObject oid)

-- Bind an object under the reserved exploitedCreature slot (CR 702.110b).
setExploitedCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setExploitedCreature oid = Map.insert exploitedCreature (toObject oid)

-- Bind an object under the reserved crewedOrSaddled slot (CR 702.122b / 702.171c).
setCrewedOrSaddled :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCrewedOrSaddled oid = Map.insert crewedOrSaddled (toObject oid)

-- Bind the crewing creatures under the reserved crewers slot (CR 702.122e).
setCrewers :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setCrewers oids = Map.insert crewers (toObjects (Seq.fromList (Set.toList oids)))

-- Bind an object under the reserved attachedHost slot (CR 701.3a).
setAttachedHost :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttachedHost oid = Map.insert attachedHost (toObject oid)

-- Bind an object under the reserved attachingObject slot (CR 701.3a).
setAttachingObject :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setAttachingObject oid = Map.insert attachingObject (toObject oid)

-- Bind an object under the reserved unattachedHost slot (CR 701.3d).
setUnattachedHost :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setUnattachedHost oid = Map.insert unattachedHost (toObject oid)

-- Fold the slots a COST PAYMENT bound (Parun.Types.Payment.Paid) into a binding
-- environment. Left-biased, and harmlessly so: every key here is a reserved
-- name, which Parun.CardSpec's sweep keeps a card from declaring or binding, so
-- there is nothing of the card's to clobber.
--
-- Set-valued like a target slot, so a payment that sacrificed SEVERAL permanents
-- lands on `onlyOne`'s Nothing rather than on one of them, and a reader of the
-- whole recipient set (Parun.Engine.Resolve.crewersOf) still has it. Those
-- several are ALSO bound as a GROUP (toObjects), a payment's slot being a
-- definition rather than a target (CR 115.10a), so the Filter.Context readers,
-- which see a group but no multi-object target, see them too: CR 701.59c's "if
-- evidence was collected" after a collection of two cards is Vitu-Ghazi
-- Inspector's. Such a slot is the one kind that fills BOTH fields; they name the
-- same objects, so no reader can see them disagree.
setPaid :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPaid = Map.union

-- The objects one cost component took, bound under a reserved slot in setPaid's
-- shape.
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
-- UNIONED per slot rather than left-biased: Jarad, Golgari Lich Lord's
-- "Sacrifice a Swamp and a Forest" is two Sacrifice components writing one
-- reserved name, and what that names is the pair -- which onlyOne then declines
-- to read as a single object, rather than silently answering with whichever
-- component was paid first. Amounts are SUMMED for the same reason, and spent
-- mana is appended: several payers paying one offer (payOffers) spent all of it.
mergePaid :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
mergePaid =
  let recipientsOf b = Maybe.fromMaybe Set.empty (Binding.targets b)
      merge a b =
        (paidRecipients (Set.union (recipientsOf a) (recipientsOf b)))
          { Binding.amount = Foldable.asum [(+) <$> Binding.amount a <*> Binding.amount b, Binding.amount a, Binding.amount b],
            Binding.mana = Foldable.asum [(\x y -> Mana.MkMana (Mana.unwrap x <> Mana.unwrap y)) <$> Binding.mana a <*> Binding.mana b, Binding.mana a, Binding.mana b]
          }
   in Map.unionWith merge

-- CR 118.12 / 603.2: the reserved slot a resolution-time payment binds the
-- mana it spent under (Parun.Engine.Cost.payReadingThen), and a trigger of
-- the act that payment marks binds it under too (PayGate.marks, eventBindings):
-- Balduvian Fallen's "spent this way", read by Quantity.AgainstSlot.
paidMana :: SlotName.SlotName
paidMana = SlotName.MkSlotName (Text.pack "manaSpentThisWay")

-- Bind `spent` under paidMana; nothing for a payment that spent no mana.
setPaidMana :: Mana.Mana -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setPaidMana spent
  | Foldable.null (Mana.unwrap spent) = id
  | otherwise = Map.insert paidMana (Binding.empty {Binding.mana = Just spent})

-- Bind a number under the reserved eventAmount slot (CR 603.2).
setEventAmount :: Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setEventAmount n = Map.insert eventAmount (toAmount n)

-- Bind a roll's total under the reserved rollTotal slot; nothing for an event
-- that is no numbered roll.
setRollTotal :: Maybe Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setRollTotal = maybe id (Map.insert rollTotal . toAmount)

-- Bind the kinds of counter an event moved, and how many of each, under the
-- reserved thoseKinds slot.
setThoseKinds :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setThoseKinds ks = Map.insert thoseKinds Binding.empty {Binding.kinds = Just ks}

-- The tally of counters bound under `slot`, Nothing where the slot binds none.
kindsOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
kindsOf slot = Binding.kinds <=< Map.lookup slot

-- The modes chosen for a spell, read from its binding environment. Empty when
-- absent (defensive; cast always stamps it, forced or prompted).
modesOf :: Map.Map SlotName.SlotName Binding.Binding -> Seq.Seq ModeIndex.ModeIndex
modesOf m = Maybe.fromMaybe Seq.empty (Binding.modes =<< Map.lookup chosenModes m)

-- Project the chosen targets (CR 601.2c) out of a binding environment, dropping
-- slots with no target. An empty set is dropped with them: a slot whose count
-- was announced as zero (CR 115.6) is not a filled slot, and CR 608.2b's fizzle
-- measures the filled ones.
targetsOf :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
targetsOf = Map.filter (not . Set.null) . Map.mapMaybe Binding.targets

-- The ONE object each of a binding environment's TARGET slots names, for a
-- reader that compares a slot against a single id -- Parun.Engine.Event.Match's
-- "that creature" trigger conditions. oneBySlot's object half over the
-- environment's own targets; a Filter.Context's slot map is objectsBySlot
-- below, which keeps a slot naming several.
objectSlots :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName ObjectId.ObjectId
objectSlots = objectsIn . targetsOf

-- The PLAYER each target slot names, objectSlots' twin on the other kind of
-- Recipient, and what Parun.Engine.Filter.bakeBound substitutes into a target
-- slot's CR 603.2 "that player" atom.
--
-- No CR 608.2b legality filter: the slot this is read for is `triggerPlayer`,
-- which the EVENT bound and which was never a target to become illegal.
playerSlots :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName PlayerId.PlayerId
playerSlots = playersIn . targetsOf

-- playersBySlot over a whole environment's own targets, objectsBySlot's twin
-- in slotObjects below.
slotPlayers :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId)
slotPlayers = playersBySlot . targetsOf

-- What Parun.Engine.Filter.Context's slotPlayers holds: every PLAYER each target
-- slot names, objectsBySlot's twin -- and kept apart from playerSlots because a
-- reader of the field takes the whole set and narrows it itself
-- (Parun.Engine.Count.slotPlayers), where playerSlots collapses to CR 601.2c's
-- one recipient before its reader ever sees it.
--
-- ABSENT versus EMPTY is Filter.Context's own doctrine: a key for every target
-- slot, so a slot naming only an object is here with an empty set and
-- Count.slotPlayers declines it rather than falling back to the source's
-- bindings, which for an ability is #1783's read.
playersBySlot :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId)
playersBySlot = fmap (Set.fromList . Maybe.mapMaybe Recipient.playerOf . Set.toList)

-- oneBySlot's player half, over the PROJECTED targets a resolution already
-- holds rather than over a whole environment. Parun.Engine.Resolve reads it
-- that way: its arms carry CR 601.2c's chosen recipients (already filtered by
-- CR 608.2b) rather than the object's bindings, and that is what a CR 611.2b
-- duration's condition is baked against at Parun.Engine.Expiry.arm.
playersIn :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName PlayerId.PlayerId
playersIn = Map.mapMaybe Recipient.playerOf . oneBySlot

-- oneBySlot's object half, playersIn's twin: what Parun.Engine.Quantity.bakeBound
-- bakes a HolderOfBound ... Itself to as a CR 611.2b duration begins.
objectsIn :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName ObjectId.ObjectId
objectsIn = Map.mapMaybe Recipient.objectOf . oneBySlot

-- The ONE recipient each slot of a TARGET map names: the singular read every
-- helper above narrows, so a slot naming a player and an object answers neither
-- (onlyOne's doctrine), and a slot an instruction bound to a GROUP is not in
-- the map to answer at all.
--
-- Targets only, deliberately, where recipientsBySlot below reads the whole
-- slot. The CR has no binding shape to choose between: a singular back
-- reference ("that creature", CR 608.2c) has a singular antecedent, so each
-- binder writes one object as the single shape (Resolve.bindObjects) and a
-- group only where the instruction may produce several. A singular reader of
-- a slot that can hold a group is therefore a card authored against the wrong
-- antecedent, and Parun.EffectLintSpec's "no card reads a slot a plural move
-- bound with a singular reader" rejects it -- a lint that holds only while a
-- group, even of one, answers Nothing here rather than working on the boards
-- where it happens to hold one. Parun.AbilitySlotLintSpec's "no multi-target
-- slot is read one at a time" is the same fence for a slot CR 601.2c gave
-- several targets.
oneBySlot :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Recipient.Recipient
oneBySlot = Map.mapMaybe onlyOne

-- The ONE recipient a slot names, or Nothing when it names none or several. What
-- every reader that can point at one object and no more asks of a slot -- CR
-- 601.2c lets a slot hold several, and a reader that cannot take them must not
-- silently take one of them. Parun.Engine.Filter.soleInSlot states the same
-- doctrine over a Filter.Context's whole slot.
onlyOne :: Set.Set Recipient.Recipient -> Maybe Recipient.Recipient
onlyOne rs = case Set.toList rs of
  [r] -> Just r
  _ -> Nothing

-- The amount (X) bound at a slot, if any, a negative one read as 0 (CR 107.1b).
amountOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe Natural.Natural
amountOf slot = fmap Integer.toNaturalSaturating . signedAmountOf slot

-- amountOf with a negative number kept, for a comparison or a calculation to
-- use (CR 107.1b).
signedAmountOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe Integer
signedAmountOf slot = Binding.amount <=< Map.lookup slot

-- The mana bound at a slot (Binding.paidMana's or Binding.producedMana's), if any.
manaOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe Mana.Mana
manaOf slot m = Binding.mana =<< Map.lookup slot m

-- The objects bound as a GROUP at a slot, if any. Nothing when the slot holds a
-- single target instead, or nothing at all -- so a reader that offers both shapes
-- can tell "them" from "it" without a tag.
objectsOf :: SlotName.SlotName -> Map.Map SlotName.SlotName Binding.Binding -> Maybe (Seq.Seq ObjectId.ObjectId)
objectsOf slot m = Binding.objects =<< Map.lookup slot m

-- Every GROUP binding an environment holds, keyed by slot: objectsOf over the
-- whole map, for a reader that wants them all at once rather than one name at a
-- time. objectsBySlot's group half.
groupsOf :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Seq.Seq ObjectId.ObjectId)
groupsOf = Map.mapMaybe Binding.objects

-- objectsBySlot over a whole environment's own targets, as announced: no CR
-- 608.2b re-check, which is right for every caller -- CR 603.4's
-- intervening-"if" is checked at CR 608.2a, before targets are re-checked, and
-- the rest read an announcement or a payment rather than a resolution.
slotObjects :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
slotObjects m = objectsBySlot (targetsOf m) m

-- THE answer to "what does each slot name", for every
-- Parun.Engine.Filter.Context (Parun.Engine.Projection.framedBySlots): every
-- recipient of a target slot, WHATEVER its count (CR 601.2c lets one slot hold
-- several), every member of a group (CR 115.10a) as an object recipient, and a
-- key for every slot the environment bound at all -- so an "up to one" slot
-- answered with none (CR 601.2c) is present and EMPTY, apart from a slot nobody
-- has answered yet, which is absent.
--
-- `targets` is the caller's, and WHICH targets is the one rules difference
-- between callers: the announcement's own at CR 601.2c (Parun.Engine.Target),
-- the recipients CR 608.2b left legal at resolution
-- (Parun.Engine.Resolve.Slots.effectContext). Only the KEYS of `bindings` are
-- read beside its groups, so a target CR 608.2b dropped stays dropped.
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
-- Parun.Engine.Filter.soleInSlot; IsBound and Count's OverBound take the set,
-- so Command the Dreadhorde's "those cards" is both of its targets.
objectsBySlot :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
objectsBySlot targets bindings = objectsOfSlots (recipientsBySlot targets bindings)

-- The object half of a recipient map, a slot naming no object dropped.
objectsOfSlots :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId)
objectsOfSlots = Map.filter (not . Set.null) . fmap (Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList)

-- The copy snapshot stored on an object, if any (CR 707.2): a copy effect's
-- stamp, over the object's own (`ownCopySource`).
copyOf :: Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
copyOf m = Binding.copy =<< Foldable.asum [Map.lookup copySource m, Map.lookup ownCopySource m]

-- A copy effect's stamp alone, without the object's own values beneath it
-- (CR 707.2, 613.2a).
copyEffectOf :: Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
copyEffectOf m = Binding.copy =<< Map.lookup copySource m

-- The copy stamps alone, copyOf's two slots: what a card carries onto the
-- stack as it is cast (CR 601.2a, Parun.Engine.Cast.carryCopyIntoSpell).
copyStamps :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
copyStamps m = Map.restrictKeys m (Set.fromList [copySource, ownCopySource])

-- The source's copiable values as this triggered ability was put on the stack,
-- if they were stamped (CR 702.165d).
placedSourceCopyOf :: Map.Map SlotName.SlotName Binding.Binding -> Maybe ProjectedCharacteristics.ProjectedCharacteristics
placedSourceCopyOf m = Binding.copy =<< Map.lookup placedSourceCopy m

-- Stamp them, under `placedSourceCopy` above.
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

-- These bindings as they were before `setEntryShape`.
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

-- The values `setTurnedCopy` stamped.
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
-- PC.flipped, as a stored copy row does.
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

-- CR 731.2f: a merged permanent turns face up or down, so every component
-- shows one status and the reading with every component face up becomes the
-- current one. The turned reading takes it too: a pile holding the stash is face
-- up, so its turn is face down, which CR 731.2j refuses a pile with a
-- double-faced component, so a pile that turns has no turned reading of its own.
-- Parun.Engine.Game.withFacing and Parun.Engine.Event.Merge.merge's reading of such a
-- pile with its components turned up are the callers.
unstashMergeCopy :: Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
unstashMergeCopy m = case Map.lookup upMergeSource m of
  Just up -> Map.insert ownCopySource up (Map.insert turnedCopySource up (Map.delete upMergeSource m))
  Nothing -> m

-- CR 731.2i / 707.8a / 707.10g: a merged permanent or a double-faced copy
-- transforms, so the turned reading of its own values becomes the current one,
-- its flipped reading with it, since CR 731.2h's flip component stays flipped
-- (CR 710.4). A SWAP, so turning it back restores the reading it had. It turns
-- under a later copy effect too, which keeps covering it. A merge's shown
-- reading (`shownMergeSource`) stays: it is read face down alone, and CR 731.2j
-- keeps a pile holding a face-up double-faced component from ever being turned
-- so.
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

-- Build the binding environment stamped on a stack object at cast: the chosen
-- targets, the chosen X under variableX, and any chosen modes under
-- chosenModes. The reserved names cannot collide with a target slot
-- (lint-enforced), so the merges below never actually merge; they are
-- insertWith rather than insert so a future binding kind sharing a slot keeps
-- both choices instead of clobbering one.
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

-- CR 601.2d: each divided slot's announced division, stamped beside the
-- slot's targets.
setDivisions :: Map.Map SlotName.SlotName (Map.Map Recipient.Recipient Natural.Natural) -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Binding.Binding
setDivisions divisions bindings = Map.foldrWithKey (\slot division -> Map.insertWith mergeBinding slot (Binding.empty {Binding.division = Just division})) bindings divisions

-- CR 601.2d: what each divided slot's division gave this recipient, matched by
-- referent so a recipient retagged on its way to the effect still finds its
-- part. A slot that gave it nothing has no key.
sharesOf :: Recipient.Recipient -> Map.Map SlotName.SlotName Binding.Binding -> Map.Map SlotName.SlotName Natural.Natural
sharesOf recipient = Map.mapMaybe (fmap snd . Foldable.find (Recipient.sameReferent recipient . fst) . Map.toList <=< Binding.division)

-- CR 601.2b: the counts announced beside X (Parun.Engine.Cost.announcedCounts),
-- each bound as an amount under its own slot, as `fromChoices` binds X.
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
      Binding.kinds = Foldable.asum [Binding.kinds a, Binding.kinds b]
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
          Binding.kinds = Binding.kinds binding
        }
