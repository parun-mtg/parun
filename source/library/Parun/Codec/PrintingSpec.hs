{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardSpec as CardSpec
import qualified Parun.Codec.Printing as Printing
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.Rarity as Rarity

-- | The whole record, spelled once: 'Printing.codec' writes it, and so does
-- 'Printing.reference'\'s Inline arm.
mountainJson :: String
mountainJson = "{\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}]}"

-- | A Mountain with lights, which no printing has: the codec does not care what
-- the card is.
litMountain :: Printing.Printing
litMountain = (Printing.ofCard CardSpec.mountainCard) {Printing.lights = Set.fromList [2, 5]}

litMountainJson :: String
litMountainJson = CommonSpec.withMembers mountainJson "\"lights\":[2,5]"

-- | A Mountain with colours circled, which only Cryptic Spires has (CR 207.5).
circledMountain :: Printing.Printing
circledMountain = (Printing.ofCard CardSpec.mountainCard) {Printing.circled = Set.fromList [Color.White, Color.Green]}

circledMountainJson :: String
circledMountainJson = CommonSpec.withMembers mountainJson "\"circled\":[\"White\",\"Green\"]"

-- | A Mountain from a deck list, which names its printing, with facts no Mountain has.
printedMountain :: Printing.Printing
printedMountain = (Printing.ofCard CardSpec.mountainCard) {Printing.identity = Just (PrintingIdentity.MkPrintingIdentity (Text.pack "LEA") (Text.pack "292")), Printing.facts = Just (PrintingFacts.MkPrintingFacts Rarity.MkRare PrintingBorder.MkSilver (Just (Text.pack "boros")) (Set.fromList [PrintingMark.FlavorText, PrintingMark.Playtest]) (Set.fromList (fmap Text.pack ["LCC", "LCI"])) 5 (Just 1993) [Set.singleton (Text.pack "Douglas Shuler")] [3])}

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Printing" $ do
  -- A printing with no lights writes exactly Card's own keys, so
  -- 'CardSpec.mountainCard' is reused rather than a second synthetic Card being
  -- built here. The registry-backed round-trip over every real Printing stays in
  -- Parun.CardsSpec, which this layer sits above.
  Spec.it s "a printing with no lights writes Card's own keys" $
    CommonSpec.assertCodec
      s
      Printing.codec
      (Printing.ofCard CardSpec.mountainCard)
      (" " <> mountainJson <> " ")
  -- CR 718.1: lights sit beside the card's keys.
  Spec.it s "a printing's lights are written beside the card" $
    CommonSpec.assertCodec
      s
      Printing.codec
      litMountain
      (" " <> litMountainJson <> " ")
  -- CR 207.5: circled colours sit beside the card's keys.
  Spec.it s "a printing's circled colours are written beside the card" $
    CommonSpec.assertCodec
      s
      Printing.codec
      circledMountain
      (" " <> circledMountainJson <> " ")
  Spec.it s "a printing's chosen year is written beside the card" $
    CommonSpec.assertCodec
      s
      Printing.codec
      (Printing.ofCard CardSpec.mountainCard) {Printing.chosenYear = Just 1994}
      (CommonSpec.withMembers mountainJson "\"chosenYear\":1994")
  Spec.it s "a printing's identity and facts are written beside the card" $
    CommonSpec.assertCodec
      s
      Printing.codec
      printedMountain
      (CommonSpec.withMembers mountainJson "\"identity\":{\"set\":\"LEA\",\"number\":\"292\"},\"facts\":{\"rarity\":\"rare\",\"border\":\"silver\",\"watermark\":\"boros\",\"marks\":[\"FlavorText\",\"Playtest\"],\"originally\":[\"LCC\",\"LCI\"],\"releases\":5,\"year\":1993,\"artists\":[[\"Douglas Shuler\"]],\"illustrations\":[3]}")
