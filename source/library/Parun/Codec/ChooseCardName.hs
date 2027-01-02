{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseCardName where

import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.EarlierChoices as EarlierChoices
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.NameLikeness as NameLikeness
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.EarlierChoices as EarlierChoices.Type

-- | @player@ and @restriction@ are REQUIRED; @among@ is elided rather than
-- written null, as @bound@ is, @selection@ where it is a choice, which every printing but
-- a random name means, and @earlier@ where the new name replaces the last, as
-- "the chosen name" means. The chooser has no default worth writing: CR 109.5's "you" is a
-- reading of the printed words rather than an absence, so a card that means it
-- says so, exactly as Parun.Codec.Search's two PlayerRefs do.
codec :: Codec.Codec ChooseCardName.ChooseCardName
codec =
  Fields.object $
    ChooseCardName.MkChooseCardName
      <$> Fields.required "player" PlayerRef.codec ChooseCardName.player
      <*> Fields.required "restriction" (Filter.codec Keyword.codec) ChooseCardName.restriction
      <*> Fields.defaulted "among" Nothing (Common.maybe SlotName.codec) ChooseCardName.among
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec ChooseCardName.selection
      <*> Fields.defaulted "earlier" EarlierChoices.Type.Forgotten EarlierChoices.codec ChooseCardName.earlier
      <*> Fields.defaulted "likeness" Nothing (Common.maybe NameLikeness.codec) ChooseCardName.likeness
      <*> Fields.defaulted "bound" Nothing (Common.maybe SlotName.codec) ChooseCardName.bound
