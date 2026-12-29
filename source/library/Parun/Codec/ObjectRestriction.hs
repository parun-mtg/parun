{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectRestriction where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.RestrictedAction as RestrictedAction
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ObjectRestriction as ObjectRestriction

-- | An object with named keys, untagged, since Parun.Types.ObjectRestriction is
-- a record. The key is "affected", CombatRestriction's word for the permanents
-- a prohibition restricts (CR 101.2), and not a requirement's "subject".
codec :: Codec.Codec ObjectRestriction.ObjectRestriction
codec =
  Fields.object $
    ObjectRestriction.MkObjectRestriction
      <$> Fields.required "action" RestrictedAction.codec ObjectRestriction.action
      <*> Fields.required "affected" Affected.codec ObjectRestriction.affected
      <*> Fields.defaulted "while" Nothing (Common.maybe Condition.codec) ObjectRestriction.while
