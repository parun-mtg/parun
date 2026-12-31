{-# LANGUAGE Safe #-}

module Parun.Codec.ForbiddenActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ForbiddenAct as ForbiddenAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.ForbiddenCausing as ForbiddenCausing
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ForbiddenAct" $ do
  Spec.it s "BecomeDaytime" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.BecomeDaytime Daytime.Night) " {\"type\":\"BecomeDaytime\",\"value\":\"Night\"} "
  Spec.it s "CommitCrime" $
    CommonSpec.assertCodec
      s
      ForbiddenAct.codec
      ForbiddenAct.CommitCrime
      " {\"type\":\"CommitCrime\"} "
  Spec.it s "CastForAlternativeCost" $
    CommonSpec.assertCodec
      s
      ForbiddenAct.codec
      ForbiddenAct.CastForAlternativeCost
      " {\"type\":\"CastForAlternativeCost\"} "
  Spec.it s "GainLife" $
    CommonSpec.assertCodec s ForbiddenAct.codec ForbiddenAct.GainLife " {\"type\":\"GainLife\"} "
  Spec.it s "LoseLife" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.LoseLife Nothing) " {\"type\":\"LoseLife\",\"value\":{}} "
  Spec.it s "LoseLife for one cause" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.LoseLife (Just LifeLossCause.ByDamage)) " {\"type\":\"LoseLife\",\"value\":{\"whichCause\":\"ByDamage\"}} "
  Spec.it s "MoreThanEachTurn" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.MoreThanEachTurn LimitedAct.Venture 1) " {\"type\":\"MoreThanEachTurn\",\"value\":{\"act\":\"Venture\",\"count\":1}} "
  Spec.it s "PayToCastOrActivate" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife (Just AbilityKind.NonManaAbility)) " {\"type\":\"PayToCastOrActivate\",\"value\":{\"payment\":{\"type\":\"PayingLife\"},\"whichKind\":\"NonManaAbility\"}} "
  Spec.it s "PayToCastOrActivate for every kind" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife Nothing) " {\"type\":\"PayToCastOrActivate\",\"value\":{\"payment\":{\"type\":\"PayingLife\"}}} "
  Spec.it s "BecomeMonarch" $
    CommonSpec.assertCodec s ForbiddenAct.codec ForbiddenAct.BecomeMonarch " {\"type\":\"BecomeMonarch\"} "
  Spec.it s "CausedTo" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.CausedTo (ForbiddenCausing.MkForbiddenCausing CausedAct.Discard (PlayerScope.Related PlayerRelation.Opponent) Nothing (Filter.And []))) " {\"type\":\"CausedTo\",\"value\":{\"act\":\"Discard\",\"cause\":{\"type\":\"Opponent\"}}} "
  Spec.it s "BlockWithMoreThan" $
    CommonSpec.assertCodec s ForbiddenAct.codec (ForbiddenAct.BlockWithMoreThan 1) " {\"type\":\"BlockWithMoreThan\",\"value\":1} "
