{-# LANGUAGE Safe #-}

module Parun.Codec.ForbidBeingBlockedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.Trait as Trait

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ForbidBeingBlocked" $ do
  -- CR 509.1b. Three keys.
  Spec.it s "MkForbidBeingBlocked, every key" $
    CommonSpec.assertCodec
      s
      ForbidBeingBlocked.codec
      ( ForbidBeingBlocked.MkForbidBeingBlocked
          { ForbidBeingBlocked.duration = Duration.UntilEndOfTurn,
            ForbidBeingBlocked.affected = Filter.HasCardType CardType.Creature,
            ForbidBeingBlocked.blockers = Filter.Not (Filter.Shares Trait.Sector Anchor.Source),
            ForbidBeingBlocked.allowed = 1
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"affected\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"blockers\":{\"type\":\"Not\",\"value\":{\"type\":\"Shares\",\"value\":{\"trait\":{\"type\":\"Sector\"},\"anchor\":{\"type\":\"Source\"}}}},\"allowed\":1} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ForbidBeingBlocked.codec
