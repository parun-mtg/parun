{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCost where

import qualified Parun.Codec.ManaSymbol as ManaSymbol
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ManaCost as ManaCost

-- | 'Common.wrapper', not 'Common.scalar', whose bare 'Schema.Schema' cannot
-- express a schema built from another codec's. Named, with its own $defs entry,
-- because a card author sees 'ManaCost' in the schema; 'ManaSymbol''s entry
-- documents the ELEMENT and this one the COLLECTION.
codec :: Codec.Codec ManaCost.ManaCost
codec =
  Common.wrapper
    (Common.list ManaSymbol.codec)
    ManaCost.MkManaCost
    ManaCost.unwrap
