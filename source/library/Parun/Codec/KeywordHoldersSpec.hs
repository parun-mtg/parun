{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordHoldersSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeywordHolders as KeywordHolders
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeywordHolders" $ do
  Spec.it s "InZone" $
    CommonSpec.assertCodec s KeywordHolders.codec (KeywordHolders.InZone Zone.Graveyard) " {\"type\":\"InZone\",\"value\":\"Graveyard\"} "
  Spec.it s "EverExiledWithSource" $
    CommonSpec.assertCodec s KeywordHolders.codec KeywordHolders.EverExiledWithSource " {\"type\":\"EverExiledWithSource\"} "
  Spec.it s "Bound" $
    CommonSpec.assertCodec s KeywordHolders.codec KeywordHolders.Bound " {\"type\":\"Bound\"} "
  Spec.it s "RemovedFromDraft" $
    CommonSpec.assertCodec s KeywordHolders.codec (KeywordHolders.RemovedFromDraft (CardName.MkCardName (Text.pack "Animus of Predation"))) " {\"type\":\"RemovedFromDraft\",\"value\":\"Animus of Predation\"} "
