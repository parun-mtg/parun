{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordFamilySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeywordFamily as KeywordFamily

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeywordFamily" $ do
  Spec.it s "Hexproof" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Hexproof
      " \"Hexproof\" "

  Spec.it s "Landwalk" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Landwalk
      " \"Landwalk\" "

  Spec.it s "Protection" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Protection
      " \"Protection\" "

  Spec.it s "Trample" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Trample
      " \"Trample\" "

  Spec.it s "Buyback" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Buyback
      " \"Buyback\" "

  Spec.it s "Cycling" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Cycling
      " \"Cycling\" "

  Spec.it s "Flashback" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Flashback
      " \"Flashback\" "

  Spec.it s "BeamMeUp" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.BeamMeUp
      " \"BeamMeUp\" "

  Spec.it s "Plot" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Plot
      " \"Plot\" "

  Spec.it s "Foretell" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Foretell
      " \"Foretell\" "

  Spec.it s "Miracle" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Miracle
      " \"Miracle\" "

  Spec.it s "Morph" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Morph
      " \"Morph\" "

  Spec.it s "Amplify" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Amplify
      " \"Amplify\" "

  Spec.it s "Kicker" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Kicker
      " \"Kicker\" "

  Spec.it s "Convoke" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Convoke
      " \"Convoke\" "

  Spec.it s "Entwine" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Entwine
      " \"Entwine\" "

  Spec.it s "Bushido" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Bushido
      " \"Bushido\" "

  Spec.it s "Modular" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Modular
      " \"Modular\" "

  Spec.it s "Vanishing" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Vanishing
      " \"Vanishing\" "

  Spec.it s "Fading" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Fading
      " \"Fading\" "

  Spec.it s "Poisonous" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Poisonous
      " \"Poisonous\" "

  Spec.it s "Renown" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Renown
      " \"Renown\" "

  Spec.it s "Afterlife" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Afterlife
      " \"Afterlife\" "

  Spec.it s "Hideaway" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Hideaway
      " \"Hideaway\" "

  Spec.it s "Dredge" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Dredge
      " \"Dredge\" "

  Spec.it s "Soulshift" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Soulshift
      " \"Soulshift\" "

  Spec.it s "Ninjutsu" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Ninjutsu
      " \"Ninjutsu\" "

  Spec.it s "Ustujnin" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Ustujnin
      " \"Ustujnin\" "

  Spec.it s "Bloodthirst" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Bloodthirst
      " \"Bloodthirst\" "

  Spec.it s "Tribute" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Tribute
      " \"Tribute\" "

  Spec.it s "Reinforce" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Reinforce
      " \"Reinforce\" "

  Spec.it s "Ripple" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Ripple
      " \"Ripple\" "

  Spec.it s "Annihilator" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Annihilator
      " \"Annihilator\" "

  Spec.it s "Mobilize" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Mobilize
      " \"Mobilize\" "

  Spec.it s "Firebending" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Firebending
      " \"Firebending\" "

  Spec.it s "Flashforward" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Flashforward
      " \"Flashforward\" "
  Spec.it s "Fossilize" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Fossilize
      " \"Fossilize\" "
  Spec.it s "JumpStart" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.JumpStart
      " \"JumpStart\" "
  Spec.it s "Unearth" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Unearth
      " \"Unearth\" "

  Spec.it s "Augment" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Augment
      " \"Augment\" "
  Spec.it s "Motivate" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Motivate
      " \"Motivate\" "
  Spec.it s "Ransom" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Ransom
      " \"Ransom\" "

  Spec.it s "Embalm" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Embalm
      " \"Embalm\" "

  Spec.it s "Eternalize" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Eternalize
      " \"Eternalize\" "

  Spec.it s "LevelUp" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.LevelUp
      " \"LevelUp\" "

  Spec.it s "Outlast" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Outlast
      " \"Outlast\" "

  Spec.it s "Crew" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Crew
      " \"Crew\" "

  Spec.it s "Saddle" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Saddle
      " \"Saddle\" "

  Spec.it s "Fabricate" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Fabricate
      " \"Fabricate\" "

  -- CR 702.168a: the family CR 702.168d and CR 701.58d both name, "a face-down
  -- permanent you control with a disguise ability".
  Spec.it s "Disguise" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Disguise
      " \"Disguise\" "

  Spec.it s "Ward" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Ward
      " \"Ward\" "

  Spec.it s "Rampage" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Rampage
      " \"Rampage\" "

  Spec.it s "Frenzy" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Frenzy
      " \"Frenzy\" "

  Spec.it s "Afflict" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Afflict
      " \"Afflict\" "

  Spec.it s "MoreThanMeetsTheEye" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.MoreThanMeetsTheEye
      " \"MoreThanMeetsTheEye\" "

  Spec.it s "Toxic" $
    CommonSpec.assertCodec
      s
      KeywordFamily.codec
      KeywordFamily.Toxic
      " \"Toxic\" "

  -- The family tag and the written instance's tag share a name and must stay
  -- distinguishable on the wire: `"Toxic"` is CR 702.164's ability and
  -- `{"type":"Toxic","value":2}` is what a card prints. Pinned here rather than
  -- left to the Filter arms, since this is a property of the two keyword codecs
  -- and not of the atoms that carry them.
  Spec.it s "the family tag is not the instance's tag" $
    Spec.assertBool
      s
      (Codec.encode KeywordFamily.codec KeywordFamily.Toxic /= Common.tagged "Toxic" (Just (Value.integer 2)))
      "the toxic family is not toxic 2"
