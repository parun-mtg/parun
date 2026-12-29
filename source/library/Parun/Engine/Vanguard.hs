{-# LANGUAGE Safe #-}

-- | CR 902, the Vanguard variant, and CR 313, the card type it is played with.
--
-- There is no GameSettings field for "this is a Vanguard game": every rule in
-- CR 902 is stated of a player's vanguard card, so having one is the whole of
-- being in the variant.
--
-- CR 902.7's activated limb is Parun.Engine.Activate's command-zone arm, proved
-- on Barrin by
-- data/scenarios/vanguard/cr-902-7-a-vanguard-s-activated-ability-may-be-activated-from-the-command-zone.json.
--
-- CR 902.3's vanguard card for every player is deck validation, before the
-- game: Parun.Legality.checkGame.
module Parun.Engine.Vanguard where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Scheme as Scheme
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Source as Source
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Vanguard as Vanguard
import qualified Parun.Types.Zone as Zone

-- | CR 313.1: does this face print the vanguard card type? A CLASSIFICATION over
-- the printed type line, the same closed-half question
-- Parun.Engine.Card.isPermanentType asks, and never a case on which card it is.
isVanguardFace :: Face.Face Card.Card -> Bool
isVanguardFace face = Set.member CardType.Vanguard (TypeLine.types (Face.typeLine face))

-- | CR 313.1: is this object a vanguard card? Read off the printed face rather
-- than through the projection: CR 313.2 keeps the card in the command zone,
-- where nothing in the pool can copy it or change its type.
isVanguard :: ObjectId.ObjectId -> GameState.GameState -> Bool
isVanguard oid gs = maybe False isVanguardFace (Game.faceOf oid gs)

-- | CR 113.6p: does an ability that states no zone function here because of
-- what this command-zone object is? An emblem's does (CR 114.4), a face-up
-- vanguard card's does (CR 902.7 \/ 313.4) and a face-up conspiracy card's does
-- (CR 315.5); everything else falls back on CR 113.6's own default, so a
-- commander's unstated row does nothing here: data/scenarios/commander's pair
-- of Walls of Ba Sing Se scenarios prove it.
--
-- Only the unstated ones: a row that names the command zone functions there
-- whatever the object is (CR 113.6b; Grist, the Hunger Tide as a commander), so
-- a reader asks this after the ability's own stated set, never before it.
--
-- CR 902.7's "face-up" is not asked: no rule parun implements can turn one over
-- (CR 902.3, 313.2). CR 315.5's is asked, since CR 702.106a puts a conspiracy
-- here face down. A regression fence: CR 315.5b already leaves a face-down one
-- no ability to function (Card.faceDownFace). `data/scenarios/conspiracy/`'s
-- Sentinel Dispatch scenario proves the conspiracy arm.
--
-- A plane, phenomenon or scheme card's do only while it is face up (CR 901.7,
-- 904.8), which is membership in GameState.command rather than in a planar or
-- scheme deck.
functionsFromCommandZone :: ObjectId.ObjectId -> GameState.GameState -> Bool
functionsFromCommandZone oid gs = case fmap Object.source (Game.lookupObject oid gs) of
  Just (Source.OfEmblem _) -> True
  Just (Source.OfCard _) -> isVanguard oid gs || (Conspiracy.isConspiracy oid gs && not (Conspiracy.isFaceDownConspiracy oid gs)) || ((Plane.isPlanarCard oid gs || Scheme.isScheme oid gs) && Set.member oid (GameState.command gs))
  _ -> False

-- | CR 113.6 \/ 113.6p: the zone where this object's abilities that state no zone
-- function -- the command zone for an object functionsFromCommandZone names, the
-- battlefield otherwise.
homeZoneOf :: ObjectId.ObjectId -> GameState.GameState -> Zone.Zone
homeZoneOf oid gs = if functionsFromCommandZone oid gs then Zone.Command else Zone.Battlefield

-- | CR 902.3 \/ 902.6: this player's vanguard card, which is theirs to own and
-- sits in the command zone all game.
--
-- The FIRST by id where a player somehow has two, which no deck
-- Parun.Legality.check passes brings: Deck.vanguard holds one (CR 902.1), and
-- a vanguard card in a supplementary deck is misplaced. An unchecked deck can,
-- so the tie is broken.
vanguardOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
vanguardOf pid gs = Foldable.find (\oid -> isVanguard oid gs) (Game.zoneMembers Zone.Command pid gs)

-- | CR 313.6 \/ 313.7: the modifiers this player's vanguard prints, if they have
-- one. THE one reader of Face.vanguard in the engine, so that the three rules
-- that consult the two numbers cannot disagree about which card they came from.
modifiersOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe Vanguard.Vanguard
modifiersOf pid gs = do
  oid <- vanguardOf pid gs
  face <- Game.faceOf oid gs
  Face.vanguard face

-- | The game-start actions this player's vanguard ("you begin the game with")
-- and face-up conspiracies (Emissary's Ploy, CR 315.5a) print
-- (Face.gameStartActions), each beside the card taking it. Off the face it
-- shows, modifiersOf's reason: no copy effect reaches either card.
gameStartActionsOf :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, HandAction.HandAction Card.Card)]
gameStartActionsOf pid gs = do
  oid <- Game.zoneMembers Zone.Command pid gs
  face <- Maybe.maybeToList (Game.faceOf oid gs)
  fmap ((,) oid) (Face.gameStartActions face)

-- | CR 902.5 \/ 902.5b: apply CR 313.6's hand modifier to a base of seven, for
-- both the starting hand size and the maximum hand size. Unchanged for a player
-- with no vanguard.
--
-- CR 107.1b is the floor, which the saturating conversion performs, a
-- regression fence: the largest negative modifier ever printed is Gerrard's -4.
handSize :: Natural.Natural -> PlayerId.PlayerId -> GameState.GameState -> Natural.Natural
handSize base pid gs =
  Integer.toNaturalSaturating (toInteger base + maybe 0 Vanguard.handModifier (modifiersOf pid gs))

-- | CR 902.4: CR 313.7's life modifier, applied to a starting life total by
-- Parun.Engine.Setup.startingLife. Zero for a player with no vanguard.
--
-- An Integer and not a floor, unlike the hand size above: CR 902.4 states no
-- minimum, and CR 104.3b speaks of a life total of "0 or less".
lifeModifierOf :: PlayerId.PlayerId -> GameState.GameState -> Integer
lifeModifierOf pid gs = maybe 0 Vanguard.lifeModifier (modifiersOf pid gs)
