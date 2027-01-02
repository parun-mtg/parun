{-# LANGUAGE Safe #-}

-- | Total versions of the needle functions in "Data.Text", which call 'error'
-- on an empty needle and so carry 'Stack.HasCallStack' in newer @text@; and cuts
-- of a text by its words, parentheses and headings.
module Parun.Extra.Text where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text

-- | Splits at the first occurrence of the needle, which starts the second
-- half; with no occurrence, the second half is empty. The empty needle occurs
-- at the start.
breakOn :: Text.Text -> Text.Text -> (Text.Text, Text.Text)
breakOn needle haystack = case Text.uncons needle of
  Nothing -> (Text.empty, haystack)
  Just (first, _) ->
    let go skipped rest =
          let (before, candidate) = Text.break (== first) rest
              at = skipped + Text.length before
           in if Text.null candidate
                then (haystack, Text.empty)
                else
                  if Text.isPrefixOf needle candidate
                    then Text.splitAt at haystack
                    else go (at + 1) (Text.drop 1 candidate)
     in go 0 haystack

-- | Splits after the last occurrence of the needle, which ends the first half;
-- with no occurrence, the first half is empty. The empty needle occurs at the
-- end.
breakOnEnd :: Text.Text -> Text.Text -> (Text.Text, Text.Text)
breakOnEnd needle haystack =
  let (before, after) = breakOn (Text.reverse needle) (Text.reverse haystack)
   in (Text.reverse after, Text.reverse before)

-- | The haystack split at each occurrence of the needle, left to right without
-- overlap, each second half starting with the needle.
breakOnAll :: NonEmpty.NonEmpty Char -> Text.Text -> [(Text.Text, Text.Text)]
breakOnAll needle haystack =
  let text = Text.pack (NonEmpty.toList needle)
      size = NonEmpty.length needle
      go skipped rest =
        let (before, after) = breakOn text rest
            at = skipped + Text.length before
         in if Text.null after
              then []
              else (Text.take at haystack, after) : go (at + size) (Text.drop size after)
   in go 0 haystack

-- | The pieces between occurrences of the needle, left to right.
splitOn :: NonEmpty.NonEmpty Char -> Text.Text -> [Text.Text]
splitOn needle =
  let text = Text.pack (NonEmpty.toList needle)
      go haystack =
        let (before, after) = breakOn text haystack
         in if Text.null after
              then [before]
              else before : go (Text.drop (NonEmpty.length needle) after)
   in go

-- | Replaces every occurrence of the needle, left to right without overlap.
replace :: NonEmpty.NonEmpty Char -> Text.Text -> Text.Text -> Text.Text
replace needle replacement = Text.intercalate replacement . splitOn needle

-- | Every occurrence of the needle standing as whole words replaced, so a card
-- named Shock leaves "shockwave" alone.
replaceWord :: Text.Text -> Text.Text -> Text.Text -> Text.Text
replaceWord = replaceWordUnless (const False)

-- | 'replaceWord', but where what stands before the needle, back to the one
-- before it, passes the test.
replaceWordUnless :: (Text.Text -> Bool) -> Text.Text -> Text.Text -> Text.Text -> Text.Text
replaceWordUnless spared needle replacement haystack =
  let wordy = maybe False Char.isAlphaNum
      final = fmap snd . Text.unsnoc
      go previous rest = case breakOn needle rest of
        (prefix, match)
          | Text.null match -> prefix
          | otherwise ->
              let after = Text.drop (Text.length needle) match
                  before = Monad.mplus (final prefix) previous
                  bounded = not (wordy before) && not (wordy (fmap fst (Text.uncons after))) && not (spared prefix)
                  kept = if bounded then replacement else needle
               in prefix <> kept <> go (final needle) after
   in if Text.null needle then haystack else go Nothing haystack

-- | The text with every parenthesised span removed, nested ones included, and
-- the spaces before each: "you get {E} (an energy counter)." is "you get {E}.".
withoutReminders :: Text.Text -> Text.Text
withoutReminders t = if Text.isInfixOf (Text.pack "(") t then foldMap snd (filter (not . fst) (reminders t)) else t

-- | The text cut where reminder text (CR 207.2a) starts and stops, each piece
-- with whether it is reminder text: a parenthesised span, nested ones
-- included, and the spaces before it. A line break is never part of one, so a
-- span running over it is a piece on each line (Those Old Scientists), and a
-- run of breaks is a piece of its own.
reminders :: Text.Text -> [(Bool, Text.Text)]
reminders =
  let go depth string = case string of
        [] -> []
        '(' : rest -> (True, '(') : go (depth + 1) rest
        ')' : rest | depth > 0 -> (True, ')') : go (depth - 1) rest
        ' ' : rest | '(' : _ <- dropWhile (== ' ') rest -> (True, ' ') : go depth rest
        c : rest -> (depth > 0 && c /= '\n', c) : go depth rest
      piece xs = (fst (NonEmpty.head xs), Text.pack (Foldable.toList (fmap snd xs)))
   in fmap piece . NonEmpty.groupBy (\(r, c) (q, d) -> r == q && (c == '\n') == (d == '\n')) . go (0 :: Int) . Text.unpack

-- | A heading's letters and digits, in lowercase, to compare it by.
headingKey :: Text.Text -> Text.Text
headingKey = Text.toLower . Text.filter Char.isAlphaNum
