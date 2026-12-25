{-# LANGUAGE Safe #-}

-- Who or what caused an event, and what may act on whom: the causes a
-- resolution or a replacement stamps, the becoming-a-target event, the
-- CR 700.13 crime, and a host losing what is attached to it.
module Parun.Engine.Event.Caused where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.Zone as Zone

-- CR 614.6 / 608.2f / 704.3: run what a replacement put in place of a
-- destruction as part of that destruction's one event, or a loop's action as the
-- one event it is (Resolve.Common.onOneBoard), or an offer's payments and what
-- follows from not paying (Resolve.Common.joinsPayments) as theirs
-- (Resolve.Effect.payRehearsed), whose board is `board`
-- (Snapshots.enclosingEvent): a destruction, a sacrifice or a loss of life among
-- it (an entry or damage too, once noteDeparted has run) reads its replacements off `board`, so CR 614.4's effects that existed before the
-- event apply though the event has since removed their source, and a
-- destruction among it takes `cause`. Parun.ScenarioSpec's two
-- beside-an-animated-rest-in-peace scenarios and
-- cr-614-6-hyena-umbra-destroyed-in-lich-s-mirror-s-check-is-exiled prove the
-- board, cr-122-1c-a-shield-counter-on-hyena-umbra-* the cause.
asPartOf :: GameState.GameState -> DestructionCause.DestructionCause -> Game.Type.Game a -> Game.Type.Game a
asPartOf board cause act = do
  outer <- State.gets (Snapshots.enclosingEvent . GameState.snapshots)
  let set replaced g = g {GameState.snapshots = (GameState.snapshots g) {Snapshots.enclosingEvent = replaced}}
  State.modify' (set (Just EnclosingEvent.MkEnclosingEvent {EnclosingEvent.board = set Nothing board, EnclosingEvent.cause = cause, EnclosingEvent.departed = Set.empty}))
  result <- act
  State.modify' (set outer)
  pure result

-- CR 608.2f: note what the event under way has taken off the battlefield so far
-- (EnclosingEvent.departed). Nothing to note outside one.
noteDeparted :: Game.Type.Game ()
noteDeparted = State.modify' $ \gs ->
  let gone enclosing = Set.filter (\oid -> Maybe.isNothing (Game.lookupObject oid gs)) (GameState.battlefield (EnclosingEvent.board enclosing))
      noted enclosing = enclosing {EnclosingEvent.departed = gone enclosing}
   in gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.enclosingEvent = fmap noted (Snapshots.enclosingEvent (GameState.snapshots gs))}}

-- The members a destruction reaches: still there on the live board, and not
-- indestructible on the batch's (CR 702.12b).
doomedAmong :: GameState.GameState -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
doomedAmong live gs = filter (\oid -> Maybe.isJust (Game.lookupObject oid live) && destructible oid gs)

-- CR 702.12b: can the permanent be destroyed? Read by doomedAmong and by a CR
-- 608.2d choice of what to destroy (Parun.Engine.Resolve.Common.mayBeActedOn).
destructible :: ObjectId.ObjectId -> GameState.GameState -> Bool
destructible oid gs = not (Projection.hasKeyword Keyword.Type.Indestructible oid gs)

