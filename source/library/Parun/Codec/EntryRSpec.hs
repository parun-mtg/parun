{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.EntryR as EntryR
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TapState as TapState

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryR" $ do
  -- CR 110.5b, as a permanent enters tapped.
  Spec.it s "MkEntryR" $
    CommonSpec.assertCodec
      s
      (EntryR.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      ( EntryR.MkEntryR
          { EntryR.matching = Filter.IsSource,
            EntryR.rewrite = EntryRewrite.EntersTapState TapState.Tapped
          }
      )
      " {\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"Tapped\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (EntryR.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
