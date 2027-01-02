{-# LANGUAGE Safe #-}

-- CR 111.1 asked of a spell or ability: which tokens could it create? What
-- Mishra's Toy Workshop's mana may pay for
-- (Parun.Types.ManaRestriction.makesTokens), by
-- docs/decisions/which-spells-and-abilities-put-tokens-onto-the-battlefield.md.
-- And of a whole card (Parun.Types.Filter.CreatesToken), by
-- docs/decisions/which-tokens-a-card-creates.md.
--
-- Casting on Effect here is no breach of design.md section 1, for
-- Parun.Engine.ManaAbility's reason.
module Parun.Engine.TokenMaking where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.DungeonRoom as DungeonRoom
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.WhichCounters as WhichCounters

-- | A token something could create, as the card that defines it (CR 111.3), or
-- Nothing for one no text defines: a copy (CR 707.2), or a token a card picked
-- at random makes.
type Made = Maybe Card.Type.Card

-- | CR 111.1: every token this card's text could create, by an ability it grants
-- included, all its faces counted (CR 712.6).
cardTokens :: Card.Type.Card -> [Made]
cardTokens = Foldable.concatMap faceTokens . Card.Type.faces

-- | The delayed abilities a source's text declares (CR 603.7), by the name an
-- Effect.ArmDelayedTrigger arms them by.
type Delayed = Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))

-- CR 601.2h: does the spell with these characteristics, its text `modal`, put
-- tokens onto the battlefield, by its own instructions or by an ability that
-- applies as it is cast or enters? `chosen` is the modes announced, Nothing for
-- any of them, and `applies` whether a clause's "if" can still hold.
spellMakesTokens :: (Maybe Condition.Condition -> Bool) -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> PC.ProjectedCharacteristics -> Bool
spellMakesTokens applies chosen modal spell =
  let delayed = PC.delayedAbilities spell
      triggers = PC.triggeredAbilities spell <> Keyword.Engine.triggeredAbilitiesOf (PC.keywords spell)
      atEntry ability = duringItsEntry (Map.member Keyword.ReadAhead (PC.keywords spell)) (TriggeredAbility.condition ability) && applies (TriggeredAbility.intervening ability)
      entering printed = case PrintedReplacement.effect printed of
        ReplacementEffect.EntryR entry -> EntryR.matching entry == Filter.IsSource && makes (replacementTokens delayed (PrintedReplacement.effect printed))
        _ -> False
   in Foldable.any (makes . clauseTokens delayed) (filter (applies . Clause.condition) (clausesOf chosen modal))
        || Foldable.any (makes . modalTokens delayed Nothing . TriggeredAbility.modal) (filter atEntry triggers)
        || Foldable.any entering (PC.replacementEffects spell)

-- CR 602.2b: does this activated ability create tokens by its own effects?
-- `delayed` is its source's.
abilityMakesTokens :: Delayed -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
abilityMakesTokens delayed chosen = makes . modalTokens delayed chosen . ActivatedAbility.modal

-- Does a trigger of the spell's fire from its own casting or entry? A Saga's
-- first chapter does (CR 715.3a), with read ahead any chapter (CR 715.3b), as
-- does a Room's half unlocked as it enters (CR 709.5h).
--
-- A WILDCARD: -Werror will not name this site when a condition is added.
duringItsEntry :: Bool -> TriggerCondition.TriggerCondition -> Bool
duringItsEntry readsAhead condition = case condition of
  TriggerCondition.Enters enters -> EntersTrigger.permanent enters == ActingPermanent.Self
  TriggerCondition.SpellCast cast -> SpellCast.spell cast == ActingPermanent.Self
  TriggerCondition.SelfHalfUnlocked _ -> True
  TriggerCondition.CountersChange counters ->
    CounterTrigger.kind counters == Right (WhichCounters.OfKind CounterKind.Lore)
      && CounterTrigger.holder counters == CounterHolder.Self
      && (readsAhead || CounterTrigger.threshold counters == Just 1)
  TriggerCondition.AnyOf conditions -> Foldable.any (duringItsEntry readsAhead) conditions
  _ -> False

clausesOf :: Maybe (Seq.Seq ModeIndex.ModeIndex) -> Modal.Type.Modal card ability -> [Clause.Clause card ability]
clausesOf chosen modal =
  let every = Seq.fromList (List.genericTake (Modal.modeCount modal) (fmap ModeIndex.MkModeIndex [0 ..]))
   in fmap (\(_, _, clause) -> clause) (Modal.modesClauses (Maybe.fromMaybe every chosen) modal)

