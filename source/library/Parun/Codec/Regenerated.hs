{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Regenerated where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Regenerated as Regenerated

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec Regenerated.Regenerated
codec = Fields.object $ do
  permanent <- Fields.required "permanent" ObjectId.codec Regenerated.permanent
  resolution <- Fields.defaulted "resolution" Nothing (Common.maybe ObjectId.codec) Regenerated.resolution
  pure
    Regenerated.MkRegenerated
      { Regenerated.permanent = permanent,
        Regenerated.resolution = resolution
      }
