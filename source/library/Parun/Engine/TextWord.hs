{-# LANGUAGE Safe #-}

-- CR 612.2's word families over Parun.Types.TextWord. A word's family is the
-- rulebook's (CR 105.1, CR 205.2a, CR 205.3), so casing on one is like casing on
-- a Phase.
module Parun.Engine.TextWord where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.WordFamily as WordFamily

-- | CR 612.2's question -- is this word one of the family's? -- where the
-- family is named by a card's text rather than fixed by a constructor.
--
-- BasicLandType answers with the whole of CR 205.3i, not CR 305.6's five: the
-- narrowing to basics is on what a player may CHOOSE (`swappable`), while the
-- family a swap may reach is the land types.
inFamily :: WordFamily.WordFamily -> TextWord.TextWord -> Bool
inFamily family word = case word of
  TextWord.ColorWord _ -> family == WordFamily.Color
  -- No card asks a player for a card type word.
  TextWord.CardTypeWord _ -> False
  TextWord.SubtypeWord s -> case family of
    WordFamily.BasicLandType -> Subtype.isLandType s
    WordFamily.CreatureType -> Subtype.isCreatureType s
    -- CR 205.3h, read off correlatedCardTypes' list rather than restated.
    WordFamily.EnchantmentType -> Set.member CardType.Enchantment (Subtype.correlatedCardTypes s)
    WordFamily.Color -> False

-- | CR 612.2: whether a text change naming these families may replace @from@
-- with @to@ -- both words one family's, BasicLandType narrowed to CR 305.6's
-- five, and @to@ one the card allows. Neither word need appear on the target
-- (Magical Hack's, Artificial Evolution's, Sleight of Mind's and New Blood's
-- rulings).
swappable :: Set.Set WordFamily.WordFamily -> NewWord.NewWord -> (TextWord.TextWord, TextWord.TextWord) -> Bool
swappable families newWord (from, to) =
  Foldable.any (\family -> choosable family from && choosable family to) families
    && case newWord of
      -- "Another" is a different word (Magical Hack's, Artificial Evolution's
      -- and Sleight of Mind's rulings).
      NewWord.Another forbidden -> from /= to && Set.notMember to forbidden
      -- No "another", so the new word itself may be the one replaced: New
      -- Blood's rulings ask only for "an existing creature type, such as Vampire
      -- or Cat".
      NewWord.Exactly word -> to == word

-- `swappable`'s family test, apart from the pair (an unlisted subtype is
-- in no CR 205.3 list).
choosable :: WordFamily.WordFamily -> TextWord.TextWord -> Bool
choosable family word = case (family, word) of
  (WordFamily.BasicLandType, TextWord.SubtypeWord s) -> Subtype.isBasicLandType s
  (_, TextWord.SubtypeWord (Subtype.Type.Unlisted _)) -> False
  _ -> inFamily family word

-- | The first `swappable` pair in TextWord's order: what a swap prompt's
-- answer falls back to when it is not swappable, the filter-not-trust posture
-- of Parun.Engine.Game.chooseAmong. Nothing only when the card forbids all but
-- one word of every family it names.
firstSwap :: Set.Set WordFamily.WordFamily -> NewWord.NewWord -> Maybe (TextWord.TextWord, TextWord.TextWord)
firstSwap families newWord = Maybe.listToMaybe (swaps families newWord)

swaps :: Set.Set WordFamily.WordFamily -> NewWord.NewWord -> [(TextWord.TextWord, TextWord.TextWord)]
swaps families newWord =
  let offered = filter (\word -> Foldable.any (\x -> choosable x word) families) everyWord
   in filter
        (swappable families newWord)
        ( do
            from <- offered
            to <- offered
            pure (from, to)
        )

-- Every word `choosable` can accept.
everyWord :: [TextWord.TextWord]
everyWord = fmap TextWord.ColorWord [minBound ..] <> fmap TextWord.SubtypeWord Subtype.Type.everyListed <> fmap TextWord.CardTypeWord [minBound ..]

-- | The subtype a table of swaps leaves this one as: an exact lookup, so the
-- family a word is used AS is the family it belongs to (CR 612.2).
subtypeAfter :: [(TextWord.TextWord, TextWord.TextWord)] -> Subtype.Type.Subtype -> Subtype.Type.Subtype
subtypeAfter pairs s = case lookup (TextWord.SubtypeWord s) pairs of
  Just (TextWord.SubtypeWord t) -> t
  _ -> s

colorAfter :: [(TextWord.TextWord, TextWord.TextWord)] -> Color.Color -> Color.Color
colorAfter pairs c = case lookup (TextWord.ColorWord c) pairs of
  Just (TextWord.ColorWord d) -> d
  _ -> c

cardTypeAfter :: [(TextWord.TextWord, TextWord.TextWord)] -> CardType.CardType -> CardType.CardType
cardTypeAfter pairs t = case lookup (TextWord.CardTypeWord t) pairs of
  Just (TextWord.CardTypeWord u) -> u
  _ -> t
