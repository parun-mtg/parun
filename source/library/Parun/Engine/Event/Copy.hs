{-# LANGUAGE Safe #-}

-- The copy effects an entry or a turn face up applies (CR 707), and the
-- copiable snapshots they read.
module Parun.Engine.Event.Copy where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Delayed as Delayed
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

-- CR 707.5 / 707.4: the copying process an AsCopy rewrite performs, on each
-- event class it rides (CR 614.1c's entry, CR 614.1e's turning face up, CR
-- 701.3a's becoming attached): the object's controller chooses what to copy,
-- and the copiable values are written onto it. Answers the copied object and the CR 707.9e counters of the clauses
-- that applied, or Nothing where no copy was made.
-- Clone's "may" is real: Nothing leaves the object as its printed self (a 0/0,
-- which CR 704.5f then buries).
--
-- `batch` is the entering siblings the offer excludes (CR 614.12a), empty for
-- a turning-over or an attachment.
becomeCopyAs :: Set.Set ObjectId.ObjectId -> ReplacementCandidate.ReplacementCandidate -> AsCopy.AsCopy (GrantedAbility.Type.GrantedAbility Card.Type.Card) (Effect.Type.Effect Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> ObjectId.ObjectId -> Game.Type.Game (Maybe (ObjectId.ObjectId, [WithCounters.WithCounters]))
becomeCopyAs batch candidate asCopy oid = do
  Replacement.consume (ReplacementCandidate.identity candidate)
  gs <- State.get
  case Projection.controllerOf oid gs of
    -- Unreachable: the object is on the battlefield (an entering one is
    -- materialized before the loop runs), so controllerOf falls back to its
    -- owner. Defensive: make no unprompted copy choice.
    Nothing -> pure Nothing
    Just controller -> do
      let decider = Decide.deciderFor controller gs
      -- The eligible set is the CARD's, not this function's (#1512): Clone says
      -- "any creature" and Copy Enchantment "any enchantment", and the
      -- battlefield walk that supplies "on the battlefield" is
      -- legalCopyTargets'. Read in the replacement's own context, so Essence of
      -- the Wild's "this creature" names Essence rather than what enters.
      --
      -- CR 202.3 / 601.2h: the offer's own amount, evaluated against the
      -- replacement's source and handed to the Measures atom's EnclosingAmount
      -- operand (Mockingbird's "the amount of mana spent to cast this
      -- creature", read off the entering object, CR 400.7d).
      let context = Replacement.candidateContext gs candidate
          bounded = context {Filter.slotAmount = const (AsCopy.amount asCopy >>= Quantity.evaluate (Projection.fullView gs) context gs (ReplacementCandidate.source candidate))}
          eligible = Replacement.legalCopyTargets bounded batch (AsCopy.eligible asCopy) (AsCopy.among asCopy) oid gs
          -- CR 400.7: a card that has already moved beside this one is offered
          -- as the object it is now, the one a player can name.
          offered =
            let now = Map.fromList (fmap (\(new, old) -> (old, new)) (Map.toList (Projection.cardsMoved gs)))
             in fmap (\src -> (Map.findWithDefault src src now, src)) eligible
          legal = fmap fst offered
          boardOf = Replacement.copyBoard (AsCopy.among asCopy)
          -- A permanent is asked as one, a card as one from among the rest.
          pick = case AsCopy.among asCopy of
            CopyDomain.InZone Zone.Battlefield -> \chooser who source pool -> Prompt.ChoosePermanent chooser who source pool Seq.empty Nothing
            CopyDomain.InZone _ -> Prompt.ChooseCardFromAmong
            CopyDomain.InPile _ -> Prompt.ChooseCardFromAmong
            CopyDomain.InSlot _ -> Prompt.ChooseCardFromAmong
          -- CR 608.2h: a slot's object may have left since the resolution
          -- named it, and is copied as it last existed (Mystic Reflection's
          -- 2021-02-05 ruling). Every other domain's object is there by
          -- construction.
          copiedOf = case AsCopy.among asCopy of
            CopyDomain.InSlot _ -> copiedSnapshotWithLastKnown
            CopyDomain.InZone _ -> copiedSnapshot
            CopyDomain.InPile _ -> copiedSnapshot
      answer <-
        if not (AsCopy.optional asCopy)
          then -- A printed "choose" (Metamorphic Alteration) offers no
          -- declining, so it is chooseAmong's mandatory pick: elided at one
          -- candidate, nothing at none.
            Game.chooseAmong (\chooser who -> pick chooser who oid) controller legal
          else
            if Foldable.null legal
              then -- With nothing eligible, declining is the only legal answer
              -- -- a forced selection rather than an elision of options a
              -- player could tell apart -- so the prompt is skipped rather
              -- than asked and overruled. OrTapped's reveal posture.
              -- One candidate IS still asked: the card's "may" makes
              -- declining a real fork.
                pure Nothing
              else Game.choose (Prompt.ChooseCopyTarget decider controller oid legal)
      -- FILTERED, NOT TRUSTED (#222). legalCopyTargets is the ONLY thing
      -- enforcing CR 614.12a's same-batch exclusion and the printed noun
      -- phrase, so honouring an unoffered answer would let a Clone copy a
      -- sibling token entering beside it, or a Copy Enchantment copy a
      -- creature.
      let chosen = case answer of
            Just src -> List.lookup src offered
            Nothing -> Nothing
      applying <- case chosen of
        Nothing -> pure []
        Just src2 -> do
          g0 <- State.get
          -- CR 707.9: the exceptions are applied to the snapshot on the
          -- way in, so they are part of the copy's own copiable values
          -- (CR 707.9b) rather than an effect layered over them. Only on
          -- this branch: a declined copy is no copying process, so its
          -- exceptions do not happen either.
          -- Nothing for "this ability": the copy effect here is a
          -- replacement effect, and no printed one points at itself --
          -- applyCopyExceptions records the query.
          --
          -- The object's OWN copiable values ride along for CR 707.9c's
          -- "retain their original values" (Vesuvan Doppelganger). Read here,
          -- off the same board the copied snapshot is: an entering object is
          -- materialized with no copy binding yet, so this is its printed
          -- card's reading.
          -- The object becoming the copy: this one (CR 707.5), or what it is
          -- attached to (CR 303.4m / 301.5f), whose own values CR 707.9c's
          -- exceptions read. Onto its host, the copy is Metamorphic
          -- Alteration's static ability (CopyCoverage.SourceHost): it applies
          -- to whatever the Aura enchants (CR 611.3a), with the copiable values
          -- fixed as it first applies (CR 707.2c), which is now (CR 611.3c).
          -- Parun.CopySpec's Metamorphic Alteration group proves it.
          let copier = case AsCopy.recipient asCopy of
                CopyRecipient.ThisObject -> oid
                CopyRecipient.ItsHost -> Maybe.fromMaybe oid (Game.hostOf oid g0)
              stampWith excepted = Replacement.applyCopyExceptions Nothing (Just (copiedSnapshot copier g0)) excepted (copiedOf src2 (boardOf g0))
              -- CR 707.3: no stated ending, so the copiable values go onto
              -- the object itself, over any stored row (CR 613.7).
              stampOnto pc g = Game.supersedeStoredCopies (Set.singleton copier) g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setCopy pc (Object.bindings o)}) copier (GameState.objects g)}
              clauses = AsCopy.clauses asCopy
              -- CR 707.9f: a conditional clause applies only if its condition
              -- holds of the permanent as the copy effect would make it
              -- without that clause, "taking into account any other exceptions
              -- that effect includes" -- so judged on a board where the
              -- unconditional clauses are stamped and none of the conditional
              -- ones is. That reads "other exceptions" as the unconditional
              -- ones; the two agree wherever no conditional clause changes what
              -- another's condition reads, which holds of every one in
              -- data/cards (Spark Double's and Moritte of the Frost's add
              -- counters or changeling, which no condition there reads). The
              -- source is this permanent, and Binding.copiedObject names what
              -- it copies (Undercover Operative's "if you control that
              -- creature").
              hypothetical = stampOnto (stampWith (foldMap CopyClause.exceptions (filter (Maybe.isNothing . CopyClause.condition) clauses))) g0
              framing = candidate {ReplacementCandidate.slots = Map.insert Binding.copiedObject (Set.singleton (Recipient.ToObject src2)) (ReplacementCandidate.slots candidate)}
              holds = Condition.holds (Projection.fullView hypothetical) (Replacement.candidateContext hypothetical framing) hypothetical copier
              applies clause = Foldable.all holds (CopyClause.condition clause)
              held = filter applies clauses
              stamped = stampWith (foldMap CopyClause.exceptions held)
          State.modify' $ \g -> case AsCopy.duration asCopy of
            Nothing -> case AsCopy.recipient asCopy of
              CopyRecipient.ThisObject -> stampOnto stamped g
              -- CR 611.3b: a static ability's copy applies while its source is
              -- on the battlefield, so the row has no expiry of its own. It is
              -- read only while the source is phased in (Game.copyCovers),
              -- since phasing is no zone change (CR 702.26d), and dropped once
              -- the source is gone (Expiry.sweepConditional).
              --
              -- CR 607.2d: the row replaces one an earlier choice of this source
              -- wrote, the copy being of "the last chosen card" (Dinosaur
              -- Headdress, which chooses each time it becomes attached). A
              -- regression fence: the new row is prepended, so it wins
              -- latestStoredCopy's tie with the old one either way.
              CopyRecipient.ItsHost ->
                let (ts, g1) = Game.freshTimestamp g
                    row = ActiveCopy.MkActiveCopy {ActiveCopy.source = oid, ActiveCopy.timestamp = ts, ActiveCopy.expiry = Expiry.Type.Never, ActiveCopy.covers = CopyCoverage.SourceHost Map.empty, ActiveCopy.snapshot = stamped, ActiveCopy.turned = Nothing, ActiveCopy.up = Nothing}
                    earlier r = ActiveCopy.source r == oid && isHostRow (ActiveCopy.covers r)
                    isHostRow covers = case covers of
                      CopyCoverage.SourceHost _ -> True
                      CopyCoverage.Attachment _ -> True
                      CopyCoverage.These _ -> False
                 in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.copyEffects = row : filter (not . earlier) (StoredEffects.copyEffects (GameState.stored g1))}}
            -- CR 611.2a: a stated duration (Vesuvan Shapeshifter's "until
            -- this creature is turned face down") stores the copy as a row
            -- that can end, Effect.BecomeCopy's road. The object is the
            -- row's source, which is "this creature".
            Just stated -> case Expiry.arm Nothing Map.empty controller oid stated g of
              -- CR 611.2b: the duration never started.
              Nothing -> g
              Just expiry ->
                let (ts, g1) = Game.freshTimestamp g
                    covers = case AsCopy.recipient asCopy of
                      CopyRecipient.ThisObject -> CopyCoverage.These (Set.singleton oid)
                      CopyRecipient.ItsHost -> CopyCoverage.SourceHost Map.empty
                    row = ActiveCopy.MkActiveCopy {ActiveCopy.source = oid, ActiveCopy.timestamp = ts, ActiveCopy.expiry = expiry, ActiveCopy.covers = covers, ActiveCopy.snapshot = stamped, ActiveCopy.turned = Nothing, ActiveCopy.up = Nothing}
                 in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.copyEffects = row : StoredEffects.copyEffects (GameState.stored g1)}}
          pure held
      Foldable.for_ chosen $ \src2 -> do
        -- CR 707.9g: a linked trigger an EARLIER copy effect on this object
        -- armed no longer triggers, this one being applied after it; then
        -- this row's own is armed (Replacement.linkedTrigger), on this
        -- branch alone, with the copied object bound for its effects.
        let linkedEarlier entry = DelayedTrigger.source entry == oid && Map.member Binding.copiedObject (DelayedTrigger.bindings entry)
        State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.delayedTriggers = Seq.filter (not . linkedEarlier) (StoredEffects.delayedTriggers (GameState.stored g))}})
        Foldable.for_ (Replacement.linkedTrigger (AsCopy.whenYouDo asCopy)) $ \linked ->
          State.modify' (\g -> Delayed.armDelayed DelayedKind.Ordinary linked (Projection.delayedSnapshotOf oid g) oid (Game.acquisitionOf oid g) Nothing controller (Map.singleton Binding.copiedObject (Binding.toObject src2)) (Just TurnWindow.AnyTurn) Nothing g)
      -- CR 707.9e / 122.1: Dominion Saboteur's copied counters, read off the
      -- copied permanent as the copy is made, ride the printed rows' funnel and
      -- are taken back with them
      -- (docs/decisions/whether-dominion-saboteurs-copied-counters-are-a-cr-707-9e-exception.md).
      gs1 <- State.get
      let countersFor src2 clause =
            Maybe.maybeToList (CopyClause.counters clause)
              <> do
                Monad.guard (CopyClause.copiedCounters clause)
                let copied = Projection.countersOf src2 (boardOf gs1)
                Monad.guard (not (Map.null copied))
                [WithCounters.MkWithCounters (fmap (Quantity.Type.Literal . toInteger) copied)]
      pure (fmap (\src2 -> (src2, Foldable.concatMap (countersFor src2) applying)) chosen)

