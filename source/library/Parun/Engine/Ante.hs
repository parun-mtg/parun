{-# LANGUAGE Safe #-}

module Parun.Engine.Ante where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OwnershipChange as OwnershipChange
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Teams as Teams

-- | CR 407.3, off the printed face's flag, never its text.
barred :: GameSettings.GameSettings -> Face.Face card -> Bool
barred settings face = Face.anteOnly face && not (GameSettings.ante settings)

-- | CR 108.3: the cards an object is, a merged or melded permanent (CR 731.2,
-- 701.42a) being several. A token, an emblem and a copy are none.
cardsOf :: Object.Object -> [(PrintingId.PrintingId, CardIdentity.CardIdentity)]
cardsOf = fmap snd . ownedCardsOf

-- | 'cardsOf', each beside its owner (CR 108.3), who needn't be the object's.
ownedCardsOf :: Object.Object -> [(PlayerId.PlayerId, (PrintingId.PrintingId, CardIdentity.CardIdentity))]
ownedCardsOf obj =
  let components = Game.componentsOf (Object.source obj)
   in if Seq.null components
        then do
          -- A token that is a commander has an identity too.
          Monad.guard (Game.sourceIsCard (Object.source obj))
          fmap ((,) (Object.owner obj)) . Maybe.maybeToList $ ((,) <$> Game.printingIdOfSource (Object.source obj) <*> Object.identity obj)
        else do
          Just card <- fmap Game.cardOfComponent (Foldable.toList components)
          Just identity <- [ComponentCard.identity card]
          pure (Maybe.fromMaybe (Object.owner obj) (ComponentCard.owner card), (ComponentCard.printing card, identity))

-- | CR 103.2a: the player whose starting deck held a card this object is, if
-- any did (Holder.StartingDeck), whoever owns it now.
startingDeckOf :: Object.Object -> GameState.GameState -> Maybe PlayerId.PlayerId
startingDeckOf obj gs =
  let cards = Set.fromList (fmap snd (cardsOf obj))
   in fmap fst (Foldable.find (not . Set.disjoint cards . Player.startingCards . snd) (Map.toList (GameState.players gs)))

-- | 'startingDeckOf', or CR 608.2h's record of a departed object.
startingDeckWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
startingDeckWithLastKnown oid gs = Monad.join (Game.liveOrLastKnown (\obj -> startingDeckOf obj gs) LastKnown.startingDeckOf oid gs)

-- | CR 108.3, 407.3.
ownerChanged :: Object.Object -> Bool
ownerChanged obj = Foldable.any (\(owner, (_, identity)) -> CardIdentity.startingOwner identity /= owner) (ownedCardsOf obj)

-- | CR 108.3 / 407.3, one row per card: each card of an object in the game
-- (data/scenarios/ante's "CR 108.3 / 731.2 a merged permanent on the battlefield
-- reports the card whose owner changed"), and each card that left the game with
-- its owner (CR 800.4a, GameState.departedCards; its "CR 800.4a Tempest Efreet's
-- new owner concedes and the report still lists it").
ownershipChanges :: GameState.GameState -> Seq.Seq OwnershipChange.OwnershipChange
ownershipChanges gs =
  let changed oid (owner, (printing, identity))
        | CardIdentity.startingOwner identity /= owner = Just (OwnershipChange.MkOwnershipChange oid printing (CardIdentity.startingOwner identity) owner)
        | otherwise = Nothing
   in foldMap (\(oid, obj) -> Seq.fromList (Maybe.mapMaybe (changed oid) (ownedCardsOf obj))) (Map.toAscList (Map.union (GameState.objects gs) (GameState.departedCards gs)))

-- | CR 407.2, as Departure.settle sets the result. A draw has no winner (CR
-- 104.4a), so every card keeps its owner.
--
-- CR 104.2c: a team's win makes every player on it a winner, a departed one
-- included, so the team decides which of them takes each card, asked card by
-- card. CR 805.2 gives a team's choice to its primary player; without the shared
-- team turns option its first seat still playing answers
-- (docs/decisions/who-on-a-winning-team-takes-the-ante.md; data/scenarios/ante's
-- "CR 407.2 / 104.2c the winning team's primary player shares out the ante").
-- So do several players one effect made win (CR 104.2b).
payOut :: Game.Type.Game ()
payOut = do
  gs <- State.get
  let ante = Set.toList (GameState.ante gs)
      payTo oid winner = State.modify' (Game.setOwner oid winner)
      share winners = case filter (\pid -> Foldable.elem pid winners) (Game.stillPlayingInOrder gs) of
        [] -> pure ()
        speaker : _ ->
          Foldable.for_ ante $ \oid -> do
            taker <- Game.chooseAmong (\decider asked -> Prompt.ChoosePlayer decider asked oid) (Game.primaryOf gs speaker) winners
            Foldable.traverse_ (payTo oid) taker
  case GameState.result gs of
    Just (Result.Won winners) -> share (Foldable.toList winners)
    Just (Result.TeamWon team) -> share (filter (\pid -> Teams.teamOf (Game.teams gs) pid == Just team) (GameState.seating gs))
    Just Result.Drawn -> pure ()
    Nothing -> pure ()
