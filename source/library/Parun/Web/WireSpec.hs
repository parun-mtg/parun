{-# LANGUAGE Safe #-}

module Parun.Web.WireSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Spec as Spec
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Diff as Diff
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Patch as Patch
import qualified Parun.Web.Wire as Wire

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Wire" $ do
  Spec.describe s "patches" $ do
    Spec.it s "encodes a replaced element without its handlers" $ do
      Spec.assertEq
        s
        (Wire.patches 0 . Seq.singleton . Patch.MkReplace (Seq.fromList [1, 0]) $ Html.element (Text.pack "button") [Attribute.MkProperty (Text.pack "class") (Text.pack "go"), Attribute.MkOn (Text.pack "click") ()] [Html.text $ Text.pack "<1>"])
        "{\"version\":0,\"patches\":[{\"op\":\"replace\",\"path\":[1,0],\"node\":{\"tag\":\"button\",\"props\":[[\"class\",\"go\"]],\"children\":[{\"text\":\"<1>\"}]}}]}"

    Spec.it s "encodes the children of a keyed element in order" $ do
      Spec.assertEq
        s
        (Wire.patches 0 . Seq.singleton . Patch.MkReplace Seq.empty $ (Html.keyed (Text.pack "ul") [] [(Text.pack "b", Html.text $ Text.pack "x"), (Text.pack "a", Html.text $ Text.pack "y")] :: Html.Html ()))
        "{\"version\":0,\"patches\":[{\"op\":\"replace\",\"path\":[],\"node\":{\"tag\":\"ul\",\"props\":[],\"children\":[{\"text\":\"x\"},{\"text\":\"y\"}]}}]}"

    Spec.it s "encodes every other patch" $ do
      Spec.assertEq
        s
        ( Wire.patches 0 $
            Seq.fromList
              [ Patch.MkSetProperty (Seq.fromList [0]) (Text.pack "value") (Text.pack "\"q\""),
                Patch.MkRemoveProperty Seq.empty (Text.pack "hidden"),
                Patch.MkAppend (Seq.fromList [2]) . Seq.singleton . Html.text $ Text.pack "z",
                Patch.MkTruncate (Seq.fromList [2]) 1,
                Patch.MkArrange (Seq.fromList [3]) $ Seq.fromList [Patch.MkKept 1, Patch.MkCreated . Html.text $ Text.pack "n"] :: Patch.Patch ()
              ]
        )
        "{\"version\":0,\"patches\":[{\"op\":\"set\",\"path\":[0],\"name\":\"value\",\"value\":\"\\\"q\\\"\"},{\"op\":\"remove\",\"path\":[],\"name\":\"hidden\"},{\"op\":\"append\",\"path\":[2],\"nodes\":[{\"text\":\"z\"}]},{\"op\":\"truncate\",\"path\":[2],\"count\":1},{\"op\":\"arrange\",\"path\":[3],\"sources\":[{\"kept\":1},{\"node\":{\"text\":\"n\"}}]}]}"

    Spec.it s "stamps the view's version" $ do
      Spec.assertEq s (Wire.patches 7 (Seq.empty :: Seq.Seq (Patch.Patch ()))) "{\"version\":7,\"patches\":[]}"

  Spec.describe s "nextVersion" $ do
    Spec.it s "numbers the first view 1" $ do
      Spec.assertEq s (Wire.nextVersion Nothing (Seq.singleton (Patch.MkReplace Seq.empty (Html.MkText (Text.pack "a") :: Html.Html ())))) 1

    Spec.it s "numbers a changed view the next" $ do
      Spec.assertEq s (Wire.nextVersion (Just 4) (Seq.singleton (Patch.MkTruncate Seq.empty 1 :: Patch.Patch ()))) 5

    -- A redraw that changes nothing, as the loading work's are, keeps an
    -- event made on the view meanwhile (#12373).
    Spec.it s "keeps an unchanged view's" $ do
      Spec.assertEq s (Wire.nextVersion (Just 4) (Seq.empty :: Seq.Seq (Patch.Patch ()))) 4

  Spec.describe s "remember" $ do
    Spec.it s "puts a changed view's after the others" $ do
      Spec.assertEq s (fmap Wire.version . Wire.remember (shownAt 2 []) $ Seq.fromList [shownAt 1 []]) $ Seq.fromList [1, 2]

    Spec.it s "puts an unchanged view's in place of its version's" $ do
      Spec.assertEq s (fmap (\x -> (Wire.version x, Wire.view x)) . Wire.remember (shown 1 [button 'c'] Seq.empty) $ Seq.fromList [shownAt 1 []]) $ Seq.fromList [(1, page [button 'c'])]

    Spec.it s "keeps only the last ones" $ do
      Spec.assertEq s (fmap Wire.version . Wire.remember (shownAt 99 []) . Seq.fromList . fmap (\v -> shownAt v []) $ [1 .. 98]) . Seq.drop (99 - Wire.kept) $ Seq.fromList [1 .. 99]

  Spec.describe s "eventAt" $ do
    Spec.it s "resolves an event made on the current view" $ do
      Spec.assertEq s (Wire.eventAt click (Text.pack "7") (Text.pack "1") $ Seq.fromList [shown 7 [button 'a', button 'b'] Seq.empty]) $ Just 'b'

    Spec.it s "resolves an event from outside the view against the current one" $ do
      Spec.assertEq s (Wire.eventAt click Text.empty (Text.pack "1") $ Seq.fromList [shown 7 [button 'a', button 'b'] Seq.empty]) $ Just 'b'

    Spec.it s "drops an event with a malformed version" $ do
      Spec.assertEq s (Wire.eventAt click (Text.pack "-7") (Text.pack "1") $ Seq.fromList [shown 7 [button 'a', button 'b'] Seq.empty]) Nothing

    -- A redraw while a tap is in flight, as the loading work's are (#12560).
    Spec.it s "resolves an event made on an older view its element outlived" $ do
      Spec.assertEq s (Wire.eventAt click (Text.pack "6") (Text.pack "0") $ redrawn [button 'a', button 'b'] [button 'a', button 'c']) $ Just 'a'

    Spec.it s "drops an event made on an older view whose element is gone" $ do
      Spec.assertEq s (Wire.eventAt click (Text.pack "6") (Text.pack "1") $ redrawn [button 'a', button 'b'] [button 'a']) Nothing

    Spec.it s "drops an event made on an older view whose element takes something else" $ do
      Spec.assertEq s (Wire.eventAt click (Text.pack "6") (Text.pack "1") $ redrawn [button 'a', button 'b'] [button 'a', button 'c']) Nothing

    Spec.it s "follows an event's element where it moved" $ do
      let before = Html.keyed (Text.pack "div") [] [(Text.pack "a", button 'a'), (Text.pack "b", button 'b')]
          after = Html.keyed (Text.pack "div") [] [(Text.pack "n", button 'n'), (Text.pack "a", button 'a'), (Text.pack "b", button 'b')]
      Spec.assertEq s (Wire.eventAt click (Text.pack "6") (Text.pack "1") $ Seq.fromList [shownOf 6 before Seq.empty, shownOf 7 after (Diff.diff before after)]) $ Just 'b'

    Spec.it s "drops an event made on a view no longer kept" $ do
      Spec.assertEq s (Wire.eventAt click (Text.pack "5") (Text.pack "0") $ redrawn [button 'a'] [button 'a']) Nothing

  Spec.describe s "follow" $ do
    Spec.it s "keeps a path no patch reaches" $ do
      Spec.assertEq s (Wire.follow (Seq.fromList [Patch.MkReplace (Seq.fromList [0]) (Html.text Text.empty), Patch.MkReplace (Seq.fromList [1, 0]) (Html.text Text.empty), Patch.MkSetProperty (Seq.fromList [1]) (Text.pack "class") Text.empty, Patch.MkAppend (Seq.fromList [1]) Seq.empty :: Patch.Patch ()]) (Seq.fromList [1])) . Just $ Seq.fromList [1]

    Spec.it s "loses a node replaced, or in an element replaced" $ do
      Spec.assertEq s (fmap (Wire.follow (Seq.singleton (Patch.MkReplace (Seq.fromList [1]) (Html.text Text.empty) :: Patch.Patch ())) . Seq.fromList) [[1], [1, 0]]) [Nothing, Nothing]

    Spec.it s "loses a child truncated, keeping one before it" $ do
      Spec.assertEq s (fmap (Wire.follow (Seq.singleton (Patch.MkTruncate (Seq.fromList [0]) 2 :: Patch.Patch ())) . Seq.fromList) [[0, 2, 0], [0, 1, 0]]) [Nothing, Just (Seq.fromList [0, 1, 0])]

    Spec.it s "moves a child arranged, losing one left out" $ do
      Spec.assertEq s (fmap (Wire.follow (Seq.singleton (Patch.MkArrange Seq.empty (Seq.fromList [Patch.MkCreated (Html.text Text.empty), Patch.MkKept 0]) :: Patch.Patch ())) . Seq.fromList) [[0, 3], [1]]) [Just (Seq.fromList [1, 3]), Nothing]

  Spec.describe s "eventPath" $ do
    Spec.it s "reads the root" $ do
      Spec.assertEq s (Wire.eventPath Text.empty) $ Just Seq.empty

    Spec.it s "reads dotted indices" $ do
      Spec.assertEq s (Wire.eventPath $ Text.pack "1.0.12") . Just $ Seq.fromList [1, 0, 12]

    Spec.it s "rejects a negative index" $ do
      Spec.assertEq s (Wire.eventPath $ Text.pack "1.-1") Nothing

    Spec.it s "rejects an empty index" $ do
      Spec.assertEq s (Wire.eventPath $ Text.pack "1..2") Nothing

click :: Text.Text
click = Text.pack "click"

-- | A button taking this on a click.
button :: Char -> Html.Html Char
button c = Html.element (Text.pack "button") [Attribute.MkOn click c] [Html.text (Text.singleton c)]

page :: [Html.Html Char] -> Html.Html Char
page = Html.element (Text.pack "div") []

shownOf :: Natural.Natural -> Html.Html Char -> Seq.Seq (Patch.Patch Char) -> Wire.Shown Char
shownOf = Wire.MkShown

shown :: Natural.Natural -> [Html.Html Char] -> Seq.Seq (Patch.Patch Char) -> Wire.Shown Char
shown v = shownOf v . page

shownAt :: Natural.Natural -> [Html.Html Char] -> Wire.Shown Char
shownAt v buttons = shown v buttons Seq.empty

-- | Version 6 of a page, then version 7 its redraw.
redrawn :: [Html.Html Char] -> [Html.Html Char] -> Seq.Seq (Wire.Shown Char)
redrawn before after = Seq.fromList [shown 6 before Seq.empty, shown 7 after . Diff.diff (page before) $ page after]
