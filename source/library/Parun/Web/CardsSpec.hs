{-# LANGUAGE Safe #-}

module Parun.Web.CardsSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.CardIndexSpec as CardIndexSpec
import qualified Parun.Web.Cards as Cards
import qualified Parun.Web.Html as Html

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let has piece screen = Text.isInfixOf (Text.pack piece) (Html.toText (Cards.view screen))
      tapping label screen =
        let page = Cards.view screen
         in Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
      -- The cards listed, in order.
      listed screen = fmap (Text.unpack . Html.content) (filter (Text.isPrefixOf (Text.pack "<button class=\"card-name\"") . Html.toText) (Html.elements (Text.pack "button") (Cards.view screen)))
      tap event = Cards.update event Text.empty
      typed text = Cards.update Cards.MkSearch (Text.pack text)
      named = CardName.MkCardName . Text.pack
      faced name = Cards.withIndex pool (Cards.new (Just (Text.pack name)))
      headed screen = fmap Html.content (Html.elements (Text.pack "h2") (Cards.view screen))
   in Spec.describe s "Parun.Web.Cards" $ do
        Spec.describe s "search" $ do
          Spec.it s "lists every card by name, those no deck holds too" $ do
            Spec.assertEq s (listed screen0) ["A Display of My Dark Power", "Akoum", "Delver of Secrets", "Fire // Ice", "Forest", "Shock"]

          Spec.it s "finds what is typed, in a name or rules text" $ do
            Spec.assertEqWith s "name" (listed (typed "shock" screen0)) ["Shock"]
            Spec.assertEqWith s "rules" (listed (typed "DEALS 2" screen0)) ["Shock"]
            Spec.assertEqWith s "nothing" (has "No card matches." (typed "zzzz" screen0)) True

          Spec.it s "says the cards are being prepared until they are indexed" $ do
            Spec.assertEqWith s "before" (has "Preparing the cards" (Cards.new Nothing)) True
            Spec.assertEqWith s "after" (has "Preparing the cards" screen0) False

          Spec.it s "filters by colour, type and mana value, each a control's own event" $ do
            Spec.assertEqWith s "colour" (listed (tap (Cards.MkToggleColour Color.Blue) screen0)) ["A Display of My Dark Power", "Akoum", "Delver of Secrets", "Forest"]
            Spec.assertEqWith s "type" (listed (tap (Cards.MkToggleKind CardType.Creature) screen0)) ["Delver of Secrets"]
            Spec.assertEqWith s "value" (listed (Cards.update Cards.MkValue (Text.pack "2") screen0)) ["Fire // Ice"]
            Spec.assertEqWith s "a type's button" (tapping "Creature" screen0) (Just (Cards.MkToggleKind CardType.Creature))

          Spec.it s "offers the types the builder's search leaves out" $ do
            let types' = [CardType.Plane, CardType.Phenomenon, CardType.Vanguard, CardType.Scheme, CardType.Dungeon, CardType.Conspiracy]
            Spec.assertEqWith s "offered" (fmap (\k -> tapping (show k) screen0) types') (fmap (Just . Cards.MkToggleKind) types')
            Spec.assertEqWith s "a scheme" (listed (tap (Cards.MkToggleKind CardType.Scheme) screen0)) ["A Display of My Dark Power"]

          Spec.it s "narrows to a set's cards, named by any face, no basic land it lacks" $ do
            let within = Cards.ofSet (Text.pack "isd") (Right [named "Delver of Secrets // Insectile Aberration", named "shock"]) screen0 {Cards.sets = [(Text.pack "isd", Text.pack "Innistrad")]}
            Spec.assertEqWith s "narrowed" (listed within) ["Delver of Secrets", "Shock"]
            Spec.assertEqWith s "chosen" (has "<option value=\"isd\" selected=\"\">Innistrad</option>" within) True
            Spec.assertEqWith s "every card" (Foldable.length (listed (tap Cards.MkSet within))) (Seq.length pool)

          Spec.it s "counts the set among the filters" $ do
            let within = Cards.ofSet (Text.pack "isd") (Right [named "Shock"]) screen0
            Spec.assertEqWith s "none" (tapping "Filters" screen0) (Just Cards.MkToggleFilters)
            Spec.assertEqWith s "a set" (tapping "Filters \x00b7 1" within) (Just Cards.MkToggleFilters)

          Spec.it s "says why a set was not read, the search as it was" $ do
            let refused = Cards.ofSet (Text.pack "zzz") (Left (Text.pack "No such set: zzz")) screen0
            Spec.assertEq s (has "No such set: zzz" refused, listed refused) (True, listed screen0)

          Spec.it s "shows a cap at a time, more on a tap, and the first again once the search changes" $ do
            let many = Cards.withIndex (Seq.fromList (fmap (\n -> CardIndexSpec.entry ("Card " <> show n) [] 1 [] "") [1 .. 130 :: Int])) (Cards.new Nothing)
                more = tap Cards.MkMore many
            Spec.assertEqWith s "first" (Foldable.length (listed many), tapping "Show 60 more" many) (CardIndex.cap, Just Cards.MkMore)
            Spec.assertEqWith s "more" (Foldable.length (listed more)) (2 * CardIndex.cap)
            Spec.assertEqWith s "reset" (Foldable.length (listed (typed "card" more))) CardIndex.cap

        Spec.describe s "reading" $ do
          Spec.it s "reads a card on a tap and closes it, the search kept" $ do
            let found = typed "shock" screen0
                open = tap (Cards.MkRead (named "Shock")) found
                closed = tap Cards.MkClose open
            Spec.assertEqWith s "the tap" (tapping "Shock" found) (Just (Cards.MkRead (named "Shock")))
            Spec.assertEqWith s "open" (headed open, has "Shock deals 2 damage" open, tapping "Close" open) ([Text.pack "Shock"], True, Just Cards.MkClose)
            Spec.assertEqWith s "closed" (Cards.reading closed, headed closed, listed closed) (Nothing, [], ["Shock"])

          Spec.it s "shows every face: its name, type line, rules text and stats" $ do
            let page = tap (Cards.MkRead (named "Delver of Secrets")) screen0
            Spec.assertEqWith s "names" (fmap Html.content (Html.elements (Text.pack "h3") (Cards.view page))) (fmap Text.pack ["Delver of Secrets", "Insectile Aberration"])
            Spec.assertEqWith s "each" (fmap (\piece -> has piece page) ["Creature \x2014 Human Wizard", "Look at the top card.", "1/1", "Creature \x2014 Human Insect", "Flying", "3/2"]) (replicate 6 True)

          Spec.it s "opens a link's card by any face, in any case, its faces joined too" $ do
            Spec.assertEq s (fmap (headed . faced) ["shock", "INSECTILE aberration", "delver of secrets // insectile aberration", "ice", "Fire // Ice"]) (fmap (pure . Text.pack) ["Shock", "Delver of Secrets", "Delver of Secrets", "Fire // Ice", "Fire // Ice"])

          Spec.it s "waits for the index to say a link names no card" $ do
            Spec.assertEqWith s "before" (headed (Cards.new (Just (Text.pack "Zzzz")))) []
            Spec.assertEqWith s "after" (headed (faced "Zzzz"), has "No card matches." (faced "Zzzz"), tapping "Close" (faced "Zzzz")) ([Text.pack "Zzzz"], True, Just Cards.MkClose)

-- | The screen on the pool below, no card read.
screen0 :: (Stack.HasCallStack) => Cards.Cards
screen0 = Cards.withIndex pool (Cards.new Nothing)

pool :: (Stack.HasCallStack) => Seq.Seq CardIndex.Entry
pool =
  Seq.fromList
    [ CardIndexSpec.entry "Shock" [Color.Red] 1 [CardType.Instant] "Shock deals 2 damage to any target.",
      (CardIndexSpec.entry "Forest" [] 0 [CardType.Land] "") {CardIndex.basic = True},
      CardIndexSpec.entry "Akoum" [] 0 [CardType.Plane] "",
      (CardIndexSpec.entry "A Display of My Dark Power" [] 0 [CardType.Scheme] "") {CardIndex.buildable = False},
      (CardIndexSpec.entry "Fire // Ice" [Color.Red, Color.Blue] 2 [CardType.Instant] "") {CardIndex.faces = [CardIndexSpec.printed "Fire" "", CardIndexSpec.printed "Ice" ""]},
      Maybe.fromMaybe (error "not indexed") . CardIndex.entryOf $
        CardIndexSpec.decoded "{\"faces\":[{\"name\":\"Delver of Secrets\",\"oracleText\":\"Look at the top card.\",\"power\":{\"type\":\"Literal\",\"value\":1},\"toughness\":{\"type\":\"Literal\",\"value\":1},\"typeLine\":{\"types\":[\"Creature\"],\"subtypes\":[\"Human\",\"Wizard\"]}},{\"name\":\"Insectile Aberration\",\"oracleText\":\"Flying\",\"power\":{\"type\":\"Literal\",\"value\":3},\"toughness\":{\"type\":\"Literal\",\"value\":2},\"typeLine\":{\"types\":[\"Creature\"],\"subtypes\":[\"Human\",\"Insect\"]}}],\"layout\":{\"type\":\"Transforming\"}}"
    ]
