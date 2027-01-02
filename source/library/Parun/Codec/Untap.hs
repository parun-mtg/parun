{-# LANGUAGE Safe #-}

module Parun.Codec.Untap where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Untap as Untap

-- | An untap whose untapper is named. One naming nobody is refused here:
-- Parun.Codec.Effect writes it as its bare ObjectRef.
codec :: Codec.Codec Untap.Untap
codec =
  Fields.objectWith (\x -> if Maybe.isNothing (Untap.untapper x) then Left (Text.pack "UntapBy: no untapper; write an Untap") else Right x) $
    Untap.MkUntap
      <$> Fields.required "ref" ObjectRef.codec Untap.ref
      <*> Fields.defaulted "untapper" Nothing (Common.maybe PlayerRef.codec) Untap.untapper
