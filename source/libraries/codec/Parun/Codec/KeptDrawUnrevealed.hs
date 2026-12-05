{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.KeptDrawUnrevealed where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec KeptDrawUnrevealed.KeptDrawUnrevealed
codec = Fields.object $ do
  player <- Fields.required "player" PlayerId.codec KeptDrawUnrevealed.player
  under <- Fields.required "under" ObjectId.codec KeptDrawUnrevealed.under
  pure
    KeptDrawUnrevealed.MkKeptDrawUnrevealed
      { KeptDrawUnrevealed.player = player,
        KeptDrawUnrevealed.under = under
      }
