{-# LANGUAGE Safe #-}

-- | CR 701.58a, cloak. The LISTING is the rule's and never a card's, which is
-- why this is an opcode rather than an Effect.MoveToZone carrying the rider a
-- manifest card writes.
--
-- There is no GameEvent here: no printing says "whenever a player cloaks"
-- (Scryfall @o:"cloaks"@, 2026-09-18).
module Parun.Engine.Cloak where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone

-- | CR 701.58a's second and third sentences as one rider: CR 702.168b's listing
-- (FaceDownCharacteristics.disguisedValue), under a reason of this rule's own
-- so that the permanent is turnable by CR 701.58b's procedure and not
-- disguise's.
--
-- The tap state is the effect's (CR 110.5b), Become Anonymous's "They enter
-- tapped"; the rule states none.
riders :: TapState.TapState -> EntryRiders.EntryRiders Natural.Natural ability
riders tapped =
  EntryRiders.defaultValue
    { EntryRiders.tapped = tapped,
      EntryRiders.faceDown =
        Just
          FaceDownState.MkFaceDownState
            { FaceDownState.reason = FaceDownReason.Cloaked,
              FaceDownState.listed = FaceDownCharacteristics.disguisedValue,
              FaceDownState.turnsUpBefore = Set.empty
            }
    }

-- | CR 701.58a performed by the player on the card, wherever it is.
--
-- Through Event.changeZoneEntering, so CR 708.3 turns the card over BEFORE the
-- move and no reader sees it face up on the battlefield. A move something
-- prohibits leaves the card where it was (CR 701.58f).
--
-- The permanent enters under the player who cloaked (CR 110.2a), whoever's
-- library the card came off. The scenario
-- etrata-deadly-fugitive-cloaks-the-top-card-of-the-damaged-opponent-s-library-under-her
-- proves it.
--
-- The result is the permanent put onto the battlefield, none when the move was
-- cancelled or replaced elsewhere.
cloak :: Settle.Settle -> TapState.TapState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
cloak settle tapped cloaker card = do
  entered <- Event.changeZoneEntering settle card Zone.Battlefield LibraryPosition.defaultValue (riders tapped) (Just cloaker)
  stillOnBattlefield entered

-- | `cloak` over cards that enter together, as one event (CR 608.2f): several
-- not cloaked "from a single library" (CR 701.58e), Expose the Culprit's exiled
-- pile. One board, one order for what applies as they enter and one for their
-- timestamps, Event.changeZonesTogether's posture.
cloakTogether :: Settle.Settle -> TapState.TapState -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game [ObjectId.ObjectId]
cloakTogether settle tapped cloaker cards = (<* Settle.entryEffects settle (const True)) . Event.simultaneously . Event.together $ do
  before <- State.get
  ordered <- Event.orderEntries (const (Just cloaker)) (Set.fromList cards) cards
  let step (sofar, acc) card = do
        entered <- Event.changeZoneEnteringIn settle (Just before) sofar Nothing Nothing card card Zone.Battlefield LibraryPosition.defaultValue (riders tapped) (Just cloaker) Nothing
        Settle.entryEffects settle (== EntryRun.AsEnters)
        pure (Foldable.foldr Set.insert sofar entered, acc <> entered)
  (_, arrived) <- Event.amongPending (const (Just cloaker)) cards (Foldable.foldlM step (Set.empty, Seq.empty) ordered)
  Restamp.settle (Bookkeeping.nextTimestamp (GameState.bookkeeping before)) (Foldable.toList arrived)
  stillOnBattlefield arrived

-- The arrivals on the battlefield, less any a replacement sent elsewhere.
stillOnBattlefield :: Seq.Seq ObjectId.ObjectId -> Game.Type.Game [ObjectId.ObjectId]
stillOnBattlefield arrived = do
  gs <- State.get
  let onBattlefield oid = fmap Object.zone (Game.lookupObject oid gs) == Just Zone.Battlefield
  pure (filter onBattlefield (Foldable.toList arrived))
