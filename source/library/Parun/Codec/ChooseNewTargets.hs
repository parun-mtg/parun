{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseNewTargets where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The stack objects are required; `chooser` defaults to the resolving
-- controller (Redirect's "you").
codec :: Codec.Codec ChooseNewTargets.ChooseNewTargets
codec = Fields.object $ do
  objects <- Fields.required "objects" ObjectRef.codec ChooseNewTargets.objects
  chooser <- Fields.defaulted "chooser" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec ChooseNewTargets.chooser
  pure
    ChooseNewTargets.MkChooseNewTargets
      { ChooseNewTargets.objects = objects,
        ChooseNewTargets.chooser = chooser
      }
