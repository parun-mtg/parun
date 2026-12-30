{-# LANGUAGE Safe #-}

module Parun.Types.Relocation where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone

-- | A move asked of Parun.Engine.Event.Core.changeZoneWithCause (CR 400.7),
-- before any replacement: Parun.Types.ZoneChange is the event it proposes and
-- records. Not an EntryRiders, half of whose fields are spent above that
-- function.
data Relocation = MkRelocation
  { object :: ObjectId.ObjectId,
    to :: Zone.Zone,
    -- | CR 401.2: which end of a library. Inert in every other zone, so a CR
    -- 616.1 redirect needs no gate on it.
    position :: LibraryPosition.LibraryPosition,
    -- | CR 608.2f / 704.3: the board the move's batch began on.
    asOf :: Maybe GameState.GameState,
    -- | CR 614.12a: the other members of its batch.
    batch :: Set.Set ObjectId.ObjectId,
    -- | CR 303.4: what it enters attached to. An Aura with none is CR 303.4f's.
    host :: Maybe Recipient.Recipient,
    -- | CR 110.5b: the tap state it enters with.
    tapped :: TapState.TapState,
    -- | CR 614.15: it enters tapped if it matches (EntryRiders.tappedIf).
    tappedIf :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 122.6a: the counters it enters with.
    counters :: Map.Map EntryCounter.EntryCounter Natural.Natural,
    -- | CR 110.2a / 405.4: its default controller, Nothing for its owner.
    under :: Maybe PlayerId.PlayerId,
    -- | CR 709.3 / 712.9 / 712.10: the chosen half or face. A Room spends it on
    -- an unlocked designation (CR 709.5d).
    shown :: Maybe CardName.CardName,
    -- | CR 110.5b / 708.3: face up, or face down as what.
    facing :: Facing.Facing,
    -- | CR 110.5b: it enters flipped.
    flipped :: Bool,
    -- | CR 406.3: it is exiled face down, which is no status (CR 110.5d).
    exiledFaceDown :: Bool,
    -- | CR 400.7a: what follows it onto the battlefield (Carry.carryOver).
    carrying :: CarryOver.CarryOver,
    -- | CR 608.2n: this is a resolving spell's own last move
    -- (ZoneChangePattern.duringResolution, Moved.duringResolution).
    resolving :: Bool,
    -- | CR 701.9a: what discarded it (ZoneChangePattern.whenDiscarded).
    discarded :: Maybe DiscardCause.DiscardCause,
    -- | CR 611.2e: the effects it enters under, each with its source.
    characteristics :: Seq.Seq (ObjectId.ObjectId, Modification.Modification (GrantedAbility.GrantedAbility Card.Card))
  }
  deriving (Eq, Ord, Show)

-- | This object to this zone under the rules' defaults, alone.
plain :: ObjectId.ObjectId -> Zone.Zone -> Relocation
plain oid zone =
  MkRelocation
    { object = oid,
      to = zone,
      position = LibraryPosition.defaultValue,
      asOf = Nothing,
      batch = Set.empty,
      host = Nothing,
      tapped = TapState.Untapped,
      tappedIf = Nothing,
      counters = Map.empty,
      under = Nothing,
      shown = Nothing,
      facing = Facing.FaceUp,
      flipped = False,
      exiledFaceDown = False,
      carrying = CarryOver.NotCarried,
      resolving = False,
      discarded = Nothing,
      characteristics = Seq.empty
    }
