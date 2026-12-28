{-# LANGUAGE Safe #-}

module Parun.Types.ActivatedAbility where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.DefinedX as DefinedX
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Quantity as Quantity

-- | CR 602.1 / 700.2 / 602.2b: "[cost]: [effect]", modal-capable. VALUE-typed:
-- Action.Activate carries the value and validates by membership
-- (Projection.abilitiesOf), never an index. Parametric in `card` because a
-- concrete Modal Card would cycle with Card, which ties the knot at Modal Card.
--
-- An activation cost is a Parun.Types.Cost, the same type a spell's cost takes
-- (CR 118.1).
data ActivatedAbility card ability = MkActivatedAbility
  { cost :: Cost.Cost Keyword.Keyword,
    -- | CR 602.2b through CR 601.2b: the choices printed inside the activation
    -- cost, each settled as the cost is announced and paid beside `cost` --
    -- Bullseye, Death Dealer's "Sacrifice an artifact or discard a nonland
    -- card". CastingCosts.additionalCostChoices' shape, offered the same way
    -- (Parun.Engine.Cost.withChoices). Empty is every other ability.
    costChoices :: [CostChoice.CostChoice],
    -- | CR 101.1: the ceilings this ABILITY's own words put on the value of X its
    -- activator announces at CR 602.2b via rule 601.2b -- Blighted Nightmare's "X
    -- can't be greater than the greatest toughness among creatures you control".
    -- Empty for every ability that states none, which is nearly all of them.
    --
    -- ON THE ABILITY and not on Parun.Types.Face.maximumX, which is the same
    -- sentence printed about a SPELL's X: one card can print both, and one face
    -- field cannot hold two ceilings bounding two different announcements. Every
    -- other reason that field's haddock gives -- the list for CR 101.2, Quantities
    -- rather than Naturals, read once at the announcement -- holds here unchanged,
    -- and Parun.Engine.Cost.ceilingOf is the evaluator both share.
    maximumX :: [Quantity.Quantity],
    -- | CR 107.3c: the value of X this ability's own text defines -- Soul
    -- Foundry's "X is the mana value of that card" -- so its activator announces
    -- none (CR 107.3a), or Nothing for an X the activator chooses. Evaluated once
    -- at CR 601.2b's position, off the ability as it reads (Filter.reader), and
    -- stamped as the announced X the cost is paid at.
    definedX :: Maybe DefinedX.DefinedX,
    modal :: Modal.Modal card ability,
    -- | CR 602.5: every clause of the "activate only ..." rider the ability
    -- carries, ALL of which must hold. Empty for an ability without one, which is
    -- most of them: the riders in the pool are the sorcery-speed ones rule 702
    -- states for equip (702.6a), level up (702.87a) and outlast (702.107a), plus
    -- a handful of printed windows.
    restrictions :: [ActivationRestriction.ActivationRestriction],
    -- | CR 602.1b: WHO may activate this ability, which is CR 602.2's default
    -- unless the ability says otherwise -- Glittering Lion's "Any player may
    -- activate this ability".
    --
    -- A SEPARATE field from `restrictions` above rather than another arm of that
    -- list, because the two clauses compose and point opposite ways: a rider
    -- narrows the window, this widens the permission, and Endbringer's Revel
    -- prints both at once. A list arm would also make "no clause at all" and
    -- "only the controller" two different values for one fact.
    activator :: Activator.Activator,
    -- | CR 611.3a: the "as long as" clause of a static ability that GRANTS this
    -- one, or Nothing for an ability the object simply has. Producers are CR
    -- 702.178a's "Max speed" and a printed clause (Villainous Ogre's "as long
    -- as you control a Demon"), whose clause reads the BOARD and so is judged
    -- at the caller's own layer depth
    -- (Parun.Engine.Projection.View.abilitiesFromCharacteristics).
    --
    -- On the ability because granter and grantee are one object; an ability
    -- handed to a DIFFERENT object is Parun.Types.Modification's GainAbility.
    --
    -- Re-asked on every read (Parun.Engine.Projection.abilitiesGiven), AFTER
    -- the layer fold, since the projection's seed can describe no object.
    -- Parun.Engine.Activatable.zoneAbilitiesOf asks the same gate of a card in
    -- a GRAVEYARD (CR 113.6m, 702.178b).
    condition :: Maybe Condition.Condition,
    -- | The name another clause of the SAME card uses to refer to this ability,
    -- or Nothing for an ability nothing refers to, which is nearly all of them.
    --
    -- The one producer is CR 613.1f's named removal: a Licid's "this creature
    -- loses this ability" is a layer-6 removal of the very ability that created
    -- it, and Modification.LoseNamedAbility carries the name back.
    --
    -- A reference and not an identity: two abilities may share a name, and a
    -- removal naming it removes both.
    name :: Maybe AbilityName.AbilityName,
    -- | CR 702: the keyword whose rules this ability is under, or Nothing.
    --
    -- TWO WRITERS. Parun.Engine.Keyword's minters stamp an ability a keyword
    -- STATES (CR 702.6a's equip); the CARD writes the stamp for a keyword that
    -- ADDS RULES to an ability it prints (CR 702.177a's exhaust),
    -- Parun.Engine.Keyword.addsRulesToPrintedAbility being the line.
    -- Parun.CardSpec's "CR 702 no card claims a keyword minted an ability it
    -- printed" holds cards to it.
    --
    -- ORIGIN, not shape: a card may print rule 702.6a's words without its being
    -- an equip ability. Read by Parun.Types.ActivationCriteria.grantedBy,
    -- through Parun.Engine.Keyword.designates. Parun.ActivateSpec's "CR 118.7 a
    -- printed twin of rule 702.6a's ability is not an equip ability" and "CR
    -- 118.7 Boom Scholar's reduction reaches an exhaust ability and not an
    -- ordinary one" prove both writers.
    --
    -- THE WHOLE KEYWORD rather than a Parun.Types.KeywordFamily, which has no
    -- arm for a nullary keyword such as exhaust.
    keyword :: Maybe Keyword.Keyword,
    -- | CR 113.6g: whether an effect may copy this ability once it is on the
    -- stack -- Gogo, Master of Mimicry's "This ability can't be copied".
    copyability :: Copyability.Copyability,
    -- | CR 115.10a / 602.2b: the player the activator chooses as the ability is
    -- announced, before its X and targets, bound under the slot for them to read --
    -- Lodestone Bauble's "from a player's graveyard", not a target, so hexproof
    -- does not refuse it. Nothing for every other ability.
    chosenPlayer :: Maybe PlayerSlot.PlayerSlot
  }
  deriving (Eq, Ord, Show)
