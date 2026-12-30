{-# LANGUAGE Safe #-}

-- English the rest of Parun.Oracle builds sentences from. Every renderer there
-- answers a list: empty when it cannot render its value, and otherwise the
-- wordings Oracle text uses for it, the current one first. More than one
-- arises only where Oracle text words the same value two ways and nothing the
-- DSL records picks between them; where the card or the value decides, the
-- renderer decides with it.
module Parun.Oracle.Prose where

import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Text as Text

-- | A number spelled out, as Oracle text spells a count of cards or objects:
-- "two cards", "three target creatures". Past twenty Oracle text writes
-- digits, but for Fire Nation Turret's "fifty charge counters".
cardinal :: Integer -> Text.Text
cardinal n = case n of
  0 -> Text.pack "zero"
  1 -> Text.pack "one"
  2 -> Text.pack "two"
  3 -> Text.pack "three"
  4 -> Text.pack "four"
  5 -> Text.pack "five"
  6 -> Text.pack "six"
  7 -> Text.pack "seven"
  8 -> Text.pack "eight"
  9 -> Text.pack "nine"
  10 -> Text.pack "ten"
  11 -> Text.pack "eleven"
  12 -> Text.pack "twelve"
  13 -> Text.pack "thirteen"
  14 -> Text.pack "fourteen"
  15 -> Text.pack "fifteen"
  16 -> Text.pack "sixteen"
  17 -> Text.pack "seventeen"
  18 -> Text.pack "eighteen"
  19 -> Text.pack "nineteen"
  20 -> Text.pack "twenty"
  50 -> Text.pack "fifty"
  100 -> Text.pack "one hundred"
  _ -> Text.pack (show n)

-- | So many of a symbol, as Oracle text writes them: "{E}{E}", "eight {E}".
symbols :: Text.Text -> Integer -> Text.Text
symbols one n = if n <= 5 then Foldable.foldMap (const one) [1 .. n] else cardinal n <> Text.pack " " <> one

-- | A position spelled out, as Oracle text counts places in a library:
-- "second from the top". Past twelfth it is not spelled out here.
ordinal :: Integer -> [Text.Text]
ordinal n = fmap (\(_, word) -> Text.pack word) (filter (\(i, _) -> i == n) (zip [1 ..] ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh", "twelfth"]))

-- | The indefinite article before a word, as it is said: "a +1/+1 counter",
-- "an indestructible counter", "an 8/8 token", "an X/X creature".
article :: Text.Text -> Text.Text
article word =
  let spoken = ["a", "e", "i", "o", "u", "8", "11", "18", "x/"]
   in Text.pack (if Foldable.any (\v -> Text.isPrefixOf (Text.pack v) (Text.toLower word)) spoken then "an" else "a")

-- | The text with its first letter in upper case.
capitalise :: Text.Text -> Text.Text
capitalise text = case Text.uncons text of
  Just (c, rest) -> Text.cons (Char.toUpper c) rest
  Nothing -> text

-- | The text with its first letter in lower case, as a sentence reads after
-- a trigger's comma.
decapitalise :: Text.Text -> Text.Text
decapitalise text = case Text.uncons text of
  Just (c, rest) -> Text.cons (Char.toLower c) rest
  Nothing -> text

-- | A sentence: capitalised, with a full stop, inside a closing quotation mark.
sentence :: Text.Text -> Text.Text
sentence text = case Text.unsnoc text of
  -- A quotation that ends its own sentence (Surestrike Trident) takes no more.
  Just (body, '"') | Text.isSuffixOf (Text.pack ".") body -> capitalise text
  Just (body, '"') -> capitalise body <> Text.pack ".\""
  _ -> capitalise text <> Text.pack "."

-- | Items joined as English joins a list with the given conjunction: "a",
-- "a or b", "a, b, or c".
listing :: String -> [Text.Text] -> Text.Text
listing conjunction items = case List.unsnoc items of
  Nothing -> Text.empty
  Just ([], one) -> one
  Just ([one], two) -> one <> Text.pack (" " <> conjunction <> " ") <> two
  Just (rest, final) -> Text.intercalate (Text.pack ", ") rest <> Text.pack (", " <> conjunction <> " ") <> final
