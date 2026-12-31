{-# LANGUAGE Safe #-}

module Parun.Codec.AnchorSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Anchor as Anchor
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Ties as Ties

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Anchor" $ do
  Spec.it s "Bound" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "thatDepartedPermanent")))
      " {\"type\":\"Bound\",\"value\":{\"slot\":\"thatDepartedPermanent\"}} "
  Spec.it s "Bound narrowed to the candidate's controller" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.Bound (Just Holder.Controller) (SlotName.MkSlotName (Text.pack "creature")))
      " {\"type\":\"Bound\",\"value\":{\"heldAlike\":\"Controller\",\"slot\":\"creature\"}} "
  Spec.it s "Evaluated" $
    CommonSpec.assertCodec
      s
      codec
      Anchor.Evaluated
      " {\"type\":\"Evaluated\"} "
  Spec.it s "Source" $
    CommonSpec.assertCodec
      s
      codec
      Anchor.Source
      " {\"type\":\"Source\"} "
  Spec.it s "AnyPermanent" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyPermanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyOtherPermanent" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.ExcludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyOtherPermanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyExiledCard" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyExiledCard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyOtherExiledCard" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.ExcludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyOtherExiledCard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyGraveyardCard" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.GraveyardCards SelfInclusion.IncludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyGraveyardCard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyOtherGraveyardCard" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.GraveyardCards SelfInclusion.ExcludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyOtherGraveyardCard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyLibraryTop" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.LibraryTops SelfInclusion.IncludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyLibraryTop\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyOtherLibraryTop" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.LibraryTops SelfInclusion.ExcludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyOtherLibraryTop\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "MostCommonLibraryCard" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesIncluded) AnchorPool.LibraryCards SelfInclusion.IncludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"MostCommonLibraryCard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnySpellCastThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.SpellsCastThisTurn SelfInclusion.IncludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnySpellCastThisTurn\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyOtherSpellCastThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.SpellsCastThisTurn SelfInclusion.ExcludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyOtherSpellCastThisTurn\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "AnyBound" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember (AnchorPool.BoundAt (SlotName.MkSlotName (Text.pack "discarded"))) SelfInclusion.IncludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyBound\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"discarded\"}} "
  Spec.it s "AnyOtherBound" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.AnyMember (AnchorPool.BoundAt (SlotName.MkSlotName (Text.pack "discarded"))) SelfInclusion.ExcludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"AnyOtherBound\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"discarded\"}} "
  Spec.it s "EachBound" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.EachMember (AnchorPool.BoundAt (SlotName.MkSlotName (Text.pack "thatTappedPermanent"))) SelfInclusion.IncludesCandidate (Filter.Type.And []))
      " {\"type\":\"EachBound\",\"value\":{\"filter\":{\"type\":\"And\",\"value\":[]},\"slot\":\"thatTappedPermanent\"}} "
  Spec.it s "EachOtherPermanent" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.EachMember AnchorPool.Permanents SelfInclusion.ExcludesCandidate (Filter.Type.HasCardType CardType.Creature))
      " {\"type\":\"EachOtherPermanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "MostCommonPermanent" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesIncluded) AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And []))
      " {\"type\":\"MostCommonPermanent\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "UniquelyMostCommonPermanent" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesExcluded) AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And []))
      " {\"type\":\"UniquelyMostCommonPermanent\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "CommonToEachPermanent" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.CommonToEach AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.And []))
      " {\"type\":\"CommonToEachPermanent\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "LatestSpellCastThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.AnyObject GroupQuantifier.LatestMember AnchorPool.SpellsCastThisTurn SelfInclusion.IncludesCandidate (Filter.Type.And []))
      " {\"type\":\"LatestSpellCastThisTurn\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "YourCommander" $
    CommonSpec.assertCodec
      s
      codec
      Anchor.YourCommander
      " {\"type\":\"YourCommander\"} "
  Spec.it s "Host" $
    CommonSpec.assertCodec
      s
      codec
      Anchor.Host
      " {\"type\":\"Host\"} "
  Spec.it s "Spliced" $
    CommonSpec.assertCodec
      s
      codec
      (Anchor.Spliced (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"Spliced\",\"value\":\"target\"} "
  Spec.it s "SpentMana" $
    CommonSpec.assertCodec
      s
      codec
      Anchor.SpentMana
      " {\"type\":\"SpentMana\"} "

codec :: Codec.Codec (Anchor.Anchor (Filter.Type.Filter Keyword.Type.Keyword))
codec = Anchor.codec (Filter.codec Keyword.codec)