-- CR 601.2c: record that everything just announced as a target BECAME one --
-- "the chosen objects and/or players each become a target of that spell. (Any
-- abilities that trigger when those objects ... become the target of a spell
-- trigger at this point ...)". CR 602.2b and CR 603.3d route an activated and a
-- triggered ability through the same rule, so all three announcement sites call
-- this and none of them knows what watches. Parun.Engine.Resolve's CopyStackObject arm
-- is the fourth caller and the one that announces nothing: CR 115.1 declares a
-- spell's targets as part of putting it on the stack, and CR 707.10c puts the
-- copy there with the targets its controller settled on. Its ChooseNewTargets
-- arm is the fifth, CR 115.7d's re-target of an object already on the stack.
--
-- Players are kept, CR 115.1 making a player a target in its own right: Dormant
-- Gomazoa watches its controller become one, and rule 601.2c names objects and
-- players in the same breath, so one event over a Recipient beats two events.
--
-- The KIND is passed in rather than derived. Rule 601.2c's parenthetical is about
-- spells (CR 112.1) while CR 602.2b and CR 603.3d bring CR 113.3b's and CR
-- 113.3c's abilities to the same step, and only the caller knows which it is
-- putting on the stack; the matcher that later reads this has no GameState to
-- ask.
--
-- CALLED AFTER THE ANNOUNCEMENT SUCCEEDS rather than at rule 601.2c's own
-- position in the sequence. The rule puts the trigger before the costs are paid
-- but holds the ability off the stack "until the spell has finished being cast",
-- and CR 601.2 rewinds the whole announcement if it does not.
--
-- `announced` is the state rule 601.2c left, before any cost was paid, and the
-- group's CR 603.10 sample is taken off it rather than off the state the events
-- are appended to: an activation whose cost removes the creature it also targeted
-- -- Rune-Brand Juggler sacrificing the suspected creature its own ability names
-- -- still made that creature a target while it stood. Proved by
-- data/scenarios/leaves-trigger's "Professor Hojo sees a target its own cost
-- sacrificed". It is filed as the group's whole game too (`fileBoardAfter`),
-- which Match.bearerTriggers reads, so Nowhere to Run sacrificed to pay still
-- silences the ward of what it saw become a target. Proved by data/scenarios's
-- nowhere-to-run-sacrificed-to-pay-still-keeps-ward-from-triggering.
--
-- BRACKETED, which is what makes CR 603.2c's first sentence readable: rule
-- 601.2c makes the chosen objects targets in one announcement, so every event
-- this loop records shares one Parun.Types.EventGroup and
-- Event.Trigger.oncePerBatch can collapse a batch condition to one firing.
-- Unbracketed, a batch-scoped arm is inert -- each recipient gets a group of its
-- own and fires the ability again. Per-occurrence siblings are unaffected:
-- eventTriggers keys them Nothing, so ward on two creatures still fires twice.
-- An outer bracket can hold several announcements (Hive Mind's copies);
-- Event.Binding.batchPartition splits those by targeting object.
--
-- ONE EVENT PER OBJECT OR PLAYER, however many of rule 601.2c's "target" words
-- named it: it becomes a target once. Unsettled Mariner's ruling (2019-06-14),
-- proved by its scenario's Twisted Fealty naming one creature in both slots.
--
-- `changer` is the source of a CR 115.7 change that made them targets, Nothing
-- for an announcement or a copy (BecameTarget.changedBy); `byPlayer` says
-- whether a player chose them (BecameTarget.chosen).
becameTarget :: GameState.GameState -> ObjectId.ObjectId -> StackObjectKind.StackObjectKind -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Bool -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()
becameTarget announced source kind controller changer byPlayer chosen =
  let sample = Trigger.battlefieldCandidates announced
   in Record.simultaneously . Foldable.for_ (ListUtils.nubOrdOn (\r -> (Recipient.playerOf r, Recipient.objectOf r)) (Foldable.concatMap Set.toAscList (Map.elems chosen))) $ \targeted ->
        State.modify' $
          Record.recordEventOver
            sample
            ( GameEvent.BecameTarget
                BecameTarget.MkBecameTarget
                  { BecameTarget.targeted = targeted,
                    BecameTarget.source = source,
                    BecameTarget.kind = kind,
                    BecameTarget.controller = controller,
                    BecameTarget.keyword = keywordOf source announced,
                    BecameTarget.changedBy = changer,
                    BecameTarget.chosen = byPlayer
                  }
            )
            . Record.fileBoardAfter announced

-- CR 601.2c: each of these players selected one or more targets at random
-- (Target.drewTargets), recorded for the cast, activation or trigger whose
-- announcement stood, over the board `becameTarget` samples.
selectedAtRandom :: GameState.GameState -> Set.Set PlayerId.PlayerId -> Game.Type.Game ()
selectedAtRandom announced players =
  Foldable.for_ players $ \pid ->
    State.modify' $
      Record.recordEventOver (Trigger.battlefieldCandidates announced) (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.SelectTargetAtRandom pid))
        . Record.fileBoardAfter announced