-- CR 707.2 / 202.3b / 202.3c: the copiable values a copy takes off the object it
-- copies. Projection.copiableCharacteristics answers all but one of them; the
-- exception is a mana value, and only when the copied object is a nonmodal
-- double-faced permanent with its back face up, or a melded permanent.
--
-- CR 202.3b's two sentences disagree about that permanent on purpose. Its first
-- calculates the object's OWN mana value "as though it had the mana cost of its
-- front face" -- Parun.Engine.Card.manaCostFace, which is what
-- copiableCharacteristics already read -- and its second says "if a permanent or
-- spell is a copy of the back face of a nonmodal double-faced object ... the
-- mana value of the copy is 0". So the source and its copy report DIFFERENT
-- numbers, and the copy's cannot be derived from the snapshot alone: the front
-- face's cost is already folded into it and nothing left in the record says
-- which face it came off. The copied OBJECT is where that is knowable, which is
-- why the override lives at the stamp rather than in the projection.
--
-- Everything else in CR 202.3 rides through untouched, including the copy's own
-- printed cost being irrelevant (CR 707.2; CR 202.3b's parenthetical, "even if the
-- card representing that copy is itself a double-faced card") -- the snapshot is the
-- COPIED object's throughout, so a Clone that is itself a Transforming card
-- would get 0 here for the same reason a Clone printed {3}{U} does.
--
-- A copy OF A COPY needs no arm: the source's snapshot already carries whatever
-- number this wrote when it entered, and its own card and face are then no
-- longer what it reports.
--
-- CR 202.3b's rule is about "a permanent OR SPELL", and BOTH halves come through
-- here: the entry replacement stamps the permanent's snapshot, and
-- Parun.Engine.Resolve's CR 707.10 copy stamps the spell's off this same
-- function.
--
-- CR 707.2's "status ... [is] not copied" is read off two COUNTERFACTUAL
-- boards: the snapshot is the source's copiable values UNFLIPPED, and a source
-- whose values include a flip card's alternative half (Game.hasFlipHalf) adds
-- its flipped reading as PC.flipped, which the copy's own status then picks (CR
-- 707.3). So a Clone of a flipped Tok-Tok is Akki Lavarunner and can flip later.
-- Face-down status is the exception rule 707.2 names, and rides both boards
-- unchanged.
copiedSnapshot :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiedSnapshot src gs =
  let stampedOn = copiedReading src
   in (stampedOn (Game.withFlipped False src gs))
        { PC.flipped =
            if Game.hasFlipHalf src gs
              then Just (stampedOn (Game.withFlipped True src gs))
              else Nothing
        }

