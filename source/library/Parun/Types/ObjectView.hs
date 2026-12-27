{-# LANGUAGE Safe #-}

module Parun.Types.ObjectView where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityView as AbilityView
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
    -- | CR 613 / 305.7: its characteristics as projected, a land's stripped rules text emptied from every list (Parun.Engine.Projection.withRulesTextStrip).
    characteristics :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 406.3 / 708.5: the card a face-down object is, for a seat that may look at it.
    face :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 613.1 / 702.140e: the characteristics `face`, or else `characteristics`, holds under its own static abilities alone, where one applies to it or it is merged: what its printed text, or its cards', says it has.
    ownEffects :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 208.3 / 707.2: a noncreature permanent's copiable power and toughness, which it has none of until it is a creature; Nothing for anything else.
    printedPowerToughness :: Maybe (Integer, Integer),
    -- | CR 731.2 / 702.140e: the cards and tokens under a merged permanent's topmost one, top to bottom, each by the face it shows, and Nothing for a face-down one the seat may not look at (CR 708.5).
    merged :: Seq.Seq (Maybe CardName.CardName),
    -- | CR 707.2 / 613.2a: the name of what a permanent a copy effect changed is beneath that effect, for a seat that sees it face up.
    beneathCopy :: Maybe CardName.CardName,
    -- | The physical cards it is, whatever it copies, that the seat may see, topmost first, each merged or melded one apart (CR 731.2, 713.8): none for a token, a copy of a spell or card, or a card no printing was named for.
    printed :: Seq.Seq PrintedCard.PrintedCard,
    -- | CR 702.143d / 702.143e: what a granted foretell cost takes off the card's mana cost, for a seat that may look at it.
    foretellCostReduction :: Maybe ManaCost.ManaCost,
    -- | CR 113.7a / 602.2a: what an ability on the stack came from, and Nothing for anything else.
    ability :: Maybe AbilityView.AbilityView,
    -- | CR 601.2c / 602.2b / 603.3d: what a spell or ability on the stack targets, and empty for anything else.
    targets :: [Recipient.Recipient],
    -- | CR 700.2: the modes chosen for a modal spell or ability on the stack, in printed order, one chosen again (CR 700.2d) repeated, and empty for anything else.
    modes :: Seq.Seq ModeIndex.ModeIndex,
    -- | CR 601.2b / 602.2b: the X announced for a spell or activated ability on the stack, Nothing for one without.
    announcedX :: Maybe Natural.Natural,
    -- | CR 601.2d / 602.2b / 603.3d: how a spell or ability on the stack is divided among its targets, one division for each divided instance of "target".
    divisions :: Seq.Seq (Map.Map Recipient.Recipient Natural.Natural),
    -- | CR 302.6: a creature on the battlefield that can't attack or pay {T} or {Q} costs yet, its controller not having controlled it since their most recent turn began and it lacking haste.
    summoningSick :: Bool,
    -- | CR 701.54b: the player the permanent is the Ring-bearer for.
    ringBearerFor :: Maybe PlayerId.PlayerId,
    -- | CR 310.9: a battle's protector.
    protector :: Maybe PlayerId.PlayerId,
    -- | CR 717.2b: a Class's level, Nothing where it was never levelled.
    classLevel :: Maybe ClassLevel.ClassLevel,
    -- | CR 709.5c: a Room's unlocked halves.
    unlockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- | CR 702.112b / 701.37b / 701.60b / 720.3b and the rest of
    -- Parun.Types.Designation: the permanent's designations.
    designations :: Set.Set Designation.Designation,
    -- | CR 716.3d: a card exiled as its Adventure resolved, which that
    -- spell's controller may play while it stays exiled.
    onAdventure :: Bool,
    -- | CR 309.4: the room of a dungeon its venture marker is on.
    ventureRoom :: Maybe RoomIndex.RoomIndex,
    -- | CR 607.2d: Object.chosen, less a secret choice (PlayerChoice.SecretChooser) the seat is not privy to (CR 724.4): its chooser is shown, and `numberBy` whole, every player's choice there being public (CR 101.4).
    chosen :: ObjectChoices.ObjectChoices,
    -- | Its relations to other objects (Parun.Engine.PlayerView.objectLinks), carried on this end only, a pairing on both; a seat inverts the rest for the other.
    links :: Seq.Seq ObjectLink.ObjectLink,
    -- | CR 611: the sources whose continuous effects apply to it (Parun.Engine.PlayerView.affectedBy), oldest effect first (CR 613.7), empty unless the seat sees its characteristics.
    affectedBy :: Seq.Seq AffectedBy.AffectedBy,
    -- | CR 610.3 / 610.4: the event naming no object that returns it or phases it in.
    awaiting :: Maybe AwaitedEvent.AwaitedEvent,
    -- | CR 607.2n: the name of the cards it was exiled with before the game.
    exiledBeforeGame :: Maybe CardName.CardName,
    -- | CR 903.8: what a commander in the command zone costs its owner beyond its mana cost, Nothing for anything untaxed.
    commanderTax :: Maybe (Cost.Cost Keyword.Keyword),
    -- | CR 406.4: the number of the pile a face-down exiled card is in (Parun.Engine.Exile.pileNumbers), the same for every seat, and Nothing for anything else.
    faceDownPile :: Maybe Natural.Natural
  }
  deriving (Eq, Show)
