{-# LANGUAGE Safe #-}

module Parun.Codec.MoveDurationSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.MoveDuration as MoveDuration
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MoveDuration" $ do
  Spec.it s "UntilPlaneswalkedAwayFrom" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilAPlayerPlaneswalks True)
      " {\"type\":\"UntilPlaneswalkedAwayFrom\"} "
  Spec.it s "UntilLeavesTheBattlefield of the source" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilLeavesTheBattlefield Nothing)
      " {\"type\":\"UntilLeavesTheBattlefield\"} "
  Spec.it s "UntilLeavesTheBattlefield of a slot" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilLeavesTheBattlefield (Just (SlotName.MkSlotName (Text.pack "anchor"))))
      " {\"type\":\"UntilLeavesTheBattlefield\",\"value\":\"anchor\"} "
  Spec.it s "UntilAnOpponentBecomesTheMonarch" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      MoveDuration.UntilAnOpponentBecomesTheMonarch
      " {\"type\":\"UntilAnOpponentBecomesTheMonarch\"} "
  Spec.it s "UntilAPlayerPlaneswalks" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilAPlayerPlaneswalks False)
      " {\"type\":\"UntilAPlayerPlaneswalks\"} "
  Spec.it s "UntilDieRolled" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilDieRolled RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.AtMost, RollTrigger.result = RolledNumber.Stated 3, RollTrigger.roll = RollKind.ToVisit, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.FinalResult, RollTrigger.nth = Nothing})
      " {\"type\":\"UntilDieRolled\",\"value\":{\"roller\":\"You\",\"comparison\":\"AtMost\",\"result\":{\"type\":\"Stated\",\"value\":3},\"roll\":\"ToVisit\"}} "
  Spec.it s "rejects a roll that is not to visit" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode MoveDuration.codec =<< Common.parse (Text.pack " {\"type\":\"UntilDieRolled\",\"value\":{\"roller\":\"You\",\"comparison\":\"AtMost\",\"result\":{\"type\":\"Stated\",\"value\":3}}} ")))
      "expected a decode failure"