-- One of `copiedSnapshot`'s two readings: the copiable values off this board,
-- with CR 202.3's mana-value overrides.
copiedReading :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiedReading src gs =
  let snapshot = Projection.copiableCharacteristics src gs
      -- CR 202.3b asks whether the copiable values ARE the back face, so a
      -- copy effect over the object -- a stored row, or a stamp on an unmerged
      -- one, whose own mana value was settled when it was stamped -- leaves its
      -- shown face out of it. A merge's stamp is the exception, since its
      -- topmost component's face is what it copies (CR 731.2a), until a later
      -- copy effect replaces it. data/scenarios/copy's
      -- cr-202-3b-a-clone-of-* and Parun.MutateSpec's "CR
      -- 202.3b a Clone of a transformed pile that became a Hill Giant has mana
      -- value 4" prove it.
      copiedOver obj = case Object.source obj of
        Source.OfMerge _ -> Maybe.isJust (Game.storedCopyOf src gs) || not (Binding.mergeStampHolds (Object.bindings obj))
        -- An as-enters shape stamps the shown face's own values (CR 613.2a) and
        -- settles no mana value, so what lies beneath it answers.
        _ -> Maybe.isJust (Game.lookupLayerOne src gs >>= \one -> Game.copyStampOf one {Object.bindings = Binding.withoutEntryShape (Object.bindings one)})
      backFace = case (Game.lookupObject src gs, Game.cardOf src gs) of
        (Just obj, Just card) -> not (copiedOver obj) && Card.showsBackFace card (Game.shownFace obj)
        _ -> False
      -- CR 202.3c's second sentence, the melded twin of CR 202.3b's: "if a
      -- permanent is a copy of a melded permanent (even if that copy is
      -- represented by two other meld cards), the mana value of the copy is 0"
      -- (CR 713.5c again). Same shape as backFace above and for the same reason
      -- -- the copied object's own mana value is the sum CR 202.3c gives it
      -- (Game.manaCostFacesOf), and nothing left in the snapshot says the number
      -- came off two front faces -- so the override is made here, where the
      -- COPIED object is still in hand, rather than in the projection.
      --
      -- Game.meldComponentsOf and not componentsOf: rule 202.3c's exception is
      -- about a melded permanent, and CR 731.2a gives a merged permanent its
      -- topmost component's mana value like its every other characteristic, so
      -- a copy of one has that number rather than 0.
      --
      -- Under a copy effect the melded permanent's copiable values are the
      -- copied object's (CR 707.2), so copiedOver leaves the meld out of it.
      -- data/scenarios/meld's
      -- cr-202-3c-a-token-copy-of-a-melded-permanent-copying-a-hill-giant-has-mana-value-4
      -- proves it.
      melded = case Game.lookupObject src gs of
        Just obj -> not (copiedOver obj) && not (Seq.null (Game.meldComponentsOf (Object.source obj)))
        Nothing -> False
      -- CR 719.3d's last sentence, read whole: a copy of a permanent that was a
      -- prototyped spell answers as one whatever values it copied, so a Clone
      -- of one that is face down (CR 708.2) or a copy of something else (CR
      -- 707.2) is one too. The copied object's own record rides the snapshot
      -- beside the frame withPrototype marks.
      marked = snapshot {PC.prototyped = PC.prototyped snapshot || Foldable.any Object.prototyped (Game.lookupObject src gs)}
   in if backFace || melded then marked {PC.manaValue = Just 0} else marked

