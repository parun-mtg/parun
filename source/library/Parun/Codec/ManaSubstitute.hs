{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSubstitute where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ManaSubstitute as ManaSubstitute

codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ManaSubstitute.ManaSubstitute keyword)
codec keywordCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "TapPermanent" (Filter.codec keywordCodec) ManaSubstitute.TapPermanent (\x -> case x of ManaSubstitute.TapPermanent y -> Just y; _ -> Nothing),
      Arm.payload "SpendLoyalty" (Filter.codec keywordCodec) ManaSubstitute.SpendLoyalty (\x -> case x of ManaSubstitute.SpendLoyalty y -> Just y; _ -> Nothing)
    ]

tagOf :: ManaSubstitute.ManaSubstitute keyword -> String
tagOf x = case x of
  ManaSubstitute.TapPermanent {} -> "TapPermanent"
  ManaSubstitute.SpendLoyalty {} -> "SpendLoyalty"
