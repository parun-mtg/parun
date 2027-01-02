{-# LANGUAGE Safe #-}

-- | Parun.Codec.DeckOptions with the Parun.Codec.DeckChoice and
-- Parun.Codec.DeckOption it lists.
module Parun.Codec.DeckOptionsSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DeckOptions as DeckOptions
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DeckChoice as DeckChoice
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.OptionList as OptionList
import qualified Parun.Types.Subtype as Subtype

codec :: Codec.Codec (DeckOptions.DeckOptions Text.Text)
codec = DeckOptions.codec Common.text

plain :: String -> DeckOption.DeckOption Text.Text
plain name =
  DeckOption.MkDeckOption
    { DeckOption.name = Text.pack name,
      DeckOption.points = 0,
      DeckOption.mana = ManaCost.MkManaCost [],
      DeckOption.power = 0,
      DeckOption.toughness = 0,
      DeckOption.colorIndicator = Set.empty,
      DeckOption.identityColors = Set.empty,
      DeckOption.subtypes = Set.empty,
      DeckOption.keywords = Map.empty,
      DeckOption.activatedAbilities = [],
      DeckOption.playerAbilities = [],
      DeckOption.triggeredAbilities = [],
      DeckOption.fills = [],
      DeckOption.becomes = Nothing
    }

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DeckOptions" $ do
  Spec.it s "an option needs only its name" $
    CommonSpec.assertCodec
      s
      codec
      (DeckOptions.MkDeckOptions False False [DeckChoice.MkDeckChoice 0 Nothing Nothing [plain "draw"]])
      " {\"choices\":[{\"options\":[{\"name\":\"draw\"}]}]} "
  Spec.it s "one of several, each with what it adds" $
    CommonSpec.assertCodec
      s
      codec
      ( DeckOptions.MkDeckOptions
          False
          False
          [ DeckChoice.MkDeckChoice
              1
              (Just 1)
              Nothing
              [ (plain "4") {DeckOption.mana = ManaCost.MkManaCost [ManaSymbol.Generic 4], DeckOption.power = 5, DeckOption.toughness = 6},
                (plain "reach") {DeckOption.points = 1, DeckOption.keywords = Map.singleton Keyword.Reach 1}
              ]
          ]
      )
      " {\"choices\":[{\"fewest\":1,\"atMost\":1,\"options\":[{\"name\":\"4\",\"mana\":[{\"type\":\"Generic\",\"value\":4}],\"power\":5,\"toughness\":6},{\"name\":\"reach\",\"points\":1,\"keywords\":[{\"type\":\"Reach\"}]}]}]} "
  Spec.it s "a name, creature types, and what an option writes on a card or makes of it" $
    CommonSpec.assertCodec
      s
      codec
      ( DeckOptions.MkDeckOptions
          True
          True
          [ DeckChoice.MkDeckChoice 0 (Just 3) (Just OptionList.CreatureTypes) [],
            DeckChoice.MkDeckChoice
              0
              Nothing
              Nothing
              [ (plain "white") {DeckOption.colorIndicator = Set.singleton Color.White},
                (plain "elf") {DeckOption.identityColors = Set.singleton Color.Green, DeckOption.subtypes = Set.singleton (Subtype.Listed ListedSubtype.Elf), DeckOption.fills = [Filter.HasColor Color.Green]},
                (plain "bear") {DeckOption.becomes = Just (Text.pack "Grizzly Bears")}
              ]
          ]
      )
      " {\"newName\":true,\"commanderOnly\":true,\"choices\":[{\"atMost\":3,\"every\":\"CreatureTypes\"},{\"options\":[{\"name\":\"white\",\"colorIndicator\":[\"White\"]},{\"name\":\"elf\",\"identityColors\":[\"Green\"],\"subtypes\":[\"Elf\"],\"fills\":[{\"type\":\"HasColor\",\"value\":\"Green\"}]},{\"name\":\"bear\",\"becomes\":\"Grizzly Bears\"}]}]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
