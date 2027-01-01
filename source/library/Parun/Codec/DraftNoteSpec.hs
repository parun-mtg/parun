{-# LANGUAGE Safe #-}

module Parun.Codec.DraftNoteSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DraftNote as DraftNote
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DraftNote" $ do
  Spec.it s "Number" $
    CommonSpec.assertCodec s DraftNote.codec (DraftNote.Number 4) " {\"type\":\"Number\",\"value\":4} "
  Spec.it s "Color" $
    CommonSpec.assertCodec s DraftNote.codec (DraftNote.Color Color.Red) " {\"type\":\"Color\",\"value\":\"Red\"} "
  Spec.it s "Name" $
    CommonSpec.assertCodec s DraftNote.codec (DraftNote.Name (CardName.MkCardName (Text.pack "Lightning Bolt"))) " {\"type\":\"Name\",\"value\":\"Lightning Bolt\"} "
  Spec.it s "CreatureType" $
    CommonSpec.assertCodec s DraftNote.codec (DraftNote.CreatureType (Subtype.Listed ListedSubtype.Goblin)) " {\"type\":\"CreatureType\",\"value\":\"Goblin\"} "
  Spec.it s "Player" $
    CommonSpec.assertCodec s DraftNote.codec (DraftNote.Player (PlayerId.MkPlayerId 1)) " {\"type\":\"Player\",\"value\":1} "
  Spec.it s "Removed" $
    CommonSpec.assertCodec s DraftNote.codec (DraftNote.Removed (CardName.MkCardName (Text.pack "Storm Crow")) (Set.singleton Keyword.Flying)) " {\"type\":\"Removed\",\"value\":{\"card\":\"Storm Crow\",\"keywords\":[{\"type\":\"Flying\"}]}} "
