{-# LANGUAGE Safe #-}

module Parun.Codec.CopyOriginal where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.FromReference as FromReference
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyPart as CopyPart

codec :: (Eq card, Typeable.Typeable card) => Codec.Codec card -> Codec.Codec (CopyOriginal.CopyOriginal card)
codec cardCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "OfObject" ObjectRef.codec CopyOriginal.OfObject (\x -> case x of CopyOriginal.OfObject y -> Just y; _ -> Nothing),
      Arm.payload "Named" CardName.codec CopyOriginal.Named (\x -> case x of CopyOriginal.Named y -> Just y; _ -> Nothing),
      Arm.nullary "ChosenName" CopyOriginal.ChosenName,
      Arm.payload "Defined" cardCodec CopyOriginal.Defined (\x -> case x of CopyOriginal.Defined y -> Just y; _ -> Nothing),
      Arm.payload "AtRandom" FromReference.codec (CopyOriginal.AtRandom CopyPart.Whole) (\x -> case x of CopyOriginal.AtRandom CopyPart.Whole y -> Just y; _ -> Nothing),
      Arm.payload "HalfAtRandom" FromReference.codec (CopyOriginal.AtRandom CopyPart.OneHalf) (\x -> case x of CopyOriginal.AtRandom CopyPart.OneHalf y -> Just y; _ -> Nothing),
      Arm.payload "CreatedTokenAtRandom" FromReference.codec (CopyOriginal.AtRandom CopyPart.CreatedToken) (\x -> case x of CopyOriginal.AtRandom CopyPart.CreatedToken y -> Just y; _ -> Nothing),
      Arm.payload "Choosing" FromReference.codec CopyOriginal.Choosing (\x -> case x of CopyOriginal.Choosing y -> Just y; _ -> Nothing)
    ]

tagOf :: CopyOriginal.CopyOriginal card -> String
tagOf x = case x of
  CopyOriginal.OfObject {} -> "OfObject"
  CopyOriginal.Named {} -> "Named"
  CopyOriginal.ChosenName -> "ChosenName"
  CopyOriginal.Defined {} -> "Defined"
  CopyOriginal.AtRandom CopyPart.Whole _ -> "AtRandom"
  CopyOriginal.AtRandom CopyPart.OneHalf _ -> "HalfAtRandom"
  CopyOriginal.AtRandom CopyPart.CreatedToken _ -> "CreatedTokenAtRandom"
  CopyOriginal.Choosing _ -> "Choosing"
