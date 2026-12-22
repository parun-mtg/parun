{-# LANGUAGE Safe #-}

module Parun.Codec.NumberGuess where

import qualified Data.Text as Text
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.NumberGuess as NumberGuess

-- | A bare object keyed by the record's field names, every one required. An
-- empty range is refused, Parun.Codec.ChosenQuality's reason.
codec :: Codec.Codec NumberGuess.NumberGuess
codec =
  let ranged guess
        | NumberGuess.least guess > NumberGuess.most guess = Left (Text.pack "NumberGuess: least must not exceed most")
        | otherwise = Right guess
   in Fields.objectWith ranged $
        NumberGuess.MkNumberGuess
          <$> Fields.required "least" Common.natural NumberGuess.least
          <*> Fields.required "most" Common.natural NumberGuess.most
          <*> Fields.required "slot" SlotName.codec NumberGuess.slot
