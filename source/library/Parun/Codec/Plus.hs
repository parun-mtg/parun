{-# LANGUAGE Safe #-}

module Parun.Codec.Plus where

import qualified Data.Typeable as Typeable
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Plus as Plus

-- | The quantity codec is a PARAMETER, since neither module may name the other:
-- Parun.Codec.Quantity passes its own in.
codec :: (Typeable.Typeable quantity) => Codec.Codec quantity -> Codec.Codec (Plus.Plus quantity)
codec quantityCodec =
  Fields.object $
    Plus.MkPlus
      <$> Fields.required "left" quantityCodec Plus.left
      <*> Fields.required "right" quantityCodec Plus.right
