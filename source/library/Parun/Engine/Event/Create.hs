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
import qualified Parun.Engine.EntryRestriction as EntryRestriction
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Outside as Outside
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Restamp as Restamp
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
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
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

-- The same keyword action with the BATTLEFIELD as its destination, which is the
-- one arrival that is an entry: `Mint.conjure` puts the card into a zone and
-- stops, where this runs CR 616.1's replacement loop and records the event CR
-- 603.6a's trigger scan reads.
--
-- createTokens is the model, and the whole batch is minted before any member
-- enters for that function's reason: CR 614.12 checks "the characteristics of
-- the permanent as it would exist on the battlefield", and `siblingsOf` is what
-- hands each entry loop the others. Marwyn's Kindred's "conjure a card named
-- Marwyn, the Nurturer and X cards named Llanowar Elves onto the battlefield" is
-- the printed batch of two DIFFERENT cards, which the opcode still cannot say;
-- Foundry Groundbreaker's "conjure two cards named Mishra's Foundry onto the
-- battlefield tapped" is a batch of one card twice over, and the scenario
-- data/scenarios/conjure/cr-110-5b-* reads its two arrivals. What stays a regression fence is `siblingsOf` itself:
-- no printing in data/cards/ conjures a batch whose members a CR 614.12
-- replacement would read each other through.
--
-- `copied` is `Mint.conjure`'s and carries its reason, written onto every
-- member of the batch BEFORE the entry loop: CR 614.12 reads "the
-- characteristics of the permanent as it would exist on the battlefield", so a
-- snapshot stamped after the loop would be a value the loop could not see.
--
-- CR 110.5b's tapped status is the CALLER's, read off the destination arm the
-- sentence wrote -- Lam, Storm Crane Elder states none and takes the rule's
-- untapped default, Foundry Groundbreaker states "tapped". It rides mintCard
-- rather than a tap after the mint, that function's own note saying why.
--
-- CR 508.4's combat state is the caller's to apply after this returns, as
-- createTokens' callers do: Parun.Engine.Resolve's Conjure arm hands the ids to
-- Combat.putOntoBattlefieldAttacking.
--
-- CR 110.2a's `Just controller` is correct by construction and unobservable:
-- `controller` is the CONJURER, who the Alchemy rulings make the card's OWNER
-- too (mintCard's `pid`, the same seat), and Projection.defaultControllerOf
-- answers the owner when `enteredUnder` is Nothing, so no board can tell the two
-- writings apart even where the conjurer is not the resolving controller.
--
-- CR 800.4d's guard, `Mint.conjure`'s, for the same reason and read off the
-- same parameter -- and CR 800.4b's third sentence agrees for this destination
-- once the card exists, since an object that would be put onto the battlefield
-- under a departed player's control does not arrive. `controller` is also the
-- OWNER (mintCard's `pid` below is the same seat), so one read answers both
-- rules. A departed conjurer is reachable in gameplay (Thendar, the
-- Overminer's "its controller" after that player concedes), but the Conjure arm
-- reads its conjurers through Common.apnapPlayersOf, which drops a departed
-- seat first, so Parun.EventSpec's "CR 800.4d no card is conjured under a
-- player who has left the game" drives both funnels directly, as the
-- createTokens case beside it does.
--
-- `attached` is createTokens': what the effect named as the cards' host (CR
-- 303.4i, seatSpecified), Nothing where it named none.
--
-- enterOrDefer is createTokens' too, so a ForEach's conjures enter at once (CR
-- 608.2f). A regression fence: no card in data/cards/ conjures in a loop a card
-- with an as-enters effect to order (2026-12-25).
--
-- Inline rather than delegating to a `conjureOntoBattlefieldFor` body, which is
-- createTokens' reason: the project writes no export lists, so a second
-- top-level name would be a public door past the check.
conjureOntoBattlefield :: Settle.Settle -> PlayerId.PlayerId -> Card.Type.Card -> Maybe PC.ProjectedCharacteristics -> Natural.Type.Natural -> TapState.TapState -> Maybe [Recipient.Recipient] -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
conjureOntoBattlefield settle controller card copied count tapped attached = do
  gs <- State.get
  if Foldable.notElem controller (Game.stillPlaying gs)
    then pure Seq.empty
    else do
      printingId <- State.state (Game.intern (Printing.ofCard card))
      ids <- Monad.replicateM (Natural.toIntSaturating count) (State.state (Mint.mintCard controller (Just controller) printingId Zone.Battlefield LibraryPosition.defaultValue tapped))
      Foldable.for_ copied (\snapshot -> Foldable.traverse_ (\x -> Mint.markDuplicate x snapshot) ids)
      seated <- seatSpecified controller attached ids
      if seated
        then Seq.fromList <$> enterOrDefer settle (Bookkeeping.nextTimestamp (GameState.bookkeeping gs)) [ids]
        else Seq.empty <$ State.put gs

-- CR 305.1 / 400.11b: play the land a stand-in names (`offerOutside`), its card
-- brought in onto the battlefield under `pid` with the face `shown` up (CR
-- 712.9), keeping the stand-in's identity, and spent (`spendOutside`).
-- Entering, `conjureOntoBattlefield`'s road: no zone was left. A CR 614.6 redirect places it where it says, and CR 614.1a's
-- "instead" of an unpaid entry puts it into its owner's graveyard; either way it
-- was played. Answers the land as it arrived, empty where it never came in.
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
          settleMinted start [land]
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
-- shape at its own count, under `controller`'s control, summoning-sick (CR 302.6). A token is created from
-- nothing, so changeZone cannot mint it. Uses from = Battlefield, where to == from
-- can never read as a leave, and emits the enters event so CR 603.6a triggers fire
-- on the path a resolved permanent uses.
--
-- Plural by rules requirement, not convenience: CR 614.1/614.16 replacements scope
-- to the CREATION EVENT rather than each token, so the count is settled once up
-- front. Every token is then materialized, and only then does each run its OWN
-- entry loop -- CR 616.1g's containment, since creating a token contains that
-- token entering. Each entry loop is handed the whole batch, which excludes
-- simultaneously-entering siblings from any copy choice (CR 614.12a; see
-- applyReplacementsIn for why 614.12a and not 614.13a).
--
-- A token whose text is GIVEN has empty `replacementEffects`, so its entry loop
-- returns immediately; a token copy of a Clone carries the copied permanent's own
-- `EntryR AsCopy`, which is CR 616.1g's worked example and what makes the nesting
-- observable. Parun.CopySpec's "none may copy a sibling" is the proof: deleting
-- the loop below leaves five 0/0 Clones for CR 704.5f to bury.
--
-- ANSWERS [] rather than the ids it was asked for on three roads, which every
-- caller must read: CR 800.4b's departed player and CR 111.5's prohibition below,
-- plus resolveTokens declining. Parun.Engine.Resolve's Create arm binds no slot
-- for an empty answer and Parun.Engine.Amass re-reads the board for CR 701.47b's
-- "impossible choice", so both already say the right thing.
--
-- CR 800.4b / 800.4d: no token is created for a player who has left the game. The
-- two sentences coincide by CR 111.2, which makes a token's owner and controller
-- the same player, so one guard satisfies both. Checked BEFORE resolveTokens: the
-- rule says no token is created, so nothing may be minted and nothing spent
-- getting there -- resolveTokens consumes CR 614.3 use counts.
--
-- Reading the PARAMETER rather than the final controller is sufficient, not
-- merely convenient: a CR 616.1b control row can move a token as it is created
-- or, in the entry loop below, as it enters, but CR 800.4a's second clause ends
-- such a row when its controller leaves (Departure.givesControlOnEntryTo), so no
-- surviving row can rewrite the token onto a departed player.
--
-- Inline rather than delegating to a `createTokensFor` body: the project writes no
-- export lists, so a second top-level name would be a public door past the check.
--
-- The Maybe snapshot is CR 707.1's other kind of token -- one whose text is a
-- copy of a permanent rather than given (`copiedToken`) -- and it comes
-- through this one funnel rather than a second so that CR 614.16's count
-- replacement, CR 800.4b's departed-player guard and each token's own CR 614.12
-- entry loop are the same code for both kinds.
--
-- `entering` is CR 122.6a's counters the effect says each token enters the
-- battlefield with -- CR 701.53a's incubate -- and it is passed beside `tapped`
-- rather than as a whole EntryRiders for the reason changeZoneAttaching keeps them
-- apart too: the record's other riders are answered elsewhere or are inert here
-- (CR 111.2 for `under`, CR 508.4 for `attacking`, CR 712.11a's card-only
-- scope for `transformed`), and handing this funnel the record would read as
-- though it applied them.
--
-- `attached` is CR 303.4i's and CR 301.5e's "attached to", the same way round:
-- the EntryRiders field names a slot, and the caller has already read it, so what
-- arrives here is the answer. Nothing where the effect said nothing about an
-- attachment (every other token in the pool), and otherwise the objects it
-- named: one for Preston Garvey, Minuteman's target, several for Dunbarrow
-- Revivalist's "one of them", and none for rule 303.4i's "an object ... that
-- is undefined", which Preston Garvey reaches when the seat announces zero
-- targets for its "up to one target land you control".
--
-- `marks` is CR 702.128b's embalmed, which the creating ability gives the
-- tokens (Keyword.createdMarks); empty from every other creator.
--
-- Not an event bracket of its own: the caller is the one CR 608.2f event, and
-- under Event.together the entries are recorded after this returns anyway.
createTokens :: Settle.Settle -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Card.Type.Card, Maybe TokenCopy.TokenCopy, Natural.Type.Natural) -> Maybe (ShownDie.ShownDie Natural.Type.Natural) -> TapState.TapState -> Map.Map EntryCounter.EntryCounter Natural.Type.Natural -> Maybe [Recipient.Recipient] -> Set.Set Designation.Designation -> Game.Type.Game [ObjectId.ObjectId]
createTokens settle controller shapes die tapped entering attached marks = do
  gs <- State.get
  if Foldable.notElem controller (Game.stillPlaying gs)
    then pure []
    else do
      let originals = fmap (\(card, copy, n) -> TokenLot.MkTokenLot {TokenLot.card = card, TokenLot.copy = copy, TokenLot.count = n, TokenLot.byEffect = not (Scratch.payingOnResolution (GameState.scratch gs)), TokenLot.die = die}) shapes
          -- Every token of one lot, placed onto the battlefield. Interned ONCE
          -- per lot, not once per token: a lot's tokens are copies of one set of
          -- effect-defined characteristics (CR 111.3), so they name one entry.
          mintLot owner holder lot = do
            tokenId <- State.state (Game.intern (Printing.ofCard (TokenLot.card lot)))
            let mkObj ts =
                  (Game.tokenOfLot owner tokenId lot ts)
                    { -- CR 616.1b: under another player's control where a row
                      -- took it (Crafty Cutpurse), the creator owning it still.
                      Object.enteredUnder = if holder == owner then Nothing else Just holder,
                      -- CR 110.5b: untapped unless an effect says otherwise, which
                      -- is why the caller supplies this rather than the default
                      -- being taken and the token tapped after.
                      Object.tapped = tapped,
                      -- CR 110.5b: face up, for the same rule's reason. No effect
                      -- in the pool creates a token face down.
                      Object.facing = Facing.FaceUp,
                      -- CR 702.128b: a mark the token has from its creation
                      -- (embalmed), so its own CR 614.12 entry loop already
                      -- reads it (Vizier of Many Faces).
                      Object.designations = marks
                    }
            Monad.replicateM (Natural.toIntSaturating (TokenLot.count lot)) (Mint.placeObject owner mkObj Zone.Battlefield LibraryPosition.defaultValue)
          -- CR 614.17a / 614.17d: asked amid each token's entry, as
          -- Core.runEntry's `barred` is, so neither what is created beside it,
          -- a lot still waiting to enter (Scratch.deferredLots) included, nor a
          -- general "can't" of its own counts. Proved by the scenarios
          -- entry-restriction/cr-614-17d-a-token-of-worms-of-the-earth-*; the
          -- waiting lots are a fence.
          barredIn g toks =
            let waiting = foldMap (foldMap DeferredLot.tokens) (Scratch.deferredLots (GameState.scratch g))
                beside = Set.fromList (toks <> waiting)
                amid tok = Game.entryBoard (Game.amidEntry Nothing (Game.entryBatch beside tok g) tok g)
             in filter (\tok -> EntryRestriction.prohibited tok Zone.Battlefield (amid tok)) toks
          -- CR 111.5's last sentence: a copy of an instant or sorcery card (CR
          -- 304.4, 307.4), read off the copied values and not the card behind
          -- them, which a face-down permanent's 2/2 may be. Proved by the four
          -- scenarios entry-restriction/cr-111-5-*-instant-card*.
          copiesSpellCard lot = Foldable.any (Keyword.isSpellCard . PC.cardTypes . TokenCopy.values) (TokenLot.copy lot)
      -- CR 111.5: "if a spell or ability would create a token, but a rule or
      -- effect states that a permanent with one or more of that token's
      -- characteristics can't enter the battlefield, the token is not created."
      -- The same prohibition changeZoneAttaching asks of a move, asked here
      -- because a token takes no move -- it is minted straight onto the
      -- battlefield -- so the funnel's gate cannot see it.
      --
      -- Each ORIGINAL lot is judged BEFORE resolveTokens: a creation that can't
      -- happen can be replaced only by a self-replacement effect (CR 614.17c),
      -- so no row is offered, nothing is appended and no CR 614.3 use is spent.
      -- Refusing every lot takes the whole event, Queen Allenal's Soldier
      -- included. data/scenarios/entry-restriction's Dryad Arbor scenario is the proof.
      --
      -- MINTED AND ROLLED BACK rather than asked of a hypothetical, because the
      -- question is about characteristics the projection answers and
      -- Parun.Engine.Projection reads an object that exists. Nothing observes the
      -- interval: placeObject writes only GameState.objects and the zone index,
      -- and the rollback restores the state as it was.
      --
      -- Zone.Battlefield is the ORIGIN passed, which is the field's own reading
      -- (Parun.Types.EntryRestriction.origins: the zone the object is in when the
      -- move is judged) and not a sentinel. It also decides which printings reach
      -- a token, correctly: a prohibition that NAMES zones names off-battlefield
      -- ones -- Grafdigger's Cage's graveyard and library -- so it cannot reach a
      -- token, while one that names no zone carries the full set and does. Worms
      -- of the Earth's "lands can't enter the battlefield" is the pool's second
      -- kind.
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
          -- CR 303.4i's rollback point below, captured AFTER resolveTokens, so a
          -- rule 614.3 use a replacement spent on the creation event stays spent
          -- when an Aura token is refused.
          unminted <- State.get
          -- A lot per shape came in, and more come out when a CR 614.1a append
          -- (Queen Allenal of Ruadach) put another shape into the event. Every
          -- lot is minted here, in the one batch, before any token runs its
          -- entry loop.
          byLot <- Traversable.for (Foldable.toList lots) (mintLot owner holder)
          let ids = Foldable.concat byLot
          -- CR 111.5 again, PER TOKEN: an appended token is its own token, so one
          -- that can't enter is not created while the rest of the event is
          -- (CR 614.17d reads the permanent as it would exist). The original lot
          -- passed above, and a replacement only scales it, so what this unmakes
          -- is an appended one -- data/scenarios/entry-restriction's Chatterfang scenario,
          -- whose Squirrel is a Forest land beside a Treasure that is not.
          barred <- State.gets (\x -> barredIn x ids)
          Foldable.traverse_ Mint.unmake barred
          let kept = filter (\x -> Foldable.notElem x barred) ids
          seated <- seatSpecified controller attached kept
          if not seated
            then do
              State.put unminted
              pure []
            else do
              -- CR 122.6a: the counters the EFFECT says these tokens enter with, gathered
              -- into the pending map -- so CR 614.16 applies inside each token's own entry
              -- loop and Vorinclex sees them -- exactly as changeZoneEntering's door does
              -- for the move that carries the same rider.
              --
              -- The WHOLE BATCH is dressed before any token runs its entry loop, rather
              -- than each token being dressed and then entered. That order buys CR 614.12
              -- nothing any more and is kept only because it costs nothing: what the
              -- rule's "characteristics of the permanent as it would exist on the
              -- battlefield" reads is the OBJECTS, and these counters are no longer on
              -- them -- Parun.Engine.Projection cannot see Scratch.enteringCounters, and
              -- the map is per-object, so no sibling's loop reads another's pending
              -- counters whenever they were written. What CR 614.12 does rest on is
              -- `Mint.placeObject` having materialized every token first, which is what
              -- enterLots' `siblingsOf` then hands each entry loop.
              Foldable.traverse_ (\x -> Monad.void (Counters.placeRiderCounters x entering)) kept
              let keptLots = filter (not . Foldable.null) (fmap (filter (\x -> Foldable.elem x kept)) byLot)
              enterOrDefer settle (Bookkeeping.nextTimestamp (GameState.bookkeeping unminted)) keptLots
      -- After every rollback above, and after resolveTokens, whose rows ask
      -- about the creations BEFORE this one. CR 614.1a's "one or more": no
      -- caller passes zero, so the guard is a fence.
      Monad.when (Foldable.any ((> 0) . TokenLot.count) originals) (Record.noteWouldCreate controller)
      pure made

-- CR 303.4i, and CR 303.4g's last sentence with it: what the effect named as
-- the host of each permanent of one lot, minted but not entered, judged as rule
-- 701.3a judges every attachment (Attach.attachmentFor), which is also what
-- re-tags the recipient into the one the permanent's OWN enchant slot offers --
-- the pair Sba.stillLegalEnchant compares against later -- and written onto it.
-- False where one is an Aura with no legal host, and then nothing is written
-- and the caller rolls the lot back: a token "isn't created" (createTokens), and
-- a conjured card, which was in no zone to remain in
-- (docs/decisions/whether-conjuring-a-card-is-a-zone-change.md), is not conjured
-- (conjureOntoBattlefield). The scenario
-- conjure/cr-303-4i-perforator-crocodile-conjures-nothing-for-a-creature-with-protection-from-black
-- proves the second.
--
-- ASKED OF THE MINTED OBJECT: the legality reading is about its subtypes and its
-- enchant ability, and Parun.Engine.Projection answers for an object that is on
-- the board. Only the original lot's token can be an Aura, and then the event
-- can't happen, so an unhostable one refuses all of it.
--
-- THE AURA TEST is the rule's own scope and not a card-identity read: CR 303.4i
-- refuses the Aura, while CR 301.5e says an Equipment in the same position
-- enters unattached. The scenario
-- cr-301-5e-arna-copies-an-equipment-unattached-once-the-attacker-dies proves it.
--
-- SEVERAL named is Dunbarrow Revivalist's "attached to one of them": CR 608.2d
-- offers only the hosts this permanent could legally enchant, so the legality
-- reading comes first and `controller` picks among what is left, through
-- Attach.chooseHost (elided at one, filtered rather than trusted).
--
-- CR 303.4: an Aura ENTERS attached, so the host is written before the entry
-- loop and before the minted entry, with no fresh timestamp, which is rule
-- 701.3c's for a permanent that MOVES onto a host. settleMinted records that it
-- became attached. The move funnel's own door (changeZoneEntering's entrySeed)
-- writes the same field the same way, one incarnation earlier.
seatSpecified :: PlayerId.PlayerId -> Maybe [Recipient.Recipient] -> [ObjectId.ObjectId] -> Game.Type.Game Bool
seatSpecified controller attached kept = case attached of
  Nothing -> pure True
  Just named -> do
    minted <- State.get
    hosts <- Traversable.for kept $ \oid -> do
      let legalHosts = Maybe.mapMaybe (\destination -> Attach.attachmentFor oid destination minted) named
      picked <- Attach.chooseHost controller oid (Maybe.mapMaybe Recipient.objectOf legalHosts)
      pure
        ( oid,
          case legalHosts of
            [only] -> Just only
            _ -> picked >>= \host -> Foldable.find ((== Just host) . Recipient.objectOf) legalHosts
        )
    let unhostable (oid, host) = Maybe.isNothing host && Set.member Subtype.Aura (Projection.subtypesOf oid minted)
    if Foldable.any unhostable hosts
      then pure False
      else do
        Foldable.for_ hosts $ \(oid, chosen) ->
          Foldable.for_ chosen $ \host ->
            State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.attachedTo = Just host}) oid (GameState.objects g)})
        pure True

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

