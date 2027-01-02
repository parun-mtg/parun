{-# LANGUAGE Safe #-}

module Parun.Codec.CardSpec where

import qualified Data.Either as Either
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TypeLine as TypeLine

-- Fixtures --------------------------------------------------------------------
--
-- Only the CONTAINER is exercised here -- how faces and the layout are written
-- and read back. Every case about what one face carries lives in
-- Parun.Codec.FaceSpec.

-- Every field at the value Parun.Codec.Face's decoder defaults it to, so a case
-- only writes the fields it is about.
bareFace :: CardName.CardName -> Face.Face Card.Card
bareFace n =
  Face.MkFace
    { Face.name = n,
      Face.oracleText = Nothing,
      Face.manaCost = Nothing,
      Face.typeLine = TypeLine.MkTypeLine Set.empty Set.empty [],
      Face.power = Nothing,
      Face.toughness = Nothing,
      Face.loyalty = Nothing,
      Face.defense = Nothing,
      Face.startingIntensity = Nothing,
      Face.vanguard = Nothing,
      Face.canBeYourCommander = False,
      Face.commanderLife = Nothing,
      Face.claimsStartingPlayer = False,
      Face.hidesCommanders = False,
      Face.additionalHand = Nothing,
      Face.startingHandSize = Nothing,
      Face.anteOnly = False,
      Face.circles = 0,
      Face.deckOptions = Nothing,
      Face.deckLimit = Nothing,
      Face.banned = False,
      Face.deckRules = Set.empty,
      Face.pregameExile = Nothing,
      Face.draftAbilities = [],
      Face.countsAsNamedFor = Set.empty,
      Face.countsAsCreatures = Nothing,
      Face.keywords = Map.empty,
      Face.colorIndicator = Set.empty,
      Face.characteristicPT = Nothing,
      Face.characteristicColors = Nothing,
      Face.staticAbilities = [],
      Face.spell = Face.defaultSpell,
      Face.activatedAbilities = [],
      Face.replacementEffects = [],
      Face.triggeredAbilities = [],
      Face.delayedAbilities = Map.empty,
      Face.lentKeywords = [],
      Face.rooms = Seq.empty,
      Face.dungeonEntryQuality = Nothing,
      Face.castingPermissions = [],
      Face.castingRestrictions = [],
      Face.enchant = [],
      Face.counterability = Counterability.Counterable,
      Face.copyability = Copyability.Copyable,
      Face.castingCosts = CastingCosts.none,
      Face.modeCosts = Map.empty,
      Face.modeChooser = PlayerRelation.You,
      Face.maximumX = [],
      Face.minimumX = 0,
      Face.definedX = Nothing,
      Face.chosenPlayer = Nothing,
      Face.playerAbilities = [],
      Face.blockRequirements = [],
      Face.blockPermissions = [],
      Face.attackRequirements = [],
      Face.combatRestrictions = [],
      Face.objectRestrictions = [],
      Face.untapRestrictions = [],
      Face.attachRestrictions = [],
      Face.counterRestrictions = [],
      Face.keywordCostRestrictions = [],
      Face.targetRestrictions = [],
      Face.rulePermissions = [],
      Face.activationProhibitions = [],
      Face.entryRestrictions = [],
      Face.attackCosts = [],
      Face.blockCosts = [],
      Face.counterLimits = [],
      Face.mulliganActions = [],
      Face.openingHandActions = [],
      Face.gameStartActions = [],
      Face.specialActions = []
    }

-- | A basic land, which is what every file in the corpus but @wax-wane.json@
-- looks like: one face, and no "layout" key.
mountainCard :: Card.Card
mountainCard =
  Card.MkCard
    { Card.layout = Layout.Normal,
      Card.synthetic = False,
      Card.unCard = False,
      Card.variant = Nothing,
      Card.faces =
        NonEmpty.singleton
          (bareFace (CardName.MkCardName (Text.pack "Mountain")))
            { Face.typeLine =
                TypeLine.MkTypeLine
                  (Set.singleton (Supertype.Listed ListedSupertype.Basic))
                  (Set.singleton CardType.Land)
                  [Subtype.Listed ListedSubtype.Mountain]
            }
    }

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Card" $ do
  -- "faces" is the only required key: CR 709-723's Normal is the absence of a
  -- card saying otherwise, so every single-face file says nothing about layout.
  Spec.it s "a single-face card carries only faces, and no layout key" $
    CommonSpec.assertCodec
      s
      Card.codec
      mountainCard
      " {\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}]} "
  Spec.it s "a card with two faces round-trips, and layout is omitted when Normal" $ do
    let face n =
          (bareFace (CardName.MkCardName (Text.pack n)))
            { Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Instant) []
            }
        card =
          Card.MkCard
            { Card.layout = Layout.Normal,
              Card.synthetic = False,
              Card.unCard = False,
              Card.variant = Nothing,
              Card.faces = face "Wax" :| [face "Wane"]
            }
    -- assertJsonCodec rather than a bare encode-then-decode round trip: only
    -- pinning the literal proves the "layout" key is ABSENT for Normal, which a
    -- round trip through the defaulting decoder could not see.
    CommonSpec.assertCodec
      s
      Card.codec
      card
      " {\"faces\":[{\"name\":\"Wax\",\"typeLine\":{\"types\":[\"Instant\"]}},{\"name\":\"Wane\",\"typeLine\":{\"types\":[\"Instant\"]}}]} "
  Spec.it s "a synthetic card says so, after its faces" $
    CommonSpec.assertCodec
      s
      Card.codec
      mountainCard {Card.synthetic = True}
      " {\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}],\"synthetic\":true} "
  Spec.it s "an Un-card says so, after its faces" $
    CommonSpec.assertCodec
      s
      Card.codec
      mountainCard {Card.unCard = True}
      " {\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}],\"unCard\":true} "
  Spec.it s "a card sharing another's name says what tells it apart, after its faces" $
    CommonSpec.assertCodec
      s
      Card.codec
      mountainCard {Card.variant = Just (Text.pack "playtest")}
      " {\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}],\"variant\":\"playtest\"} "
  -- Omission is permitted on input, never required: a file that spells the
  -- default out must still load.
  Spec.it s "a card that spells its layout out still decodes" $
    CommonSpec.assertFromJson
      s
      (Codec.decode Card.codec)
      " {\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}],\"layout\":{\"type\":\"Normal\"}} "
      mountainCard
  -- Where the at-least-one-face invariant is enforced: Card.faces is a NonEmpty
  -- so that Parun.Engine.Card.combined can be total, and Common.nonEmpty is
  -- the only gate a file passes through to get there.
  Spec.it s "a card with no faces is rejected rather than decoded" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"faces\":[]} ") >>= Codec.decode Card.codec))
      "expected an empty faces array to fail to decode"
