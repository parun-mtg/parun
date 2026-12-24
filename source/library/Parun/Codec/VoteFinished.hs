{-# LANGUAGE Safe #-}

module Parun.Codec.VoteFinished where

import qualified Parun.Codec.Ballot as Ballot
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.VoteFinished as VoteFinished

-- | A bare object keyed by the record's field names. Runtime-only, as
-- Parun.Codec.Voted is.
codec :: Codec.Codec VoteFinished.VoteFinished
codec =
  Fields.object $
    VoteFinished.MkVoteFinished
      <$> Fields.required "voters" (Common.set PlayerId.codec) VoteFinished.voters
      <*> Fields.required "ballots" (Common.seq Ballot.codec) VoteFinished.ballots
      <*> Fields.required "secret" Common.boolean VoteFinished.secret
