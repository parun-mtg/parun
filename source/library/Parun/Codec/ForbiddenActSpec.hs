{-# LANGUAGE Safe #-}

module Parun.Codec.ForbiddenActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ForbiddenAct as ForbiddenAct
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.CausedAct as CausedAct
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
  Spec.it s "GainLife" $
    Common.assertCodec s ForbiddenAct.codec ForbiddenAct.GainLife " {\"type\":\"GainLife\"} "
  Spec.it s "LoseLife" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.LoseLife Nothing) " {\"type\":\"LoseLife\",\"value\":{}} "
  Spec.it s "LoseLife for one cause" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.LoseLife (Just LifeLossCause.ByDamage)) " {\"type\":\"LoseLife\",\"value\":{\"whichCause\":\"ByDamage\"}} "
  Spec.it s "MoreThanEachTurn" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.MoreThanEachTurn LimitedAct.Venture 1) " {\"type\":\"MoreThanEachTurn\",\"value\":{\"act\":\"Venture\",\"count\":1}} "
  Spec.it s "PayToCastOrActivate" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife (Just AbilityKind.NonManaAbility)) " {\"type\":\"PayToCastOrActivate\",\"value\":{\"payment\":{\"type\":\"PayingLife\"},\"whichKind\":\"NonManaAbility\"}} "
  Spec.it s "PayToCastOrActivate for every kind" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife Nothing) " {\"type\":\"PayToCastOrActivate\",\"value\":{\"payment\":{\"type\":\"PayingLife\"}}} "
  Spec.it s "BecomeMonarch" $
    Common.assertCodec s ForbiddenAct.codec ForbiddenAct.BecomeMonarch " {\"type\":\"BecomeMonarch\"} "
  Spec.it s "CausedTo" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.CausedTo (ForbiddenCausing.MkForbiddenCausing CausedAct.Discard (PlayerScope.Related PlayerRelation.Opponent) Nothing (Filter.And []))) " {\"type\":\"CausedTo\",\"value\":{\"act\":\"Discard\",\"cause\":{\"type\":\"Opponent\"}}} "
  Spec.it s "BlockWithMoreThan" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.BlockWithMoreThan 1) " {\"type\":\"BlockWithMoreThan\",\"value\":1} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s ForbiddenAct.codec
