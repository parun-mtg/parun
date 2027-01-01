{-# LANGUAGE Safe #-}

module Parun.Types.Subtype where

import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.UnlistedSubtype as UnlistedSubtype

-- | CR 205.3
data Subtype
  = -- | One a CR 205.3 list names.
    Listed ListedSubtype.ListedSubtype
  | -- | One only a card names: no choice offers it, and "every creature type"
    -- leaves it out (CR 702.73a).
    Unlisted UnlistedSubtype.UnlistedSubtype
  deriving (Eq, Ord, Show)

-- | Every subtype a card can print.
every :: [Subtype]
every = everyListed <> fmap Unlisted [minBound ..]

-- | What reading a card's text ranges over: 'every', a word two subtypes share
-- ("Locus") being the one a CR 205.3 list names.
everyWorded :: [Subtype]
everyWorded = ListUtils.nubOrdOn subtypeWord every

-- | CR 205.3: every subtype its lists name, which is what a choice or "every
-- creature type" ranges over.
everyListed :: [Subtype]
everyListed = fmap Listed [minBound ..]

-- | The constructor's name, which is what card JSON writes. No name is in both
-- enums (Parun.Codec.SubtypeSpec).
name :: Subtype -> String
name subtype = case subtype of
  Listed x -> show x
  Unlisted x -> show x

-- | CR 205.3: a subtype's word as a type line prints it ("Urza's", "Time
-- Lord").
subtypeWord :: Subtype -> Text.Text
subtypeWord subtype = case subtype of
  Listed x -> ListedSubtype.word x
  Unlisted x -> UnlistedSubtype.word x

-- | CR 205.3m: each creature type's printed word, which a token's name needs
-- (CR 612.2a), and Nothing for any other subtype.
creatureTypeWord :: Subtype -> Maybe Text.Text
creatureTypeWord subtype = case subtype of
  Listed x -> ListedSubtype.creatureTypeWord x
  Unlisted x
    | Set.member CardType.Creature (UnlistedSubtype.cardTypes x) -> Just (UnlistedSubtype.word x)
    | otherwise -> Nothing
