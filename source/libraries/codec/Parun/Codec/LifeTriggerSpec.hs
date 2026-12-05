{-# LANGUAGE Safe #-}

module Parun.Codec.LifeTriggerSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeTrigger as LifeTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeTrigger" $ do
  -- Vengeful Warchief.
  Spec.it s "FirstTimeEachTurn writes its key" $
    Common.assertCodec
      s
      LifeTrigger.codec
      (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.FirstTimeEachTurn Nothing Nothing)
      " {\"direction\":\"Lost\",\"player\":\"You\",\"frequency\":\"FirstTimeEachTurn\"} "
  -- Exquisite Blood: every loss, on any turn, once each, so no defaulted key.
  Spec.it s "the defaults write no key" $
    Common.assertCodec
      s
      LifeTrigger.codec
      (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.Opponent (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing)
      " {\"direction\":\"Lost\",\"player\":\"Opponent\"} "
  -- Synthetic Communal Vigil's "one or more players gain life".
  Spec.it s "OneOrMore writes its key" $
    Common.assertCodec
      s
      LifeTrigger.codec
      (LifeTrigger.MkLifeTrigger LifeDirection.Gained PlayerRelation.AnyPlayer (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.OneOrMore TriggerFrequency.EveryTime Nothing Nothing)
      " {\"direction\":\"Gained\",\"player\":\"AnyPlayer\",\"batching\":\"OneOrMore\"} "
  -- Ob Nixilis, Captive Kingpin's "one or more opponents each lose exactly 1 life".
  Spec.it s "an exact amount writes its key" $
    Common.assertCodec
      s
      LifeTrigger.codec
      (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.Opponent (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.OneOrMore TriggerFrequency.EveryTime (Just 1) Nothing)
      " {\"direction\":\"Lost\",\"player\":\"Opponent\",\"batching\":\"OneOrMore\",\"exactly\":1} "
  -- Font of Agonies' "whenever you pay life".
  Spec.it s "a cause writes its key" $
    Common.assertCodec
      s
      LifeTrigger.codec
      (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing (Just LifeLossCause.ByPayment))
      " {\"direction\":\"Lost\",\"player\":\"You\",\"whichCause\":\"ByPayment\"} "
  Spec.it s "rejects a cause other than ByPayment" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode LifeTrigger.codec =<< Common.parse (Text.pack "{\"direction\":\"Lost\",\"player\":\"You\",\"whichCause\":\"ByDamage\"}")))
      "expected a decode failure"
  Spec.it s "rejects a cause on a gain" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode LifeTrigger.codec =<< Common.parse (Text.pack "{\"direction\":\"Gained\",\"player\":\"You\",\"whichCause\":\"ByPayment\"}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ Common.assertHasSchema s LifeTrigger.codec
