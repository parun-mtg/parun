{-# LANGUAGE Safe #-}

module Parun.Types.Links where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterLink as CounterLink
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.Timestamp as Timestamp

-- | What the game records each object as linked to, by the object's id, held
-- whole as GameState.links.
--
-- Matched by position wherever each map has its own rule, so a new one is an
-- arity error there: Parun.Engine.Event.Leave.withoutLinksOf,
-- Parun.Engine.Interchangeable.namedByLink, Parun.Engine.Fragmented.digest and
-- Parun.Engine.PlayerView.objectLinks.
--
-- Left at GameState's top level: departedCards holds whole objects;
-- detachedBindings is a ceased object's Object.bindings, which a resolution
-- carries apart from the board (Parun.Engine.Resolve.Common.boardAsOf); and
-- outsideFinds and copyStandIns say what an object of outsideCopies stands
-- for, as a zone would.
data Links = MkLinks
  { -- | CR 610.3: objects moved "until" an event, by the incarnation the move minted.
    movedUntil :: !(Map.Map ObjectId.ObjectId ReturnWatch.ReturnWatch),
    -- | CR 702.55b: what each haunting card haunts, by exiled incarnation; kept once that dies.
    haunting :: !(Map.Map ObjectId.ObjectId ObjectId.ObjectId),
    -- | CR 702.99b: the creature each card with cipher is encoded on, by exiled incarnation.
    encoded :: !(Map.Map ObjectId.ObjectId ObjectId.ObjectId),
    -- | The Realm each creature was last hosted at; a row outlives either end (CR 400.7).
    hostedAt :: !(Map.Map ObjectId.ObjectId ObjectId.ObjectId),
    -- | CR 702.26: the sources whose effects have phased out each permanent, as that object.
    --
    -- Written only where the source can read it
    -- (Parun.Engine.LinkReaders.readsOwnLinks).
    phasedOutWith :: !(Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)),
    -- | CR 607.2: the object each exiled card is linked to, and the exiling ability (CR 607.2a).
    --
    -- Written as a difference over GameState.exile, never a case over the
    -- opcode, but for EntryRewrite.ExileFromGraveyard (rule 614.14), whose
    -- entering permanent no diff can find. A card that left exile keeps its row
    -- where its source reads it (Parun.Engine.LinkReaders.countsOwnExiles).
    exiledWith :: !(Map.Map ObjectId.ObjectId ExileLink.ExileLink),
    -- | CR 400.7 / 607.5: what put each permanent onto the battlefield or assimilated it.
    --
    -- A SET, since a permanent that entered with one source can be assimilated
    -- with another. Written only where the source can read it
    -- (Parun.Engine.LinkReaders.recordEntry).
    enteredWith :: !(Map.Map ObjectId.ObjectId (Set.Set EntryLink.EntryLink)),
    -- | CR 400.7 / 607.1: the sources whose effects put counters on or took them off each object.
    --
    -- Written off the instruction's counter events, never a case over the
    -- opcode.
    counteredWith :: !(Map.Map ObjectId.ObjectId (Set.Set CounterLink.CounterLink)),
    -- | CR 406.4: which pile each face-down exiled card is in, one per execution of an instruction.
    exilePiles :: !(Map.Map ObjectId.ObjectId Timestamp.Timestamp),
    -- | CR 607.2n: the name of the cards each card exiled before the game was exiled with.
    exiledBeforeGame :: !(Map.Map ObjectId.ObjectId CardName.CardName),
    -- | CR 607.1 / 607.2e: what a linked ability recorded for each object (CR 607.5).
    notes :: !(Map.Map ObjectId.ObjectId (Map.Map Acquisition.Acquisition Noted.Noted)),
    -- | CR 707.14: the card whose name an effect noted as each object entered; a copy knows none.
    notedCards :: !(Map.Map ObjectId.ObjectId PrintingId.PrintingId),
    -- | CR 707.13: the card names each object's ability has chosen, by acquisition (CR 607.5).
    namedCopyChoices :: !(Map.Map ObjectId.ObjectId (Map.Map Acquisition.Acquisition (Set.Set CardName.CardName))),
    -- | CR 305.1 / 601.2a: who played each card, by its ids before and after the play (CR 400.7h).
    --
    -- Never cleared: a delayed trigger may ask on a later turn (CR 603.7).
    cardsPlayed :: !(Map.Map ObjectId.ObjectId PlayerId.PlayerId),
    -- | CR 615.5 / 615.13: how much damage each object's printed prevention effect has stopped.
    --
    -- Never cleared: a next end step can come on a later turn.
    damagePreventedBy :: !(Map.Map ObjectId.ObjectId Natural.Natural)
  }
  deriving (Eq, Ord, Show)