makes :: [Made] -> Bool
makes = not . Foldable.null

modalTokens :: Delayed -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Made]
modalTokens delayed chosen = Foldable.concatMap (clauseTokens delayed) . clausesOf chosen

clauseTokens :: Delayed -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Made]
clauseTokens delayed clause = foldMap gateTokens (Clause.payGate clause) <> Foldable.concatMap (effectTokens delayed) (Clause.effects clause)

-- CR 118.12: what paying a cost on resolution has a player create (Varchild's
-- War-Riders).
--
-- Unprinted: a cost to cast or to activate that has a token created.
gateTokens :: PayGate.PayGate -> [Made]
gateTokens gate = do
  cost <- Foldable.toList (CostChoice.unwrap (PayGate.cost gate))
  CostComponent.PlayersAct acting <- Cost.components cost
  PlayerCostAction.CreateToken token <- [PlayersActCost.action acting]
  [Just (Keyword.Engine.vanillaCreatureToken token)]

-- | CR 111.1: what carrying out this effect could create, at once or through an
-- ability it creates or grants.
effectTokens :: Delayed -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [Made]
effectTokens delayed effect =
  let visitors =
        Children.effectLeaves
          { Children.onEffect = gathering (effectTokens delayed),
            Children.onAbility = gathering (grantTokens delayed),
            Children.onModification = gathering (modificationTokens delayed),
            Children.onReplacement = gathering (replacementTokens delayed),
            Children.onEntryRiders = gathering (gathered . Children.entryRidersChildren (copyTokens delayed)),
            Children.onPayGate = gathering gateTokens,
            Children.onCopyException = \_ -> gathering (exceptionTokens delayed)
          }
      -- CR 603.7: text its source declares, each once, since one may arm
      -- itself again.
      armed = case effect of
        Effect.ArmDelayedTrigger arming
          | Just ability <- Map.lookup (ArmDelayedTrigger.name arming) delayed -> modalTokens (Map.delete (ArmDelayedTrigger.name arming) delayed) Nothing (TriggeredAbility.modal ability)
        -- CR 114.3: an emblem's abilities.
        Effect.CreateEmblem emblem -> cardTokens (CreateEmblem.card emblem)
        _ -> []
   in created effect <> armed <> gathered (Children.effectChildren visitors effect)

-- What a copy effect's clauses (CR 707.9) grant or run.
copyTokens :: Delayed -> Children.CopyChildren (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) (Const.Const [Made])
copyTokens delayed =
  Children.copyLeaves
    { Children.copyAbility = gathering (grantTokens delayed),
      Children.copyKeyword = gathering keywordTokens,
      Children.copyModification = gathering (modificationTokens delayed),
      Children.copyEffect = gathering (effectTokens delayed)
    }

-- CR 707.9a: what an ability a copy has beside the copied ones could create.
exceptionTokens :: Delayed -> CopyException.CopyException count (GrantedAbility.GrantedAbility Card.Type.Card) -> [Made]
exceptionTokens delayed exception = case exception of
  CopyException.GainKeywordAtManaCost keyword -> keywordTokens (Keyword.Engine.withCost keyword Nothing)
  _ -> gathered (Children.copyExceptionChildren (Const.Const . const []) (copyTokens delayed) exception)

-- CR 712.6: what one face's text could create.
faceTokens :: Face.Face Card.Type.Card -> [Made]
faceTokens face =
  let delayed = Face.delayedAbilities face
   in Children.listFaceChildren
        Children.faceLeaves
          { Children.faceKeyword = gathering keywordTokens,
            Children.faceStatic = gathering (Foldable.concatMap (modificationTokens delayed) . StaticAbility.modifications),
            Children.faceModal = gathering (modalTokens delayed Nothing),
            Children.faceActivated = gathering (modalTokens delayed Nothing . ActivatedAbility.modal),
            Children.faceReplacement = gathering (replacementTokens delayed . PrintedReplacement.effect),
            Children.faceTriggered = gathering (modalTokens delayed Nothing . TriggeredAbility.modal),
            Children.faceRoom = gathering (modalTokens delayed Nothing . DungeonRoom.ability),
            Children.faceHandAction = gathering (Foldable.concatMap (effectTokens delayed) . HandAction.effects),
            Children.faceSpecialAction = gathering (gathered . Children.specialActionChildren (gathering (effectTokens delayed)))
          }
        face