-- CR 608.2h: `copiedSnapshot` for an object that may already be gone -- the
-- record filed as it ceased, which is the same value this function would have
-- returned an instant earlier. Game.cardOfWithLastKnown is the twin fallback for
-- the card behind it, and a copy effect needs both.
--
-- A separate name rather than widening `copiedSnapshot`, for
-- Game.cardOfWithLastKnown's reason: the live reader is asked by the CR 614.1c
-- entry rewrite, whose copier and zone-domain original are present by
-- construction, and answering there for an object that is not would resurrect
-- it. Only a slot's original may be gone (becomeCopyAs's CopyDomain.InSlot).
copiedSnapshotWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiedSnapshotWithLastKnown oid gs = case Game.lastKnownOf oid gs of
  Just lk -> LastKnown.copiable lk
  Nothing -> copiedSnapshot oid gs

-- CR 707.1 / 707.8a: what a token copying this object is minted with
-- (createTokens), `liveCopiedToken`'s, or for an object that has already left
-- (CR 608.2h) what its last known information filed off that same reading.
-- data/scenarios' flameshadow-conjuring-copy-of-a-sacrificed-enduring-angel-transforms
-- and flameshadow-conjuring-copy-of-a-bounced-hollowhenge-huntmaster-turns-by-day
-- prove the latter, its other face and its shown face.
copiedToken :: ObjectId.ObjectId -> GameState.GameState -> TokenCopy.TokenCopy
copiedToken oid gs = case Game.lastKnownOf oid gs of
  Just lk -> TokenCopy.MkTokenCopy (LastKnown.copiable lk) (LastKnown.turned lk) (LastKnown.face lk)
  Nothing -> liveCopiedToken oid gs

