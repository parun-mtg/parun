{-# LANGUAGE Safe #-}

module Parun.Codec.DiceReading where

import qualified Parun.Codec.NumberClass as NumberClass
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.NumberClass as NumberClass.Type

codec :: Codec.Codec DiceReading.DiceReading
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "ChooseOne" DiceReading.ChooseOne,
      Arm.nullary "Total" DiceReading.Total,
      Arm.nullary "Both" DiceReading.Both,
      Arm.nullary "Different" DiceReading.Different,
      Arm.payload "Matching" matching (uncurry DiceReading.Matching) (\x -> case x of DiceReading.Matching y z -> Just (y, z); _ -> Nothing)
    ]

-- | Keyed by the Parun.Types.RollDie slot each class is counted into.
matching :: Codec.Codec (NumberClass.Type.NumberClass, Maybe NumberClass.Type.NumberClass)
matching = Fields.object ((,) <$> Fields.required "slot" NumberClass.codec fst <*> Fields.defaulted "other" Nothing (Common.maybe NumberClass.codec) snd)

tagOf :: DiceReading.DiceReading -> String
tagOf x = case x of
  DiceReading.ChooseOne {} -> "ChooseOne"
  DiceReading.Total {} -> "Total"
  DiceReading.Both {} -> "Both"
  DiceReading.Different {} -> "Different"
  DiceReading.Matching {} -> "Matching"
