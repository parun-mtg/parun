{-# LANGUAGE Safe #-}

module Parun.Codec.CantBlockCreatures where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures

-- | Parun.Codec.CantBeBlockedBy's shape, with "attackers" in place of
-- "blockers".
codec :: Codec.Codec CantBlockCreatures.CantBlockCreatures
codec =
  Fields.object $
    CantBlockCreatures.MkCantBlockCreatures
      <$> Fields.required "affected" Affected.codec CantBlockCreatures.affected
      <*> Fields.required "attackers" (Filter.codec Keyword.codec) CantBlockCreatures.attackers
      <*> Fields.defaulted "unless" Nothing (Common.maybe Condition.codec) CantBlockCreatures.unless
      <*> Fields.defaulted "name" Nothing (Common.maybe AbilityName.codec) CantBlockCreatures.name
