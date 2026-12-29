{-# LANGUAGE Safe #-}

-- What an entry carries besides its move: stored entry effects, auras seated
-- as they enter, CR 607 payments a copy loses, and sacrifices owed on entry.
module Parun.Engine.Event.Entry where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Event.Library as Library
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Reveal as Reveal
import qualified Parun.Engine.Event.Step as Step
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.ArrivalEnd as ArrivalEnd
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PendingOrigin as PendingOrigin
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone

-- CR 607.5: the abilities a permanent spell entering as a copy acquires "can't be
-- linked to any other ability", so nothing paid for its own instances of a
-- keyword, nor promised for a gift, answers for a copied one, an identical one
-- included. Granted instances are no part of the copy (CR 707.2) and keep
-- theirs; Parun.Engine.Stack.settlePromises settles those. The scenarios
-- cr-607-5-prison-barricade-kicked-for-its-own-kicker-enters-as-faerie-squadron-without-counters
-- and data/scenarios/copy/cr-607-5-*-entering-as-* prove it.
unlinkLostPayments :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unlinkLostPayments oid gs = case Game.lookupObject oid gs of
  Nothing -> gs
  Just obj ->
    let granted which = case which of
          KeywordInstance.Own _ -> False
          KeywordInstance.Granted {} -> True
        paid = Map.filter (not . Map.null) (fmap (Map.filterWithKey (\which _ -> granted which)) (Object.paidCosts obj))
        promise choice = case choice of
          PlayerChoice.Promised _ which -> granted which
          PlayerChoice.ChosenPlayer _ -> True
          PlayerChoice.OtherChosenPlayers _ -> True
          PlayerChoice.SecretChooser -> True
          PlayerChoice.Targeted {} -> True
        promises = fmap (Map.filterWithKey (\choice _ -> promise choice)) (ObjectChoices.players (Object.chosen obj))
        -- A payment naming no instance was for the spell's own: nothing
        -- grants the other keywords linksCastPayment lists with a part that
        -- functions on the battlefield (CR 400.7b). The scenario
        -- cr-400-7b-an-air-elemental-evoked-under-ashling-entering-as-grizzly-bears-is-sacrificed
        -- proves the granted half.
        castKept keyword = not (Keyword.linksCastPayment keyword) || Foldable.any granted (Object.castInstance obj)
        castUsing = Monad.mfilter castKept (Object.castUsing obj)
        settled =
          obj
            { Object.paidCosts = paid,
              Object.chosen = (Object.chosen obj) {ObjectChoices.players = promises},
              Object.castUsing = castUsing,
              Object.castInstance = castUsing *> Object.castInstance obj
            }
     in gs {GameState.objects = Map.insert oid settled (GameState.objects gs)}

-- CR 607.5: the abilities a permanent entering as a copy acquires aren't linked
-- to what its own as-enters exile took before the copy was made (The Mimeoplasm
-- entering as Sutured Ghoul, or as another The Mimeoplasm). Those links alone:
-- CR 607.2q links the cards exiled to pay for a spell to whatever the permanent
-- it becomes has. The scenarios
-- copy/cr-607-5-the-mimeoplasm-entering-as-* prove it.
unlinkEntryExiles :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unlinkEntryExiles oid gs =
  let its link = ExileLink.source link == oid && ExileLink.ability link == Just Binding.entryExileLink
   in gs {GameState.exiledWith = Map.filter (not . its) (GameState.exiledWith gs)}

-- CR 303.4f for an object that is an Aura only once its entry loop has run --
-- Copy Enchantment entering as a copy of Unholy Strength (CR 707.5, 614.12a) --
-- or only once it is placed, under CR 611.2e's entry rider (Bronzehide Lion).
-- changeZoneAttaching's gate asks the same question BEFORE the move, of an
-- object that is already an Aura; this one asks it of whatever entered
-- unattached and is an Aura now, so a seeded Aura and one that gate already
-- seated are left alone. Read through the projection, which is where the copy
-- the loop stamped lives.
--
-- Answers False for CR 303.4g, nothing legal to enchant; the caller unmakes the
-- entry. MINUS what enters or leaves beside it (Attach.hostStands), proved by
-- the scenario
-- aura/cr-303-4g-a-copy-of-animate-dead-returned-before-the-only-creature-card-stays-in-the-graveyard.
-- data/scenarios/copy's "CR 303.4f Copy Enchantment copying a Curse enchants
-- the player its controller chooses" proves the player half (CR 702.5d).
--
-- CR 303.4f / 303.4i: `seat` is the choice the effect putting it there specified
-- (EntryRiders.attachedTo), given the entrant, the board and the legal hosts;
-- Nothing leaves it to the player it enters under.
seatEnteringAura :: Maybe (ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)) -> Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game Bool
seatEnteringAura seat batch oid = do
  gs <- State.get
  let unattached = Maybe.isNothing (Game.lookupObject oid gs >>= Object.attachedTo)
  case Projection.controllerOf oid gs of
    Just controller | unattached && Set.member Subtype.Aura (Projection.subtypesOf oid gs) -> do
      let -- CR 608.2f: nor is what entered beside this one attached yet. Proved
          -- by the scenario
          -- aura/cr-303-4f-a-copy-of-daybreak-coronet-cannot-enchant-what-only-a-returning-aura-enchants.
          unarrived = Foldable.foldr (Map.adjust (\o -> o {Object.attachedTo = Nothing})) (GameState.objects gs) batch
          board = gs {GameState.battlefield = Set.difference (GameState.battlefield gs) batch, GameState.objects = unarrived}
          hosts = filter (Attach.hostStands batch gs) (Attach.entryHostsFor controller oid board)
      chosen <- case seat of
        Nothing -> Attach.chooseEntryHost controller oid hosts
        Just choose -> choose oid board hosts
      -- THE TAG the enchant slot produced, for changeZoneAttaching's reason:
      -- Sba.stillLegalEnchant compares the (pool, tag) pair.
      case chosen >>= \h -> Attach.entryAttachmentFor controller oid h board of
        Nothing -> pure False
        Just recipient -> do
          State.modify' $ \g -> g {GameState.objects = Map.adjust (\o -> o {Object.attachedTo = Just recipient}) oid (GameState.objects g)}
          pure True
    _ -> pure True

