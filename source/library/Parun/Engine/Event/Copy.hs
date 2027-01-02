{-# LANGUAGE Safe #-}

-- The copy effects an entry or a turn face up applies (CR 707), and the
-- copiable snapshots they read.
module Parun.Engine.Event.Copy where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Choice as Choice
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
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

-- CR 707.5 / 707.4: the copying process an AsCopy rewrite performs, on each
-- event class it rides (CR 614.1c, 614.1e, 701.3a). Answers the copied object,
-- the first of several (AsCopy.count) and none for a card of the Oracle
-- reference, and the CR 707.9e counters of the clauses that applied, or Nothing
-- where no copy was made.
--
-- `batch` is the entering siblings the offer excludes (CR 614.12a), empty for a
-- turning-over or an attachment.
becomeCopyAs :: Set.Set ObjectId.ObjectId -> ReplacementCandidate.ReplacementCandidate -> AsCopy.AsCopy (GrantedAbility.Type.GrantedAbility Card.Type.Card) (Effect.Type.Effect Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> ObjectId.ObjectId -> Game.Type.Game (Maybe (Maybe ObjectId.ObjectId, [WithCounters.WithCounters]))
becomeCopyAs batch candidate asCopy oid = do
  Replacement.consume (ReplacementCandidate.identity candidate)
  gs <- State.get
  case Projection.controllerOf oid gs of
    -- Unreachable: the object is on the battlefield (an entering one is
    -- materialized before the loop runs), so controllerOf falls back to its
    -- owner.
    Nothing -> pure Nothing
    Just controller -> do
      let decider = Decide.deciderFor controller gs
      -- The eligible set is read in the replacement's own context, so a
      -- filter's "this creature" names the row's source rather than what
      -- enters.
      --
      -- CR 202.3 / 601.2h: the offer's own amount, evaluated against the
      -- replacement's source and handed to the Measures atom's EnclosingAmount
      -- operand (CR 400.7d).
      let context = Replacement.candidateContext gs candidate
          amount = AsCopy.amount asCopy >>= Quantity.evaluate (Projection.fullView gs) context gs (ReplacementCandidate.source candidate)
          bounded = context {Filter.slotAmount = const amount}
          eligible = Replacement.legalCopyTargets bounded batch (AsCopy.eligible asCopy) (AsCopy.among asCopy) oid gs
          -- CR 400.7: a card that has already moved beside this one is offered
          -- as the object it is now, the one a player can name.
          offered =
            let now = Map.fromList (fmap (\(new, old) -> (old, new)) (Map.toList (Projection.cardsMoved gs)))
             in fmap (\src -> (Map.findWithDefault src src now, src)) eligible
          -- An X is the one announced (CR 107.3m), 0 where it was not cast.
          howMany = Maybe.fromMaybe 0 (Quantity.evaluate (Projection.fullView gs) context gs (ReplacementCandidate.source candidate) (Quantity.substituteAnnouncedX (Game.announcedXOf oid gs) (AsCopy.count asCopy)))
          legal = if howMany <= 0 then [] else fmap fst offered
          boardOf = Replacement.copyBoard (AsCopy.among asCopy)
          -- A permanent is asked as one, a card as one from among the rest.
          pick = case AsCopy.among asCopy of
            CopyDomain.InZone Zone.Battlefield -> \chooser who source pool -> Prompt.ChoosePermanent chooser who source pool Seq.empty Nothing
            CopyDomain.InZone _ -> Prompt.ChooseCardFromAmong
            CopyDomain.InPile _ -> Prompt.ChooseCardFromAmong
            CopyDomain.InSlot _ -> Prompt.ChooseCardFromAmong
            CopyDomain.FlipHalf -> Prompt.ChooseCardFromAmong
            CopyDomain.Named _ -> Prompt.ChooseCardFromAmong
            CopyDomain.AtRandom _ -> Prompt.ChooseCardFromAmong
          -- CR 608.2h: a slot's object may have left since the resolution named
          -- it, and is copied as it last existed (Mystic Reflection's
          -- 2021-02-05 ruling). Every other domain's object is there by
          -- construction.
          copiedOf = case AsCopy.among asCopy of
            CopyDomain.InSlot _ -> copiedSnapshotWithLastKnown
            CopyDomain.InZone _ -> copiedSnapshot
            CopyDomain.InPile _ -> copiedSnapshot
            -- CR 710.1c: with the card's color and mana cost:
            -- docs/decisions/what-the-fire-penguin-makes-of-a-creature.md.
            CopyDomain.FlipHalf -> \src g -> Replacement.halfNaming src (copiedAlone (Projection.copiableCharacteristicsFlipped src g))
            CopyDomain.Named _ -> copiedSnapshot
            CopyDomain.AtRandom _ -> copiedSnapshot
      -- CR 108.1: a card outside the game, which nobody chooses. One the
      -- reference lacks, or a pool admitting none, makes no copy (CR 609.3).
      outside <- case AsCopy.among asCopy of
        CopyDomain.Named name -> Choice.admittedReferenceCard (AsCopy.eligible asCopy) amount name
        CopyDomain.AtRandom pool -> do
          names <- Game.ask (Prompt.ReferenceCards (AsCopy.eligible asCopy) amount Nothing (Just pool))
          drawn <- Game.drawAmong Prompt.RandomCard (ListUtils.nubOrd names)
          maybe (pure Nothing) (Choice.admittedReferenceCard (AsCopy.eligible asCopy) amount) drawn
        CopyDomain.InZone _ -> pure Nothing
        CopyDomain.InPile _ -> pure Nothing
        CopyDomain.InSlot _ -> pure Nothing
        CopyDomain.FlipHalf -> pure Nothing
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
      -- FILTERED, NOT TRUSTED. legalCopyTargets is the ONLY thing enforcing CR
      -- 614.12a's same-batch exclusion and the printed noun phrase.
      --
      -- AsCopy.count: the rest of them, different objects, and as many as there
      -- are where there are too few
      -- (docs/decisions/what-two-creature-cards-combined-into-one-become.md).
      let more taken n
            | n <= 0 = pure []
            | otherwise = do
                let left = filter (\x -> Foldable.notElem x taken) legal
                next <- Game.chooseAmong (\chooser who -> pick chooser who oid) controller left
                case next of
                  Nothing -> pure []
                  Just src -> fmap (src :) (more (src : taken) (n - 1))
      others <- maybe (pure []) (\src -> more [src] (howMany - 1)) answer
      let chosen = answer >>= \src -> List.lookup src offered
          alsoChosen = Maybe.mapMaybe (\src -> List.lookup src offered) others
          fromObject src2 g = Foldable.foldl' (\base src -> Projection.withTotal (copiedOf src (boardOf g)) base) (copiedOf src2 (boardOf g)) alsoChosen
          -- What is copied: the object, if it is one, and its copiable values.
          original = Monad.mplus (fmap (\src2 -> (Just src2, fromObject src2)) chosen) (fmap (\printingId -> (Nothing, outsideSnapshot controller printingId)) outside)
      applying <- case original of
        Nothing -> pure []
        Just (mSrc2, valuesOn) -> do
          g0 <- State.get
          -- CR 707.9b: the exceptions are applied to the snapshot on the way
          -- in, so they are part of the copy's own copiable values.
          --
          -- "This ability" is the replacement's own row, settled by `keeping`,
          -- so applyCopyExceptions is handed no ability object for it.
          --
          -- The object becoming the copy is this one (CR 707.5), or what it is
          -- attached to (CR 303.4m / 301.5f), and CR 707.9c's "retain their
          -- original values" reads its OWN copiable values, off the same board
          -- as the copied snapshot. Onto its host, the copy is a static
          -- ability's (CopyCoverage.SourceHost): it applies to whatever the
          -- Aura enchants (CR 611.3a), with the copiable values fixed as it
          -- first applies (CR 707.2c), which is now (CR 611.3c).
          -- (Parun.CopySpec's Metamorphic Alteration group)
          let copier = case AsCopy.recipient asCopy of
                CopyRecipient.ThisObject -> oid
                CopyRecipient.ItsHost -> Maybe.fromMaybe oid (Game.hostOf oid g0)
              stampWith excepted = Replacement.applyCopyExceptions (ReplacementCandidate.source candidate) Nothing (Just (copiedSnapshot copier g0)) excepted (valuesOn g0)
              -- CR 707.3: no stated ending, so the copiable values go onto
              -- the object itself, over any stored row (CR 613.7).
              stampOnto pc g = Game.supersedeStoredCopies (Set.singleton copier) g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.setCopy pc (Object.bindings o)}) copier (GameState.objects g)}
              kept = ownAbility candidate g0
              keeping exception = case exception of
                CopyException.GainThisAbility -> fmap CopyException.GainAbility kept
                _ -> [exception]
              clauses = fmap (\clause -> clause {CopyClause.exceptions = Foldable.concatMap keeping (CopyClause.exceptions clause)}) (AsCopy.clauses asCopy)
              -- CR 707.9f: judged on a board where the unconditional clauses
              -- are stamped and none of the conditional ones is. That reads
              -- "other exceptions" as the unconditional ones, which agrees with
              -- the rule wherever no conditional clause changes what another's
              -- condition reads, as in all of data/cards. The source is this
              -- permanent, and Binding.copiedObject names what it copies.
              hypothetical = stampOnto (stampWith (foldMap CopyClause.exceptions (filter (Maybe.isNothing . CopyClause.condition) clauses))) g0
              framing = candidate {ReplacementCandidate.slots = foldMap (Map.singleton Binding.copiedObject . Set.singleton . Recipient.ToObject) mSrc2 <> ReplacementCandidate.slots candidate}
              holds = Condition.holds (Projection.fullView hypothetical) (Replacement.candidateContext hypothetical framing) hypothetical copier
              applies clause = Foldable.all holds (CopyClause.condition clause)
              held = filter applies clauses
          -- CR 614.12a: chosen as it enters, once it is known what is copied.
          settled <- traverse (Choice.settleChosenColors controller oid) (foldMap CopyClause.exceptions held)
          let stamped = stampWith settled
          State.modify' $ \g -> case AsCopy.duration asCopy of
            Nothing -> case AsCopy.recipient asCopy of
              CopyRecipient.ThisObject -> stampOnto stamped g
              -- CR 611.3b: the row has no expiry of its own: read only while
              -- the source is phased in (Game.copyCovers, CR 702.26d), and
              -- dropped once it is gone (Expiry.sweepConditional).
              --
              -- CR 607.2d: the row replaces one an earlier choice of this
              -- source wrote. A regression fence: the new row is prepended, so
              -- it wins latestStoredCopy's tie either way.
              CopyRecipient.ItsHost ->
                let (ts, g1) = Game.freshTimestamp g
                    row = ActiveCopy.MkActiveCopy {ActiveCopy.source = oid, ActiveCopy.timestamp = ts, ActiveCopy.expiry = Expiry.Type.Never, ActiveCopy.covers = CopyCoverage.SourceHost Map.empty, ActiveCopy.snapshot = stamped, ActiveCopy.turned = Nothing, ActiveCopy.up = Nothing}
                    earlier r = ActiveCopy.source r == oid && isHostRow (ActiveCopy.covers r)
                    isHostRow covers = case covers of
                      CopyCoverage.SourceHost _ -> True
                      CopyCoverage.Attachment _ -> True
                      CopyCoverage.These _ -> False
                 in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.copyEffects = row : filter (not . earlier) (StoredEffects.copyEffects (GameState.stored g1))}}
            -- CR 611.2a: a stated duration stores the copy as a row that can
            -- end. The object is the row's source, which is "this creature".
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
      Foldable.for_ original $ \(mSrc2, _) -> do
        -- CR 707.9g: a linked trigger an EARLIER copy effect on this object
        -- armed no longer triggers; then this row's own is armed, with the
        -- copied object bound for its effects.
        let linkedEarlier entry = DelayedTrigger.source entry == oid && Map.member Binding.copiedObject (DelayedTrigger.bindings entry)
        State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.delayedTriggers = Seq.filter (not . linkedEarlier) (StoredEffects.delayedTriggers (GameState.stored g))}})
        Foldable.for_ (Replacement.linkedTrigger (AsCopy.whenYouDo asCopy)) $ \linked ->
          State.modify' (\g -> Delayed.armDelayed DelayedKind.Ordinary linked (Projection.delayedSnapshotOf oid g) oid (Game.acquisitionOf oid g) Nothing controller (foldMap (Map.singleton Binding.copiedObject . Binding.toObject) mSrc2) (Just TurnWindow.AnyTurn) Nothing g)
      -- CR 707.9e / 122.1: copied counters, read off the copied permanent as
      -- the copy is made, ride the printed rows' funnel and are taken back with
      -- them
      -- (docs/decisions/whether-dominion-saboteurs-copied-counters-are-a-cr-707-9e-exception.md).
      gs1 <- State.get
      let countersFor mSrc2 clause =
            Maybe.maybeToList (CopyClause.counters clause)
              <> do
                Monad.guard (CopyClause.copiedCounters clause)
                src2 <- Maybe.maybeToList mSrc2
                let copied = Projection.countersOn src2 (boardOf gs1)
                Monad.guard (not (Map.null copied))
                [WithCounters.MkWithCounters (fmap (Quantity.Type.Literal . toInteger) copied)]
      pure (fmap (\(mSrc2, _) -> (mSrc2, Foldable.concatMap (countersFor mSrc2) applying)) original)

