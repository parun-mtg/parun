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

-- CR 718.6: a card with an Astrotorium back bound anywhere but the battlefield,
-- exile or the command zone goes to the command zone instead, where it is face
-- up in its owner's junkyard (CR 718.6a). The Unstable FAQ's scrapyard is the
-- same step for a card with a Contraption back, narrower in where it reaches:
-- only one leaving the battlefield for anywhere but exile, and the scrapyard is
-- held as the junkyard is. A rules step on the settled destination,
-- offerCommandZone's posture below and for its reason; mandatory, so nothing is
-- asked.
toJunkyard :: GameState.GameState -> ZoneChange.ZoneChange -> ZoneChange.ZoneChange
toJunkyard gs zc = case Game.sideDeckBack (ZoneChange.departed zc) gs of
  Just SideDeck.Attraction
    | Foldable.notElem (ZoneChange.to zc) [Zone.Battlefield, Zone.Exile, Zone.Command] -> zc {ZoneChange.to = Zone.Command}
  Just SideDeck.Contraption
    | ZoneChange.from zc == Zone.Battlefield && Foldable.notElem (ZoneChange.to zc) [Zone.Battlefield, Zone.Exile, Zone.Command] -> zc {ZoneChange.to = Zone.Command}
  _ -> zc

-- CR 903.9b: "if a commander would be put into its owner's hand or library from
-- anywhere, its owner may put it into the command zone instead". The question;
-- Parun.Engine.Commander.commandZoneOffer is the condition, and says why the owner
-- is who is asked.
--
-- A RULES step in the funnel rather than a third segment of
-- Parun.Engine.Replacement.collect, which holds a battlefield permanent's printed
-- static abilities and the floating rows a resolution installed -- both things a
-- CARD carries. Synthesizing a ReplacementEffect.ZoneChangeR from rule 903.9b
-- would put a rules-invented value into the structure whose whole point is that it
-- came from data. ZoneChangeR.optional is a card's printed "you may", asked of
-- the row's controller, where rule 903.9b's is the commander's owner's and is
-- asked again after the loop (below), which no row can be.
-- Parun.Engine.Cast.legendaryRestrictionOk takes the same posture toward CR 205.4e:
-- a restriction the rulebook states is asked by the engine, not modelled as
-- something a card carries.
--
-- Asked twice over: by `offerCommandZoneFirst` wherever a card's row competes
-- for the same event, which is its place in CR 616.1e's ordering, and here AFTER
-- the loop, of the SETTLED destination, which is CR 616.2's -- a printed redirect
-- that moved a graveyard-bound commander into a library makes the offer
-- applicable to the modified event. A redirect that already moved this move off a
-- hand or a library is the event that happens, and rule 903.9b has nothing to say
-- about it.
--
-- No case on effect identity: the question is a proposed event's destination ZONE
-- and whether its subject is a commander.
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
          -- CR 614.6: the modified event is what happens, so the destination is
          -- rewritten rather than the card being moved twice. changeZoneAttaching
          -- places it under Object.owner, which is rule 903.9b's "its owner" for a
          -- stolen commander too.
          [] -> (zc {ZoneChange.to = Zone.Command}, [])
          -- CR 903.9c: a melded or merged commander with a component that is no
          -- commander does NOT go to the command zone whole. "That permanent and each component representing it that
          -- isn't a commander are put into the appropriate zone, and the card
          -- that represents it and is a commander is put into the command zone"
          -- -- so the event's destination is left as it was and only the named
          -- components split off, which changeZoneAttaching performs where CR
          -- 713.8's own split already places one object per component.
          --
          -- Reported rather than performed here for that reason: no component
          -- exists yet at this point in the funnel, so a card the rule names
          -- can only be identified by its PRINTING, and the id it will get is
          -- minted several steps later.
          components -> (zc, components)

-- CR 616.1e / 903.9b: the command-zone offer as one of the applicable effects
-- the affected object's controller picks among, asked ahead of the card-borne
-- rows of CR 616.1e's bucket. A card's row watching a hand (Synthetic Hand
-- Interdiction, data/scenarios/commander/) stops applying once the offer has moved the
-- destination, and the offer stops applying once the row has, so which goes
-- first decides where the commander ends up.
--
-- Two questions when the controller is not the owner: CR 616.1 lets the
-- controller pick the offer, and rule 903.9b's "may" is still the owner's. The
-- owner alone answers both when they coincide, since picking the offer and then
-- declining it is picking nothing. Declined, the offer stays applicable -- rule
-- 903.9b's exception to CR 614.5 -- and is asked again after the next row, or
-- after the loop.
--
-- Not before a CR 616.1a-d bucket, which must be chosen first. Nothing when the
-- bucket is empty either: with no row to order against, the post-loop question
-- in `resolveZoneChange` is the same question.
--
-- A draw is not a second place the ordering reaches: CR 616.1g has a draw
-- replacement (Words of Worship) chosen before anything applying to the card's
-- move, which is an event contained within the draw.
--
-- No case on effect identity: the question is the proposed event's destination
-- ZONE and whether its subject is a commander, as `offerCommandZone`'s.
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
