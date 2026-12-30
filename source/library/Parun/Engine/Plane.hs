{-# LANGUAGE Safe #-}

-- | CR 311 and CR 312, plane and phenomenon cards. A card type and not a format:
-- the planar controller is read off the game, and a card of either type
-- announces itself.
module Parun.Engine.Plane where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypeLine as TypeLine

-- | CR 311.1 / 312.1.
isPlanarFace :: Face.Face Card.Card -> Bool
isPlanarFace face =
  let types = TypeLine.types (Face.typeLine face)
   in Set.member CardType.Plane types || Set.member CardType.Phenomenon types

-- | CR 312.1.
isPhenomenonFace :: Face.Face Card.Card -> Bool
isPhenomenonFace face = Set.member CardType.Phenomenon (TypeLine.types (Face.typeLine face))

-- | CR 311.2 / 312.2. Read off the printed face: the card never leaves the
-- command zone, where nothing can copy it or change its type.
isPlanarCard :: ObjectId.ObjectId -> GameState.GameState -> Bool
isPlanarCard oid gs = maybe False isPlanarFace (Game.faceOf oid gs)

-- | CR 901.15c: the seat whose GameState.sideDecks entry holds this player's
-- planar deck: the player themselves, or under the single planar deck option the
-- one seat keyed, which holds the communal deck. Which seat that is is storage,
-- not ownership (CR 901.15b), and it stays keyed after its player leaves.
planarDeckHolder :: PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId
planarDeckHolder pid gs
  | GameSettings.singlePlanarDeck (MatchScope.settings (GameState.match gs)) = maybe pid fst (Map.lookupMin (Game.sideDecksOf SideDeck.Planar gs))
  | otherwise = pid

deckHolder :: SideDeck.SideDeck -> PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId
deckHolder kind pid gs = if kind == SideDeck.Planar then planarDeckHolder pid gs else pid

-- | CR 901.10 / 901.10b: the owner of the phenomenon card this object is a
-- triggered ability from, or a copy of one (CR 707.10b). Through last-known
-- information, since the rule asks it once the phenomenon has left the game with
-- its owner.
phenomenonOwnerOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
phenomenonOwnerOf oid gs = case fmap Object.source (Game.lookupObject oid gs) of
  Just (Source.OfTrigger triggered) ->
    let source = TriggeredAbilitySource.source triggered
     in if maybe False isPhenomenonFace (Game.faceOfWithLastKnown source gs) then Game.ownerWithLastKnown source gs else Nothing
  _ -> Nothing

-- | CR 901.10b: a phenomenon's ability whose phenomenon's owner has left is the
-- planar controller's, whoever put it on the stack (CR 707.10;
-- data/scenarios/planechase/cr-707-10-a-copy-of-a-phenomenon-s-ability-is-its-copier-s-while-the-phenomenon-s-owner-plays.json).
isOrphanedPhenomenonAbility :: ObjectId.ObjectId -> GameState.GameState -> Bool
isOrphanedPhenomenonAbility oid gs = maybe False (\x -> Foldable.notElem x (Game.stillPlaying gs)) (phenomenonOwnerOf oid gs)

-- | CR 311.5 / 312.4 / 901.6, and CR 901.12b under the shared team turns option.
-- While the active seat's team has left, CR 800.4p's heir: the primary player of
-- the next still-playing seat in turn order
-- (data/scenarios/planechase/cr-311-5-a-departing-active-player-s-plane-is-replaced-from-the-next-seat-s-planar-deck.json).
-- Derived, not stored, since TurnRegisters.activePlayer still names the seat (CR
-- 800.4j).
--
-- In Grand Melee, the planar controller of the turn being worked; each marker's
-- is 'markerController'.
planarController :: GameState.GameState -> PlayerId.PlayerId
planarController gs = Game.primaryOf gs (heirOf (TurnRegisters.activePlayer (GameState.turn gs)) gs)

-- CR 800.4p / 901.6: the next still-playing seat in turn order once this one's
-- player has left.
heirOf :: PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId
heirOf seat gs =
  let playing = Game.stillPlaying gs
      order = Turn.turnOrder gs
      after = drop 1 (List.dropWhile (/= seat) order) <> order
   in if Foldable.elem seat playing then seat else Maybe.fromMaybe seat (Foldable.find (\x -> Foldable.elem x playing) after)

-- | CR 901.6 / 901.14a: whose planar control a Grand Melee turn marker carries,
-- the heir's while the marker waits at a departed holder's seat (CR 807.4c).
-- Nobody's once CR 901.14b has ended it (TurnMarker.lapsed).
markerController :: TurnMarker.TurnMarker -> GameState.GameState -> Maybe PlayerId.PlayerId
markerController marker gs
  | TurnMarker.lapsed marker = Nothing
  | otherwise = Just (heirOf (TurnMarker.holder marker) gs)

