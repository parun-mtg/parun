{-# LANGUAGE Safe #-}

module Parun.Codec.AttackCostScope where

import qualified Control.Monad as Monad
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.AttackTargetKind as AttackTargetKind
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackTargetKind as AttackTargetKind

codec :: Codec.Codec AttackCostScope.AttackCostScope
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Protecting" kinds AttackCostScope.Protecting (\x -> case x of AttackCostScope.Protecting y -> Just y; _ -> Nothing),
      Arm.nullary "EveryAttack" AttackCostScope.EveryAttack
    ]

tagOf :: AttackCostScope.AttackCostScope -> String
tagOf x = case x of
  AttackCostScope.Protecting {} -> "Protecting"
  AttackCostScope.EveryAttack -> "EveryAttack"

-- | Unprinted: a battle among the kinds, or none. Both are refused, and
-- Parun.Codec.AttackCostSpec proves the refusals.
kinds :: Codec.Codec (Set.Set AttackTargetKind.AttackTargetKind)
kinds =
  let c = Common.set AttackTargetKind.codec
   in c {Codec.decode = Codec.decode c Monad.>=> kindsArePrinted}

kindsArePrinted :: Set.Set AttackTargetKind.AttackTargetKind -> Either Text.Text (Set.Set AttackTargetKind.AttackTargetKind)
kindsArePrinted x
  | Set.null x = Left (Text.pack "AttackCostScope: protecting no kind is unprinted and not supported")
  | Set.member AttackTargetKind.OfBattle x = Left (Text.pack "AttackCostScope: protecting a battle is unprinted and not supported")
  | otherwise = Right x
