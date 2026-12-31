{-# LANGUAGE Safe #-}

module Parun.Codec.RollTriggerSpec where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollTrigger as RollTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollTrigger" $ do
  -- CR 706.1a: Chicken a la King.
  Spec.it s "a die of so many sides, whoever rolls it" $
    CommonSpec.assertCodec
      s
      RollTrigger.codec
      (RollTrigger.MkRollTrigger PlayerRelation.AnyPlayer Comparison.Exactly (RolledNumber.Stated 6) RollKind.AnyRoll (Just 8) RollReading.FinalResult Nothing)
      " {\"roller\":\"AnyPlayer\",\"result\":{\"type\":\"Stated\",\"value\":6},\"sides\":8} "
  -- Night Shift of the Living Dead's "whenever you roll a 6": the default kind
  -- is left out.
  Spec.it s "omits any roll" $
    CommonSpec.assertCodec
      s
      RollTrigger.codec
      (RollTrigger.MkRollTrigger PlayerRelation.You Comparison.Exactly (RolledNumber.Stated 6) RollKind.AnyRoll Nothing RollReading.FinalResult Nothing)
      " {\"roller\":\"You\",\"result\":{\"type\":\"Stated\",\"value\":6}} "
  -- Mr. House, President and CEO's "whenever you roll a 4 or higher".
  Spec.it s "writes a comparison" $
    CommonSpec.assertCodec
      s
      RollTrigger.codec
      (RollTrigger.MkRollTrigger PlayerRelation.You Comparison.AtLeast (RolledNumber.Stated 4) RollKind.AnyRoll Nothing RollReading.FinalResult Nothing)
      " {\"roller\":\"You\",\"comparison\":\"AtLeast\",\"result\":{\"type\":\"Stated\",\"value\":4}} "
  -- "Lifetime" Pass Holder's roll to visit.
  Spec.it s "writes a roll to visit" $
    CommonSpec.assertCodec
      s
      RollTrigger.codec
      (RollTrigger.MkRollTrigger PlayerRelation.You Comparison.Exactly (RolledNumber.Stated 6) RollKind.ToVisit Nothing RollReading.FinalResult Nothing)
      " {\"roller\":\"You\",\"result\":{\"type\":\"Stated\",\"value\":6},\"roll\":\"ToVisit\"} "
  -- Resolute Veggiesaur's "whenever you roll your third die each turn".
  Spec.it s "writes a place in the turn" $
    CommonSpec.assertCodec
      s
      RollTrigger.codec
      (RollTrigger.MkRollTrigger PlayerRelation.You Comparison.Exactly RolledNumber.Unread RollKind.AnyRoll Nothing RollReading.FinalResult (Just 3))
      " {\"roller\":\"You\",\"result\":{\"type\":\"Unread\"},\"nth\":3} "
  Spec.it s "rejects an unread result that is compared" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode RollTrigger.codec =<< Common.parse (Text.pack "{\"roller\":\"You\",\"comparison\":\"AtLeast\",\"result\":{\"type\":\"Unread\"}}")))
      "expected a decode failure"
  Spec.it s "rejects a place in the turn for a natural result" $
    Spec.assertBool
      s
      (Foldable.all (\rest -> Either.isLeft (Codec.decode RollTrigger.codec =<< Common.parse (Text.pack ("{\"roller\":\"You\",\"result\":{\"type\":\"Stated\",\"value\":6},\"nth\":3," <> rest <> "}")))) ["\"reading\":\"NaturalResult\"", "\"roll\":\"ToVisit\""])
      "expected a decode failure"
  -- Critical Hit's "when you roll a natural 20".
  Spec.it s "writes a natural result" $
    CommonSpec.assertCodec
      s
      RollTrigger.codec
      (RollTrigger.MkRollTrigger PlayerRelation.You Comparison.Exactly (RolledNumber.Stated 20) RollKind.AnyRoll Nothing RollReading.NaturalResult Nothing)
      " {\"roller\":\"You\",\"result\":{\"type\":\"Stated\",\"value\":20},\"reading\":\"NaturalResult\"} "
  -- Netherese Puzzle-Ward's "whenever you roll a die's highest natural result".
  Spec.it s "writes a die's highest number" $
    CommonSpec.assertCodec
      s
      RollTrigger.codec
      (RollTrigger.MkRollTrigger PlayerRelation.You Comparison.Exactly RolledNumber.Highest RollKind.AnyRoll Nothing RollReading.NaturalResult Nothing)
      " {\"roller\":\"You\",\"result\":{\"type\":\"Highest\"},\"reading\":\"NaturalResult\"} "
  Spec.it s "rejects a highest result that is not natural" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode RollTrigger.codec =<< Common.parse (Text.pack "{\"roller\":\"You\",\"result\":{\"type\":\"Highest\"}}")))
      "expected a decode failure"
  Spec.it s "rejects a natural roll to visit" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode RollTrigger.codec =<< Common.parse (Text.pack "{\"roller\":\"You\",\"result\":{\"type\":\"Stated\",\"value\":6},\"roll\":\"ToVisit\",\"reading\":\"NaturalResult\"}")))
      "expected a decode failure"
