{-# LANGUAGE Safe #-}

-- CR 111.1 asked of a spell or ability: could it create a token? What Mishra's
-- Toy Workshop's mana may pay for (Parun.Types.ManaRestriction.makesTokens),
-- by docs/decisions/which-spells-and-abilities-put-tokens-onto-the-battlefield.md.
--
-- Casting on Effect here is no breach of design.md section 1, for
-- Parun.Engine.ManaAbility's reason.
module Parun.Engine.TokenMaking where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.WhichCounters as WhichCounters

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
        ReplacementEffect.EntryR entry -> EntryR.matching entry == Filter.IsSource && replacementMakesTokens delayed (PrintedReplacement.effect printed)
        _ -> False
   in Foldable.any (clauseMakesTokens delayed) (filter (applies . Clause.condition) (clausesOf chosen modal))
        || Foldable.any (modalMakesTokens delayed Nothing . TriggeredAbility.modal) (filter atEntry triggers)
        || Foldable.any entering (PC.replacementEffects spell)

-- CR 602.2b: does this activated ability create tokens by its own effects?
-- `delayed` is its source's.
abilityMakesTokens :: Delayed -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
abilityMakesTokens delayed chosen = modalMakesTokens delayed chosen . ActivatedAbility.modal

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

modalMakesTokens :: Delayed -> Maybe (Seq.Seq ModeIndex.ModeIndex) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
modalMakesTokens delayed chosen = Foldable.any (clauseMakesTokens delayed) . clausesOf chosen

clauseMakesTokens :: Delayed -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
clauseMakesTokens delayed = Foldable.any (effectMakesTokens delayed) . Clause.effects

-- | CR 111.1: could carrying out this effect create a token, at once or
-- through an ability it creates or grants?
effectMakesTokens :: Delayed -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
effectMakesTokens delayed effect =
  let visitors =
        Children.effectLeaves
          { Children.onEffect = answering (effectMakesTokens delayed),
            Children.onAbility = answering (grantMakesTokens delayed),
            Children.onModification = answering (modificationMakesTokens delayed),
            Children.onReplacement = answering (replacementMakesTokens delayed),
            Children.onEntryRiders = answering (holds . Children.entryRidersChildren copies),
            Children.onCopyException = \_ -> answering (holds . Children.copyExceptionChildren pure copies)
          }
      copies =
        Children.copyLeaves
          { Children.copyAbility = answering (grantMakesTokens delayed),
            Children.copyKeyword = answering keywordMakesTokens,
            Children.copyModification = answering (modificationMakesTokens delayed)
          }
      -- CR 603.7: text its source declares, each once, since one may arm
      -- itself again.
      armed = case effect of
        Effect.ArmDelayedTrigger arming
          | Just ability <- Map.lookup (ArmDelayedTrigger.name arming) delayed -> modalMakesTokens (Map.delete (ArmDelayedTrigger.name arming) delayed) Nothing (TriggeredAbility.modal ability)
        Effect.CreateEmblem emblem -> Foldable.any faceMakesTokens (Card.Type.faces (CreateEmblem.card emblem))
        _ -> False
   in createsToken effect || armed || holds (Children.effectChildren visitors effect)

-- CR 114.3: an emblem's abilities.
faceMakesTokens :: Face.Face Card.Type.Card -> Bool
faceMakesTokens face =
  let delayed = Face.delayedAbilities face
   in Foldable.any (modalMakesTokens delayed Nothing . TriggeredAbility.modal) (Face.triggeredAbilities face)
        || Foldable.any (abilityMakesTokens delayed Nothing) (Face.activatedAbilities face)
        || Foldable.any (replacementMakesTokens delayed . PrintedReplacement.effect) (Face.replacementEffects face)
        || Foldable.any (Foldable.any (modificationMakesTokens delayed) . StaticAbility.modifications) (Face.staticAbilities face)

grantMakesTokens :: Delayed -> GrantedAbility.GrantedAbility Card.Type.Card -> Bool
grantMakesTokens delayed =
  holds
    . Children.grantedAbilityChildren
      Children.abilityLeaves
        { Children.abilityModal = answering (modalMakesTokens delayed Nothing),
          Children.abilityModification = answering (modificationMakesTokens delayed),
          Children.abilityReplacement = answering (replacementMakesTokens delayed)
        }

-- A lost keyword or ability makes nothing.
modificationMakesTokens :: Delayed -> Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
modificationMakesTokens delayed modification = case modification of
  Modification.LoseKeyword _ -> False
  Modification.CantHaveKeyword _ -> False
  _ ->
    holds
      ( Children.modificationChildren
          Children.modificationLeaves
            { Children.modificationAbility = answering (grantMakesTokens delayed),
              Children.modificationKeyword = answering keywordMakesTokens
            }
          modification
      )

replacementMakesTokens :: Delayed -> ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
replacementMakesTokens delayed =
  holds
    . Children.replacementEffectChildren
      Children.replacementLeaves
        { Children.replacementEffect = answering (effectMakesTokens delayed),
          Children.replacementAbility = answering (grantMakesTokens delayed),
          Children.replacementKeyword = answering keywordMakesTokens
        }

-- CR 702: does any ability this keyword stands for create tokens?
keywordMakesTokens :: Keyword.Keyword -> Bool
keywordMakesTokens keyword =
  Foldable.any (modalMakesTokens Map.empty Nothing . TriggeredAbility.modal) (Keyword.Engine.abilitiesFor keyword 1)
    || Foldable.any (abilityMakesTokens Map.empty Nothing) (Keyword.Engine.battlefieldAbilitiesFor keyword 1 <> Keyword.Engine.graveyardAbilitiesFor keyword <> Keyword.Engine.handAbilitiesFor keyword)

answering :: (a -> Bool) -> a -> Const.Const Monoid.Any a
answering asks = Const.Const . Monoid.Any . asks

holds :: Const.Const Monoid.Any a -> Bool
holds = Monoid.getAny . Const.getConst

-- CR 111.1: is creating a token this effect's own instruction? Copies becoming
-- tokens as they resolve (CR 608.3f) aren't created, and a dungeon's rooms make
-- theirs by abilities of their own (CR 309.4c).
--
-- EXHAUSTIVE with no wildcard, so that -Werror makes a new effect answer here.
createsToken :: Effect.Effect card ability -> Bool
createsToken effect = case effect of
  Effect.Create {} -> True
  Effect.CreateCopy {} -> True
  -- CR 701.47a / 701.71a.
  Effect.Amass {} -> True
  -- CR 701.36a.
  Effect.Populate {} -> True
  -- CR 701.70a.
  Effect.Recruit {} -> True
  Effect.OfferNamedCopy named -> OfferNamedCopy.choice named == CopyChoice.ChooseThenTokenOrCast
  Effect.DealDamage {} -> False
  Effect.Fight {} -> False
  Effect.ModifyTarget {} -> False
  Effect.ChangeText {} -> False
  Effect.AddMana {} -> False
  Effect.ActivateManaAbilities {} -> False
  Effect.ActivateWithoutPaying {} -> False
  Effect.MoveMana {} -> False
  Effect.Search {} -> False
  Effect.ExileAllGraveyards {} -> False
  Effect.RestartGame {} -> False
  Effect.ControlPlayerNext {} -> False
  Effect.ControlPlayerThisResolution {} -> False
  Effect.Destroy {} -> False
  Effect.Sacrifice {} -> False
  Effect.Attach {} -> False
  Effect.AttachAsThoughCreature {} -> False
  Effect.AttachTarget {} -> False
  Effect.AttachTargetToEach {} -> False
  Effect.AttachBound {} -> False
  Effect.AttachAll {} -> False
  Effect.Unattach {} -> False
  Effect.Host {} -> False
  Effect.MoveToZone {} -> False
  Effect.Draw {} -> False
  Effect.Mill {} -> False
  Effect.Reveal {} -> False
  Effect.FromOutsideTheGame {} -> False
  Effect.ExileThisSpell {} -> False
  Effect.LookAt {} -> False
  Effect.Arrange {} -> False
  Effect.Scry {} -> False
  Effect.Surveil {} -> False
  Effect.Fateseal {} -> False
  Effect.Clash {} -> False
  Effect.AsYouCascade {} -> False
  Effect.Explore {} -> False
  Effect.Connive {} -> False
  Effect.Discard {} -> False
  Effect.LoseLife {} -> False
  Effect.GainLife {} -> False
  Effect.ExchangeLifeTotals {} -> False
  Effect.ExchangeValues {} -> False
  Effect.ExchangeZones {} -> False
  Effect.ExchangeCardZones {} -> False
  Effect.SetOwner {} -> False
  Effect.ExchangeOwnership {} -> False
  Effect.SetLifeTotal {} -> False
  Effect.LoseGame {} -> False
  Effect.WinGame {} -> False
  Effect.ResetCommanderTax {} -> False
  Effect.GiveFromOutsideTheGame {} -> False
  Effect.AddCompanions {} -> False
  Effect.BecomeStartingPlayer {} -> False
  Effect.RemoveCommanderDamage {} -> False
  Effect.RemoveFromGame {} -> False
  Effect.DrawGame {} -> False
  Effect.WinnerWinsMatch {} -> False
  Effect.RedistributeLifeTotals {} -> False
  Effect.IncreaseSpeed {} -> False
  Effect.SetCoolness {} -> False
  Effect.DecreaseSpeed {} -> False
  Effect.Conjure {} -> False
  Effect.BecomeCopy {} -> False
  Effect.CopyStackObject {} -> False
  Effect.SetX {} -> False
  Effect.Replace {} -> False
  Effect.SkipPhase {} -> False
  Effect.PreventNextDamage {} -> False
  Effect.LaterPayment {} -> False
  Effect.PreventAllDamage {} -> False
  Effect.NextDamageInstance {} -> False
  Effect.RedirectDamage {} -> False
  Effect.Counter {} -> False
  Effect.PutCounters {} -> False
  Effect.Divide {} -> False
  Effect.RemoveCounters {} -> False
  Effect.RemoveCountersAmong {} -> False
  Effect.MoveCounters {} -> False
  Effect.PutCountersFrom {} -> False
  Effect.PutCounterOfEachKind {} -> False
  Effect.GainPlayerCounters {} -> False
  Effect.RemovePlayerCounters {} -> False
  Effect.PayAny {} -> False
  Effect.ChooseNumber {} -> False
  Effect.ChooseCounterKind {} -> False
  Effect.BindAmount {} -> False
  Effect.BindPlayers {} -> False
  Effect.BindObjects {} -> False
  Effect.BindLeaders {} -> False
  Effect.Tap {} -> False
  Effect.Untap {} -> False
  Effect.Detain {} -> False
  Effect.Goad {} -> False
  Effect.Pair {} -> False
  Effect.DoesNotUntapNext {} -> False
  Effect.ReturnDuringNextUntap {} -> False
  Effect.Transform {} -> False
  Effect.Convert {} -> False
  Effect.Flip {} -> False
  Effect.Meld {} -> False
  Effect.PhaseOut {} -> False
  Effect.TurnFaceDown {} -> False
  Effect.TurnFaceUp {} -> False
  Effect.RemoveFromCombat {} -> False
  Effect.BecomesBlocked {} -> False
  Effect.BlockAttacker {} -> False
  Effect.JoinAttack {} -> False
  Effect.ReselectAttack {} -> False
  Effect.SwitchBlockers {} -> False
  Effect.ExchangeBlocks {} -> False
  Effect.AddPhases {} -> False
  Effect.AddStep {} -> False
  Effect.EndTurn {} -> False
  Effect.EndCombatPhase {} -> False
  Effect.GainControl {} -> False
  Effect.ExchangeControl {} -> False
  Effect.ArmDelayedTrigger {} -> False
  Effect.AffectPlayers {} -> False
  Effect.RequireBlock {} -> False
  Effect.RequireAttack {} -> False
  Effect.Prohibit {} -> False
  Effect.ForbidAttack {} -> False
  Effect.ForbidBeingBlocked {} -> False
  Effect.WaiveRule {} -> False
  Effect.CreateEmblem {} -> False
  Effect.LoseEmblem {} -> False
  Effect.BecomeMonarch {} -> False
  Effect.TakeTheInitiative {} -> False
  Effect.BecomeProtector {} -> False
  Effect.Designate {} -> False
  Effect.SetClassLevel {} -> False
  Effect.Undesignate {} -> False
  Effect.SetHalfLocked {} -> False
  Effect.CounterAndMark {} -> False
  Effect.Specialize {} -> False
  Effect.Combine {} -> False
  Effect.Mentor {} -> False
  Effect.Firebend {} -> False
  Effect.Exploit {} -> False
  Effect.GiveGift {} -> False
  Effect.ItBecomes {} -> False
  Effect.ExileHaunting {} -> False
  Effect.PlaySubgame {} -> False
  Effect.ChoosePlayer {} -> False
  Effect.ChoosePlayerAtRandom {} -> False
  Effect.ChoosePermanents {} -> False
  Effect.ChooseSides {} -> False
  Effect.HoldTurnEffect {} -> False
  -- CR 603.2: the ability it triggers is another permanent's.
  Effect.TriggerAbilityOf {} -> False
  Effect.ChooseDamageSource {} -> False
  Effect.ChooseCastSpell {} -> False
  Effect.ChooseGroup {} -> False
  Effect.RollDie {} -> False
  Effect.Rethrow {} -> False
  Effect.RerollStoredResults {} -> False
  Effect.FlipCoin {} -> False
  Effect.Guess {} -> False
  Effect.ExileHandThenDraw {} -> False
  Effect.Note {} -> False
  Effect.MarkTracker {} -> False
  Effect.Proliferate {} -> False
  Effect.ChooseCardName {} -> False
  Effect.ChooseQuality {} -> False
  Effect.Bolster {} -> False
  Effect.Adapt {} -> False
  Effect.Blight {} -> False
  Effect.Earthbend {} -> False
  Effect.Airbend {} -> False
  Effect.Assimilate {} -> False
  Effect.ResolveSpell {} -> False
  Effect.TemptWithTheRing {} -> False
  Effect.OpenAttraction {} -> False
  Effect.RollToVisit {} -> False
  Effect.Assemble {} -> False
  Effect.Reassemble {} -> False
  Effect.Crank {} -> False
  Effect.Planeswalk {} -> False
  Effect.ChaosEnsues {} -> False
  Effect.RollPlanarDie {} -> False
  Effect.Abandon {} -> False
  Effect.ResetModes {} -> False
  Effect.SetInMotion {} -> False
  Effect.ClaimPrize {} -> False
  Effect.Forage {} -> False
  Effect.Learn {} -> False
  Effect.TimeTravel {} -> False
  Effect.Discover {} -> False
  Effect.Cloak {} -> False
  Effect.ManifestDread {} -> False
  Effect.Venture {} -> False
  Effect.PlayerSacrifices {} -> False
  Effect.Vote {} -> False
  Effect.Bid {} -> False
  Effect.TakeExtraTurn {} -> False
  Effect.ReverseTurnOrder {} -> False
  Effect.ShuffleIntoLibrary {} -> False
  Effect.Ante {} -> False
  Effect.PutSticker {} -> False
  Effect.Shuffle {} -> False
  Effect.OfferCast {} -> False
  Effect.OfferNotedCopy {} -> False
  Effect.GrantPlayFromExile {} -> False
  Effect.GrantCopyCast {} -> False
  Effect.GrantLookAtExiled {} -> False
  Effect.MakePlotted {} -> False
  Effect.ChangeCommander {} -> False
  Effect.MakeForetold {} -> False
  Effect.MakeWarped {} -> False
  Effect.ForEach {} -> False
  Effect.ForEachNumber {} -> False
  Effect.Repeat {} -> False
  Effect.RepeatIf {} -> False
  Effect.Heal {} -> False
  Effect.ChooseNewTargets {} -> False
  Effect.ChangeTargets {} -> False