-- CR 614.12b: what each member of the batch not yet moved will have to
-- sacrifice as it enters, and out of which permanents -- read off its own rows
-- as it would exist on the battlefield (CR 614.12), under the player it enters
-- under. Only `chooser`'s: the rule constrains "that player"'s choices by the
-- costs of that player's effects, so another player's unpayable member narrows
-- nothing here. A regression fence, not a proof: no effect in data/cards/ moves
-- two players' PayToEnter cards in one batch (Second Sunrise would).
pendingSacrifices :: PlayerId.PlayerId -> GameState.GameState -> [(Natural.Type.Natural, [ObjectId.ObjectId])]
pendingSacrifices chooser gs = do
  (member, controller) <- Map.toAscList (Scratch.enteringPending (GameState.scratch gs))
  Monad.guard (controller == chooser)
  Just obj <- [Game.lookupObject member gs]
  Monad.guard (Object.zone obj /= Zone.Battlefield)
  (_, ReplacementEffect.EntryR (EntryR.MkEntryR pattern_ rewrite)) <- Projection.replacementsOf Zone.Battlefield member gs
  -- CR 614.12: its own row applies to it only where it affects it alone,
  -- Replacement.matchesPrinted's entry gate.
  Monad.guard (Filter.confinedToSource pattern_)
  Monad.guard (Filter.matches (Projection.sourceContext gs (Just controller) member) (Projection.viewOfObject member gs) pattern_)
  (count, criterion) <- Maybe.maybeToList (Replacement.entryCostOf rewrite)
  pure (count, Replacement.sacrificeCandidatesOnEntry chooser member criterion gs)

