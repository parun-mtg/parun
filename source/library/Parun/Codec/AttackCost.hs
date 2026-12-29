{-# LANGUAGE Safe #-}

module Parun.Codec.AttackCost where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.AttackCostScope as AttackCostScope
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.PerCreature as PerCreature
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackCost as AttackCost

-- | "subject" is the creatures the effect is ABOUT, as in
-- Parun.Codec.AttackRequirement. "perAttacker" is one attacker's share, not
-- the card's whole cost (CR 508.1h).
--
-- "scope" is Fields.required and not defaulted: a defaulted key would let a
-- card transcribed a clause short play as a Ghostly Prison, weaker than
-- printed. "while" is absent for an ungated cost.
codec :: Codec.Codec AttackCost.AttackCost
codec =
  Fields.object $
    AttackCost.MkAttackCost
      <$> Fields.required "subject" Affected.codec AttackCost.subject
      <*> Fields.required "perAttacker" PerCreature.codec AttackCost.perAttacker
      <*> Fields.required "scope" AttackCostScope.codec AttackCost.scope
      <*> Fields.defaulted "while" Nothing (Common.maybe Condition.codec) AttackCost.while
