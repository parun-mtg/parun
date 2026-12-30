{-# LANGUAGE Safe #-}

-- | Changes to the words of a spell or permanent (CR 612.1).
module Parun.Oracle.Syntax.Rewording where

import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.WordFamily as WordFamily

type Grammar = Reference.Grammar

-- | "Change the text of target spell or permanent by replacing all instances of
-- one color word with another or one basic land type with another until end of
-- turn" (CR 612.2).
rewording :: (Eq card, Eq ability) => Grammar (Effect.Effect card ability)
rewording =
  let make (slot, ((families, new), duration)) = Effect.ChangeText ChangeText.MkChangeText {ChangeText.families = families, ChangeText.newWord = new, ChangeText.slot = slot, ChangeText.duration = duration}
      match e = case e of
        Effect.ChangeText c -> Just (ChangeText.slot c, ((ChangeText.families c, ChangeText.newWord c), ChangeText.duration c))
        _ -> Nothing
      reworded = Grammar.choice [Reference.targetSpellOrPermanent, Reference.targetPermanent Oracle.Filter.Singular, Reference.that]
      lasting = Grammar.choice [Time.trailing, Grammar.exactly "" Duration.Indefinite]
   in Grammar.embed make match (Grammar.before "change the text of " (Grammar.both (Grammar.after reworded " by replacing all instances of ") (Grammar.both replacement lasting)))

-- | Which words are replaced, and by what: "one creature type with another. The
-- new creature type can't be Wall", "one creature type with Vampire".
replacement :: Grammar (Set.Set WordFamily.WordFamily, NewWord.NewWord)
replacement =
  let -- In the order the words name them.
      families = [("color word", WordFamily.Color), ("basic land type", WordFamily.BasicLandType), ("creature type", WordFamily.CreatureType), ("enchantment type", WordFamily.EnchantmentType)]
      one = Grammar.spelled (fmap (\(t, family) -> (Text.pack ("one " <> t <> " with another"), family)) families)
      several = Grammar.partial (Just . Set.fromList) (\fs -> Just (filter (\f -> Set.member f fs) (fmap snd families))) (Grammar.listed "or" one)
      kinds = Grammar.spelled (Maybe.mapMaybe (\t -> fmap (\w -> (w, TextWord.SubtypeWord t)) (Subtype.creatureTypeWord t)) [minBound .. maxBound])
      creatures = Set.singleton WordFamily.CreatureType
   in Grammar.choice
        [ Grammar.embed (\fs -> (fs, NewWord.Another Set.empty)) (Just . fst) several,
          Grammar.embed (\w -> (creatures, NewWord.Another (Set.singleton w))) (\(_, new) -> case new of NewWord.Another ws | [w] <- Set.toList ws -> Just w; _ -> Nothing) (Grammar.before "one creature type with another. the new creature type can't be " kinds),
          Grammar.embed (\w -> (creatures, NewWord.Exactly w)) (\(_, new) -> case new of NewWord.Exactly w -> Just w; NewWord.Another _ -> Nothing) (Grammar.before "one creature type with " kinds)
        ]