-- CR 113.2c / 707.9a: the ability a permanent's replacement row is, which "this
-- ability" in its copy exceptions names: the row, and the triggered ability of
-- its name, the other half of one printed "As ~ enters and at the beginning of
-- your upkeep" (Projection.asEntersHalfOf reads it the other way).
ownAbility :: ReplacementCandidate.ReplacementCandidate -> GameState.GameState -> [GrantedAbility.Type.GrantedAbility Card.Type.Card]
ownAbility candidate gs =
  let pc = Projection.projectWithLastKnown Map.empty (ReplacementCandidate.source candidate) gs
      halves row =
        GrantedAbility.Type.Replacement row
          : fmap GrantedAbility.Type.Triggered (filter (\t -> Maybe.isJust (TriggeredAbility.name t) && TriggeredAbility.name t == PrintedReplacement.name row) (PC.triggeredAbilities pc))
   in foldMap halves (Foldable.find ((== ReplacementCandidate.effect candidate) . PrintedReplacement.effect) (PC.replacementEffects pc))

-- CR 707.13 / 400.11: a copy of this printing created outside the game, owned
-- by the player told to create it (CR 112.2a), in no zone's membership.
-- Object.zone holds Zone.Graveyard as a placeholder: the offer and cast road
-- must read Game.zoneOf instead.
mintOutside :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
mintOutside pid printingId gs =
  let (oid, gs1) = Game.freshObjectId gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj = Object.new pid (Source.OfCardCopy printingId) Zone.Graveyard ts
   in ( oid,
        gs2
          { GameState.objects = Map.insert oid obj (GameState.objects gs2),
            GameState.outsideCopies = Set.insert oid (GameState.outsideCopies gs2)
          }
      )