-- CR 614.12b: can `chooser`'s members still to come pay for their entries out of
-- this board (pendingSacrifices), none of them with a permanent `entering`
-- names (CR 614.13a)?
pendingPayable :: (ObjectId.ObjectId -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> Bool
pendingPayable entering chooser gs = Replacement.jointlyPayable (fmap (fmap (filter (not . entering))) (pendingSacrifices chooser gs))

-- CR 614.12b: the board an entry choice would leave, for pendingPayable to read
-- before the choice is made. What was chosen can be why another permanent pays:
-- the counter a duration lasts by (endLapsed), or the Ashaya, Soul of the Wild
-- that makes a creature a Forest.
withoutPermanents :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withoutPermanents gone gs = endLapsed gs {GameState.battlefield = Set.difference (GameState.battlefield gs) gone}

withoutCounters :: Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural) -> GameState.GameState -> GameState.GameState
withoutCounters taken gs =
  endLapsed (Map.foldrWithKey (\oid kinds board -> Map.foldrWithKey (Counters.removeCountersPure Nothing oid) board kinds) gs taken)

-- CR 611.2: end each duration an entry choice has just ended ("for as long as",
-- "until this creature leaves the battlefield"), before the next member of the
-- batch reads the board. A duration yet to begin (CR 611.2b) is left for
-- Expiry.sweepConditional, which knows the resolution. The scenarios
-- cr-611-2b-a-land-sin-took-the-flood-counter-from-is-no-island-to-soldevi-excavations
-- and cr-611-2a-a-land-is-no-forest-to-heart-of-yavimaya-once-another-takes-gaea-s-liege
-- prove it.
endLapsed :: GameState.GameState -> GameState.GameState
endLapsed = Expiry.sweep Expiry.Settle

-- CR 701.27j / 304.4 / 307.4: is this entered object showing its back face, and is that
-- face an instant or sorcery? Reads Game.cardOf, the card the EntersTransformed
-- arm read to write the face: the rule asks about "the card that represents that
-- spell", and for a copy (CR 707.10g) the copied card.
showsInstantBackFace :: ObjectId.ObjectId -> GameState.GameState -> Bool
showsInstantBackFace oid gs = Maybe.fromMaybe False $ do
  shown <- Game.lookupObject oid gs >>= Object.face
  back <- Game.cardOf oid gs >>= Card.backFace
  pure (Face.name back == shown && Foldable.any (\x -> Set.member x (TypeLine.types (Face.typeLine back))) [CardType.Instant, CardType.Sorcery])

-- CR 310.9a: "as a battle enters the battlefield, its controller chooses a player
-- to be its protector." Run for every entering object, and a no-op for all but a
-- battle.
--
-- NOT a replacement effect, and the contrast with the defense counters it enters
-- beside is the rules' own. CR 310.4b says outright that a battle "has the
-- intrinsic ability 'This permanent enters with a number of defense counters on it
-- equal to its printed defense number'" and that "this ability creates a
-- replacement effect (see rule 614.1c)"; CR 310.9a says none of that. It names no
-- ability, cites no rule 614, and reads as a bare instruction about entering. So
-- the counters go through the CR 616.1 loop and this does not.
--
-- Modelling it as an EntryRewrite anyway was the first cut here, and the rules
-- were right: two intrinsic rows on one entering battle both land in
-- ReplacementBucket.Other, and CR 616.1e then has the controller ORDER them --
-- a prompt on every battle entry whose two answers reach the same board, which is
-- the engine inventing a decision the rules never offer.
--
-- After the loop rather than before it, which is the whole difference between the
-- two positions and is unobservable: nothing between them can see the object (see
-- runEntry's own note -- no Moved event yet, so no trigger scan and no
-- state-based action), and no replacement effect reads a protector. Doing it
-- second also means CR 614.12's "characteristics as it would exist on the
-- battlefield" have already settled, so a permanent that entered AS a copy of a
-- Siege (CR 707.5) designates by the copy's battle types rather than the card's.
designateProtector :: ObjectId.ObjectId -> Game.Type.Game ()
designateProtector oid = do
  gs <- State.get
  let pc = Projection.project oid gs
  Monad.when (Battle.isBattle pc) $ case Projection.controllerOf oid gs of
    -- Unreachable, and defensive for the entry rewrites' reason: the object is
    -- materialized on the battlefield before this runs, so controllerOf falls
    -- back to its owner. Designates NOBODY rather than conjuring a player -- CR
    -- 310.11 is exactly the rule for a battle with no protector, and repairs this
    -- at the next state-based action check.
    Nothing -> pure ()
    Just controller -> do
      picked <- Battle.designateProtector pc controller oid Seq.empty
      State.modify' $ \g ->
        let stamp o = o {Object.protector = picked}
         in g {GameState.objects = Map.adjust stamp oid (GameState.objects g)}

