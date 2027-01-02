{-# LANGUAGE Safe #-}

-- Bringing a new object onto the battlefield through the CR 616.1 loop:
-- tokens (CR 111), a conjured or outside card's entry, and a batch entering at
-- once.
module Parun.Engine.Event.Create where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.EntryRestriction as EntryRestriction
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Event.Entry as Entry
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Outside as Outside
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Engine.Sticker as Sticker
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DeferredLot as DeferredLot
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRefusal as EntryRefusal
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.EntrySticker as EntrySticker
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.NamedHosts as NamedHosts
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TokenLot as TokenLot
import qualified Parun.Types.Zone as Zone

-- Conjure onto the battlefield, which is an entry: this runs CR 616.1's loop
-- and records the event CR 603.6a reads. The whole batch is minted before any
-- member enters (CR 614.12) (data/scenarios/conjure/cr-110-5b-*); that the
-- entry loops see each other (enterLots' `siblingsOf`) is a regression fence.
--
-- `copied` is written onto every member BEFORE the entry loop, which could not
-- see a snapshot stamped after it (CR 614.12).
--
-- `tapped` is CR 110.5b's status. CR 508.4's combat state is the caller's to
-- apply after this returns.
--
-- CR 800.4b / 800.4d: nothing is conjured for a departed `controller`, who is
-- also the owner. The Conjure arm drops one first, so the proof drives this
-- directly (Parun.EventSpec's "CR 800.4d no card is conjured under a player who
-- has left the game").
--
-- `attached` is what the effect named as the cards' host (CR 303.4i,
-- seatSpecified), Nothing where it named none.
--
-- enterOrDefer, so a ForEach's conjures enter at once (CR 608.2f), is a
-- regression fence.
--
-- Do not split the body out: a second top-level name would be a public door
-- past the departed-player check.
conjureOntoBattlefield :: Settle.Settle -> PlayerId.PlayerId -> Card.Type.Card -> Maybe PC.ProjectedCharacteristics -> Natural.Type.Natural -> TapState.TapState -> Map.Map EntryCounter.EntryCounter Natural.Type.Natural -> Maybe NamedHosts.NamedHosts -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
conjureOntoBattlefield settle controller card copied count tapped entering attached = do
  gs <- State.get
  if Foldable.notElem controller (Game.stillPlaying gs)
    then pure Seq.empty
    else do
      printingId <- State.state (Game.intern (Printing.ofCard card))
      ids <- Monad.replicateM (Natural.toIntSaturating count) (State.state (Mint.mintCard controller (Just controller) printingId Zone.Battlefield LibraryPosition.defaultValue tapped))
      Foldable.for_ copied (\snapshot -> Foldable.traverse_ (\x -> Mint.markDuplicate x snapshot) ids)
      seated <- Foldable.null <$> seatSpecified controller attached ids
      if seated
        then do
          -- CR 122.6a: pending until the entry loop, as createTokens' are.
          Foldable.traverse_ (\x -> Monad.void (Counters.placeRiderCounters x entering)) ids
          Seq.fromList <$> enterOrDefer settle (Bookkeeping.nextTimestamp (GameState.bookkeeping gs)) [ids]
        else Seq.empty <$ State.put gs

-- CR 305.1 / 400.11b: play the land a stand-in names (`offerOutside`), its card
-- brought in onto the battlefield under `pid` with the face `shown` up (CR
-- 712.9), keeping the stand-in's identity, and spent (`spendOutside`). An
-- entry, no zone being left. A CR 614.6 redirect places it where it says, and
-- CR 614.1a's "instead" of an unpaid entry puts it into its owner's graveyard;
-- either way it was played. Answers the land as it arrived, empty where it
-- never came in.
playFromOutside :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe CardName.CardName -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
playFromOutside settle pid oid shown = do
  gs <- State.get
  case (Map.lookup oid (GameState.outsideFinds gs), Game.lookupObject oid gs) of
    (Just card, Just obj) | Just printingId <- Game.printingIdOfSource (Object.source obj) -> do
      State.modify' (Outside.forgetFound oid)
      let owner = Object.owner obj
          start = Bookkeeping.nextTimestamp (GameState.bookkeeping gs)
          spend = Outside.spendOutside owner card
          kept o = o {Object.landPlayedBy = Just pid, Object.face = shown, Object.identity = Foldable.asum [Object.identity obj, Object.identity o], Object.duplicate = Foldable.asum [Object.duplicate obj, Object.duplicate o]}
      land <- State.state (Mint.mintCard owner (Just pid) printingId Zone.Battlefield LibraryPosition.defaultValue TapState.Untapped)
      State.modify' (\g -> g {GameState.objects = Map.adjust kept land (GameState.objects g)})
      refusal <- Core.runEntry settle Nothing (Just Zone.Battlefield) Nothing Set.empty land
      case refusal of
        Nothing -> do
          State.modify' spend
          Entry.recordingAlongside settle (settleMinted start [land])
          pure (Seq.singleton land)
        Just EntryRefusal.Unpaid -> do
          State.modify' spend
          Mint.placeDiverted land Zone.Graveyard LibraryPosition.defaultValue
          pure (Seq.singleton land)
        Just diverted
          | Mint.isDiverted diverted -> Seq.singleton land <$ State.modify' spend
          | otherwise -> Seq.empty <$ Mint.unmake land
    _ -> pure Seq.empty

-- CR 111.1: settle a proposed token creation, answering who creates the tokens,
-- under whose control, and which. Nothing means none are created.
resolveTokens :: PlayerId.PlayerId -> Seq.Seq TokenLot.TokenLot -> Game.Type.Game (Maybe (PlayerId.PlayerId, PlayerId.PlayerId, Seq.Seq TokenLot.TokenLot))
resolveTokens pid lots = do
  outcome <- Core.applyReplacements (ProposedEvent.WouldCreateTokens pid pid lots)
  pure (outcome >>= Replacement.asTokens)

-- CR 111.2: create tokens with the given effect-defined characteristics, each
-- shape at its own count, under `controller`'s control. Minted from nothing, so
-- its event uses from = Battlefield, which can never read as a leave.
--
-- Plural because CR 614.1/614.16 replacements scope to the CREATION EVENT, so
-- the count is settled once up front. Every token is then materialized, and
-- only then does each run its OWN entry loop (CR 616.1g), handed the whole
-- batch, which excludes simultaneously-entering siblings from any copy choice
-- (CR 614.12a). (data/scenarios/copy's "five token Clones enter at once, each
-- choosing, and none may copy a sibling")
--
-- ANSWERS [], which every caller must read, for a departed player, for CR
-- 111.5's prohibition below, where resolveTokens declines, and where
-- seatSpecified finds no legal host.
--
-- CR 800.4b / 800.4d: a departed `controller` is checked BEFORE resolveTokens,
-- which spends CR 614.3 use counts. The PARAMETER is enough: CR 800.4a ends any
-- row that could give a token to a departed player
-- (Departure.givesControlOnEntryTo).
--
-- Do not split the body out: a second top-level name would be a public door
-- past the check.
--
-- The Maybe snapshot is for a token that is a copy of a permanent (CR 707.1;
-- `copiedToken`).
--
-- `entering` is CR 122.6a's counters the effect says each token enters with.
-- Not a whole EntryRiders: the record's other riders are answered elsewhere or
-- inert here (CR 111.2 for `under`, CR 508.4 for `attacking`, CR 712.11a for
-- `transformed`).
--
-- `stickered` is the stickers the creator puts on the first token, before any
-- enters, so its entry and every trigger see them
-- (docs/decisions/how-many-of-animate-objects-tokens-are-stickered.md).
--
-- `attached` is CR 303.4i's and CR 301.5e's "attached to", read by the caller:
-- Nothing where the effect said nothing about an attachment, else the objects
-- it named, none of them for rule 303.4i's undefined object.
--
-- `marks` is what the creating ability gives the tokens (CR 702.128b), and
-- `commanding` whether it makes each its creator's commander (CR 903.3).
--
-- Not an event bracket of its own: the caller is the one CR 608.2f event.
createTokens :: Settle.Settle -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Card.Type.Card, Maybe TokenCopy.TokenCopy, Natural.Type.Natural) -> Maybe (ShownDie.ShownDie Natural.Type.Natural) -> TapState.TapState -> Map.Map EntryCounter.EntryCounter Natural.Type.Natural -> [EntrySticker.EntrySticker] -> Maybe NamedHosts.NamedHosts -> Set.Set Designation.Designation -> Bool -> Game.Type.Game [ObjectId.ObjectId]
createTokens settle controller shapes die tapped entering stickered attached marks commanding = do
  gs <- State.get
  if Foldable.notElem controller (Game.stillPlaying gs)
    then pure []
    else do
      let originals = fmap (\(card, copy, n) -> TokenLot.MkTokenLot {TokenLot.card = card, TokenLot.copy = copy, TokenLot.count = n, TokenLot.byEffect = not (Scratch.payingOnResolution (GameState.scratch gs)), TokenLot.die = die, TokenLot.commander = commanding}) shapes
          -- Interned ONCE per lot: its tokens are copies of one set of
          -- effect-defined characteristics (CR 111.3).
          mintLot owner holder lot = do
            tokenId <- State.state (Game.intern (Printing.ofCard (TokenLot.card lot)))
            let mkObj ts =
                  (Game.tokenOfLot owner tokenId lot ts)
                    { -- CR 616.1b: under another player's control where a row
                      -- took it (Crafty Cutpurse), the creator owning it still.
                      Object.enteredUnder = if holder == owner then Nothing else Just holder,
                      -- CR 110.5b: supplied by the caller, not tapped after.
                      Object.tapped = tapped,
                      -- CR 110.5b. No effect in the pool creates a token face
                      -- down.
                      Object.facing = Facing.FaceUp,
                      -- CR 702.128b: marked from its creation, so its own CR
                      -- 614.12 entry loop already reads it.
                      Object.designations = marks
                    }
            Monad.replicateM (Natural.toIntSaturating (TokenLot.count lot)) (Mint.placeObject owner mkObj Zone.Battlefield LibraryPosition.defaultValue)
          -- CR 614.17a / 614.17d: asked amid each token's entry, so neither
          -- what is created beside it, a lot still waiting to enter
          -- (Scratch.deferredLots) included, nor a general "can't" of its own
          -- counts.
          -- (entry-restriction/cr-614-17d-a-token-of-worms-of-the-earth-*; the
          -- waiting lots are a fence)
          barredIn g toks =
            let waiting = foldMap (foldMap DeferredLot.tokens) (Scratch.deferredLots (GameState.scratch g))
                beside = Set.fromList (toks <> waiting)
                amid tok = Game.entryBoard (Game.amidEntry Nothing (Game.entryBatch beside tok g) tok g)
             in filter (\tok -> EntryRestriction.prohibited tok Zone.Battlefield (amid tok)) toks
          -- CR 111.5: a copy of an instant or sorcery card (CR 304.4, 307.4),
          -- read off the copied values and not the card behind them, which a
          -- face-down permanent's 2/2 may be.
          -- (entry-restriction/cr-111-5-*-instant-card*)
          copiesSpellCard lot = Foldable.any (Keyword.isSpellCard . PC.cardTypes . TokenCopy.values) (TokenLot.copy lot)
      -- CR 111.5: a token a prohibition would keep off the battlefield is not
      -- created. changeZoneWithCause's gate cannot see one, a token being
      -- minted straight onto the battlefield.
      --
      -- Each ORIGINAL lot is judged BEFORE resolveTokens (CR 614.17c), so no
      -- row is offered, nothing is appended and no CR 614.3 use is spent.
      -- (data/scenarios/entry-restriction's Dryad Arbor scenario)
      --
      -- MINTED AND ROLLED BACK, because Parun.Engine.Projection reads an object
      -- that exists. Nothing observes the interval: placeObject writes only
      -- GameState.objects and the zone index.
      --
      -- Zone.Battlefield is the ORIGIN passed
      -- (Parun.Types.EntryRestriction.origins): a prohibition that names
      -- off-battlefield zones cannot reach a token, one that names no zone
      -- does.
      unjudged <- State.get
      creatable <- flip Monad.filterM (NonEmpty.toList originals) $ \original -> do
        judged <- mintLot controller controller original
        refused <- State.gets (\g -> not (Foldable.null (barredIn g judged)))
        State.put unjudged
        pure (not (refused || copiesSpellCard original))
      resolved <- if Foldable.null creatable then pure Nothing else resolveTokens controller (Seq.fromList creatable)
      made <- case resolved of
        Nothing -> pure []
        Just (owner, holder, lots) -> do
          -- CR 303.4i's rollback point below, captured AFTER resolveTokens, so
          -- a rule 614.3 use a replacement spent stays spent when an Aura token
          -- is refused.
          unminted <- State.get
          -- Every lot, a CR 614.1a append's too, is minted in the one batch
          -- before any token runs its entry loop.
          byLot <- Traversable.for (Foldable.toList lots) (mintLot owner holder)
          let ids = Foldable.concat byLot
          -- CR 111.5 again, PER TOKEN: an appended token that can't enter is
          -- not created while the rest of the event is (CR 614.17d). The
          -- original lot passed above, and a replacement only scales it, so
          -- what this unmakes is an appended one.
          -- (data/scenarios/entry-restriction's Chatterfang scenario)
          barred <- State.gets (\x -> barredIn x ids)
          Foldable.traverse_ Mint.unmake barred
          let unbarred = filter (\x -> Foldable.notElem x barred) ids
          unseated <- seatSpecified controller attached unbarred
          let kept = filter (\x -> Foldable.notElem x unseated) unbarred
          -- CR 303.4i: an Aura made alone takes the whole creation with it, and
          -- one made beside other kinds only itself.
          if not (Foldable.null unseated) && Foldable.length shapes == 1
            then do
              State.put unminted
              pure []
            else do
              Foldable.traverse_ Mint.unmake unseated
              -- CR 903.3: before any entry loop, which may ask (CR 614.12;
              -- data/scenarios/commander/the-tale-of-jimothy-as-a-commander-makes-jimothy-one-as-he-enters.json).
              let crowned = filter (\x -> Foldable.elem x kept) (Foldable.concat (Maybe.mapMaybe (\(lot, toks) -> if TokenLot.commander lot then Just toks else Nothing) (zip (Foldable.toList lots) byLot)))
              State.modify' (\g -> Foldable.foldl' (flip (Commander.designateToken owner)) g crowned)
              -- CR 122.6a: into the pending map, so CR 614.16 applies inside
              -- each token's own entry loop. CR 614.12 rests on
              -- `Mint.placeObject` having materialized every token first, not
              -- on dressing the whole batch here.
              Foldable.traverse_ (\x -> Monad.void (Counters.placeRiderCounters x entering)) kept
              Foldable.for_ (take 1 kept) $ \x ->
                Foldable.for_ stickered $ \(EntrySticker.MkEntrySticker kind optional) ->
                  Sticker.place True optional controller x (Set.singleton kind) Nothing False Nothing
              let keptLots = filter (not . Foldable.null) (fmap (filter (\x -> Foldable.elem x kept)) byLot)
              enterOrDefer settle (Bookkeeping.nextTimestamp (GameState.bookkeeping unminted)) keptLots
      -- After every rollback above, and after resolveTokens, whose rows ask
      -- about the creations BEFORE this one. No caller passes zero, so the
      -- guard is a fence.
      Monad.when (Foldable.any ((> 0) . TokenLot.count) originals) (Record.noteWouldCreate controller)
      pure made

-- CR 303.4g / 303.4i: write the host the effect named onto each permanent of
-- one lot, minted but not entered, judged by Attach.attachmentFor, which also
-- re-tags the recipient into the one the permanent's OWN enchant slot offers --
-- the pair Sba.stillLegalEnchant compares against later. Answers each Aura with
-- no legal host, for the caller to unmake: a token "isn't created", and a
-- conjured card, in no zone to remain in
-- (docs/decisions/whether-conjuring-a-card-is-a-zone-change.md), is not
-- conjured:
-- conjure/cr-303-4i-perforator-crocodile-conjures-nothing-for-a-creature-with-protection-from-black
--
-- An Equipment in the same position enters unattached (CR 301.5e), and so does
-- a token of another kind made beside the Aura (CR 303.4h).
-- (cr-301-5e-arna-copies-an-equipment-unattached-once-the-attacker-dies)
--
-- NamedHosts.regardless: one with no legal host enters attached to the named one
-- all the same, for CR 704.5m to put into the graveyard (Domesticated Mammoth's
-- ruling;
-- entry-replacement/cr-704-5m-a-mammoth-with-protection-from-black-sheds-its-black-pacifism).
--
-- SEVERAL named: `controller` picks among the hosts this permanent could
-- legally enchant (CR 608.2d).
--
-- CR 303.4: an Aura ENTERS attached, so the host is written before the entry
-- loop, with no fresh timestamp (CR 701.3c's is for a permanent that MOVES onto
-- a host). settleMinted records that it became attached.
seatSpecified :: PlayerId.PlayerId -> Maybe NamedHosts.NamedHosts -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
seatSpecified controller attached kept = case attached of
  Nothing -> pure []
  Just (NamedHosts.MkNamedHosts named regardless) -> do
    minted <- State.get
    hosts <- Traversable.for kept $ \oid -> do
      let legalHosts = Maybe.mapMaybe (\destination -> Attach.attachmentFor oid destination minted) named
      picked <- Attach.chooseHost controller oid (Maybe.mapMaybe Recipient.objectOf legalHosts)
      pure
        ( oid,
          case legalHosts of
            [only] -> Just only
            [] | regardless -> Maybe.listToMaybe named
            _ -> picked >>= \host -> Foldable.find ((== Just host) . Recipient.objectOf) legalHosts
        )
    let unhostable (oid, host) = Maybe.isNothing host && Set.member (Subtype.Listed ListedSubtype.Aura) (Projection.subtypesOf oid minted)
    Foldable.for_ hosts $ \(oid, chosen) ->
      Foldable.for_ chosen $ \host ->
        State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.attachedTo = Just host}) oid (GameState.objects g)})
    pure (fmap fst (filter unhostable hosts))

