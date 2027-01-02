{-# LANGUAGE Safe #-}

module Parun.Codec.ArtistInitialsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ArtistInitials as ArtistInitials
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ArtistInitials as ArtistInitials
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ArtistInitials" $ do
  Spec.it s "MkArtistInitials" $
    CommonSpec.assertCodec
      s
      ArtistInitials.codec
      (ArtistInitials.MkArtistInitials (SlotName.MkSlotName (Text.pack "thatSpell")) (SlotName.MkSlotName (Text.pack "letters")))
      " {\"new\":\"letters\",\"object\":\"thatSpell\"} "
