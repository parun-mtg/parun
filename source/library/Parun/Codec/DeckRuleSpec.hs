{-# LANGUAGE Safe #-}

module Parun.Codec.DeckRuleSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DeckRule as DeckRule
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AlsoCommander as AlsoCommander
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DeckRule" $ do
  Spec.it s "NoMaximumDeckSize" $
    CommonSpec.assertCodec s DeckRule.codec DeckRule.NoMaximumDeckSize " {\"type\":\"NoMaximumDeckSize\"} "
  -- CR 903.5e: Seluma, Light of Aysen's Angel cards.
  Spec.it s "AnyColorIdentity" $
    CommonSpec.assertCodec s DeckRule.codec (DeckRule.AnyColorIdentity (Filter.HasSubtype (Subtype.Listed ListedSubtype.Angel))) " {\"type\":\"AnyColorIdentity\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Angel\"}} "
  -- CR 903.5e: Tolabow, Loch Rascal's instant cards.
  Spec.it s "ChosenExtraColor" $
    CommonSpec.assertCodec s DeckRule.codec (DeckRule.ChosenExtraColor (Filter.HasCardType CardType.Instant)) " {\"type\":\"ChosenExtraColor\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Instant\"}} "

  Spec.it s "MinimumReducedBy" $
    CommonSpec.assertCodec s DeckRule.codec (DeckRule.MinimumReducedBy 5) " {\"type\":\"MinimumReducedBy\",\"value\":5} "

  Spec.it s "MinimumSetTo" $
    CommonSpec.assertCodec s DeckRule.codec (DeckRule.MinimumSetTo 60) " {\"type\":\"MinimumSetTo\",\"value\":60} "

  Spec.it s "AnyNumberOf" $
    CommonSpec.assertCodec s DeckRule.codec (DeckRule.AnyNumberOf (Filter.HasCardType CardType.Land)) " {\"type\":\"AnyNumberOf\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "

  Spec.it s "NoneMatching" $
    CommonSpec.assertCodec s DeckRule.codec (DeckRule.NoneMatching (Filter.HasCardType CardType.Land)) " {\"type\":\"NoneMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "

  Spec.it s "AlsoCommander" $
    CommonSpec.assertCodec s DeckRule.codec (DeckRule.AlsoCommander (AlsoCommander.MkAlsoCommander (Filter.HasSubtype (Subtype.Listed ListedSubtype.Ral)) Nothing False)) " {\"type\":\"AlsoCommander\",\"value\":{\"matching\":{\"type\":\"HasSubtype\",\"value\":\"Ral\"}}} "

  Spec.it s "CopiesPartner" $
    CommonSpec.assertCodec s DeckRule.codec DeckRule.CopiesPartner " {\"type\":\"CopiesPartner\"} "

  Spec.it s "ReleasedInChosenYear" $
    CommonSpec.assertCodec s DeckRule.codec DeckRule.ReleasedInChosenYear " {\"type\":\"ReleasedInChosenYear\"} "
