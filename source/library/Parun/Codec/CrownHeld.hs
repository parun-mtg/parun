{-# LANGUAGE Safe #-}

module Parun.Codec.CrownHeld where

import qualified Parun.Codec.CrownMoment as CrownMoment
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SoleDesignation as SoleDesignation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment.Type
import qualified Parun.Types.SoleDesignation as SoleDesignation.Type

codec :: Codec.Codec CrownHeld.CrownHeld
codec =
  Fields.object $
    CrownHeld.MkCrownHeld
      <$> Fields.defaulted "crown" (SoleDesignation.Type.Crown Crown.Monarch) SoleDesignation.codec CrownHeld.crown
      <*> Fields.required "player" PlayerRef.codec CrownHeld.player
      <*> Fields.defaulted "moment" CrownMoment.Type.Now CrownMoment.codec CrownHeld.moment
