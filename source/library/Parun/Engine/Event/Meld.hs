{-# LANGUAGE Safe #-}

-- Melding two cards onto the battlefield (CR 701.42).
module Parun.Engine.Event.Meld where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Entry as Entry
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Library as Library
import qualified Parun.Engine.Event.Merge as Merge
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Types.Card as Card.Type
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
import qualified Parun.Types.Relocation as Relocation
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

-- CR 701.42a: meld these cards. Answers the id the melded permanent arrived
-- under, or Nothing where CR 701.42b refuses, which leaves every card where it
-- is (CR 701.42c), and where a redirect takes the entry (CR 614.6).
--
-- ONE permanent enters (CR 713.6), so runEntry runs for it. It is interned from
-- the COMBINED BACK FACE the ability carried (CR 713.5c), face up on its only
-- face.
--
-- The EXILE is the card's own earlier instruction, so a CR 701.42b refusal
-- needs no rollback.
meld :: Settle.Settle -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Card.Type.Card -> TapState.TapState -> Game.Type.Game (Maybe ObjectId.ObjectId)
meld settle controller victims resultCard tapState = do
  gs <- State.get
  case Merge.meldable victims gs of
    -- CR 701.42b/701.42c.
    Nothing -> pure Nothing
    Just (owner, origin, melding) -> do
      -- CR 713.5c: interned, so Game.cardOfSource answers every
      -- characteristic read past here from MeldSource.result.
      resultId <- State.state (Game.intern (Printing.ofCard resultCard))
      -- CR 701.42a's "single object": the melded cards stop being objects
      -- BEFORE the entry loop, so nothing inside it finds two cards where one
      -- permanent is entering. Each one's CR 608.2h record is filed as it
      -- ceases: the melding ability's own source is one of these cards.
      --
      -- The fold is SEQUENTIAL, so each snapshot is taken against a board the
      -- cards before it have left. Unobservable: neither half of CR 713.2's
      -- pairs prints an ability that functions from another zone (CR 113.6).
      -- One that did would want a single pre-removal board for all of them.
      State.modify' (\g -> Foldable.foldl' Leave.forgetObject g (fmap fst melding))
      -- CR 108.3: each card as it was, read off `gs`, before forgetObject.
      let cards = fmap (\(oid, pid) -> maybe (ComponentCard.MkComponentCard pid Nothing Nothing Nothing) (\x -> Game.componentCardOf x pid) (Game.lookupObject oid gs)) melding
          mkObj ts =
            -- CR 110.2: the one owner all the cards share, which `meldable`
            -- checked.
            (Object.new owner (Source.OfMeld (MeldSource.MkMeldSource {MeldSource.result = resultId, MeldSource.components = cards})) Zone.Battlefield ts)
              { -- CR 108.3: the first card's identity, read off the board before
                -- Leave.forgetObject; each card's own rides in `cards`.
                Object.identity = ComponentCard.identity (NonEmpty.head cards),
                -- CR 110.2a: the resolving controller, not the owner.
                Object.enteredUnder = Just controller,
                -- CR 110.5b's default unless the melding ability says otherwise.
                Object.tapped = tapState,
                -- CR 713.6; Object.face = Nothing is the interned face.
                Object.facing = Facing.FaceUp,
                -- CR 302.6, 400.7.
                Object.sickness = Sickness.Sick,
                -- CR 123.5a: every melded card's stickers, in timestamp order.
                Object.stickers = Seq.sortOn StickerPlacement.timestamp (foldMap (foldMap Object.stickers . flip Game.lookupObject gs . fst) melding)
              }
      newId <- Mint.placeObject owner mkObj Zone.Battlefield LibraryPosition.defaultValue
      -- CR 613.7k.
      State.modify' (Game.restampStickers newId)
      -- Alchemy's "perpetually", called by hand because this road mints an
      -- incarnation outside changeZoneWithCause. The melded permanent is the CR
      -- 400.7 new object EVERY component became, not the first alone (CR
      -- 713.8e). (data/scenarios/meld/'s perpetual-grant-naming-a-meld-component
      -- cases)
      --
      -- Before runEntry: CR 614.12 reads an entry replacement against the
      -- continuous effects that already apply to the permanent.
      Foldable.traverse_ (\component -> Carry.perpetuate (fst component) (Seq.singleton newId)) melding
      -- CR 713.6 / CR 616.1: ONE entry loop, with no simultaneously-entering
      -- sibling to exclude. The object is materialized first, because CR 614.12
      -- asks for the characteristics it would have on the battlefield.
      refusal <- Core.runEntry settle Nothing (Just origin) Nothing Set.empty newId
      case refusal of
        -- CR 614.6: a redirect takes the entry, so the permanent never existed
        -- and each card goes where the redirect says, as one event. A one-use
        -- row the entry loop spent first stays spent. (the cr-614-6 scenarios
        -- under data/scenarios/meld, the Mystic Reflection one for the use)
        Just (EntryRefusal.Diverted zone end shuffles) -> do
          State.modify' $ \g ->
            gs
              { GameState.stored = (GameState.stored gs) {StoredEffects.replacements = StoredEffects.replacements (GameState.stored g)},
                GameState.scratch = (GameState.scratch gs) {Scratch.heldUses = Scratch.heldUses (GameState.scratch g)}
              }
          asOf <- State.get
          Record.simultaneously . Foldable.for_ melding $ \(oid, _) ->
            Core.changeZoneWithCause settle Nothing (Relocation.plain oid zone) {Relocation.position = end, Relocation.asOf = Just asOf}
          Foldable.for_ shuffles (\cause -> Caused.causedBy cause (Library.shuffleForEntry owner))
          pure Nothing
        -- CR 101.2 / 614.17d: a "can't enter" effect names the permanent as it
        -- would exist, so nothing has happened and both cards stay where they
        -- are (CR 701.42c). (data/scenarios/planechase's Bad Wolf Bay meld
        -- scenario) The other refusals are rows an entrant prints on itself, and
        -- no meld result prints one.
        Just _ -> Nothing <$ State.put gs
        Nothing -> do
          -- For CR 603.6a, recorded after the entry loop so the snapshot
          -- describes a settled permanent.
          --
          -- EVERY card that left is named, the rest in Moved.otherDepartures: CR
          -- 400.7 gives each its own departure while CR 713.6 makes the entry
          -- one. (Parun.MeldSpec's "CR 701.42a a one-or-more-cards-leave-exile
          -- trigger counts both melded cards")
          placed <- State.get
          let snapshot = Projection.project newId placed
              -- Moved.sightLeaving is read by no look-back here: none reaches a
              -- battlefield destination, so the origin's zone answers.
              entry = (Moved.moved (ZoneChange.MkZoneChange (fst (NonEmpty.head melding)) newId origin Zone.Battlefield) snapshot) {Moved.otherDepartures = Seq.fromList (fmap fst (NonEmpty.tail melding)), Moved.sightLeaving = if Game.isHiddenZone origin then Sight.Unseen else Sight.Seen, Moved.seenArriving = Visibility.seenByEveryone newId placed, Moved.causedBy = Scratch.causing (GameState.scratch placed), Moved.arrived = Projection.objectSnapshot newId placed, Moved.whileActivating = Scratch.activating (GameState.scratch placed), Moved.putBy = fmap Cause.controller (Scratch.causing (GameState.scratch placed))}
          Entry.recordingAlongside settle (State.modify' (Record.recordEvent (GameEvent.Moved entry)))
          pure (Just newId)
