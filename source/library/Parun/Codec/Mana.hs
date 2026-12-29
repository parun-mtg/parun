{-# LANGUAGE Safe #-}

module Parun.Codec.Mana where

import qualified Parun.Codec.ManaUnit as ManaUnit
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.Mana as Mana

-- | A JSON ARRAY of units, neither 'Common.multiset' nor 'Common.set': the
-- units are not fungible (CR 106.4), and a pool can hold two indistinguishable
-- ones. The order on the wire carries no meaning.
codec :: Codec.Codec Mana.Mana
codec = Common.wrapper (Common.list ManaUnit.codec) Mana.MkMana Mana.unwrap
