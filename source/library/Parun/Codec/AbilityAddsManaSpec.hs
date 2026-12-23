{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityAddsManaSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityAddsMana as AbilityAddsMana
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AbilityAddsMana" $ do
  -- Caged Sun's payload: you, a land's ability, mana of the chosen color.
  Spec.it s "MkAbilityAddsMana, every key" $
    CommonSpec.assertCodec
      s
      AbilityAddsMana.codec
      ( AbilityAddsMana.MkAbilityAddsMana
          { AbilityAddsMana.player = PlayerRelation.You,
            AbilityAddsMana.source = Filter.HasCardType CardType.Land,
            AbilityAddsMana.mana = ManaSpecification.ChosenColor
          }
      )
      " {\"player\":\"You\",\"source\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"mana\":{\"type\":\"ChosenColor\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AbilityAddsMana.codec