-- CR 701.9b: these cards, one instruction's or cost's of `pid`, were discarded
-- as `selection` says: a draw at random that discarded any is one
-- PlayerAction.DiscardAtRandom.
discardedBy :: (Foldable f) => CardSelection.CardSelection -> PlayerId.PlayerId -> f ObjectId.ObjectId -> Game.Type.Game ()
discardedBy selection pid discarded =
  Monad.unless (selection == CardSelection.ByChoice || Foldable.null discarded) $
    State.modify' (Record.recordEvent (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.DiscardAtRandom pid)))

-- CR 702.72c / 702.165a: the family of a keyword the source of stack object
-- `oid` has whose expansion mints the triggered ability `oid` is -- a champion
-- or backup ability. A CLASSIFICATION of the ability, never of an instruction.
-- Read off the source as it stands, or its last known information once it
-- has left (CR 113.7a): a backup creature an SBA killed before its trigger
-- was put on the stack still aims a backup ability, proved by data/scenarios's
-- mirror-shield-hoplite-copies-a-backup-ability-whose-creature-already-died.
-- An ACTIVATED ability carries the keyword that minted it (CR 702.29a's
-- cycling), stamped by Keyword.mintedBy, so it is read off the ability itself.
-- Nothing for a spell or a non-keyword ability.
keywordOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe KeywordFamily.KeywordFamily
keywordOf oid gs = case fmap Object.source (Game.lookupObject oid gs) of
  Just (Source.OfAbility minted) -> Keyword.familyOf =<< ActivatedAbility.keyword (ActivatedAbilitySource.ability minted)
  Just (Source.OfTrigger triggered) ->
    Maybe.listToMaybe
      ( do
          let src = TriggeredAbilitySource.source triggered
          (held, count) <- Map.toList (maybe (Projection.keywordsOf src gs) (PC.keywords . LastKnown.characteristics) (Game.lastKnownOf src gs))
          Monad.guard (Foldable.elem (TriggeredAbilitySource.ability triggered) (Keyword.abilitiesFor held count))
          Just family <- [Keyword.familyOf held]
          pure family
      )
  _ -> Nothing

-- CR 700.13: record a crime when what was just announced targets an opponent of
-- `criminal`, a permanent, spell or ability one controls, or a card in one's
-- graveyard. Once per spell or ability however many targets qualify, and off
-- its initial targets alone (rulings 2024-04-12), so only the three
-- announcement sites call this: a CR 707.10 copy is not cast and a CR 115.7
-- re-target announces nothing. Judged on `announced`, becameTarget's board.
committedCrime :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()
committedCrime announced source criminal chosen =
  let victim = PlayerRelation.holds (Game.teams announced) PlayerRelation.Opponent criminal
      wronged recipient = case (Recipient.playerOf recipient, Recipient.objectOf recipient) of
        (Just pid, _) -> Just pid
        (Nothing, Just oid) -> case Game.zoneOf oid announced of
          Just Zone.Battlefield -> Projection.controllerOf oid announced
          Just Zone.Stack -> Projection.controllerOf oid announced
          Just Zone.Graveyard -> fmap Object.owner (Game.lookupObject oid announced)
          _ -> Nothing
        (Nothing, Nothing) -> Nothing
   in Monad.when (Foldable.any (Foldable.any (maybe False victim . wronged)) chosen)
        . State.modify'
        . Record.recordEvent
        $ GameEvent.CommittedCrime CommittedCrime.MkCommittedCrime {CommittedCrime.player = criminal, CommittedCrime.object = source}

