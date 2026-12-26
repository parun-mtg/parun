{-# LANGUAGE Safe #-}

-- Melding two cards onto the battlefield (CR 701.42).
module Parun.Engine.Event.Meld where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Library as Library
import qualified Parun.Engine.Event.Merge as Merge
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.EntryRefusal as EntryRefusal
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.Sight as Sight
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 701.42a: meld these cards -- "put them onto the battlefield with their back
-- faces up and combined. The resulting permanent is a single object represented by
-- two cards". Answers the id the melded permanent arrived under, or Nothing where
-- CR 701.42b refuses, which by CR 701.42c leaves every card in the zone it is in,
-- and where a redirect takes the entry (CR 614.6).
--
-- Here rather than beside Parun.Engine.Resolve's opcode arm for placeObject's and
-- runEntry's sake: this is a battlefield ENTRY, so it mints an object, writes a
-- zone index and runs CR 616.1's entry loop, and those three are this module's
-- and are reached from nowhere else. createTokens is the model throughout -- a
-- permanent that no single prior incarnation maps onto -- and the differences are
-- the two rules meld has and CR 111.2 does not: the result is interned from the
-- COMBINED BACK FACE the ability carried (CR 713.5c), and the cards that were
-- melded stop being objects.
--
-- The EXILE is not here and is not the caller's either: rule 701.42a is only the
-- putting-onto-the-battlefield, and Hanweir Battlements' "exile them, then meld
-- them" is an ordinary earlier instruction. That separation is what makes CR
-- 701.42c's Graf Rats example come out right with no rollback -- CR 701.42b's
-- refusal does nothing at all, so the cards stay wherever that instruction left them.
--
-- CR 713.6 ("those cards enter the battlefield as a single permanent with their
-- back faces up") is why runEntry runs: the entry replacement loop of rule 616.1
-- and the enters-the-battlefield trigger scan must both see one permanent enter.
-- The back faces are up by construction -- CR 713.1b leaves a meld card's own half
-- of the oversized face meaningless alone, so parun prints neither half's back and
-- the interned result IS the combined face, face up on its only face.
meld :: Settle.Settle -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Card.Type.Card -> TapState.TapState -> Game.Type.Game (Maybe ObjectId.ObjectId)
meld settle controller victims resultCard tapState = do
  gs <- State.get
  case Merge.meldable victims gs of
    -- CR 701.42b/701.42c. Nothing is written, so nothing moves.
    Nothing -> pure Nothing
    Just (owner, origin, melding) -> do
      -- CR 713.5c: the melded permanent "has only the characteristics of the
      -- combined back face", which Game.cardOfSource answers by resolving
      -- MeldSource.result -- so the face is interned exactly as createTokens
      -- interns a token's card, and every characteristic read past here is the
      -- ordinary one.
      resultId <- State.state (Game.intern (Printing.ofCard resultCard))
      -- CR 701.42a's "single object": the melded cards stop being objects BEFORE
      -- the entry loop, so no projection, replacement or trigger scan inside it
      -- can find two cards where one permanent is entering. Each one's CR 608.2h
      -- record is filed as it ceases, exactly as changeZoneAttaching's write does
      -- for every other zone change -- rule 608.2h scopes its look-back by "the
      -- public zone it was expected to be in" rather than by the battlefield, and
      -- exile is such a zone (CR 400.2, CR 406.3). The melding ability's own
      -- source is one of these cards, so without the record a clause of the very
      -- resolution that melded them could no longer say what its source was.
      -- What answers for them AS A GROUP afterwards is Game.componentsOf over the
      -- new permanent's source, the reader CR 202.3c, CR 713.8 and CR 701.27h
      -- share.
      --
      -- The fold is SEQUENTIAL, so each card's CR 608.2h snapshot is taken
      -- against a board the cards before it have already left. That is
      -- unobservable for the objects rule 701.42a can reach: CR 701.42b admits
      -- only cards, meldable requires them off the battlefield, and neither half
      -- of CR 713.2's pairs prints an ability that functions from another zone
      -- (CR 113.6), so no component's projection reads another. One that did
      -- would want a single pre-removal board for all of them.
      State.modify' (\g -> Foldable.foldl' Leave.forgetObject g (fmap fst melding))
      -- CR 108.3: each card as it was, read off the board before forgetObject
      -- above.
      let cards = fmap (\(oid, pid) -> maybe (ComponentCard.MkComponentCard pid Nothing Nothing) (\x -> Game.componentCardOf x pid) (Game.lookupObject oid gs)) melding
          mkObj ts =
            -- CR 110.2, sentence 1: a permanent's owner is the owner of the
            -- card that represents it, which for a melded permanent is the
            -- one owner all of them share -- `meldable` checked that, every
            -- printed melding ability saying "you both own and control".
            (Object.new owner (Source.OfMeld (MeldSource.MkMeldSource {MeldSource.result = resultId, MeldSource.components = cards})) Zone.Battlefield ts)
              { -- CR 108.3: the first card's identity, read off the board before
                -- Leave.forgetObject; each card's own rides in `cards`.
                Object.identity = ComponentCard.identity (NonEmpty.head cards),
                -- CR 110.2a: "if an effect instructs a player to put an object
                -- onto the battlefield, that object enters the battlefield under
                -- that player's control", so the resolving controller is stamped
                -- rather than the owner defaulted to. The two coincide for the
                -- pool's meld pairs, whose abilities require their controller
                -- to own and control both halves.
                Object.enteredUnder = Just controller,
                -- CR 110.5b's default unless the melding ability says
                -- otherwise (Mishra, Claimed by Gix's "It enters tapped").
                Object.tapped = tapState,
                -- CR 713.6's "back faces up", which for the interned combined
                -- face is its only face; Object.face = Nothing is that face.
                Object.facing = Facing.FaceUp,
                -- CR 302.6 through CR 400.7: a permanent that has just entered is
                -- a new object nobody has controlled for any time.
                Object.sickness = Sickness.Sick,
                -- CR 123.5a: every melded card's stickers, in their timestamp
                -- order; CR 613.7k restamps them below.
                Object.stickers = Seq.sortOn StickerPlacement.timestamp (foldMap (foldMap Object.stickers . flip Game.lookupObject gs . fst) melding)
              }
      newId <- Mint.placeObject owner mkObj Zone.Battlefield LibraryPosition.defaultValue
      -- CR 613.7k.
      State.modify' (Game.restampStickers newId)
      -- Alchemy's "perpetually", the ARRIVAL direction of what perpetuate does at
      -- every other zone change. This is the one road that mints an incarnation
      -- outside changeZoneAttaching, so the call is made by hand here.
      --
      -- No rule of the CR names the word, and none needs to. CR 701.42a puts the
      -- two cards ONTO the battlefield, so each is an object that moved and the
      -- permanent is the CR 400.7 new object it became -- which is what
      -- Parun.Types.Duration's Perpetual arm already says such an effect follows
      -- across. Reading CR 400.7's default as ending the effect HERE would be
      -- selective, the arm overriding that default at every other zone change. CR
      -- 713.8c is the same identity read the other way: one card becoming two,
      -- where this is two becoming one.
      --
      -- EVERY component rather than the first, for perpetuate's own reason one
      -- direction over: CR 701.42a's permanent is represented by both cards, and
      -- CR 713.8e counts a melded permanent as two cards that moved.
      -- data/scenarios/meld/'s perpetual-grant-naming-a-meld-component cases
      -- grant on each half in turn to prove it.
      --
      -- Before runEntry, which is changeZoneAttaching's ordering: CR 614.12 reads
      -- an entry replacement against the continuous effects that already apply to
      -- the permanent.
      Foldable.traverse_ (\component -> Carry.perpetuate (fst component) (Seq.singleton newId)) melding
      -- CR 713.6 / CR 616.1: ONE permanent enters, so ONE entry loop, with no
      -- simultaneously-entering sibling to exclude. createTokens' order exactly:
      -- the object is materialized first, because CR 614.12 asks for the
      -- characteristics it would have on the battlefield. `origin` is the zone
      -- its cards enter from, which the entry prohibitions and the zone-change
      -- redirects read.
      refusal <- Core.runEntry settle Nothing (Just origin) Nothing Set.empty newId
      case refusal of
        -- CR 614.6: a redirect (Containment Priest, Don't Blink) takes the
        -- entry, so the permanent never existed and each card goes where the
        -- redirect says, as one event. A one-use row the entry loop spent first
        -- stays spent, Carry.unenter's reading. The cr-614-6 scenarios under
        -- data/scenarios/meld prove it, the Mystic Reflection one the use.
        Just (EntryRefusal.Diverted zone end shuffles) -> do
          State.modify' $ \g ->
            gs
              { GameState.stored = (GameState.stored gs) {StoredEffects.replacements = StoredEffects.replacements (GameState.stored g)},
                GameState.scratch = (GameState.scratch gs) {Scratch.heldUses = Scratch.heldUses (GameState.scratch g)}
              }
          asOf <- State.get
          Record.simultaneously . Foldable.for_ melding $ \(oid, _) ->
            Core.changeZoneAttaching settle (Just asOf) Set.empty oid zone end Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty
          Foldable.for_ shuffles (\cause -> Caused.causedBy cause (Library.shuffleForEntry owner))
          pure Nothing
        -- CR 101.2 / 614.17d: a "can't enter" effect (Bad Wolf Bay's chaos)
        -- names the permanent as it would exist, so nothing has happened and
        -- both cards stay where they are (CR 701.42c).
        -- data/scenarios/planechase's Bad Wolf Bay meld scenario proves it. The
        -- other refusals are rows an entrant prints on itself, and no meld
        -- result prints one.
        Just _ -> Nothing <$ State.put gs
        Nothing -> do
          -- CR 603.6a's enters-the-battlefield triggers scan this, and it is recorded
          -- after the entry loop so the snapshot describes a settled permanent --
          -- recordMintedArrival's reasons, one zone over. `from` is where the cards were,
          -- so an "enters from exile" read sees the truth of rule 701.42a.
          --
          -- EVERY card that left is named, the first in the ZoneChange and the rest
          -- in Moved.otherDepartures, since CR 400.7 gives each its own departure
          -- while CR 713.6 makes the entry one. Parun.MeldSpec's "CR 701.42a a
          -- one-or-more-cards-leave-exile trigger counts both melded cards" proves
          -- the count.
          placed <- State.get
          let snapshot = Projection.project newId placed
              -- Moved.sightLeaving is read by no look-back here: none reaches a
              -- battlefield destination (Event.Trigger.looksBack), so the origin's
              -- zone answers.
              entry = (Moved.moved (ZoneChange.MkZoneChange (fst (NonEmpty.head melding)) newId origin Zone.Battlefield) snapshot) {Moved.otherDepartures = Seq.fromList (fmap fst (NonEmpty.tail melding)), Moved.sightLeaving = if Game.isHiddenZone origin then Sight.Unseen else Sight.Seen, Moved.seenArriving = Visibility.seenByEveryone newId placed, Moved.causedBy = Scratch.causing (GameState.scratch placed), Moved.arrived = Projection.objectSnapshot newId placed, Moved.whileActivating = Scratch.activating (GameState.scratch placed), Moved.putBy = fmap Cause.controller (Scratch.causing (GameState.scratch placed))}
          State.modify' (Record.recordEvent (GameEvent.Moved entry))
          pure (Just newId)
