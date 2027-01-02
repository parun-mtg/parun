{-# LANGUAGE Safe #-}

-- | CR 315, conspiracy cards, and CR 702.106's hidden agenda. A card type and not
-- a format: every rule in CR 315 is stated of a conspiracy CARD, so no
-- GameSettings field names one.
module Parun.Engine.Conspiracy where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.RuleFamily as RuleFamily
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Format as Format
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RuleFamily as RuleFamily.Type
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone

-- | CR 205.2a, over the printed type line.
isConspiracyFace :: Face.Face Card.Card -> Bool
isConspiracyFace face = Set.member CardType.Conspiracy (TypeLine.types (Face.typeLine face))

-- | CR 315.3. Read off the card behind the object (Game.faceUpFaceOf): CR 315.5b
-- leaves a face-down one with no characteristics, yet it is still a conspiracy
-- card that CR 315.3 holds in the command zone.
isConspiracy :: ObjectId.ObjectId -> GameState.GameState -> Bool
isConspiracy oid gs = maybe False isConspiracyFace (Game.faceUpFaceOf oid gs)

-- | CR 315.2. Read off the printed face: a card outside the game has no object to
-- project (CR 400.11).
inSideboard :: PlayerId.PlayerId -> GameState.GameState -> Map.Map PrintingId.PrintingId Natural.Natural
inSideboard pid gs =
  let pool = maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))
      admits printingId = maybe False (isConspiracyFace . Game.resolveFaceFor Nothing) (Game.cardOfPrinting printingId gs)
   in Map.filterWithKey (\printingId n -> n > 0 && admits printingId) pool

-- | CR 315.5b / 315.7.
isFaceDownConspiracy :: ObjectId.ObjectId -> GameState.GameState -> Bool
isFaceDownConspiracy oid gs =
  isConspiracy oid gs && maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs)

-- | CR 702.106a / 702.106b, or CR 702.106f's double agenda. Written to
-- ObjectChoices.names, which Filter.HasChosenName reads off the source (CR
-- 702.106d).
--
-- The names are in no seat's view (Parun.Engine.Driver.seated), so a later
-- chooser's answerer cannot read an earlier player's, nor any seat how many
-- there are (Parun.PlayerViewSpec's "CR 702.106b / 702.106f a hidden agenda's
-- names").
hideAgenda :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
hideAgenda pid oid = do
  gs <- State.get
  case Game.faceOf oid gs >>= agendaNames . Face.keywords of
    Nothing -> pure ()
    Just count -> do
      State.modify' (Game.turnFacing (Facing.faceDown FaceDownReason.HiddenAgenda) oid)
      let decider = Decide.deciderFor pid gs
          -- CR 702.106f's "two different": each later name excludes the earlier.
          ask chosen _ = do
            name <- Game.choose (Prompt.ChooseCardName decider pid oid (Filter.And (fmap (Filter.Not . Filter.HasName) (Set.toList chosen))) Seq.empty) >>= Game.lookUpChosenName
            pure (Set.insert name chosen)
      names <- Foldable.foldlM ask Set.empty [1 .. count]
      State.modify' $ \g -> Game.recordChoice Chosen.Names (Game.acquisitionOf oid g) (const (Just (Map.singleton pid names))) oid g

-- | CR 101.1 / 903.6: every commander face down and secret, where a conspiracy
-- face up in the command zone says so (Command From the Shadows).
keepCommandersSecret :: GameState.GameState -> GameState.GameState
keepCommandersSecret gs =
  let says oid = isConspiracy oid gs && maybe False Face.hidesCommanders (Game.faceOf oid gs)
   in if Foldable.any says (GameState.command gs) then Commander.hideAll gs else gs

-- | CR 702.106a, 702.106f: how many names a face's agenda chooses.
agendaNames :: Map.Map Keyword.Keyword a -> Maybe Natural.Natural
agendaNames keywords
  | Map.member Keyword.DoubleAgenda keywords = Just 2
  | Map.member Keyword.HiddenAgenda keywords = Just 1
  | otherwise = Nothing

-- | CR 702.106c / 116.2j. CR 315.6 makes the owner the controller, so the
-- owner-indexed command zone is the controller's. Priority has no conjunct:
-- Parun.Engine.Action.legalActions is asked only of the priority holder.
turnable :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
turnable pid gs = filter (\x -> isFaceDownConspiracy x gs) (Game.zoneMembers Zone.Command pid gs)

-- | CR 702.106c. Not CR 116.2b's turning a permanent face up, so it records no
-- GameEvent.TurnedFaceUp: a conspiracy is never a permanent (CR 315.3).
-- Game.turnFacing gives it CR 613.7j's new timestamp.
turnFaceUp :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
turnFaceUp pid oid = do
  gs <- State.get
  Monad.when (Foldable.elem oid (turnable pid gs)) (State.modify' (Game.turnFacing Facing.FaceUp oid))

-- | CR 100.2b / 315.5a: a minimum deck size less what the faces of a player's
-- conspiracies, each with how many copies, take off it, cumulatively
-- (Advantageous Proclamation's 2014-05-29 ruling).
reducedMinimum :: [(Face.Face Card.Card, Natural.Natural)] -> Natural.Natural -> Natural.Natural
reducedMinimum conspiracies least =
  let taken = Foldable.sum $ do
        (face, copies) <- conspiracies
        DeckRule.MinimumReducedBy n <- Set.toList (Face.deckRules face)
        pure (copies * n)
   in least - min least taken

-- | CR 903.5e: the minimum deck size the faces of a player's commanders state,
-- or the format's.
--
-- Unprinted: two commanders that each state one, of which this takes the first.
statedMinimum :: [Face.Face Card.Card] -> Natural.Natural -> Natural.Natural
statedMinimum commanders least =
  Maybe.fromMaybe least . Maybe.listToMaybe $ do
    face <- commanders
    DeckRule.MinimumSetTo n <- Set.toList (Face.deckRules face)
    pure n

-- | CR 100.2: the least this player's starting deck could hold: the format's or
-- their commander's, less what the conspiracies in their command zone take off
-- it.
minimumDeckSize :: PlayerId.PlayerId -> GameState.GameState -> Natural.Natural
minimumDeckSize pid gs =
  let conspiracies = fmap (\face -> (face, 1 :: Natural.Natural)) (Maybe.mapMaybe (\oid -> Game.faceOf oid gs) (Game.zoneMembers Zone.Command pid gs))
      family = maybe RuleFamily.Type.Constructed Format.rules (GameSettings.format (MatchScope.settings (GameState.match gs)))
   in reducedMinimum conspiracies (statedMinimum (Commander.commanderFacesOf pid gs) (RuleFamily.minimumDeckSize family))
