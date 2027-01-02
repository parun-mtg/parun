{-# LANGUAGE Safe #-}

-- Un-cards: cards removed from the game, or from the whole match (CR 100.6a),
-- rather than put in a zone. No rule covers it, so it is no zone change (CR
-- 400.7): each object ceases to exist with no event, and nothing sees it go.
-- CR 603.6c has a permanent leaving the game trigger leaves-the-battlefield
-- abilities only where its owner left.
module Parun.Engine.Removal where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Outside as Outside
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchRemovals as MatchRemovals
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.OutsideObject as OutsideObject
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Source as Source

-- These objects cease to exist together, each remembered as it last was for
-- the rest of the resolution (CR 608.2h).
removeObjects :: [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
removeObjects oids gs = Foldable.foldl' (Leave.leaveTheGame gs) gs oids

-- The names a card may be chosen by: each of its faces' (CR 201.4b-f).
namesOf :: Card.Card -> Set.Set CardName.CardName
namesOf = Set.fromList . fmap Face.name . NonEmpty.toList . Card.faces

-- These names banned for the rest of the match, and every card with one gone.
ban :: Set.Set CardName.CardName -> GameState.GameState -> GameState.GameState
ban names = removeNamed names . overRemovals (\x -> x {MatchRemovals.banned = Set.union names (MatchRemovals.banned x)})

overRemovals :: (MatchRemovals.MatchRemovals -> MatchRemovals.MatchRemovals) -> GameState.GameState -> GameState.GameState
overRemovals f gs = gs {GameState.match = (GameState.match gs) {MatchScope.removals = f (MatchScope.removals (GameState.match gs))}}

-- Every card with one of these names removed, in whatever zone of this game or
-- of one on hold, and in every sideboard. A card is known by its PRINTED names
-- and never an object's current ones:
-- docs/decisions/which-cards-a-ban-removes.md. A token or a copy is no card.
--
-- A melded or merged permanent goes whole, whichever of its cards is so named:
-- what the rest would be is not kept apart from what they were merged into
-- (Event.Merge.merge).
removeNamed :: Set.Set CardName.CardName -> GameState.GameState -> GameState.GameState
removeNamed names gs =
  let named printingId = maybe False (not . Set.disjoint names . namesOf) (Game.cardOfPrinting printingId gs)
      goes obj = case Object.source obj of
        Source.OfCard printingId -> named printingId
        Source.OfMeld meld -> meldGoes meld
        Source.OfMerge components -> Foldable.any (componentGoes . ShownComponent.component) components
        _ -> False
      meldGoes meld = named (MeldSource.result meld) || Foldable.any (named . ComponentCard.printing) (MeldSource.components meld)
      componentGoes component = case component of
        MergeComponent.OfCard card -> named (ComponentCard.printing card)
        MergeComponent.OfMeld meld -> meldGoes meld
        MergeComponent.OfToken _ _ -> False
      outsideGoes entry = named (OutsideObject.printing entry) || Foldable.any (named . ComponentCard.printing) (OutsideObject.cards entry)
      gone = removeObjects (Map.keys (Map.filter goes (GameState.objects gs))) gs
      pooled player = player {Player.outsideTheGame = Map.filterWithKey (\printingId _ -> not (named printingId)) (Player.outsideTheGame player)}
   in gone
        { GameState.players = fmap pooled (GameState.players gone),
          GameState.outsideObjects = Map.filter (not . outsideGoes) (GameState.outsideObjects gone)
        }

-- CR 400.11a: `chooser` looks at `owner`'s sideboard and removes `count` cards
-- of their choice from the match, or every one where it holds no more (CR
-- 609.3). Nothing while another player decides for the chooser
-- (Outside.seesOutside).
fromSideboard :: PlayerId.PlayerId -> Natural.Natural -> PlayerId.PlayerId -> Game.Type.Game ()
fromSideboard chooser count owner = do
  gs <- State.get
  let cards = Outside.sideboardOf owner gs
      offered = Map.fromListWith (+) (fmap (\card -> (card, 1 :: Natural.Natural)) cards)
      wanted = min count (List.genericLength cards)
  Monad.when (Outside.seesOutside chooser gs) $ do
    held <- Outside.lookOutside chooser owner cards
    State.modify' (\g -> Foldable.foldl' (flip Outside.forgetFound) g held)
    answer <- case NonEmpty.nonEmpty (Map.toList offered) of
      -- Copies of one printing are alike, and so is every way to take them all.
      Just candidates | Map.size offered > 1 && wanted < List.genericLength cards -> do
        g <- State.get
        Game.choose (Prompt.ChooseFromOutsideTheGame (Decide.deciderFor chooser g) chooser candidates wanted wanted)
      _ -> pure []
    Foldable.for_ (Outside.settleOutside id offered wanted wanted answer) $ \card -> case card of
      OutsideCard.InPool printingId -> State.modify' (takeFromSideboard owner printingId)
      -- A game on hold's cards are in no sideboard.
      OutsideCard.InAnotherGame _ -> pure ()

-- One card out of a sideboard and out of the match.
takeFromSideboard :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
takeFromSideboard owner printingId =
  overRemovals (\x -> x {MatchRemovals.sideboards = Map.insertWith (Map.unionWith (+)) owner (Map.singleton printingId 1) (MatchRemovals.sideboards x)})
    . Outside.spendFromPool owner printingId

-- CR 730.5: `now`, the main game resumed, without the cards its subgame
-- banned since `before`, which are in the main game's zones too.
afterSubgame :: GameState.GameState -> GameState.GameState -> GameState.GameState
afterSubgame before now =
  let banned = MatchRemovals.banned . MatchScope.removals . GameState.match
   in removeNamed (Set.difference (banned now) (banned before)) now

-- How many of each card were taken out of this player's sideboard in `now`
-- that had not been in `before`.
takenSince :: GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> Map.Map PrintingId.PrintingId Natural.Natural
takenSince before now pid =
  let taken = Map.findWithDefault Map.empty pid . MatchRemovals.sideboards . MatchScope.removals . GameState.match
   in Map.mapMaybe (\n -> if n > 0 then Just n else Nothing) (Map.differenceWith (\n m -> if n > m then Just (n - m) else Nothing) (taken now) (taken before))