-- CR 614.12: run the entry loops of lots of tokens or conjured cards minted onto
-- the battlefield together, answering those that entered; enterOrDefer's, and
-- enteringAtOnce's over an action's creations. Every lot's tokens are each
-- loop's siblings, which is what lets none copy another (CR 614.12's "as it
-- would exist").
--
-- CR 616.1 / 101.4c: the lots apply their tokens' as-enters replacements in
-- the order their seats choose (orderEntries), each lot asked about through
-- its first token: one lot's tokens are copies of one shape, whose orders are
-- indistinguishable (CR 616.1g's Voice of All example).
enterLots :: Settle.Settle -> Timestamp.Timestamp -> [[ObjectId.ObjectId]] -> Game.Type.Game [ObjectId.ObjectId]
enterLots settle start lots = do
  let kept = Foldable.concat lots
      siblingsOf oid = Set.delete oid (Set.fromList kept)
      firsts = do
        lot@(first : _) <- lots
        pure (first, lot)
  orderedFirsts <- Record.orderEntries (const Nothing) (Set.fromList kept) (fmap fst firsts)
  -- CR 614.1c: each lot's as-enters effects run before the next lot's
  -- entries apply, changeZonesTogether's step, and what follows an entry
  -- waits with the last lot's. That wait is a fence: no board creates two
  -- land lots at once under Land Equilibrium. The last lot's wait for the
  -- instruction to end, as a lone lot's do, so a caller's CR 508.4 attack is
  -- made first.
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
  settleMinted start entered
  pure entered

-- CR 616.1 / 608.2f: run `body`, one action that may create tokens or conjure
-- cards in several calls -- a ForEach's iterations -- and enter every lot they
-- mint at once as it ends, so one CR 616.1 order (enterLots) covers them all.
-- `afterEntry` is then handed each lot, in creation order, with its tokens
-- that entered: a CR 508.4 / 509.4 rider puts them into combat
-- (deferringRiders). Answers the tokens minted that did not enter, for the
-- caller to drop from what the body bound. The OUTERMOST scope wins,
-- `together`'s posture; open it inside `together`, which settles what enters
-- here.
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

-- The tail createTokens and conjureOntoBattlefield share, run after every entry
-- loop of a batch minted onto the battlefield. CR 613.7m: the batch entered
-- together, so its stamps are ordered by the seats that control them, asked once
-- CR 616.1b has settled who that is. Then the entry events, recorded after the
-- entry loops so they describe settled objects -- and, inside a CR 608.2f action,
-- only once `together` has settled its whole batch. No prior incarnation to
-- snapshot, so each event samples the object as it is now.
settleMinted :: Timestamp.Timestamp -> [ObjectId.ObjectId] -> Game.Type.Game ()
settleMinted start ids = do
  Restamp.settle start ids
  -- CR 603.2e: a token created attached became attached, as a cast Aura does
  -- (Bramble Elemental under a Role token). The card-trigger scenario named
  -- for CR 603.2e proves it.
  Foldable.traverse_ Core.arrivedAttached ids
  deferred <- State.gets (Scratch.enteringTogether . GameState.scratch)
  case deferred of
    Just batch -> State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringTogether = Just batch {EnteringTogether.minted = EnteringTogether.minted batch <> Seq.fromList ids}}})
    -- CR 603.2c / 701.7a: one creation is one event however many tokens it
    -- makes, whether or not the caller opened a bracket (populate, amass, a
    -- cost). The marneus-calgar-draws-once-for-the-two-* scenarios prove it.
    Nothing -> Record.simultaneously (Foldable.traverse_ (Record.recordMintedArrival False Zone.Battlefield) ids)
