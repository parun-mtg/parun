{-# LANGUAGE Safe #-}

module Parun.Codec.GrantPlayFromExileSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GrantPlayFromExile" $ do
  -- Victor Mancha, Runaway's grant: a permission that says nothing about mana,
  -- so neither rider key is present in either direction.
  Spec.it s "MkGrantPlayFromExile, an ordinary permission omits the rider" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"}} "
  -- Dire Fleet Daredevil's: CR 118.14's clause written out.
  Spec.it s "MkGrantPlayFromExile, CR 118.14's rider" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AnyType,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"spending\":\"AnyType\"} "
  -- Extract Power's: CR 118.9's waiver written out, and no CR 118.14 rider --
  -- the two ride the same grant and no card in the pool prints both.
  Spec.it s "MkGrantPlayFromExile, CR 118.9's waiver" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.Indefinite,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])),
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"Indefinite\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]}} "
  -- Elkin Lair's: CR 601.3's permission for a seat a slot holds rather than for
  -- the resolving controller, and no other rider.
  Spec.it s "MkGrantPlayFromExile, CR 601.3's grantee" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer")),
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"player\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"}} "
  -- Ragavan, Nimble Pilferer's "you may cast that card": CR 601.3's Cast verb,
  -- written out against the Play default.
  Spec.it s "MkGrantPlayFromExile, a cast-only permission" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Cast,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"verb\":\"Cast\"} "
  Spec.it s "a missing player, spending, alternativeCost, condition, verb, increase, landEnters or zone key decodes as the default" $
    CommonSpec.assertFromJson
      s
      (Codec.decode GrantPlayFromExile.codec)
      "{\"duration\":{\"type\":\"Indefinite\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"}}"
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.Indefinite,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
  -- Hama, the Bloodbender's: CR 118.9's waterbend alternative, open only
  -- during the holder's turn.
  Spec.it s "MkGrantPlayFromExile, a waterbend during your turn" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.Indefinite,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Just (PermissionCost.PayManaValue ManaValuePayment.Waterbend),
            GrantPlayFromExile.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly (Quantity.Literal 1))),
            GrantPlayFromExile.verb = PermissionVerb.Cast,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"Indefinite\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"alternativeCost\":{\"type\":\"PayManaValue\",\"value\":\"Waterbend\"},\"condition\":{\"type\":\"Compares\",\"value\":{\"comparison\":\"Exactly\",\"measured\":{\"type\":\"IsActivePlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"threshold\":{\"type\":\"Literal\",\"value\":1}}},\"verb\":\"Cast\"} "
  -- Lightstall Inquisitor's: CR 601.2f's increase and CR 614.1d's tapped entry
  -- written out.
  Spec.it s "MkGrantPlayFromExile, Lightstall Inquisitor's riders" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.Indefinite,
            GrantPlayFromExile.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "opponent")),
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 1,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Tapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"Indefinite\"},\"player\":{\"type\":\"InSlot\",\"value\":\"opponent\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"increase\":1,\"landEnters\":\"Tapped\"} "
  -- March of Reckless Joy's: CR 601.3's "up to two of those cards" written out.
  -- Mavinda, Students' Advocate's: CR 601.2f's increase, waived by a target.
  Spec.it s "MkGrantPlayFromExile, Mavinda, Students' Advocate's waivable increase" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Cast,
            GrantPlayFromExile.increase = 8,
            GrantPlayFromExile.increaseUnless = Just (Filter.HasCardType CardType.Creature),
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Graveyard,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"verb\":\"Cast\",\"increase\":8,\"increaseUnless\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"zone\":\"Graveyard\"} "
  Spec.it s "MkGrantPlayFromExile, March of Reckless Joy's limit" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfYourNextTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Just (PlayAllowance.Plays 2),
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfYourNextTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"upTo\":{\"type\":\"Plays\",\"value\":2}} "
  -- Durnan of the Yawning Portal's: CR 400.7h's "that spell has undaunted".
  Spec.it s "MkGrantPlayFromExile, a permission giving its spell a keyword" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.Indefinite,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Cast,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [Keyword.Undaunted],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"Indefinite\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"verb\":\"Cast\",\"keywords\":[{\"type\":\"Undaunted\"}]} "
  -- Jace, Telepath Unbound's: CR 601.3's "from your graveyard" written out.
  Spec.it s "MkGrantPlayFromExile, a graveyard permission" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Cast,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Graveyard,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"verb\":\"Cast\",\"zone\":\"Graveyard\"} "
  -- CR 601.3e's quality of the spell, Vivien, Champion of the Wilds'.
  Spec.it s "MkGrantPlayFromExile, Vivien, Champion of the Wilds' creature spells" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Cast,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Untapped,
            GrantPlayFromExile.spellEnters = TapState.Untapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Exile,
            GrantPlayFromExile.matching = Filter.HasCardType CardType.Creature,
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"verb\":\"Cast\",\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Kaldring, the Rimestaff's: whatever is played enters tapped.
  Spec.it s "MkGrantPlayFromExile, Kaldring, the Rimestaff's riders" $
    CommonSpec.assertCodec
      s
      GrantPlayFromExile.codec
      ( GrantPlayFromExile.MkGrantPlayFromExile
          { GrantPlayFromExile.duration = Duration.UntilEndOfTurn,
            GrantPlayFromExile.player = PlayerRef.Relative PlayerRelation.You,
            GrantPlayFromExile.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            GrantPlayFromExile.spending = ManaSpending.AsProduced,
            GrantPlayFromExile.alternativeCost = Nothing,
            GrantPlayFromExile.condition = Nothing,
            GrantPlayFromExile.verb = PermissionVerb.Play,
            GrantPlayFromExile.increase = 0,
            GrantPlayFromExile.increaseUnless = Nothing,
            GrantPlayFromExile.landEnters = TapState.Tapped,
            GrantPlayFromExile.spellEnters = TapState.Tapped,
            GrantPlayFromExile.upTo = Nothing,
            GrantPlayFromExile.keywords = [],
            GrantPlayFromExile.zone = GrantZone.Graveyard,
            GrantPlayFromExile.matching = Filter.And [],
            GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"landEnters\":\"Tapped\",\"spellEnters\":\"Tapped\",\"zone\":\"Graveyard\"} "
