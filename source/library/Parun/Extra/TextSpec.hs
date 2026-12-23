{-# LANGUAGE Safe #-}

module Parun.Extra.TextSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Extra.Text" $ do
  Spec.describe s "breakOn" $ do
    Spec.it s "matches the empty needle at the start" $ do
      Spec.assertEq s (breakOn "" "abc") ("", "abc")

    Spec.it s "puts the whole text first without a match" $ do
      Spec.assertEq s (breakOn "/" "abc") ("abc", "")

    Spec.it s "splits at the first match" $ do
      Spec.assertEq s (breakOn "ab" "aaabaab") ("aa", "abaab")

    Spec.it s "counts characters outside the BMP as one" $ do
      Spec.assertEq s (breakOn "\x1F600x" "\x1F600y\x1F600x") ("\x1F600y", "\x1F600x")

  Spec.describe s "breakOnEnd" $ do
    Spec.it s "matches the empty needle at the end" $ do
      Spec.assertEq s (breakOnEnd "" "abc") ("abc", "")

    Spec.it s "puts the whole text second without a match" $ do
      Spec.assertEq s (breakOnEnd "/" "abc") ("", "abc")

    Spec.it s "splits after the last match" $ do
      Spec.assertEq s (breakOnEnd "ab" "aaabaab") ("aaabaab", "")

    Spec.it s "keeps the text after the last match" $ do
      Spec.assertEq s (breakOnEnd "/" "a/b/c") ("a/b/", "c")

  Spec.describe s "breakOnAll" $ do
    Spec.it s "answers nothing without a match" $ do
      Spec.assertEq s (breakOnAll (pure '/') "abc") []

    Spec.it s "splits the whole text at every match" $ do
      Spec.assertEq s (breakOnAll (pure '/') "/a/b") [("", "/a/b"), ("/a", "/b")]

    Spec.it s "does not overlap matches" $ do
      Spec.assertEq s (breakOnAll ('a' :| "a") "aaaaa") [("", "aaaaa"), ("aa", "aaa")]

  Spec.describe s "splitOn" $ do
    Spec.it s "answers one empty piece for the empty text" $ do
      Spec.assertEq s (splitOn (pure '/') "") [""]

    Spec.it s "keeps empty pieces at the ends and between adjacent matches" $ do
      Spec.assertEq s (splitOn (pure '/') "/a//b/") ["", "a", "", "b", ""]

    Spec.it s "does not overlap matches" $ do
      Spec.assertEq s (splitOn ('a' :| "a") "aaaaa") ["", "", "a"]

    Spec.it s "splits on a longer needle" $ do
      Spec.assertEq s (splitOn (' ' :| "or ") "red or green or blue") ["red", "green", "blue"]

  Spec.describe s "replace" $ do
    Spec.it s "replaces every match" $ do
      Spec.assertEq s (Text.unpack (Text.Extra.replace ('a' :| "a") (Text.pack "b") (Text.pack "aaaaa"))) "bba"

    Spec.it s "leaves a text without a match" $ do
      Spec.assertEq s (Text.unpack (Text.Extra.replace (pure '/') (Text.pack "b") (Text.pack "aaa"))) "aaa"

breakOn :: String -> String -> (String, String)
breakOn needle = both . Text.Extra.breakOn (Text.pack needle) . Text.pack

breakOnEnd :: String -> String -> (String, String)
breakOnEnd needle = both . Text.Extra.breakOnEnd (Text.pack needle) . Text.pack

breakOnAll :: NonEmpty.NonEmpty Char -> String -> [(String, String)]
breakOnAll needle = fmap both . Text.Extra.breakOnAll needle . Text.pack

splitOn :: NonEmpty.NonEmpty Char -> String -> [String]
splitOn needle = fmap Text.unpack . Text.Extra.splitOn needle . Text.pack

both :: (Text.Text, Text.Text) -> (String, String)
both (a, b) = (Text.unpack a, Text.unpack b)
