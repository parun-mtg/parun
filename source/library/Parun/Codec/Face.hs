{-# LANGUAGE Safe #-}

-- | @Face@ is the entry point to the rest of @Parun.Codec@: the transitive
-- closure of @Face@'s fields is one module per type, each exposing a 'Codec.Codec'
-- bundle, and this module is where they are instantiated at @Face@.
--
-- Parametric in the card codec the way 'Parun.Types.Face.Face' is parametric in
-- @card@: @Parun.Codec.Card@ passes its own in, which is where the knot is tied.
--
-- Every @Parun.Types.*@ module stays JSON-free. Casing on an effect's identity
-- anywhere under @Parun.Codec@ is open-half machinery, not the rules core.
module Parun.Codec.Face where

import Control.Monad ((>=>))
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ActivatedAbility as ActivatedAbility
import qualified Parun.Codec.ActivationProhibition as ActivationProhibition
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.AlternativeCost as AlternativeCost
import qualified Parun.Codec.AttachRestriction as AttachRestriction
import qualified Parun.Codec.AttackCost as AttackCost
import qualified Parun.Codec.AttackRequirement as AttackRequirement
import qualified Parun.Codec.BlockCost as BlockCost
import qualified Parun.Codec.BlockPermission as BlockPermission
import qualified Parun.Codec.BlockRequirement as BlockRequirement
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CastingPermission as CastingPermission
import qualified Parun.Codec.CastingRestriction as CastingRestriction
import qualified Parun.Codec.CharacteristicColors as CharacteristicColors
import qualified Parun.Codec.CharacteristicPT as CharacteristicPT
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.CombatRestriction as CombatRestriction
import qualified Parun.Codec.CommanderDeckRule as CommanderDeckRule
import qualified Parun.Codec.Copyability as Copyability
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.CostChoice as CostChoice
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.CostReduction as CostReduction
import qualified Parun.Codec.CounterLimit as CounterLimit
import qualified Parun.Codec.CounterRestriction as CounterRestriction
import qualified Parun.Codec.Counterability as Counterability
import qualified Parun.Codec.DeckLimit as DeckLimit
import qualified Parun.Codec.Defense as Defense
import qualified Parun.Codec.DungeonRoom as DungeonRoom
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.EntryRestriction as EntryRestriction
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.HandAction as HandAction
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Codec.LentKeyword as LentKeyword
import qualified Parun.Codec.Loyalty as Loyalty
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.Modal as Modal
import qualified Parun.Codec.ModeIndex as ModeIndex
import qualified Parun.Codec.ObjectRestriction as ObjectRestriction
import qualified Parun.Codec.OptionalCost as OptionalCost
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.PlayerSlot as PlayerSlot
import qualified Parun.Codec.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Codec.Power as Power
import qualified Parun.Codec.PregameExile as PregameExile
import qualified Parun.Codec.PrintedReplacement as PrintedReplacement
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.RulePermission as RulePermission
import qualified Parun.Codec.SpecialAction as SpecialAction
import qualified Parun.Codec.StaticAbility as StaticAbility
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.TargetRestriction as TargetRestriction
import qualified Parun.Codec.TargetSlot as TargetSlot
import qualified Parun.Codec.Toughness as Toughness
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.Codec.TypeLine as TypeLine
import qualified Parun.Codec.UntapRestriction as UntapRestriction
import qualified Parun.Codec.Vanguard as Vanguard
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Copyability as Copyability.Type
import qualified Parun.Types.Counterability as Counterability.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModeIndex as ModeIndex.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.TypeLine as TypeLine

-- | CR 700.2h's cost belongs to a mode the face HAS: a key past the end of
-- `spell`'s mode list is a mistranscription, and silently dropping it would make
-- that mode free.
modeCostsInRange :: Face.Face card -> Either Text.Text (Face.Face card)
modeCostsInRange f =
  let indices = fmap ModeIndex.Type.MkModeIndex (take (Seq.length (Modal.Type.modes (Face.spell f))) [0 ..])
   in if Foldable.all (\i -> Foldable.elem i indices) (Map.keys (Face.modeCosts f))
        then Right f
        else Left (Text.pack "modeCosts names a mode the spell does not have")

-- | CR 700.2e names a chooser of MODES, so a face naming a chooser other than
-- its controller has two or more of them (CR 700.2).
chooserHasModes :: Face.Face card -> Either Text.Text (Face.Face card)
chooserHasModes f =
  if Face.modeChooser f == PlayerRelation.Type.You || Seq.length (Modal.Type.modes (Face.spell f)) > 1
    then Right f
    else Left (Text.pack "modeChooser names a chooser for a spell with one mode")

-- | @Eq card@ because several fields below carry card-shaped payloads and
-- 'Fields.defaulted' omits a key by comparing its value to the default.
--
-- The wire format is unchanged by the conversion to a bundle; what it adds is
-- the schema.
codec :: (Typeable.Typeable card, Eq card) => Codec.Codec card -> Codec.Codec (Face.Face card)
codec cardCodec =
  Fields.objectWith (modeCostsInRange >=> chooserHasModes) $
    Face.MkFace
      <$> Fields.required "name" CardName.codec Face.name
      <*> Fields.defaulted "oracleText" Nothing (Common.maybe Common.text) Face.oracleText
      <*> Fields.defaulted "manaCost" Nothing (Common.maybe ManaCost.codec) Face.manaCost
      -- CR 205.1 puts a type line on every card and CR 114.3 gives an emblem no
      -- types at all, so the key is optional and its absence means the latter: an
      -- emblem's face is authored as the payload of Effect.CreateEmblem and decoded
      -- through this same codec. A key that IS present must still name a card type,
      -- which is Parun.Codec.TypeLine's own reading of CR 205.1. Which faces may
      -- leave it out is a question about the corpus rather than about the wire, and
      -- Parun.CardSpec's lint -- "only an emblem's face has no card type" -- asks it.
      <*> Fields.defaulted "typeLine" TypeLine.empty TypeLine.codec Face.typeLine
      <*> Fields.defaulted "power" Nothing (Common.maybe Power.codec) Face.power
      <*> Fields.defaulted "toughness" Nothing (Common.maybe Toughness.codec) Face.toughness
      <*> Fields.defaulted "loyalty" Nothing (Common.maybe Loyalty.codec) Face.loyalty
      <*> Fields.defaulted "defense" Nothing (Common.maybe Defense.codec) Face.defense
      <*> Fields.defaulted "startingIntensity" Nothing (Common.maybe Common.natural) Face.startingIntensity
      -- CR 313.6 / 313.7: absent on every card but a vanguard.
      <*> Fields.defaulted "vanguard" Nothing (Common.maybe Vanguard.codec) Face.vanguard
      -- CR 903.3a: False is the absence of a card stating it can be your
      -- commander.
      <*> Fields.defaulted "canBeYourCommander" False Common.boolean Face.canBeYourCommander
      -- CR 103.1c: False is the absence of a card stating its controller is the
      -- starting player.
      <*> Fields.defaulted "claimsStartingPlayer" False Common.boolean Face.claimsStartingPlayer
      <*> Fields.defaulted "additionalHand" Nothing (Common.maybe Common.natural) Face.additionalHand
      -- CR 407.3: False is the absence of the ante reminder.
      <*> Fields.defaulted "anteOnly" False Common.boolean Face.anteOnly
      -- CR 207.5: False is the absence of an instruction to circle two colours.
      <*> Fields.defaulted "circlesTwo" False Common.boolean Face.circlesTwo
      -- CR 100.2a: Nothing is the absence of an "A deck can have" line.
      <*> Fields.defaulted "deckLimit" Nothing (Common.maybe DeckLimit.codec) Face.deckLimit
      -- CR 903.5e: empty is the absence of a commander's deck-construction rule.
      <*> Fields.defaulted "commanderDeckRules" Set.empty (Common.set CommanderDeckRule.codec) Face.commanderDeckRules
      <*> Fields.defaulted "pregameExile" Nothing (Common.maybe PregameExile.codec) Face.pregameExile
      -- CR 113.6b: empty is the absence of a "count it as a card named" line.
      <*> Fields.defaulted "countsAsNamedFor" Set.empty (Common.set CardName.codec) Face.countsAsNamedFor
      -- ONE ARRAY ENTRY PER INSTANCE (Common.repeats), which is how Apex Devastator
      -- prints it: "Cascade, cascade, cascade, cascade". A card naming each keyword
      -- once reads and writes exactly as it did when this was a set.
      <*> Fields.defaulted "keywords" Map.empty (Common.repeats Keyword.codec) Face.keywords
      <*> Fields.defaulted "colorIndicator" Set.empty (Common.set Color.codec) Face.colorIndicator
      -- A quantity per box, as Face.characteristicPT holds them: Sutured Ghoul's
      -- power and toughness are two different totals (CR 208.2a). Substituting a
      -- quantity into a box that prints no star is the identity.
      <*> Fields.defaulted "characteristicPT" Nothing (Common.maybe CharacteristicPT.codec) Face.characteristicPT
      <*> Fields.defaulted "characteristicColors" Nothing (Common.maybe CharacteristicColors.codec) Face.characteristicColors
      <*> Fields.defaulted "staticAbilities" [] (Common.list (StaticAbility.codec (GrantedAbility.codec cardCodec))) Face.staticAbilities
      <*> Fields.defaulted "spell" Face.defaultSpell (Modal.codec cardCodec (GrantedAbility.codec cardCodec)) Face.spell
      <*> Fields.defaulted "activatedAbilities" [] (Common.list (ActivatedAbility.codec cardCodec (GrantedAbility.codec cardCodec))) Face.activatedAbilities
      <*> Fields.defaulted "replacementEffects" [] (Common.list (PrintedReplacement.codec cardCodec (GrantedAbility.codec cardCodec) (Effect.codec cardCodec (GrantedAbility.codec cardCodec)))) Face.replacementEffects
      <*> Fields.defaulted "triggeredAbilities" [] (Common.list (TriggeredAbility.codec cardCodec (GrantedAbility.codec cardCodec))) Face.triggeredAbilities
      <*> Fields.defaulted "delayedAbilities" Map.empty (TriggeredAbility.codecDelayed cardCodec (GrantedAbility.codec cardCodec)) Face.delayedAbilities
      <*> Fields.defaulted "lentKeywords" [] (Common.list LentKeyword.codec) Face.lentKeywords
      -- CR 309.4: the rooms of a dungeon card, topmost first.
      <*> Fields.defaulted "rooms" Seq.empty (Common.seq (DungeonRoom.codec cardCodec)) Face.rooms
      -- CR 701.49d: the quality a venture must indicate to bring this dungeon in.
      <*> Fields.defaulted "dungeonEntryQuality" Nothing (Common.maybe Subtype.codec) Face.dungeonEntryQuality
      <*> Fields.defaulted "castingPermissions" [] (Common.list CastingPermission.codec) Face.castingPermissions
      <*> Fields.defaulted "castingRestrictions" [] (Common.list CastingRestriction.codec) Face.castingRestrictions
      <*> Fields.defaulted "enchant" [] (Common.list TargetSlot.codec) Face.enchant
      -- CR 113.6g: Counterable is the absence of a card stating it can't be
      -- countered.
      <*> Fields.defaulted "counterability" Counterability.Type.Counterable Counterability.codec Face.counterability
      -- CR 113.6g: Copyable is the absence of a card stating it can't be copied.
      <*> Fields.defaulted "copyability" Copyability.Type.Copyable Copyability.codec Face.copyability
      <*> Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) Face.additionalCosts
      -- CR 118.8 / 601.2b: an additional cost whose payment offers the caster a
      -- choice, each option a whole Cost because an option can be mana
      -- (Parun.Types.CostChoice).
      <*> Fields.defaulted "additionalCostChoices" [] (Common.list CostChoice.codec) Face.additionalCostChoices
      -- CR 118.8b: an optional additional cost the face prints, paid up to its
      -- limit (Parun.Types.OptionalCost).
      <*> Fields.defaulted "optionalCosts" [] (Common.list OptionalCost.codec) Face.optionalCosts
      -- CR 700.2h: the cost printed before a mode's effect, keyed by that mode's
      -- index into `spell` -- an object rather than an array so a card lists only
      -- the modes that print one (Parun.Types.Face).
      <*> Fields.defaulted "modeCosts" Map.empty (Common.naturalMap ModeIndex.codec (Cost.codec Keyword.codec)) Face.modeCosts
      -- CR 700.2e: who chooses the spell's modes, emitted only for a face whose
      -- chooser is not its controller (Parun.Types.Face).
      <*> Fields.defaulted "modeChooser" PlayerRelation.Type.You PlayerRelation.codec Face.modeChooser
      -- CR 101.1: the ceilings this face's own words put on CR 601.2b's announced X
      -- (Parun.Types.Face).
      <*> Fields.defaulted "maximumX" [] (Common.list Quantity.codec) Face.maximumX
      -- CR 101.1: the floor on that X, emitted only for a face that states one.
      <*> Fields.defaulted "minimumX" 0 Common.natural Face.minimumX
      -- CR 107.3c: the X the face's text defines, and the player chosen before it.
      <*> Fields.defaulted "definedX" Nothing (Common.maybe Quantity.codec) Face.definedX
      <*> Fields.defaulted "chosenPlayer" Nothing (Common.maybe PlayerSlot.codec) Face.chosenPlayer
      <*> Fields.defaulted "alternativeCosts" [] (Common.list AlternativeCost.codec) Face.alternativeCosts
      -- CR 601.2f: the reductions this face applies to its own cost to cast
      -- (Parun.Types.CostReduction).
      <*> Fields.defaulted "costReductions" [] (Common.list CostReduction.codec) Face.costReductions
      <*> Fields.defaulted "playerAbilities" [] (Common.list PlayerStaticAbility.codec) Face.playerAbilities
      <*> Fields.defaulted "blockRequirements" [] (Common.list BlockRequirement.codec) Face.blockRequirements
      <*> Fields.defaulted "blockPermissions" [] (Common.list BlockPermission.codec) Face.blockPermissions
      <*> Fields.defaulted "attackRequirements" [] (Common.list AttackRequirement.codec) Face.attackRequirements
      <*> Fields.defaulted "combatRestrictions" [] (Common.list CombatRestriction.codec) Face.combatRestrictions
      <*> Fields.defaulted "objectRestrictions" [] (Common.list ObjectRestriction.codec) Face.objectRestrictions
      <*> Fields.defaulted "untapRestrictions" [] (Common.list UntapRestriction.codec) Face.untapRestrictions
      <*> Fields.defaulted "keywordCostRestrictions" [] (Common.list KeywordCostRestriction.codec) Face.keywordCostRestrictions
      <*> Fields.defaulted "targetRestrictions" [] (Common.list (TargetRestriction.codec Affected.codec)) Face.targetRestrictions
      <*> Fields.defaulted "rulePermissions" [] (Common.list RulePermission.codec) Face.rulePermissions
      <*> Fields.defaulted "attachRestrictions" [] (Common.list AttachRestriction.codec) Face.attachRestrictions
      <*> Fields.defaulted "entryRestrictions" [] (Common.list EntryRestriction.codec) Face.entryRestrictions
      <*> Fields.defaulted "counterRestrictions" [] (Common.list CounterRestriction.codec) Face.counterRestrictions
      <*> Fields.defaulted "activationProhibitions" [] (Common.list ActivationProhibition.codec) Face.activationProhibitions
      <*> Fields.defaulted "attackCosts" [] (Common.list AttackCost.codec) Face.attackCosts
      <*> Fields.defaulted "blockCosts" [] (Common.list BlockCost.codec) Face.blockCosts
      <*> Fields.defaulted "counterLimits" [] (Common.list CounterLimit.codec) Face.counterLimits
      -- CR 103.5b / CR 103.6: an array of ACTIONS, each an array of effects, so a
      -- face granting two of them is writable (Parun.Types.Face).
      <*> Fields.defaulted "mulliganActions" [] (Common.list (HandAction.codec cardCodec)) Face.mulliganActions
      <*> Fields.defaulted "openingHandActions" [] (Common.list (HandAction.codec cardCodec)) Face.openingHandActions
      <*> Fields.defaulted "gameStartActions" [] (Common.list (HandAction.codec cardCodec)) Face.gameStartActions
      -- CR 116.2: the special actions this face grants (Parun.Types.Face).
      <*> Fields.defaulted "specialActions" [] (Common.list (SpecialAction.codec (Effect.codec cardCodec (GrantedAbility.codec cardCodec)))) Face.specialActions
