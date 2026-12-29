{-# LANGUAGE Safe #-}

-- | CR 701.62, manifest dread. A keyword action's procedure is rulebook, so it
-- lives here.
--
-- One opcode rather than three instructions because CR 701.62b's trigger
-- watches the PROCESS: it fires once, after the whole of it, even when some or
-- all of it was impossible, which no reader of the moves inside it can see.
module Parun.Engine.ManifestDread where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Zone as Zone

-- | CR 701.40a's face-down 2\/2, the listing being the rule's and never a
-- card's. A settled count rather than a Quantity, Parun.Engine.Cloak.riders'
-- reason: the rule states no counters.
riders :: EntryRiders.EntryRiders Natural.Natural ability
riders =
  EntryRiders.defaultValue
    { EntryRiders.faceDown =
        Just
          FaceDownState.MkFaceDownState
            { FaceDownState.reason = FaceDownReason.Manifested,
              FaceDownState.listed = FaceDownCharacteristics.defaultValue,
              FaceDownState.turnsUpBefore = Set.empty
            }
    }

-- | CR 701.62a performed by this player on their own library, on behalf of the
-- object `source`.
--
-- Which card is manifested is the player's choice (CR 608.2d); one card is no
-- choice (the Paranormal Analyst ruling) and none is nothing to do. Both cards
-- are looked at first (CR 701.20e).
--
-- "Not manifested this way" is read off the board after the manifest: a
-- looked-at card still in the library is one the manifest did not take, which
-- covers CR 701.40f's refusal (Grafdigger's Cage) as well as the card never
-- chosen. A card a CR 614 replacement sent elsewhere has left the library and
-- is put nowhere.
--
-- The event is recorded unconditionally (CR 701.62b), carrying the cards the
-- graveyard move left IN a graveyard; one a replacement sent elsewhere (Leyline
-- of the Void) was not put there.
--
-- The answer is the permanent the manifest put onto the battlefield, read off
-- the move and never off the choice, so CR 701.40f's refused manifest answers
-- nothing.
manifestDread :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
manifestDread settle source pid = do
  gs <- State.get
  let looked = take 2 (Game.cardsIn Zone.Library pid gs)
  Foldable.traverse_ (Event.look pid) looked
  chosen <- Game.chooseAmong (\decider asked -> Prompt.ChooseCardFromAmong decider asked source) pid looked
  entered <- Traversable.for chosen $ \card ->
    Event.simultaneously (Event.changeZoneEntering settle card Zone.Battlefield LibraryPosition.defaultValue riders (Just pid))
  after <- State.get
  let onBattlefield oid = fmap Object.zone (Game.lookupObject oid after) == Just Zone.Battlefield
      manifested = Foldable.concatMap (filter onBattlefield . Foldable.toList) entered
  let stillInLibrary oid = fmap Object.zone (Game.lookupObject oid after) == Just Zone.Library
      rest = filter stillInLibrary looked
  -- CR 603.8: the one is manifested before the other is put into the graveyard.
  State.modify' Trigger.fileBoards
  arrived <- if Foldable.null rest then pure [] else Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Graveyard)) rest)
  landed <- State.get
  let inGraveyard oid = fmap Object.zone (Game.lookupObject oid landed) == Just Zone.Graveyard
      binned = Seq.fromList (Foldable.concatMap (filter inGraveyard . Foldable.toList) arrived)
  State.modify' (Event.recordEvent (GameEvent.ManifestedDread (ManifestedDread.MkManifestedDread pid binned)))
  pure manifested
