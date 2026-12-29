{-# LANGUAGE Safe #-}

module Parun.Codec.Reinforce where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Reinforce as Reinforce

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header. An
-- absent amount is "Reinforce X".
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Reinforce.Reinforce keyword)
codec keywordCodec =
  Fields.object $
    Reinforce.MkReinforce
      <$> Fields.optional "amount" Common.natural Reinforce.amount
      <*> Fields.required "cost" (Cost.codec keywordCodec) Reinforce.cost
