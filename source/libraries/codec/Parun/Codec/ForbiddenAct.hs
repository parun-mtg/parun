module Parun.Codec.ForbiddenAct where

import qualified Parun.Codec.AbilityKind as AbilityKind
import qualified Parun.Codec.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Codec.LimitedAct as LimitedAct
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ForbiddenAct as ForbiddenAct

codec :: Codec.Codec ForbiddenAct.ForbiddenAct
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "GainLife" ForbiddenAct.GainLife,
      Arm.nullary "LoseLife" ForbiddenAct.LoseLife,
      Arm.payload "MoreThanEachTurn" limit (uncurry ForbiddenAct.MoreThanEachTurn) (\x -> case x of ForbiddenAct.MoreThanEachTurn y z -> Just (y, z); _ -> Nothing),
      Arm.payload "PayToCastOrActivate" payment (uncurry ForbiddenAct.PayToCastOrActivate) (\x -> case x of ForbiddenAct.PayToCastOrActivate y z -> Just (y, z); _ -> Nothing),
      Arm.nullary "BecomeMonarch" ForbiddenAct.BecomeMonarch
    ]
  where
    limit =
      Fields.object $
        (,)
          <$> Fields.required "act" LimitedAct.codec fst
          <*> Fields.required "count" Common.natural snd
    payment =
      Fields.object $
        (,)
          <$> Fields.required "payment" ForbiddenPayment.codec fst
          <*> Fields.defaulted "whichKind" Nothing (Common.maybe AbilityKind.codec) snd

tagOf :: ForbiddenAct.ForbiddenAct -> String
tagOf x = case x of
  ForbiddenAct.GainLife -> "GainLife"
  ForbiddenAct.LoseLife -> "LoseLife"
  ForbiddenAct.MoreThanEachTurn {} -> "MoreThanEachTurn"
  ForbiddenAct.PayToCastOrActivate {} -> "PayToCastOrActivate"
  ForbiddenAct.BecomeMonarch -> "BecomeMonarch"
