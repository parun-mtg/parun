{-# LANGUAGE Safe #-}

module Parun.Codec.RedirectDamageSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RedirectDamage as RedirectDamage
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockStatus as BlockStatus
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Uses as Uses

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RedirectDamage" $ do
  -- CR 614.9, Turn the Tables. 'from' and 'to' are both an ObjectRef, so the
  -- fixture names them differently on purpose: only an asymmetric case catches
  -- a codec that sent the damage back the way it came.
  Spec.it s "MkRedirectDamage, kind written" $
    CommonSpec.assertCodec
      s
      RedirectDamage.codec
      ( RedirectDamage.MkRedirectDamage
          { RedirectDamage.duration = Duration.UntilEndOfTurn,
            RedirectDamage.kind = Just DamageKind.Combat,
            RedirectDamage.amount = Nothing,
            RedirectDamage.from = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you"))),
            RedirectDamage.whatRecipient = Nothing,
            RedirectDamage.whoRecipient = Nothing,
            RedirectDamage.to = RedirectDestination.Fixed (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "attacker"))),
            RedirectDamage.chosenSource = Nothing,
            RedirectDamage.uses = Uses.Unlimited,
            RedirectDamage.whatSource = Filter.And [],
            RedirectDamage.direction = DamageDirection.DealtTo,
            RedirectDamage.optional = False
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"kind\":\"Combat\",\"from\":{\"type\":\"InSlot\",\"value\":\"you\"},\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"InSlot\",\"value\":\"attacker\"}}} "
  -- A redirect naming no kind, which is the elided case.
  Spec.it s "MkRedirectDamage, kind elided" $
    CommonSpec.assertCodec
      s
      RedirectDamage.codec
      ( RedirectDamage.MkRedirectDamage
          { RedirectDamage.duration = Duration.UntilEndOfTurn,
            RedirectDamage.kind = Nothing,
            RedirectDamage.amount = Nothing,
            RedirectDamage.from = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you"))),
            RedirectDamage.whatRecipient = Nothing,
            RedirectDamage.whoRecipient = Nothing,
            RedirectDamage.to = RedirectDestination.Fixed (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "attacker"))),
            RedirectDamage.chosenSource = Nothing,
            RedirectDamage.uses = Uses.Unlimited,
            RedirectDamage.whatSource = Filter.And [],
            RedirectDamage.direction = DamageDirection.DealtTo,
            RedirectDamage.optional = False
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"from\":{\"type\":\"InSlot\",\"value\":\"you\"},\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"InSlot\",\"value\":\"attacker\"}}} "
  -- Oracle's Attendants: the key is WRITTEN and its Filter is the trivial one,
  -- since the card names no property the chosen source must have. Elided and
  -- present-but-trivial are different redirections -- every source, against the
  -- one the controller chose -- so the round trip has to keep them apart.
  Spec.it s "MkRedirectDamage, CR 609.7a's chosen source" $
    CommonSpec.assertCodec
      s
      RedirectDamage.codec
      ( RedirectDamage.MkRedirectDamage
          { RedirectDamage.duration = Duration.UntilEndOfTurn,
            RedirectDamage.kind = Nothing,
            RedirectDamage.amount = Nothing,
            RedirectDamage.from = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            RedirectDamage.whatRecipient = Nothing,
            RedirectDamage.whoRecipient = Nothing,
            RedirectDamage.to = RedirectDestination.Fixed (ObjectRef.EachMatching Filter.IsSource),
            RedirectDamage.chosenSource = Just (Filter.And []),
            RedirectDamage.uses = Uses.Unlimited,
            RedirectDamage.whatSource = Filter.And [],
            RedirectDamage.direction = DamageDirection.DealtTo,
            RedirectDamage.optional = False
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"from\":{\"type\":\"InSlot\",\"value\":\"target\"},\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}}},\"chosenSource\":{\"type\":\"And\",\"value\":[]}} "
  -- Harm's Way: CR 615.7's amount and a DESCRIBED recipient side, so `from` is
  -- elided and the description's two halves are written.
  Spec.it s "MkRedirectDamage, counted and described" $
    CommonSpec.assertCodec
      s
      RedirectDamage.codec
      ( RedirectDamage.MkRedirectDamage
          { RedirectDamage.duration = Duration.UntilEndOfTurn,
            RedirectDamage.kind = Nothing,
            RedirectDamage.amount = Just (Quantity.Literal 2),
            RedirectDamage.from = Nothing,
            RedirectDamage.whatRecipient = Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            RedirectDamage.whoRecipient = Just PlayerRelation.You,
            RedirectDamage.to = RedirectDestination.Fixed (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            RedirectDamage.chosenSource = Just (Filter.And []),
            RedirectDamage.uses = Uses.Unlimited,
            RedirectDamage.whatSource = Filter.And [],
            RedirectDamage.direction = DamageDirection.DealtTo,
            RedirectDamage.optional = False
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"amount\":{\"type\":\"Literal\",\"value\":2},\"whatRecipient\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}},\"whoRecipient\":\"You\",\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"chosenSource\":{\"type\":\"And\",\"value\":[]}} "
  -- Jade Monolith's "the next time" and Kjeldoran Royal Guard's "by unblocked
  -- creatures": CR 614.3's use count and CR 609.7b's described source, both
  -- written only when not the default.
  Spec.it s "MkRedirectDamage, once and a described source" $
    CommonSpec.assertCodec
      s
      RedirectDamage.codec
      ( RedirectDamage.MkRedirectDamage
          { RedirectDamage.duration = Duration.UntilEndOfTurn,
            RedirectDamage.kind = Nothing,
            RedirectDamage.amount = Nothing,
            RedirectDamage.from = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            RedirectDamage.whatRecipient = Nothing,
            RedirectDamage.whoRecipient = Nothing,
            RedirectDamage.to = RedirectDestination.Fixed (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you"))),
            RedirectDamage.chosenSource = Nothing,
            RedirectDamage.uses = Uses.Once,
            RedirectDamage.whatSource = Filter.HasBlockStatus BlockStatus.Unblocked,
            RedirectDamage.direction = DamageDirection.DealtTo,
            RedirectDamage.optional = False
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"from\":{\"type\":\"InSlot\",\"value\":\"target\"},\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"InSlot\",\"value\":\"you\"}},\"uses\":\"Once\",\"whatSource\":{\"type\":\"HasBlockStatus\",\"value\":\"Unblocked\"}} "
  -- Mirror Strike's "by target unblocked creature ... to its controller": the
  -- direction is written only beside DealtBy.
  Spec.it s "MkRedirectDamage, a targeted source" $
    CommonSpec.assertCodec
      s
      RedirectDamage.codec
      ( RedirectDamage.MkRedirectDamage
          { RedirectDamage.duration = Duration.UntilEndOfTurn,
            RedirectDamage.kind = Just DamageKind.Combat,
            RedirectDamage.amount = Nothing,
            RedirectDamage.from = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            RedirectDamage.whatRecipient = Nothing,
            RedirectDamage.whoRecipient = Just PlayerRelation.You,
            RedirectDamage.to = RedirectDestination.ControllerOf DamageDirection.DealtBy,
            RedirectDamage.chosenSource = Nothing,
            RedirectDamage.uses = Uses.Unlimited,
            RedirectDamage.whatSource = Filter.And [],
            RedirectDamage.direction = DamageDirection.DealtBy,
            RedirectDamage.optional = False
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"kind\":\"Combat\",\"from\":{\"type\":\"InSlot\",\"value\":\"target\"},\"whoRecipient\":\"You\",\"to\":{\"type\":\"ControllerOf\",\"value\":\"DealtBy\"},\"direction\":\"DealtBy\"} "
  -- Blood of the Martyr's "you may have that damage dealt to you instead": the
  -- flag is written only when True.
  Spec.it s "MkRedirectDamage, optional" $
    CommonSpec.assertCodec
      s
      RedirectDamage.codec
      ( RedirectDamage.MkRedirectDamage
          { RedirectDamage.duration = Duration.UntilEndOfTurn,
            RedirectDamage.kind = Nothing,
            RedirectDamage.amount = Nothing,
            RedirectDamage.from = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            RedirectDamage.whatRecipient = Nothing,
            RedirectDamage.whoRecipient = Nothing,
            RedirectDamage.to = RedirectDestination.Fixed (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you"))),
            RedirectDamage.chosenSource = Nothing,
            RedirectDamage.uses = Uses.Unlimited,
            RedirectDamage.whatSource = Filter.And [],
            RedirectDamage.direction = DamageDirection.DealtTo,
            RedirectDamage.optional = True
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"from\":{\"type\":\"InSlot\",\"value\":\"target\"},\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"InSlot\",\"value\":\"you\"}},\"optional\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RedirectDamage.codec
