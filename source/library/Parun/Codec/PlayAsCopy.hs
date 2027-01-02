{-# LANGUAGE Safe #-}

module Parun.Codec.PlayAsCopy where

import qualified Data.Text as Text
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PermissionLimit as PermissionLimit
import qualified Parun.Codec.PlayedAs as PlayedAs
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayedAs as PlayedAs

-- | A bare object keyed by the record's field names, "limit" defaulting to
-- Unlimited, no budget.
--
-- Refused ('Fields.objectWith''s check): a limit where the player names no
-- card, which nothing reads.
codec :: Codec.Codec PlayAsCopy.PlayAsCopy
codec =
  let named playedAs = case playedAs of
        PlayedAs.LandAtRandom -> False
        PlayedAs.SpellOfChoice -> False
        PlayedAs.SpellNamed -> True
        PlayedAs.CardNamed -> True
      check permission
        | PlayAsCopy.limit permission /= PermissionLimit.Unlimited && not (named (PlayAsCopy.playedAs permission)) = Left (Text.pack "PlayAsCopy: a limit where no card is named has no printing")
        | otherwise = Right permission
   in Fields.objectWith check $
        PlayAsCopy.MkPlayAsCopy
          <$> Fields.required "cards" (Filter.codec Keyword.codec) PlayAsCopy.cards
          <*> Fields.required "original" (Filter.codec Keyword.codec) PlayAsCopy.original
          <*> Fields.required "playedAs" PlayedAs.codec PlayAsCopy.playedAs
          <*> Fields.defaulted "limit" PermissionLimit.Unlimited PermissionLimit.codec PlayAsCopy.limit
