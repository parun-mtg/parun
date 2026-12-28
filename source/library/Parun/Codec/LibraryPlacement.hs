{-# LANGUAGE Safe #-}

module Parun.Codec.LibraryPlacement where

import qualified Parun.Codec.ArrangedArrival as ArrangedArrival
import qualified Parun.Codec.LibraryPosition as LibraryPosition
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.LibraryPlacement as LibraryPlacement

-- | A stated placement writes its OWN tag and carries the position as the
-- payload, so the schema's @oneOf@ branches stay apart (#1304).
--
-- 'LibraryPlacement.EndChosenBy' writes two tags: @OwnerChooses@ for the
-- owner's choice, and @EndChosenBy@ carrying the named chooser.
codec :: Codec.Codec LibraryPlacement.LibraryPlacement
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Stated" LibraryPosition.codec LibraryPlacement.Stated (\x -> case x of LibraryPlacement.Stated y -> Just y; _ -> Nothing),
      Arm.nullary "OwnerChooses" (LibraryPlacement.EndChosenBy Nothing),
      Arm.payload "EndChosenBy" PlayerRef.codec (LibraryPlacement.EndChosenBy . Just) (\x -> case x of LibraryPlacement.EndChosenBy y -> y; _ -> Nothing),
      Arm.payload "RandomOrder" LibraryPosition.codec LibraryPlacement.RandomOrder (\x -> case x of LibraryPlacement.RandomOrder y -> Just y; _ -> Nothing),
      Arm.payload "ArrangedBy" ArrangedArrival.codec LibraryPlacement.ArrangedBy (\x -> case x of LibraryPlacement.ArrangedBy y -> Just y; _ -> Nothing),
      Arm.payload "Beneath" Quantity.codec LibraryPlacement.Beneath (\x -> case x of LibraryPlacement.Beneath y -> Just y; _ -> Nothing),
      Arm.payload "BeneathOrBottom" Quantity.codec LibraryPlacement.BeneathOrBottom (\x -> case x of LibraryPlacement.BeneathOrBottom y -> Just y; _ -> Nothing)
    ]

tagOf :: LibraryPlacement.LibraryPlacement -> String
tagOf x = case x of
  LibraryPlacement.Stated {} -> "Stated"
  LibraryPlacement.EndChosenBy Nothing -> "OwnerChooses"
  LibraryPlacement.EndChosenBy (Just _) -> "EndChosenBy"
  LibraryPlacement.RandomOrder {} -> "RandomOrder"
  LibraryPlacement.ArrangedBy {} -> "ArrangedBy"
  LibraryPlacement.Beneath {} -> "Beneath"
  LibraryPlacement.BeneathOrBottom {} -> "BeneathOrBottom"
