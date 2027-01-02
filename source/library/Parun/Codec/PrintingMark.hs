{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingMark where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.PrintingMark as PrintingMark

codec :: Codec.Codec PrintingMark.PrintingMark
codec = Arm.enum

-- | A printing's marks as data/printings.json writes them, a letter each: the
-- file is the largest the web client downloads.
letters :: Codec.Codec (Set.Set PrintingMark.PrintingMark)
letters =
  Codec.MkCodec
    { Codec.encode = Codec.encode Common.text . Text.pack . fmap letter . Set.toAscList,
      Codec.decode = \value -> do
        text <- Codec.decode Common.text value
        fmap Set.fromList (traverse marked (Text.unpack text)),
      Codec.schema = Codec.schema Common.text
    }

-- | The mark a letter stands for.
marked :: Char -> Either Text.Text PrintingMark.PrintingMark
marked c = maybe (Left (Text.pack ("unknown printing mark " <> show c))) Right (Foldable.find ((== c) . letter) [minBound .. maxBound])

letter :: PrintingMark.PrintingMark -> Char
letter mark = case mark of
  PrintingMark.FlavorText -> 'f'
  PrintingMark.ReminderText -> 'r'
  PrintingMark.RetroFrame -> 'o'
  PrintingMark.BoosterFun -> 'b'
  PrintingMark.Playtest -> 'p'
  PrintingMark.ForeignLanguage -> 'l'
  PrintingMark.Acorn -> 'a'
