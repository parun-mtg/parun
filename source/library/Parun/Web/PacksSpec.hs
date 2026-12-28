{-# LANGUAGE Safe #-}

module Parun.Web.PacksSpec where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Spec as Spec
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Packs as Packs

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Packs" $ do
  let first = Packs.MkPacks (Text.pack "Foundations sealed") [[], [], []] 0
      tapping shown label = let drawn = Packs.view shown in Html.labelled (Text.pack "button") (Text.pack label) drawn >>= \path -> Html.handler (Text.pack "click") path drawn
      tap label shown = maybe shown (\event -> Packs.update event shown) (tapping shown label)
      shows' shown t = Text.isInfixOf (Text.pack t) (Html.toText (Packs.view shown))

  Spec.it s "shows a pack at a time, going no further than the last" $ do
    let second = tap "Next pack" first
        far = Packs.update Packs.MkNext (Packs.update Packs.MkNext (Packs.update Packs.MkNext first))
    Spec.assertBool s (shows' first "Pack 1 of 3") "the first"
    Spec.assertBool s (shows' second "Pack 2 of 3") "the next"
    Spec.assertEqWith s "the last" (Packs.showing far) 2
    Spec.assertEqWith s "any" (Packs.showing (tap "1" far)) 0

  Spec.it s "goes on to building from any pack, and back" $ do
    Spec.assertEqWith s "builds" (tapping first "Build your deck") (Just Packs.MkBuild)
    Spec.assertEqWith s "back" (Maybe.isJust (tapping first "Back")) True
