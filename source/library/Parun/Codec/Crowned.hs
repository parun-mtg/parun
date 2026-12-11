{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Crowned where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Crown as Crown
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Crown as Crown.Type
import qualified Parun.Types.Crowned as Crowned

codec :: (Typeable.Typeable player) => Codec.Codec player -> Codec.Codec (Crowned.Crowned player)
codec c = Fields.object $ do
  crown <- Fields.defaulted "crown" Crown.Type.Monarch Crown.codec Crowned.crown
  player <- Fields.required "player" c Crowned.player
  pure Crowned.MkCrowned {Crowned.crown = crown, Crowned.player = player}
