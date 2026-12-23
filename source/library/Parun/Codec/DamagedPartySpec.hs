{-# LANGUAGE Safe #-}

module Parun.Codec.DamagedPartySpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamagedParty as DamagedParty
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamagedParty" $ do
  Spec.it s "Related" $
    CommonSpec.assertCodec s DamagedParty.codec (DamagedParty.Related PlayerRelation.You) " {\"type\":\"Related\",\"value\":\"You\"} "
  Spec.it s "Source" $
    CommonSpec.assertCodec s DamagedParty.codec DamagedParty.Source " {\"type\":\"Source\"} "
  Spec.it s "InSlot" $
    CommonSpec.assertCodec s DamagedParty.codec (DamagedParty.InSlot (SlotName.MkSlotName (Text.pack "thatDepartedPermanent"))) " {\"type\":\"InSlot\",\"value\":\"thatDepartedPermanent\"} "
  Spec.it s "Anyone" $
    CommonSpec.assertCodec s DamagedParty.codec DamagedParty.Anyone " {\"type\":\"Anyone\"} "
  Spec.it s "HolderOfCandidate" $
    CommonSpec.assertCodec s DamagedParty.codec (DamagedParty.HolderOfCandidate Holder.Controller) " {\"type\":\"HolderOfCandidate\",\"value\":\"Controller\"} "
  Spec.it s "Candidate" $
    CommonSpec.assertCodec s DamagedParty.codec DamagedParty.Candidate " {\"type\":\"Candidate\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DamagedParty.codec
