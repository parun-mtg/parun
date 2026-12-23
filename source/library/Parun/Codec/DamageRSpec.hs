{-# LANGUAGE Safe #-}

module Parun.Codec.DamageRSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.DamageR as DamageR
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamageR" $ do
  -- CR 615.1: Fog prevents all combat damage.
  Spec.it s "MkDamageR" $
    CommonSpec.assertCodec
      s
      (DamageR.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      ( DamageR.MkDamageR
          { DamageR.matching =
              DamagePattern.MkDamagePattern
                { DamagePattern.whichKind = Just DamageKind.Combat,
                  DamagePattern.whatSource = Filter.And [],
                  DamagePattern.whatRecipient = Nothing,
                  DamagePattern.whoRecipient = Nothing,
                  DamagePattern.whichRecipient = Nothing,
                  DamagePattern.whichSource = Nothing,
                  DamagePattern.boundRecipient = Nothing,
                  DamagePattern.whatAmount = Nothing
                },
            DamageR.rewrite = DamageRewrite.PreventAll,
            DamageR.riders = Seq.empty,
            DamageR.optional = False,
            DamageR.eachSource = False
          }
      )
      " {\"matching\":{\"whichKind\":\"Combat\"},\"rewrite\":{\"type\":\"PreventAll\"}} "
  -- CR 615.1a: Battletide Alchemist's "you may prevent", and Nine Lives' "if a
  -- source would deal damage".
  Spec.it s "optional, and once for each source" $
    CommonSpec.assertCodec
      s
      (DamageR.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      ( DamageR.MkDamageR
          { DamageR.matching =
              DamagePattern.MkDamagePattern
                { DamagePattern.whichKind = Just DamageKind.Combat,
                  DamagePattern.whatSource = Filter.And [],
                  DamagePattern.whatRecipient = Nothing,
                  DamagePattern.whoRecipient = Nothing,
                  DamagePattern.whichRecipient = Nothing,
                  DamagePattern.whichSource = Nothing,
                  DamagePattern.boundRecipient = Nothing,
                  DamagePattern.whatAmount = Nothing
                },
            DamageR.rewrite = DamageRewrite.PreventAll,
            DamageR.riders = Seq.empty,
            DamageR.optional = True,
            DamageR.eachSource = True
          }
      )
      " {\"matching\":{\"whichKind\":\"Combat\"},\"optional\":true,\"eachSource\":true,\"rewrite\":{\"type\":\"PreventAll\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (DamageR.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