-- CR 701.3d: record that `subject` BECAME UNATTACHED from `host`. The funnel every
-- route rule 701.3d lists goes through but an attachment leaving the game
-- (Leave.leavingUnattachment): `Core.attach` for a move to another host, `detachIn` below for a detach that
-- leaves the permanent on the battlefield, and Core's zone-change funnel for the
-- attachment leaving the battlefield. The HOST leaving its zone reaches a bestowed
-- Aura through `unbestowFrom` below; any other attachment, and CR 800.4a's
-- departing player, waits for the state-based check, an Aura following its host
-- into the graveyard under CR 704.5m and an Equipment detaching under CR 704.5n's
-- dead-host reading.
--
-- Records only; the WRITE to Object.attachedTo stays at each site, because the
-- three do different things with it -- one overwrites it, one clears it, one lets
-- CR 400.7 take the whole object away.
--
-- Not called by Parun.Engine.Phasing, which is CR 702.26j.
--
-- CR 603.10c: `before`, the board ahead of the site's write, is filed as the one
-- the event looks back to (fileBoardBefore), which is what CR 603.2d's
-- additional triggers read. data/scenarios/cloud-midgar-mercenary proves the
-- move, `detach` and CR 704.5n routes; a departure files the same board.
unattach :: GameState.GameState -> ObjectId.ObjectId -> Recipient.Recipient -> Game.Type.Game ()
unattach before subject host =
  State.modify' $
    Record.recordEvent
      ( GameEvent.BecameUnattached
          BecameUnattached.MkBecameUnattached
            { BecameUnattached.attachment = subject,
              BecameUnattached.host = host
            }
      )
      . Record.fileBoardBefore before

-- CR 701.3d: move `subject` off whatever it is attached to, leaving it on the
-- battlefield. Attached to nothing, no event is recorded.
detach :: ObjectId.ObjectId -> Game.Type.Game ()
detach subject = do
  gs <- State.get
  detachIn gs subject

-- `detach` within a larger event that began on the board `before`, which is
-- what CR 603.10c looks back to (`unattach`). The host is read live, so a
-- permanent the same event already unattached records nothing twice.
--
-- CR 702.103f: a bestowed Aura that becomes unattached ceases to be bestowed,
-- in the same write, and whatever it is by then:
-- docs/decisions/whether-a-bestowed-permanent-that-is-no-aura-as-it-comes-off-its-host-stays-bestowed.md.
-- That ends CR 702.103b's three modifications, which the projection mints from
-- the field (Projection.bestowGathered). One way: CR 702.103a's choice is made
-- only while casting.
detachIn :: GameState.GameState -> ObjectId.ObjectId -> Game.Type.Game ()
detachIn before subject = do
  gs <- State.get
  State.put gs {GameState.objects = Map.adjust (\o -> o {Object.attachedTo = Nothing, Object.bestowed = False}) subject (GameState.objects gs)}
  Foldable.for_ (Game.lookupObject subject gs >>= Object.attachedTo) (unattach before subject)

-- CR 701.3d / 702.103f: `host` is leaving its zone, so each bestowed Aura on it
-- becomes unattached and is a creature at once, for the rest of the resolution
-- to see (CR 608.2c). An Aura leaving in the same event still leaves as one: its
-- last known information is the event's board's. The scenarios
-- aura/cr-702-103f-a-bestowed-aura-is-a-creature-for-the-rest-of-the-spell-that-destroyed-its-host
-- and aura/cr-704-8-a-bestowed-aura-destroyed-with-its-host-dies-as-no-creature
-- prove both.
--
-- Every other attachment's unattachment waits for the state-based check that
-- acts on it (Parun.Engine.Sba), since it stays what it was until then.
unbestowFrom :: GameState.GameState -> ObjectId.ObjectId -> Game.Type.Game ()
unbestowFrom before host = do
  gs <- State.get
  Foldable.for_ (Game.attachments host gs) $ \oid ->
    Monad.when (Foldable.any Object.bestowed (Game.lookupObject oid gs)) (detachIn before oid)

