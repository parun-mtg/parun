{-# LANGUAGE Safe #-}

-- | A deck list whose player swaps cards between its main deck and sideboard,
-- as between the games of a match (CR 100.4, Parun.Play.Series).
module Parun.Play.Sideboarding where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Legality as Legality
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Violation as Violation

-- | A card as its lines write it after their count: its name, printing and
-- annotations. Two printings of a card are two of these.
type Written = Text.Text

-- | How many copies of a card a list holds in each part a swap touches.
data Counts = MkCounts
  { main :: Natural.Natural,
    side :: Natural.Natural,
    -- | CR 702.139a: under the list's Companion header, which its sideboard
    -- counts.
    companion :: Natural.Natural
  }
  deriving (Eq, Show)

data Sideboarding = MkSideboarding
  { -- | The list the match started with, which a reset goes back to.
    started :: Text.Text,
    -- | The list `counts` is a change from, its last game's until a reset.
    basis :: Text.Text,
    counts :: Map.Map Written Counts,
    -- | The names of the basic land cards (CR 205.4c).
    basics :: Set.Set CardName.CardName
  }
  deriving (Eq, Show)

-- | A list as its last game was played with it, this one what the match
-- started with, these its basic land cards by name.
open :: Set.Set CardName.CardName -> Text.Text -> Text.Text -> Sideboarding
open named first current = MkSideboarding {started = first, basis = current, counts = countsOf current, basics = named}

-- | Back to the deck the match started with.
reset :: Sideboarding -> Sideboarding
reset state = open (basics state) (started state) (started state)

-- | The basic lands offered to a Limited deck besides those it has.
offered :: [CardName.CardName]
offered = fmap (CardName.MkCardName . Text.pack) ["Plains", "Island", "Swamp", "Mountain", "Forest"]

-- | The name a card is written by.
nameOf :: Written -> CardName.CardName
nameOf written = maybe (CardName.MkCardName written) (\(_, name, _, _) -> name) (DeckList.entryOf (Text.pack "1 " <> written))

-- | Whether the player has anything to swap: cards in a sideboard, or a
-- Limited deck, whose basic lands are free.
swappable :: Text.Text -> Bool
swappable text = limited text || Foldable.any (\n -> side n + companion n > 0) (countsOf text)

-- | CR 100.2b: whether a list is a Limited deck's.
limited :: Text.Text -> Bool
limited text = DeckList.formatOf text == Just (Text.pack "limited")

-- | The format a list's sizes are held to: the one it names, or else, as
-- most shipped lists name none, Commander's with a commander (CR 903.5a) and
-- constructed's without (CR 100.2a).
formatOf :: Text.Text -> Text.Text
formatOf text
  | Just named <- DeckList.formatOf text = named
  | Foldable.any (\(section, raw, _) -> section == DeckList.Commander && Maybe.isJust (cardIn raw)) (linesOf text) = Text.pack "commander"
  | otherwise = Text.pack "constructed"

-- | Whether any number of a card may be added or taken out: a basic land in
-- a Limited deck (CR 100.2b).
free :: Sideboarding -> Written -> Bool
free state written = limited (started state) && Set.member (nameOf written) (basics state)

none :: Counts
none = MkCounts 0 0 0

-- | A card's copies.
countOf :: Written -> Sideboarding -> Counts
countOf written = Map.findWithDefault none written . counts

-- | One copy moved into the main deck, a companion last.
into :: Written -> Sideboarding -> Sideboarding
into written state =
  let had = countOf written state
   in case () of
        _
          | side had > 0 -> put written had {main = main had + 1, side = side had - 1} state
          | companion had > 0 -> put written had {main = main had + 1, companion = companion had - 1} state
          | free state written -> put written had {main = main had + 1} state
          | otherwise -> state

-- | One copy moved out of the main deck: back to being the companion it
-- started the match as, or else to the sideboard, or out of the deck for a
-- basic land beyond those the sideboard started with, where they are free.
out :: Written -> Sideboarding -> Sideboarding
out written state =
  let had = countOf written state
      first = Map.findWithDefault none written (countsOf (started state))
      left = had {main = Natural.minusSaturating (main had) 1}
   in case () of
        _
          | main had == 0 -> state
          | companion had < companion first -> put written left {companion = companion had + 1} state
          | free state written, side had >= side first -> put written left state
          | otherwise -> put written left {side = side had + 1} state

put :: Written -> Counts -> Sideboarding -> Sideboarding
put written now state = state {counts = if now == none then Map.delete written (counts state) else Map.insert written now (counts state)}

-- | The cards in the main deck, then those in the sideboard.
sizes :: Sideboarding -> (Natural.Natural, Natural.Natural)
sizes state = (Foldable.sum (fmap main (counts state)), Foldable.sum (fmap (\n -> side n + companion n) (counts state)))

-- | Each part a swap touches, and its count.
parts :: [(DeckList.Section, Counts -> Natural.Natural)]
parts = [(DeckList.Main, main), (DeckList.Side, side), (DeckList.Companion, companion)]

-- | A list's lines, each with the section it is in, and the card it holds
-- and how many where a swap touches it.
linesOf :: Text.Text -> [(DeckList.Section, Text.Text, Maybe (Written, Natural.Natural))]
linesOf text =
  let rows = Text.lines text
      entry section raw = Monad.guard (Foldable.elem section (fmap fst parts)) *> cardIn raw
   in zipWith (\section raw -> (section, raw, entry section raw)) (drop 1 (DeckList.sectionsOf rows)) rows

-- | The card a line of a section of cards holds, and how many.
cardIn :: Text.Text -> Maybe (Written, Natural.Natural)
cardIn raw = do
  let line = Text.strip raw
  Monad.guard (not (Text.null line) && not (headed line) && not (DeckList.isNameHeader line))
  Monad.guard (Maybe.isNothing (DeckList.formatNamed line))
  (n, written) <- DeckList.countOf line
  pure (written, n)

-- | How many commanders the list designates (CR 903.3).
commanders :: Sideboarding -> Natural.Natural
commanders state = Foldable.sum (Maybe.mapMaybe (\(section, raw, _) -> Monad.guard (section == DeckList.Commander) *> fmap snd (cardIn raw)) (linesOf (basis state)))

-- | Whether a line is a section's header.
headed :: Text.Text -> Bool
headed = Maybe.isJust . DeckList.sectionNamed . Text.strip

countsOf :: Text.Text -> Map.Map Written Counts
countsOf text =
  let add (MkCounts a b c) (MkCounts x y z) = MkCounts (a + x) (b + y) (c + z)
      held section n
        | section == DeckList.Main = none {main = n}
        | section == DeckList.Side = none {side = n}
        | otherwise = none {companion = n}
   in Map.filter (/= none) (Map.fromListWith add (Maybe.mapMaybe (\(section, _, entry) -> fmap (fmap (held section)) entry) (linesOf text)))

-- | The deck list as it stands: its basis with the lines of the cards moved
-- rewritten, and every other line as it was.
listText :: Sideboarding -> Text.Text
listText state =
  let before = countsOf (basis state)
      after = counts state
      rows = zip [0 :: Int ..] (linesOf (basis state))
      amount pick written = pick . Map.findWithDefault none written
      -- The card's first line in the section takes all its copies.
      kept (i, (section, raw, entry)) = Maybe.fromMaybe [raw] $ do
        (written, _) <- entry
        pick <- lookup section parts
        let now = amount pick written after
            earlier = Foldable.any (\(j, (section', _, entry')) -> j < i && section' == section && fmap fst entry' == Just written) rows
        Monad.guard (now /= amount pick written before)
        pure (if earlier || now == 0 then [] else [line written now])
      line written n = Text.pack (show n) <> Text.singleton ' ' <> written
      -- Those with no line in the section yet.
      added section pick = do
        (written, n) <- Map.toList after
        Monad.guard (pick n > 0)
        Monad.guard (Foldable.notElem (section, written) (Maybe.mapMaybe (\(_, (section', _, entry)) -> fmap ((,) section' . fst) entry) rows))
        pure (line written (pick n))
      -- The last line they may follow: the section's last card, else its
      -- header.
      anchor section = Maybe.listToMaybe (List.reverse (Maybe.mapMaybe (\(i, (section', raw, entry)) -> if section' == section && (Maybe.isJust entry || headed raw) then Just i else Nothing) rows))
      following i = foldMap (\(section, pick) -> if anchor section == Just i then added section pick else []) parts
      unplaced = do
        (section, pick) <- parts
        Monad.guard (Maybe.isNothing (anchor section))
        Monad.guard (not (Foldable.null (added section pick)))
        Text.empty : DeckList.heading section : added section pick
   in if after == before then basis state else Text.unlines (foldMap (\row -> kept row <> following (fst row)) rows <> unplaced)

-- | The deck as a list from another browser says its player left it, or why
-- it holds other cards than the match started with (CR 100.4): only how many
-- of each card it has in each part a swap touches is read.
proposed :: Sideboarding -> Text.Text -> Either [Text.Text] Sideboarding
proposed state sent =
  let first = countsOf (started state)
      now = countsOf sent
      total (MkCounts a b c) = a + b + c
      wrong written =
        let had = Map.findWithDefault none written first
            has = Map.findWithDefault none written now
            said n = Text.pack (show n) <> Text.singleton ' ' <> written
         in if free state written
              then []
              else
                (Monad.guard (total has /= total had) *> [said (total has) <> Text.pack (", and the match started with " <> show (total had))])
                  <> (Monad.guard (companion has > companion had) *> [written <> Text.pack " did not start the match as your companion"])
   in case foldMap wrong (Set.toList (Map.keysSet first <> Map.keysSet now)) of
        [] -> Right state {counts = now}
        problems -> Left problems

-- | The list a player goes on with, or why they may not: the cards it holds
-- ('proposed'), then what `check` finds wrong with it that it did not with
-- the list the match started with, `already` that ('broken').
judged :: (Monad m) => (Text.Text -> m ([Text.Text], [Violation.Violation])) -> ([Text.Text], [Violation.Violation]) -> Sideboarding -> Text.Text -> m (Either [Text.Text] Text.Text)
judged check (lines', first) state sent = case proposed state sent of
  Left problems -> pure (Left problems)
  Right now -> do
    let text = listText now
    (found, violations) <- check text
    let problems = filter (\line -> Foldable.notElem line lines') found <> fmap Legality.explain (broken first violations)
    pure (if Foldable.null problems then Right text else Left problems)

-- | Of the ways a list breaks its format, those its match's starting list
-- did not already, a size no further outside its limit than it was then
-- being no new one.
broken :: [Violation.Violation] -> [Violation.Violation] -> [Violation.Violation]
broken first =
  let already now was = case (now, was) of
        (Violation.TooFewCards pile n _, Violation.TooFewCards pile' m _) -> pile == pile' && n >= m
        (Violation.TooManyCards n _, Violation.TooManyCards m _) -> n <= m
        (Violation.SideboardTooLarge n _, Violation.SideboardTooLarge m _) -> n <= m
        _ -> now == was
   in filter (\now -> not (Foldable.any (already now) first))
