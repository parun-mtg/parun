{-# LANGUAGE Safe #-}

module Parun.Codec.EntryFlipSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.EntryFlip as EntryFlip
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryFlip as EntryFlip
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SetPowerToughness as SetPowerToughness

-- CR 614.1c with CR 705.2: the two options a winnerless coin flip picks between.
-- Molten Sentry's own pair, and DISTINCT on both axes -- a codec that read one
-- key for both faces round-trips a symmetric pair by accident.
spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryFlip" $ do
  Spec.it s "MkEntryFlip round-trips Molten Sentry's two faces" $
    CommonSpec.assertCodec
      s
      (EntryFlip.codec (GrantedAbility.codec Card.codec))
      ( EntryFlip.MkEntryFlip
          { EntryFlip.heads = EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 5 2), EntryOption.keywords = Set.singleton Keyword.Haste, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty},
            EntryFlip.tails = EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 2 5), EntryOption.keywords = Set.singleton Keyword.Defender, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty}
          }
      )
      " {\"heads\":{\"size\":{\"power\":5,\"toughness\":2},\"keywords\":[{\"type\":\"Haste\"}]},\"tails\":{\"size\":{\"power\":2,\"toughness\":5},\"keywords\":[{\"type\":\"Defender\"}]}} "