-- CR 611.1 / 613.11: does a rules-modifying continuous effect stop this spell or
-- ability from being countered (Spider-Punk, Prowling Serpopard)? The victim's
-- controller is the player the effect is anchored against -- CR 113.8 for an
-- ability on the stack, CR 601.2a for a spell -- and an object with no
-- controller is protected by nothing. The victim's own id rides along too, since
-- a narrowed effect names the victim's characteristics ("creature spells you
-- control can't be countered") and not only its controller.
--
-- A row on the spells its controller CAST (Thryx, the Sudden Storm) reaches every
-- player and names the caster in its filter instead (Holder.Caster).
--
-- The typed question, so this module never sees a PlayerEffect constructor;
-- Parun.Engine.PlayerEffect.cantBeCountered is where the casing lives.
--
-- Projection.controllerOf, which is what every other reader of an affected
-- object's controller already asks (PlayerEffect.matchesObject, and
-- Replacement.chooserOf for CR 616.1's chooser). For a
-- SPELL that reads the caster CR 405.4 names, off Object.enteredUnder.
protectedFromCountering :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
protectedFromCountering counterer oid gs =
  maybe False (\pid -> PlayerEffect.cantBeCountered pid counterer oid gs) (Projection.controllerOf oid gs)

-- CR 121.8's window: run `body` as the casting of a spell or the activation of
-- an ability (Parun.Engine.Cast.castSpellWith, Parun.Engine.Activate), so a card
-- drawn during it is kept face down. `turnUpKeptDraws` ends the window when the
-- spell becomes cast or the ability activated; one still open when `body`
-- returns was reversed (CR 734.1), and its cards are simply turned up -- the
-- rule defers a reveal to "after the spell becomes cast", which never came.
--
-- A window already open is left to its owner: a card drawn in a nested one is
-- drawn while the outer spell is still being cast.
--
-- CR 401.5: the window also holds back a new top card (Game.shownTop).
announcing :: Game.Type.Game a -> Game.Type.Game a
announcing body = do
  outer <- State.gets (Scratch.keptFaceDown . GameState.scratch)
  case outer of
    Just _ -> body
    Nothing -> do
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.keptFaceDown = Just Map.empty, Scratch.announcedTops = Just (Game.libraryTops g)}})
      result <- body
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.keptFaceDown = Nothing, Scratch.announcedTops = Nothing}})
      pure result

-- CR 602.2's window: run `body` as an activation, whose ability `nowActivating`
-- names once it is announced, so a move made during it records it
-- (Moved.whileActivating). The activations under way as it began are restored
-- when `body` returns, whether or not the ability became activated: one
-- reversed (CR 734.1) was still under way while it lasted
-- (docs/decisions/whether-a-reversed-craft-activation-fires-market-gnome.md).
activating :: Game.Type.Game a -> Game.Type.Game a
activating body = do
  outer <- State.gets (Scratch.activating . GameState.scratch)
  result <- body
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.activating = outer}})
  pure result

-- CR 601.2's window: run `body` as `pid`'s casting of the spell `sid`, so a
-- sacrifice made during it records it (PermanentWasSacrificed.whileCasting).
-- The casts under way as it began are restored when `body` returns, whether or
-- not the spell became cast: one reversed (CR 734.1) was still under way while
-- it lasted
-- (docs/decisions/whether-a-reversed-craft-activation-fires-market-gnome.md).
-- A cast an effect instructs (CR 608.2g) is noted as one for the same span
-- (Scratch.mustCast).
casting :: CastObligation.CastObligation -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game a -> Game.Type.Game a
casting obligation pid sid body = do
  outer <- State.gets (Scratch.casting . GameState.scratch)
  forced <- State.gets (Scratch.mustCast . GameState.scratch)
  let noted = case obligation of
        CastObligation.Mandatory -> Set.insert sid forced
        CastObligation.Optional -> forced
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.casting = (pid, sid) : outer, Scratch.mustCast = noted}})
  result <- body
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.casting = outer, Scratch.mustCast = forced}})
  pure result

-- CR 602.2: `activation` is under way, innermost (`activating`'s window).
nowActivating :: AbilityWasActivated.AbilityWasActivated -> GameState.GameState -> GameState.GameState
nowActivating activation g = g {GameState.scratch = (GameState.scratch g) {Scratch.activating = activation : Scratch.activating (GameState.scratch g)}}

-- CR 401.5's window for a special action (CR 116): run `body` as the taking of
-- one, so a library's new top card is held back until it is finished
-- (Game.shownTop). Not `announcing`, CR 121.8 keeping a drawn card face down
-- only while a spell is cast or an ability activated; a mana ability activated
-- during the action opens that window inside this one.
takingSpecialAction :: Game.Type.Game a -> Game.Type.Game a
takingSpecialAction body = do
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.actionTops = Just (Game.libraryTops g)}})
  result <- body
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.actionTops = Nothing}})
  pure result

