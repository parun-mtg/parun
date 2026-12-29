{-# LANGUAGE Safe #-}

module Parun.Codec.BecameDesignated where

import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BecameDesignated as BecameDesignated

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec BecameDesignated.BecameDesignated
codec =
  Fields.object $
    BecameDesignated.MkBecameDesignated
      <$> Fields.required "designation" Designation.codec BecameDesignated.designation
      <*> Fields.required "object" ObjectId.codec BecameDesignated.object
