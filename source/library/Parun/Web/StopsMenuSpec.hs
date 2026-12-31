{-# LANGUAGE Safe #-}

module Parun.Web.StopsMenuSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Stops as Stops
import qualified Parun.Web.StopsMenu as StopsMenu
import qualified Parun.Web.Yields as Yields

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.StopsMenu" $ do
  let menu = StopsMenu.view id (const Stops.standard) Nothing Map.empty
      -- The settings the button of this accessible name sends, where the form
      -- it stores reads back as them.
      tap name setting = do
        let page = menu setting
        path <- Html.search (\html -> isButton html && Html.spoken html == Text.pack name) page
        next <- Html.handler (Text.pack "click") path page
        kept <- Html.at path page >>= property "data-level" >>= Stops.readStored
        Monad.guard (kept == next)
        Just next
      isButton html = case html of
        Html.MkElement node -> Html.tag node == Text.pack "button"
        Html.MkText _ -> False
      property name html = case html of
        Html.MkElement node -> Html.propertyOf (Text.pack name) node
        Html.MkText _ -> Nothing
      buttons = Html.elements (Text.pack "button") . menu
      states name setting = Maybe.mapMaybe (\html -> fmap ((,) (Text.unpack (Html.spoken html)) . Text.unpack) (property name html)) (buttons setting)
      title = Maybe.listToMaybe . fmap (Text.unpack . Html.content) . Html.elements (Text.pack "summary") . menu
      set cell stop setting = setting {Stops.grid = Map.insert cell stop (Stops.grid setting)}
      rows setting = fmap (fmap (Text.unpack . Html.content) . cellsOf) (Html.elements (Text.pack "tr") (menu setting))
      cellsOf row = Html.elements (Text.pack "th") row <> Html.elements (Text.pack "button") row

  Spec.it s "presses the preset chosen, and says Custom, none pressed, for any other settings" $ do
    let presses setting = take 3 (states "aria-pressed" setting)
        custom = Stops.standard {Stops.paysMana = True}
    Spec.assertEqWith s "standard" (presses Stops.standard) [("Full control", "false"), ("Standard", "true"), ("Auto", "false")]
    Spec.assertEqWith s "custom" (presses custom) [("Full control", "false"), ("Standard", "false"), ("Auto", "false")]
    Spec.assertEqWith s "each sends its settings" (fmap (\name -> tap name custom) ["Full control", "Standard", "Auto"]) (fmap Just [Stops.full, Stops.standard, Stops.auto])
    Spec.assertEqWith s "named" (fmap title [Stops.full, Stops.standard, Stops.auto, custom]) (fmap Just ["Stops: Full control", "Stops: Standard", "Stops: Auto", "Stops: Custom"])

  Spec.it s "beside a Pass, holds the other ways to pass, then the stops under their preset's name" $ do
    let way name = Html.element (Text.pack "button") [] [Html.text (Text.pack name)]
        joined = StopsMenu.view id (const Stops.standard) (Just [way "Pass to end step"]) Map.empty Stops.auto
        named tag = fmap (Text.unpack . Html.spoken) . Html.elements (Text.pack tag)
    Spec.assertEqWith s "the ways first" (take 2 (named "button" joined)) ["Pass to end step", "Full control"]
    Spec.assertEqWith s "folded" (named "summary" joined) ["More ways to pass", "Automatic passing: Auto", "Customize"]

  Spec.it s "draws every row's stops on the seat's turn and on others', at each preset" $ do
    let every stop = fmap (\row -> [row, stop, stop]) ["Upkeep", "Draw", "Precombat main", "Beginning of combat", "Declare attackers", "Declare blockers", "Combat damage", "End of combat", "Postcombat main", "End step"]
        headed = (["My turn", "Others' turns"] :)
    Spec.assertEqWith s "full" (rows Stops.full) (headed (every "Always"))
    Spec.assertEqWith s "standard" (rows Stops.standard) (headed (every "When I can act"))
    Spec.assertEqWith s "auto" (rows Stops.auto) $
      headed
        [ ["Upkeep", "Never", "Never"],
          ["Draw", "Never", "Never"],
          ["Precombat main", "When I can act", "Never"],
          ["Beginning of combat", "Never", "Never"],
          ["Declare attackers", "In my combat", "In my combat"],
          ["Declare blockers", "In my combat", "In my combat"],
          ["Combat damage", "Never", "Never"],
          ["End of combat", "Never", "Never"],
          ["Postcombat main", "When I can act", "Never"],
          ["End step", "Never", "Never"]
        ]

  Spec.it s "a cell's tap changes it alone, and the menu then says Custom" $ do
    let others = set (Stops.MkOthers, Stops.MkUpkeep) Stops.MkCanAct Stops.auto
    Spec.assertEqWith s "others' upkeep" (tap "Upkeep, others' turns: never" Stops.auto) (Just others)
    Spec.assertEqWith s "the seat's" (tap "Upkeep, my turn: never" Stops.auto) (Just (set (Stops.MkMine, Stops.MkUpkeep) Stops.MkCanAct Stops.auto))
    Spec.assertEqWith s "named" (title others) (Just "Stops: Custom")
    Spec.assertEqWith s "the button says its new stop" (Maybe.isJust (tap "Upkeep, others' turns: when I can act" others)) True

  Spec.it s "a cell cycles back to where it began, through In my combat from the declare attackers step to the end of combat step only" $ do
    let around row setting = do
          let stop = Stops.stopAt setting (Stops.MkOthers, row)
              label = StopsMenu.rowName row <> ", others' turns: " <> StopsMenu.lowered (StopsMenu.stopName stop)
          next <- tap label setting
          Just (stop, next)
        -- The stops shown from the setting on, and the settings after as many taps.
        cycled row taps setting = Foldable.foldlM (\(shown, now) _ -> fmap (\(stop, next) -> (shown <> [stop], next)) (around row now)) ([], setting) (replicate taps ())
        short = [Stops.MkNever, Stops.MkCanAct, Stops.MkAlways]
        fighting = [Stops.MkDeclareAttackers, Stops.MkDeclareBlockers, Stops.MkCombatDamage, Stops.MkEndOfCombat]
    Spec.assertEqWith s "upkeep" (cycled Stops.MkUpkeep 3 Stops.auto) (Just (short, Stops.auto))
    Spec.assertEqWith s "declare blockers" (cycled Stops.MkDeclareBlockers 4 Stops.auto) (Just ([Stops.MkInCombat, Stops.MkCanAct, Stops.MkAlways, Stops.MkNever], Stops.auto))
    Foldable.for_ [minBound .. maxBound] $ \row ->
      Spec.assertEqWith s (show row) (fmap fst (cycled row 4 (set (Stops.MkOthers, row) Stops.MkNever Stops.auto))) (Just (if Foldable.elem row fighting then [minBound .. maxBound] else short <> [Stops.MkNever]))

  Spec.it s "the switches and what to stop for each change their own setting, and an edit that leaves a preset says it" $ do
    let standard = Stops.standard
        shown = drop 3 (states "aria-pressed" standard)
    Spec.assertEqWith s "the switches at full control" (states "aria-checked" Stops.full) [("Hold priority after I cast", "true"), ("Pay mana automatically", "false"), ("Ask who plays first", "true")]
    Spec.assertEqWith s "holding" (tap "Hold priority after I cast" standard) (Just standard {Stops.holds = True})
    Spec.assertEqWith s "paying" (tap "Pay mana automatically" standard) (Just standard {Stops.paysMana = True})
    Spec.assertEqWith s "asking" (tap "Ask who plays first" standard) (Just standard {Stops.asksFirst = True})
    Spec.assertEqWith s "what standard shows" shown [("Nothing", "false"), ("What affects me", "true"), ("Everything on the stack", "false")]
    Spec.assertEqWith s "shown each" (fmap (\(name, _) -> tap name standard) shown) (fmap (\what -> Just standard {Stops.showing = what}) [Stops.MkNothing, Stops.MkAffecting, Stops.MkEverything])
    Spec.assertEqWith s "back to a preset" (fmap title (tap "Pay mana automatically" standard >>= tap "Pay mana automatically")) (Just (Just "Stops: Standard"))

  Spec.it s "lists what the seat always passes for, each tap clearing its own" $ do
    let yield name = Yields.MkYield (Set.singleton (CardName.MkCardName (Text.pack name))) (StackedAbility.Triggered TriggeredAbilitySourceSpec.ability)
        yields = Map.fromList (fmap (\name -> (yield name, Text.pack name)) ["Blood Artist", "Soul Warden"])
        page = StopsMenu.view (const Map.empty) id Nothing yields Stops.standard
        clear name = Html.search (\html -> isButton html && Html.spoken html == Text.pack ("Stop always passing for " <> name)) page >>= \path -> Html.handler (Text.pack "click") path page
    Spec.assertEqWith s "one" (clear "Blood Artist") (Just (Map.delete (yield "Blood Artist") yields))
    Spec.assertEqWith s "the other" (clear "Soul Warden") (Just (Map.delete (yield "Soul Warden") yields))
