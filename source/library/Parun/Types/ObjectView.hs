{-# LANGUAGE Safe #-}

module Parun.Types.ObjectView where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AffectedBy as AffectedBy
import qualified Parun.Types.AwaitedEvent as AwaitedEvent
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectLink as ObjectLink
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedCard as PrintedCard
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TrackerPlace as TrackerPlace

-- | CR 400.2 / 708.2: an object as one seat sees it, its status always, its
-- characteristics only when that seat may see them, and the card behind a
-- face-down object only when that seat may look at it.
data ObjectView = MkObjectView
  { object :: ObjectId.ObjectId,
    owner :: PlayerId.PlayerId,
    controller :: Maybe PlayerId.PlayerId,
    tapped :: TapState.TapState,
    damage :: Natural.Natural,
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural,
    attachedTo :: Maybe Recipient.Recipient,
    -- | CR 613 / 305.7: its characteristics as projected, a land's stripped rules text emptied.
    characteristics :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 406.3 / 708.5: the card a face-down object is, for a seat that may look at it.
    face :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 613.1 / 702.140e: `face`, or else `characteristics`, under its own static abilities.
    ownEffects :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 208.3 / 707.2: a noncreature permanent's copiable power and toughness.
    printedPowerToughness :: Maybe (Integer, Integer),
    -- | CR 731.2 / 702.140e: a merged permanent's lower components, Nothing if unseen (CR 708.5).
    merged :: Seq.Seq (Maybe CardName.CardName),
    -- | CR 707.2 / 613.2a: the name a permanent a copy effect changed has beneath that effect.
    beneathCopy :: Maybe CardName.CardName,
    -- | The physical cards it is, topmost first, that the seat may see (CR 731.2, 713.8).
    printed :: Seq.Seq PrintedCard.PrintedCard,
    -- | CR 702.143d / 702.143e: what a granted foretell cost takes off, for a seat that may look.
    foretellCostReduction :: Maybe ManaCost.ManaCost,
    -- | CR 113.7a / 602.2a: what an ability on the stack came from.
    ability :: Maybe AbilityView.AbilityView,
    -- | CR 601.2c / 602.2b / 603.3d: what a spell or ability on the stack targets.
    targets :: [Recipient.Recipient],
    -- | CR 700.2: the modes chosen for it on the stack, in printed order, repeats kept (CR 700.2d).
    modes :: Seq.Seq ModeIndex.ModeIndex,
    -- | CR 601.2b / 602.2b: the X announced for a spell or activated ability on the stack.
    announcedX :: Maybe Natural.Natural,
    -- | CR 601.2d / 602.2b / 603.3d: its divisions, one for each divided instance of "target".
    divisions :: Seq.Seq (Map.Map Recipient.Recipient Natural.Natural),
    -- | CR 302.6: a creature that can't attack or pay {T} or {Q} costs yet.
    summoningSick :: Bool,
    -- | CR 701.54b: the player the permanent is the Ring-bearer for.
    ringBearerFor :: Maybe PlayerId.PlayerId,
    -- | CR 310.9: a battle's protector.
    protector :: Maybe PlayerId.PlayerId,
    -- | CR 717.2b: a Class's level, Nothing where it was never levelled.
    classLevel :: Maybe ClassLevel.ClassLevel,
    -- | CR 709.5c: a Room's unlocked halves.
    unlockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- | CR 702.112b / 701.37b / 701.60b / 720.3b: the permanent's designations.
    designations :: Set.Set Designation.Designation,
    -- | CR 701.37c: the numbers held with those designations (Object.designationValues).
    designationValues :: Map.Map Designation.Designation Natural.Natural,
    -- | What is marked on the tracker printed on it now (Object.tracker).
    tracker :: Map.Map (TrackerPlace.TrackerPlace PlayerId.PlayerId Natural.Natural) Natural.Natural,
    -- | CR 716.3d: on an adventure in exile, so a player may play it, though not as the Adventure.
    onAdventure :: Bool,
    -- | CR 309.4: the room of a dungeon its venture marker is on.
    ventureRoom :: Maybe RoomIndex.RoomIndex,
    -- | CR 607.2d: its choices, a secret one the seat is not privy to showing only its chooser.
    chosen :: ObjectChoices.ObjectChoices,
    -- | CR 607.2d: the name of each card `chosen` holds (ObjectChoices.card), a printing outside the game.
    chosenCardNames :: Map.Map Acquisition.Acquisition CardName.CardName,
    -- | Its relations to other objects, carried on this end only, but a pairing on both.
    links :: Seq.Seq ObjectLink.ObjectLink,
    -- | CR 611: the sources of the continuous effects on it, oldest first (CR 613.7), if seen.
    affectedBy :: Seq.Seq AffectedBy.AffectedBy,
    -- | CR 610.3 / 610.4: the event naming no object that returns it or phases it in.
    awaiting :: Maybe AwaitedEvent.AwaitedEvent,
    -- | CR 607.2n: the name of the cards it was exiled with before the game.
    exiledBeforeGame :: Maybe CardName.CardName,
    -- | CR 903.8: what a commander in the command zone costs its owner beyond its mana cost.
    commanderTax :: Maybe (Cost.Cost Keyword.Keyword),
    -- | CR 406.4: the number of a face-down exiled card's pile, the same for every seat.
    faceDownPile :: Maybe Natural.Natural
  }
  deriving (Eq, Show)
