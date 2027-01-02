{-# LANGUAGE Safe #-}

module Parun.Codec.CreateSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Create as Create
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.SlotName as SlotName

-- | The @card@ and @ability@ parameters are instantiated at 'Text.Text': this
-- codec reaches them only through the supplied codecs, so any type proves the
-- shape.
codec :: Codec.Codec (Create.Create Text.Text Text.Text)
codec = Create.codec Common.text Common.text

-- CR 111.2's default creator under CR 109.5, which every case but the last
-- elides.
you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

plain :: EntryRiders.EntryRiders Quantity.Quantity Text.Text
plain =
  EntryRiders.defaultValue

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Create" $ do
  -- CR 111.1 with no rider, no slot and CR 111.2's default creator: two keys,
  -- which is most tokens in the pool.
  Spec.it s "MkCreate, every default elided" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 2,
            Create.card = Text.pack "Spirit Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Spirit Token\"} "
  -- CR 701.16a: an investigate writes its flag; any other Create elides it.
  Spec.it s "MkCreate, an investigate" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Clue Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = True,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Clue Token\",\"investigate\":true} "
  -- The slot alone.
  Spec.it s "MkCreate, slot alone" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Spirit Token",
            Create.riders = plain,
            Create.slot = Just (SlotName.MkSlotName (Text.pack "token")),
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Spirit Token\",\"slot\":\"token\"} "
  -- CR 110.5b's riders alone.
  Spec.it s "MkCreate, riders alone" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 2,
            Create.card = Text.pack "Spirit Token",
            Create.riders = plain {EntryRiders.attacking = Just EntryAttack.Chosen},
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Spirit Token\",\"riders\":{\"attacking\":{\"type\":\"Chosen\"}}} "
  -- CR 111.2's creator alone, the key a card writes when the sentence names
  -- somebody other than "you".
  Spec.it s "MkCreate, a creator other than you" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Centaur Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "victim")),
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Centaur Token\",\"creator\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"victim\"}}} "
  Spec.it s "MkCreate, linked to its source" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Tetravite Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = True,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Tetravite Token\",\"linked\":true} "
  -- The die the token is, alone (Pippa, Duchess of Dice).
  Spec.it s "MkCreate, a token that is a die" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Die Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Just ShownDie.MkShownDie {ShownDie.sides = 6, ShownDie.result = Quantity.InSlot (SlotName.MkSlotName (Text.pack "result"))},
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Die Token\",\"die\":{\"sides\":6,\"result\":{\"type\":\"InSlot\",\"value\":\"result\"}}} "
  -- The objects lending their triggered abilities, alone (The Book of Vile
  -- Darkness).
  Spec.it s "MkCreate, a token with the triggered abilities of the exiled cards" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Vecna",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))),
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Vecna\",\"triggeredAbilitiesOf\":{\"type\":\"InSlot\",\"value\":\"exiled\"}} "
  -- CR 701.53a's keyword action performed several times (Glissa, Herald of
  -- Predation).
  Spec.it s "MkCreate, tokens made one at a time" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 2,
            Create.card = Text.pack "Incubator Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = True,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Incubator Token\",\"individually\":true} "
  -- "And name it" (A Girl and Her Dogs).
  Spec.it s "MkCreate, a token its creator names" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Dog Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = True,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Dog Token\",\"named\":true} "
  -- CR 608.2f's several kinds in one action (Bestial Menace).
  Spec.it s "MkCreate, a token that is a commander where its source is" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Dog Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [],
            Create.named = False,
            Create.alsoCommander = True
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Dog Token\",\"alsoCommander\":true} "
  -- CR 608.2f's several kinds in one action (Bestial Menace).
  Spec.it s "MkCreate, two kinds of token" $
    CommonSpec.assertCodec
      s
      codec
      ( Create.MkCreate
          { Create.quantity = Quantity.Literal 1,
            Create.card = Text.pack "Snake Token",
            Create.riders = plain,
            Create.slot = Nothing,
            Create.creator = you,
            Create.linked = False,
            Create.investigate = False,
            Create.die = Nothing,
            Create.triggeredAbilitiesOf = Nothing,
            Create.individually = False,
            Create.also = [CreatePart.MkCreatePart (Quantity.Literal 2) (Text.pack "Wolf Token")],
            Create.named = False,
            Create.alsoCommander = False
          }
      )
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Snake Token\",\"also\":[{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Wolf Token\"}]} "
  let refuses extra =
        Spec.assertBool
          s
          (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack ("{\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Snake Token\",\"also\":[{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Wolf Token\"}]" <> extra <> "}"))))
          "expected a decode failure"
  -- Unprinted: further kinds beside a field that speaks of one, so refused.
  Spec.it s "rejects also beside investigate" $ refuses ",\"investigate\":true"
  Spec.it s "rejects also beside individually" $ refuses ",\"individually\":true"
  Spec.it s "rejects also beside named" $ refuses ",\"named\":true"
  Spec.it s "rejects also beside alsoCommander" $ refuses ",\"alsoCommander\":true"
  Spec.it s "rejects several tokens named" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Dog Token\",\"named\":true}")))
      "expected a decode failure"
  Spec.it s "rejects also beside die" $ refuses ",\"die\":{\"sides\":6,\"result\":{\"type\":\"Literal\",\"value\":3}}"
  Spec.it s "rejects also beside triggeredAbilitiesOf" $ refuses ",\"triggeredAbilitiesOf\":{\"type\":\"InSlot\",\"value\":\"exiled\"}"
  Spec.it s "rejects also beside characteristics" $ refuses ",\"riders\":{\"characteristics\":[{\"type\":\"ChosenColor\",\"value\":\"Replace\"}]}"
  Spec.it s "rejects also beside attachedTo" $ refuses ",\"riders\":{\"attachedTo\":{\"type\":\"Specified\",\"value\":\"target\"}}"
