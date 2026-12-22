{-# LANGUAGE Safe #-}

module Parun.Codec.Affected where

import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.TurnOrdinal as TurnOrdinal
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Affected as Affected

-- | The wire format is unchanged by the conversion to a bundle; what it adds is
-- the schema. MatchingOffBattlefield's payload is keyed, its ordinal and
-- amount optional.
codec :: Codec.Codec Affected.Affected
codec =
  let filterCodec = Filter.codec Keyword.codec
      offBattlefield =
        Fields.object $
          (,,)
            <$> Fields.required "matching" filterCodec (\(x, _, _) -> x)
            <*> Fields.defaulted "onlyNth" Nothing (Common.maybe TurnOrdinal.codec) (\(_, x, _) -> x)
            <*> Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) (\(_, _, x) -> x)
   in Arm.tagged
        tagOf
        [ Arm.payload "TheseObjects" (Common.set ObjectId.codec) Affected.TheseObjects (\x -> case x of Affected.TheseObjects y -> Just y; _ -> Nothing),
          Arm.payload "Matching" filterCodec Affected.Matching (\x -> case x of Affected.Matching y -> Just y; _ -> Nothing),
          Arm.payload "MatchingAnywhere" filterCodec Affected.MatchingAnywhere (\x -> case x of Affected.MatchingAnywhere y -> Just y; _ -> Nothing),
          Arm.payload "MatchingOffBattlefield" offBattlefield (\(x, y, z) -> Affected.MatchingOffBattlefield x y z) (\w -> case w of Affected.MatchingOffBattlefield x y z -> Just (x, y, z); _ -> Nothing),
          Arm.nullary "Attached" Affected.Attached,
          Arm.payload "AttachedPlayerControls" filterCodec Affected.AttachedPlayerControls (\x -> case x of Affected.AttachedPlayerControls y -> Just y; _ -> Nothing),
          Arm.payload "PlayedThisWay" Duration.codec Affected.PlayedThisWay (\x -> case x of Affected.PlayedThisWay y -> Just y; _ -> Nothing)
        ]

tagOf :: Affected.Affected -> String
tagOf x = case x of
  Affected.TheseObjects {} -> "TheseObjects"
  Affected.Matching {} -> "Matching"
  Affected.MatchingAnywhere {} -> "MatchingAnywhere"
  Affected.MatchingOffBattlefield {} -> "MatchingOffBattlefield"
  Affected.Attached {} -> "Attached"
  Affected.AttachedPlayerControls {} -> "AttachedPlayerControls"
  Affected.PlayedThisWay {} -> "PlayedThisWay"