-- What replaced `oid`'s destruction, queued for the drain with `oid` under
-- Binding.sparedPermanent and the row's source under Binding.triggerSource
-- (DestructionRewrite.RunEffects, UmbraArmor), `applied` being Step.spentWith's
-- and `origin` the drain's (PendingOrigin). Nothing without a controller.
queueInstead :: PendingOrigin.PendingOrigin -> Set.Set CandidateId.CandidateId -> ReplacementCandidate.ReplacementCandidate -> ObjectId.ObjectId -> Seq.Seq (Effect.Type.Effect Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
queueInstead origin applied candidate oid effects =
  Foldable.for_ (ReplacementCandidate.controller candidate) $ \controller ->
    State.modify' $ \g ->
      g
        { GameState.stored =
            (GameState.stored g)
              { StoredEffects.pendingReplacementEffects =
                  StoredEffects.pendingReplacementEffects (GameState.stored g)
                    |> PendingReplacementEffect.MkPendingReplacementEffect
                      { PendingReplacementEffect.effects = effects,
                        PendingReplacementEffect.ifCant = Seq.empty,
                        PendingReplacementEffect.targets =
                          Map.insert Binding.sparedPermanent (Set.singleton (Recipient.ToObject oid))
                            . Map.insert Binding.triggerSource (Set.singleton (Recipient.ToObject (ReplacementCandidate.source candidate)))
                            $ ReplacementCandidate.slots candidate,
                        PendingReplacementEffect.controller = controller,
                        PendingReplacementEffect.source = ReplacementCandidate.source candidate,
                        PendingReplacementEffect.origin = origin,
                        PendingReplacementEffect.replaced = Scratch.causing (GameState.scratch g),
                        PendingReplacementEffect.amount = Nothing,
                        PendingReplacementEffect.spent = Step.spentWith candidate applied
                      }
              }
        }

-- CR 611.2e: one of the instruction's "is" effects over the permanent just
-- placed, stored as a resolution's continuous effect would be (CR 611.2a's
-- indefinite duration, CR 613.7b's fresh timestamp).
storeEntryEffect :: ObjectId.ObjectId -> GameState.GameState -> (ObjectId.ObjectId, Modification.Modification (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> GameState.GameState
storeEntryEffect entered gs (source, modification) =
  let (ts, gs1) = Game.freshTimestamp gs
      effect =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = source,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = Expiry.Type.Never,
            ContinuousEffect.modification = modification,
            ContinuousEffect.textBoxes = Nothing,
            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton entered)
          }
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = effect : StoredEffects.continuousEffects (GameState.stored gs1)}}

