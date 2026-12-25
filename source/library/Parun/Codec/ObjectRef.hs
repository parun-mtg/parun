{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectRef where

import qualified Parun.Codec.AttachedToBound as AttachedToBound
import qualified Parun.Codec.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Codec.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Codec.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Codec.ChosenPermanents as ChosenPermanents
import qualified Parun.Codec.DamageSources as DamageSources
import qualified Parun.Codec.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Codec.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Codec.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Codec.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.FromAnywhere as FromAnywhere
import qualified Parun.Codec.HostOfBound as HostOfBound
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayersWho as PlayersWho
import qualified Parun.Codec.RandomCard as RandomCard
import qualified Parun.Codec.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Codec.TopOfLibrary as TopOfLibrary
import qualified Parun.Codec.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ObjectRef as ObjectRef

-- | Tagged like every other sum. The arms were previously told apart by
-- JSON TYPE -- a string was a slot, an object the battlefield sweep's Filter,
-- and everything else an array leading with its own word -- which no schema can
-- state as a claim the decoder guarantees (#1304). The word an array led with
-- was already a tag in all but name; it now sits under @type@ where every other
-- sum's does, and the arms carrying no payload or one need no array at all.
--
-- A BUNDLE since 'Parun.Codec.PlayerRef' became one, which is what 'TopOfLibrary'
-- was waiting on. The wire format is unchanged by that conversion -- the same
-- tags, emitted identically -- and what it adds is the schema.
--
-- 'EachCardInGraveyard', 'EachCardInHiddenZone', 'EachCardInExiledPile', 'TopOfLibrary', 'TopOfLibraryUntil', 'TopOfGraveyard', 'ChosenCardInGraveyard',
-- 'ChosenCardInHand', 'ChosenCardFromAmong', 'EachCardFromAmong', 'RandomCard', 'RandomCardInGraveyard',
-- 'FromAnywhere', 'ChosenPermanents', 'HostOfBound' and 'Players' each carry a payload record of their own (#1464), so no arm here writes a
-- positional array.
codec :: Codec.Codec ObjectRef.ObjectRef
codec =
  let -- Written once so the encoder, the decoder and the schema cannot disagree
      -- about which keyword codec the filter carries.
      filterCodec = Filter.codec Keyword.codec
   in Arm.tagged
        tagOf
        [ Arm.payload "InSlot" SlotName.codec ObjectRef.InSlot (\x -> case x of ObjectRef.InSlot y -> Just y; _ -> Nothing),
          Arm.payload "EachMatching" filterCodec ObjectRef.EachMatching (\x -> case x of ObjectRef.EachMatching y -> Just y; _ -> Nothing),
          Arm.payload "EachCardInGraveyard" EachCardInGraveyard.codec ObjectRef.EachCardInGraveyard (\x -> case x of ObjectRef.EachCardInGraveyard y -> Just y; _ -> Nothing),
          Arm.nullary "EachCardInYourHand" ObjectRef.EachCardInYourHand,
          Arm.payload "EachCardInHiddenZone" EachCardInHiddenZone.codec ObjectRef.EachCardInHiddenZone (\x -> case x of ObjectRef.EachCardInHiddenZone y -> Just y; _ -> Nothing),
          Arm.payload "EachCard" filterCodec ObjectRef.EachCard (\x -> case x of ObjectRef.EachCard y -> Just y; _ -> Nothing),
          Arm.payload "EachCardInExiledPile" EachCardInExiledPile.codec ObjectRef.EachCardInExiledPile (\x -> case x of ObjectRef.EachCardInExiledPile y -> Just y; _ -> Nothing),
          Arm.optionalPayload "EachCardEncodedOnSource" filterCodec ObjectRef.EachCardEncodedOnSource (\x -> case x of ObjectRef.EachCardEncodedOnSource y -> Just y; _ -> Nothing),
          Arm.payload "EachSpell" filterCodec ObjectRef.EachSpell (\x -> case x of ObjectRef.EachSpell y -> Just y; _ -> Nothing),
          Arm.payload "EachAbility" filterCodec ObjectRef.EachAbility (\x -> case x of ObjectRef.EachAbility y -> Just y; _ -> Nothing),
          Arm.payload "EachOnStack" filterCodec ObjectRef.EachOnStack (\x -> case x of ObjectRef.EachOnStack y -> Just y; _ -> Nothing),
          Arm.payload "Players" PlayersWho.codec ObjectRef.Players (\x -> case x of ObjectRef.Players y -> Just y; _ -> Nothing),
          Arm.payload "TopOfLibrary" TopOfLibrary.codec ObjectRef.TopOfLibrary (\x -> case x of ObjectRef.TopOfLibrary y -> Just y; _ -> Nothing),
          Arm.payload "TopOfLibraryUntil" TopOfLibraryUntil.codec ObjectRef.TopOfLibraryUntil (\x -> case x of ObjectRef.TopOfLibraryUntil y -> Just y; _ -> Nothing),
          -- CR 404.1's own end of the pile, and the one arm carrying a bare
          -- 'Parun.Codec.PlayerRef' rather than a payload record: with no depth and no
          -- filter to state, the seat is the whole of what a card writes.
          Arm.payload "TopOfGraveyard" TopOfGraveyard.codec ObjectRef.TopOfGraveyard (\x -> case x of ObjectRef.TopOfGraveyard y -> Just y; _ -> Nothing),
          Arm.payload "ChosenCardInGraveyard" ChosenCardInGraveyard.codec ObjectRef.ChosenCardInGraveyard (\x -> case x of ObjectRef.ChosenCardInGraveyard y -> Just y; _ -> Nothing),
          Arm.payload "ChosenCardInHand" ChosenCardInHand.codec ObjectRef.ChosenCardInHand (\x -> case x of ObjectRef.ChosenCardInHand y -> Just y; _ -> Nothing),
          Arm.payload "ChosenCardFromAmong" ChosenCardFromAmong.codec ObjectRef.ChosenCardFromAmong (\x -> case x of ObjectRef.ChosenCardFromAmong y -> Just y; _ -> Nothing),
          Arm.payload "EachCardFromAmong" EachCardFromAmong.codec ObjectRef.EachCardFromAmong (\x -> case x of ObjectRef.EachCardFromAmong y -> Just y; _ -> Nothing),
          Arm.payload "RandomCard" RandomCard.codec ObjectRef.RandomCard (\x -> case x of ObjectRef.RandomCard y -> Just y; _ -> Nothing),
          Arm.payload "RandomCardInGraveyard" RandomCardInGraveyard.codec ObjectRef.RandomCardInGraveyard (\x -> case x of ObjectRef.RandomCardInGraveyard y -> Just y; _ -> Nothing),
          -- OneAmong's two selections under a tag each, so the random arm's
          -- printings kept their wire format.
          Arm.payload "AtRandom" codec (ObjectRef.OneAmong CardSelection.AtRandom) (\x -> case x of ObjectRef.OneAmong CardSelection.AtRandom y -> Just y; _ -> Nothing),
          Arm.payload "OneChosenAmong" codec (ObjectRef.OneAmong CardSelection.ByChoice) (\x -> case x of ObjectRef.OneAmong CardSelection.ByChoice y -> Just y; _ -> Nothing),
          Arm.payload "ChosenPermanents" ChosenPermanents.codec ObjectRef.ChosenPermanents (\x -> case x of ObjectRef.ChosenPermanents y -> Just y; _ -> Nothing),
          Arm.payload "AttachedToBound" AttachedToBound.codec ObjectRef.AttachedToBound (\x -> case x of ObjectRef.AttachedToBound y -> Just y; _ -> Nothing),
          Arm.payload "AttackedBy" SlotName.codec ObjectRef.AttackedBy (\x -> case x of ObjectRef.AttackedBy y -> Just y; _ -> Nothing),
          Arm.payload "HostOfBound" HostOfBound.codec ObjectRef.HostOfBound (\x -> case x of ObjectRef.HostOfBound y -> Just y; _ -> Nothing),
          Arm.payload "LastDamagerController" filterCodec ObjectRef.LastDamagerController (\x -> case x of ObjectRef.LastDamagerController y -> Just y; _ -> Nothing),
          Arm.payload "DamageSourcesThisTurn" DamageSources.codec ObjectRef.DamageSourcesThisTurn (\x -> case x of ObjectRef.DamageSourcesThisTurn y -> Just y; _ -> Nothing),
          Arm.payload "FromAnywhere" FromAnywhere.codec ObjectRef.FromAnywhere (\x -> case x of ObjectRef.FromAnywhere y -> Just y; _ -> Nothing),
          Arm.payload "AtGrant" codec ObjectRef.AtGrant (\x -> case x of ObjectRef.AtGrant y -> Just y; _ -> Nothing),
          Arm.payload "Specific" (Common.set ObjectId.codec) ObjectRef.Specific (\x -> case x of ObjectRef.Specific y -> Just y; _ -> Nothing),
          Arm.payload "AllOf" (Common.nonEmpty codec) ObjectRef.AllOf (\x -> case x of ObjectRef.AllOf y -> Just y; _ -> Nothing)
        ]

tagOf :: ObjectRef.ObjectRef -> String
tagOf x = case x of
  ObjectRef.InSlot {} -> "InSlot"
  ObjectRef.EachMatching {} -> "EachMatching"
  ObjectRef.EachCardInGraveyard {} -> "EachCardInGraveyard"
  ObjectRef.EachCardInYourHand {} -> "EachCardInYourHand"
  ObjectRef.EachCardInHiddenZone {} -> "EachCardInHiddenZone"
  ObjectRef.EachCard {} -> "EachCard"
  ObjectRef.EachCardInExiledPile {} -> "EachCardInExiledPile"
  ObjectRef.EachCardEncodedOnSource {} -> "EachCardEncodedOnSource"
  ObjectRef.EachSpell {} -> "EachSpell"
  ObjectRef.EachAbility {} -> "EachAbility"
  ObjectRef.EachOnStack {} -> "EachOnStack"
  ObjectRef.Players {} -> "Players"
  ObjectRef.TopOfLibrary {} -> "TopOfLibrary"
  ObjectRef.TopOfLibraryUntil {} -> "TopOfLibraryUntil"
  ObjectRef.TopOfGraveyard {} -> "TopOfGraveyard"
  ObjectRef.ChosenCardInGraveyard {} -> "ChosenCardInGraveyard"
  ObjectRef.ChosenCardInHand {} -> "ChosenCardInHand"
  ObjectRef.ChosenCardFromAmong {} -> "ChosenCardFromAmong"
  ObjectRef.EachCardFromAmong {} -> "EachCardFromAmong"
  ObjectRef.RandomCard {} -> "RandomCard"
  ObjectRef.RandomCardInGraveyard {} -> "RandomCardInGraveyard"
  ObjectRef.OneAmong CardSelection.AtRandom _ -> "AtRandom"
  ObjectRef.OneAmong CardSelection.ByChoice _ -> "OneChosenAmong"
  ObjectRef.ChosenPermanents {} -> "ChosenPermanents"
  ObjectRef.AttachedToBound {} -> "AttachedToBound"
  ObjectRef.AttackedBy {} -> "AttackedBy"
  ObjectRef.HostOfBound {} -> "HostOfBound"
  ObjectRef.LastDamagerController {} -> "LastDamagerController"
  ObjectRef.DamageSourcesThisTurn {} -> "DamageSourcesThisTurn"
  ObjectRef.FromAnywhere {} -> "FromAnywhere"
  ObjectRef.AtGrant {} -> "AtGrant"
  ObjectRef.Specific {} -> "Specific"
  ObjectRef.AllOf {} -> "AllOf"
