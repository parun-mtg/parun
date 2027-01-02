{-# LANGUAGE Safe #-}

-- | What a game of a match removed from the rest of it (CR 100.6a), and a deck
-- list without it: the cards a ban names, and those taken out of a sideboard
-- (Parun.Engine.Removal).
module Parun.Play.Removed where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Removal as Removal
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchRemovals as MatchRemovals
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

data Removed = MkRemoved
  { banned :: Set.Set CardName.CardName,
    taken :: Map.Map PlayerId.PlayerId [Taken]
  }
  deriving (Eq, Show)

-- | Copies of one printing taken out of a player's list.
data Taken = MkTaken
  { -- | The card's names, one a face.
    names :: Set.Set CardName.CardName,
    -- | The set and collector number, where the printing has one.
    printing :: Maybe (Text.Text, Text.Text),
    copies :: Natural.Natural
  }
  deriving (Eq, Show)

-- | What the game has removed from its match so far.
fromGame :: GameState.GameState -> Removed
fromGame gs =
  let removals = MatchScope.removals (GameState.match gs)
   in MkRemoved (MatchRemovals.banned removals) (fmap (Maybe.mapMaybe (uncurry (takenOf gs)) . Map.toAscList) (MatchRemovals.sideboards removals))

-- | This player's list without those cards, `named` giving every name of the
-- card a line names. A card taken out of the sideboard comes off the line of
-- its own printing first, and out of the main deck only where the sideboard
-- has none, a list its player has swapped cards in since.
--
-- The main deck is made up to its size from the sideboard, which the player
-- may change as they sideboard, and is short where that runs out (the ruling
-- on Look at Me, I'm the DCI, 2020-02-29).
without :: (CardName.CardName -> Set.Set CardName.CardName) -> PlayerId.PlayerId -> Removed -> Text.Text -> Text.Text
without named pid removed text =
  let takes = Map.findWithDefault [] pid (taken removed)
      namesIn written = named (Sideboarding.nameOf written)
      gone written = not (Set.disjoint (banned removed) (namesIn written))
      holdsCards section = Foldable.notElem section [DeckList.Stickers, DeckList.DraftNotes]
      -- A commander, a plane and their like too, which no swap touches.
      kept (section, raw, _) = not (holdsCards section && maybe False (gone . fst) (Sideboarding.cardIn raw))
      rows = Sideboarding.linesOf text
      unbanned = if Foldable.all kept rows then text else Text.unlines (fmap (\(_, raw, _) -> raw) (filter kept rows))
      opened = Sideboarding.open Set.empty unbanned unbanned
      took state taking = snd (takeOut named [side, companion, main] taking state)
      size = fst (Sideboarding.sizes (Sideboarding.open Set.empty text text))
      filled state
        | fst (Sideboarding.sizes state) >= size = state
        | otherwise = maybe state (\written -> filled (Sideboarding.into written state)) (Foldable.find (\written -> Sideboarding.side (Sideboarding.countOf written state) > 0) (Map.keys (Sideboarding.counts state)))
   in if Set.null (banned removed) && Foldable.null takes then text else Sideboarding.listText (filled (Foldable.foldl' took opened takes))

-- | A part of a list a card comes off: its copies there, and one fewer.
type Part = (Sideboarding.Counts -> Natural.Natural, Sideboarding.Counts -> Sideboarding.Counts)

main :: Part
main = (Sideboarding.main, \c -> c {Sideboarding.main = Sideboarding.main c - 1})

side :: Part
side = (Sideboarding.side, \c -> c {Sideboarding.side = Sideboarding.side c - 1})

companion :: Part
companion = (Sideboarding.companion, \c -> c {Sideboarding.companion = Sideboarding.companion c - 1})

-- | A list without these copies, each off the first of these parts to hold
-- one, its own printing's line first; and how each one found was written.
takeOut :: (CardName.CardName -> Set.Set CardName.CardName) -> [Part] -> Taken -> Sideboarding.Sideboarding -> ([Sideboarding.Written], Sideboarding.Sideboarding)
takeOut named parts (MkTaken cards at n) state =
  let printedAs written = DeckList.entryOf (Text.pack "1 " <> written) >>= \(_, _, printed, _) -> printed
      lines' = List.sortOn (\written -> printedAs written /= at) (filter (not . Set.disjoint cards . named . Sideboarding.nameOf) (Map.keys (Sideboarding.counts state)))
      one (found, now) = Maybe.fromMaybe (found, now) . Foldable.asum $ do
        (held, less) <- parts
        pure (fmap (\written -> (written : found, Sideboarding.put written (less (Sideboarding.countOf written now)) now)) (Foldable.find (\written -> held (Sideboarding.countOf written now) > 0) lines'))
   in Foldable.foldl' (\now _ -> one now) ([], state) (replicate (Natural.toIntSaturating n) ())

-- | Copies of this printing in the game, as a list knows them.
takenOf :: GameState.GameState -> PrintingId.PrintingId -> Natural.Natural -> Maybe Taken
takenOf gs printingId n = do
  found <- Game.printingOf printingId gs
  pure (MkTaken (maybe (Removal.namesOf (Printing.card found)) Set.singleton (Printing.filedAs found)) (fmap (\x -> (PrintingIdentity.set x, PrintingIdentity.number x)) (Printing.identity found)) n)
