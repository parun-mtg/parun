{-# LANGUAGE Safe #-}

module Parun.Codec.GroupQuantifier where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Ties as Ties

-- | Each quantifier a bare tag, Arm.enum's form, which MostCommon's payload
-- keeps it from deriving.
codec :: Codec.Codec GroupQuantifier.GroupQuantifier
codec = Arm.enumWith tagOf values

-- | Every quantifier, in declaration order: the list Enum would derive.
values :: [GroupQuantifier.GroupQuantifier]
values = [GroupQuantifier.AnyMember, GroupQuantifier.EachMember] <> fmap GroupQuantifier.MostCommon [minBound .. maxBound] <> [GroupQuantifier.CommonToEach, GroupQuantifier.LatestMember]

tagOf :: GroupQuantifier.GroupQuantifier -> String
tagOf quantifier = case quantifier of
  GroupQuantifier.AnyMember -> "AnyMember"
  GroupQuantifier.EachMember -> "EachMember"
  GroupQuantifier.MostCommon Ties.TiesIncluded -> "MostCommon"
  GroupQuantifier.MostCommon Ties.TiesExcluded -> "UniquelyMostCommon"
  GroupQuantifier.CommonToEach -> "CommonToEach"
  GroupQuantifier.LatestMember -> "LatestMember"
