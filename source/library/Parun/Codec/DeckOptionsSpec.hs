{-# LANGUAGE Safe #-}

-- | Parun.Codec.DeckOptions and the Parun.Codec.DeckOption it lists.
module Parun.Codec.DeckOptionsSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DeckOptions as DeckOptions
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.Keyword as Keyword

codec :: Codec.Codec (DeckOptions.DeckOptions Text.Text)
codec = DeckOptions.codec Common.text

plain :: String -> DeckOption.DeckOption Text.Text
plain name =
  DeckOption.MkDeckOption
    { DeckOption.name = Text.pack name,
      DeckOption.points = 0,
      DeckOption.genericMana = 0,
      DeckOption.power = 0,
      DeckOption.toughness = 0,
      DeckOption.keywords = Map.empty,
      DeckOption.activatedAbilities = [],
      DeckOption.triggeredAbilities = []
    }

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DeckOptions" $ do
  Spec.it s "an option needs only its name" $
    CommonSpec.assertCodec
      s
      codec
      (DeckOptions.MkDeckOptions False [plain "draw"])
      " {\"options\":[{\"name\":\"draw\"}]} "
  Spec.it s "one of several, each with what it adds" $
    CommonSpec.assertCodec
      s
      codec
      ( DeckOptions.MkDeckOptions
          True
          [ (plain "4") {DeckOption.genericMana = 4, DeckOption.power = 5, DeckOption.toughness = 6},
            (plain "reach") {DeckOption.points = 1, DeckOption.keywords = Map.singleton Keyword.Reach 1}
          ]
      )
      " {\"exactlyOne\":true,\"options\":[{\"name\":\"4\",\"genericMana\":4,\"power\":5,\"toughness\":6},{\"name\":\"reach\",\"points\":1,\"keywords\":[{\"type\":\"Reach\"}]}]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