-- CR 707.2: the copiable values of this printing, read off a counterfactual
-- board that is thrown away with the read.
outsideSnapshot :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> PC.ProjectedCharacteristics
outsideSnapshot pid printingId gs = let (oid, board) = mintOutside pid printingId gs in copiedSnapshot oid board

-- CR 707.2 / 712.8b: outsideSnapshot of the printing showing its face `name`.
outsideSnapshotOf :: PlayerId.PlayerId -> CardName.CardName -> PrintingId.PrintingId -> GameState.GameState -> PC.ProjectedCharacteristics
outsideSnapshotOf pid name printingId gs =
  let (oid, board) = mintOutside pid printingId gs
   in copiedSnapshot oid board {GameState.objects = Map.adjust (\o -> o {Object.face = Just name}) oid (GameState.objects board)}

-- CR 707.2 / 202.3b / 202.3c: the copiable values a copy takes off the object it
-- copies, a permanent's or a spell's: `copiedAlone` over `facedSnapshot`.
copiedSnapshot :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiedSnapshot src gs =
  let object = Game.lookupObject src gs
   in copiedFrom (fmap Object.source object) (object >>= Object.face) gs (facedSnapshot src gs)

-- CR 202.3b: a copy of a back face has mana value 0, one with a mana cost of its
-- own included, as a card that became a back face has (Werewhat); every other
-- back face prints none, which `copiedAlone` reads. Asked of the values' names
-- too, since a copy effect over the back face leaves none of its values.
-- (data/scenarios/werewhat's a-clone-of-the-back-face-has-mana-value-0.json)
copiedFrom :: Maybe Source.Source -> Maybe CardName.CardName -> GameState.GameState -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
copiedFrom source face gs pc =
  let backNames = do
        Source.OfMeld meld <- source
        Monad.guard (Game.sourceIsBacked (Source.OfMeld meld))
        result <- Game.cardOfSource gs source
        Monad.guard (Maybe.isJust face && face == fmap Face.name (Card.backFace result))
        card <- Game.cardOfPrinting (ComponentCard.printing (NonEmpty.last (MeldSource.components meld))) gs
        Just (fmap Face.name (Card.Type.faces card))
      alone = copiedAlone pc
   in if maybe False (Foldable.any (\name -> Set.member name (PC.names pc))) backNames then alone {PC.manaValue = Just 0} else alone

-- CR 202.3a: these copiable values as something that copies them alone has
-- them. With no mana cost its mana value is 0, a copy of a back face or of a
-- melded permanent being neither (CR 202.3b, 202.3c); a double-faced token
-- keeps the number `facedSnapshot` read. (data/scenarios'
-- a-clone-of-a-transformed-token-copy-of-thraben-gargoyle-has-mana-value-0 and
-- copy's cr-202-3b-a-clone-of-*)
copiedAlone :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
copiedAlone pc =
  pc
    { PC.manaValue = if Maybe.isNothing (PC.manaCost pc) then 0 <$ PC.manaValue pc else PC.manaValue pc,
      PC.flipped = fmap copiedAlone (PC.flipped pc)
    }

-- `copiedSnapshot` with the copied object's own mana value, which a back face
-- takes from its front (CR 712.6d).
--
-- Status is not copied (CR 707.2), so this reads COUNTERFACTUAL boards: the
-- source's copiable values UNFLIPPED, and for a source whose values include a
-- flip card's alternative half its flipped reading as PC.flipped, which the
-- copy's own status then picks (CR 707.3). Face-down status is rule 707.2's
-- exception, and rides both boards unchanged.
facedSnapshot :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
facedSnapshot src gs =
  let stampedOn = copiedReading src
   in (stampedOn (Game.withFlipped False src gs))
        { PC.flipped =
            if Game.hasFlipHalf src gs
              then Just (stampedOn (Game.withFlipped True src gs))
              else Nothing
        }

-- One of `facedSnapshot`'s two readings: the copiable values off this board.
--
-- CR 719.3d: a copy of a permanent that was a prototyped spell answers as one
-- whatever values it copied, so a copy of one that is face down (CR 708.2) or a
-- copy of something else (CR 707.2) is one too.
copiedReading :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiedReading src gs =
  let snapshot = Projection.copiableCharacteristics src gs
   in snapshot {PC.prototyped = PC.prototyped snapshot || Foldable.any Object.prototyped (Game.lookupObject src gs)}

-- CR 608.2h: `copiedSnapshot` for an object that may already be gone. Only for
-- a slot's original (becomeCopyAs's CopyDomain.InSlot): elsewhere this would
-- resurrect an object that has left.
copiedSnapshotWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiedSnapshotWithLastKnown oid gs = case Game.lastKnownOf oid gs of
  Just lk -> copiedFrom (Just (LastKnown.source lk)) (LastKnown.face lk) gs (LastKnown.copiable lk)
  Nothing -> copiedSnapshot oid gs

-- CR 707.1 / 707.8a: what a token copying this object is minted with,
-- `liveCopiedToken`'s, or for an object that has already left (CR 608.2h) what
-- its last known information filed. (data/scenarios'
-- flameshadow-conjuring-copy-of-a-sacrificed-enduring-angel-transforms and
-- flameshadow-conjuring-copy-of-a-bounced-hollowhenge-huntmaster-turns-by-day)
copiedToken :: ObjectId.ObjectId -> GameState.GameState -> TokenCopy.TokenCopy
copiedToken oid gs = case Game.lastKnownOf oid gs of
  Just lk -> TokenCopy.MkTokenCopy (LastKnown.copiable lk) (LastKnown.turned lk) (LastKnown.face lk)
  Nothing -> liveCopiedToken oid gs

-- CR 707.1 / 707.8a: `copiedToken` off the object itself: its copiable values,
-- and for a double-faced object the face it shows and its other face's values,
-- read off a board with it turned over, so a copy effect over it carries to
-- both faces. Its back face has its front face's mana value (CR 202.3b,
-- 712.6d): docs/decisions/what-mana-value-a-transformed-token-copy-has.md.
-- Neither for an object that would not turn, nor for a merged permanent, which
-- is not double-faced (CR 731.2i) and whose copy is minted on one face
-- (`copiedTokenCard`).
liveCopiedToken :: ObjectId.ObjectId -> GameState.GameState -> TokenCopy.TokenCopy
liveCopiedToken oid gs =
  let turning = Game.lookupObject oid gs >>= \object -> if Seq.null (Game.mergeComponentsOf (Object.source object)) then object <$ Game.turnedObject object gs else Nothing
   in TokenCopy.MkTokenCopy
        { TokenCopy.values = (if Maybe.isJust turning then facedSnapshot else copiedSnapshot) oid gs,
          TokenCopy.turned = fmap (const (facedSnapshot oid (Game.withFaceTurned oid gs))) turning,
          TokenCopy.face = Game.shownFace =<< turning
        }

-- CR 707.8a / 731.2i: the card a token copying this object is minted on. A copy
-- of a merged permanent is not double-faced, so its topmost component's card is
-- cut to the face that component shows. (data/scenarios/mutate's
-- cr-731-2i-707-8a-a-cackling-counterpart-copy-of-a-merged-huntmaster-stays-huntmaster-by-day)
copiedTokenCard :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
copiedTokenCard oid gs = case Game.sourceOfWithLastKnown oid gs of
  Just (Source.OfMerge (top :| _)) -> Card.singleFacedAt (ShownComponent.face top) <$> Game.cardOfWithLastKnown oid gs
  -- A third side turns to nothing, so its copy has that side alone
  -- (docs/decisions/what-a-tokens-third-side-is.md).
  Just (Source.OfToken _)
    | Just card <- Game.cardOfWithLastKnown oid gs,
      Card.isThreeSided card ->
        Just (Card.singleFacedAt (maybe (Object.face =<< Game.lookupObject oid gs) LastKnown.face (Game.lastKnownOf oid gs)) card)
  _ -> Game.cardOfWithLastKnown oid gs
