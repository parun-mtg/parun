{-# LANGUAGE Safe #-}

module Parun.Web.PacksSpec where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Spec as Spec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Web.CardIndexSpec as CardIndexSpec
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Packs as Packs

-- | A card called so, an instant and nothing more.
card :: (Stack.HasCallStack) => String -> Card.Card
card name = CardIndexSpec.decoded ("{\"faces\":[{\"name\":\"" <> name <> "\",\"typeLine\":{\"types\":[\"Instant\"]}}]}")

-- | A card of each rarity, and what each is called and read aloud as.
rarities :: [(String, Rarity.Rarity, String)]
rarities =
  [ ("Alpha", Rarity.MkCommon, "Common"),
    ("Beta", Rarity.MkUncommon, "Uncommon"),
    ("Gamma", Rarity.MkRare, "Rare"),
    ("Delta", Rarity.MkMythic, "Mythic rare"),
    ("Epsilon", Rarity.MkSpecial, "Special")
  ]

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

  Spec.it s "CR 206.2 says how rare each card is, on the card, and nothing where that is not known" $ do
    let pack = fmap (\(name, rarity, _) -> (card name, Just rarity)) rarities <> [(card "Zeta", Nothing)]
        drawn = Packs.view (Packs.MkPacks (Text.pack "Sealed") [pack] 0)
        letter (word, said) = Text.pack ("title=\"" <> word <> "\">" <> said <> "</span>")
    Spec.assertEqWith s "read aloud" (fmap (Text.unpack . Html.spoken) (Html.elements (Text.pack "li") drawn)) (fmap (\(name, _, word) -> name <> word <> "Instant") rarities <> ["ZetaInstant"])
    Spec.assertEqWith s "seen" (filter (\said -> not (Text.isInfixOf said (Html.toText drawn))) (fmap letter [("Common", "C"), ("Uncommon", "U"), ("Rare", "R"), ("Mythic rare", "M"), ("Special", "S")])) []