-- CR 400.7: a zone change is a move "from one zone to another", so an object
-- put into the zone it is already in does not change zones and stays the object
-- it was. The per-player piles compare the HOLDER against CR 400.3's
-- destination, the owner's: between CR 701.12a's ownership exchange and the
-- move, a card can sit in a graveyard that is not its owner's, and that move is
-- a real one. Parun.Types.Zone's exhaustive arms rather than a wildcard, so a
-- new zone has to answer.
--
-- A library is a pile like the others, and an ordered one (CR 401.2): staying
-- in it still puts the card where the instruction said (stayPut). Exile and the
-- command zone answer False and keep the move: they are the rules' own
-- exceptions, where the object "doesn't change zones, but it becomes a new
-- object" (CR 400.8, CR 400.10), and Game.leftOrigin is what keeps the logged
-- move from reading as a departure.
alreadyIn :: ObjectId.ObjectId -> Object.Object -> Zone.Zone -> GameState.GameState -> Bool
alreadyIn oid obj dest gs =
  let heldByOwner = Game.pileHolderOf oid gs == Just (Object.owner obj)
   in Object.zone obj == dest && case dest of
        Zone.Graveyard -> heldByOwner
        Zone.Hand -> heldByOwner
        Zone.Library -> heldByOwner
        Zone.Battlefield -> True
        Zone.Stack -> True
        Zone.Ante -> True
        Zone.Exile -> False
        Zone.Command -> False

-- CR 400.7's answer for an object put into the zone it is already in
-- (alreadyIn): nothing is logged, and outside a library it stays the object it
-- was. A library card is reordered instead (Wan Shi Tong, All-Knowing's ruling:
-- a reorder puts no card into a library) -- to the stated end, or by CR
-- 701.24a's shuffle where a redirect said so -- and answered by its id, so a
-- caller's CR 401.7 depth sinks it. A redirect to a stated end is noted for CR
-- 401.4's arrangement, as changeZoneWithCause notes one that moves (Wheel of Sun
-- and Moon over Tome Scour, Parun.ZoneChangeSpec). Every other zone answers
-- empty, nothing having moved.
--
-- CR 701.20d / 701.20e: a revealed or looked-at card that is reordered "stop[s]
-- being revealed and become[s] a new object" -- shown by a live window or by
-- this turn's log -- so it is re-minted where it now lies, still unlogged.
-- data/scenarios/zone-change's Threats Undetected scenario is the proof.
stayPut :: ObjectId.ObjectId -> Object.Object -> Zone.Zone -> LibraryPosition.LibraryPosition -> Maybe (Maybe Cause.Cause) -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
stayPut oid obj requestedDest position shuffling = case Object.zone obj of
  Zone.Library -> do
    let owner = Object.owner obj
    State.modify' (Game.insertIntoZone Zone.Library position owner oid . Game.removeFromZones oid)
    placed <- State.state (Reveal.forgetShown oid)
    -- The answer names the card a caller may log (GameEvent.Milled), so it is
    -- re-minted once shuffled (CR 701.24a).
    Foldable.for_ shuffling $ \cause -> do
      Caused.causedBy cause (Library.shuffleAroundArrivals owner)
      State.modify' (snd . Reveal.remint placed)
    Monad.when (requestedDest /= Zone.Library && Maybe.isNothing shuffling) $
      State.modify' (Record.noteArrival owner (ArrivalEnd.IntoLibrary position) (Seq.singleton placed))
    pure (Seq.singleton placed)
  _ -> pure Seq.empty

