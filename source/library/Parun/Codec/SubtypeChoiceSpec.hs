{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypeChoiceSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SubtypeChoice as SubtypeChoice
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

-- Each key alone is Parun.Codec.ChosenQualitySpec's.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SubtypeChoice" $ do
  Spec.it s "MkSubtypeChoice" $
    CommonSpec.assertCodec
      s
      SubtypeChoice.codec
      ( SubtypeChoice.MkSubtypeChoice
          { SubtypeChoice.ordinal = ChoiceOrdinal.Second,
            SubtypeChoice.distinct = ChoiceDistinct.Distinct,
            SubtypeChoice.family = SubtypeFamily.CreatureType,
            SubtypeChoice.except = [Subtype.Listed ListedSubtype.Wall],
            SubtypeChoice.among = Just (Subtype.Listed ListedSubtype.Elf :| [Subtype.Listed ListedSubtype.Goblin]),
            SubtypeChoice.selection = CardSelection.AtRandom
          }
      )
      " {\"ordinal\":\"Second\",\"distinct\":\"Distinct\",\"family\":\"CreatureType\",\"except\":[\"Wall\"],\"among\":[\"Elf\",\"Goblin\"],\"selection\":\"AtRandom\"} "
  Spec.it s "plain" $
    CommonSpec.assertCodec
      s
      SubtypeChoice.codec
      (SubtypeChoice.plain SubtypeFamily.PlaneswalkerType)
      " {\"family\":\"PlaneswalkerType\"} "
