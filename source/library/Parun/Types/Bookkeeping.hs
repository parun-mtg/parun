{-# LANGUAGE Safe #-}

module Parun.Types.Bookkeeping where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LoopTally as LoopTally
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RepeatPicks as RepeatPicks
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Undoing as Undoing

-- | What an instruction may write whether or not it HAPPENED (CR 603.12),
-- held whole as GameState.bookkeeping: id and timestamp supplies, interning
-- and Oracle-reference caches, and notes taken before or beside an act.
-- Parun.Engine.Resolve.Common.happenedBetween skips the whole record, so a
-- field added here is never "the board changed".
data Bookkeeping = MkBookkeeping
  { nextObjectId :: !ObjectId.ObjectId,
    nextPrintingId :: !PrintingId.PrintingId,
    -- | CR 613.7: the monotonic source of timestamps for objects and stored continuous effects.
    nextTimestamp :: !Timestamp.Timestamp,
    -- | The next event's group, advanced per record outside Event.simultaneously and never reset.
    nextEventGroup :: !EventGroup.EventGroup,
    -- | How deep the Event.simultaneously brackets are nested; the outermost's group wins.
    eventGroupDepth :: !Natural.Natural,
    -- | Every printing this game knows, by the id the objects carry. Append-only.
    printings :: !KnownPrintings.KnownPrintings,
    -- | `printings` read backwards, so that interning answers with the id a printing already has.
    printingIds :: !(Map.Map Printing.Printing PrintingId.PrintingId),
    -- | CR 108.1: the printings a chosen name was looked up as, for CR 612.7's enumeration.
    lookedUp :: !(Set.Set PrintingId.PrintingId),
    -- | CR 612.7 / 108.1: the face names answered for each name grant's filter, asked once each.
    referenceNames :: !(Map.Map (Filter.Filter Keyword.Keyword) (Set.Set CardName.CardName)),
    -- | CR 108.1: the interned cards the reference gave each play-as-copy filter, asked once each.
    referenceCards :: !(Map.Map (Filter.Filter Keyword.Keyword) (Map.Map CardName.CardName PrintingId.PrintingId)),
    -- | CR 104.4b: how long the game has run since a player was last asked anything.
    --
    -- Conceding excepted (CR 104.3a); CR 801.16's draw of a loop's players
    -- restarts it too.
    sinceQuestion :: !LoopTally.LoopTally,
    -- | CR 104.4b: sinceQuestion, but not restarted by a question that settled nothing.
    --
    -- Those are a required ordering (CR 603.3b, 613.7m) and an "unless" payment
    -- declined (CR 733.6).
    sinceChoice :: !LoopTally.LoopTally,
    -- | CR 733.3: inside a Parun.Types.RepeatIf, its run's picks and refusals; Nothing outside one.
    --
    -- A pick is recorded before the move it names is tried.
    repeatPicks :: !(Maybe RepeatPicks.RepeatPicks),
    -- | CR 734.1: why each player's action was last reversed, until they next act or declare.
    undone :: !(Map.Map PlayerId.PlayerId Undoing.Undoing),
    -- | CR 700.2a: the modes drawn at random for each card's cast, kept once CR 734.1 reverses it.
    drawnModes :: !(Map.Map ObjectId.ObjectId (Seq.Seq ModeIndex.ModeIndex)),
    -- | CR 601.2c: drawnModes for the targets drawn, with each one's share of a random division.
    --
    -- Keyed by the card cast, or by the source and the ability activated. Zero
    -- is a target given no such share.
    drawnTargets :: !(Map.Map (ObjectId.ObjectId, Maybe (Acquisition.Acquisition, StackedAbility.StackedAbility)) (Map.Map SlotName.SlotName (Map.Map Recipient.Recipient Natural.Natural))),
    -- | CR 603.12: how many draws or mills fell short; only rises, so one's is a difference.
    fellShort :: !Natural.Natural,
    -- | CR 121.1: whether the draw under way takes the library's bottom card (Draw.fromBottom).
    drawingFromBottom :: !Bool,
    -- | CR 608.2c: the names each resolving object's loops left their members under as a group.
    --
    -- Written whether or not the body did anything, so
    -- Parun.Engine.Resolve.Common.happenedBetween discounts those slots.
    loopGroups :: !(Map.Map ObjectId.ObjectId (Set.Set SlotName.SlotName)),
    -- | CR 101.4: whether static abilities reverse the turn order, sampled for Parun.Engine.Turn.
    turnOrderReversedByStatic :: !Bool,
    -- | CR 401.2: the players whose libraries static abilities hold turned over, as last sampled.
    librariesTurnedOver :: !(Set.Set PlayerId.PlayerId)
  }
  deriving (Eq, Ord, Show)