-- CR 616.1 with Lich's Mirror's ruling: objects a state-based action check
-- moves, which the effects a replacement ran in place of a loss in that check
-- are about to move too (Scratch.contested). Only one move can happen, and
-- each object's controller -- its owner off the battlefield -- chooses; the
-- answer is the set kept for the check, whose moves here are skipped.
-- ChooseRedirect's Exercises is the replacement's move, as for an optional
-- redirect. Never elided: one move fires the other's triggers and not its own.
-- Parun.ScenarioSpec's data/scenarios/game-outcome/cr-616-1-lich-s-mirror-*
-- pair proves both answers.
--
-- Asked for a whole batch at once, in APNAP order of the choosers (CR 616.1's
-- last sentence, 101.4); Parun.DepartureSpec's "CR 616.1 / 101.4 the players
-- whose permanents Lich's Mirror's reset contests choose in APNAP order"
-- proves it. An answer is recorded, so a later move of the same object is not
-- asked again.
contestedKept :: [ObjectId.ObjectId] -> Game.Type.Game (Set.Set ObjectId.ObjectId)
contestedKept oids = do
  gs <- State.get
  let contest oid = do
        source <- Monad.join (Map.lookup oid (Scratch.contested (GameState.scratch gs)))
        obj <- Game.lookupObject oid gs
        chooser <- Game.ruleChooser gs =<< Foldable.asum [Projection.controllerOf oid gs, Just (Object.owner obj)]
        pure (List.elemIndex chooser (Game.apnapOrder gs), (chooser, source, oid))
      asked = fmap snd (List.sortOn fst (Maybe.mapMaybe contest (ListUtils.nubOrd oids)))
  Foldable.for_ asked $ \(chooser, source, oid) -> do
    now <- State.get
    answer <- Game.choose (Prompt.ChooseRedirect (Decide.deciderFor chooser now) chooser source oid)
    let record = if answer == OptionalDecision.Declines then Map.insert oid Nothing else Map.delete oid
    State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.contested = record (Scratch.contested (GameState.scratch g))}})
  after <- State.gets (Scratch.contested . GameState.scratch)
  pure (Set.fromList (filter (\oid -> Map.lookup oid after == Just Nothing) oids))

-- CR 400.7k / 702.35c: "effects referencing the discarded card can find" what a
-- madness card not cast became, in a public zone: every stack object holding its
-- exile id `old`. A declared target is no such reference and stays on the object
-- CR 400.7 ended (CR 608.2b), its slots left unrenamed, a fence. No trigger waits unstacked here, CR 603.3b
-- having stacked them all ahead of this resolution.
findDeclinedMadness :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
findDeclinedMadness old new gs =
  let follow oid =
        let declared = Map.keysSet (Projection.targetSlotsOfStackObject gs oid)
            rename slot binding
              | Set.member slot declared = binding
              | otherwise = Binding.renameObject old new binding
         in Map.adjust (\obj -> obj {Object.bindings = Map.mapWithKey rename (Object.bindings obj)}) oid
   in gs {GameState.objects = Foldable.foldr follow (GameState.objects gs) (Game.allStacks gs)}

-- CR 614.1c: queue an as-enters rewrite's work for Resolve.runEntryEffects,
-- which can run effects and put a creature into combat where this module
-- cannot (StoredEffects.pendingEntryEffects).
queueEntryEffect :: PendingEntryEffect.PendingEntryEffect -> GameState.GameState -> GameState.GameState
queueEntryEffect pending g =
  g {GameState.stored = (GameState.stored g) {StoredEffects.pendingEntryEffects = StoredEffects.pendingEntryEffects (GameState.stored g) |> pending}}

-- CR 614.1c / 616.1f: run an as-enters rewrite's work where it applies, inside
-- the entry loop, so the search for applicable effects repeats over what it
-- left (a text box exchanged by Deadpool, Trading Card). Alone: what else is
-- queued (EntryRewrite.EntersAttacking's CR 508.4 entry into combat) waits for
-- the entry, a fence no scenario observes. A road whose Settle reaches no
-- resolver leaves it queued.
runEntryEffectNow :: Settle.Settle -> PendingEntryEffect.PendingEntryEffect -> Game.Type.Game ()
runEntryEffectNow settle pending = do
  let setQueue q g = g {GameState.stored = (GameState.stored g) {StoredEffects.pendingEntryEffects = q}}
  waiting <- State.gets (StoredEffects.pendingEntryEffects . GameState.stored)
  State.modify' (queueEntryEffect pending . setQueue Seq.empty)
  Settle.entryEffects settle (== PendingEntryEffect.run pending)
  State.modify' (\g -> setQueue (waiting <> StoredEffects.pendingEntryEffects (GameState.stored g)) g)
