{-# LANGUAGE Safe #-}

module Parun.Codec.FilterPerspective where

import qualified Parun.Codec.Holder as Holder
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.SourcePlayer as SourcePlayer
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.FilterPerspective as FilterPerspective

codec :: Codec.Codec FilterPerspective.FilterPerspective
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "OfBound" SlotName.codec FilterPerspective.OfBound (\x -> case x of FilterPerspective.OfBound y -> Just y; _ -> Nothing),
      Arm.payload "OfHolder" Holder.codec FilterPerspective.OfHolder (\x -> case x of FilterPerspective.OfHolder y -> Just y; _ -> Nothing),
      Arm.payload "NamedBySource" SourcePlayer.codec FilterPerspective.NamedBySource (\x -> case x of FilterPerspective.NamedBySource y -> Just y; _ -> Nothing)
    ]

tagOf :: FilterPerspective.FilterPerspective -> String
tagOf x = case x of
  FilterPerspective.OfBound {} -> "OfBound"
  FilterPerspective.OfHolder {} -> "OfHolder"
  FilterPerspective.NamedBySource {} -> "NamedBySource"
