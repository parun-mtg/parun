{-# LANGUAGE Safe #-}

module Parun.Codec.Persona where

import qualified Data.Char as Char
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Persona as Persona

-- | As `--persona` names it: "aggro".
codec :: Codec.Codec Persona.Persona
codec = Arm.enumWith (fmap Char.toLower . drop 2 . show) [minBound .. maxBound]
