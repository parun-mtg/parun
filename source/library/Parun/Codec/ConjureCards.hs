{-# LANGUAGE Safe #-}

module Parun.Codec.ConjureCards where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.FromReference as FromReference
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ConjureCards as ConjureCards

-- | The card codec is a PARAMETER, since the written arm nests card data inside
-- card data and 'Parun.Codec.Card' ties the knot.
--
-- Tagged rather than told apart by JSON type, which no schema can state as a
-- claim the decoder guarantees.
codec :: (Typeable.Typeable card) => Codec.Codec card -> Codec.Codec (ConjureCards.ConjureCards card)
codec cardCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Written" (Common.nonEmpty cardCodec) ConjureCards.Written (\x -> case x of ConjureCards.Written y -> Just y; _ -> Nothing),
      Arm.payload "Duplicate" ObjectRef.codec ConjureCards.Duplicate (\x -> case x of ConjureCards.Duplicate y -> Just y; _ -> Nothing),
      Arm.payload "Reference" FromReference.codec ConjureCards.Reference (\x -> case x of ConjureCards.Reference y -> Just y; _ -> Nothing)
    ]

tagOf :: ConjureCards.ConjureCards card -> String
tagOf x = case x of
  ConjureCards.Written {} -> "Written"
  ConjureCards.Duplicate {} -> "Duplicate"
  ConjureCards.Reference {} -> "Reference"
