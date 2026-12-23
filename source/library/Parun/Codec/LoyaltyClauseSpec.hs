{-# LANGUAGE Safe #-}

module Parun.Codec.LoyaltyClauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoyaltyClause as LoyaltyClause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LoyaltyClause as LoyaltyClause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoyaltyClause" $ do
  Spec.it s "Window" $
    CommonSpec.assertCodec
      s
      LoyaltyClause.codec
      LoyaltyClause.Window
      " {\"type\":\"Window\"} "
  Spec.it s "OncePerTurn" $
    CommonSpec.assertCodec
      s
      LoyaltyClause.codec
      LoyaltyClause.OncePerTurn
      " {\"type\":\"OncePerTurn\"} "
  Spec.it s "TimesEachTurn" $
    CommonSpec.assertCodec
      s
      LoyaltyClause.codec
      (LoyaltyClause.TimesEachTurn 2)
      " {\"type\":\"TimesEachTurn\",\"value\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LoyaltyClause.codec
