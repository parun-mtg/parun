{-# LANGUAGE Safe #-}

module Parun.Web.NameSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.Name as Name

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Name" $ do
  Spec.describe s "roster" $ do
    Spec.it s "holds one name per letter, in order" $ do
      Spec.assertEq s (fmap (Name.initial . Name.MkListed) Name.roster) (fmap Text.singleton ['A' .. 'Z'])
  Spec.describe s "chosen" $ do
    Spec.it s "keeps a name on the list as listed and any other as typed" $ do
      Spec.assertEqWith s "listed" (Name.chosen (Text.pack "Maya")) (Just (Name.MkListed (Text.pack "Maya")))
      Spec.assertEqWith s "another case is typed" (Name.chosen (Text.pack "maya")) (Just (Name.MkTyped (Text.pack "maya")))
      Spec.assertEqWith s "typed" (Name.chosen (Text.pack "  Jo   Ann ")) (Just (Name.MkTyped (Text.pack "Jo Ann")))
      Spec.assertEqWith s "nothing" (Name.chosen (Text.pack "   ")) Nothing
    Spec.it s "refuses You and Player N in any case, once cleaned" $ do
      Spec.assertEq s (fmap (Name.chosen . Text.pack) ["You", "yOU", "Player 2", "PLAYER 12", "player3", "Y\x200Bou", "\x202EYou", "Player\t1"]) (replicate 8 Nothing)
      Spec.assertEqWith s "a player named otherwise" (Name.chosen (Text.pack "Player One")) (Just (Name.MkTyped (Text.pack "Player One")))
    Spec.it s "drops control, zero-width and bidi characters and caps the length" $ do
      Spec.assertEqWith s "cleaned" (Name.cleaned (Text.pack "A\x0000l\x200Di\x2067\&c\x202E\&e\n")) (Text.pack "Alice")
      Spec.assertEqWith s "capped" (Text.length (Name.cleaned (Text.replicate 50 (Text.pack "x")))) Name.longest
  Spec.describe s "onWire" $ do
    Spec.it s "sends a listed name only, and only one on the list" $ do
      Spec.assertEq s (fmap Name.onWire [Name.MkListed (Text.pack "Maya"), Name.MkTyped (Text.pack "Maya"), Name.MkListed (Text.pack "Mallory")]) [Just (Text.pack "Maya"), Nothing, Nothing]
  Spec.describe s "labels" $ do
    Spec.it s "names each seat, telling two of one name apart by their seats" $ do
      let named = Just . Name.MkListed . Text.pack
      Spec.assertEq s (Name.labels [(Text.pack "You", Nothing), (Text.pack "Player 2", named "Maya"), (Text.pack "Player 3", Just (Name.MkTyped (Text.pack "maya"))), (Text.pack "Player 4", named "Zoe")]) (fmap Text.pack ["You", "Maya (seat 2)", "maya (seat 3)", "Zoe"])
  Spec.describe s "naming" $ do
    Spec.it s "calls each named seat by its label, leaving the rest to their numbers" $ do
      let seats = [Just (Name.MkTyped (Text.pack "Jo")), Nothing, Just (Name.MkListed (Text.pack "Maya")), Just (Name.MkListed (Text.pack "Maya"))]
          players = fmap PlayerId.MkPlayerId [0 .. 3]
      Spec.assertEqWith s "named" (fmap (Wording.player (Name.naming seats)) players) (fmap Text.pack ["Jo", "Player 2", "Maya (seat 3)", "Maya (seat 4)"])
      Spec.assertEqWith s "as another browser is told" (fmap (Wording.player (Name.naming (fmap (>>= Name.wired) seats))) players) (fmap Text.pack ["Player 1", "Player 2", "Maya (seat 3)", "Maya (seat 4)"])
  Spec.describe s "drawn" $ do
    Spec.it s "draws a listed name no seat holds" $ do
      let held = [Just (Name.MkListed (Text.pack "Aaron")), Nothing, Just (Name.MkTyped (Text.pack "ben"))]
      Spec.assertEqWith s "the first free" (Name.drawn 0 held) (Just (Name.MkListed (Text.pack "Chloe")))
      Spec.assertEqWith s "wrapping" (Name.drawn 24 held) (Just (Name.MkListed (Text.pack "Chloe")))
      Spec.assertEqWith s "none free" (Name.drawn 0 (fmap (Just . Name.MkListed) Name.roster)) Nothing