-- CR 118.12: run `body` as the "[do something]" of a resolving "If [a player]
-- does" (True): "the action [do something] is a cost, paid when the spell or
-- ability resolves"; or (False) as no such cost, even inside one. Saved and
-- restored, so the answer reaches nothing outside the body.
payingOnResolution :: Bool -> Game.Type.Game a -> Game.Type.Game a
payingOnResolution paying body = do
  saved <- State.gets (Scratch.payingOnResolution . GameState.scratch)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.payingOnResolution = paying}})
  result <- body
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.payingOnResolution = saved}})
  pure result

-- CR 609.1 / 614.1: a replacement row's substituted event is the effect of the
-- ability that made the row, controlled by the row's controller; a substituted
-- life gain, loss or draw is substitutedCause's. See
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
candidateCause :: ReplacementCandidate.ReplacementCandidate -> Maybe Cause.Cause
candidateCause candidate = fmap (\controller -> Cause.MkCause controller (ReplacementCandidate.source candidate) Nothing Nothing) (ReplacementCandidate.controller candidate)

-- CR 614.5 / 614.6 / 609.1: the cause of a life gain, loss or draw a
-- replacement row substitutes, given the replaced event's: the spell or ability
-- that caused the replaced event, through any chain of replacements, else the
-- row's (candidateCause). See
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
substitutedCause :: ReplacementCandidate.ReplacementCandidate -> Maybe Cause.Cause -> Maybe Cause.Cause
substitutedCause candidate replaced = Foldable.asum [replaced, candidateCause candidate]

-- causedBy for what a replacement row does in a draw's place
-- (candidateCause), `body` handed the replaced draw's cause.
asRowEffect :: ReplacementCandidate.ReplacementCandidate -> (Maybe Cause.Cause -> Game.Type.Game a) -> Game.Type.Game a
asRowEffect candidate body = do
  replaced <- State.gets Game.gainOrDrawCause
  causedBy (candidateCause candidate) (body replaced)

-- CR 609.1: run `body` as the effect of the spell or ability `cause`
-- names, or with Nothing as no effect at all -- a cost's payment
-- (Parun.Engine.Cost.payComponent). Saved and restored, payingOnResolution's
-- shape, so a mana ability's effect nested inside another resolution answers
-- for itself and the outer one resumes after it.
causedBy :: Maybe Cause.Cause -> Game.Type.Game a -> Game.Type.Game a
causedBy cause = performing cause Nothing

-- CR 601.2h / 602.2b: run `body` as part of the cost of the spell or ability
-- `cause` names, which causes the life changes and draws in it and nothing
-- else (Game.instructionCause), or with Nothing as part of no spell's or ability's.
payingFor :: Maybe Cause.Cause -> Game.Type.Game a -> Game.Type.Game a
payingFor = performing Nothing

performing :: Maybe Cause.Cause -> Maybe Cause.Cause -> Game.Type.Game a -> Game.Type.Game a
performing cause paidFor body = do
  causing <- State.gets (Scratch.causing . GameState.scratch)
  paying <- State.gets (Scratch.payingFor . GameState.scratch)
  let under c p g = g {GameState.scratch = (GameState.scratch g) {Scratch.causing = c, Scratch.payingFor = p}}
  State.modify' (under cause paidFor)
  result <- body
  State.modify' (under causing paying)
  pure result

-- Why a resolving instruction's discard happens: ByEffect (CR 609.1), unless
-- it is CR 118.12's cost (payingOnResolution) -- Library of Leng's ruling,
-- "costs aren't effects". Parun.ZoneChangeSpec's Tweeze case proves it.
resolvingDiscardCause :: GameState.GameState -> DiscardCause.DiscardCause
resolvingDiscardCause gs
  | Scratch.payingOnResolution (GameState.scratch gs) = DiscardCause.Ordinary
  | otherwise = DiscardCause.ByEffect

