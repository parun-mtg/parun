{-# LANGUAGE Safe #-}

module Parun.Codec.Vote where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.VoteChoices as VoteChoices
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Vote as Vote

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's Vote arm.
codec :: Codec.Codec Vote.Vote
codec =
  Fields.object $
    Vote.MkVote
      <$> Fields.required "starter" PlayerRef.codec Vote.starter
      <*> Fields.required "choices" VoteChoices.codec Vote.choices
      <*> Fields.defaulted "secret" False Common.boolean Vote.secret
      <*> Fields.defaulted "upToOne" False Common.boolean Vote.upToOne
