{-# LANGUAGE Safe #-}

-- CR 903.9's command-zone redirect for a departing commander, and the split
-- of a merged permanent's card components a move leaves behind.
module Parun.Engine.Event.CommandZone where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.ReplacementBucket as ReplacementBucket
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- Where a departing merged or melded permanent's split-off card components go,
-- by printing, the rest following the move: CR 903.9c's commander card and CR
-- 731.3e's cards under a token. Empty on every other move.
type ComponentSplit = Map.Map PrintingId.PrintingId (Zone.Zone, LibraryPosition.LibraryPosition)

-- CR 903.9c: the commander cards offerCommandZone split off, to the command zone.
commandSplit :: [PrintingId.PrintingId] -> ComponentSplit
commandSplit = Map.fromList . fmap (\component -> (component, (Zone.Command, LibraryPosition.defaultValue)))

-- CR 718.6: a card with an Astrotorium back goes to its owner's junkyard in the
-- command zone instead (CR 718.6a). The Unstable FAQ's scrapyard is the same
-- step for a card with a Contraption back, but only for one leaving the
-- battlefield. A mandatory rules step on the settled destination.
toJunkyard :: GameState.GameState -> ZoneChange.ZoneChange -> ZoneChange.ZoneChange
toJunkyard gs zc = case Game.sideDeckBack (ZoneChange.departed zc) gs of
  Just SideDeck.Attraction
    | Foldable.notElem (ZoneChange.to zc) [Zone.Battlefield, Zone.Exile, Zone.Command] -> zc {ZoneChange.to = Zone.Command}
  Just SideDeck.Contraption
    | ZoneChange.from zc == Zone.Battlefield && Foldable.notElem (ZoneChange.to zc) [Zone.Battlefield, Zone.Exile, Zone.Command] -> zc {ZoneChange.to = Zone.Command}
  _ -> zc

-- CR 903.9b: the owner's question; Parun.Engine.Commander.commandZoneOffer is
-- the condition, and says why the owner is who is asked. A RULES step rather
-- than a row of Parun.Engine.Replacement.collect, whose optional rows are asked
-- of the row's controller.
--
-- Asked twice over: by `offerCommandZoneFirst` wherever a card's row competes
-- for the same event (CR 616.1e), and here AFTER the loop, of the SETTLED
-- destination (CR 616.2), since a printed redirect can make the offer
-- applicable to the modified event.
offerCommandZone :: ZoneChange.ZoneChange -> Game.Type.Game (ZoneChange.ZoneChange, [PrintingId.PrintingId])
offerCommandZone zc = do
  gs <- State.get
  case Commander.commandZoneOffer zc gs of
    Nothing -> pure (zc, [])
    Just owner -> do
      decision <- Game.choose (Prompt.ReturnCommander (Decide.deciderFor owner gs) owner (ZoneChange.departed zc) Seq.empty)
      pure $ case decision of
        CommandZoneDecision.Leaves -> (zc, [])
        CommandZoneDecision.Returns -> case Commander.commandZoneComponents (ZoneChange.departed zc) gs of
          -- CR 614.6: the destination is rewritten, not the card moved twice.
          -- changeZoneWithCause places it under Object.owner, a stolen
          -- commander too.
          [] -> (zc {ZoneChange.to = Zone.Command}, [])
          -- CR 903.9c: the event's destination is left as it was and only the
          -- named components split off, in changeZoneWithCause, by PRINTING
          -- because no component has an id yet at this point in the funnel.
          components -> (zc, components)

-- CR 616.1e / 903.9b: the command-zone offer as one of the applicable effects
-- the affected object's controller picks among, asked ahead of the card-borne
-- rows of CR 616.1e's bucket. A card's row watching a hand (Synthetic Hand
-- Interdiction, data/scenarios/commander/) stops applying once the offer has
-- moved the destination, and the offer once the row has, so the order decides
-- where the commander ends up.
--
-- Two questions when the controller is not the owner: the controller picks the
-- offer, and rule 903.9b's "may" is still the owner's. When they coincide one
-- answers both. Declined, the offer stays applicable -- rule 903.9b's exception
-- to CR 614.5 -- and is asked again after the next row, or after the loop.
--
-- Not before a CR 616.1a-d bucket, which must be chosen first. Nothing when the
-- bucket is empty either: the post-loop question in `resolveZoneChange` is then
-- the same question. Nor for a draw, whose replacement is chosen before
-- anything applying to the card's move (CR 616.1g).
offerCommandZoneFirst :: GameState.GameState -> ProposedEvent.ProposedEvent -> [ReplacementCandidate.ReplacementCandidate] -> ComponentSplit -> Game.Type.Game (Maybe (ProposedEvent.ProposedEvent, ComponentSplit))
offerCommandZoneFirst gs event bucket split = case (event, fmap Replacement.bucketOf (Maybe.listToMaybe bucket)) of
  (ProposedEvent.WouldChangeZone zc discarded position resolving, Just ReplacementBucket.Other)
    | Map.null split,
      Just owner <- Commander.commandZoneOffer zc gs -> do
        picked <- case Replacement.chooserOf gs event of
          Just chooser | chooser /= owner -> do
            answer <- Game.choose (Prompt.ChooseCommandZoneOfferFirst (Decide.deciderFor chooser gs) chooser (ZoneChange.departed zc))
            pure (answer == OptionalDecision.Exercises)
          _ -> pure True
        if not picked
          then pure Nothing
          else do
            (redirected, components) <- offerCommandZone zc
            pure $ case components of
              _ : _ -> Just (event, commandSplit components)
              []
                | ZoneChange.to redirected /= ZoneChange.to zc -> Just (ProposedEvent.WouldChangeZone redirected discarded position resolving, split)
                | otherwise -> Nothing
  _ -> pure Nothing
