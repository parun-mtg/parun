{-# LANGUAGE Safe #-}

-- | The cards a game of a match banked (Parun.Engine.Bank), and a deck list for
-- its next game with them in its Banked section (Deck.banked).
module Parun.Play.Banked where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.DeckList as DeckList
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Removed as Removed
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Types.Banked as Banked
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId

-- | The cards this game and its subgames banked, by who began the game with
-- them: none banked in an earlier game of the match.
fromGame :: GameState.GameState -> Map.Map PlayerId.PlayerId [Removed.Taken]
fromGame gs =
  let tallied :: Map.Map PlayerId.PlayerId (Map.Map PrintingId.PrintingId Natural.Type.Natural)
      fresh = Map.filter (not . Banked.earlier) (MatchScope.banked (GameState.match gs))
      tallied = Map.fromListWith (Map.unionWith (+)) (fmap (\(identity, card) -> (CardIdentity.startingOwner identity, Map.singleton (Banked.printing card) 1)) (Map.toList fresh))
   in fmap (Maybe.mapMaybe (uncurry (Removed.takenOf gs)) . Map.toAscList) tallied

-- | This player's list with those cards banked, `named` as in Removed.without:
-- out of its main deck, or else its sideboard. A card in neither, which an
-- effect brought into the game, is banked all the same.
into :: (CardName.CardName -> Set.Set CardName.CardName) -> PlayerId.PlayerId -> Map.Map PlayerId.PlayerId [Removed.Taken] -> Text.Text -> Text.Text
into named pid cards text =
  let bank (written, state) taking =
        let (found, left) = Removed.takeOut named [Removed.main, Removed.side, Removed.companion] taking state
            missing = Natural.toIntSaturating (Removed.copies taking) - Foldable.length found
         in (written <> found <> replicate missing (writtenAs taking), left)
      (banked, rest) = Foldable.foldl' bank ([], Sideboarding.open Set.empty text text) (Map.findWithDefault [] pid cards)
      added = fmap (\(written, n) -> Text.pack (show n <> " ") <> written) (Map.toAscList (Map.fromListWith (+) (fmap (\written -> (written, 1 :: Int)) banked)))
      heading = DeckList.heading DeckList.Banked
      section rows = case break (== heading) rows of
        (before, header : after) -> before <> (header : added <> after)
        (_, []) -> rows <> (Text.empty : heading : added)
   in if Foldable.null banked then text else Text.unlines (section (Text.lines (Sideboarding.listText rest)))

-- | A card no line of the list names, by its first name and its printing.
writtenAs :: Removed.Taken -> Sideboarding.Written
writtenAs taking =
  foldMap CardName.unwrap (Set.lookupMin (Removed.names taking))
    <> foldMap (\(set, number) -> Text.pack " (" <> set <> Text.pack ") " <> number) (Removed.printing taking)
