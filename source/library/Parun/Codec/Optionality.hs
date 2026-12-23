{-# LANGUAGE Safe #-}

module Parun.Codec.Optionality where

import qualified Data.Maybe as Maybe
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The asker is ELIDED when it is the unmarked "you" (CR 405.4 / CR 113.8), so
-- @{"type":"Optional"}@ keeps meaning what it always meant and only a card whose
-- printed "may" names somebody else -- Jungle Wayfinder's "each player may" --
-- writes a value. 'Arm.optionalPayload' is what takes the tag with or without
-- one.
--
-- Each other MayPass is a tag of its own, @OptionalSeatBySeat@ and
-- @OptionalUntilAccepted@, so the default pass stays the unmarked spelling;
-- both always name their asker, needing several seats.
codec :: Codec.Codec Optionality.Optionality
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Mandatory" Optionality.Mandatory,
      Arm.optionalPayload
        "Optional"
        PlayerRef.codec
        (\ref -> Optionality.Optional (Maybe.fromMaybe defaultAsker ref) MayPass.AllSeatsFirst)
        ( \x -> case x of
            Optionality.Optional ref MayPass.AllSeatsFirst -> Just (if ref == defaultAsker then Nothing else Just ref)
            _ -> Nothing
        ),
      Arm.payload
        "OptionalSeatBySeat"
        PlayerRef.codec
        (\ref -> Optionality.Optional ref MayPass.SeatBySeat)
        ( \x -> case x of
            Optionality.Optional ref MayPass.SeatBySeat -> Just ref
            _ -> Nothing
        ),
      Arm.payload
        "OptionalUntilAccepted"
        PlayerRef.codec
        (\ref -> Optionality.Optional ref MayPass.UntilAccepted)
        ( \x -> case x of
            Optionality.Optional ref MayPass.UntilAccepted -> Just ref
            _ -> Nothing
        )
    ]

-- | CR 603.5's "you may": who a clause's printed "may" asks unless it says
-- otherwise.
defaultAsker :: PlayerRef.Type.PlayerRef
defaultAsker = PlayerRef.Type.Relative PlayerRelation.You

tagOf :: Optionality.Optionality -> String
tagOf x = case x of
  Optionality.Mandatory {} -> "Mandatory"
  Optionality.Optional _ MayPass.AllSeatsFirst -> "Optional"
  Optionality.Optional _ MayPass.SeatBySeat -> "OptionalSeatBySeat"
  Optionality.Optional _ MayPass.UntilAccepted -> "OptionalUntilAccepted"
