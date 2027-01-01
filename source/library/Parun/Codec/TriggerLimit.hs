{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerLimit where

import qualified Data.Maybe as Maybe
import qualified Parun.Codec.SpentOn as SpentOn
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.SpentOn as SpentOn.Type
import qualified Parun.Types.TriggerLimit as TriggerLimit

-- | PerTurn's spender is ELIDED when it is the printed "This ability
-- triggers only once each turn" (SpentOn.Triggering 1), so only another
-- count and CR 603.2h's "Do this only once each turn" write a value.
codec :: Codec.Codec TriggerLimit.TriggerLimit
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Unlimited" TriggerLimit.Unlimited,
      Arm.optionalPayload
        "PerTurn"
        SpentOn.codec
        (TriggerLimit.PerTurn . Maybe.fromMaybe (SpentOn.Type.Triggering 1))
        ( \x -> case x of
            TriggerLimit.PerTurn spender -> Just (if spender == SpentOn.Type.Triggering 1 then Nothing else Just spender)
            _ -> Nothing
        ),
      Arm.nullary "OncePerGame" TriggerLimit.OncePerGame,
      Arm.nullary "SharedByBearers" TriggerLimit.SharedByBearers
    ]

tagOf :: TriggerLimit.TriggerLimit -> String
tagOf x = case x of
  TriggerLimit.Unlimited -> "Unlimited"
  TriggerLimit.PerTurn {} -> "PerTurn"
  TriggerLimit.OncePerGame -> "OncePerGame"
  TriggerLimit.SharedByBearers -> "SharedByBearers"
