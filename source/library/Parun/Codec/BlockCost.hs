{-# LANGUAGE Safe #-}

module Parun.Codec.BlockCost where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PairwiseFrame as PairwiseFrame
import qualified Parun.Codec.PerCreature as PerCreature
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.PairwiseFrame as PairwiseFrame.Type

-- | "subject" is the creatures the effect is ABOUT, as in
-- Parun.Codec.AttackCost. "perBlocker" is one blocker's share, not the card's
-- whole cost: a "for each" would repeat it per taxed blocker before CR 509.1d
-- totals the declaration.
--
-- No "scope" key, unlike AttackCost: CR 509.1d totals over the chosen creatures.
-- "attackers" is absent for a cost on every block, and "while" for an ungated
-- one.
codec :: Codec.Codec BlockCost.BlockCost
codec =
  Fields.object $
    BlockCost.MkBlockCost
      <$> Fields.required "subject" Affected.codec BlockCost.subject
      <*> Fields.required "perBlocker" PerCreature.codec BlockCost.perBlocker
      <*> Fields.defaulted "attackers" Nothing (Common.maybe (Filter.codec Keyword.codec)) BlockCost.attackers
      <*> Fields.defaulted "frame" PairwiseFrame.Type.Counterpart PairwiseFrame.codec BlockCost.frame
      <*> Fields.defaulted "while" Nothing (Common.maybe Condition.codec) BlockCost.while