grantTokens :: Delayed -> GrantedAbility.GrantedAbility Card.Type.Card -> [Made]
grantTokens delayed =
  gathered
    . Children.grantedAbilityChildren
      Children.abilityLeaves
        { Children.abilityModal = gathering (modalTokens delayed Nothing),
          Children.abilityModification = gathering (modificationTokens delayed),
          Children.abilityReplacement = gathering (replacementTokens delayed)
        }

-- A lost keyword or ability makes nothing.
modificationTokens :: Delayed -> Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card) -> [Made]
modificationTokens delayed modification = case modification of
  Modification.LoseKeyword _ -> []
  Modification.CantHaveKeyword _ -> []
  Modification.GainKeywordAtManaCost keyword -> keywordTokens (Keyword.Engine.withCost keyword Nothing)
  _ ->
    gathered
      ( Children.modificationChildren
          Children.modificationLeaves
            { Children.modificationAbility = gathering (grantTokens delayed),
              Children.modificationKeyword = gathering keywordTokens
            }
          modification
      )

replacementTokens :: Delayed -> ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [Made]
replacementTokens delayed replacement =
  let -- CR 614.1a: a copy in the created tokens' place.
      copied = case replacement of
        ReplacementEffect.TokenR row | Just (TokenPlus.InsteadCopies _) <- TokenR.plus row -> [Nothing]
        _ -> []
   in copied
        <> gathered
          ( Children.replacementEffectChildren
              Children.replacementLeaves
                { Children.replacementEffect = gathering (effectTokens delayed),
                  Children.replacementAbility = gathering (grantTokens delayed),
                  Children.replacementCard = gathering (pure . Just),
                  Children.replacementCopy = gathering (Foldable.concatMap (Foldable.concatMap (exceptionTokens delayed) . CopyClause.exceptions) . AsCopy.clauses),
                  Children.replacementKeyword = gathering keywordTokens
                }
              replacement
          )

-- CR 702: what the abilities this keyword stands for could create.
keywordTokens :: Keyword.Keyword -> [Made]
keywordTokens keyword =
  -- Damage makes it, by no ability of its own (Parun.Engine.Damage).
  (Monad.guard (keyword == Keyword.Squirrellink) *> [Just Keyword.Engine.squirrelToken])
    <> Foldable.concatMap (modalTokens Map.empty Nothing . TriggeredAbility.modal) (Keyword.Engine.abilitiesFor keyword 1)
    <> Foldable.concatMap (modalTokens Map.empty Nothing . ActivatedAbility.modal) (Keyword.Engine.battlefieldAbilitiesFor keyword 1 <> Keyword.Engine.graveyardAbilitiesFor keyword <> Keyword.Engine.handAbilitiesFor keyword)

gathering :: (a -> [b]) -> a -> Const.Const [b] a
gathering asks = Const.Const . asks

gathered :: Const.Const [b] a -> [b]
gathered = Const.getConst