-- CR 707.1 / 707.8a: `copiedToken` off the object itself: its copiable values,
-- `copiedSnapshot`'s, and for a double-faced object the face it shows and its
-- other face's values, `copiedSnapshot` off a board with it turned over
-- (Game.withFaceTurned), so a copy effect over it carries to both faces.
-- Neither for an object that would not turn (Game.turnedObject): a one-faced
-- card, a face-down one (CR 712.12a), a meld; nor for a merged permanent, which
-- is not double-faced (CR 731.2i) and whose copy is minted on one face
-- (`copiedTokenCard`).
liveCopiedToken :: ObjectId.ObjectId -> GameState.GameState -> TokenCopy.TokenCopy
liveCopiedToken oid gs =
  let turning = Game.lookupObject oid gs >>= \object -> if Seq.null (Game.mergeComponentsOf (Object.source object)) then object <$ Game.turnedObject object gs else Nothing
   in TokenCopy.MkTokenCopy
        { TokenCopy.values = copiedSnapshot oid gs,
          TokenCopy.turned = fmap (const (copiedSnapshot oid (Game.withFaceTurned oid gs))) turning,
          TokenCopy.face = Game.shownFace =<< turning
        }

-- CR 707.8a / 731.2i: the card a token copying this object is minted on,
-- Game.cardOfWithLastKnown's, except that a copy of a merged permanent is not
-- double-faced, so its topmost component's card is cut to the face that
-- component shows (Card.singleFacedAt). data/scenarios/mutate's
-- cr-731-2i-707-8a-a-cackling-counterpart-copy-of-a-merged-huntmaster-stays-huntmaster-by-day
-- proves it.
copiedTokenCard :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
copiedTokenCard oid gs = case Game.sourceOfWithLastKnown oid gs of
  Just (Source.OfMerge (top :| _)) -> Card.singleFacedAt (ShownComponent.face top) <$> Game.cardOfWithLastKnown oid gs
  _ -> Game.cardOfWithLastKnown oid gs
