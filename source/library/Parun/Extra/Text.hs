{-# LANGUAGE Safe #-}

-- | Total versions of the needle functions in "Data.Text", which call 'error'
-- on an empty needle and so carry 'Stack.HasCallStack' in newer @text@.
module Parun.Extra.Text where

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
