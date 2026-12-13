{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.MoveTopOfLibrary where

import qualified Data.Text as Text
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.Zone as Zone.Type

-- | A bare object keyed by the record's field names. @destination@ defaults to
-- the graveyard, a mill, which every card but the exiling ones prints.
codec :: Codec.Codec MoveTopOfLibrary.MoveTopOfLibrary
codec = Fields.objectWith printed $ do
  count <- Fields.required "count" Common.natural MoveTopOfLibrary.count
  destination <- Fields.defaulted "destination" Zone.Type.Graveyard Zone.codec MoveTopOfLibrary.destination
  pure MoveTopOfLibrary.MkMoveTopOfLibrary {MoveTopOfLibrary.count = count, MoveTopOfLibrary.destination = destination}

-- Unprinted: a cost moving the top of a library anywhere but a graveyard or
-- exile (MTGJSON AtomicCards, 2026-12-12, an activation cost naming the "top"
-- of "library": every hit mills or exiles). Parun.Engine.Cost.payComponent
-- moves the cards only there.
printed :: MoveTopOfLibrary.MoveTopOfLibrary -> Either Text.Text MoveTopOfLibrary.MoveTopOfLibrary
printed move =
  if elem (MoveTopOfLibrary.destination move) [Zone.Type.Graveyard, Zone.Type.Exile]
    then Right move
    else Left (Text.pack "MoveTopOfLibrary: only Graveyard and Exile are printed and supported")
