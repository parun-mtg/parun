{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerRole where

import qualified Parun.Codec.SoleDesignation as SoleDesignation
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PlayerRole as PlayerRole

-- | A designation's holder by the designation's own name.
codec :: Codec.Codec PlayerRole.PlayerRole
codec = Arm.enumWith tagOf ([PlayerRole.Active, PlayerRole.Defending] <> fmap PlayerRole.Holding SoleDesignation.values)

tagOf :: PlayerRole.PlayerRole -> String
tagOf role = case role of
  PlayerRole.Active -> "Active"
  PlayerRole.Defending -> "Defending"
  PlayerRole.Holding designation -> SoleDesignation.tagOf designation
