{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.TokenMaking: which spells could create a token
-- (docs/decisions/which-spells-and-abilities-put-tokens-onto-the-battlefield.md),
-- and which tokens a card could (docs/decisions/which-tokens-a-card-creates.md).
-- What Mishra's Toy Workshop does with the answer is in data/scenarios.
module Parun.TokenMakingSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.TokenMaking as TokenMaking
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Printing as Printing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.TokenMaking" $ do
  let makes name = do
        printing <- S.printingOf s registry name
        let (oid, gs) = S.addHandCard printing S.alice (Setup.emptyGame S.bothPlayers)
        pure (TokenMaking.spellMakesTokens (const True) Nothing (Face.spell (S.combinedFace printing)) (Cost.asSpellProjected S.alice oid gs))
      counts name why = do
        answer <- makes name
        Spec.assertBool s answer (name <> ": " <> why)
      doesNot name why = do
        answer <- makes name
        Spec.assertBool s (not answer) (name <> ": " <> why)
  Spec.it s "CR 111.1 a spell counts for a token its instructions could create" $ do
    counts "Druid's Deliverance" "populates"
    counts "Assault on Osgiliath" "amasses"
    counts "Assimilate Essence" "incubates where a cost is paid"
    counts "Blessed Defiance" "creates an ability that makes one later"
    counts "Not Dead After All" "grants an ability that makes one"
    doesNot "Shock" "makes none"
  Spec.it s "CR 111.1 a permanent spell counts for a token made as it is cast or enters" $ do
    counts "Esgaroth Garrison" "recruits as it enters"
    counts "Batterskull" "living weapon, a keyword's ability"
    counts "Form of the Squirrel" "makes one as it enters, by no trigger"
    counts "Blight Herder" "makes them as it is cast"
    Foldable.for_ ["Bloated Processor", "Determined Iteration", "Chrome Host Seedshark"] (\name -> doesNot name "makes one only later")
  Spec.it s "CR 715.3 a Saga counts for its first chapter, and for any with read ahead" $ do
    counts "History of Benalia" "its first chapter makes one"
    counts "The Elder Dragon War" "read ahead can start at its third"
    doesNot "Age of Ultron" "its second makes one"
  -- CR 114.3: an emblem's abilities are what the ability getting it creates. A
  -- loyalty ability costs mana under Suppression Field.
  Spec.it s "CR 602.2b an activated ability counts by its own effects, an emblem's abilities among them" $ do
    liliana <- S.combinedFace <$> S.printingOf s registry "Liliana, the Last Hope"
    Spec.assertEqWith s "her -7 alone" (fmap (TokenMaking.abilityMakesTokens (Face.delayedAbilities liliana) Nothing) (Face.activatedAbilities liliana)) [False, False, True]
  -- docs/decisions/which-tokens-a-card-creates.md.
  Spec.it s "CR 111.1 a card creates the tokens of every face, ability and grant, and none its tokens do" $ do
    let frontName = CardName.unwrap . Face.name . NonEmpty.head . Card.faces
        creates name expected = do
          printing <- S.printingOf s registry name
          Spec.assertEqWith s name (fmap (fmap (Text.unpack . frontName)) (TokenMaking.cardTokens (Printing.card printing))) expected
    creates "Curious Pair" [Just "Food Token"]
    creates "Wolf's Quarry" [Just "Boar Token"]
    creates "Assault on Osgiliath" [Just "Orc Army Token"]
    creates "Esgaroth Garrison" [Just "Human Soldier Token"]
    creates "Batterskull" [Just "Phyrexian Germ Token"]
    creates "Earl of Squirrel" [Just "Squirrel Token"]
    creates "Varchild's War-Riders" [Just "Survivor Token"]
    creates "Chatterfang, Squirrel General" [Just "Squirrel Token"]
    creates "Liliana, the Last Hope" [Just "Zombie Token"]
    creates "Progenitor Mimic" [Nothing]
    creates "Auton Soldier" [Nothing]
    creates "Wire Surgeons" [Nothing]
    creates "Druid's Deliverance" [Nothing]
    creates "The Traveling Postman" [Nothing]
    Foldable.for_ ["Doubling Season", "Crafty Cutpurse", "Shock"] (\name -> creates name [])
