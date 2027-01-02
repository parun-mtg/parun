{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingTableSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PrintingTable as PrintingTable
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.SetEntry as SetEntry

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PrintingTable" $ do
  -- CR 718.1: only an Attraction writes its lights.
  Spec.it s "a printing by set and number, each fact written only where it isn't the usual" $
    CommonSpec.assertCodec
      s
      PrintingTable.codec
      ( PrintingTable.MkPrintingTable
          (Text.pack "2026-11-07")
          ( Map.fromList
              [ (Text.pack "LEA", Map.singleton (Text.pack "232") (PrintingEntry.plain (Text.pack "Black Lotus") Rarity.MkRare)),
                (Text.pack "TSB", Map.singleton (Text.pack "1") (PrintingEntry.plain (Text.pack "Akroma, Angel of Wrath") Rarity.MkSpecial)),
                ( Text.pack "UNF",
                  Map.fromList
                    [ (Text.pack "12", PrintingEntry.plain (Text.pack "A Good Day to Pie") Rarity.MkCommon),
                      (Text.pack "166", (PrintingEntry.plain (Text.pack "Comet, Stellar Pup") Rarity.MkMythic) {PrintingEntry.border = PrintingBorder.MkBorderless, PrintingEntry.watermark = Just (Text.pack "set"), PrintingEntry.marks = Set.fromList [minBound .. maxBound], PrintingEntry.year = Just 2023, PrintingEntry.artists = [1, 0], PrintingEntry.illustrations = [4]}),
                      (Text.pack "202a", (PrintingEntry.plain (Text.pack "Bumper Cars") Rarity.MkUncommon) {PrintingEntry.lights = Set.fromList [2, 3, 6]})
                    ]
                )
              ]
          )
          ( Map.fromList
              [ (Text.pack "LEA", SetEntry.MkSetEntry (Text.pack "Limited Edition Alpha") (Text.pack "1993-08-05") (Text.pack "core") False),
                (Text.pack "PRM", SetEntry.MkSetEntry (Text.pack "Magic Online Promos") (Text.pack "2002-06-24") (Text.pack "promo") True)
              ]
          )
          (Seq.fromList [Set.singleton (Text.pack "Dan Frazier"), Set.fromList [Text.pack "Gabor Szikszai", Text.pack "Zoltan Boros"]])
      )
      " {\"date\":\"2026-11-07\",\"printings\":{\"LEA\":{\"232\":{\"card\":\"Black Lotus\",\"rarity\":\"rare\"}},\"TSB\":{\"1\":{\"card\":\"Akroma, Angel of Wrath\",\"rarity\":\"special\"}},\"UNF\":{\"12\":{\"card\":\"A Good Day to Pie\"},\"166\":{\"card\":\"Comet, Stellar Pup\",\"rarity\":\"mythic\",\"border\":\"borderless\",\"watermark\":\"set\",\"marks\":\"frobpla\",\"year\":2023,\"artists\":[1,0],\"illustrations\":[4]},\"202a\":{\"card\":\"Bumper Cars\",\"rarity\":\"uncommon\",\"lights\":[2,3,6]}}},\"sets\":{\"LEA\":{\"name\":\"Limited Edition Alpha\",\"released\":\"1993-08-05\",\"type\":\"core\"},\"PRM\":{\"name\":\"Magic Online Promos\",\"released\":\"2002-06-24\",\"type\":\"promo\",\"digital\":true}},\"credits\":[[\"Dan Frazier\"],[\"Gabor Szikszai\",\"Zoltan Boros\"]]} "
