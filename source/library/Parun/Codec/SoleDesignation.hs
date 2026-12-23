{-# LANGUAGE Safe #-}

module Parun.Codec.SoleDesignation where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.SoleDesignation as SoleDesignation

-- | A crown by its own name, so a card asking after one reads as a card giving
-- it does.
codec :: Codec.Codec SoleDesignation.SoleDesignation
codec = Arm.enumWith tagOf values

-- | Every designation.
values :: [SoleDesignation.SoleDesignation]
values = fmap SoleDesignation.Crown [minBound .. maxBound] <> [SoleDesignation.Initiative]

tagOf :: SoleDesignation.SoleDesignation -> String
tagOf designation = case designation of
  SoleDesignation.Crown crown -> show crown
  SoleDesignation.Initiative -> "Initiative"