-- Run the entry loops of lots minted onto the battlefield (enterLots), or,
-- inside enteringAtOnce, leave them to wait for the action's other creations
-- and enter with them as it ends.
enterOrDefer :: Settle.Settle -> Timestamp.Timestamp -> [[ObjectId.ObjectId]] -> Game.Type.Game [ObjectId.ObjectId]
enterOrDefer settle start lots = do
  deferring <- State.gets (Scratch.deferredLots . GameState.scratch)
  case deferring of
    Just pending -> do
      let lotOf lot = DeferredLot.MkDeferredLot {DeferredLot.tokens = lot, DeferredLot.attacking = Nothing, DeferredLot.blocking = Nothing}
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.deferredLots = Just (pending <> Seq.fromList (fmap lotOf lots))}})
      pure (Foldable.concat lots)
    Nothing -> enterLots settle start lots

-- CR 614.12: run the entry loops of lots of tokens or conjured cards minted
-- onto the battlefield together, answering those that entered. Every lot's
-- tokens are each loop's siblings, which is what lets none copy another.
--
-- CR 616.1 / 101.4c: the lots apply their as-enters replacements in the order
-- their seats choose, each lot asked about through its first token: one lot's
-- tokens are copies of one shape, whose orders are indistinguishable (CR
-- 616.1g).
enterLots :: Settle.Settle -> Timestamp.Timestamp -> [[ObjectId.ObjectId]] -> Game.Type.Game [ObjectId.ObjectId]
enterLots settle start lots = do
  let kept = Foldable.concat lots
      siblingsOf oid = Set.delete oid (Set.fromList kept)
      firsts = do
        lot@(first : _) <- lots
        pure (first, lot)
  orderedFirsts <- Record.orderEntries (const Nothing) (Set.fromList kept) (fmap fst firsts)
  -- CR 614.1c: each lot's as-enters effects run before the next lot's entries
  -- apply, and what follows an entry waits with the last lot's. That wait is a
  -- fence. The last lot's wait for the instruction to end, so a caller's CR
  -- 508.4 attack is made first.
  let enterLot :: [ObjectId.ObjectId] -> Game.Type.Game [(ObjectId.ObjectId, Maybe EntryRefusal.EntryRefusal)]
      enterLot = traverse (\oid -> (,) oid <$> Core.runEntry settle Nothing (Just Zone.Battlefield) Nothing (siblingsOf oid) oid)
      inOrder = Maybe.mapMaybe (\x -> List.lookup x firsts) orderedFirsts
  refusals <- Foldable.concat <$> traverse (\(i, lot) -> enterLot lot <* Monad.when (i < Foldable.length inOrder) (Settle.entryEffects settle (== EntryRun.AsEnters))) (zip [1 :: Int ..] inOrder)
  let entered = filter (\oid -> Just Nothing == List.lookup oid refusals) kept
  Foldable.traverse_
    Mint.unmake
    ( do
        (oid, Just refusal) <- refusals
        Monad.guard (not (Mint.isDiverted refusal))
        pure oid
    )
  Entry.recordingAlongside settle (settleMinted start entered)
  pure entered

