{-# LANGUAGE Safe #-}

module Parun.Codec.BlockPermission where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BlockPermission as BlockPermission

-- | "additional" is REQUIRED rather than defaulted to one, because a permission
-- that adds nothing is not a thing any card prints and a missing key is
-- likelier a typo. So "any number of creatures" is written as an explicit
-- NULL rather than by omitting the key. "while" is omitted when the card
-- states no gate.
codec :: Codec.Codec BlockPermission.BlockPermission
codec =
  Fields.object $
    BlockPermission.MkBlockPermission
      <$> Fields.required "affected" Affected.codec BlockPermission.affected
      <*> Fields.required "additional" (Common.maybe Quantity.codec) BlockPermission.additional
      <*> Fields.defaulted "while" Nothing (Common.maybe Condition.codec) BlockPermission.while
