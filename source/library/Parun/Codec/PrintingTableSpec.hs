{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingTableSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PrintingTable as PrintingTable
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.Rarity as Rarity

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PrintingTable" $ do
  -- CR 718.1: only an Attraction writes its lights.
  Spec.it s "a printing by set and number, each rarity but common written, lights only where lit" $
    CommonSpec.assertCodec
      s
      PrintingTable.codec
      ( PrintingTable.MkPrintingTable
          (Text.pack "2026-11-07")
          ( Map.fromList
              [ (Text.pack "LEA", Map.singleton (Text.pack "232") (PrintingEntry.MkPrintingEntry (Text.pack "Black Lotus") Rarity.MkRare Set.empty)),
                (Text.pack "TSB", Map.singleton (Text.pack "1") (PrintingEntry.MkPrintingEntry (Text.pack "Akroma, Angel of Wrath") Rarity.MkSpecial Set.empty)),
                ( Text.pack "UNF",
                  Map.fromList
                    [ (Text.pack "12", PrintingEntry.MkPrintingEntry (Text.pack "A Good Day to Pie") Rarity.MkCommon Set.empty),
                      (Text.pack "166", PrintingEntry.MkPrintingEntry (Text.pack "Comet, Stellar Pup") Rarity.MkMythic Set.empty),
                      (Text.pack "202a", PrintingEntry.MkPrintingEntry (Text.pack "Bumper Cars") Rarity.MkUncommon (Set.fromList [2, 3, 6]))
                    ]
                )
              ]
          )
      )
      " {\"date\":\"2026-11-07\",\"printings\":{\"LEA\":{\"232\":{\"card\":\"Black Lotus\",\"rarity\":\"rare\"}},\"TSB\":{\"1\":{\"card\":\"Akroma, Angel of Wrath\",\"rarity\":\"special\"}},\"UNF\":{\"12\":{\"card\":\"A Good Day to Pie\"},\"166\":{\"card\":\"Comet, Stellar Pup\",\"rarity\":\"mythic\"},\"202a\":{\"card\":\"Bumper Cars\",\"rarity\":\"uncommon\",\"lights\":[2,3,6]}}}} "
