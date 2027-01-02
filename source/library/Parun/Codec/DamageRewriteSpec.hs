{-# LANGUAGE Safe #-}

module Parun.Codec.DamageRewriteSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.DamageRewrite as DamageRewrite
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CeilingSpan as CeilingSpan
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamageRewrite" $ do
  Spec.it s "PreventAll" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      DamageRewrite.PreventAll
      " {\"type\":\"PreventAll\"} "
  -- CR 122.1c's prevention half. Minted from a permanent's shield counters and
  -- never authored on a card, so this codec is the only place its wire form is
  -- pinned.
  Spec.it s "PreventRemovingShieldCounter" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      DamageRewrite.PreventRemovingShieldCounter
      " {\"type\":\"PreventRemovingShieldCounter\"} "
  -- Rock Hydra's prevention, naming the kind of counter it spends.
  Spec.it s "PreventRemovingCounters" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.PreventRemovingCounters CounterKind.PlusOnePlusOne)
      " {\"type\":\"PreventRemovingCounters\",\"value\":{\"type\":\"PlusOnePlusOne\"}} "
  -- CR 615.7's shield, whose Natural is what REMAINS of it. Baked by Resolve's
  -- PreventNextDamage arm and never authored on a card, so this codec is the
  -- only place the wire form is pinned.
  Spec.it s "PreventNext" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.PreventNext 4)
      " {\"type\":\"PreventNext\",\"value\":4} "
  -- CR 615.10's static shield, whose Natural is what SURVIVES it -- the one
  -- Temple Altisaur prints.
  Spec.it s "PreventAllBut" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.PreventAllBut 1)
      " {\"type\":\"PreventAllBut\",\"value\":1} "
  -- CR 702.64a's ceiling, the arm above read from the other end: the amount is
  -- what is PREVENTED rather than what survives. A Quantity, read at each event
  -- (Shield of the Avatar's count); absorb's is a literal.
  Spec.it s "PreventUpTo" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.PreventUpTo CeilingSpan.EachRecipient Nothing (Quantity.Literal 1))
      " {\"type\":\"PreventUpTo\",\"value\":{\"amount\":{\"type\":\"Literal\",\"value\":1}}} "
  -- Cover of Winter's one ceiling over every recipient of a source's damage.
  Spec.it s "PreventUpTo AcrossRecipients" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.PreventUpTo CeilingSpan.AcrossRecipients Nothing (Quantity.Literal 1))
      " {\"type\":\"PreventUpTo\",\"value\":{\"amount\":{\"type\":\"Literal\",\"value\":1},\"span\":\"AcrossRecipients\"}} "
  -- Tornellan Protector's one random ceiling over every source's damage.
  Spec.it s "PreventUpTo drawn AcrossSources" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.PreventUpTo CeilingSpan.AcrossSources (Just 1) (Quantity.Literal 3))
      " {\"type\":\"PreventUpTo\",\"value\":{\"amount\":{\"type\":\"Literal\",\"value\":3},\"drawnFrom\":1,\"span\":\"AcrossSources\"}} "
  -- CR 615.1a / 107.1a: Gisela, Blade of Goldnight's half, rounded up.
  Spec.it s "PreventHalf" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.PreventHalf Rounding.Up)
      " {\"type\":\"PreventHalf\",\"value\":\"Up\"} "
  -- CR 614.1a: a flat instead-amount.
  Spec.it s "Scale, Exactly" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.Scale (Scaling.Exactly (Quantity.Literal 4)))
      " {\"type\":\"Scale\",\"value\":{\"type\":\"Exactly\",\"value\":{\"type\":\"Literal\",\"value\":4}}} "
  -- A doubling, which is Scaling's Multiply 2.
  Spec.it s "Scale" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.Scale (Scaling.Multiply 2))
      " {\"type\":\"Scale\",\"value\":{\"type\":\"Multiply\",\"value\":2}} "
  Spec.it s "AddDieRoll" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.AddDieRoll 6)
      " {\"type\":\"AddDieRoll\",\"value\":6} "
  -- CR 614.9's redirection. Baked by Resolve's RedirectDamage arm and never
  -- authored on a card -- card data cannot name an ObjectId -- so this codec is
  -- the replay path's, not a card's.
  Spec.it s "Redirect" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.Redirect (RedirectDestination.Fixed (Recipient.ToCreature (ObjectId.MkObjectId 7))))
      " {\"type\":\"Redirect\",\"value\":{\"type\":\"Fixed\",\"value\":{\"type\":\"ToCreature\",\"value\":7}}} "
  -- Redirect with CR 615.7's countdown (Harm's Way); the replay path's, as
  -- Redirect's is.
  Spec.it s "RedirectNext" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.RedirectNext 2 (RedirectDestination.Fixed (Recipient.ToCreature (ObjectId.MkObjectId 7))))
      " {\"type\":\"RedirectNext\",\"value\":{\"remaining\":2,\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"ToCreature\",\"value\":7}}}} "
  -- CR 614.9's redirection with a PRINTED destination (Pariah's "dealt to
  -- enchanted creature instead"). The authored twin of Redirect above, so this
  -- wire form IS a card's.
  Spec.it s "RedirectMatching" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.RedirectMatching Filter.IsHostOfSource)
      " {\"type\":\"RedirectMatching\",\"value\":{\"type\":\"IsHostOfSource\"}} "
  -- CR 614.1a: the rewrite that runs an effect in the damage's place --
  -- Kill-Suit Cultist's "destroy that creature instead", over the slot its own
  -- ability targeted.
  Spec.it s "RunEffects (Kill-Suit Cultist)" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.RunEffects (Seq.fromList [Effect.Type.Destroy (Destroy.MkDestroy (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "creature"))) Regenerability.Regenerable Nothing Nothing Nothing)]) Seq.empty)
      " {\"type\":\"RunEffects\",\"value\":{\"effects\":[{\"type\":\"Destroy\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"creature\"},\"regenerability\":\"Regenerable\"}}]}} "
  -- CR 118.12: Nefarious Lich's "If you can't, you lose the game" after them.
  Spec.it s "RunEffects with ifCant (Nefarious Lich)" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DamageRewrite.RunEffects (Seq.fromList [Effect.Type.Proliferate Nothing]) (Seq.fromList [Effect.Type.LoseGame (PlayerRef.Relative PlayerRelation.You)]))
      " {\"type\":\"RunEffects\",\"value\":{\"effects\":[{\"type\":\"Proliferate\"}],\"ifCant\":[{\"type\":\"LoseGame\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}]}} "
  Spec.it s "TurnFaceUp" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      DamageRewrite.TurnFaceUp
      " {\"type\":\"TurnFaceUp\"} "
  Spec.it s "AlsoToSourceController" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      DamageRewrite.AlsoToSourceController
      " {\"type\":\"AlsoToSourceController\"} "
  Spec.it s "HealSourceFirst" $
    CommonSpec.assertCodec
      s
      (DamageRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      DamageRewrite.HealSourceFirst
      " {\"type\":\"HealSourceFirst\"} "
