{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.RulesText.
module Parun.RulesTextSpec where

import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.RulesText as RulesText
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordAction as KeywordAction
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.RulesText" $ do
  Spec.it s "CR 207.1 a word is whole, in either case, possessive or plural apart" $ do
    let has word = RulesText.hasWord (Text.pack word) . Text.pack
    Spec.assertEqWith s "artifact" (fmap (has "artifact") ["Destroy target artifact.", "Artifact spells", "the artifact's controller", "nonartifact creature", "artifacts"]) [True, True, True, False, False]
    Spec.assertEqWith s "Contraption" (has "Contraption" "assemble a contraption") True

  Spec.it s "CR 107.4 / 107.8 / 107.15 a symbol is no capital letter" $ do
    let count = RulesText.capitalLetters . Text.pack
    Spec.assertEqWith s "a mana symbol" (count "{T}: Add {G} or {W/P}.") 1
    Spec.assertEqWith s "a chapter symbol" (count "I, II \8212 Create a Vehicle.\nIII \8212 Draw a card.") 3
    Spec.assertEqWith s "a level symbol" (count "Level up {W}\nLEVEL 2-6\n3/3\nFirst strike\nLEVEL 7+\n4/4\nDouble strike") 3
    Spec.assertEqWith s "an X and a name" (count "Gets +X/+0, where X is Karn's power.") 4

  Spec.it s "CR 207.2 the ability words and keyword actions a text names" $ do
    let named names = Set.toList . RulesText.namesIn (Set.fromList (fmap (CardName.MkCardName . Text.pack) names)) . Text.pack
        says text expected = Spec.assertEqWith s text (named [] text) (fmap Text.pack expected)
    says "Landfall \8212 Whenever a land you control enters, scry 1. (Look and sacrifice.)" ["landfall", "scry"]
    says "Will of the council \8212 Each player votes." ["vote", "willofthecouncil"]
    says "Max speed \8212 This creature has menace." ["maxspeed"]
    says "\8734 \8212 Whenever this creature attacks, draw a card." ["infinity"]
    says "Legacy \8212 Before the game starts, choose a keyword or ability word and write it below." ["legacy"]
    -- CR 207.2d.
    says "Scry Ahead \8212 Draw a card." []
    says "Choose one \8212\n\8226 Destroy target creature.\n\8226 Delirium \8212 Mill a card." ["delirium", "destroy", "mill"]
    says "{T}: Add {G}. Creatures you control have double strike." []
    says "Put a charge counter on it. For each counter it had, draw a card." []
    says "You may counter that spell. Counters can't be put on it." ["counter"]
    says "Counter target spell." ["counter"]
    says "Spells can't be countered." ["counter"]
    says "You may cast it from exile." ["cast"]
    says "Exile target card." ["exile"]
    says "It enters tapped and attached to it. Activated abilities cost {1} less." []
    says "{T}: Tap target creature." ["tap"]
    says "It surveils 2, then manifests dread." ["manifestdread", "surveil"]
    says "The Ring tempts you." ["theringtemptsyou"]
    Spec.assertEqWith s "its own name" (named ["Fight Rigging"] "Fight Rigging deals 1 damage.") []
    Spec.assertEqWith s "its one-word name" (named ["Exile"] "Exile target creature.") [Text.pack "exile"]

  Spec.it s "CR 701 no two keyword actions share a phrase" $ do
    let every = foldMap RulesText.phrases [minBound .. maxBound :: KeywordAction.KeywordAction] <> RulesText.others
    Spec.assertEqWith s "repeated" (every List.\\ Set.toList (Set.fromList every)) []

  Spec.it s "CR 702.1 a keyword is its name, whatever its number or quality" $ do
    let named = Set.toList . RulesText.keywordNames . Map.fromList . fmap (\keyword -> (keyword, 1))
        walk = Keyword.Landwalk . Filter.HasSubtype . Subtype.Listed
    Spec.assertEqWith s "landwalks" (named [walk ListedSubtype.Island, walk ListedSubtype.Swamp]) [Text.pack "landwalk"]
    Spec.assertEqWith s "toxic" (named [Keyword.Toxic 1, Keyword.Toxic 3, Keyword.FirstStrike]) (fmap Text.pack ["firststrike", "toxic"])
    Spec.assertEqWith s "partner" (named [Keyword.Partner, Keyword.PartnerWith (CardName.MkCardName (Text.pack "Pir, Imaginative Rascal")), Keyword.PartnerText minBound]) [Text.pack "partner"]

  Spec.it s "CR 612.1 a changed word keeps its capital and its plural" $ do
    let swap from to = Text.unpack . RulesText.reworded [(from, to)] . Text.pack
        creature = TextWord.SubtypeWord . Subtype.Listed
    Spec.assertEqWith s "a creature type" (swap (creature ListedSubtype.Goblin) (creature ListedSubtype.TimeLord) "Goblins and a Goblin") "Time Lords and a Time Lord"
    Spec.assertEqWith s "a word holding the old one" (swap (creature ListedSubtype.Plant) (creature ListedSubtype.PowerPlant) "a Plant") "a Power-Plant"
    Spec.assertEqWith s "a card type" (swap (TextWord.CardTypeWord CardType.Sorcery) (TextWord.CardTypeWord CardType.Instant) "Sorcery spells, a sorcery") "Instant spells, a instant"

  Spec.it s "CR 207.1 a face prints its own text, and a card none is stamped on its keywords" $ do
    angel <- S.printingOf s registry "Serra Angel"
    let face = S.combinedFace angel
    Spec.assertEqWith s "printed" (Just (RulesText.ofFace face)) (Face.oracleText face)
    Spec.assertEqWith s "listed" (RulesText.ofFace face {Face.oracleText = Nothing, Face.keywords = Map.fromList [(Keyword.FirstStrike, 1), (Keyword.Flying, 1)]}) (Text.pack "First strike, flying")
