{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.MoveThisFrom where

import qualified Data.Text as Text
import qualified Parun.Codec.CostDestination as CostDestination
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostDestination as CostDestination.Type
import qualified Parun.Types.MoveThisFrom as MoveThisFrom

-- | A bare object keyed by the record's field names. @destination@ defaults to
-- exile, which every card but Daniels, Temporal Agent prints,
-- Parun.Codec.MoveCardsFromGraveyard's default.
codec :: Codec.Codec MoveThisFrom.MoveThisFrom
codec = Fields.objectWith printed $ do
  zone <- Fields.required "zone" Zone.codec MoveThisFrom.zone
  destination <- Fields.defaulted "destination" CostDestination.Type.Exile CostDestination.codec MoveThisFrom.destination
  pure MoveThisFrom.MkMoveThisFrom {MoveThisFrom.zone = zone, MoveThisFrom.destination = destination}

-- Unprinted: a cost putting the object it is on on top of a library (MTGJSON
-- AtomicCards, 2026-12-10, a cost "Put ... on top of (its owner's|your)
-- library": Hidden Retreat, Leashling and Penance, each a card from a hand).
printed :: MoveThisFrom.MoveThisFrom -> Either Text.Text MoveThisFrom.MoveThisFrom
printed move =
  if MoveThisFrom.destination move == CostDestination.Type.LibraryTop
    then Left (Text.pack "MoveThisFrom: LibraryTop is unprinted and not supported")
    else Right move