-- CR 616.1 / 608.2f: run `body`, one action that may create tokens or conjure
-- cards in several calls, and enter every lot they mint at once as it ends.
-- `afterEntry` is then handed each lot, in creation order, with its tokens that
-- entered. Answers the tokens minted that did not enter, for the caller to drop
-- from what the body bound. The OUTERMOST scope wins; open it inside
-- `together`, which settles what enters here.
enteringAtOnce :: Settle.Settle -> (DeferredLot.DeferredLot -> [ObjectId.ObjectId] -> Game.Type.Game ()) -> Game.Type.Game a -> Game.Type.Game (a, Set.Set ObjectId.ObjectId)
enteringAtOnce settle afterEntry body = do
  before <- State.get
  case Scratch.deferredLots (GameState.scratch before) of
    Just _ -> fmap (\result -> (result, Set.empty)) body
    Nothing -> do
      State.put before {GameState.scratch = (GameState.scratch before) {Scratch.deferredLots = Just Seq.empty}}
      result <- body
      lots <- State.gets (Maybe.fromMaybe Seq.empty . Scratch.deferredLots . GameState.scratch)
      State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.deferredLots = Nothing}})
      let minted = Foldable.concatMap DeferredLot.tokens lots
      entered <- enterLots settle (Bookkeeping.nextTimestamp (GameState.bookkeeping before)) (fmap DeferredLot.tokens (Foldable.toList lots))
      Foldable.for_ lots (\lot -> afterEntry lot (filter (\x -> Foldable.elem x entered) (DeferredLot.tokens lot)))
      pure (result, Set.difference (Set.fromList minted) (Set.fromList entered))

-- Run after every entry loop of a batch minted onto the battlefield. CR 613.7m:
-- its stamps are ordered by the seats that control them, asked once CR 616.1b
-- has settled who that is. Then the entry events, after the entry loops so they
-- describe settled objects -- and, inside a CR 608.2f action, only once
-- `together` has settled its whole batch.
settleMinted :: Timestamp.Timestamp -> [ObjectId.ObjectId] -> Game.Type.Game ()
settleMinted start ids = do
  Restamp.settle start ids
  -- CR 603.2e: a token created attached became attached. (the card-trigger
  -- scenario named for CR 603.2e)
  Foldable.traverse_ Core.arrivedAttached ids
  deferred <- State.gets (Scratch.enteringTogether . GameState.scratch)
  case deferred of
    Just batch -> State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringTogether = Just batch {EnteringTogether.minted = EnteringTogether.minted batch <> Seq.fromList ids}}})
    -- CR 603.2c / 701.7a: one creation is one event however many tokens it
    -- makes, whether or not the caller opened a bracket.
    -- (marneus-calgar-draws-once-for-the-two-*)
    Nothing -> Record.simultaneously (Foldable.traverse_ (Record.recordMintedArrival False Zone.Battlefield) ids)
