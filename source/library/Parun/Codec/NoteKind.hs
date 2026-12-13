{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.NoteKind where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.Quantity as Quantity.Type

codec :: Codec.Codec NoteKind.NoteKind
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "ManaSpent" NoteKind.ManaSpent,
      Arm.payload "Number" number (uncurry NoteKind.Number) (\x -> case x of NoteKind.Number y z -> Just (y, z); _ -> Nothing)
    ]

-- | The "for" key elided at Nothing, CR 607.2e's replacing note.
number :: Codec.Codec (Quantity.Type.Quantity, Maybe PlayerRef.Type.PlayerRef)
number = Fields.object $ do
  quantity <- Fields.required "quantity" Quantity.codec fst
  for <- Fields.defaulted "for" Nothing (Common.maybe PlayerRef.codec) snd
  pure (quantity, for)

tagOf :: NoteKind.NoteKind -> String
tagOf x = case x of
  NoteKind.ManaSpent {} -> "ManaSpent"
  NoteKind.Number {} -> "Number"
