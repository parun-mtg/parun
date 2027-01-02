{-# LANGUAGE Safe #-}

module Parun.Codec.TokenRSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.TokenR as TokenR
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.TokenKinds as TokenKinds
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TypeLine as TypeLine

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TokenR" $ do
  let codec = TokenR.codec Card.codec Common.natural
  -- CR 614.16: Doubling Season doubles the tokens you create.
  Spec.it s "MkTokenR" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False},
            TokenR.scaling = Just (Scaling.Multiply 2),
            TokenR.plus = Nothing,
            TokenR.underYourControl = False,
            TokenR.optional = False
          }
      )
      " {\"matching\":{\"whose\":{\"type\":\"You\"}},\"scaling\":{\"type\":\"Multiply\",\"value\":2}} "
  -- CR 616.1b: Crafty Cutpurse takes the tokens an opponent would have.
  Spec.it s "a change of control" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.Opponent, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False},
            TokenR.scaling = Nothing,
            TokenR.plus = Nothing,
            TokenR.underYourControl = True,
            TokenR.optional = False
          }
      )
      " {\"matching\":{\"whose\":{\"type\":\"Opponent\"}},\"underYourControl\":true} "
  -- CR 614.1a: Queen Allenal of Ruadach appends a token and scales nothing.
  Spec.it s "an append with no scaling" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.HasCardType CardType.Creature, TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False},
            TokenR.scaling = Nothing,
            TokenR.plus = Just (TokenPlus.One soldier),
            TokenR.underYourControl = False,
            TokenR.optional = False
          }
      )
      " {\"matching\":{\"whose\":{\"type\":\"You\"},\"whatToken\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"plus\":{\"type\":\"One\",\"value\":{\"faces\":[{\"name\":\"Soldier Token\",\"typeLine\":{\"types\":[\"Creature\"]}}]}}} "
  -- CR 614.1a: Chatterfang, Squirrel General appends one per token created.
  Spec.it s "an append sized by the event" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False},
            TokenR.scaling = Nothing,
            TokenR.plus = Just (TokenPlus.ThatMany soldier),
            TokenR.underYourControl = False,
            TokenR.optional = False
          }
      )
      " {\"matching\":{\"whose\":{\"type\":\"You\"}},\"plus\":{\"type\":\"ThatMany\",\"value\":{\"faces\":[{\"name\":\"Soldier Token\",\"typeLine\":{\"types\":[\"Creature\"]}}]}}} "
  -- CR 614.1a: Draconic Visitor swaps the matched tokens for its own.
  Spec.it s "a substitute" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.HasCardType CardType.Artifact, TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False},
            TokenR.scaling = Nothing,
            TokenR.plus = Just (TokenPlus.Instead (TokenKinds.OneOf (soldier :| []))),
            TokenR.underYourControl = False,
            TokenR.optional = False
          }
      )
      " {\"matching\":{\"whose\":{\"type\":\"You\"},\"whatToken\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"plus\":{\"type\":\"Instead\",\"value\":{\"type\":\"OneOf\",\"value\":[{\"faces\":[{\"name\":\"Soldier Token\",\"typeLine\":{\"types\":[\"Creature\"]}}]}]}}} "
  -- CR 614.1a: Academy Manufactor makes every kind it lists.
  Spec.it s "a substitute of each kind" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.HasCardType CardType.Artifact, TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False},
            TokenR.scaling = Nothing,
            TokenR.plus = Just (TokenPlus.Instead (TokenKinds.EachOf (soldier :| []))),
            TokenR.underYourControl = False,
            TokenR.optional = False
          }
      )
      " {\"matching\":{\"whose\":{\"type\":\"You\"},\"whatToken\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"plus\":{\"type\":\"Instead\",\"value\":{\"type\":\"EachOf\",\"value\":[{\"faces\":[{\"name\":\"Soldier Token\",\"typeLine\":{\"types\":[\"Creature\"]}}]}]}}} "
  -- CR 614.1a / 707.2: Mirrormind Crown's optional, once-a-turn copies.
  Spec.it s "an optional first-each-turn substitute of copies" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = True},
            TokenR.scaling = Nothing,
            TokenR.plus = Just (TokenPlus.InsteadCopies (Filter.HasCardType CardType.Creature)),
            TokenR.underYourControl = False,
            TokenR.optional = True
          }
      )
      " {\"matching\":{\"whose\":{\"type\":\"You\"},\"firstEachTurn\":true},\"plus\":{\"type\":\"InsteadCopies\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"optional\":true} "
  -- CR 614.1a: Dockbreacher, past the first each turn. (the effect codec is a stand-in)
  Spec.it s "effects run in place of tokens past the first" $
    CommonSpec.assertCodec
      s
      codec
      ( TokenR.MkTokenR
          { TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.Opponent, TokenPattern.whose = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False},
            TokenR.scaling = Nothing,
            TokenR.plus = Just (TokenPlus.RunEffects 1 (Seq.fromList [7])),
            TokenR.underYourControl = False,
            TokenR.optional = False
          }
      )
      " {\"matching\":{\"creator\":{\"type\":\"Opponent\"}},\"plus\":{\"type\":\"RunEffects\",\"value\":{\"beyond\":1,\"effects\":[7]}}} "

-- A one-face creature token with every other field at the value
-- Parun.Codec.Face's decoder defaults it to; Parun.Codec.CardSpec's bareFace.
soldier :: Card.Card
soldier =
  Card.MkCard
    { Card.layout = Layout.Normal,
      Card.synthetic = False,
      Card.unCard = False,
      Card.variant = Nothing,
      Card.faces =
        NonEmpty.singleton
          Face.MkFace
            { Face.name = CardName.MkCardName (Text.pack "Soldier Token"),
              Face.oracleText = Nothing,
              Face.manaCost = Nothing,
              Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) [],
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
    }
