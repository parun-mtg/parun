{-# LANGUAGE Safe #-}

module Parun.Web.ArtSpec where

import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Spec as Spec
import qualified Parun.Web.Art as Art
import qualified Parun.Web.Html as Html

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Art" $ do
  let named = Art.picture . Text.pack
      alike = ["Llanowar Elves", "Elvish Mystic", "Fyndhorn Elves", "Grizzly Bears", "Runeclaw Bear", "Forest", "Mountain", "Island", "Plains", "Swamp"]

  Spec.it s "draws one name the same picture every time" $
    Spec.assertEq s (named "Llanowar Elves") (named "Llanowar Elves")

  Spec.it s "draws alike names apart" $
    Spec.assertEq s (Foldable.length (ListUtils.nubOrd (fmap named alike))) (Foldable.length alike)

  Spec.it s "never changes a name's picture" $ do
    let drawn name = Html.toText (Art.art (Text.pack name) :: Html.Html ())
    Spec.assertEqWith s "Llanowar Elves" (drawn "Llanowar Elves") (Text.pack "<svg class=\"art\" viewBox=\"0 0 92 64\" preserveAspectRatio=\"xMidYMid slice\" aria-hidden=\"true\"><g class=\"field\"><circle cx=\"5\" cy=\"64\" r=\"37\"></circle></g><g class=\"form\"><circle cx=\"62\" cy=\"40\" r=\"27\"></circle></g><g class=\"scatter\"><polygon points=\"18,59 22.8,59 22.8,61 18,61\"></polygon><polygon points=\"26,49 30.8,49 30.8,51 26,51\"></polygon><polygon points=\"64,19 70.4,19 70.4,21 64,21\"></polygon><polygon points=\"45,46 56.2,46 56.2,48 45,48\"></polygon></g></svg>")
    Spec.assertEqWith s "Counterspell" (drawn "Counterspell") (Text.pack "<svg class=\"art\" viewBox=\"0 0 92 64\" preserveAspectRatio=\"xMidYMid slice\" aria-hidden=\"true\"><g class=\"field\"><polygon points=\"0,28 92,30 92,64 0,64\"></polygon></g><g class=\"form\"><polygon points=\"64.59,42.41 31.59,76.59 -2.59,43.59 30.41,9.41\"></polygon></g><g class=\"scatter\"><polygon points=\"88,10 93,15 88,20 83,15\"></polygon><polygon points=\"74,5 79,10 74,15 69,10\"></polygon><polygon points=\"8,46 11,49 8,52 5,49\"></polygon><polygon points=\"2,19 5,22 2,25 -1,22\"></polygon><polygon points=\"61,23 65,27 61,31 57,27\"></polygon></g></svg>")