-- Why `pid`'s resolving instruction puts counters: CR 609.1's effect, unless it
-- is CR 118.12's cost (payingOnResolution), which CR 614.16's rows do not
-- reach; see docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md.
-- resolvingDiscardCause's twin. The scenario "CR 118.12 Doubling Season does
-- not double Grub's blight" proves it.
resolvingCounterCause :: PlayerId.PlayerId -> GameState.GameState -> CounterCause.CounterCause
resolvingCounterCause pid gs
  | Scratch.payingOnResolution (GameState.scratch gs) = CounterCause.ByPayment pid
  | otherwise = CounterCause.ByEffect pid

-- CR 609.1 / 101.2: does an effect say `pid` can't be caused to perform `act`
-- on `oid` by the spell or ability `live` is following (Scratch.causing), judged
-- against `gs`'s effects? Nothing causing means nothing to prohibit: a cost
-- to cast or activate, a special action, CR 514.1's cleanup.
causedActProhibited :: CausedAct.CausedAct -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> Bool
causedActProhibited act pid live gs =
  let forbidden = Scratch.causing (GameState.scratch live) >>= \causing -> PlayerEffect.forbiddenCausing act pid causing gs
   in \oid -> Foldable.any (\reaches -> reaches oid) forbidden

-- CR 701.13a / 101.2: does an effect say the spell or ability `live` is
-- following can't cause its controller, whose effect exiles, to exile `oid`
-- (The Master, Multiplied)?
--
-- Unprinted: an exile some other player's spell or ability can't cause you to
-- perform would need who performs it, which no move records. Parun.CardSpec's
-- "no card forbids an exile another player's spell or ability causes" keeps it
-- out of card data.
exileProhibited :: GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> Bool
exileProhibited live gs oid =
  Foldable.any (\causing -> causedActProhibited CausedAct.Exile (Cause.controller causing) live gs oid) (Scratch.causing (GameState.scratch live))

-- CR 616.1 / 702.35a: which of the card's madness abilities was the replacement
-- that exiled it, and so which trigger fires -- Falkenrath Gorger's ruling,
-- "you'll choose which madness ability exiles it". The discarding player is the
-- card's owner (CR 701.9a), CR 616.1's chooser for a card in a hand.
--
-- Asked AFTER the move rather than inside the CR 616.1 loop: every madness row
-- makes the same redirect (Keyword.handReplacementsOf mints one), so the loop
-- has nothing to tell them apart by, and nothing happens between the redirect
-- and this question. The options are the SETTLED costs, since two madness
-- abilities alike in cost are indistinguishable answers (Asylum Visitor's
-- {1}{B} beside the Gorger's), and the prompt is raised only where two differ.
-- Parun.CastSpec's "CR 616.1 Bloodmad Vampire under the Gorger casts for the
-- madness cost chosen" proves it.
--
-- Unprinted: a card with two madness abilities and two faces to cast, whose
-- options would differ by face.
madnessChoice :: PlayerId.PlayerId -> ObjectId.ObjectId -> [KeywordCost.KeywordCost Keyword.Type.Keyword] -> Game.Type.Game (Maybe (KeywordCost.KeywordCost Keyword.Type.Keyword))
madnessChoice pid oid payloads = do
  gs <- State.get
  let manaCost = PC.manaCost (Projection.project oid gs)
      bySettled = Map.fromListWith (\_ kept -> kept) (fmap (\p -> (Maybe.fromMaybe (Cost.MkCost {Cost.mana = Nothing, Cost.components = []}) (Keyword.keywordCostFor manaCost p), p)) payloads)
  case Map.toAscList bySettled of
    [] -> pure Nothing
    [(_, only)] -> pure (Just only)
    offered@((_, first) : _) -> do
      answer <- Game.choose (Prompt.ChooseCost (Decide.deciderFor pid gs) pid oid (fmap (CandidateCost.plain Nothing . fst) offered) Seq.empty CostStep.Elsewhere)
      -- Reject-not-repair: an answer outside the offer keeps the first.
      pure (Just (Maybe.fromMaybe first (Map.lookup (CandidateCost.cost answer) bySettled)))
