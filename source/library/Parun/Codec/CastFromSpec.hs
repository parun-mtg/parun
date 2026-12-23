{-# LANGUAGE Safe #-}

module Parun.Codec.CastFromSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastFrom as CastFrom
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- Decodes a payload, discarding the parse and the decode error alike:
-- Parun.Codec.InZoneSpec's helper, for the one case here that asks only whether
-- the value was accepted.
decodes :: String -> Bool
decodes = Either.isRight . (\t -> Common.parse (Text.pack t) >>= Codec.decode CastFrom.codec)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastFrom" $ do
  -- Archfiend's Vessel's "you cast it from YOUR graveyard": both halves are CR
  -- 109.5's "you", and the caster is elided because that is the default.
  Spec.it s "elides a caster of You" $
    CommonSpec.assertCodec
      s
      CastFrom.codec
      ( CastFrom.MkCastFrom
          { CastFrom.caster = PlayerRef.Relative PlayerRelation.You,
            CastFrom.from = Just $ InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You),
            CastFrom.ordinal = Nothing
          }
      )
      " {\"from\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"zone\":\"Graveyard\"}} "
  -- Breathless Knight's "you cast it from A graveyard": the caster is still CR
  -- 109.5's "you" and the zone's owner is the whole table, which is the pairing
  -- one reference could not state.
  Spec.it s "states a caster that is not the zone's owner" $
    CommonSpec.assertCodec
      s
      CastFrom.codec
      ( CastFrom.MkCastFrom
          { CastFrom.caster = PlayerRef.Relative PlayerRelation.You,
            CastFrom.from = Just $ InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.AnyPlayer),
            CastFrom.ordinal = Nothing
          }
      )
      " {\"from\":{\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"zone\":\"Graveyard\"}} "
  -- Fblthp, the Lost's agentless "was cast from your library": the halves
  -- constrained the OTHER way round, and the case that makes the caster a field
  -- rather than a default nobody overrides.
  Spec.it s "states an agentless caster over one player's zone" $
    CommonSpec.assertCodec
      s
      CastFrom.codec
      ( CastFrom.MkCastFrom
          { CastFrom.caster = PlayerRef.Relative PlayerRelation.AnyPlayer,
            CastFrom.from = Just $ InZone.MkInZone Zone.Library (PlayerRef.Relative PlayerRelation.You),
            CastFrom.ordinal = Nothing
          }
      )
      " {\"caster\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"from\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"zone\":\"Library\"}} "
  -- Null Summoner's "if you cast it" (CR 603.4): cast from anywhere, outside the
  -- game included (CR 400.11), so the zone is elided rather than enumerated.
  Spec.it s "elides an absent zone" $
    CommonSpec.assertCodec
      s
      CastFrom.codec
      ( CastFrom.MkCastFrom
          { CastFrom.caster = PlayerRef.Relative PlayerRelation.You,
            CastFrom.from = Nothing,
            CastFrom.ordinal = Nothing
          }
      )
      " {} "
  -- Codespell Cleric's "if it was the second spell you cast this turn".
  Spec.it s "states an ordinal" $
    CommonSpec.assertCodec
      s
      CastFrom.codec
      ( CastFrom.MkCastFrom
          { CastFrom.caster = PlayerRef.Relative PlayerRelation.You,
            CastFrom.from = Nothing,
            CastFrom.ordinal = Just 2
          }
      )
      " {\"ordinal\":2} "
  -- CR 400.1's invariant is inherited rather than restated: `from` is
  -- Parun.Codec.InZone's codec, so the pairing it rejects is rejected here. The
  -- accepted payload above and this one differ in the ZONE alone.
  Spec.it s "CR 400.1 rejects one player's share of a shared zone" $
    Spec.assertBool
      s
      (not (decodes " {\"from\":{\"player\":{\"type\":\"Relative\",\"value\":{\"type\":\"You\"}},\"zone\":{\"type\":\"Exile\"}}} "))
      "a shared zone paired with a relative reference is rejected"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CastFrom.codec
