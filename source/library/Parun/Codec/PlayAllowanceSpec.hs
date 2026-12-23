{-# LANGUAGE Safe #-}

module Parun.Codec.PlayAllowanceSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayAllowance as PlayAllowance
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.PlayAllowance as PlayAllowance

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayAllowance" $ do
  Spec.it s "March of Reckless Joy's two plays" $
    CommonSpec.assertCodec
      s
      PlayAllowance.codec
      (PlayAllowance.Plays 2)
      " {\"type\":\"Plays\",\"value\":2} "
  Spec.it s "Aminatou's Augury's each nonland card type" $
    CommonSpec.assertCodec
      s
      PlayAllowance.codec
      (PlayAllowance.EachCardTypeBut (Set.fromList [CardType.Creature, CardType.Land]))
      " {\"type\":\"EachCardTypeBut\",\"value\":[\"Creature\",\"Land\"]} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlayAllowance.codec
