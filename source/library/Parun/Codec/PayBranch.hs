{-# LANGUAGE Safe #-}

module Parun.Codec.PayBranch where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.PayBranch as PayBranch

-- | Externally tagged ('Arm.keyed'), so a branch naming no option stays its
-- bare tag and only Winter's Chill's writes @{"IfPaid": 0}@.
codec :: Codec.Codec PayBranch.PayBranch
codec =
  Arm.keyed
    tagOf
    [ Arm.optionalPayload "IfPaid" Common.natural PayBranch.IfPaid (\x -> case x of PayBranch.IfPaid option -> Just option; _ -> Nothing),
      Arm.nullary "IfNotPaid" PayBranch.IfNotPaid,
      Arm.nullary "IfNonePaid" PayBranch.IfNonePaid
    ]

tagOf :: PayBranch.PayBranch -> String
tagOf branch = case branch of
  PayBranch.IfPaid _ -> "IfPaid"
  PayBranch.IfNotPaid -> "IfNotPaid"
  PayBranch.IfNonePaid -> "IfNonePaid"
