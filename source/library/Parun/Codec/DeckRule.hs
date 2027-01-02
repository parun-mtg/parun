{-# LANGUAGE Safe #-}

module Parun.Codec.DeckRule where

import qualified Parun.Codec.AlsoCommander as AlsoCommander
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.DeckRule as DeckRule

codec :: Codec.Codec DeckRule.DeckRule
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "NoMaximumDeckSize" DeckRule.NoMaximumDeckSize,
      Arm.payload "AnyColorIdentity" (Filter.codec Keyword.codec) DeckRule.AnyColorIdentity (\x -> case x of DeckRule.AnyColorIdentity y -> Just y; _ -> Nothing),
      Arm.payload "ChosenExtraColor" (Filter.codec Keyword.codec) DeckRule.ChosenExtraColor (\x -> case x of DeckRule.ChosenExtraColor y -> Just y; _ -> Nothing),
      Arm.payload "MinimumReducedBy" Common.natural DeckRule.MinimumReducedBy (\x -> case x of DeckRule.MinimumReducedBy y -> Just y; _ -> Nothing),
      Arm.payload "MinimumSetTo" Common.natural DeckRule.MinimumSetTo (\x -> case x of DeckRule.MinimumSetTo y -> Just y; _ -> Nothing),
      Arm.payload "AnyNumberOf" (Filter.codec Keyword.codec) DeckRule.AnyNumberOf (\x -> case x of DeckRule.AnyNumberOf y -> Just y; _ -> Nothing),
      Arm.payload "NoneMatching" (Filter.codec Keyword.codec) DeckRule.NoneMatching (\x -> case x of DeckRule.NoneMatching y -> Just y; _ -> Nothing),
      Arm.payload "AlsoCommander" AlsoCommander.codec DeckRule.AlsoCommander (\x -> case x of DeckRule.AlsoCommander y -> Just y; _ -> Nothing),
      Arm.nullary "CopiesPartner" DeckRule.CopiesPartner,
      Arm.nullary "ReleasedInChosenYear" DeckRule.ReleasedInChosenYear
    ]

tagOf :: DeckRule.DeckRule -> String
tagOf x = case x of
  DeckRule.NoMaximumDeckSize -> "NoMaximumDeckSize"
  DeckRule.AnyColorIdentity {} -> "AnyColorIdentity"
  DeckRule.ChosenExtraColor {} -> "ChosenExtraColor"
  DeckRule.MinimumReducedBy {} -> "MinimumReducedBy"
  DeckRule.MinimumSetTo {} -> "MinimumSetTo"
  DeckRule.AnyNumberOf {} -> "AnyNumberOf"
  DeckRule.NoneMatching {} -> "NoneMatching"
  DeckRule.AlsoCommander {} -> "AlsoCommander"
  DeckRule.CopiesPartner -> "CopiesPartner"
  DeckRule.ReleasedInChosenYear -> "ReleasedInChosenYear"
