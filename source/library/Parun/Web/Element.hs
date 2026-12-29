{-# LANGUAGE Safe #-}

-- | Shorthand for building views: an element by tag and class names, text,
-- and the attributes the client's pages use. Tags, classes and attribute
-- names are literals of the view's own, so they are given as strings.
module Parun.Web.Element where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Html as Html

-- | An element with these classes (none for the empty list) and attributes.
el :: String -> [String] -> [Attribute.Attribute msg] -> [Html.Html msg] -> Html.Html msg
el tag classes attrs = Html.element (Text.pack tag) (classed classes <> attrs)

-- | An element whose children are matched by key (Html.keyed).
keyed :: String -> [String] -> [Attribute.Attribute msg] -> [(Text.Text, Html.Html msg)] -> Html.Html msg
keyed tag classes attrs = Html.keyed (Text.pack tag) (classed classes <> attrs)

classed :: [String] -> [Attribute.Attribute msg]
classed classes = case filter (not . Foldable.null) classes of
  [] -> []
  names -> [attr "class" . Text.pack $ unwords names]

attr :: String -> Text.Text -> Attribute.Attribute msg
attr name = Attribute.MkProperty (Text.pack name)

on :: String -> msg -> Attribute.Attribute msg
on event = Attribute.MkOn (Text.pack event)

text :: Text.Text -> Html.Html msg
text = Html.text

string :: String -> Html.Html msg
string = Html.text . Text.pack

-- | A button sending the message when tapped, with these classes.
button :: [String] -> msg -> [Html.Html msg] -> Html.Html msg
button classes msg = el "button" classes [attr "type" (Text.pack "button"), on "click" msg]

-- | What a screen's common case needs not show, under a summary the browser
-- opens and closes by itself: closed as it is first drawn.
fold :: [String] -> String -> [Html.Html msg] -> Html.Html msg
fold classes title held = el "details" ("fold" : classes) [] (el "summary" [] [] [string title] : held)

-- | A folded part's title, saying how many of its settings are changed, if
-- any, so none is hidden.
counting :: String -> Int -> String
counting title n = title <> (if n > 0 then " \x00b7 " <> show n else "")

-- | A read-only box holding `value`, wrapped onto as many lines as it
-- needs, with a Copy button beside it: the page selects the whole of it on
-- focus and copies it on the button (page.js's data-copy).
copyable :: String -> Text.Text -> Html.Html msg
copyable name value =
  el
    "div"
    ["copyable"]
    []
    [ el "textarea" ["invite-link"] [attr "id" (Text.pack name), attr "rows" (Text.pack "3"), attr "readonly" Text.empty, attr "autocomplete" (Text.pack "off"), attr "spellcheck" (Text.pack "false")] [text value],
      el "button" ["copy"] [attr "type" (Text.pack "button"), attr "data-copy" (Text.pack name)] [string "Copy"]
    ]
