{-# LANGUAGE Safe #-}

module Parun.Types.EntryRiders where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntrySticker as EntrySticker
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

-- | What an effect says about an object as it arrives in a zone, beyond the
-- object's own text: "tapped and attacking", "transformed", "face down".
--
-- Carried by the opcode (Create, CreateCopy, MoveToZone, Meld), never by the
-- entering object, because none is one of its characteristics (CR 109.3,
-- CR 111.3).
--
-- Each rider is meaningful only in the zone its own rule scopes it to, and
-- every other destination carries the default: `tapped`, `flipped`,
-- `attacking`, `counters`, `transformed`, `under` and `faceDown` are
-- battlefield-only (CR 110.5d, CR 508.4, CR 122.6, CR 712.11a, CR 110.2a,
-- CR 708.3), save that into exile `under` names the exiler (Object.exiledBy),
-- and `exiledFaceDown` is exile-only (CR 406.3). A card stating one on the
-- wrong zone states something nothing reads, which Parun.CardSpec lints.
--
-- `attacking` does not itself tap (CR 508.1f).
--
-- `transformed` names no face, which the layout settles (CR 712.11a;
-- Parun.Engine.Card.backFace).
--
-- `counters` is what the effect says; a permanent's own text is
-- EntryRewrite.WithCounters. A rider and not a PutCounters afterwards, because
-- the permanent must never exist on the battlefield without them:
-- Parun.Engine.Event.Core places them before the entry loop and the Moved
-- event, and for a batch of tokens after all are minted but before any entry
-- loop (CR 614.12), so CR 614.16 applies to them
-- (data/scenarios/entry-replacement/cr-701-53a-the-doubled-counters-are-the-transformed-token-s-praetor.json).
--
-- Each key's gate is read once the entrant is materialized, and the entry loop
-- asks an unmet one again (CR 616.1f).
--
-- The count is the type parameter: a card writes EntryRiders Quantity and the
-- funnel takes EntryRiders Natural, each evaluated once as the effect is
-- applied (CR 608.2h).
--
-- CR 122.6a's "may specify which player puts those counters on it" is not
-- carried: a rider's counters are always put by the rule's default, the object's
-- controller.
--
-- `under` is CR 110.2a's player. Inert under a Create, which names its creator
-- itself (CR 111.2).
--
-- `exiledFaceDown` is a rider so the card never sits face up in exile where the
-- Moved event would read it. Not a status (CR 110.5d).
--
-- `faceDown` is applied before the object enters (CR 708.3), so the entry loop,
-- the Moved event and every trigger see CR 708.2a's characteristics.
--
-- `attachedTo` is the host as the effect names it (CR 303.4i, CR 301.5e), where
-- CR 303.4f would have the controller choose. EntryHost.Specified asks only
-- where its slot holds several (CR 608.2d).
data EntryRiders count ability = MkEntryRiders
  { tapped :: TapState.TapState,
    attacking :: Maybe EntryAttack.EntryAttack,
    blocking :: Maybe EntryBlock.EntryBlock,
    transformed :: Bool,
    counters :: Map.Map EntryCounter.EntryCounter count,
    under :: EntryController.EntryController,
    exiledFaceDown :: Bool,
    attachedTo :: Maybe EntryHost.EntryHost,
    faceDown :: Maybe (FaceDownState.FaceDownState ability),
    -- | CR 110.5b: the permanent enters flipped. Read by MoveToZone alone.
    flipped :: Bool,
    -- | CR 707.14: note the card being moved, for a later copy by name (Links.notedCards).
    noted :: Bool,
    -- | CR 611.2e: the continuous effects the instruction says it is under as it enters.
    --
    -- A Create reads it as CR 111.3's definitions instead, its token's colour
    -- and creature types (Resolve.Common.bakeTokenCharacteristics).
    characteristics :: Seq.Seq (Modification.Modification ability),
    -- | CR 101.1: an instant or sorcery card enters anyway (CR 400.4a). Read by MoveToZone alone.
    admitsInstantOrSorcery :: Bool,
    -- | CR 122.6 / 122.2: also with the counters the slot's object last had, or the slot's own kind.
    countersOf :: Maybe SlotName.SlotName,
    -- | CR 614.15: enters tapped if it matches as it would exist on the battlefield (CR 614.12).
    tappedIf :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 123.3: the stickers its creator puts on it, in order, before it enters. Read by Create alone.
    --
    -- (docs/decisions/how-many-of-animate-objects-tokens-are-stickered.md)
    stickers :: [EntrySticker.EntrySticker]
  }
  deriving (Eq, Ord, Show)

-- | The value every carrier elides: a card file writes a rider only where the
-- effect says otherwise.
defaultValue :: EntryRiders count ability
defaultValue =
  MkEntryRiders
    { tapped = TapState.Untapped,
      attacking = Nothing,
      blocking = Nothing,
      transformed = False,
      counters = Map.empty,
      under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You),
      exiledFaceDown = False,
      attachedTo = Nothing,
      faceDown = Nothing,
      flipped = False,
      noted = False,
      characteristics = Seq.empty,
      admitsInstantOrSorcery = False,
      countersOf = Nothing,
      tappedIf = Nothing,
      stickers = []
    }
