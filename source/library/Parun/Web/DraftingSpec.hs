{-# LANGUAGE Safe #-}

module Parun.Web.DraftingSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.DraftSpec as DraftSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Web.Drafting as Drafting
import qualified Parun.Web.Html as Html

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Drafting" $ do
  let start = Drafting.new (Text.pack "Test draft") [] Map.empty DraftSpec.small
      tapping shown label = let drawn = Drafting.view shown in Html.labelled (Text.pack "button") (Text.pack label) drawn >>= \path -> Html.handler (Text.pack "click") path drawn
      shows' shown t = Text.isInfixOf (Text.pack t) (Html.toText (Drafting.view shown))
      tap i = Drafting.update (Drafting.MkTap i)
      taken shown n = Foldable.foldl' (\now _ -> tap 0 (tap 0 now)) shown [1 .. n :: Int]
      picks = fmap (Text.unpack . PrintingIdentity.number) . snd . Drafting.yours . Drafting.draft
      told shown = (Drafting.place (Drafting.draft shown), shows' shown "Passing left", shows' shown "Passing right")

  Spec.it s "says which pick this is and which way the packs go" $ do
    Spec.assertEqWith s "the first" (told start) (Text.pack "Pack 1, pick 1", True, False)
    Spec.assertEqWith s "mid-round" (told (taken start 2)) (Text.pack "Pack 1, pick 3", True, False)
    Spec.assertEqWith s "round 2" (told (taken start 5)) (Text.pack "Pack 2, pick 2", False, True)
    Spec.assertEqWith s "the last" (told (taken start 11)) (Text.pack "Pack 3, pick 4", True, False)
    let over = taken start 12
    Spec.assertBool s (Draft.over (Drafting.draft over) && shows' over "Every card is picked") "then none"

  Spec.it s "selects a card at a tap, and takes it at a second" $ do
    let once = tap 1 start
    Spec.assertEqWith s "selected" (Drafting.selected once, picks once) (Just 1, [])
    Spec.assertBool s (shows' once "pack-card c-none on") "shown so"
    Spec.assertEqWith s "another instead" (Drafting.selected (tap 2 once), picks (tap 2 once)) (Just 2, [])
    Spec.assertEqWith s "taken" (Drafting.selected (tap 1 once), picks (tap 1 once)) (Nothing, ["1-0-1"])
    Spec.assertEqWith s "past the pack" (tap 4 start) start

  Spec.it s "takes the card selected by Pick, and nothing with none" $ do
    Spec.assertEqWith s "none" (Drafting.update Drafting.MkPick start) start
    Spec.assertBool s (shows' start "disabled") "said so"
    Spec.assertEqWith s "one" (picks (Drafting.update Drafting.MkPick (tap 3 start))) ["1-0-3"]
    Spec.assertEqWith s "the button" (tapping (tap 3 start) "Pick") (Just Drafting.MkPick)

  Spec.it s "the arrow keys select, and never take" $ do
    let to i = Drafting.update (Drafting.MkSelect i)
    Spec.assertEqWith s "moved to, and again" (fmap (\shown -> (Drafting.selected shown, picks shown)) [to 1 start, to 1 (to 1 start)]) [(Just 1, []), (Just 1, [])]

  Spec.it s "folds a narrow screen's picks behind their count" $ do
    let one = taken start 1
    Spec.assertEqWith s "the count" (tapping one "1 pick") (Just Drafting.MkToggle)
    Spec.assertEqWith s "shows and hides" (fmap (\shown -> shows' shown "unfolded") (take 3 (iterate (Drafting.update Drafting.MkToggle) one))) [False, True, False]