-- CR 111.1: which tokens does this effect's own instruction create? Copies becoming
-- tokens as they resolve (CR 608.3f) aren't created, and a dungeon's rooms make
-- theirs by abilities of their own (CR 309.4c).
--
-- EXHAUSTIVE with no wildcard, so that -Werror makes a new effect answer here.
created :: Effect.Effect Card.Type.Card ability -> [Made]
created effect = case effect of
  Effect.Create create -> fmap (Just . CreatePart.card) (Foldable.toList (Create.parts create))
  Effect.CreateCopy {} -> [Nothing]
  -- CR 701.47a / 701.71a.
  Effect.Amass amass -> case Amass.kind amass of
    AmassKind.Army subtype color -> [Just (Keyword.Engine.armyToken subtype color)]
    AmassKind.EmpowerJace -> [Just Keyword.Engine.jaceToken]
  -- CR 701.36a.
  Effect.Populate {} -> [Nothing]
  -- CR 701.70a.
  Effect.Recruit -> [Just Keyword.Engine.soldierToken]
  Effect.OfferNamedCopy named -> case OfferNamedCopy.choice named of
    CopyChoice.ChooseThenTokenOrCast -> [Nothing]
    CopyChoice.CastOne -> []
  Effect.DealDamage {} -> []
  Effect.Fight {} -> []
  Effect.ModifyTarget {} -> []
  Effect.ChangeText {} -> []
  Effect.AddMana {} -> []
  Effect.ActivateManaAbilities {} -> []
  Effect.ActivateWithoutPaying {} -> []
  Effect.MoveMana {} -> []
  Effect.Search {} -> []
  Effect.ExileAllGraveyards {} -> []
  Effect.RestartGame {} -> []
  Effect.ControlPlayerNext {} -> []
  Effect.ControlPlayerThisResolution {} -> []
  Effect.Destroy {} -> []
  Effect.Sacrifice {} -> []
  Effect.Attach {} -> []
  Effect.AttachAsThoughCreature {} -> []
  Effect.AttachTarget {} -> []
  Effect.AttachTargetToEach {} -> []
  Effect.AttachBound {} -> []
  Effect.AttachAll {} -> []
  Effect.Unattach {} -> []
  Effect.Host {} -> []
  Effect.MoveToZone {} -> []
  Effect.Draw {} -> []
  Effect.Mill {} -> []
  Effect.Reveal {} -> []
  Effect.FromOutsideTheGame {} -> []
  Effect.ExileThisSpell {} -> []
  Effect.LookAt {} -> []
  Effect.Arrange {} -> []
  Effect.Scry {} -> []
  Effect.Surveil {} -> []
  Effect.Fateseal {} -> []
  Effect.Clash {} -> []
  Effect.AsYouCascade {} -> []
  Effect.Explore {} -> []
  Effect.Connive {} -> []
  Effect.Discard {} -> []
  Effect.LoseLife {} -> []
  Effect.GainLife {} -> []
  Effect.ExchangeLifeTotals {} -> []
  Effect.ExchangeValues {} -> []
  Effect.ExchangeZones {} -> []
  Effect.ExchangeCardZones {} -> []
  Effect.SetOwner {} -> []
  Effect.ExchangeOwnership {} -> []
  Effect.SetLifeTotal {} -> []
  Effect.LoseGame {} -> []
  Effect.WinGame {} -> []
  Effect.WinnerWinsMatch {} -> []
  Effect.MarkTracker {} -> []
  Effect.ResetCommanderTax {} -> []
  Effect.GiveFromOutsideTheGame {} -> []
  Effect.AddCompanions {} -> []
  Effect.BecomeStartingPlayer {} -> []
  Effect.RemoveCommanderDamage {} -> []
  Effect.RemoveFromGame {} -> []
  Effect.DrawGame {} -> []
  Effect.RedistributeLifeTotals {} -> []
  Effect.IncreaseSpeed {} -> []
  Effect.SetCoolness {} -> []
  Effect.DecreaseSpeed {} -> []
  Effect.Conjure {} -> []
  Effect.BecomeCopy {} -> []
  Effect.CopyStackObject {} -> []
  Effect.SetX {} -> []
  Effect.Replace {} -> []
  Effect.SkipPhase {} -> []
  Effect.PreventNextDamage {} -> []
  Effect.LaterPayment {} -> []
  Effect.PreventAllDamage {} -> []
  Effect.NextDamageInstance {} -> []
  Effect.RedirectDamage {} -> []
  Effect.Counter {} -> []
  Effect.PutCounters {} -> []
  Effect.Divide {} -> []
  Effect.RemoveCounters {} -> []
  Effect.RemoveCountersAmong {} -> []
  Effect.MoveCounters {} -> []
  Effect.PutCountersFrom {} -> []
  Effect.PutCounterOfEachKind {} -> []
  Effect.GainPlayerCounters {} -> []
  Effect.RemovePlayerCounters {} -> []
  Effect.PayAny {} -> []
  Effect.ChooseNumber {} -> []
  Effect.ChooseCounterKind {} -> []
  Effect.BindAmount {} -> []
  Effect.BindPlayers {} -> []
  Effect.BindObjects {} -> []
  Effect.BindLeaders {} -> []
  Effect.Tap {} -> []
  Effect.Untap {} -> []
  Effect.Detain {} -> []
  Effect.Goad {} -> []
  Effect.Pair {} -> []
  Effect.DoesNotUntapNext {} -> []
  Effect.ReturnDuringNextUntap {} -> []
  Effect.Transform {} -> []
  Effect.Convert {} -> []
  Effect.Flip {} -> []
  Effect.Meld {} -> []
  Effect.PhaseOut {} -> []
  Effect.TurnFaceDown {} -> []
  Effect.TurnFaceUp {} -> []
  Effect.RemoveFromCombat {} -> []
  Effect.BecomesBlocked {} -> []
  Effect.BlockAttacker {} -> []
  Effect.JoinAttack {} -> []
  Effect.ReselectAttack {} -> []
  Effect.SwitchBlockers {} -> []
  Effect.ExchangeBlocks {} -> []
  Effect.AddPhases {} -> []
  Effect.AddStep {} -> []
  Effect.EndTurn {} -> []
  Effect.EndCombatPhase {} -> []
  Effect.GainControl {} -> []
  Effect.ExchangeControl {} -> []
  Effect.ArmDelayedTrigger {} -> []
  Effect.AffectPlayers {} -> []
  Effect.RequireBlock {} -> []
  Effect.RequireAttack {} -> []
  Effect.Prohibit {} -> []
  Effect.ForbidAttack {} -> []
  Effect.ForbidBeingBlocked {} -> []
  Effect.WaiveRule {} -> []
  Effect.CreateEmblem {} -> []
  Effect.LoseEmblem {} -> []
  Effect.BecomeMonarch {} -> []
  Effect.TakeTheInitiative {} -> []
  Effect.BecomeProtector {} -> []
  Effect.Designate {} -> []
  Effect.SetClassLevel {} -> []
  Effect.Undesignate {} -> []
  Effect.SetHalfLocked {} -> []
  Effect.CounterAndMark {} -> []
  Effect.Specialize {} -> []
  Effect.Combine {} -> []
  Effect.Mentor {} -> []
  Effect.Firebend {} -> []
  Effect.Exploit {} -> []
  Effect.GiveGift {} -> []
  Effect.ItBecomes {} -> []
  Effect.ExileHaunting {} -> []
  Effect.PlaySubgame {} -> []
  Effect.ChoosePlayer {} -> []
  Effect.ChoosePlayerAtRandom {} -> []
  Effect.ChoosePermanents {} -> []
  Effect.ChooseSides {} -> []
  Effect.HoldTurnEffect {} -> []
  -- CR 603.2: the ability it triggers is another permanent's.
  Effect.TriggerAbilityOf {} -> []
  Effect.ChooseDamageSource {} -> []
  Effect.ChooseCastSpell {} -> []
  Effect.ChooseGroup {} -> []
  Effect.RollDie {} -> []
  Effect.Rethrow {} -> []
  Effect.RerollStoredResults {} -> []
  Effect.FlipCoin {} -> []
  Effect.Guess {} -> []
  Effect.ExileHandThenDraw {} -> []
  Effect.Note {} -> []
  Effect.Proliferate {} -> []
  Effect.ChooseCardName {} -> []
  Effect.ChooseQuality {} -> []
  Effect.Bolster {} -> []
  Effect.Adapt {} -> []
  Effect.Blight {} -> []
  Effect.Earthbend {} -> []
  Effect.Airbend {} -> []
  Effect.Assimilate {} -> []
  Effect.ResolveSpell {} -> []
  Effect.TemptWithTheRing {} -> []
  Effect.OpenAttraction {} -> []
  Effect.RollToVisit {} -> []
  Effect.Assemble {} -> []
  Effect.Reassemble {} -> []
  Effect.Crank {} -> []
  Effect.Planeswalk {} -> []
  Effect.ChaosEnsues {} -> []
  Effect.RollPlanarDie {} -> []
  Effect.Abandon {} -> []
  Effect.ResetModes {} -> []
  Effect.SetInMotion {} -> []
  Effect.ClaimPrize {} -> []
  Effect.Forage {} -> []
  Effect.Learn {} -> []
  Effect.TimeTravel {} -> []
  Effect.Discover {} -> []
  Effect.Cloak {} -> []
  Effect.ManifestDread {} -> []
  Effect.Venture {} -> []
  Effect.PlayerSacrifices {} -> []
  Effect.Vote {} -> []
  Effect.Bid {} -> []
  Effect.TakeExtraTurn {} -> []
  Effect.ReverseTurnOrder {} -> []
  Effect.ShuffleIntoLibrary {} -> []
  Effect.Ante {} -> []
  Effect.PutSticker {} -> []
  Effect.Shuffle {} -> []
  Effect.OfferCast {} -> []
  Effect.OfferNotedCopy {} -> []
  Effect.GrantPlayFromExile {} -> []
  Effect.GrantCopyCast {} -> []
  Effect.GrantLookAtExiled {} -> []
  Effect.MakePlotted {} -> []
  Effect.ChangeCommander {} -> []
  Effect.MakeForetold {} -> []
  Effect.MakeWarped {} -> []
  Effect.ForEach {} -> []
  Effect.ForEachNumber {} -> []
  Effect.Repeat {} -> []
  Effect.RepeatIf {} -> []
  Effect.Heal {} -> []
  Effect.ChooseNewTargets {} -> []
  Effect.ChangeTargets {} -> []