-- | CR 901.14a.
isGrandMelee :: GameState.GameState -> Bool
isGrandMelee gs = GameSettings.grandMelee (MatchScope.settings (GameState.match gs))

-- | CR 901.6 / 901.14a.
planarControllers :: GameState.GameState -> [PlayerId.PlayerId]
planarControllers gs
  | isGrandMelee gs = Maybe.mapMaybe (\x -> markerController x gs) (GameState.turnMarkers gs)
  | otherwise = [planarController gs]

-- | CR 901.6 / 901.14a, a Grand Melee card's being its own turn marker's
-- (docs/decisions/which-planar-controller-controls-a-grand-melee-plane.md).
-- Nothing for a card whose marker carries no planar control.
planarControllerOf :: Object.Object -> GameState.GameState -> Maybe PlayerId.PlayerId
planarControllerOf obj gs
  | isGrandMelee gs = Object.planarMarker obj >>= \n -> Foldable.find ((== n) . TurnMarker.number) (GameState.turnMarkers gs) >>= (\x -> markerController x gs)
  | otherwise = Just (planarController gs)

-- | CR 109.4 for a command-zone object: the planar controller for a face-up plane
-- or phenomenon card (CR 901.6), the owner for everything else there (CR 114.2,
-- CR 902.6) -- and, unreached, for a Grand Melee planar card whose marker carries
-- no planar control, which Parun.Engine.Planechase puts on the bottom first.
commandControllerOf :: ObjectId.ObjectId -> Object.Object -> GameState.GameState -> PlayerId.PlayerId
commandControllerOf oid obj gs
  | isPlanarCard oid gs = Maybe.fromMaybe (Object.owner obj) (planarControllerOf obj gs)
  | otherwise = Object.owner obj

-- | CR 801.18 / 901.13
-- (data/scenarios/planechase/cr-801-18-a-face-up-tazeem-stops-a-creature-outside-the-planar-controller-s-range-from-blocking.json;
-- Parun.PlanechaseSpec's "CR 901.13 a Grand Melee Tazeem reaches only its
-- controller's range").
--
-- Through last-known information (CR 608.2b): an ability of a plane that has
-- since left the command zone is still a planar card's (Parun.PlanechaseSpec's
-- "CR 801.18 Akoum's chaos still reaches outside the range after Akoum leaves
-- the game").
exemptFromRange :: ObjectId.ObjectId -> GameState.GameState -> Bool
exemptFromRange oid gs = not (isGrandMelee gs) && maybe False isPlanarFace (Game.faceOfWithLastKnown oid gs)

-- | CR 801.10 / 801.11 / 801.18: whose range of influence an ability of this
-- source sees and affects through, or nobody's for a source 'exemptFromRange',
-- which Parun.Engine.Players.table reads as the whole table.
rangePerspective :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Maybe PlayerId.PlayerId
rangePerspective source controller gs = if exemptFromRange source gs then Nothing else Just controller

-- | CR 901.12c: does an ability of this source read "you" as the planar team?
-- The ability still exists once, controlled by the planar controller (CR 311.7,
-- 901.6, 113.8); a player reference it writes as "you" names both members,
-- while an instruction's unstated subject (CR 608.2c) is the planar controller
-- alone (docs/decisions/a-planes-you-is-the-planar-team.md).
readsYouAsTeam :: ObjectId.ObjectId -> GameState.GameState -> Bool
readsYouAsTeam source gs = GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)) && exemptFromRange source gs

-- | The players a "you" of this source's ability names, the controller first. A
-- trigger condition matches the act of any of them, once (Event.Trigger's
-- eventTriggers); "your hand" is each member's
-- (Resolve.Slots.objectRefObjects), but for a move (CR 810.5,
-- Resolve.Arms.Zones.moveToZone); ascend counts and blesses the team
-- (PlayerDesignation.gaining).
planarYous :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
planarYous source controller gs
  | readsYouAsTeam source gs = controller : filter (Teams.sameTeam (Game.teams gs) controller) (Game.stillPlaying gs)
  | otherwise = [controller]

-- | CR 901.12c: a player scope a planar ability's instruction writes, baked into
-- the stored effect the instruction installs (Resolve.Arms.Objects'
-- affectPlayers and forbidAttack).
teamScope :: ObjectId.ObjectId -> GameState.GameState -> PlayerScope.PlayerScope -> PlayerScope.PlayerScope
teamScope source gs scope = case scope of
  PlayerScope.Related relation | readsYouAsTeam source gs -> PlayerScope.Related (PlayerRelation.asPlanarTeam relation)
  _ -> scope
