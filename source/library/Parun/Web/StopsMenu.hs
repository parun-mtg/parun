{-# LANGUAGE Safe #-}

-- | The menu in a question's foot (Parun.Web.Question's table): the other ways
-- to pass, where the seat may pass, and its stops (Parun.Web.Stops): the
-- presets, a switch for holding priority, what it always passes for
-- (Parun.Web.Yields), and the rest under a disclosure.
module Parun.Web.StopsMenu where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Stops as Stops
import qualified Parun.Web.Yields as Yields

-- | The menu, sending by `leave` the settings each button leaves, and by
-- `yielding` what the seat still always passes for: beside a
-- Pass, an arrow over these other ways to pass and then the stops, folded; by
-- itself, the stops, named for their preset. They say Custom, no preset
-- pressed, for settings no preset has.
view :: (Stops.Stops -> msg) -> (Yields.Yields -> msg) -> Maybe [Html.Html msg] -> Yields.Yields -> Stops.Stops -> Html.Html msg
view leave yielding ways yields current =
  let named = maybe (Text.pack "Custom") Stops.label (Stops.presetOf current)
      preset p = pressed (Stops.stops p == current) (Stops.stops p) (Stops.label p)
      settings =
        fmap
          (fmap leave)
          [ -- page.js closes the menu on a tap in here, of the settings alone.
            choosing ["presets"] "Automatic passing" (fmap preset Stops.presets),
            switch (Stops.holds current) current {Stops.holds = not (Stops.holds current)} "Hold priority after I cast"
          ]
          <> fmap (fmap yielding) (yielded yields)
          <> [fmap leave (Element.el "details" ["customize"] [] (Element.el "summary" [] [] [Element.string "Customize"] : custom current))]
      menu classes label = Element.el "details" ("auto-pass" : classes) [] . (label :) . List.singleton . Element.el "div" ["stops"] []
   in case ways of
        Nothing -> menu [] (Element.el "summary" [] [Element.attr "title" (Text.pack "Automatic passing"), Element.attr "aria-label" (Text.pack "Automatic passing: " <> named)] [Element.string "Stops: ", Element.text named]) settings
        Just others ->
          menu ["joined"] (Element.el "summary" [] [Element.attr "title" (Text.pack "More ways to pass"), Element.attr "aria-label" (Text.pack "More ways to pass")] []) $
            others <> [Element.el "details" ["automatic"] [] (Element.el "summary" [] [] [Element.string "Automatic passing: ", Element.text named] : settings)]

-- | What the seat always passes for, each a button leaving the others;
-- nothing where there is none.
yielded :: Yields.Yields -> [Html.Html Yields.Yields]
yielded yields =
  let row (yield, label) =
        Element.button
          []
          (Map.delete yield yields)
          [ Element.el "span" ["sr-only"] [] [Element.string "Stop always passing for "],
            Element.el "span" ["ability"] [] (Mana.rich label),
            Element.el "span" ["clear"] [Element.attr "aria-hidden" (Text.pack "true")] [Element.string "Clear"]
          ]
   in Monad.guard (not (Map.null yields))
        *> [ Element.el
               "div"
               ["yields"]
               [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack alwaysPassing)]
               (Element.el "p" ["label"] [Element.attr "aria-hidden" (Text.pack "true")] [Element.string alwaysPassing] : fmap row (Map.toList yields))
           ]

alwaysPassing :: String
alwaysPassing = "Always passing for"

-- | What the disclosure holds: the grid, the note on what passing tells, and
-- the settings beside it.
custom :: Stops.Stops -> [Html.Html Stops.Stops]
custom current =
  [ grid current,
    Element.el "p" ["note"] [] [Element.string "Passing instantly when you can't act can tell your opponent you had nothing. Choose Always to hide it."],
    -- The group's name says it to a screen reader.
    Element.el "p" ["label"] [Element.attr "aria-hidden" (Text.pack "true")] [Element.string lonePass],
    choosing [] lonePass (fmap (\what -> pressed (what == Stops.showing current) current {Stops.showing = what} (Text.pack (showingName what))) [minBound .. maxBound]),
    switch (Stops.paysMana current) current {Stops.paysMana = not (Stops.paysMana current)} "Pay mana automatically",
    switch (Stops.asksFirst current) current {Stops.asksFirst = not (Stops.asksFirst current)} "Ask who plays first"
  ]

