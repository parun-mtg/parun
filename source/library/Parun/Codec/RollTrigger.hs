{-# LANGUAGE Safe #-}

module Parun.Codec.RollTrigger where

import qualified Data.Text as Text
import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.RollKind as RollKind
import qualified Parun.Codec.RollReading as RollReading
import qualified Parun.Codec.RolledNumber as RolledNumber
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Comparison as Comparison.Type
import qualified Parun.Types.RollKind as RollKind.Type
import qualified Parun.Types.RollReading as RollReading.Type
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber.Type

-- | A bare object keyed by the record's field names. The comparison defaults to
-- exactly ("a 6"), the kind to any roll, and the reading to the result.
--
-- Unprinted: a natural result read off a roll to visit, and a die's highest
-- number compared other than exactly with the natural result. Each is refused,
-- and Parun.Codec.RollTriggerSpec's "rejects a natural roll to visit" and
-- "rejects a highest result that is not natural" prove the refusals.
codec :: Codec.Codec RollTrigger.RollTrigger
codec =
  Fields.objectWith printed $
    RollTrigger.MkRollTrigger
      <$> Fields.required "roller" PlayerRelation.codec RollTrigger.roller
      <*> Fields.defaulted "comparison" Comparison.Type.Exactly Comparison.codec RollTrigger.comparison
      <*> Fields.required "result" RolledNumber.codec RollTrigger.result
      <*> Fields.defaulted "roll" RollKind.Type.AnyRoll RollKind.codec RollTrigger.roll
      <*> Fields.defaulted "sides" Nothing (Common.maybe Common.natural) RollTrigger.sides
      <*> Fields.defaulted "reading" RollReading.Type.FinalResult RollReading.codec RollTrigger.reading

printed :: RollTrigger.RollTrigger -> Either Text.Text RollTrigger.RollTrigger
printed watched
  | RollTrigger.roll watched == RollKind.Type.ToVisit && RollTrigger.reading watched == RollReading.Type.NaturalResult = Left (Text.pack "RollTrigger: a natural result of a roll to visit is unprinted and not supported")
  | RollTrigger.result watched == RolledNumber.Type.Highest && (RollTrigger.reading watched /= RollReading.Type.NaturalResult || RollTrigger.comparison watched /= Comparison.Type.Exactly) = Left (Text.pack "RollTrigger: a die's highest number compared other than exactly with the natural result is unprinted and not supported")
  | otherwise = Right watched
