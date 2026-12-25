{-# LANGUAGE Safe #-}

module Parun.Codec.WhenSpentSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.WhenSpent as WhenSpent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.WhenSpent as WhenSpent

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.WhenSpent" $ do
  Spec.it s "a filter and the name of the ability it arms" $
    CommonSpec.assertCodec
      s
      WhenSpent.codec
      WhenSpent.MkWhenSpent
        { WhenSpent.casts = Filter.HasCardType CardType.Instant,
          WhenSpent.activations = False,
          WhenSpent.spender = PlayerRelation.AnyPlayer,
          WhenSpent.ability = AbilityName.MkAbilityName (Text.pack "copy"),
          WhenSpent.duration = Nothing
        }
      " {\"casts\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"ability\":\"copy\"} "
  Spec.it s "Sunken Palace's: activations too, by its controller" $
    CommonSpec.assertCodec
      s
      WhenSpent.codec
      WhenSpent.MkWhenSpent
        { WhenSpent.casts = Filter.And [],
          WhenSpent.activations = True,
          WhenSpent.spender = PlayerRelation.You,
          WhenSpent.ability = AbilityName.MkAbilityName (Text.pack "copy"),
          WhenSpent.duration = Nothing
        }
      " {\"casts\":{\"type\":\"And\",\"value\":[]},\"activations\":true,\"spender\":\"You\",\"ability\":\"copy\"} "
  Spec.it s "a stated duration" $
    CommonSpec.assertCodec
      s
      WhenSpent.codec
      WhenSpent.MkWhenSpent
        { WhenSpent.casts = Filter.HasCardType CardType.Instant,
          WhenSpent.activations = False,
          WhenSpent.spender = PlayerRelation.AnyPlayer,
          WhenSpent.ability = AbilityName.MkAbilityName (Text.pack "copy"),
          WhenSpent.duration = Just Duration.UntilEndOfTurn
        }
      " {\"casts\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"ability\":\"copy\",\"duration\":{\"type\":\"UntilEndOfTurn\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s WhenSpent.codec