lonePass :: String
lonePass = "Stop when I can only pass"

-- | The stops by row and whose turn, each a button to its next (Stops.after).
grid :: Stops.Stops -> Html.Html Stops.Stops
grid current =
  let heading scope label = Element.el "th" [] [Element.attr "scope" (Text.pack scope)] [Element.string label]
      cell row whose =
        let stop = Stops.stopAt current (whose, row)
            name = rowName row <> ", " <> lowered (whoseName whose) <> ": " <> lowered (stopName stop)
         in Element.el "td" [] [] [setting (Monad.guard (stop == Stops.MkNever) *> ["never"]) [Element.attr "aria-label" (Text.pack name)] current {Stops.grid = Map.insert (whose, row) (Stops.after row stop) (Stops.grid current)} (Text.pack (stopName stop))]
   in Element.el
        "table"
        ["grid"]
        [Element.attr "aria-label" (Text.pack "When to stop")]
        [ Element.el "thead" [] [] [Element.el "tr" [] [] (Element.el "td" [] [] [] : fmap (heading "col" . whoseName) [minBound .. maxBound])],
          Element.el "tbody" [] [] (fmap (\row -> Element.el "tr" [] [] (heading "row" (rowName row) : fmap (cell row) [minBound .. maxBound])) [minBound .. maxBound])
        ]

-- | Buttons of which one is chosen, the group named.
choosing :: [String] -> String -> [Html.Html msg] -> Html.Html msg
choosing classes name = Element.el "div" ("segmented" : classes) [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack name)]

-- | One of a group's buttons, pressed where it is the one chosen.
pressed :: Bool -> Stops.Stops -> Text.Text -> Html.Html Stops.Stops
pressed on = setting (Monad.guard on *> ["on"]) [Element.attr "aria-pressed" (flag on)]

-- | A setting on or off.
switch :: Bool -> Stops.Stops -> String -> Html.Html Stops.Stops
switch on next label = setting ["switch"] [Element.attr "role" (Text.pack "switch"), Element.attr "aria-checked" (flag on)] next (Text.pack label)

-- | A button leaving these settings, whose stored form page.js keeps.
setting :: [String] -> [Attribute.Attribute Stops.Stops] -> Stops.Stops -> Text.Text -> Html.Html Stops.Stops
setting classes attrs next label =
  Element.el "button" classes ([Element.attr "type" (Text.pack "button")] <> [Element.attr "data-level" (Stops.stored next)] <> attrs <> [Element.on "click" next]) [Element.text label]

flag :: Bool -> Text.Text
flag on = Text.pack (if on then "true" else "false")

-- | A label within a sentence.
lowered :: String -> String
lowered label = case label of
  c : rest -> Char.toLower c : rest
  [] -> []

whoseName :: Stops.Whose -> String
whoseName whose = case whose of
  Stops.MkMine -> "My turn"
  Stops.MkOthers -> "Others' turns"

rowName :: Stops.Row -> String
rowName row = case row of
  Stops.MkUpkeep -> "Upkeep"
  Stops.MkDraw -> "Draw"
  Stops.MkPrecombatMain -> "Precombat main"
  Stops.MkBeginningOfCombat -> "Beginning of combat"
  Stops.MkDeclareAttackers -> "Declare attackers"
  Stops.MkDeclareBlockers -> "Declare blockers"
  Stops.MkCombatDamage -> "Combat damage"
  Stops.MkEndOfCombat -> "End of combat"
  Stops.MkPostcombatMain -> "Postcombat main"
  Stops.MkEndStep -> "End step"

stopName :: Stops.Stop -> String
stopName stop = case stop of
  Stops.MkNever -> "Never"
  Stops.MkInCombat -> "In my combat"
  Stops.MkCanAct -> "When I can act"
  Stops.MkAlways -> "Always"

showingName :: Stops.Showing -> String
showingName what = case what of
  Stops.MkNothing -> "Nothing"
  Stops.MkAffecting -> "What affects me"
  Stops.MkEverything -> "Everything on the stack"
