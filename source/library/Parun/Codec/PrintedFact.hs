{-# LANGUAGE Safe #-}

module Parun.Codec.PrintedFact where

import qualified Parun.Codec.PrintingBorder as PrintingBorder
import qualified Parun.Codec.PrintingMark as PrintingMark
import qualified Parun.Codec.Rarity as Rarity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.PrintedFact as PrintedFact

codec :: Codec.Codec PrintedFact.PrintedFact
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "InSet" Common.text PrintedFact.InSet (\x -> case x of PrintedFact.InSet y -> Just y; _ -> Nothing),
      Arm.payload "OriginallyIn" Common.text PrintedFact.OriginallyIn (\x -> case x of PrintedFact.OriginallyIn y -> Just y; _ -> Nothing),
      Arm.payload "AtRarity" Rarity.codec PrintedFact.AtRarity (\x -> case x of PrintedFact.AtRarity y -> Just y; _ -> Nothing),
      Arm.payload "Bordered" PrintingBorder.codec PrintedFact.Bordered (\x -> case x of PrintedFact.Bordered y -> Just y; _ -> Nothing),
      Arm.payload "Marked" PrintingMark.codec PrintedFact.Marked (\x -> case x of PrintedFact.Marked y -> Just y; _ -> Nothing),
      Arm.optionalPayload "Watermarked" Common.text PrintedFact.Watermarked (\x -> case x of PrintedFact.Watermarked y -> Just y; _ -> Nothing),
      Arm.payload "ByArtist" Common.text PrintedFact.ByArtist (\x -> case x of PrintedFact.ByArtist y -> Just y; _ -> Nothing),
      Arm.nullary "Landscape" PrintedFact.Landscape
    ]

tagOf :: PrintedFact.PrintedFact -> String
tagOf x = case x of
  PrintedFact.InSet {} -> "InSet"
  PrintedFact.OriginallyIn {} -> "OriginallyIn"
  PrintedFact.AtRarity {} -> "AtRarity"
  PrintedFact.Bordered {} -> "Bordered"
  PrintedFact.Marked {} -> "Marked"
  PrintedFact.Watermarked {} -> "Watermarked"
  PrintedFact.ByArtist {} -> "ByArtist"
  PrintedFact.Landscape -> "Landscape"
