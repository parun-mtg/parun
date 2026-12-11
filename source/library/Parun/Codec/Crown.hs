{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Crown where

import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Crown as Crown

codec :: Codec.Codec Crown.Crown
codec = Arm.enum

-- | The key a record seating each crown writes its holder under.
key :: Crown.Crown -> String
key crown = case crown of
  Crown.Monarch -> "monarch"
  Crown.HeadChef -> "headChef"

-- | One defaulted field per crown, its holder or absent: GameState's, Board's
-- and PlayerView's seating.
holders :: (Eq p) => Codec.Codec p -> (o -> Map.Map Crown.Crown p) -> Fields.Fields o (Map.Map Crown.Crown p)
holders c get =
  fmap
    (Map.fromList . Maybe.catMaybes)
    (traverse (\crown -> fmap (fmap ((,) crown)) (Fields.defaulted (key crown) Nothing (Common.maybe c) (Map.lookup crown . get))) [minBound .. maxBound])
