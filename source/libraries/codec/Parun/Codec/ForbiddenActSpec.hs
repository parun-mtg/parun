module Parun.Codec.ForbiddenActSpec where

import qualified Parun.Codec.ForbiddenAct as ForbiddenAct
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Types.LimitedAct as LimitedAct

spec :: (Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ForbiddenAct" $ do
  Spec.it s "GainLife" $
    Common.assertCodec s ForbiddenAct.codec ForbiddenAct.GainLife " {\"type\":\"GainLife\"} "
  Spec.it s "LoseLife" $
    Common.assertCodec s ForbiddenAct.codec ForbiddenAct.LoseLife " {\"type\":\"LoseLife\"} "
  Spec.it s "MoreThanEachTurn" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.MoreThanEachTurn LimitedAct.Venture 1) " {\"type\":\"MoreThanEachTurn\",\"value\":{\"act\":\"Venture\",\"count\":1}} "
  Spec.it s "PayToCastOrActivate" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife (Just AbilityKind.NonManaAbility)) " {\"type\":\"PayToCastOrActivate\",\"value\":{\"payment\":{\"type\":\"PayingLife\"},\"whichKind\":\"NonManaAbility\"}} "
  Spec.it s "PayToCastOrActivate for every kind" $
    Common.assertCodec s ForbiddenAct.codec (ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife Nothing) " {\"type\":\"PayToCastOrActivate\",\"value\":{\"payment\":{\"type\":\"PayingLife\"}}} "
  Spec.it s "BecomeMonarch" $
    Common.assertCodec s ForbiddenAct.codec ForbiddenAct.BecomeMonarch " {\"type\":\"BecomeMonarch\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s ForbiddenAct.codec
