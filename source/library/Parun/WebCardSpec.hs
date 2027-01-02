{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Web.Card's sheet from real cards: the text it shows in each
-- view, and the control switching them.
module Parun.WebCardSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectViewSpec as ObjectViewSpec
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Engine.Card as Engine.Card
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerView as Engine.PlayerView
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PrintedFact as PrintedFact
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.Source as Source
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Side as Side

-- | A card's sheet in its two views, and the control switching them.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "WebCard" $ do
  let table = Setup.emptyGame S.bothPlayers
      -- The sheet of alice's permanent named, put into play after these other
      -- permanents and changed by `change`, in the view picked, if any, and
      -- pinned or previewed; with its reading.
      sheetOf name others change pinned choice = do
        printing <- S.printingOf s registry name
        beside <- traverse (S.printingOf s registry) others
        let card = Printing.card printing
            (oid, gs) = S.addPermanent printing S.alice (Foldable.foldl' (\g p -> snd (S.addPermanent p S.alice g)) table beside)
            view = Engine.PlayerView.viewFor (Viewpoint.Seat S.alice) (change oid gs)
            lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.faces card) then Just card else Nothing) :: Either () (Maybe Card.Card)
        o <- maybe (Spec.assertFailure s (name <> ": not in view")) pure (Wording.recalled view oid)
        sides <- either (Spec.assertFailure s . show) pure (Web.Card.sidesOf Printed.MkComing Catalog.MkCatalog {Catalog.cardNamed = lookUp, Catalog.rarityOf = const Nothing} o)
        let reading = Web.Card.MkReading oid sides pinned choice
        pure (reading, Web.Card.sheet Wording.unnamed Map.empty view (Just o) reading [] Just Nothing)
      still _ = id
      -- What the sheet says in a view, a list a side.
      textsIn view = Maybe.mapMaybe (Side.textIn view) . Web.Card.sides
      printedOf name = fmap (foldMap Text.lines . Face.oracleText) . Foldable.toList . Card.faces . Printing.card <$> S.printingOf s registry name
      has needle html = Text.isInfixOf (Text.pack needle) (Html.toText html)
      -- What tapping the view's button sends.
      taps label html = do
        path <- Html.search (\x -> let t = Html.toText x in Text.isPrefixOf (Text.pack "<button") t && Text.isSuffixOf (Text.pack (">" <> label <> "</button>")) t) html
        Html.handler (Text.pack "click") path html
      pressed label = has ("aria-pressed=\"true\">" <> label <> "</button>")
      note = "this text may be out of date"

  -- As Fascist Art Director grants it.
  Spec.it s "CR 702.16a a granted protection from an artist is rendered by the artist's name" $ do
    let protected oid = S.withEffect oid (Modification.GainKeyword (Keyword.Protection (Protection.MkProtection (Filter.Printed (PrintedFact.ByArtist (Text.pack "Christopher Rush"))) Nothing)))
    (reading, _) <- sheetOf "Grizzly Bears" [] protected True Nothing
    Spec.assertEqWith s "Rendered" (textsIn Side.MkRendered reading) [[Text.pack "Protection from Christopher Rush"]]

  Spec.it s "CR 612.1 Sleight of Mind on Paladin en-Vec changes the rendered text alone" $ do
    let sleight oid = S.withEffect oid (Modification.ChangeWord (ChangeWord.MkChangeWord (TextWord.ColorWord Color.Black) (TextWord.ColorWord Color.Green)))
    paladin <- printedOf "Paladin en-Vec"
    (reading, html) <- sheetOf "Paladin en-Vec" [] sleight True Nothing
    Spec.assertEqWith s "Oracle" (textsIn Side.MkOracle reading) paladin
    Spec.assertEqWith s "Rendered" (textsIn Side.MkRendered reading) [[Text.pack "First strike", Text.pack "Protection from red and from green"]]
    Spec.assertBool s (pressed "Rendered" html && has "<p>Protection from red and from green</p>" html) "opens rendered"
    (_, picked) <- sheetOf "Paladin en-Vec" [] sleight True (Just Side.MkOracle)
    Spec.assertBool s (pressed "Oracle" picked && has "<span class=\"term\">First strike, protection from black and from red</span>" picked && not (has "<p>Protection from" picked)) "picked, the Oracle text"
    Spec.assertBool s (not (has note picked)) "no note"

  Spec.it s "CR 613.1f Humility strips Serra Angel's rendered text and not its Oracle text" $ do
    angel <- printedOf "Serra Angel"
    (reading, html) <- sheetOf "Serra Angel" ["Humility"] still True Nothing
    Spec.assertEqWith s "Oracle" (textsIn Side.MkOracle reading) angel
    Spec.assertEqWith s "Rendered" (textsIn Side.MkRendered reading) [[Text.pack "It has no abilities."]]
    Spec.assertBool s (pressed "Rendered" html && has "It has no abilities." html) "opens rendered"

  Spec.it s "CR 207.2a a preview's reminder text takes no focus, as the sheet's does" $ do
    let stops = has "class=\"reminded\" role=\"button\" tabindex=\"0\""
    (_, sheet) <- sheetOf "Serra Angel" [] still True (Just Side.MkOracle)
    (_, preview) <- sheetOf "Serra Angel" [] still False (Just Side.MkOracle)
    Spec.assertEqWith s "sheet, preview" (fmap stops [sheet, preview]) [True, False]
    Spec.assertBool s (has "<span class=\"reminded\"><span class=\"term\">Vigilance</span>" preview) "marked all the same"

  Spec.it s "an unchanged creature opens rendered, its Oracle text offered for its reminder text alone" $ do
    (reading, html) <- sheetOf "Serra Angel" [] still True Nothing
    Spec.assertEqWith s "Rendered" (textsIn Side.MkRendered reading) [[Text.pack "Flying", Text.pack "Vigilance"]]
    Spec.assertBool s (pressed "Rendered" html && not (has note html)) "opens rendered"
    Spec.assertBool s (not (has "Keyword abilities" html)) "which says its keywords once"
    Spec.assertEqWith s "the text over its tabs" (Text.isInfixOf (Text.pack "class=\"views\"") (snd (Text.breakOn (Text.pack "class=\"oracle\"") (Html.toText html)))) True
    (_, bears) <- sheetOf "Grizzly Bears" [] still True Nothing
    Spec.assertBool s (not (has "aria-pressed" bears) && not (has "It has no abilities." bears)) "no abilities: no text and no tabs"
    (_, archers) <- sheetOf "Elvish Archers" [] still True Nothing
    Spec.assertBool s (has "<p>First strike</p>" archers && not (has "aria-pressed" archers)) "Oracle text the same: no tabs"
    Spec.assertEqWith s "each button sends its view" (taps "Oracle" html, taps "Rendered" html) (Just (Just Side.MkOracle), Just (Just Side.MkRendered))

  Spec.it s "a preview has no control and shows what the sheet opens on" $ do
    (_, plain) <- sheetOf "Serra Angel" [] still False Nothing
    (_, stripped) <- sheetOf "Serra Angel" ["Humility"] still False Nothing
    Spec.assertBool s (not (has "aria-pressed" plain) && has "Flying" plain) "plain"
    Spec.assertBool s (not (has "aria-pressed" stripped) && has "It has no abilities." stripped) "Rendered"

  Spec.it s "an ability the renderer can't word is a note in the rendered view, and the Oracle text once changed has its own" $ do
    glissa <- printedOf "Glissa Sunseeker"
    let unworded = Text.pack "It has abilities this can't word yet."
    (unchanged, plain) <- sheetOf "Glissa Sunseeker" [] still True Nothing
    Spec.assertEqWith s "unchanged" (textsIn Side.MkRendered unchanged) [[Text.pack "First strike", unworded]]
    Spec.assertBool s (pressed "Oracle" plain && not (has note plain)) "unchanged, opens on Oracle"
    (flying, html) <- sheetOf "Glissa Sunseeker" ["Levitation"] still True Nothing
    Spec.assertEqWith s "Rendered" (textsIn Side.MkRendered flying) [[Text.pack "First strike", Text.pack "Flying", unworded]]
    Spec.assertEqWith s "Oracle" (textsIn Side.MkOracle flying) glissa
    Spec.assertBool s (pressed "Oracle" html && has note html) "opens on Oracle under the note"
    (_, preview) <- sheetOf "Glissa Sunseeker" ["Levitation"] still False Nothing
    Spec.assertBool s (has note preview) "the preview has the note"
    (_, picked) <- sheetOf "Glissa Sunseeker" ["Levitation"] still True (Just Side.MkRendered)
    Spec.assertBool s (pressed "Rendered" picked && not (has note picked)) "rendered, no such note"

  Spec.it s "the choice covers both faces of a double-faced card, the other rendered from its card data" $ do
    faces <- printedOf "Delver of Secrets"
    (reading, _) <- sheetOf "Delver of Secrets" ["Humility"] still True Nothing
    Spec.assertEqWith s "Oracle" (textsIn Side.MkOracle reading) faces
    Spec.assertEqWith s "Rendered" (drop 1 (textsIn Side.MkRendered reading)) [[Text.pack "Flying"]]
    Spec.assertEqWith s "the face it has" (take 1 (textsIn Side.MkRendered reading)) [[Text.pack "It has no abilities."]]

  Spec.it s "CR 709.5 a Room's open doors read apart in Oracle text, and as one once their abilities change" $ do
    doors <- printedOf "Bottomless Pool"
    let open oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.unlockedHalves = Set.fromList [RoomHalf.LeftHalf, RoomHalf.RightHalf]}) oid (GameState.objects gs)}
    (reading, html) <- sheetOf "Bottomless Pool" ["Opalescence", "Humility"] open True Nothing
    Spec.assertEqWith s "Oracle" (textsIn Side.MkOracle reading) doors
    Spec.assertEqWith s "Rendered" (textsIn Side.MkRendered reading) [[Text.pack "It has no abilities."]]
    Spec.assertBool s (pressed "Rendered" html) "opens rendered"

  Spec.it s "CR 709.5b a copy of one half of a Room has no side for the other" $ do
    whole <- S.printingOf s registry "Bottomless Pool"
    let pool = CardName.MkCardName (Text.pack "Bottomless Pool")
        halved oid gs = case Engine.Card.halfAlone pool (Printing.card whole) of
          Nothing -> gs
          Just half ->
            let (printingId, gs1) = Game.intern (Printing.ofCard half) gs
             in gs1 {GameState.objects = Map.adjust (\o -> o {Object.source = Source.OfToken printingId, Object.unlockedHalves = Set.singleton RoomHalf.LeftHalf}) oid (GameState.objects gs1)}
        names = fmap Side.name . Web.Card.sides . fst
    full <- sheetOf "Bottomless Pool" [] still True Nothing
    alone <- sheetOf "Bottomless Pool" [] halved True Nothing
    Spec.assertEqWith s "the card, the half" (fmap names [full, alone]) [[Text.pack "Bottomless Pool", Text.pack "Locker Room"], [Text.pack "Bottomless Pool"]]

  Spec.it s "CR 114.3 an object with no Oracle text has no control, whatever was picked" $ do
    let reading = Web.Card.MkReading (ObjectId.MkObjectId 5) (Web.Card.unprinted [Text.pack "Flying"]) True (Just Side.MkOracle)
        html = Web.Card.sheet Wording.unnamed Map.empty PlayerViewSpec.testView (Just ObjectViewSpec.hidden) reading [] Just Nothing
    Spec.assertBool s (has "<p>Flying</p>" html && not (has "aria-pressed" html)) "its text alone"
