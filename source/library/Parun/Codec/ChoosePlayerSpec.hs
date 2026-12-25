{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePlayerSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoosePlayer as ChoosePlayer
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChoosePlayer" $ do
  -- CR 608.2d's two printed sentences, so the pair catches a codec that read
  -- the scope off anything but the wire.
  Spec.it s "MkChoosePlayer, an opponent (Skullwinder)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "opponent"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = False,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\"} "
  Spec.it s "MkChoosePlayer, a player (Stadium Vendors)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = False,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"scope\":{\"type\":\"AnyPlayer\"},\"slot\":\"chosen\"} "
  Spec.it s "MkChoosePlayer, a different opponent (Dack Fayden, Helping Hand)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "opponent"),
            ChoosePlayer.excluding = Just (SlotName.MkSlotName (Text.pack "thoseChosenForOthers")),
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = False,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"excluding\":\"thoseChosenForOthers\",\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\"} "
  Spec.it s "MkChoosePlayer, a player to attach to (Curse of Leeches)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "player"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Just (SlotName.MkSlotName (Text.pack "self")),
            ChoosePlayer.linked = False,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"attaching\":\"self\",\"scope\":{\"type\":\"AnyPlayer\"},\"slot\":\"player\"} "
  Spec.it s "MkChoosePlayer, the source's chosen player (Imprison This Insolent Wretch)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "opponent"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = True,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"linked\":true,\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\"} "
  Spec.it s "MkChoosePlayer, an opponent chosen in secret (Stalking Leonin)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "opponent"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = True,
            ChoosePlayer.secret = True,
            ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"linked\":true,\"scope\":{\"type\":\"Opponent\"},\"secret\":true,\"slot\":\"opponent\"} "
  Spec.it s "a secret choice that isn't linked is refused" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode ChoosePlayer.codec =<< Common.parse (Text.pack " {\"scope\":{\"type\":\"Opponent\"},\"secret\":true,\"slot\":\"opponent\"} ")))
      "nothing else could reveal it"
  Spec.it s "MkChoosePlayer, a player the target opponent chooses (Choose Your Champion)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "champion"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = False,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"chooser\":{\"type\":\"InSlot\",\"value\":\"target\"},\"scope\":{\"type\":\"AnyPlayer\"},\"slot\":\"champion\"} "
  Spec.it s "MkChoosePlayer, one of that player's opponents (Shared Fate)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayer.who = Nothing,
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "victim"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = False,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer")),
            ChoosePlayer.perspective = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))
          }
      )
      " {\"chooser\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"perspective\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"scope\":{\"type\":\"Opponent\"},\"slot\":\"victim\"} "
  Spec.it s "MkChoosePlayer, an opponent who controls more lands than you (Boreas Charger)" $
    CommonSpec.assertCodec
      s
      ChoosePlayer.codec
      ( ChoosePlayer.MkChoosePlayer
          { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayer.who = Just (Filter.Controls (ControlMargin.MoreThanYou 1) (Filter.HasCardType CardType.Land)),
            ChoosePlayer.slot = SlotName.MkSlotName (Text.pack "opponent"),
            ChoosePlayer.excluding = Nothing,
            ChoosePlayer.attaching = Nothing,
            ChoosePlayer.linked = False,
            ChoosePlayer.secret = False,
            ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
            ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
          }
      )
      " {\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\",\"who\":{\"type\":\"Controls\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"margin\":{\"type\":\"MoreThanYou\",\"value\":1}}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChoosePlayer.codec
